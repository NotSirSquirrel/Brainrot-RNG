--!strict
--[[
	RewardsService
	Hands out the rewards in Shared/Rewards:

	  Daily     ClaimDaily once per UTC day. The streak is saved.
	  Gifts     ClaimGift(i) once gift i has unlocked this session.
	  Friends   every friend in the same server adds luck (a "Friends" gear
	            slot in RollService), recounted whenever someone joins/leaves.
	  Invites   a player who joined from your invite (GetJoinData's
	            ReferredByPlayerId) gives you the invite gift, once per joiner
	            per server.

	The client only asks; the server checks the clock, the streak and what
	was already claimed. RewardsSync tells the client what it can claim.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rewards = require(Shared:WaitForChild("Rewards"))
local RateLimit = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("RateLimit"))
local DataService = require(script.Parent.DataService)
local MaterialService = require(script.Parent.MaterialService)
local RollService = require(script.Parent.RollService)

type State = {
	LastDay: number,
	Streak: number,
	JoinedAt: number, -- os.clock() when the session started
	Claimed: { [number]: boolean }, -- gift index -> claimed this session
	Friends: number,
	Rewarded: { [number]: boolean }, -- UserIds whose invite-join already paid out
}

local RewardsService = {}

local states: { [Player]: State } = {}
local friendCache: { [string]: boolean } = {}
local syncRemote: RemoteEvent
local actionRemote: RemoteEvent
local clock: () -> number = os.time -- swapped in Studio tests

local function played(state: State): number
	return os.clock() - state.JoinedAt
end

local function sync(player: Player, message: string?)
	local state = states[player]
	if not state then
		return
	end
	local now = clock()
	local daily = Rewards.daily(state.LastDay, state.Streak, Rewards.dayNumber(now))
	local gifts = {}
	local seconds = played(state)
	for i, gift in Rewards.GIFTS do
		gifts[i] = { Claimed = state.Claimed[i] == true, Wait = Rewards.giftWait(gift, seconds) }
	end
	syncRemote:FireClient(player, {
		Daily = {
			CanClaim = daily.CanClaim,
			Streak = daily.Streak,
			Day = daily.Day,
			NextIn = Rewards.DAY_SECONDS - (now % Rewards.DAY_SECONDS),
		},
		Gifts = gifts,
		Friends = state.Friends,
		FriendLuck = Rewards.friendLuck(state.Friends),
		Message = message,
	})
end

local function give(player: Player, reward: Rewards.Reward, source: string)
	if reward.Cash then
		RollService.addCash(player, reward.Cash)
	end
	MaterialService.give(player, reward.Materials)
	local luck = reward.Luck
	if luck then
		RollService.addBuff(player, source, luck.Kind, luck.Value, luck.Duration)
	end
end

local function claimDaily(player: Player): (boolean, string)
	local state = states[player]
	if not state then
		return false, "Still loading..."
	end
	local today = Rewards.dayNumber(clock())
	local daily = Rewards.daily(state.LastDay, state.Streak, today)
	if not daily.CanClaim then
		return false, "Come back tomorrow!"
	end
	state.LastDay = today
	state.Streak = daily.Streak
	local reward = Rewards.DAILY[daily.Day]
	give(player, reward, "DailyLuck")
	return true, string.format("Day %d reward: %s", daily.Day, Rewards.describe(reward))
end

local function claimGift(player: Player, index: number): (boolean, string)
	local state = states[player]
	local gift = Rewards.GIFTS[index]
	if not state or not gift then
		return false, "No such gift"
	end
	if state.Claimed[index] then
		return false, "Already opened"
	end
	if Rewards.giftWait(gift, played(state)) > 0 then
		return false, "Not ready yet"
	end
	state.Claimed[index] = true
	give(player, gift.Reward, "GiftLuck")
	return true, "Gift: " .. Rewards.describe(gift.Reward)
end

local function handleAction(player: Player, action: unknown, index: unknown)
	if not RateLimit.allow(player, "RewardsAction", 3, 5) then
		return
	end
	if action == "ClaimDaily" then
		local _, message = claimDaily(player)
		sync(player, message)
	elseif action == "ClaimGift" and type(index) == "number" and index == index and index % 1 == 0 then
		local _, message = claimGift(player, index)
		sync(player, message)
	elseif action == "Sync" then
		sync(player)
	end
end

---------------------------------------------------------------------------
-- Friends
---------------------------------------------------------------------------

local function areFriends(a: Player, b: Player): boolean
	local low, high = math.min(a.UserId, b.UserId), math.max(a.UserId, b.UserId)
	local key = low .. ":" .. high
	local cached = friendCache[key]
	if cached ~= nil then
		return cached
	end
	local ok, result = pcall(function()
		return a:IsFriendsWithAsync(b.UserId)
	end)
	if not ok then
		return false -- don't cache: try again next recount
	end
	friendCache[key] = result == true
	return result == true
end

local function recountFriends()
	local players = Players:GetPlayers()
	for _, player in players do
		local state = states[player]
		if state then
			local count = 0
			for _, other in players do
				if other ~= player and other.Parent and areFriends(player, other) then
					count += 1
				end
			end
			if count ~= state.Friends then
				state.Friends = count
				local luck = Rewards.friendLuck(count)
				RollService.setGear(player, "Friends", if luck > 0 then luck else nil)
				sync(player)
			end
		end
	end
end

-- The friend who invited `joiner` gets the invite gift (if they're here).
local function payInviter(joiner: Player)
	local ok, data = pcall(function()
		return joiner:GetJoinData()
	end)
	if not ok or type(data) ~= "table" then
		return
	end
	local inviterId = (data :: any).ReferredByPlayerId
	if type(inviterId) ~= "number" or inviterId == joiner.UserId then
		return
	end
	local inviter = Players:GetPlayerByUserId(inviterId)
	local state = inviter and states[inviter]
	if not inviter or not state or state.Rewarded[joiner.UserId] then
		return
	end
	state.Rewarded[joiner.UserId] = true
	give(inviter, Rewards.INVITE_REWARD, "InviteLuck")
	sync(inviter, joiner.DisplayName .. " joined from your invite! " .. Rewards.describe(Rewards.INVITE_REWARD))
end

---------------------------------------------------------------------------
-- Public API and Studio hooks
---------------------------------------------------------------------------

function RewardsService.getState(player: Player): State?
	return states[player]
end

local function studioOnly()
	assert(RunService:IsStudio(), "RewardsService test hooks are Studio-only")
end

RewardsService._test = {
	claimDaily = function(player: Player): (boolean, string)
		studioOnly()
		return claimDaily(player)
	end,
	claimGift = function(player: Player, index: number): (boolean, string)
		studioOnly()
		return claimGift(player, index)
	end,
	-- Pretend the session started `seconds` ago.
	setPlayed = function(player: Player, seconds: number)
		studioOnly()
		local state = states[player]
		if state then
			state.JoinedAt = os.clock() - seconds
		end
	end,
	setClock = function(fn: (() -> number)?)
		studioOnly()
		clock = fn or os.time
	end,
	swapState = function(player: Player, state: State?): State?
		studioOnly()
		local old = states[player]
		if state then
			states[player] = state
		else
			states[player] = nil
		end
		return old
	end,
	newState = function(): State
		return { LastDay = 0, Streak = 0, JoinedAt = os.clock(), Claimed = {}, Friends = 0, Rewarded = {} }
	end,
}

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function RewardsService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	syncRemote = Instance.new("RemoteEvent")
	syncRemote.Name = "RewardsSync"
	syncRemote.Parent = remotes
	actionRemote = Instance.new("RemoteEvent")
	actionRemote.Name = "RewardsAction"
	actionRemote.Parent = remotes
	actionRemote.OnServerEvent:Connect(handleAction)

	DataService.provide(function(player, data)
		local state = states[player]
		if state then
			data.Daily = { LastDay = state.LastDay, Streak = state.Streak }
		end
	end)

	local function onPlayer(player: Player)
		local saved = DataService.load(player)
		if not saved or not player.Parent then
			return
		end
		states[player] = {
			LastDay = saved.Daily.LastDay,
			Streak = saved.Daily.Streak,
			JoinedAt = os.clock(),
			Claimed = {},
			Friends = 0,
			Rewarded = {},
		}
		-- RollService builds its profile from the same load; wait for it so
		-- the friend luck lands.
		for _ = 1, 50 do
			if RollService.getProfile(player) or not player.Parent then
				break
			end
			task.wait(0.2)
		end
		sync(player)
		recountFriends()
		payInviter(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		task.defer(function()
			states[player] = nil
			recountFriends()
		end)
	end)

	-- Keep gift timers honest and pick up friendships made mid-session.
	task.spawn(function()
		local ticks = 0
		while true do
			task.wait(30)
			ticks += 1
			if ticks % 10 == 0 then
				friendCache = {} -- re-ask Roblox every 5 minutes
			end
			recountFriends()
			for player in states do
				sync(player)
			end
		end
	end)
end

return RewardsService
