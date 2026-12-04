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
	{ From = Vector3.new(0, 0, -36), To = Vector3.new(0, 0, -60), Width = 8 }, -- easy obby
	{ From = Vector3.new(36, 0, 0), To = Vector3.new(70, 0, 0), Width = 8 }, -- hard obby
	{ From = Vector3.new(0, 0, 36), To = Vector3.new(0, 0, 64), Width = 8 }, -- bases
	{ From = Vector3.new(-36, 0, 0), To = Vector3.new(-96, 0, 0), Width = 6 }, -- west meadow
}

MapLayout.BASES_SIGN = Vector3.new(0, 0, 70)

-- Trees, placed by hand to keep the paths and obbies clear.
MapLayout.TREES = {
	Vector3.new(-52, 0, -48),
	Vector3.new(-64, 0, -22),
	Vector3.new(-48, 0, 30),
	Vector3.new(-70, 0, 52),
	Vector3.new(-30, 0, 66),
	Vector3.new(30, 0, 82),
	Vector3.new(56, 0, 26),
	Vector3.new(66, 0, 68),
	Vector3.new(24, 0, -56),
	Vector3.new(-22, 0, -92),
	Vector3.new(30, 0, -110),
	Vector3.new(110, 0, -40),
	Vector3.new(120, 0, 40),
	Vector3.new(-140, 0, -20),
	Vector3.new(-100, 0, 100),
}

---------------------------------------------------------------------------
-- Obbies
---------------------------------------------------------------------------

-- Builds a run of platforms heading along `dir` from the start pad.
local function course(start: Box, dir: Vector3, specs: { { size: Vector3, gap: number, rise: number, side: number } }): ({ Box }, Box)
	local platforms: { Box } = {}
	local previous = start
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local along = start.Position
	local previousHalf = math.abs(start.Size:Dot(dir)) / 2
	for _, spec in specs do
		local half = math.abs(spec.size:Dot(dir)) / 2
		along = along + dir * (previousHalf + spec.gap + half)
		local top = MapLayout.top(previous) + spec.rise
		local centre = Vector3.new(along.X, 0, along.Z) + side * spec.side
		local platform = box(centre.X, top, centre.Z, spec.size.X, spec.size.Y, spec.size.Z)
		table.insert(platforms, platform)
		previous = platform
		previousHalf = half
	end
	local finish = table.remove(platforms) :: Box
	return platforms, finish
end

local function easyObby(): Obby
	local start = box(0, 1, -70, 10, 1, 10)
	local specs = {}
	for i = 1, 9 do
		table.insert(specs, { size = Vector3.new(7, 1, 7), gap = 4, rise = 1, side = if i % 2 == 0 then 2 else -2 })
	end
	table.insert(specs, { size = Vector3.new(12, 1, 12), gap = 4, rise = 1, side = 0 })
	local platforms, finish = course(start, Vector3.new(0, 0, -1), specs)
	local finishTop = MapLayout.top(finish)
	return {
		Key = "Easy",
		Name = "Easy Obby",
		Luck = 0.3,
		Duration = 60,
		MinTime = 6,
		Color = Color3.fromHex("56F28A"),
		Start = start,
		Platforms = platforms,
		Finish = finish,
		Button = box(finish.Position.X, finishTop + 0.6, finish.Position.Z, 4, 0.6, 4),
		Lava = nil,
		Return = Vector3.new(0, 3, -58),
	}
end

local function hardObby(): Obby
	local start = box(80, 1, 0, 10, 1, 10)
	local specs = {}
	for i = 1, 13 do
		-- Every third jump lands on a narrow beam.
		local beam = i % 3 == 0
		table.insert(specs, {
			size = if beam then Vector3.new(7, 1, 1.6) else Vector3.new(4, 1, 4),
			gap = 6,
			rise = 2,
			side = if beam then 0 elseif i % 2 == 0 then 2 else -2,
		})
	end
	table.insert(specs, { size = Vector3.new(12, 1, 12), gap = 5, rise = 2, side = 0 })
	local dir = Vector3.new(1, 0, 0)
	local platforms, finish = course(start, dir, specs)
	local finishTop = MapLayout.top(finish)
	local fromX = start.Position.X + start.Size.X / 2
	local toX = finish.Position.X + finish.Size.X / 2
	return {
		Key = "Hard",
		Name = "Hard Obby",
		Luck = 0.5,
		Duration = 60,
		MinTime = 8,
		Color = Color3.fromHex("FF5A3D"),
		Start = start,
		Platforms = platforms,
		Finish = finish,
		Button = box(finish.Position.X, finishTop + 0.6, finish.Position.Z, 4, 0.6, 4),
		Lava = box((fromX + toX) / 2, 0.3, 0, toX - fromX, 0.3, 18),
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

MapLayout.ObbyByKey = {} :: { [string]: Obby }
for _, obby in MapLayout.Obbies do
	MapLayout.ObbyByKey[obby.Key] = obby
end
MapLayout.SecretByKey = {} :: { [string]: Secret }
for _, secret in MapLayout.Secrets do
	MapLayout.SecretByKey[secret.Key] = secret
end

return MapLayout
