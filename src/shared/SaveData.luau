--!strict
--[[
	The shape of a player's save, and the pure rules around it.

	DataService (server) does the DataStore calls; everything here is plain
	data in, plain data out so it can be tested outside Roblox.

	A stored record looks like:
	    { Data = Saved, Lock = { Job = "<server JobId>", At = <os.time()> }? }

	Lock: only one server may own a player's save at a time. A server writes
	its JobId into Lock when the player joins, refreshes At on every autosave
	and clears Lock when the player leaves. A lock that hasn't been refreshed
	for LOCK_STALE seconds belongs to a crashed server and can be taken over.
]]

local BrainrotData = require(script.Parent.BrainrotData)
local Forge = require(script.Parent.Forge)
local Materials = require(script.Parent.Materials)
local Storage = require(script.Parent.Storage)

export type Saved = {
	Version: number,
	RollCount: number,
	Inventory: { [string]: number },
	StorageLevel: number,
	Equipped: string?,
	Cash: number,
	Settings: {
		AutoRoll: boolean,
		QuickRoll: boolean,
		AutoSkipBelow: number,
		AutoEquipAbove: number,
	},
	Forge: {
		Owned: { string },
		Equipped: string?,
	},
	Materials: { [string]: number }, -- found around the map, spent at the Forge
	Daily: {
		LastDay: number, -- Rewards.dayNumber of the last daily claim (0 = never)
		Streak: number, -- days in a row, as of LastDay
	},
}

export type Lock = { Job: string, At: number }
export type Record = { Data: Saved, Lock: Lock? }

local SaveData = {}

SaveData.VERSION = 1
SaveData.AUTOSAVE_SECONDS = 60
SaveData.LOCK_STALE = 60 * 5

local MAX_NUMBER = 1e15

function SaveData.empty(): Saved
	return {
		Version = SaveData.VERSION,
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
		Forge = { Owned = {}, Equipped = nil },
		Materials = {},
		Daily = { LastDay = 0, Streak = 0 },
	}
end

-- Older saves are upgraded one version at a time. Add a step here whenever
-- the shape changes, e.g. MIGRATIONS[1] = function(data) ... return data end
local MIGRATIONS: { [number]: (any) -> any } = {}

local function count(value: unknown, max: number): number
	if typeof(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value :: number), 0, max)
end

local function threshold(value: unknown, fallback: number): number
	if typeof(value) ~= "number" or value ~= value or value < 0 or value > MAX_NUMBER then
		return fallback
	end
	return value :: number
end

-- Turns whatever was in the DataStore into a clean, current Saved. Unknown
-- Brainrots or gauntlets (renamed or removed since the save) are dropped.
function SaveData.fromStored(raw: unknown): Saved
	local data = SaveData.empty()
	if type(raw) ~= "table" then
		return data
	end
	local source: any = raw
	local version = if typeof(source.Version) == "number" then source.Version else 1
	if version > SaveData.VERSION then
		error("save is from a newer version of the game (" .. tostring(version) .. ")")
	end
	while version < SaveData.VERSION do
		local step = MIGRATIONS[version]
		if not step then
			error("no migration from save version " .. tostring(version))
		end
		source = step(source)
		version += 1
	end

	data.RollCount = count(source.RollCount, MAX_NUMBER)
	data.Cash = count(source.Cash, MAX_NUMBER)
	data.StorageLevel = count(source.StorageLevel, Storage.MAX_LEVEL)
	if type(source.Inventory) == "table" then
		for id, copies in source.Inventory do
			if type(id) == "string" and BrainrotData.ById[id] then
				local n = count(copies, MAX_NUMBER)
				if n > 0 then
					data.Inventory[id] = n
				end
			end
		end
	end
	if type(source.Equipped) == "string" and data.Inventory[source.Equipped] then
		data.Equipped = source.Equipped
	end
	local settings = source.Settings
	if type(settings) == "table" then
		data.Settings.AutoRoll = settings.AutoRoll == true
		data.Settings.QuickRoll = settings.QuickRoll == true
		data.Settings.AutoSkipBelow = threshold(settings.AutoSkipBelow, 0)
		data.Settings.AutoEquipAbove = threshold(settings.AutoEquipAbove, 1)
	end
	local forge = source.Forge
	if type(forge) == "table" then
		local seen: { [string]: boolean } = {}
		if type(forge.Owned) == "table" then
			for _, key in forge.Owned do
				if type(key) == "string" and Forge.ByKey[key] and not seen[key] then
					seen[key] = true
					table.insert(data.Forge.Owned, key)
				end
			end
		end
		if type(forge.Equipped) == "string" and seen[forge.Equipped] then
			data.Forge.Equipped = forge.Equipped
		end
	end
	if type(source.Materials) == "table" then
		for key, n in source.Materials do
			if type(key) == "string" and Materials.ByKey[key] then
				local amount = count(n, Materials.MAX)
				if amount > 0 then
					data.Materials[key] = amount
				end
			end
		end
	end
	local daily = source.Daily
	if type(daily) == "table" then
		data.Daily.LastDay = count(daily.LastDay, MAX_NUMBER)
		data.Daily.Streak = count(daily.Streak, 1e6)
	end
	return data
end

-- Can this server take the save? Returns "ok" or "locked".
function SaveData.canClaim(record: unknown, job: string, now: number): "ok" | "locked"
	if type(record) ~= "table" then
		return "ok"
	end
	local lock = (record :: any).Lock
	if type(lock) ~= "table" or lock.Job == job then
		return "ok"
	end
	local at = if typeof(lock.At) == "number" then lock.At else 0
	if now - at >= SaveData.LOCK_STALE then
		return "ok"
	end
	return "locked"
end

-- The record to write on join: the cleaned-up save, locked to this server.
function SaveData.claim(record: unknown, job: string, now: number): Record
	local data = if type(record) == "table" then SaveData.fromStored((record :: any).Data) else SaveData.empty()
	return { Data = data, Lock = { Job = job, At = now } }
end

-- The record to write on autosave (release = false) or leave (release = true).
-- Returns nil if another server has taken the save over, so we don't stomp it.
function SaveData.commit(record: unknown, data: Saved, job: string, now: number, release: boolean): Record?
	if type(record) == "table" then
		local lock = (record :: any).Lock
		if type(lock) == "table" and lock.Job ~= job then
			return nil
		end
	end
	return { Data = data, Lock = if release then nil else { Job = job, At = now } }
end

return SaveData
