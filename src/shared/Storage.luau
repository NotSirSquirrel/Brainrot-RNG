--!strict
--[[
	Storage
	How many Brainrots you can keep, what more room costs, and what a
	Brainrot sells for. Shared so the server decides and the inventory window
	shows the same numbers.

	  Slots     each different Brainrot takes one slot; copies stack free.
	            30 to start, +10 per upgrade (25 upgrades), +50 with Storage+.
	  Selling   deleting a Brainrot sells it for cash. Auto-delete (in
	            Settings) sells rolls below the rarity you pick, and a new
	            Brainrot that doesn't fit when storage is full is sold too, so
	            rolling never stops.
	  Upgrades  cost cash: 250, then 1.6x more each time.
]]

local BrainrotData = require(script.Parent.BrainrotData)
local Gamepasses = require(script.Parent.Gamepasses)

type Brainrot = BrainrotData.Brainrot

local Storage = {}

Storage.BASE_SLOTS = 30
Storage.SLOTS_PER_LEVEL = 10
Storage.MAX_LEVEL = 25
Storage.PASS_SLOTS = Gamepasses.STORAGE_PLUS_SLOTS

-- Choices offered in Settings for auto-delete (0 = off): rolls rarer than 1 in N are kept, the rest sold.
Storage.AUTO_DELETE_CHOICES = { 0, 10, 100, 1_000, 10_000, 100_000, 1_000_000 } :: { number }

function Storage.slots(level: number, hasPass: boolean): number
	return Storage.BASE_SLOTS + level * Storage.SLOTS_PER_LEVEL + (if hasPass then Storage.PASS_SLOTS else 0)
end

function Storage.upgradeCost(level: number): number
	return math.floor(250 * 1.6 ^ level)
end

-- Cash for one copy: grows with the square root of the rarity.
-- 1 in 2 sells for $1, 1 in 100 for $5, 1 in 10,000 for $50, 1 in a million for $500.
function Storage.sellValue(item: Brainrot): number
	return math.max(1, math.floor(math.sqrt(item.Rarity) / 2))
end

-- Different Brainrots held (each takes a slot).
function Storage.used(inventory: { [string]: number }): number
	local count = 0
	for _, copies in inventory do
		if copies > 0 then
			count += 1
		end
	end
	return count
end

-- "1 in 1,000", "1 in 2.5M"
function Storage.oddsText(rarity: number): string
	if rarity >= 1e9 then
		return string.format("1 in %gB", math.floor(rarity / 1e7) / 100)
	elseif rarity >= 1e6 then
		return string.format("1 in %gM", math.floor(rarity / 1e4) / 100)
	end
	local text = tostring(math.floor(rarity))
	local formatted = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return "1 in " .. formatted
end

-- "$1,234" / "$1.2M"
function Storage.cashText(amount: number): string
	if amount >= 1e6 then
		return string.format("$%gM", math.floor(amount / 1e4) / 100)
	end
	local text = tostring(math.floor(amount))
	local formatted = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return "$" .. formatted
end

return Storage
