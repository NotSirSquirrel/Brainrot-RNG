--!strict
--[[
	GamepassService
	The only place that decides which passes a player owns.

	  - On join: MarketplaceService:UserOwnsGamePassAsync for every pass with
	    an Id, retried with backoff (it can fail transiently).
	  - On purchase: PromptGamePassPurchaseFinished (fired by Roblox on the
	    server) grants the pass immediately, no rejoin needed.
	  - In Studio only: DevConfig.SimulateGamepasses grants passes for testing.

	Owned passes are mirrored to player attributes "Pass_<Key>" (read-only for
	clients; they only drive cosmetics like chat tags) and sent in StateSync.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DevConfig = require(Shared:WaitForChild("DevConfig"))
local Gamepasses = require(Shared:WaitForChild("Gamepasses"))

type PassKey = Gamepasses.PassKey

local GamepassService = {}

local owned: { [Player]: { [string]: boolean } } = {}
local changedEvent = Instance.new("BindableEvent")
GamepassService.Changed = changedEvent.Event -- (player: Player, key: PassKey)

local function setOwned(player: Player, key: string, value: boolean)
	local set = owned[player]
	if not set then
		return
	end
	if (set[key] == true) == value then
		return
	end
	if value then
		set[key] = true
	else
		set[key] = nil
	end
	player:SetAttribute("Pass_" .. key, if value then true else nil)
	changedEvent:Fire(player, key)
end

function GamepassService.owns(player: Player, key: PassKey): boolean
	local set = owned[player]
	return set ~= nil and set[key] == true
end

-- A copy of the player's owned set, e.g. { VIP = true, QuickRoll = true }.
function GamepassService.ownedSet(player: Player): { [string]: boolean }
	local copy = {}
	local set = owned[player]
	if set then
		for key, value in set do
			copy[key] = value
		end
	end
	return copy
end

local function checkOwnership(player: Player, pass: Gamepasses.Pass)
	if pass.Id == 0 then
		return
	end
	for attempt = 1, 4 do
		local ok, result = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
		end)
		if ok then
			if result then
				setOwned(player, pass.Key, true)
			end
			return
		end
		if attempt < 4 then
			task.wait(2 ^ attempt)
		else
			warn(string.format("[GamepassService] could not check %s for %s: %s", pass.Name, player.Name, tostring(result)))
		end
		if not player.Parent then
			return
		end
	end
end

local function onPlayerAdded(player: Player)
	owned[player] = {}
	if RunService:IsStudio() then
		for key, simulate in DevConfig.SimulateGamepasses do
			if simulate and Gamepasses.ByKey[key :: PassKey] then
				setOwned(player, key, true)
			end
		end
	end
	for _, pass in Gamepasses.List do
		task.spawn(checkOwnership, player, pass)
	end
end

function GamepassService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		local pass = Gamepasses.byId(passId)
		if pass then
			setOwned(player, pass.Key, true)
		end
	end)
end

-- Studio-only: tests grant/revoke passes directly.
GamepassService._test = {
	set = function(player: Player, key: PassKey, value: boolean)
		assert(RunService:IsStudio(), "GamepassService test hooks are Studio-only")
		if not owned[player] then
			owned[player] = {}
		end
		setOwned(player, key, value)
	end,
}

return GamepassService
