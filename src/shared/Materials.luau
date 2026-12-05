--!strict
--[[
	Materials
	Things you pick up around the map and take to the Forge. Each material
	lives in one part of the island, so the better gauntlets send you
	exploring: crystals in the Crystal Grove, petals in the Blossom Garden,
	embers on the Hard Obby over the lava, feathers on the Sky Perch...

	Every spot is collected by walking into it. It then disappears for you
	(only you) and grows back after Respawn seconds. Pure data, shared by the
	server (MaterialService) and the client, and tested in Lune.
]]

local MapLayout = require(script.Parent.MapLayout)

export type Material = {
	Key: string,
	Name: string,
	Where: string, -- shown in the Forge window
	Color: Color3,
	Look: "Scrap" | "Petal" | "Shard" | "Glass" | "Corn" | "Ember" | "Star" | "Feather" | "Gem" | "Coin",
	Respawn: number, -- seconds before the same spot can be collected again
	Order: number,
}

export type Spot = {
	Id: string, -- "<Key>_<n>", stable so cooldowns survive a rebuild
	Material: string,
	Position: Vector3, -- centre of the floating pickup
}

local Materials = {}

Materials.MAX = 9999 -- most of one material a player can hold

Materials.LIST = {
	{ Key = "Scrap", Name = "Scrap Metal", Where = "West meadow and the paths", Color = Color3.fromRGB(170, 176, 186), Look = "Scrap", Respawn = 60, Order = 1 },
	{ Key = "Petal", Name = "Blossom Petal", Where = "Blossom Garden", Color = Color3.fromRGB(255, 150, 200), Look = "Petal", Respawn = 90, Order = 2 },
	{ Key = "Corn", Name = "Ohio Corn", Where = "Round the pond", Color = Color3.fromRGB(255, 215, 70), Look = "Corn", Respawn = 90, Order = 3 },
	{ Key = "Crystal", Name = "Crystal Shard", Where = "Crystal Grove", Color = Color3.fromRGB(190, 130, 255), Look = "Shard", Respawn = 120, Order = 4 },
	{ Key = "SeaGlass", Name = "Sea Glass", Where = "Lighthouse Point", Color = Color3.fromRGB(90, 220, 210), Look = "Glass", Respawn = 120, Order = 5 },
	{ Key = "Star", Name = "Obby Star", Where = "End of the Easy Obby", Color = Color3.fromRGB(255, 240, 120), Look = "Star", Respawn = 180, Order = 6 },
	{ Key = "Ember", Name = "Lava Ember", Where = "Hard Obby, over the lava", Color = Color3.fromRGB(255, 110, 40), Look = "Ember", Respawn = 180, Order = 7 },
	{ Key = "CaveGem", Name = "Cave Gem", Where = "Inside the Hidden Cave", Color = Color3.fromRGB(80, 255, 160), Look = "Gem", Respawn = 240, Order = 8 },
	{ Key = "Feather", Name = "Sky Feather", Where = "Top of the Sky Perch", Color = Color3.fromRGB(150, 210, 255), Look = "Feather", Respawn = 240, Order = 9 },
	{ Key = "WishCoin", Name = "Wish Coin", Where = "Down the Wishing Well", Color = Color3.fromRGB(255, 200, 60), Look = "Coin", Respawn = 300, Order = 10 },
} :: { Material }

Materials.ByKey = {} :: { [string]: Material }
for _, material in Materials.LIST do
	Materials.ByKey[material.Key] = material
end

---------------------------------------------------------------------------
-- Spots
---------------------------------------------------------------------------

local spots: { Spot } = {}
local counts: { [string]: number } = {}

local function add(key: string, position: Vector3)
	counts[key] = (counts[key] or 0) + 1
	table.insert(spots, { Id = key .. "_" .. counts[key], Material = key, Position = position })
end

-- `count` spots evenly round a circle, `height` above the ground.
local function ring(key: string, center: Vector3, radius: number, count: number, height: number, turn: number?)
	for i = 1, count do
		local angle = (i - 1) / count * math.pi * 2 + (turn or 0)
		add(key, Vector3.new(center.X + math.cos(angle) * radius, center.Y + height, center.Z + math.sin(angle) * radius))
	end
end

-- Scrap: dotted along the west meadow, the forge yard and the quiet corners.
for _, at in {
	Vector3.new(-44, 0, -7),
	Vector3.new(-78, 0, -8),
	Vector3.new(-104, 0, 9),
	Vector3.new(-48, 0, 40),
	Vector3.new(-26, 0, -52),
	Vector3.new(58, 0, 24),
	Vector3.new(24, 0, 84),
	Vector3.new(-72, 0, 52),
} do
	add("Scrap", at + Vector3.new(0, 2.2, 0))
end

local area = MapLayout.AreaByKey
ring("Petal", area.BlossomGarden.Center, 11, 6, 2.4, 0.3)
ring("Crystal", area.CrystalGrove.Center, 12, 5, 2.6, 0.6)
ring("SeaGlass", area.Lighthouse.Center, 10, 4, 2.2, 0.2)
ring("Corn", MapLayout.POND.Center, MapLayout.POND.Radius + 6, 6, 2.4, 0.5)

-- The obbies reward the climb.
do
	local easy = MapLayout.ObbyByKey.Easy
	local top = easy.Finish.Position + Vector3.new(0, easy.Finish.Size.Y / 2, 0)
	for _, offset in { Vector3.new(-4, 0, -4), Vector3.new(4, 0, -4), Vector3.new(0, 0, 4) } do
		add("Star", top + offset + Vector3.new(0, 2.2, 0))
	end
	local hard = MapLayout.ObbyByKey.Hard
	for _, index in { 9, 19 } do
		local platform = hard.Platforms[index]
		if platform then
			add("Ember", platform.Position + Vector3.new(0, platform.Size.Y / 2 + 2.2, 0))
		end
	end
	local finish = hard.Finish.Position + Vector3.new(0, hard.Finish.Size.Y / 2, 0)
	for _, offset in { Vector3.new(-4, 0, -4), Vector3.new(4, 0, 4) } do
		add("Ember", finish + offset + Vector3.new(0, 2.2, 0))
	end
end

-- The secrets hide the rarest ones.
do
	local cave = MapLayout.CAVE.Center
	for _, offset in { Vector3.new(4, 0, -5), Vector3.new(4, 0, 5) } do
		add("CaveGem", cave + offset + Vector3.new(0, 2.4, 0))
	end
	local island = MapLayout.PERCH_ISLAND
	local perchTop = island.Position + Vector3.new(0, island.Size.Y / 2, 0)
	for _, offset in { Vector3.new(-2.5, 0, 2.5), Vector3.new(2.5, 0, 2.5) } do
		add("Feather", perchTop + offset + Vector3.new(0, 2.2, 0))
	end
	local room = MapLayout.UNDER_ROOM
	for _, offset in { Vector3.new(-7, 0, 5), Vector3.new(7, 0, 5) } do
		add("WishCoin", room + offset + Vector3.new(0, 2.4, 0))
	end
end

Materials.SPOTS = spots
Materials.SpotById = {} :: { [string]: Spot }
for _, spot in spots do
	Materials.SpotById[spot.Id] = spot
end

---------------------------------------------------------------------------
-- Maths
---------------------------------------------------------------------------

export type Bag = { [string]: number } -- material key -> how many

-- True if `bag` holds at least `cost` of every material.
function Materials.has(bag: Bag, cost: Bag?): boolean
	if not cost then
		return true
	end
	for key, need in cost do
		if (bag[key] or 0) < need then
			return false
		end
	end
	return true
end

-- Seconds until a spot collected at `collectedAt` can be collected again (0 = ready).
function Materials.cooldownLeft(spot: Spot, collectedAt: number?, now: number): number
	if not collectedAt then
		return 0
	end
	local material = Materials.ByKey[spot.Material]
	local respawn = if material then material.Respawn else 60
	return math.max(0, collectedAt + respawn - now)
end

-- "5 Scrap Metal + 2 Lava Ember", in material order.
function Materials.costText(cost: Bag?): string
	local parts: { string } = {}
	if cost then
		for _, material in Materials.LIST do
			local n = cost[material.Key]
			if n then
				table.insert(parts, n .. " " .. material.Name)
			end
		end
	end
	return table.concat(parts, " + ")
end

return Materials
