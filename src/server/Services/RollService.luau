--!strict
--[[
	RollService
	Server-authoritative rolling, luck, inventory and announcements.

	The client only REQUESTS (roll, toggle a setting, equip, upgrade storage).
	The server decides the result, stores it, and sends the client what to
	render. Pacing is enforced here too: a roll cannot start until the previous
	roll's spin + cutscene has finished (or the Quick Roll cooldown has passed),
	so an exploiter firing the remote in a loop gains nothing.

	Remotes (created here, in ReplicatedStorage.Remotes):
	  Client -> Server
	    RequestRoll()                       manual roll
	    SetSetting(name: string, value)     AutoRoll | QuickRoll | AutoSkipBelow | AutoEquipAbove
	    EquipBrainrot(id: string)           "" to unequip
	    UpgradeStorage()
	  Server -> Client
	    RollResult(result: RollResult)
	    StateSync(state: SyncState)
	    Announce(announcement: Announcement) to all clients, for Mythic+ rolls

	Other server systems (obbies, potions, tycoon, crafting) use the public API
	at the bottom: addBuff, setGear, queueSingleRollPotion, addCash, ...

	Note: profiles live in memory. Saving them with DataStoreService (with
	session locking) is the next system to build; see docs/DESIGN.md.
]]

local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BrainrotData = require(Shared:WaitForChild("BrainrotData"))
local RNG = require(Shared:WaitForChild("RNG"))
local Presentation = require(Shared:WaitForChild("Presentation"))
local Gamepasses = require(Shared:WaitForChild("Gamepasses"))
local Storage = require(Shared:WaitForChild("Storage"))
local SaveData = require(Shared:WaitForChild("SaveData"))
local BiomeService = require(script.Parent.BiomeService)
local DataService = require(script.Parent.DataService)
local GamepassService = require(script.Parent.GamepassService)
local RateLimit = require(script.Parent.Parent.Util.RateLimit)

type Brainrot = BrainrotData.Brainrot
type BiomeName = BrainrotData.BiomeName

export type BuffKind = "Additive" | "Multiplicative"
export type Buff = { Kind: BuffKind, Value: number, ExpiresAt: number }

export type Settings = {
	AutoRoll: boolean,
	QuickRoll: boolean,
	AutoSkipBelow: number, -- don't store rolls with Rarity below this (0 = keep everything)
	AutoEquipAbove: number, -- auto-equip new rolls at least this rare and rarer than current (0 = off)
}

export type Profile = {
	RollCount: number,
	Inventory: { [string]: number }, -- Brainrot id -> copies (duplicates stack for crafting)
	StorageLevel: number,
	Equipped: string?,
	Cash: number,
	Settings: Settings,
	Buffs: { [string]: Buff }, -- keyed by source ("ObbyEasy", "RizzPotion"...) so re-applying refreshes, not stacks
	Gear: { [string]: number }, -- slot ("LeftHand"/"RightHand") -> additive luck
	PendingSingleRoll: number?, -- mega-potion multiplier consumed by the next roll
	BusyUntil: number, -- os.clock() time the next roll may start
}

export type RollOutcome = "Stored" | "Skipped" | "StorageFull"

export type RollResult = {
	Id: string,
	RollCount: number,
	Bonus: boolean,
	Luck: number,
	Biome: BiomeName,
	Outcome: RollOutcome,
	Equipped: boolean,
	Quick: boolean,
	Fast: boolean, -- Speed Roll pass: shorter spin
	Duration: number, -- seconds until the next roll may start
	Sold: number, -- cash from selling it (auto-delete or storage full), else 0
}

---------------------------------------------------------------------------
-- Tuning
---------------------------------------------------------------------------

-- Roll pacing and cutscene timings live in Shared/Presentation.luau so the
-- server's reserved time and the client's cutscene can't drift apart.
local AUTO_ROLL_TICK = 0.1

-- Slots, upgrade prices and sell values live in Shared/Storage.luau.
local MAX_STORAGE_LEVEL = Storage.MAX_LEVEL

local SERVER_ANNOUNCE_MIN = 100_000
local GLOBAL_ANNOUNCE_MIN = 10_000_000
local GLOBAL_TOPIC = "BrainrotGlobalRoll"

local MAX_SETTING_THRESHOLD = 1e12

local function storageSlots(player: Player, profile: Profile): number
	return Storage.slots(profile.StorageLevel, GamepassService.owns(player, "StoragePlus"))
end

-- Selling and income pay double with the 2x Cash pass.
local function cashMultiplier(player: Player): number
	return if GamepassService.owns(player, "DoubleCash") then Gamepasses.CASH_MULTIPLIER else 1
end

local function storageUpgradeCost(level: number): number
	return Storage.upgradeCost(level)
end

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------

local remotesFolder = Instance.new("Folder")
remotesFolder.Name = "Remotes"

local function makeRemote(name: string): RemoteEvent
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

local RequestRoll = makeRemote("RequestRoll")
local SetSetting = makeRemote("SetSetting")
local EquipBrainrot = makeRemote("EquipBrainrot")
local UpgradeStorage = makeRemote("UpgradeStorage")
local DeleteBrainrot = makeRemote("DeleteBrainrot")
local RollResultRemote = makeRemote("RollResult")
local StateSync = makeRemote("StateSync")
local Announce = makeRemote("Announce")

remotesFolder.Parent = ReplicatedStorage

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

local RollService = {}

local profiles: { [Player]: Profile } = {}
local rng = Random.new()

-- Studio-only test hooks (see RollService._test). Never set in live servers.
local muted: { [Player]: boolean } = {}
local forcedNext: { [Player]: string } = {}

local function send(remote: RemoteEvent, player: Player, payload: any)
	if not muted[player] then
		remote:FireClient(player, payload)
	end
end

local function newProfile(): Profile
	return {
		RollCount = 0,
		Inventory = {},
		StorageLevel = 0,
		Equipped = nil,
		Cash = 0,
		Settings = {
			AutoRoll = false,
			QuickRoll = false,
			AutoSkipBelow = 0,
			AutoEquipAbove = 1,
		},
		Buffs = {},
		Gear = {},
		PendingSingleRoll = nil,
		BusyUntil = 0,
	}
end

local function distinctStored(profile: Profile): number
	local count = 0
	for _ in profile.Inventory do
		count += 1
	end
	return count
end

local function isFiniteNumber(value: unknown): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

---------------------------------------------------------------------------
-- Luck
---------------------------------------------------------------------------

local function luckInputs(player: Player, profile: Profile, bonus: boolean, single: number?): RNG.LuckInputs
	local now = os.clock()
	local additive: { number } = {}
	local multiplicative: { number } = {}
	for source, buff in profile.Buffs do
		if buff.ExpiresAt <= now then
			profile.Buffs[source] = nil
		elseif buff.Kind == "Additive" then
			table.insert(additive, buff.Value)
		else
			table.insert(multiplicative, buff.Value)
		end
	end
	for _, value in profile.Gear do
		table.insert(additive, value)
	end
	-- VIP / VIP+ luck
	for _, value in Gamepasses.luckMultipliers(GamepassService.ownedSet(player)) do
		table.insert(multiplicative, value)
	end
	return {
		Base = 1,
		Additive = additive,
		Multiplicative = multiplicative,
		BonusRoll = bonus,
		SingleRollMultiplier = single,
	}
end

-- Luck shown in the HUD: everything active right now except the bonus roll / mega-potion.
function RollService.getDisplayLuck(player: Player): number
	local profile = profiles[player]
	if not profile then
		return 1
	end
	return RNG.computeLuck(luckInputs(player, profile, false, nil))
end

---------------------------------------------------------------------------
-- Sync
---------------------------------------------------------------------------

local function sync(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local now = os.clock()
	local buffs = {}
	for source, buff in profile.Buffs do
		if buff.ExpiresAt > now then
			table.insert(buffs, {
				Source = source,
				Kind = buff.Kind,
				Value = buff.Value,
				Remaining = buff.ExpiresAt - now,
			})
		end
	end
	send(StateSync, player, {
		Luck = RollService.getDisplayLuck(player),
		RollCount = profile.RollCount,
		RollsUntilBonus = RNG.BONUS_ROLL_EVERY - (profile.RollCount % RNG.BONUS_ROLL_EVERY),
		Equipped = profile.Equipped,
		Inventory = profile.Inventory,
		StorageUsed = distinctStored(profile),
		StorageSlots = storageSlots(player, profile),
		StorageUpgradeCost = if profile.StorageLevel < MAX_STORAGE_LEVEL
			then storageUpgradeCost(profile.StorageLevel)
			else nil,
		Cash = profile.Cash,
		Settings = profile.Settings,
		Buffs = buffs,
		PendingSingleRoll = profile.PendingSingleRoll,
		Biome = BiomeService.get(),
		BusyFor = math.max(0, profile.BusyUntil - now),
		Passes = GamepassService.ownedSet(player),
	})
end

---------------------------------------------------------------------------
-- Equip
---------------------------------------------------------------------------

local function applyEquippedAttribute(player: Player)
	local profile = profiles[player]
	local id = if profile and profile.Equipped then profile.Equipped else ""
	player:SetAttribute("Brainrot", id)
	local character = player.Character
	if character then
		-- Every client renders auras from this attribute (see AuraRenderer).
		character:SetAttribute("Brainrot", id)
	end
end

local function equip(player: Player, profile: Profile, id: string?)
	profile.Equipped = id
	applyEquippedAttribute(player)
end

---------------------------------------------------------------------------
-- Announcements
---------------------------------------------------------------------------

local function announceLocal(player: Player, item: Brainrot, global: boolean)
	Announce:FireAllClients({
		Player = player.DisplayName,
		UserId = player.UserId,
		Id = item.Id,
		Global = global,
	})
end

local function announceGlobal(player: Player, item: Brainrot)
	task.spawn(function()
		local ok = pcall(function()
			MessagingService:PublishAsync(GLOBAL_TOPIC, {
				Player = player.DisplayName,
				UserId = player.UserId,
				Id = item.Id,
			})
		end)
		if not ok then
			-- MessagingService unavailable (e.g. Studio test): at least tell this server.
			announceLocal(player, item, true)
		end
	end)
end

local function subscribeGlobal()
	task.spawn(function()
		local ok, err = pcall(function()
			MessagingService:SubscribeAsync(GLOBAL_TOPIC, function(message)
				local data = message.Data
				if typeof(data) ~= "table" then
					return
				end
				local name = data.Player
				local userId = data.UserId
				local id = data.Id
				if typeof(name) ~= "string" or #name > 40 then
					return
				end
				if typeof(id) ~= "string" or not BrainrotData.ById[id] then
					return
				end
				Announce:FireAllClients({
					Player = name,
					UserId = if typeof(userId) == "number" then userId else 0,
					Id = id,
					Global = true,
				})
			end)
		end)
		if not ok then
			warn("[RollService] Global announcements unavailable:", err)
		end
	end)
end

---------------------------------------------------------------------------
-- Rolling
---------------------------------------------------------------------------

local function doRoll(player: Player, profile: Profile): RollResult
	local now = os.clock()
	profile.RollCount += 1
	local bonus = RNG.isBonusRoll(profile.RollCount)
	local single = profile.PendingSingleRoll
	profile.PendingSingleRoll = nil

	local luck = RNG.computeLuck(luckInputs(player, profile, bonus, single))
	local biome: BiomeName = BiomeService.get() :: any
	local item = RNG.roll(luck, biome, function()
		return rng:NextNumber()
	end)
	local forcedId = forcedNext[player]
	if forcedId then
		forcedNext[player] = nil
		item = BrainrotData.ById[forcedId] or item
	end

	-- Storage, Auto-Skip, Auto-Equip
	local settings = profile.Settings
	local outcome: RollOutcome
	local sold = 0
	if item.Rarity < settings.AutoSkipBelow then
		outcome = "Skipped"
		sold = Storage.sellValue(item)
	elseif profile.Inventory[item.Id] then
		profile.Inventory[item.Id] += 1
		outcome = "Stored"
	elseif distinctStored(profile) >= storageSlots(player, profile) then
		outcome = "StorageFull"
		sold = Storage.sellValue(item)
	else
		profile.Inventory[item.Id] = 1
		outcome = "Stored"
	end
	-- Auto-deleted and overflow rolls are sold, so rolling keeps paying.
	if sold > 0 then
		sold *= cashMultiplier(player)
		profile.Cash += sold
	end

	local equipped = false
	if outcome == "Stored" and settings.AutoEquipAbove > 0 and item.Rarity >= settings.AutoEquipAbove then
		local current = if profile.Equipped then BrainrotData.ById[profile.Equipped] else nil
		if not current or item.Rarity > current.Rarity then
			equip(player, profile, item.Id)
			equipped = true
		end
	end

	-- Pacing: the next roll waits for this roll's presentation to finish.
	-- Quick Roll needs its pass (re-checked here, not just when toggled).
	local quick = settings.QuickRoll and GamepassService.owns(player, "QuickRoll")
	local fast = GamepassService.owns(player, "SpeedRoll")
	local presentation = Presentation.announceDelay(item.Cutscene, quick, fast)
	local duration = Presentation.reservedTime(item.Cutscene, quick, fast)
	profile.BusyUntil = now + duration

	local leaderstats = player:FindFirstChild("leaderstats")
	local rolls = leaderstats and leaderstats:FindFirstChild("Rolls")
	if rolls and rolls:IsA("IntValue") then
		rolls.Value = profile.RollCount
	end

	local result: RollResult = {
		Id = item.Id,
		RollCount = profile.RollCount,
		Bonus = bonus,
		Luck = luck,
		Biome = biome,
		Outcome = outcome,
		Equipped = equipped,
		Quick = quick,
		Fast = fast,
		Duration = duration,
		Sold = sold,
	}
	send(RollResultRemote, player, result)
	sync(player)

	-- Announce once the roller's own reveal has played, so nobody spoils it.
	if item.Rarity >= SERVER_ANNOUNCE_MIN and not muted[player] then
		task.delay(presentation, function()
			if not player.Parent then
				return
			end
			if item.Rarity >= GLOBAL_ANNOUNCE_MIN then
				announceGlobal(player, item)
			else
				announceLocal(player, item, false)
			end
		end)
	end
	return result
end

---------------------------------------------------------------------------
-- Remote handlers (type -> range -> permission -> plausibility)
---------------------------------------------------------------------------

local function handleRequestRoll(player: Player)
	if not RateLimit.allow(player, "RequestRoll", 4, 6) then
		return
	end
	local profile = profiles[player]
	if not profile or profile.Settings.AutoRoll then
		return -- the auto-roll loop owns rolling while it is on
	end
	if os.clock() < profile.BusyUntil then
		return
	end
	doRoll(player, profile)
end

local function handleSetSetting(player: Player, name: unknown, value: unknown)
	if not RateLimit.allow(player, "SetSetting", 5, 10) then
		return
	end
	local profile = profiles[player]
	if not profile or typeof(name) ~= "string" then
		return
	end
	local settings = profile.Settings
	if name == "AutoRoll" or name == "QuickRoll" then
		if typeof(value) ~= "boolean" then
			return
		end
		if name == "AutoRoll" then
			settings.AutoRoll = value
		elseif value and not GamepassService.owns(player, "QuickRoll") then
			return -- Quick Roll is a game pass
		else
			settings.QuickRoll = value
		end
	elseif name == "AutoSkipBelow" or name == "AutoEquipAbove" then
		if not isFiniteNumber(value) then
			return
		end
		local threshold = math.clamp(math.floor(value :: number), 0, MAX_SETTING_THRESHOLD)
		if name == "AutoSkipBelow" then
			settings.AutoSkipBelow = threshold
		else
			settings.AutoEquipAbove = threshold
		end
	else
		return
	end
	sync(player)
end

local function handleEquip(player: Player, id: unknown)
	if not RateLimit.allow(player, "EquipBrainrot", 4, 6) then
		return
	end
	local profile = profiles[player]
	if not profile or typeof(id) ~= "string" or #id > 64 then
		return
	end
	if id == "" then
		equip(player, profile, nil)
	elseif BrainrotData.ById[id] and (profile.Inventory[id] or 0) > 0 then
		equip(player, profile, id)
	else
		return
	end
	sync(player)
end

local function handleUpgradeStorage(player: Player)
	if not RateLimit.allow(player, "UpgradeStorage", 2, 3) then
		return
	end
	local profile = profiles[player]
	if not profile or profile.StorageLevel >= MAX_STORAGE_LEVEL then
		return
	end
	local cost = storageUpgradeCost(profile.StorageLevel)
	if profile.Cash < cost then
		return
	end
	profile.Cash -= cost
	profile.StorageLevel += 1
	sync(player)
end

-- Deletes (sells) copies of a Brainrot: count is a whole number or "All".
local function handleDelete(player: Player, id: unknown, count: unknown)
	if not RateLimit.allow(player, "DeleteBrainrot", 6, 10) then
		return
	end
	local profile = profiles[player]
	if not profile or typeof(id) ~= "string" or #id > 64 then
		return
	end
	local item = BrainrotData.ById[id]
	local owned = profile.Inventory[id] or 0
	if not item or owned <= 0 then
		return
	end
	local amount: number
	if count == "All" then
		amount = owned
	elseif isFiniteNumber(count) and (count :: number) >= 1 then
		amount = math.min(owned, math.floor(count :: number))
	else
		return
	end
	local left = owned - amount
	if left > 0 then
		profile.Inventory[id] = left
	else
		profile.Inventory[id] = nil
		if profile.Equipped == id then
			equip(player, profile, nil)
		end
	end
	profile.Cash += Storage.sellValue(item) * amount * cashMultiplier(player)
	sync(player)
end

RequestRoll.OnServerEvent:Connect(handleRequestRoll)
DeleteBrainrot.OnServerEvent:Connect(handleDelete)
SetSetting.OnServerEvent:Connect(handleSetSetting)
EquipBrainrot.OnServerEvent:Connect(handleEquip)
UpgradeStorage.OnServerEvent:Connect(handleUpgradeStorage)

---------------------------------------------------------------------------
-- Player lifecycle
---------------------------------------------------------------------------

local function fromSave(saved: SaveData.Saved): Profile
	local profile = newProfile()
	profile.RollCount = saved.RollCount
	profile.Inventory = table.clone(saved.Inventory)
	profile.StorageLevel = saved.StorageLevel
	profile.Equipped = saved.Equipped
	profile.Cash = saved.Cash
	profile.Settings = table.clone(saved.Settings)
	return profile
end

local function onPlayerAdded(player: Player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local rolls = Instance.new("IntValue")
	rolls.Name = "Rolls"
	rolls.Parent = leaderstats
	leaderstats.Parent = player

	player.CharacterAdded:Connect(function()
		applyEquippedAttribute(player)
	end)

	-- Waits for the save (or kicks the player if it can't be loaded).
	local saved = DataService.load(player)
	if not saved or not player.Parent then
		return
	end
	profiles[player] = fromSave(saved)
	applyEquippedAttribute(player)
	sync(player)
end

---------------------------------------------------------------------------
-- Public API for other server systems
---------------------------------------------------------------------------

function RollService.getProfile(player: Player): Profile?
	return profiles[player]
end

-- Timed luck buff. Re-applying the same source refreshes it instead of stacking.
-- Obby Easy: addBuff(p, "ObbyEasy", "Additive", 0.3, 60)
-- Obby Hard: addBuff(p, "ObbyHard", "Additive", 0.5, 60)
-- Rizz Potion: addBuff(p, "RizzPotion", "Multiplicative", 1.5, 120)
function RollService.addBuff(player: Player, source: string, kind: BuffKind, value: number, duration: number)
	local profile = profiles[player]
	if not profile or not isFiniteNumber(value) or not isFiniteNumber(duration) or duration <= 0 then
		return
	end
	profile.Buffs[source] = { Kind = kind, Value = value, ExpiresAt = os.clock() + duration }
	sync(player)
end

-- Permanent additive luck from an equipped gauntlet; value nil clears the slot.
function RollService.setGear(player: Player, slot: string, additiveLuck: number?)
	local profile = profiles[player]
	if not profile then
		return
	end
	if additiveLuck ~= nil and not isFiniteNumber(additiveLuck) then
		return
	end
	if additiveLuck == nil then
		profile.Gear[slot] = nil
	else
		profile.Gear[slot] = additiveLuck
	end
	sync(player)
end

-- Crafted mega-potion: multiplies luck for exactly the next roll.
function RollService.queueSingleRollPotion(player: Player, multiplier: number): boolean
	local profile = profiles[player]
	if not profile or profile.PendingSingleRoll or not isFiniteNumber(multiplier) or multiplier <= 1 then
		return false
	end
	profile.PendingSingleRoll = multiplier
	sync(player)
	return true
end

-- Raw cash change (costs, refunds, admin). Not affected by passes.
function RollService.addCash(player: Player, amount: number)
	local profile = profiles[player]
	if not profile or not isFiniteNumber(amount) then
		return
	end
	profile.Cash = math.max(0, profile.Cash + amount)
	sync(player)
end

-- Earned cash (pedestals, coin pickups): doubled by the 2x Cash pass.
function RollService.addIncome(player: Player, amount: number)
	if not isFiniteNumber(amount) or amount <= 0 then
		return
	end
	RollService.addCash(player, amount * cashMultiplier(player))
end

-- Removes copies of a Brainrot (crafting). Returns false if the player lacks them.
function RollService.consumeBrainrot(player: Player, id: string, count: number): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local owned = profile.Inventory[id] or 0
	if count < 1 or owned < count then
		return false
	end
	local left = owned - count
	if left > 0 then
		profile.Inventory[id] = left
	else
		profile.Inventory[id] = nil
	end
	if left == 0 and profile.Equipped == id then
		equip(player, profile, nil)
	end
	sync(player)
	return true
end

function RollService.storageSlots(player: Player): number
	local profile = profiles[player]
	return if profile then storageSlots(player, profile) else 0
end

function RollService.storageUpgradeCost(level: number): number
	return storageUpgradeCost(level)
end

---------------------------------------------------------------------------
-- Studio-only test hooks, used by tests/studio/RollService.spec.luau.
-- Every hook refuses to run outside Studio.
---------------------------------------------------------------------------

local function studioOnly()
	assert(RunService:IsStudio(), "RollService test hooks are Studio-only")
end

RollService._test = {
	handleRequestRoll = function(player: Player)
		studioOnly()
		handleRequestRoll(player)
	end,
	handleSetSetting = function(player: Player, name: unknown, value: unknown)
		studioOnly()
		handleSetSetting(player, name, value)
	end,
	handleEquip = function(player: Player, id: unknown)
		studioOnly()
		handleEquip(player, id)
	end,
	handleUpgradeStorage = function(player: Player)
		studioOnly()
		handleUpgradeStorage(player)
	end,
	handleDelete = function(player: Player, id: unknown, count: unknown)
		studioOnly()
		handleDelete(player, id, count)
	end,
	doRoll = function(player: Player): RollResult?
		studioOnly()
		local profile = profiles[player]
		return if profile then doRoll(player, profile) else nil
	end,
	-- Swap in a profile (returns the previous one so tests can restore it).
	swapProfile = function(player: Player, profile: Profile?): Profile?
		studioOnly()
		local previous = profiles[player]
		profiles[player] = profile or newProfile()
		applyEquippedAttribute(player)
		return previous
	end,
	-- Stop RollResult / StateSync / announcements reaching the client.
	mute = function(player: Player, value: boolean)
		studioOnly()
		if value then
			muted[player] = true
		else
			muted[player] = nil
		end
	end,
	-- Make the next roll return this Brainrot (luck and pacing still apply).
	forceNext = function(player: Player, id: string)
		studioOnly()
		forcedNext[player] = id
	end,
	resync = function(player: Player)
		studioOnly()
		sync(player)
	end,
}

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function RollService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	-- Copy the live profile into the save whenever it's written.
	DataService.provide(function(player, data)
		local profile = profiles[player]
		if not profile then
			return
		end
		data.RollCount = profile.RollCount
		data.Inventory = table.clone(profile.Inventory)
		data.StorageLevel = profile.StorageLevel
		data.Equipped = profile.Equipped
		data.Cash = profile.Cash
		data.Settings = table.clone(profile.Settings)
	end)
	Players.PlayerRemoving:Connect(function(player)
		-- Deferred so DataService can take the final snapshot first.
		task.defer(function()
			profiles[player] = nil
			muted[player] = nil
			forcedNext[player] = nil
		end)
	end)

	BiomeService.Changed:Connect(function()
		for player in profiles do
			sync(player)
		end
	end)

	-- A pass bought mid-session applies at once (luck, slots, Quick Roll).
	GamepassService.Changed:Connect(function(player: Player)
		local profile = profiles[player]
		if profile and not GamepassService.owns(player, "QuickRoll") then
			profile.Settings.QuickRoll = false
		end
		sync(player)
	end)

	subscribeGlobal()

	-- Server-side Auto-Roll: the client only toggles the setting.
	local tickAccumulator = 0
	local syncAccumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		tickAccumulator += dt
		syncAccumulator += dt
		if tickAccumulator >= AUTO_ROLL_TICK then
			tickAccumulator = 0
			local now = os.clock()
			for player, profile in profiles do
				if profile.Settings.AutoRoll and now >= profile.BusyUntil then
					doRoll(player, profile)
				end
			end
		end
		-- Refresh buff timers once a second for anyone with an active buff.
		if syncAccumulator >= 1 then
			syncAccumulator = 0
			for player, profile in profiles do
				if next(profile.Buffs) then
					sync(player)
				end
			end
		end
	end)
end

return RollService
