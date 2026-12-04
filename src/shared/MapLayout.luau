--!strict
--[[
	MapLayout
	Where everything on the hub map goes, as plain data. MapService builds the
	parts from it on the server, and tests/specs/MapLayout.spec.luau checks it
	outside Roblox: every jump can be made, everything is on the island,
	nothing blocks the spawn.

	The map (top view, -Z is north):

	              Easy Obby (north)
	                    |
	   Sky Perch    [ crystal ]
	   (pillar)     [  PLAZA  ]------ Hard Obby (east, over lava)
	                [ spawn   ]
	  Hidden Cave       |        Wishing Well
	   (west)      Bases sign (south)

	Secrets: the Hidden Cave has a fake wall you can walk through, the Sky
	Perch is reached by faint steps spiralling up a pillar, and jumping into
	the Wishing Well drops you into a room under the map.
]]

export type Box = {
	Position: Vector3, -- centre
	Size: Vector3,
}

export type Obby = {
	Key: string,
	Name: string,
	Luck: number, -- additive luck reward
	Duration: number, -- seconds
	MinTime: number, -- fastest believable finish, in seconds
	Color: Color3,
	Start: Box,
	Platforms: { Box },
	Finish: Box,
	Button: Box, -- touch to claim the reward
	Lava: Box?, -- touching it sends you back to the start
	Return: Vector3, -- where you land after finishing
}

export type Secret = {
	Key: string,
	Name: string,
	Luck: number,
	Duration: number,
	Orb: Vector3,
}

local MapLayout = {}

---------------------------------------------------------------------------
-- Movement limits (Roblox defaults) and the largest gap we allow
---------------------------------------------------------------------------

MapLayout.JUMP_HEIGHT = 7.2
MapLayout.GRAVITY = 196.2
MapLayout.WALK_SPEED = 16
MapLayout.SAFETY = 0.8 -- only ask for 80% of the best possible jump

-- The widest edge-to-edge gap a default character can clear while rising
-- `rise` studs (negative = dropping), with the safety margin applied.
function MapLayout.maxGap(rise: number): number
	local v0 = math.sqrt(2 * MapLayout.GRAVITY * MapLayout.JUMP_HEIGHT)
	local disc = v0 * v0 - 2 * MapLayout.GRAVITY * rise
	if disc < 0 then
		return 0
	end
	local airTime = (v0 + math.sqrt(disc)) / MapLayout.GRAVITY
	return MapLayout.WALK_SPEED * airTime * MapLayout.SAFETY
end

-- Horizontal edge-to-edge gap between two boxes (0 if they overlap).
function MapLayout.gap(a: Box, b: Box): number
	local dx = math.max(0, math.abs(a.Position.X - b.Position.X) - (a.Size.X + b.Size.X) / 2)
	local dz = math.max(0, math.abs(a.Position.Z - b.Position.Z) - (a.Size.Z + b.Size.Z) / 2)
	return math.sqrt(dx * dx + dz * dz)
end

function MapLayout.top(box: Box): number
	return box.Position.Y + box.Size.Y / 2
end

local function box(x: number, topY: number, z: number, sx: number, sy: number, sz: number): Box
	return { Position = Vector3.new(x, topY - sy / 2, z), Size = Vector3.new(sx, sy, sz) }
end

---------------------------------------------------------------------------
-- Ground, plaza, spawn
---------------------------------------------------------------------------

MapLayout.ISLAND_HALF = 256 -- the Baseplate is 512 x 512, top at y = 0
MapLayout.SPAWN = Vector3.new(0, 0.5, 0)
MapLayout.PLAZA_RADIUS = 38
MapLayout.PLAZA_TOP = 0.2
MapLayout.CRYSTAL = Vector3.new(0, 0, -24)

MapLayout.LAMPS = {} :: { Vector3 }
for i = 1, 8 do
	local angle = (i - 0.5) / 8 * math.pi * 2
	table.insert(MapLayout.LAMPS, Vector3.new(math.cos(angle) * 34, 0, math.sin(angle) * 34))
end

-- Stone paths from the plaza edge to each area: { from, to, width }.
MapLayout.PATHS = {
	{ From = Vector3.new(0, 0, -36), To = Vector3.new(0, 0, -60), Width = 8, Arch = true }, -- easy obby
	{ From = Vector3.new(36, 0, 0), To = Vector3.new(70, 0, 0), Width = 8, Arch = true }, -- hard obby
	{ From = Vector3.new(0, 0, 36), To = Vector3.new(0, 0, 64), Width = 8, Arch = true }, -- bases
	{ From = Vector3.new(-36, 0, 0), To = Vector3.new(-96, 0, 0), Width = 6, Arch = true }, -- west meadow
} :: { { From: Vector3, To: Vector3, Width: number, Arch: boolean } }

MapLayout.BASES_SIGN = Vector3.new(0, 0, 70)

-- Trees, placed by hand to keep the paths and obbies clear.
MapLayout.TREES = {
	Vector3.new(-52, 0, -48),
	Vector3.new(-64, 0, -22),
	Vector3.new(-40, 0, 50),
	Vector3.new(-70, 0, 52),
	Vector3.new(-30, 0, 66),
	Vector3.new(30, 0, 82),
	Vector3.new(56, 0, 26),
	Vector3.new(66, 0, 68),
	Vector3.new(24, 0, -56),
	Vector3.new(-22, 0, -92),
	Vector3.new(30, 0, -110),
	Vector3.new(60, 0, -40),
	Vector3.new(120, 0, 40),
	Vector3.new(-140, 0, -20),
	Vector3.new(-100, 0, 100),
}

---------------------------------------------------------------------------
-- Obbies
---------------------------------------------------------------------------

-- Builds a run of platforms heading along `dir` from the start pad.
type Step = { size: Vector3, gap: number, rise: number, shift: number?, turn: Vector3? }

-- Lays platforms one after another. Each step sits `gap` studs (edge to
-- edge) past the previous one along the current direction, `rise` studs
-- higher, and `shift` studs to the side. `turn` changes direction first.
local function course(start: Box, firstDir: Vector3, steps: { Step }): ({ Box }, Box)
	local platforms: { Box } = {}
	local previous = start
	local dir = firstDir
	for _, step in steps do
		if step.turn then
			dir = step.turn
		end
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local previousHalf = math.abs(previous.Size:Dot(dir)) / 2
		local half = math.abs(step.size:Dot(dir)) / 2
		local base = Vector3.new(previous.Position.X, 0, previous.Position.Z)
		local centre = base + dir * (previousHalf + step.gap + half) + side * (step.shift or 0)
		local platform = box(centre.X, MapLayout.top(previous) + step.rise, centre.Z, step.size.X, step.size.Y, step.size.Z)
		table.insert(platforms, platform)
		previous = platform
	end
	local finish = table.remove(platforms) :: Box
	return platforms, finish
end

local PAD = Vector3.new(5, 1, 5)
local PILLAR = Vector3.new(2, 1, 2)
local TINY = Vector3.new(1.5, 1, 1.5)
local FINISH = Vector3.new(12, 1, 12)

-- Easy: 12 jumps zigzagging north, with two narrow planks and two small pads.
local function easyObby(): Obby
	local start = box(0, 1, -70, 10, 1, 10)
	local steps: { Step } = {}
	for i = 1, 12 do
		local plank = i == 4 or i == 8
		local small = i == 6 or i == 11
		table.insert(steps, {
			size = if plank then Vector3.new(2, 1, 6) elseif small then Vector3.new(3, 1, 3) else PAD,
			gap = if plank then 4.5 else 5,
			rise = if i % 3 == 0 then 0 else 1.2,
			shift = if i % 2 == 0 then 3 else -3,
		})
	end
	table.insert(steps, { size = FINISH, gap = 5, rise = 1 })
	local platforms, finish = course(start, Vector3.new(0, 0, -1), steps)
	local finishTop = MapLayout.top(finish)
	return {
		Key = "Easy",
		Name = "Easy Obby",
		Luck = 0.35,
		Duration = 90,
		MinTime = 7,
		Color = Color3.fromHex("56F28A"),
		Start = start,
		Platforms = platforms,
		Finish = finish,
		Button = box(finish.Position.X, finishTop + 0.6, finish.Position.Z, 4, 0.6, 4),
		Lava = nil,
		Return = Vector3.new(0, 3, -58),
	}
end

-- Hard: 29 near-max jumps over lava on tiny pillars and thin beams, climbing
-- about 30 studs in three switchbacks. Fall once and you start again.
local function hardObby(): Obby
	local start = box(80, 1, 0, 10, 1, 10)
	local east, north, west = Vector3.new(1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(-1, 0, 0)
	local beamX = Vector3.new(6, 1, 1.2)
	local beamZ = Vector3.new(1.5, 1, 5)
	local steps: { Step } = {
		-- Leg 1, heading east
		{ size = PILLAR, gap = 5.5, rise = 1.5 },
		{ size = PILLAR, gap = 5.5, rise = 1.5, shift = 2.5 },
		{ size = beamX, gap = 5, rise = 1 },
		{ size = TINY, gap = 5.5, rise = 1.5, shift = -2.5 },
		{ size = PILLAR, gap = 6, rise = 0 },
		{ size = beamX, gap = 5, rise = 1.5, shift = 2 },
		{ size = TINY, gap = 5.5, rise = 1 },
		{ size = PILLAR, gap = 6, rise = -1, shift = -2 },
		-- Turn north
		{ size = Vector3.new(3, 1, 3), gap = 5, rise = 1.5, turn = north },
		{ size = beamZ, gap = 5, rise = 1.5 },
		{ size = Vector3.new(3, 1, 3), gap = 5, rise = 1 },
		-- Leg 2, heading west
		{ size = PILLAR, gap = 5.5, rise = 1.5, turn = west },
		{ size = beamX, gap = 5, rise = 1.5, shift = 2 },
		{ size = TINY, gap = 5.5, rise = 1, shift = -2 },
		{ size = TINY, gap = 5.5, rise = 1.5 },
		{ size = PILLAR, gap = 6, rise = 0, shift = 2 },
		{ size = beamX, gap = 5.5, rise = 1 },
		{ size = TINY, gap = 5.5, rise = 1.5, shift = -2 },
		-- Turn north again
		{ size = Vector3.new(3, 1, 3), gap = 5, rise = 1.5, turn = north },
		{ size = beamZ, gap = 5, rise = 1.5 },
		{ size = Vector3.new(3, 1, 3), gap = 5, rise = 1 },
		-- Leg 3, heading east to the top
		{ size = PILLAR, gap = 6, rise = 1.5, turn = east },
		{ size = TINY, gap = 5.5, rise = 1.5, shift = 2 },
		{ size = beamX, gap = 5.5, rise = 1, shift = -2 },
		{ size = TINY, gap = 6, rise = 0 },
		{ size = TINY, gap = 5.5, rise = 1.5, shift = 2 },
		{ size = beamX, gap = 5.5, rise = 1 },
		{ size = PILLAR, gap = 6, rise = -1, shift = -2 },
		{ size = TINY, gap = 6, rise = 1.5 },
		{ size = FINISH, gap = 5.5, rise = 1 },
	}
	local platforms, finish = course(start, east, steps)
	local finishTop = MapLayout.top(finish)
	-- One sheet of lava under the whole course, stopping at the start pad.
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	local all = table.clone(platforms)
	table.insert(all, finish)
	for _, p in all do
		minX = math.min(minX, p.Position.X - p.Size.X / 2)
		maxX = math.max(maxX, p.Position.X + p.Size.X / 2)
		minZ = math.min(minZ, p.Position.Z - p.Size.Z / 2)
		maxZ = math.max(maxZ, p.Position.Z + p.Size.Z / 2)
	end
	local fromX = math.max(start.Position.X + start.Size.X / 2, minX - 4)
	local toX = maxX + 4
	minZ -= 4
	maxZ += 4
	return {
		Key = "Hard",
		Name = "Hard Obby",
		Luck = 1,
		Duration = 180,
		MinTime = 13,
		Color = Color3.fromHex("FF5A3D"),
		Start = start,
		Platforms = platforms,
		Finish = finish,
		Button = box(finish.Position.X, finishTop + 0.6, finish.Position.Z, 4, 0.6, 4),
		Lava = box((fromX + toX) / 2, 0.3, (minZ + maxZ) / 2, toX - fromX, 0.3, maxZ - minZ),
		Return = Vector3.new(68, 3, 0),
	}
end

MapLayout.Obbies = { easyObby(), hardObby() } :: { Obby }

---------------------------------------------------------------------------
-- Secrets
---------------------------------------------------------------------------

-- Hidden Cave: a rock with a room inside; one panel of the east wall has no collision.
MapLayout.CAVE = {
	Center = Vector3.new(-130, 0, 40),
	Inner = Vector3.new(16, 10, 16), -- room size
	Wall = 4,
	Door = Vector3.new(0, 7, 6), -- fake panel: x unused, height, width
}

-- Sky Perch: faint steps spiral up a pillar to a small island on top.
MapLayout.PERCH = {
	Center = Vector3.new(-80, 0, -100),
	PillarWidth = 8,
	StepRadius = 9,
	StepSize = Vector3.new(4, 1, 4),
	StepRise = 3,
	StepAngle = math.rad(40),
	Steps = 16,
}
do
	local perch = MapLayout.PERCH
	local steps: { Box } = {}
	for i = 1, perch.Steps do
		local angle = (i - 1) * perch.StepAngle
		local x = perch.Center.X + math.cos(angle) * perch.StepRadius
		local z = perch.Center.Z + math.sin(angle) * perch.StepRadius
		table.insert(steps, box(x, i * perch.StepRise, z, perch.StepSize.X, perch.StepSize.Y, perch.StepSize.Z))
	end
	MapLayout.PERCH_STEPS = steps
	MapLayout.PERCH_TOP = (perch.Steps + 1) * perch.StepRise
	MapLayout.PERCH_ISLAND = box(perch.Center.X, MapLayout.PERCH_TOP, perch.Center.Z, perch.PillarWidth, 2, perch.PillarWidth)
end

-- Wishing Well: jump in and you drop into a room under the map.
MapLayout.WELL = Vector3.new(48, 0, 52)
MapLayout.WELL_RADIUS = 4
MapLayout.UNDER_ROOM = Vector3.new(48, -60, 52) -- floor centre
MapLayout.UNDER_ROOM_SIZE = Vector3.new(28, 14, 28)
MapLayout.UNDER_ROOM_LANDING = MapLayout.UNDER_ROOM + Vector3.new(-8, 3, 0)
MapLayout.UNDER_EXIT = box(MapLayout.UNDER_ROOM.X, MapLayout.UNDER_ROOM.Y + 0.4, MapLayout.UNDER_ROOM.Z + 9, 6, 0.4, 6)

MapLayout.Secrets = {
	{
		Key = "Cave",
		Name = "Hidden Cave",
		Luck = 0.2,
		Duration = 120,
		Orb = MapLayout.CAVE.Center + Vector3.new(-3, 3, 0),
	},
	{
		Key = "Perch",
		Name = "Sky Perch",
		Luck = 0.2,
		Duration = 120,
		Orb = Vector3.new(MapLayout.PERCH.Center.X, MapLayout.PERCH_TOP + 3, MapLayout.PERCH.Center.Z),
	},
	{
		Key = "Well",
		Name = "Wishing Well",
		Luck = 0.2,
		Duration = 120,
		Orb = MapLayout.UNDER_ROOM + Vector3.new(0, 4, -8),
	},
} :: { Secret }

---------------------------------------------------------------------------
-- The Forge: a small blacksmith's workshop off the west path
---------------------------------------------------------------------------

-- Open-fronted hut, laid out here facing north (-Z) and then turned as a
-- whole to face the spawn, with its own short path from the plaza. The smith
-- stands behind the anvil; the hearth glows in the back corner.
MapLayout.FORGE = {
	Center = Vector3.new(-62, 0, 22),
	Size = Vector3.new(20, 11, 14), -- footprint X, wall height, footprint Z
	Smith = Vector3.new(-62, 0, 24.5),
	Anvil = Vector3.new(-62, 0, 21),
	Hearth = Vector3.new(-69, 0, 26),
	Rack = Vector3.new(-55, 0, 27),
	Facing = Vector3.zero, -- set below: flat direction from the forge to the spawn
}
do
	local forge = MapLayout.FORGE
	local toSpawn = MapLayout.SPAWN - forge.Center
	forge.Facing = Vector3.new(toSpawn.X, 0, toSpawn.Z).Unit
	-- Where the open front is, after turning.
	MapLayout.FORGE_FRONT = forge.Center + forge.Facing * (forge.Size.Z / 2)
	-- A path from the plaza edge straight to the forge's front step.
	local fromPlaza = -forge.Facing * (MapLayout.PLAZA_RADIUS - 2)
	table.insert(MapLayout.PATHS, {
		From = Vector3.new(fromPlaza.X, 0, fromPlaza.Z),
		To = MapLayout.FORGE_FRONT + forge.Facing * 2,
		Width = 6,
		Arch = false,
	})
end

---------------------------------------------------------------------------
-- Landscape: island terrain, hills, pond and scattered decorations
---------------------------------------------------------------------------

MapLayout.GRASS_HALF = 232 -- grass terrain, top at y = 0
MapLayout.SAND_HALF = 252 -- beach rim, a little lower
MapLayout.WATER_HALF = 640 -- ocean all around

-- Grassy hills, kept away from everything you walk to.
MapLayout.HILLS = {
	{ Center = Vector3.new(170, 0, -150), Radius = 46 },
	{ Center = Vector3.new(-180, 0, -165), Radius = 44 },
	{ Center = Vector3.new(175, 0, 150), Radius = 50 },
	{ Center = Vector3.new(-185, 0, 140), Radius = 40 },
	{ Center = Vector3.new(95, 0, -200), Radius = 34 },
	{ Center = Vector3.new(-40, 0, 205), Radius = 36 },
} :: { { Center: Vector3, Radius: number } }
MapLayout.HILL_RISE = 0.4 -- a hill shows this fraction of its radius above ground

MapLayout.POND = { Center = Vector3.new(-40, 0, 110), Radius = 14 }

-- Corners of the island are rounded off with this radius.
MapLayout.CORNER_RADIUS = 70

-- Places worth walking to.
MapLayout.AREAS = {
	-- Glowing crystals in a ring of standing stones.
	{ Key = "CrystalGrove", Name = "Crystal Grove", Center = Vector3.new(125, 0, -90), Radius = 22 },
	-- A striped lighthouse with a sweeping beam and a pier into the sea.
	{ Key = "Lighthouse", Name = "Lighthouse Point", Center = Vector3.new(-205, 0, -50), Radius = 16 },
	-- Pink blossom trees round a little gazebo.
	{ Key = "BlossomGarden", Name = "Blossom Garden", Center = Vector3.new(105, 0, 110), Radius = 24 },
} :: { { Key: string, Name: string, Center: Vector3, Radius: number } }
MapLayout.AreaByKey = {} :: { [string]: { Key: string, Name: string, Center: Vector3, Radius: number } }
for _, area in MapLayout.AREAS do
	MapLayout.AreaByKey[area.Key] = area
end

-- Places nothing should be scattered on (flat circles round each feature).
local function zones(): { { Center: Vector3, Radius: number } }
	local list: { { Center: Vector3, Radius: number } } = {}
	local function add(center: Vector3, radius: number)
		table.insert(list, { Center = Vector3.new(center.X, 0, center.Z), Radius = radius })
	end
	add(Vector3.zero, MapLayout.PLAZA_RADIUS + 6)
	for _, path in MapLayout.PATHS do
		local length = (path.To - path.From).Magnitude
		local steps = math.ceil(length / 4)
		for i = 0, steps do
			add(path.From:Lerp(path.To, i / steps), path.Width / 2 + 3)
		end
	end
	for _, obby in MapLayout.Obbies do
		add(obby.Start.Position, 10)
		for _, platform in obby.Platforms do
			add(platform.Position, 8)
		end
		add(obby.Finish.Position, 12)
		if obby.Lava then
			local lava = obby.Lava
			local fromX = lava.Position.X - lava.Size.X / 2
			local steps = math.ceil(lava.Size.X / 6)
			for i = 0, steps do
				add(Vector3.new(fromX + i * 6, 0, lava.Position.Z), lava.Size.Z / 2 + 4)
			end
		end
	end
	local forge = MapLayout.FORGE
	add(forge.Center, math.max(forge.Size.X, forge.Size.Z) / 2 + 8)
	add(MapLayout.CAVE.Center, MapLayout.CAVE.Inner.X / 2 + MapLayout.CAVE.Wall + 8)
	add(MapLayout.PERCH.Center, MapLayout.PERCH.StepRadius + 6)
	add(MapLayout.WELL, MapLayout.WELL_RADIUS + 6)
	add(MapLayout.POND.Center, MapLayout.POND.Radius + 5)
	add(MapLayout.BASES_SIGN, 8)
	for _, tree in MapLayout.TREES do
		add(tree, 6)
	end
	for _, hill in MapLayout.HILLS do
		add(hill.Center, hill.Radius + 2)
	end
	for _, area in MapLayout.AREAS do
		add(area.Center, area.Radius + 4)
	end
	return list
end
MapLayout.ZONES = zones()

-- True if a spot is on the grass (rounded corners included), `margin` studs in.
function MapLayout.onGrass(position: Vector3, margin: number): boolean
	local half = MapLayout.GRASS_HALF - margin
	local x, z = math.abs(position.X), math.abs(position.Z)
	if x > half or z > half then
		return false
	end
	local r = MapLayout.CORNER_RADIUS
	local inner = MapLayout.GRASS_HALF - r
	if x > inner and z > inner then
		return Vector3.new(x - inner, 0, z - inner).Magnitude <= r - margin
	end
	return true
end

-- True if a spot on the ground is free for a decoration.
function MapLayout.isClear(position: Vector3, margin: number): boolean
	local flat = Vector3.new(position.X, 0, position.Z)
	if not MapLayout.onGrass(flat, 12) then
		return false
	end
	for _, zone in MapLayout.ZONES do
		if (flat - zone.Center).Magnitude < zone.Radius + margin then
			return false
		end
	end
	return true
end

export type DecorKind = "Flower" | "Bush" | "Rock" | "Mushroom" | "Tree"
export type Decor = { Kind: DecorKind, Position: Vector3, Seed: number }

-- Flowers, bushes, rocks, mushrooms and trees, scattered the same way every time.
local function scatter(): { Decor }
	local list: { Decor } = {}
	local state = 20240611
	local function nextRandom(): number
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
	local attempts = 0
	while #list < 190 and attempts < 4000 do
		attempts += 1
		local x = (nextRandom() * 2 - 1) * (MapLayout.GRASS_HALF - 14)
		local z = (nextRandom() * 2 - 1) * (MapLayout.GRASS_HALF - 14)
		local roll = nextRandom()
		local kind: DecorKind = "Flower"
		if roll > 0.93 then
			kind = "Tree"
		elseif roll > 0.86 then
			kind = "Rock"
		elseif roll > 0.75 then
			kind = "Bush"
		elseif roll > 0.68 then
			kind = "Mushroom"
		end
		local position = Vector3.new(x, 0, z)
		local spaced = true
		for _, other in list do
			if (other.Position - position).Magnitude < 5 then
				spaced = false
				break
			end
		end
		local margin = if kind == "Tree" then 6 else 1
		if spaced and MapLayout.isClear(position, margin) then
			table.insert(list, { Kind = kind, Position = position, Seed = math.floor(nextRandom() * 1000) })
		end
	end
	return list
end
MapLayout.DECOR = scatter()

MapLayout.ObbyByKey = {} :: { [string]: Obby }
for _, obby in MapLayout.Obbies do
	MapLayout.ObbyByKey[obby.Key] = obby
end
MapLayout.SecretByKey = {} :: { [string]: Secret }
for _, secret in MapLayout.Secrets do
	MapLayout.SecretByKey[secret.Key] = secret
end

return MapLayout
