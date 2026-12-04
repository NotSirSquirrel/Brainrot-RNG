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

	-- Ocean, then the beach rim, then the grass island on top (top at y = 0).
	local water = MapLayout.WATER_HALF * 2
	terrain:FillBlock(CFrame.new(0, -14, 0), Vector3.new(water, 20, water), Enum.Material.Water)
	terrain:FillBlock(CFrame.new(0, -30, 0), Vector3.new(water, 12, water), Enum.Material.Sand)
	local sand = MapLayout.SAND_HALF * 2
	terrain:FillBlock(CFrame.new(0, -10, 0), Vector3.new(sand, 16, sand), Enum.Material.Sand)
	local grass = MapLayout.GRASS_HALF * 2
	terrain:FillBlock(CFrame.new(0, -8, 0), Vector3.new(grass, 16, grass), Enum.Material.Grass)
	-- Round off the island's corners with sandy beaches.
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local corner = Vector3.new(x, 0, z) * MapLayout.GRASS_HALF
			terrain:FillBall(corner + Vector3.new(0, -12, 0), 34, Enum.Material.Sand)
		end
	end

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
		local facing = (path.To - path.From).Unit
		arch(f, path.From + Vector3.new(0, MapLayout.PLAZA_TOP, 0) - facing * 1, facing, path.Width)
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
