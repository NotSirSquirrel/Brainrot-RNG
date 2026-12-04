--!strict
--[[
	Forge
	The blacksmith's gauntlets: permanent luck you forge by melting down
	Brainrots you rolled. Pure data and maths, shared by the server (which
	decides) and the client (which shows prices), and tested in Lune.

	Each gauntlet costs a number of Brainrots of given tiers. Paying spends
	the commonest Brainrots of each tier first, and never your last copy of
	the one you have equipped. Only one gauntlet is worn at a time; you keep
	every gauntlet you forge and can swap between them.
]]

local BrainrotData = require(script.Parent.BrainrotData)

export type Cost = { [string]: number } -- tier name -> how many

export type Gauntlet = {
	Key: string,
	Name: string,
	Luck: number, -- additive luck while worn
	Color: Color3,
	Cost: Cost,
	Order: number,
}

local Forge = {}

Forge.GEAR_SLOT = "Gauntlet"

-- Tiers in the order prices are shown.
local TIER_ORDER: { string } = { "Common", "Uncommon", "Epic", "Legendary", "Mythic", "Transcendent" }
Forge.TIER_ORDER = TIER_ORDER

Forge.GAUNTLETS = {
	{ Key = "Iron", Name = "Iron Gauntlet", Luck = 0.15, Color = Color3.fromRGB(176, 184, 196), Cost = { Common = 15 }, Order = 1 },
	{ Key = "Gold", Name = "Gold Gauntlet", Luck = 0.3, Color = Color3.fromRGB(255, 200, 61), Cost = { Common = 30, Uncommon = 8 }, Order = 2 },
	{ Key = "Sigma", Name = "Sigma Gauntlet", Luck = 0.6, Color = Color3.fromRGB(86, 242, 138), Cost = { Uncommon = 20, Epic = 3 }, Order = 3 },
	{ Key = "Rizz", Name = "Rizz Gauntlet", Luck = 1.0, Color = Color3.fromRGB(180, 107, 255), Cost = { Epic = 8, Legendary = 1 }, Order = 4 },
	{ Key = "Skibidi", Name = "Skibidi Gauntlet", Luck = 2.0, Color = Color3.fromRGB(255, 61, 127), Cost = { Legendary = 3, Mythic = 1 }, Order = 5 },
} :: { Gauntlet }

Forge.ByKey = {} :: { [string]: Gauntlet }
for _, gauntlet in Forge.GAUNTLETS do
	Forge.ByKey[gauntlet.Key] = gauntlet
end

-- How many Brainrots of each tier the inventory holds (minus a kept copy).
function Forge.countByTier(inventory: { [string]: number }, keep: string?): { [string]: number }
	local counts: { [string]: number } = {}
	for id, copies in inventory do
		local item = BrainrotData.ById[id]
		if item and copies > 0 then
			local usable = if id == keep then copies - 1 else copies
			counts[item.Tier] = (counts[item.Tier] or 0) + math.max(0, usable)
		end
	end
	return counts
end

-- What to melt down to pay `cost`: id -> copies. Nil if you can't afford it.
-- Spends the commonest Brainrots of each tier first and never the last copy
-- of `keep` (the equipped one).
function Forge.payPlan(inventory: { [string]: number }, cost: Cost, keep: string?): { [string]: number }?
	local plan: { [string]: number } = {}
	for tier, needed in cost do
		local candidates: { BrainrotData.Brainrot } = {}
		for id, copies in inventory do
			local item = BrainrotData.ById[id]
			if item and item.Tier == tier and copies > 0 then
				table.insert(candidates, item)
			end
		end
		table.sort(candidates, function(a, b)
			if a.Rarity ~= b.Rarity then
				return a.Rarity < b.Rarity
			end
			return a.Id < b.Id
		end)
		local left = needed
		for _, item in candidates do
			if left <= 0 then
				break
			end
			local copies = inventory[item.Id]
			local usable = if item.Id == keep then copies - 1 else copies
			local take = math.min(left, math.max(0, usable))
			if take > 0 then
				plan[item.Id] = take
				left -= take
			end
		end
		if left > 0 then
			return nil
		end
	end
	return plan
end

function Forge.canAfford(inventory: { [string]: number }, cost: Cost, keep: string?): boolean
	return Forge.payPlan(inventory, cost, keep) ~= nil
end

-- "15 Common + 8 Uncommon"
function Forge.costText(cost: Cost): string
	local parts: { string } = {}
	for _, tier in TIER_ORDER do
		local n = cost[tier]
		if n then
			table.insert(parts, n .. " " .. tier)
		end
	end
	return table.concat(parts, " + ")
end

return Forge
