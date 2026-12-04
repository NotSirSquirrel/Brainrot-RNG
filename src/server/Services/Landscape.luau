--!strict
--[[
	Landscape
	Makes the hub island look like somewhere you want to be, from
	Shared/MapLayout (MapService calls it while building the map):

	  Terrain     a grass island with a sandy beach, the ocean all round,
	              rolling hills, and a pond with a little dock and lily pads
	  Plaza       stone arches over each path, benches, flower planters and
	              coloured rings in the paving
	  Nature      fuller trees (round and pine) and hundreds of flowers,
	              bushes, rocks and mushrooms, scattered the same way every time
	  Sky         soft clouds, bloom, sun rays and warm colour grading

	Decorations you can walk through carry the "Decor" attribute (the map
	checks allow those to have no collision).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local MapLayout = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapLayout"))

local Landscape = {}

local GRASS = Color3.fromRGB(104, 178, 80)
local SAND = Color3.fromRGB(236, 214, 160)
local STONE = Color3.fromRGB(196, 190, 200)
local DARK_STONE = Color3.fromRGB(120, 114, 128)
local WOOD = Color3.fromRGB(122, 84, 52)
local GOLD = Color3.fromRGB(255, 200, 80)

local LEAF_GREENS = {
	Color3.fromRGB(70, 160, 76),
	Color3.fromRGB(92, 182, 84),
	Color3.fromRGB(58, 140, 70),
	Color3.fromRGB(120, 190, 90),
}
local FLOWER_COLORS = {
	Color3.fromRGB(255, 110, 150),
	Color3.fromRGB(255, 220, 90),
	Color3.fromRGB(170, 120, 255),
	Color3.fromRGB(120, 200, 255),
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(255, 150, 80),
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Walk-through decoration.
local function deco(p: Part): Part
	p:SetAttribute("Decor", true)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function column(parent: Instance, name: string, base: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material?): Part
	return part(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		material,
		Enum.PartType.Cylinder
	)
end

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function pick<T>(list: { T }, seed: number): T
	return list[(seed % #list) + 1]
end

local function light(parentPart: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = parentPart
end

---------------------------------------------------------------------------
-- Terrain
---------------------------------------------------------------------------

function Landscape.buildTerrain()
	local terrain = workspace.Terrain
	terrain:Clear()
	terrain:SetMaterialColor(Enum.Material.Grass, GRASS)
	terrain:SetMaterialColor(Enum.Material.Sand, SAND)
	terrain.WaterColor = Color3.fromRGB(40, 160, 200)
	terrain.WaterTransparency = 0.55
	terrain.WaterReflectance = 0.6
	terrain.WaterWaveSize = 0.18
	terrain.WaterWaveSpeed = 9

	-- Shorter grass blades (the property only exists in newer Studio versions).
	pcall(function()
		(terrain :: any).GrassLength = 0.45
	end)
	terrain:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(150, 142, 150))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(120, 96, 70))

	-- Ocean, then the beach rim, then the grass island on top (top at y = 0).
	-- The island is a square with rounded corners; the beach follows it.
	local water = MapLayout.WATER_HALF * 2
	terrain:FillBlock(CFrame.new(0, -14, 0), Vector3.new(water, 20, water), Enum.Material.Water)
	terrain:FillBlock(CFrame.new(0, -30, 0), Vector3.new(water, 12, water), Enum.Material.Sand)
	local function roundedSquare(half: number, radius: number, centerY: number, height: number, material: Enum.Material)
		local inner = half - radius
		terrain:FillBlock(CFrame.new(0, centerY, 0), Vector3.new(half * 2, height, inner * 2), material)
		terrain:FillBlock(CFrame.new(0, centerY, 0), Vector3.new(inner * 2, height, half * 2), material)
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				terrain:FillCylinder(CFrame.new(x * inner, centerY, z * inner), height, radius, material)
			end
		end
	end
	roundedSquare(MapLayout.SAND_HALF, MapLayout.CORNER_RADIUS + 20, -10, 16, Enum.Material.Sand)
	roundedSquare(MapLayout.GRASS_HALF, MapLayout.CORNER_RADIUS, -8, 16, Enum.Material.Grass)

	-- Hills
	for _, hill in MapLayout.HILLS do
		local sink = hill.Radius * (1 - MapLayout.HILL_RISE)
		terrain:FillBall(hill.Center - Vector3.new(0, sink, 0), hill.Radius, Enum.Material.Grass)
		-- A rocky cap on the bigger ones.
		if hill.Radius >= 44 then
			terrain:FillBall(hill.Center + Vector3.new(0, hill.Radius * MapLayout.HILL_RISE - 4, 0), 7, Enum.Material.Rock)
		end
	end

	-- Pond: sandy bowl with water.
	local pond = MapLayout.POND
	terrain:FillCylinder(CFrame.new(pond.Center + Vector3.new(0, -4, 0)), 8, pond.Radius + 3, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(pond.Center + Vector3.new(0, -3, 0)), 5, pond.Radius, Enum.Material.Water)

	-- Paint stone/earth under the plaza, paths and buildings so grass blades
	-- don't poke up through them: it looks much tidier.
	terrain:FillCylinder(CFrame.new(0, -2, 0), 4, MapLayout.PLAZA_RADIUS + 2, Enum.Material.Pavement)
	for _, path in MapLayout.PATHS do
		local from = Vector3.new(path.From.X, -2, path.From.Z)
		local to = Vector3.new(path.To.X, -2, path.To.Z)
		terrain:FillBlock(CFrame.lookAt((from + to) / 2, to), Vector3.new(path.Width + 2, 4, (to - from).Magnitude + 2), Enum.Material.Pavement)
	end
	local forge = MapLayout.FORGE
	terrain:FillCylinder(CFrame.new(forge.Center.X, -2, forge.Center.Z), 4, 14, Enum.Material.Ground)
	terrain:FillCylinder(CFrame.new(MapLayout.WELL.X, -2, MapLayout.WELL.Z), 4, MapLayout.WELL_RADIUS + 3, Enum.Material.Pavement)
	terrain:FillCylinder(CFrame.new(MapLayout.CAVE.Center.X, -2, MapLayout.CAVE.Center.Z), 4, 15, Enum.Material.Ground)
	for _, area in MapLayout.AREAS do
		local material = if area.Key == "BlossomGarden" then Enum.Material.Grass else Enum.Material.Ground
		terrain:FillCylinder(CFrame.new(area.Center.X, -2, area.Center.Z), 4, area.Radius * 0.55, material)
	end

	-- Soft clouds.
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.6
	clouds.Color = Color3.fromRGB(255, 255, 255)
	clouds.Parent = terrain

	-- The plain baseplate is no longer needed: hide it and let terrain carry you.
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Transparency = 1
		baseplate.CanCollide = false
		baseplate.CanQuery = false
		baseplate.CanTouch = false
	end
end

---------------------------------------------------------------------------
-- Pond dock and lily pads
---------------------------------------------------------------------------

local function buildPond(parent: Instance)
	local f = folder("Pond", parent)
	local pond = MapLayout.POND
	local c = pond.Center
	-- Dock out from the south bank.
	local dockStart = c + Vector3.new(0, 0, pond.Radius + 3)
	local length = 10
	part(f, "Dock", Vector3.new(4, 0.5, length), CFrame.new(dockStart + Vector3.new(0, 0.4, -length / 2)), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -1.7, 1.7 } do
		for _, z in { 0, -length / 2, -length + 0.5 } do
			column(f, "DockPost", dockStart + Vector3.new(x, -3, z), 4.2, 0.5, Color3.fromRGB(90, 62, 40), Enum.Material.Wood)
		end
	end
	for i = 1, 7 do
		local angle = i * 0.9
		local r = pond.Radius * (0.35 + (i % 3) * 0.18)
		local at = c + Vector3.new(math.cos(angle) * r, -0.35, math.sin(angle) * r)
		local pad = deco(part(f, "LilyPad", Vector3.new(0.15, 2.4, 2.4), CFrame.new(at) * CFrame.Angles(0, angle, math.pi / 2), Color3.fromRGB(70, 160, 70), Enum.Material.Grass, Enum.PartType.Cylinder))
		pad.Name = "LilyPad"
		if i % 2 == 1 then
			deco(part(f, "Flower", Vector3.one * 0.6, CFrame.new(at + Vector3.new(0.3, 0.3, 0.2)), Color3.fromRGB(255, 170, 210), Enum.Material.SmoothPlastic, Enum.PartType.Ball))
		end
	end
	-- Reeds round the edge.
	for i = 1, 16 do
		local angle = i / 16 * math.pi * 2 + 0.2
		if math.abs(math.sin(angle) - 1) > 0.15 then -- leave the dock clear
			local at = c + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (pond.Radius + 1)
			for k = 0, 2 do
				deco(part(f, "Reed", Vector3.new(0.2, 2.5 + k * 0.6, 0.2), CFrame.new(at + Vector3.new(k * 0.35 - 0.35, 1.2, 0)) * CFrame.Angles(0, 0, (k - 1) * 0.15), Color3.fromRGB(110, 150, 70), Enum.Material.Grass))
			end
		end
	end
end

---------------------------------------------------------------------------
-- Plaza dressing
---------------------------------------------------------------------------

local function arch(parent: Instance, center: Vector3, facing: Vector3, width: number)
	local right = Vector3.new(-facing.Z, 0, facing.X)
	local height = 13
	for _, side in { -1, 1 } do
		local base = center + right * side * (width / 2 + 1.5)
		part(parent, "ArchBase", Vector3.new(3.4, 1.4, 3.4), CFrame.new(base + Vector3.new(0, 0.7, 0)), DARK_STONE, Enum.Material.Slate)
		column(parent, "ArchPillar", base + Vector3.new(0, 1.4, 0), height - 1.4, 2.4, STONE, Enum.Material.Marble)
		local lantern = deco(part(parent, "ArchLantern", Vector3.new(1, 1.4, 1), CFrame.new(base + Vector3.new(0, height - 3, 0) - facing * 1.5), Color3.fromRGB(255, 214, 140), Enum.Material.Neon))
		light(lantern, Color3.fromRGB(255, 200, 130), 14, 1)
	end
	local span = width + 3 + 3.4
	part(parent, "ArchTop", Vector3.new(span, 1.6, 3), CFrame.lookAt(center + Vector3.new(0, height + 0.8, 0), center + Vector3.new(0, height + 0.8, 0) + right) * CFrame.Angles(0, math.pi / 2, 0), STONE, Enum.Material.Marble)
	part(parent, "ArchTrim", Vector3.new(span + 0.4, 0.4, 3.2), CFrame.lookAt(center + Vector3.new(0, height + 1.8, 0), center + Vector3.new(0, height + 1.8, 0) + right) * CFrame.Angles(0, math.pi / 2, 0), GOLD, Enum.Material.Metal)
	local gem = deco(part(parent, "ArchGem", Vector3.new(1.6, 1.6, 0.6), CFrame.lookAt(center + Vector3.new(0, height + 0.8, 0) - facing * 1.6, center + Vector3.new(0, height + 0.8, 0) - facing * 5) * CFrame.Angles(0, 0, math.pi / 4), Color3.fromRGB(190, 130, 255), Enum.Material.Neon))
	gem.Name = "ArchGem"
end

local function bench(parent: Instance, at: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(at, at + facing)
	part(parent, "BenchSeat", Vector3.new(6, 0.4, 1.8), cf * CFrame.new(0, 1.6, 0), WOOD, Enum.Material.WoodPlanks)
	part(parent, "BenchBack", Vector3.new(6, 1.6, 0.3), cf * CFrame.new(0, 2.6, 0.85) * CFrame.Angles(-0.15, 0, 0), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -2.5, 2.5 } do
		part(parent, "BenchLeg", Vector3.new(0.4, 1.4, 1.6), cf * CFrame.new(x, 0.7, 0), Color3.fromRGB(50, 46, 56), Enum.Material.Metal)
	end
end

local function planter(parent: Instance, at: Vector3, seed: number)
	column(parent, "Planter", at, 1.6, 5, DARK_STONE, Enum.Material.Brick)
	column(parent, "PlanterSoil", at + Vector3.new(0, 1.6, 0), 0.1, 4.4, Color3.fromRGB(90, 60, 40), Enum.Material.Ground)
	for i = 1, 7 do
		local angle = i * 0.9 + seed
		local r = if i == 7 then 0 else 1.4
		local stemAt = at + Vector3.new(math.cos(angle) * r, 1.6, math.sin(angle) * r)
		deco(part(parent, "Stem", Vector3.new(0.18, 1.4, 0.18), CFrame.new(stemAt + Vector3.new(0, 0.7, 0)), Color3.fromRGB(70, 140, 60)))
		deco(part(parent, "Bloom", Vector3.one * 0.9, CFrame.new(stemAt + Vector3.new(0, 1.5, 0)), pick(FLOWER_COLORS, seed + i), Enum.Material.SmoothPlastic, Enum.PartType.Ball))
	end
end

function Landscape.dressPlaza(parent: Instance)
	local f = folder("PlazaDecor", parent)
	-- Coloured rings in the paving.
	for _, ring in { { r = 30, c = Color3.fromRGB(230, 200, 140) }, { r = 29, c = STONE }, { r = 14, c = Color3.fromRGB(200, 150, 255) }, { r = 13, c = STONE } } do
		deco(column(f, "PavingRing", Vector3.new(0, MapLayout.PLAZA_TOP - 0.05, 0), 0.08, ring.r * 2, ring.c, Enum.Material.Slate))
	end
	-- An arch where each path leaves the plaza.
	for _, path in MapLayout.PATHS do
		if path.Arch then
			local facing = (path.To - path.From).Unit
			arch(f, path.From + Vector3.new(0, MapLayout.PLAZA_TOP, 0) - facing * 1, facing, path.Width)
		end
	end
	-- Benches facing the middle and planters between them.
	for i = 0, 3 do
		local angle = math.rad(45 + i * 90)
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		bench(f, dir * 27 + Vector3.new(0, MapLayout.PLAZA_TOP, 0), -dir)
		local side = Vector3.new(-dir.Z, 0, dir.X)
		planter(f, dir * 27 + side * 6 + Vector3.new(0, MapLayout.PLAZA_TOP, 0), i * 3)
		planter(f, dir * 27 - side * 6 + Vector3.new(0, MapLayout.PLAZA_TOP, 0), i * 3 + 1)
	end
	-- Bunting between the lamps: little flags on a line.
	local lamps = MapLayout.LAMPS
	for i, a in lamps do
		local b = lamps[(i % #lamps) + 1]
		local from, to = a + Vector3.new(0, 8.6, 0), b + Vector3.new(0, 8.6, 0)
		local flags = 8
		for k = 1, flags - 1 do
			local s = k / flags
			local sag = math.sin(s * math.pi) * 1.6
			local at = from:Lerp(to, s) - Vector3.new(0, sag, 0)
			local flag = deco(part(f, "Flag", Vector3.new(0.1, 1.2, 1.0), CFrame.lookAt(at, at + (to - from).Unit) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(0, -0.5, 0), pick(FLOWER_COLORS, i + k), Enum.Material.Fabric))
			flag.Name = "Flag"
		end
	end
end

---------------------------------------------------------------------------
-- Trees and scattered decorations
---------------------------------------------------------------------------

-- A full, round tree: trunk, branches and clustered leaf balls.
function Landscape.roundTree(parent: Instance, base: Vector3, scale: number, seed: number)
	column(parent, "Trunk", base, 7 * scale, 1.7 * scale, WOOD, Enum.Material.Wood)
	local green = pick(LEAF_GREENS, seed)
	local top = base + Vector3.new(0, 8 * scale, 0)
	part(parent, "Leaves", Vector3.one * 7.5 * scale, CFrame.new(top), green, Enum.Material.Grass, Enum.PartType.Ball)
	for k = 0, 3 do
		local angle = k * math.pi / 2 + seed
		local offset = Vector3.new(math.cos(angle) * 3 * scale, (k % 2) * 1.6 * scale - 0.8 * scale, math.sin(angle) * 3 * scale)
		part(parent, "Leaves", Vector3.one * (4.8 + (k % 2)) * scale, CFrame.new(top + offset), pick(LEAF_GREENS, seed + k + 1), Enum.Material.Grass, Enum.PartType.Ball)
	end
	part(parent, "Leaves", Vector3.one * 5 * scale, CFrame.new(top + Vector3.new(0, 3.2 * scale, 0)), green, Enum.Material.Grass, Enum.PartType.Ball)
	-- A few fruits.
	if seed % 3 == 0 then
		for k = 0, 2 do
			local angle = k * 2.1 + seed
			deco(part(parent, "Fruit", Vector3.one * 0.7 * scale, CFrame.new(top + Vector3.new(math.cos(angle) * 3.6 * scale, -1.5 * scale, math.sin(angle) * 3.6 * scale)), Color3.fromRGB(230, 60, 60), Enum.Material.SmoothPlastic, Enum.PartType.Ball))
		end
	end
end

-- A pine: trunk with stacked cones (cylinders narrowing upward).
function Landscape.pineTree(parent: Instance, base: Vector3, scale: number, seed: number)
	column(parent, "Trunk", base, 4 * scale, 1.3 * scale, WOOD, Enum.Material.Wood)
	local green = Color3.fromRGB(46, 120, 70):Lerp(pick(LEAF_GREENS, seed), 0.25)
	for k = 0, 3 do
		local width = (8 - k * 1.8) * scale
		column(parent, "Needles", base + Vector3.new(0, (3 + k * 2.6) * scale, 0), 3 * scale, width, green, Enum.Material.Grass)
	end
	part(parent, "Needles", Vector3.new(1.6, 2.2, 1.6) * scale, CFrame.new(base + Vector3.new(0, 14.6 * scale, 0)), green, Enum.Material.Grass, Enum.PartType.Ball)
end

local function flower(parent: Instance, at: Vector3, seed: number)
	local color = pick(FLOWER_COLORS, seed)
	for k = 0, (seed % 3) do
		local offset = Vector3.new(((seed + k * 7) % 5 - 2) * 0.45, 0, ((seed + k * 3) % 5 - 2) * 0.45)
		local height = 1 + ((seed + k) % 3) * 0.3
		deco(part(parent, "Stem", Vector3.new(0.16, height, 0.16), CFrame.new(at + offset + Vector3.new(0, height / 2, 0)), Color3.fromRGB(80, 150, 60)))
		deco(part(parent, "Bloom", Vector3.one * 0.7, CFrame.new(at + offset + Vector3.new(0, height + 0.15, 0)), color, Enum.Material.SmoothPlastic, Enum.PartType.Ball))
	end
end

local function bush(parent: Instance, at: Vector3, seed: number)
	local green = pick(LEAF_GREENS, seed)
	local size = 2.6 + (seed % 4) * 0.4
	deco(part(parent, "Bush", Vector3.one * size, CFrame.new(at + Vector3.new(0, size * 0.35, 0)), green, Enum.Material.Grass, Enum.PartType.Ball))
	deco(part(parent, "Bush", Vector3.one * size * 0.75, CFrame.new(at + Vector3.new(size * 0.45, size * 0.25, 0.3)), pick(LEAF_GREENS, seed + 1), Enum.Material.Grass, Enum.PartType.Ball))
	if seed % 2 == 0 then
		for k = 0, 2 do
			deco(part(parent, "Berry", Vector3.one * 0.35, CFrame.new(at + Vector3.new(math.cos(k * 2) * size * 0.42, size * 0.45, math.sin(k * 2) * size * 0.42)), pick(FLOWER_COLORS, seed + k), Enum.Material.SmoothPlastic, Enum.PartType.Ball))
		end
	end
end

local function rock(parent: Instance, at: Vector3, seed: number)
	local size = Vector3.new(2.4 + seed % 3, 1.4 + (seed % 2), 2 + (seed % 4) * 0.5)
	local cf = CFrame.new(at + Vector3.new(0, size.Y * 0.3, 0)) * CFrame.Angles(0.2, seed, 0.15)
	part(parent, "Rock", size, cf, Color3.fromRGB(130, 128, 136):Lerp(Color3.fromRGB(100, 96, 90), (seed % 5) / 5), Enum.Material.Slate)
	if seed % 2 == 1 then
		deco(part(parent, "Moss", Vector3.new(size.X * 0.7, 0.2, size.Z * 0.7), cf * CFrame.new(0, size.Y / 2, 0), Color3.fromRGB(90, 150, 70), Enum.Material.Grass))
	end
end

local function mushroom(parent: Instance, at: Vector3, seed: number)
	for k = 0, 1 + seed % 2 do
		local offset = Vector3.new(k * 0.9 - 0.5, 0, (k % 2) * 0.7)
		local height = 1.2 + k * 0.4
		deco(part(parent, "MushroomStem", Vector3.new(height, 0.5, 0.5), CFrame.new(at + offset + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(245, 235, 215), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder))
		local capColor = if seed % 2 == 0 then Color3.fromRGB(220, 50, 50) else Color3.fromRGB(240, 150, 60)
		local cap = Instance.new("Part")
		cap.Name = "MushroomCap"
		cap.Size = Vector3.new(1.6, 0.8, 1.6)
		cap.CFrame = CFrame.new(at + offset + Vector3.new(0, height + 0.1, 0))
		cap.Color = capColor
		cap.Anchored = true
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = cap
		cap.Parent = parent
		deco(cap)
		for d = 0, 2 do
			local angle = d * 2.1 + seed
			deco(part(parent, "MushroomDot", Vector3.one * 0.25, CFrame.new(at + offset + Vector3.new(math.cos(angle) * 0.45, height + 0.42, math.sin(angle) * 0.45)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Ball))
		end
	end
end

function Landscape.scatter(parent: Instance)
	local f = folder("Nature", parent)
	for _, decor in MapLayout.DECOR do
		local at = decor.Position
		if decor.Kind == "Flower" then
			flower(f, at, decor.Seed)
		elseif decor.Kind == "Bush" then
			bush(f, at, decor.Seed)
		elseif decor.Kind == "Rock" then
			rock(f, at, decor.Seed)
		elseif decor.Kind == "Mushroom" then
			mushroom(f, at, decor.Seed)
		elseif decor.Kind == "Tree" then
			if decor.Seed % 2 == 0 then
				Landscape.pineTree(f, at, 1 + (decor.Seed % 5) / 10, decor.Seed)
			else
				Landscape.roundTree(f, at, 1 + (decor.Seed % 5) / 10, decor.Seed)
			end
		end
	end
	buildPond(f)
end

---------------------------------------------------------------------------
-- Cool areas
---------------------------------------------------------------------------

-- A wooden sign with the area's name on both sides.
local function areaSign(parent: Instance, at: Vector3, facing: Vector3, title: string, color: Color3)
	column(parent, "SignPost", at, 5, 0.5, WOOD, Enum.Material.Wood)
	local board = part(parent, "SignBoard", Vector3.new(7, 1.8, 0.35), CFrame.lookAt(at + Vector3.new(0, 4.6, 0), at + Vector3.new(0, 4.6, 0) + facing), WOOD, Enum.Material.WoodPlanks)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.2
		gui.Parent = board
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.Font = Enum.Font.FredokaOne
		text.TextScaled = true
		text.Text = title
		text.TextColor3 = color
		text.TextStrokeTransparency = 0.3
		text.Parent = gui
	end
end

local function spin(p: BasePart, speed: number)
	p:SetAttribute("SpinSpeed", speed)
	CollectionService:AddTag(p, "MapSpin")
end

local function crystal(parent: Instance, at: Vector3, height: number, tilt: number, turn: number, color: Color3)
	local width = height * 0.32
	local cf = CFrame.new(at) * CFrame.Angles(0, turn, tilt)
	part(parent, "Crystal", Vector3.new(width, height, width), cf * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, math.pi / 4, 0), color, Enum.Material.Neon).CanCollide = true
	-- Pointed tip: two wedges back to back.
	for _, side in { 0, math.pi } do
		local tip = Instance.new("WedgePart")
		tip.Name = "CrystalTip"
		tip.Size = Vector3.new(width, width * 0.9, width / 2)
		tip.CFrame = cf * CFrame.new(0, height + width * 0.45, 0) * CFrame.Angles(0, math.pi / 4 + side, 0) * CFrame.new(0, 0, width / 4)
		tip.Color = color:Lerp(Color3.new(1, 1, 1), 0.3)
		tip.Material = Enum.Material.Neon
		tip.Anchored = true
		tip.CanCollide = false
		tip:SetAttribute("Decor", true)
		tip.Parent = parent
	end
end

local function buildCrystalGrove(parent: Instance, area: any)
	local f = folder("CrystalGrove", parent)
	local c = area.Center
	local colors = { Color3.fromRGB(140, 90, 255), Color3.fromRGB(90, 210, 255), Color3.fromRGB(220, 120, 255) }
	-- Round stone floor and a ring of standing stones.
	column(f, "GroveFloor", c - Vector3.new(0, 0.9, 0), 1, area.Radius * 1.1, Color3.fromRGB(70, 66, 90), Enum.Material.Slate)
	for i = 0, 7 do
		local angle = i / 8 * math.pi * 2
		local at = c + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (area.Radius - 2)
		part(f, "StandingStone", Vector3.new(2.6, 7 + (i % 3), 1.6), CFrame.lookAt(at + Vector3.new(0, 3.5, 0), c + Vector3.new(0, 3.5, 0)), Color3.fromRGB(110, 106, 120), Enum.Material.Slate)
		local rune = deco(part(f, "Rune", Vector3.new(0.8, 0.8, 0.1), CFrame.lookAt(at + Vector3.new(0, 4.5, 0), c + Vector3.new(0, 4.5, 0)) * CFrame.new(0, 0, -0.85), pick(colors, i), Enum.Material.Neon))
		rune.Name = "Rune"
	end
	-- The big cluster in the middle, and smaller ones around.
	crystal(f, c, 11, 0, 0, colors[1])
	for k = 0, 4 do
		local angle = k * 1.26 + 0.3
		crystal(f, c + Vector3.new(math.cos(angle) * 2.4, 0, math.sin(angle) * 2.4), 5 + (k % 3) * 1.5, 0.35, -angle, pick(colors, k + 1))
	end
	for k = 0, 9 do
		local angle = k * 0.63 + 0.2
		local r = 6 + (k % 3) * 3
		crystal(f, c + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r), 1.5 + (k % 4) * 0.7, 0.25, angle, pick(colors, k))
	end
	local core = deco(part(f, "GroveGlow", Vector3.one, CFrame.new(c + Vector3.new(0, 6, 0)), colors[1], Enum.Material.Neon))
	core.Transparency = 1
	light(core, Color3.fromRGB(170, 120, 255), 40, 2.5)
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Color = ColorSequence.new(Color3.fromRGB(190, 150, 255), Color3.fromRGB(120, 220, 255))
	motes.LightEmission = 1
	motes.Size = NumberSequence.new(0.6, 0)
	motes.Lifetime = NumberRange.new(2, 4)
	motes.Rate = 14
	motes.Speed = NumberRange.new(1, 3)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Parent = core
	local towardPlaza = (Vector3.zero - c).Unit
	areaSign(f, c + towardPlaza * (area.Radius + 3), towardPlaza, "Crystal Grove", Color3.fromRGB(200, 160, 255))
end

local function buildLighthouse(parent: Instance, area: any)
	local f = folder("Lighthouse", parent)
	local c = area.Center
	local white = Color3.fromRGB(245, 245, 240)
	local red = Color3.fromRGB(210, 50, 50)
	-- Rocky base and striped tower.
	column(f, "LighthouseBase", c, 3, 14, Color3.fromRGB(120, 116, 112), Enum.Material.Slate)
	local stripes = 6
	for i = 0, stripes - 1 do
		local diameter = 9 - i * 0.6
		column(f, "Tower", c + Vector3.new(0, 3 + i * 4.5, 0), 4.5, diameter, if i % 2 == 0 then white else red, Enum.Material.SmoothPlastic)
	end
	local top = 3 + stripes * 4.5
	column(f, "Gallery", c + Vector3.new(0, top, 0), 0.6, 9, Color3.fromRGB(50, 48, 56), Enum.Material.Metal)
	for i = 0, 11 do
		local angle = i / 12 * math.pi * 2
		column(f, "Railing", c + Vector3.new(math.cos(angle) * 4.2, top + 0.6, math.sin(angle) * 4.2), 1.6, 0.2, Color3.fromRGB(50, 48, 56), Enum.Material.Metal)
	end
	local glass = column(f, "LanternRoom", c + Vector3.new(0, top + 0.6, 0), 4, 5, Color3.fromRGB(200, 230, 255), Enum.Material.Glass)
	glass.Transparency = 0.5
	local lamp = deco(part(f, "Lamp", Vector3.one * 2.2, CFrame.new(c + Vector3.new(0, top + 2.6, 0)), Color3.fromRGB(255, 240, 170), Enum.Material.Neon, Enum.PartType.Ball))
	light(lamp, Color3.fromRGB(255, 230, 160), 40, 2)
	column(f, "Roof", c + Vector3.new(0, top + 4.6, 0), 1, 6, red, Enum.Material.Metal)
	column(f, "RoofTop", c + Vector3.new(0, top + 5.6, 0), 1, 3, red, Enum.Material.Metal)
	-- The sweeping beam: a long glowing bar through the lamp that turns.
	local beam = deco(part(f, "LightBeam", Vector3.new(60, 1.2, 1.2), CFrame.new(c + Vector3.new(0, top + 2.6, 0)), Color3.fromRGB(255, 245, 200), Enum.Material.Neon))
	beam.Transparency = 0.75
	spin(beam, 0.8)
	-- A door and a pier out to sea (west).
	part(f, "Door", Vector3.new(2.6, 4, 0.4), CFrame.lookAt(c + Vector3.new(0, 5, 0) + Vector3.new(4.6, 0, 0), c + Vector3.new(20, 5, 0)), WOOD, Enum.Material.WoodPlanks)
	local pierStart = Vector3.new(-MapLayout.GRASS_HALF + 4, 0, c.Z)
	local pierEnd = Vector3.new(-MapLayout.SAND_HALF - 18, 0, c.Z)
	local length = (pierStart - pierEnd).Magnitude
	part(f, "Pier", Vector3.new(length, 0.6, 5), CFrame.new((pierStart + pierEnd) / 2 + Vector3.new(0, 0.3, 0)), WOOD, Enum.Material.WoodPlanks)
	for k = 0, math.floor(length / 6) do
		for _, side in { -1, 1 } do
			column(f, "PierPost", pierStart + Vector3.new(-k * 6, -6, side * 2.2), 7.4, 0.6, Color3.fromRGB(90, 62, 40), Enum.Material.Wood)
		end
	end
	-- A little rowboat tied up at the end.
	local boatAt = pierEnd + Vector3.new(4, -3.4, 5)
	part(f, "Boat", Vector3.new(6, 1.2, 2.6), CFrame.new(boatAt), Color3.fromRGB(160, 90, 50), Enum.Material.WoodPlanks)
	part(f, "BoatSeat", Vector3.new(0.5, 0.3, 2.4), CFrame.new(boatAt + Vector3.new(0, 0.6, 0)), Color3.fromRGB(120, 80, 50), Enum.Material.Wood)
	local towardPlaza = (Vector3.zero - c).Unit
	areaSign(f, c + towardPlaza * (area.Radius + 3), towardPlaza, "Lighthouse Point", Color3.fromRGB(255, 220, 140))
end

local function blossomTree(parent: Instance, at: Vector3, seed: number)
	local pinks = { Color3.fromRGB(255, 183, 213), Color3.fromRGB(255, 160, 200), Color3.fromRGB(255, 205, 225) }
	column(parent, "Trunk", at, 6, 1.4, Color3.fromRGB(96, 64, 56), Enum.Material.Wood)
	local top = at + Vector3.new(0, 7, 0)
	part(parent, "Blossom", Vector3.one * 7, CFrame.new(top), pick(pinks, seed), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	for k = 0, 3 do
		local angle = k * math.pi / 2 + seed
		part(parent, "Blossom", Vector3.one * 4.6, CFrame.new(top + Vector3.new(math.cos(angle) * 3, (k % 2) * 1.2 - 0.4, math.sin(angle) * 3)), pick(pinks, seed + k + 1), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
	local petals = Instance.new("ParticleEmitter")
	petals.Color = ColorSequence.new(pinks[1])
	petals.Size = NumberSequence.new(0.25)
	petals.Lifetime = NumberRange.new(4, 6)
	petals.Rate = 3
	petals.Speed = NumberRange.new(0.5, 1.5)
	petals.Acceleration = Vector3.new(0.6, -1.2, 0.3)
	petals.Rotation = NumberRange.new(0, 360)
	petals.RotSpeed = NumberRange.new(-90, 90)
	petals.SpreadAngle = Vector2.new(180, 180)
	local emitterPart = deco(part(parent, "PetalSource", Vector3.new(6, 1, 6), CFrame.new(top - Vector3.new(0, 2, 0)), pinks[1]))
	emitterPart.Transparency = 1
	petals.Parent = emitterPart
end

local function buildBlossomGarden(parent: Instance, area: any)
	local f = folder("BlossomGarden", parent)
	local c = area.Center
	-- Gazebo: round floor, eight pillars, layered roof.
	column(f, "GazeboFloor", c, 1, 14, Color3.fromRGB(235, 228, 215), Enum.Material.Marble)
	column(f, "GazeboStep", c - Vector3.new(0, 0.4, 0), 0.8, 16, Color3.fromRGB(200, 194, 184), Enum.Material.Marble)
	for i = 0, 7 do
		local angle = i / 8 * math.pi * 2 + math.pi / 8
		column(f, "GazeboPillar", c + Vector3.new(math.cos(angle) * 6, 1, math.sin(angle) * 6), 8, 0.9, Color3.fromRGB(250, 248, 240), Enum.Material.Marble)
	end
	local roofColor = Color3.fromRGB(196, 72, 96)
	for k = 0, 3 do
		column(f, "GazeboRoof", c + Vector3.new(0, 9 + k * 0.9, 0), 0.9, 16 - k * 4, roofColor, Enum.Material.Slate)
	end
	local finial = deco(part(f, "Finial", Vector3.one * 1, CFrame.new(c + Vector3.new(0, 13, 0)), Color3.fromRGB(255, 210, 120), Enum.Material.Neon, Enum.PartType.Ball))
	light(finial, Color3.fromRGB(255, 200, 160), 24, 1)
	-- Bench inside, facing the way in.
	local towardPlaza = (Vector3.zero - c).Unit
	bench(f, c + Vector3.new(0, 1, 0) - towardPlaza * 3, towardPlaza)
	-- Blossom trees in a ring, with a gap toward the plaza.
	for i = 0, 6 do
		local angle = math.atan2(towardPlaza.Z, towardPlaza.X) + math.rad(40) + i * math.rad(46.6)
		blossomTree(f, c + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (area.Radius - 3), i)
	end
	-- Stepping stones and little lanterns leading in.
	for k = 0, 4 do
		local at = c + towardPlaza * (8 + k * 3.2)
		part(f, "SteppingStone", Vector3.new(0.4, 2.4, 2.4), CFrame.new(at + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, k, math.pi / 2), Color3.fromRGB(170, 166, 160), Enum.Material.Slate, Enum.PartType.Cylinder)
		if k % 2 == 0 then
			for _, side in { -1, 1 } do
				local lanternAt = at + Vector3.new(-towardPlaza.Z, 0, towardPlaza.X) * side * 2.6
				column(f, "LanternPost", lanternAt, 2, 0.4, Color3.fromRGB(60, 50, 50), Enum.Material.Wood)
				local glow = deco(part(f, "Lantern", Vector3.new(0.8, 0.9, 0.8), CFrame.new(lanternAt + Vector3.new(0, 2.4, 0)), Color3.fromRGB(255, 190, 150), Enum.Material.Neon))
				light(glow, Color3.fromRGB(255, 180, 150), 8, 0.8)
			end
		end
	end
	-- Fallen petals on the grass.
	for k = 0, 24 do
		local angle = k * 2.39
		local r = 8 + (k % 5) * 2.6
		deco(part(f, "Petal", Vector3.new(0.6, 0.05, 0.4), CFrame.new(c + Vector3.new(math.cos(angle) * r, 0.05, math.sin(angle) * r)) * CFrame.Angles(0, angle, 0), Color3.fromRGB(255, 190, 215)))
	end
	areaSign(f, c + towardPlaza * (area.Radius + 3), towardPlaza, "Blossom Garden", Color3.fromRGB(255, 170, 210))
end

function Landscape.buildAreas(parent: Instance)
	local f = folder("Areas", parent)
	buildCrystalGrove(f, MapLayout.AreaByKey.CrystalGrove)
	buildLighthouse(f, MapLayout.AreaByKey.Lighthouse)
	buildBlossomGarden(f, MapLayout.AreaByKey.BlossomGarden)
end

---------------------------------------------------------------------------
-- Lighting
---------------------------------------------------------------------------

local function effect(className: string): Instance
	local existing = Lighting:FindFirstChildOfClass(className)
	if existing then
		return existing
	end
	local new = Instance.new(className)
	new.Parent = Lighting
	return new
end

function Landscape.setLighting()
	Lighting.ClockTime = 14.5
	Lighting.GeographicLatitude = 35
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(70, 70, 90)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 170)
	Lighting.EnvironmentDiffuseScale = 0.8
	Lighting.EnvironmentSpecularScale = 0.8
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.3

	local atmosphere = effect("Atmosphere") :: Atmosphere
	atmosphere.Density = 0.3
	atmosphere.Offset = 0.1
	atmosphere.Haze = 1.4
	atmosphere.Glare = 0.4
	atmosphere.Color = Color3.fromRGB(210, 225, 250)
	atmosphere.Decay = Color3.fromRGB(140, 150, 200)

	local bloom = effect("BloomEffect") :: BloomEffect
	bloom.Intensity = 0.6
	bloom.Size = 28
	bloom.Threshold = 1.6

	local rays = effect("SunRaysEffect") :: SunRaysEffect
	rays.Intensity = 0.06
	rays.Spread = 0.6

	local grade = effect("ColorCorrectionEffect") :: ColorCorrectionEffect
	grade.Name = "IslandGrade"
	grade.Saturation = 0.18
	grade.Contrast = 0.08
	grade.Brightness = 0.02
	grade.TintColor = Color3.fromRGB(255, 250, 240)
end

return Landscape
