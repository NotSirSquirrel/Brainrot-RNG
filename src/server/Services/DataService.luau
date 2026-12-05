--!strict
--[[
	DataService: saves and loads each player's progress with DataStores.

	- One save per player (key "Player_<UserId>"), shaped by Shared/SaveData.
	- Session lock: only the server the player is on may write their save, so
	  rejoining quickly can't duplicate or lose Brainrots.
	- Saves every SaveData.AUTOSAVE_SECONDS, when the player leaves, and for
	  everyone when the server shuts down (BindToClose).
	- If a save can't be loaded the player is kicked with a "please rejoin"
	  message instead of playing on an empty profile that would overwrite it.

	Gameplay services never touch DataStores. They call DataService.load(player)
	on join to get the saved data, and register a provider that copies their
	live state into the save when it's written.

	In Studio nothing is saved unless DevConfig.SaveInStudio is on (and then only
	if "Enable Studio Access to API Services" is on in Game Settings > Security).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DevConfig = require(Shared:WaitForChild("DevConfig"))
local SaveData = require(Shared:WaitForChild("SaveData"))

type Saved = SaveData.Saved
type Session = {
	Data: Saved,
	Live: boolean, -- false: not backed by a DataStore (Studio), never written
	Saving: boolean,
	LastSave: number, -- os.clock() of the last autosave
}
type Provider = (player: Player, data: Saved) -> ()

local STORE_NAME = "PlayerSaves"
local LOAD_ATTEMPTS = 8
local LOCKED_WAIT = 5
local SHUTDOWN_WAIT = 25

local DataService = {}

local sessions: { [Player]: Session } = {}
local loading: { [Player]: boolean } = {}
local inFlight: { [number]: number } = {} -- UserId -> saves still being written
local providers: { Provider } = {}
local store: DataStore? = nil

local function saving(): boolean
	return not RunService:IsStudio() or DevConfig.SaveInStudio == true
end

local function keyFor(player: Player): string
	return "Player_" .. tostring(player.UserId)
end

local function getStore(): DataStore
	if not store then
		store = DataStoreService:GetDataStore(STORE_NAME)
	end
	return store :: DataStore
end

local function totalInFlight(): number
	local total = 0
	for _, n in inFlight do
		total += n
	end
	return total
end

-- Copies the live game state into a fresh save table.
local function snapshot(player: Player, session: Session): Saved
	local data = table.clone(session.Data)
	for _, provider in providers do
		local ok, err = pcall(function()
			provider(player, data)
		end)
		if not ok then
			warn("[DataService] provider failed for " .. player.Name .. ": " .. tostring(err))
		end
	end
	session.Data = data
	return data
end

---------------------------------------------------------------------------
-- Loading
---------------------------------------------------------------------------

-- Claims and reads the save. Returns the data, or nil and a reason.
local function claimFromStore(player: Player): (Saved?, string?)
	-- A save from this server for this player may still be landing (quick rejoin).
	local userId = player.UserId
	local waited = 0
	while (inFlight[userId] or 0) > 0 and waited < 30 do
		waited += task.wait(0.25)
	end

	local key = keyFor(player)
	local backoff = 1
	local reason = "unknown"
	for attempt = 1, LOAD_ATTEMPTS do
		if not player.Parent then
			return nil, "left"
		end
		local status = "error"
		local claimed: SaveData.Record? = nil
		local ok, err = pcall(function()
			getStore():UpdateAsync(key, function(old: any)
				if SaveData.canClaim(old, game.JobId, os.time()) == "locked" then
					status = "locked"
					return nil
				end
				local record = SaveData.claim(old, game.JobId, os.time())
				status = "ok"
				claimed = record
				return record
			end)
		end)
		if ok and status == "ok" and claimed then
			return (claimed :: SaveData.Record).Data, nil
		end
		if ok and status == "locked" then
			reason = "locked"
			task.wait(LOCKED_WAIT)
		else
			reason = tostring(err)
			warn(("[DataService] load attempt %d/%d for %s failed: %s"):format(attempt, LOAD_ATTEMPTS, player.Name, reason))
			task.wait(backoff)
			backoff = math.min(backoff * 2, 16)
		end
	end
	return nil, reason
end

-- Waits for and returns the player's saved data. Every service calls this on
-- join; only the first call reads the DataStore. Returns nil if the player
-- left or was kicked because the save couldn't be loaded.
function DataService.load(player: Player): Saved?
	local existing = sessions[player]
	if existing then
		return existing.Data
	end
	if loading[player] then
		while loading[player] do
			task.wait(0.1)
		end
		local session = sessions[player]
		return if session then session.Data else nil
	end

	loading[player] = true
	local data: Saved? = nil
	local live = false
	if saving() then
		local reason
		data, reason = claimFromStore(player)
		live = data ~= nil
		if not data and reason ~= "left" then
			if RunService:IsStudio() then
				warn("[DataService] couldn't load in Studio (" .. tostring(reason) .. "); playing without saving.")
				data = SaveData.empty()
			elseif reason == "locked" then
				player:Kick("Your progress is still saving from another server. Please rejoin in a minute!")
			else
				player:Kick("Couldn't load your progress (Roblox servers are busy). Please rejoin!")
			end
		end
	else
		data = SaveData.empty()
	end

	if data then
		sessions[player] = { Data = data, Live = live, Saving = false, LastSave = os.clock() }
	end
	loading[player] = nil

	-- Left while loading: hand the lock straight back.
	if data and not player.Parent then
		task.spawn(DataService.save, player, true)
		return nil
	end
	return data
end

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------

-- Writes the save. release = true when the player is leaving.
function DataService.save(player: Player, release: boolean)
	local session = sessions[player]
	if not session then
		return
	end
	if release then
		sessions[player] = nil
	end
	if not session.Live then
		return
	end
	local userId = player.UserId
	inFlight[userId] = (inFlight[userId] or 0) + 1
	-- Never let two writes for one player overlap (an autosave landing after the
	-- leave-save would put the lock back).
	while session.Saving do
		task.wait(0.1)
	end
	session.Saving = true
	local data = snapshot(player, session)

	local lost = false
	local backoff = 1
	for attempt = 1, 5 do
		local ok, err = pcall(function()
			getStore():UpdateAsync(keyFor(player), function(old: any)
				local record = SaveData.commit(old, data, game.JobId, os.time(), release)
				lost = record == nil
				return record
			end)
		end)
		if ok then
			break
		end
		warn(("[DataService] save attempt %d/5 for %s failed: %s"):format(attempt, player.Name, tostring(err)))
		if attempt < 5 then
			task.wait(backoff)
			backoff = math.min(backoff * 2, 16)
		end
	end
	session.Saving = false
	inFlight[userId] = (inFlight[userId] or 1) - 1
	if inFlight[userId] <= 0 then
		inFlight[userId] = nil
	end

	if lost and not release then
		-- Another server took the save over; this copy must stop writing.
		session.Live = false
		player:Kick("Your game was opened on another server. Please rejoin!")
	end
end

-- Services register how to copy their live state into the save.
function DataService.provide(provider: Provider)
	table.insert(providers, provider)
end

function DataService.isLoaded(player: Player): boolean
	return sessions[player] ~= nil
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function DataService.start()
	Players.PlayerRemoving:Connect(function(player)
		if sessions[player] then
			DataService.save(player, true)
		end
	end)

	-- Autosave, spread out so everyone isn't written on the same tick.
	task.spawn(function()
		while true do
			task.wait(SaveData.AUTOSAVE_SECONDS / math.max(1, #Players:GetPlayers()))
			local oldest: Player? = nil
			local oldestAt = math.huge
			for player, session in sessions do
				local at = session.LastSave
				if session.Live and not session.Saving and at < oldestAt then
					oldest, oldestAt = player, at
				end
			end
			if oldest then
				local session = sessions[oldest]
				if session and os.clock() - oldestAt >= SaveData.AUTOSAVE_SECONDS * 0.5 then
					session.LastSave = os.clock()
					task.spawn(DataService.save, oldest, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		for player in sessions do
			task.spawn(DataService.save, player, true)
		end
		if RunService:IsStudio() and not saving() then
			return
		end
		local waited = 0
		while totalInFlight() > 0 and waited < SHUTDOWN_WAIT do
			waited += task.wait(0.25)
		end
	end)
end

return DataService
