--!strict
--[[
	Forge
	The blacksmith's gauntlets: permanent luck you forge by melting down
	Brainrots you rolled. Pure data and maths, shared by the server (which
	decides) and the client (which shows prices), and tested in Lune.

	Each gauntlet costs a number of Brainrots of given tiers, and the better
	ones also need materials found around the map (Shared/Materials). Paying spends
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
	Materials: { [string]: number }?, -- material key -> how many (Shared/Materials)
	Order: number,
}

local Forge = {}

Forge.GEAR_SLOT = "Gauntlet"

-- Tiers in the order prices are shown.
local TIER_ORDER: { string } = { "Common", "Uncommon", "Epic", "Legendary", "Mythic", "Transcendent" }
Forge.TIER_ORDER = TIER_ORDER

Forge.GAUNTLETS = {
	{ Key = "Iron", Name = "Iron Gauntlet", Luck = 0.15, Color = Color3.fromRGB(176, 184, 196), Cost = { Common = 15 }, Order = 1 },
	{ Key = "Gold", Name = "Gold Gauntlet", Luck = 0.3, Color = Color3.fromRGB(255, 200, 61), Cost = { Common = 30, Uncommon = 5 }, Materials = { Scrap = 5 }, Order = 2 },
	{ Key = "Blossom", Name = "Blossom Gauntlet", Luck = 0.45, Color = Color3.fromRGB(255, 150, 200), Cost = { Uncommon = 12 }, Materials = { Petal = 6, Scrap = 4 }, Order = 3 },
	{ Key = "Sigma", Name = "Sigma Gauntlet", Luck = 0.6, Color = Color3.fromRGB(86, 242, 138), Cost = { Uncommon = 20, Epic = 3 }, Materials = { Scrap = 10, Corn = 4 }, Order = 4 },
	{ Key = "Crystal", Name = "Crystal Gauntlet", Luck = 0.8, Color = Color3.fromRGB(190, 130, 255), Cost = { Epic = 5 }, Materials = { Crystal = 8, SeaGlass = 3 }, Order = 5 },
	{ Key = "Rizz", Name = "Rizz Gauntlet", Luck = 1.0, Color = Color3.fromRGB(180, 107, 255), Cost = { Epic = 8, Legendary = 1 }, Materials = { Petal = 10, Star = 2 }, Order = 6 },
	{ Key = "Ohio", Name = "Ohio Gauntlet", Luck = 1.25, Color = Color3.fromRGB(230, 70, 60), Cost = { Epic = 10, Legendary = 2 }, Materials = { Corn = 15, CaveGem = 2 }, Order = 7 },
	{ Key = "Lava", Name = "Lava Gauntlet", Luck = 1.5, Color = Color3.fromRGB(255, 110, 40), Cost = { Legendary = 3 }, Materials = { Ember = 6, Scrap = 20 }, Order = 8 },
	{ Key = "Skibidi", Name = "Skibidi Gauntlet", Luck = 2.0, Color = Color3.fromRGB(255, 61, 127), Cost = { Legendary = 3, Mythic = 1 }, Materials = { Ember = 4, Star = 4, SeaGlass = 6 }, Order = 9 },
	{ Key = "Sky", Name = "Sky Gauntlet", Luck = 2.5, Color = Color3.fromRGB(150, 210, 255), Cost = { Legendary = 5, Mythic = 1 }, Materials = { Feather = 6, Crystal = 15 }, Order = 10 },
	{ Key = "Wish", Name = "Wishing Gauntlet", Luck = 3.0, Color = Color3.fromRGB(255, 215, 90), Cost = { Mythic = 2 }, Materials = { WishCoin = 6, CaveGem = 5, Petal = 15 }, Order = 11 },
	{ Key = "Cosmic", Name = "Cosmic Gauntlet", Luck = 4.0, Color = Color3.fromRGB(70, 230, 255), Cost = { Legendary = 8, Mythic = 3 }, Materials = { Feather = 10, WishCoin = 10, Ember = 10, CaveGem = 8, Star = 6, Crystal = 20 }, Order = 12 },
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

-- Brainrots and materials both: the whole recipe.
function Forge.canForge(inventory: { [string]: number }, materials: { [string]: number }, gauntlet: Gauntlet, keep: string?): boolean
	if gauntlet.Materials then
		for key, need in gauntlet.Materials do
			if (materials[key] or 0) < need then
				return false
			end
		end
	end
	return Forge.canAfford(inventory, gauntlet.Cost, keep)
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
