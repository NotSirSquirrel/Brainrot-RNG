--!strict
--[[
	MapService
	Builds the hub map from Shared/MapLayout when the server starts, and runs
	its rewards:

	  Obbies   touch the start pad, reach the button at the end, get +luck for
	           60 s (Easy +0.3, Hard +0.5). Touching the button without having
	           started, or faster than a real run allows, gives nothing. Hard
	           Obby lava sends you back to its start.
	  Secrets  touch a secret's orb for +0.2 luck for 120 s. The first find of
	           each is announced with a count ("2/3").

	Everything is decided here on the server; the client only shows toasts
	(MapEvent remote) and spins decorations.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MapLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapLayout"))
local Landscape = require(script.Parent.Landscape)
local RollService = require(script.Parent.RollService)

type Box = MapLayout.Box

local MapService = {}

local TOUCH_DEBOUNCE = 1
local SPIN_TAG = "MapSpin"

local GRASS = Color3.fromRGB(96, 168, 76)
local STONE = Color3.fromRGB(150, 146, 156)
local DARK_STONE = Color3.fromRGB(104, 100, 112)
local ROCK = Color3.fromRGB(110, 100, 92)
local WOOD = Color3.fromRGB(110, 76, 48)
local WATER = Color3.fromRGB(60, 140, 220)
local LAVA = Color3.fromRGB(255, 90, 40)
local ORB = Color3.fromRGB(255, 230, 120)
local WHITE = Color3.new(1, 1, 1)

local mapFolder: Folder
local mapEvent: RemoteEvent

-- Per-player run state
local obbyStarts: { [Player]: { [string]: number } } = {}
local found: { [Player]: { [string]: boolean } } = {}
local obbyProgress: { [Player]: { [string]: number } } = {} -- highest platform reached in order
local lastTouch: { [Player]: { [string]: number } } = {}
local muted: { [Player]: boolean } = {}

---------------------------------------------------------------------------
-- Building helpers
---------------------------------------------------------------------------

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function boxPart(parent: Instance, name: string, b: Box, color: Color3, material: Enum.Material?): Part
	return part(parent, name, b.Size, CFrame.new(b.Position), color, material)
end

-- A vertical cylinder of the given height and diameter, bottom at `base`.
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

local function label(adornee: BasePart, title: string, subtitle: string?, color: Color3, height: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromScale(14, if subtitle then 4 else 2.5)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 160
	gui.LightInfluence = 0
	gui.Parent = adornee
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = gui
	local function line(text: string, size: number, textColor: Color3)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, size)
		t.Font = Enum.Font.FredokaOne
		t.Text = text
		t.TextScaled = true
		t.TextColor3 = textColor
		t.TextStrokeTransparency = 0.2
		t.TextStrokeColor3 = Color3.fromRGB(20, 16, 30)
		t.Parent = gui
	end
	line(title, if subtitle then 0.6 else 1, color)
	if subtitle then
		line(subtitle, 0.4, WHITE)
	end
end

local function sign(parent: Instance, position: Vector3, title: string, subtitle: string?, color: Color3)
	local post = column(parent, "SignPost", position, 5, 0.6, WOOD, Enum.Material.Wood)
	local board = part(parent, "Sign", Vector3.new(6, 2.4, 0.4), CFrame.new(position + Vector3.new(0, 5.4, 0)), WOOD, Enum.Material.WoodPlanks)
	label(board, title, subtitle, color, 3.4)
	return post
end

local function light(parentPart: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = parentPart
end

local function sparkles(parentPart: BasePart, color: Color3)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.5, 0)
	emitter.Lifetime = NumberRange.new(0.8, 1.4)
	emitter.Rate = 12
	emitter.Speed = NumberRange.new(1, 3)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = parentPart
end


---------------------------------------------------------------------------
-- Rewards and teleports
---------------------------------------------------------------------------

local function notify(player: Player, kind: string, title: string, text: string, color: Color3)
	if not muted[player] then
		mapEvent:FireClient(player, { Kind = kind, Title = title, Text = text, Color = color:ToHex() })
	end
end

local function debounced(player: Player, key: string): boolean
	local times = lastTouch[player]
	if not times then
		times = {}
		lastTouch[player] = times
	end
	local now = os.clock()
	if times[key] and now - times[key] < TOUCH_DEBOUNCE then
		return true
	end
	times[key] = now
	return false
end

local function teleport(player: Player, position: Vector3)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and root and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(CFrame.new(position) * root.CFrame.Rotation)
	end
end

local function aliveCharacterPlayer(hit: BasePart): Player?
	local character = hit.Parent
	if not character then
		return nil
	end
	local player = Players:GetPlayerFromCharacter(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if player and humanoid and humanoid.Health > 0 then
		return player
	end
	return nil
end

-- Starts (or restarts) the run timer. Returns true if this began a new run.
local function startObby(player: Player, key: string): boolean
	local obby = MapLayout.ObbyByKey[key]
	if not obby then
		return false
	end
	local starts = obbyStarts[player]
	if not starts then
		starts = {}
		obbyStarts[player] = starts
	end
	local fresh = starts[key] == nil
	starts[key] = os.clock()
	local progress = obbyProgress[player]
	if not progress then
		progress = {}
		obbyProgress[player] = progress
	end
	progress[key] = 0
	return fresh
end

local function isRunning(player: Player, key: string): boolean
	local starts = obbyStarts[player]
	return starts ~= nil and starts[key] ~= nil
end

local function endRun(player: Player, key: string)
	local starts = obbyStarts[player]
	if starts then
		starts[key] = nil
	end
	local progress = obbyProgress[player]
	if progress then
		progress[key] = nil
	end
end

-- Landing on platform `index` counts only during a run, and only if it is
-- at most one platform past the last one reached, so you can't skip ahead.
local function reachPlatform(player: Player, key: string, index: number)
	local progress = obbyProgress[player]
	local reached = progress and progress[key]
	if progress and reached and index > reached and index <= reached + 2 then
		progress[key] = index
	end
end

local function platformsReached(player: Player, key: string): number
	local progress = obbyProgress[player]
	return progress and progress[key] or 0
end

-- Returns whether the reward was given, and why not.
local function finishObby(player: Player, key: string): (boolean, string?)
	local obby = MapLayout.ObbyByKey[key]
	if not obby then
		return false, "unknown obby"
	end
	local starts = obbyStarts[player]
	local started = starts and starts[key]
	if not started then
		return false, "not started"
	end
	if os.clock() - started < obby.MinTime then
		return false, "too fast"
	end
	-- You must have landed on the jumps in order, nearly to the end.
	if platformsReached(player, key) < #obby.Platforms - 1 then
		endRun(player, key)
		return false, "skipped"
	end
	endRun(player, key)
	RollService.addBuff(player, "Obby" .. key, "Additive", obby.Luck, obby.Duration)
	notify(
		player,
		"Obby",
		obby.Name .. " complete!",
		string.format("+%d%% luck for %d seconds", math.floor(obby.Luck * 100 + 0.5), obby.Duration),
		obby.Color
	)
	teleport(player, obby.Return)
	return true, nil
end

local function hitLava(player: Player, key: string)
	local obby = MapLayout.ObbyByKey[key]
	if not obby then
		return
	end
	teleport(player, obby.Start.Position + Vector3.new(0, 4, 0))
end

local function findSecret(player: Player, key: string): boolean
	local secret = MapLayout.SecretByKey[key]
	if not secret then
		return false
	end
	local mine = found[player]
	if not mine then
		mine = {}
		found[player] = mine
	end
	local isNew = not mine[key]
	mine[key] = true
	RollService.addBuff(player, "Secret" .. key, "Additive", secret.Luck, secret.Duration)
	local count = 0
	for _ in mine do
		count += 1
	end
	local luckText = string.format("+%d%% luck for %d seconds", math.floor(secret.Luck * 100 + 0.5), secret.Duration)
	if isNew then
		notify(player, "Secret", string.format("SECRET FOUND! (%d/%d)", count, #MapLayout.Secrets), secret.Name .. ": " .. luckText, ORB)
	else
		notify(player, "Secret", secret.Name, "Luck refreshed: " .. luckText, ORB)
	end
	return isNew
end

local function onTouch(sensor: BasePart, key: string, handler: (Player) -> ())
	sensor.Touched:Connect(function(hit: BasePart)
		local player = aliveCharacterPlayer(hit)
		if player and not debounced(player, key) then
			handler(player)
		end
	end)
end

---------------------------------------------------------------------------
-- Building the map
---------------------------------------------------------------------------

local function buildHub(parent: Instance)
	local hub = folder("Hub", parent)
	column(hub, "Plaza", Vector3.new(0, MapLayout.PLAZA_TOP - 1, 0), 1, MapLayout.PLAZA_RADIUS * 2, STONE, Enum.Material.Slate)
	column(hub, "PlazaRim", Vector3.new(0, MapLayout.PLAZA_TOP - 1.05, 0), 1, MapLayout.PLAZA_RADIUS * 2 + 3, DARK_STONE, Enum.Material.Cobblestone)

	for _, path in MapLayout.PATHS do
		local mid = (path.From + path.To) / 2
		local length = (path.To - path.From).Magnitude
		part(
			hub,
			"Path",
			Vector3.new(path.Width, 0.2, length),
			CFrame.lookAt(mid + Vector3.new(0, 0.05, 0), path.To + Vector3.new(0, 0.05, 0)),
			DARK_STONE,
			Enum.Material.Cobblestone
		)
	end

	for _, position in MapLayout.LAMPS do
		column(hub, "LampPost", position, 9, 0.6, Color3.fromRGB(40, 36, 48), Enum.Material.Metal)
		local bulb = part(hub, "LampBulb", Vector3.one * 1.4, CFrame.new(position + Vector3.new(0, 9.6, 0)), Color3.fromRGB(255, 236, 180), Enum.Material.Neon, Enum.PartType.Ball)
		light(bulb, Color3.fromRGB(255, 226, 170), 18, 1.2)
	end

	-- The roll crystal: a slowly spinning neon crystal over a pedestal.
	local base = MapLayout.CRYSTAL
	column(hub, "Pedestal", base, 3, 7, DARK_STONE, Enum.Material.Marble)
	column(hub, "PedestalTop", base + Vector3.new(0, 3, 0), 0.6, 8, STONE, Enum.Material.Marble)
	local crystal = part(
		hub,
		"Crystal",
		Vector3.new(3, 6, 3),
		CFrame.new(base + Vector3.new(0, 9, 0)) * CFrame.Angles(0, 0, math.rad(45)) * CFrame.Angles(math.rad(45), 0, 0),
		Color3.fromRGB(180, 110, 255),
		Enum.Material.Neon
	)
	crystal.CanCollide = false
	crystal:SetAttribute("SpinSpeed", 0.8)
	CollectionService:AddTag(crystal, SPIN_TAG)
	light(crystal, Color3.fromRGB(190, 120, 255), 30, 2)
	sparkles(crystal, Color3.fromRGB(220, 180, 255))
	label(crystal, "BRAINROT RNG", "Roll to find all 197!", Color3.fromRGB(255, 200, 80), 6)

	for index, position in MapLayout.TREES do
		Landscape.roundTree(hub, position, 1 + (math.abs(position.X + position.Z) % 7) / 14, index)
	end

	sign(hub, MapLayout.BASES_SIGN, "BASES", "Coming soon", Color3.fromRGB(120, 200, 255))
end

local function buildObby(parent: Instance, obby: MapLayout.Obby)
	local f = folder(obby.Key .. "Obby", parent)
	local light1 = obby.Color:Lerp(WHITE, 0.35)
	boxPart(f, "Start", obby.Start, obby.Color, Enum.Material.SmoothPlastic)
	-- An invisible box over the start pad: walking or jumping through any
	-- part of it starts the run (touching just the pad was easy to miss).
	local zoneHeight = 10
	local zone = part(
		f,
		"StartZone",
		Vector3.new(obby.Start.Size.X, zoneHeight, obby.Start.Size.Z),
		CFrame.new(obby.Start.Position + Vector3.new(0, obby.Start.Size.Y / 2 + zoneHeight / 2, 0)),
		obby.Color
	)
	zone.Transparency = 1
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CastShadow = false
	zone:SetAttribute("Decor", true)
	local function begin(player: Player)
		if startObby(player, obby.Key) then
			notify(player, "Info", obby.Name, "GO! Reach the gold button at the end.", obby.Color)
		end
	end
	onTouch(zone, "Start" .. obby.Key, begin)
	sign(
		f,
		obby.Start.Position + Vector3.new(obby.Start.Size.X / 2 - 1, 0.5, obby.Start.Size.Z / 2 - 1),
		string.upper(obby.Name),
		string.format("+%d%% luck for %ds", math.floor(obby.Luck * 100 + 0.5), obby.Duration),
		obby.Color
	)
	for index, platform in obby.Platforms do
		local color = if index % 2 == 0 then obby.Color else light1
		local p = boxPart(f, "Platform", platform, color, Enum.Material.SmoothPlastic)
		onTouch(p, obby.Key .. "Platform" .. index, function(player)
			-- Jumping straight onto the first platforms also starts a run.
			if index <= 2 and not isRunning(player, obby.Key) then
				begin(player)
			end
			reachPlatform(player, obby.Key, index)
		end)
	end
	-- No lava? Then the ground under the course ends your run, so you can't
	-- walk round the jumps and climb back on near the end.
	if not obby.Lava then
		local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
		local all = table.clone(obby.Platforms)
		table.insert(all, obby.Finish)
		for _, b in all do
			minX = math.min(minX, b.Position.X - b.Size.X / 2)
			maxX = math.max(maxX, b.Position.X + b.Size.X / 2)
			minZ = math.min(minZ, b.Position.Z - b.Size.Z / 2)
			maxZ = math.max(maxZ, b.Position.Z + b.Size.Z / 2)
		end
		local margin = 14
		local x0, x1, z0, z1 = minX - margin, maxX + margin, minZ - margin, maxZ + margin
		-- Stop the zone at the start pad's far edge, so standing on the pad
		-- or walking up to it never counts as falling.
		local start = obby.Start
		if start.Position.Z > maxZ then
			z1 = math.min(z1, start.Position.Z - start.Size.Z / 2)
		elseif start.Position.Z < minZ then
			z0 = math.max(z0, start.Position.Z + start.Size.Z / 2)
		end
		if start.Position.X > maxX then
			x1 = math.min(x1, start.Position.X - start.Size.X / 2)
		elseif start.Position.X < minX then
			x0 = math.max(x0, start.Position.X + start.Size.X / 2)
		end
		-- Thin layer at grass level (y -1 to 1.2): below the lowest jump.
		local ground = part(f, "GroundZone", Vector3.new(x1 - x0, 2.2, z1 - z0), CFrame.new((x0 + x1) / 2, 0.1, (z0 + z1) / 2), obby.Color)
		ground.Transparency = 1
		ground.CanCollide = false
		ground.CanQuery = false
		ground.CastShadow = false
		ground:SetAttribute("Decor", true)
		onTouch(ground, "Ground" .. obby.Key, function(player)
			if isRunning(player, obby.Key) then
				endRun(player, obby.Key)
				notify(player, "Info", obby.Name, "You fell! Go back to the start to try again.", obby.Color)
			end
		end)
	end
	boxPart(f, "Finish", obby.Finish, obby.Color, Enum.Material.SmoothPlastic)
	local button = boxPart(f, "Button", obby.Button, Color3.fromRGB(255, 220, 80), Enum.Material.Neon)
	light(button, Color3.fromRGB(255, 220, 80), 12, 1.5)
	sparkles(button, Color3.fromRGB(255, 240, 160))
	label(button, "CLAIM LUCK", nil, Color3.fromRGB(255, 220, 80), 3)
	onTouch(button, "Finish" .. obby.Key, function(player)
		local ok, reason = finishObby(player, obby.Key)
		if not ok and reason == "not started" then
			notify(player, "Info", obby.Name, "Start from the beginning to claim the luck!", obby.Color)
		elseif not ok and reason == "too fast" then
			notify(player, "Info", obby.Name, "Too fast! Do the whole course to claim the luck.", obby.Color)
		elseif not ok and reason == "skipped" then
			notify(player, "Info", obby.Name, "No skipping! Land on every jump. Go back to the start.", obby.Color)
		end
	end)
	local lava = obby.Lava
	if lava then
		local lavaPart = boxPart(f, "Lava", lava, LAVA, Enum.Material.Neon)
		lavaPart.CanCollide = false
		onTouch(lavaPart, "Lava" .. obby.Key, function(player)
			hitLava(player, obby.Key)
		end)
	end
end

local function buildCave(parent: Instance)
	local cave = MapLayout.CAVE
	local f = folder("HiddenCave", parent)
	local c = cave.Center
	local inner, w = cave.Inner, cave.Wall
	local halfX, halfZ = inner.X / 2, inner.Z / 2
	local outerZ = inner.Z + w * 2
	local function rock(name: string, size: Vector3, offset: Vector3): Part
		return part(f, name, size, CFrame.new(c + offset), ROCK, Enum.Material.Rock)
	end
	rock("Roof", Vector3.new(inner.X + w * 2, w, outerZ), Vector3.new(0, inner.Y + w / 2, 0))
	rock("WallWest", Vector3.new(w, inner.Y, outerZ), Vector3.new(-halfX - w / 2, inner.Y / 2, 0))
	rock("WallNorth", Vector3.new(inner.X, inner.Y, w), Vector3.new(0, inner.Y / 2, -halfZ - w / 2))
	rock("WallSouth", Vector3.new(inner.X, inner.Y, w), Vector3.new(0, inner.Y / 2, halfZ + w / 2))
	-- East wall (faces the plaza) with a fake panel in the middle.
	local door = cave.Door
	local sideLength = (outerZ - door.Z) / 2
	local eastX = halfX + w / 2
	rock("WallEastL", Vector3.new(w, inner.Y, sideLength), Vector3.new(eastX, inner.Y / 2, -(door.Z + sideLength) / 2))
	rock("WallEastR", Vector3.new(w, inner.Y, sideLength), Vector3.new(eastX, inner.Y / 2, (door.Z + sideLength) / 2))
	rock("WallEastTop", Vector3.new(w, inner.Y - door.Y, door.Z), Vector3.new(eastX, door.Y + (inner.Y - door.Y) / 2, 0))
	local fake = rock("WallEastFake", Vector3.new(w, door.Y, door.Z), Vector3.new(eastX, door.Y / 2, 0))
	fake.CanCollide = false
	-- Boulders so it reads as a rock, not a box (kept off the east face).
	part(f, "Boulder", Vector3.one * 14, CFrame.new(c + Vector3.new(-6, inner.Y + 7, -5)), ROCK, Enum.Material.Rock, Enum.PartType.Ball)
	part(f, "Boulder", Vector3.one * 11, CFrame.new(c + Vector3.new(-15, 5, 10)), ROCK, Enum.Material.Rock, Enum.PartType.Ball)
	part(f, "Boulder", Vector3.one * 9, CFrame.new(c + Vector3.new(2, inner.Y + 6, 8)), ROCK, Enum.Material.Rock, Enum.PartType.Ball)
	-- A couple of glowing mushrooms by the fake panel: the only hint.
	for _, z in { -4, 4.5 } do
		local mushroom = part(f, "Mushroom", Vector3.new(1.4, 0.8, 1.4), CFrame.new(c + Vector3.new(eastX + 3, 1.2, z)), Color3.fromRGB(120, 220, 255), Enum.Material.Neon, Enum.PartType.Ball)
		mushroom.CanCollide = false
		column(f, "MushroomStem", c + Vector3.new(eastX + 3, 0, z), 1, 0.4, WHITE)
	end
	local glow = part(f, "CaveGlow", Vector3.one, CFrame.new(c + Vector3.new(0, inner.Y - 1, 0)), ROCK)
	glow.Transparency = 1
	glow.CanCollide = false
	light(glow, Color3.fromRGB(120, 200, 255), 16, 0.8)
end

local function buildPerch(parent: Instance)
	local perch = MapLayout.PERCH
	local f = folder("SkyPerch", parent)
	column(f, "Pillar", perch.Center, MapLayout.PERCH_TOP - 2, perch.PillarWidth, ROCK, Enum.Material.Rock)
	for _, step in MapLayout.PERCH_STEPS do
		local p = boxPart(f, "Step", step, WHITE, Enum.Material.Glass)
		p.Transparency = 0.8
	end
	boxPart(f, "Island", MapLayout.PERCH_ISLAND, GRASS, Enum.Material.Grass)
end

local function buildWell(parent: Instance)
	local f = folder("WishingWell", parent)
	local center = MapLayout.WELL
	local radius = MapLayout.WELL_RADIUS
	for i = 1, 12 do
		local angle = (i - 0.5) / 12 * math.pi * 2
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		part(
			f,
			"WellStone",
			Vector3.new(2.3, 3, 1),
			CFrame.lookAt(center + offset + Vector3.new(0, 1.5, 0), center + Vector3.new(0, 1.5, 0)),
			STONE,
			Enum.Material.Cobblestone
		)
	end
	local water = column(f, "Water", center + Vector3.new(0, 0.3, 0), 0.4, radius * 2 - 1, WATER, Enum.Material.Glass)
	water.Transparency = 0.25
	water.CanCollide = false
	for _, side in { -1, 1 } do
		column(f, "WellPost", center + Vector3.new(side * (radius + 0.6), 0, 0), 8, 0.6, WOOD, Enum.Material.Wood)
	end
	part(f, "WellRoof", Vector3.new(radius * 2 + 3, 0.6, 5), CFrame.new(center + Vector3.new(0, 8.3, 0)), Color3.fromRGB(150, 60, 50), Enum.Material.WoodPlanks)

	local sensor = part(f, "WellSensor", Vector3.new(radius * 1.4, 1.5, radius * 1.4), CFrame.new(center + Vector3.new(0, 0.9, 0)), WATER)
	sensor.Transparency = 1
	sensor.CanCollide = false
	onTouch(sensor, "Well", function(player)
		teleport(player, MapLayout.UNDER_ROOM_LANDING)
	end)

	-- The room under the map.
	local room = folder("UnderRoom", parent)
	local floor = MapLayout.UNDER_ROOM
	local size = MapLayout.UNDER_ROOM_SIZE
	local wallColor = Color3.fromRGB(60, 90, 130)
	part(room, "Floor", Vector3.new(size.X, 2, size.Z), CFrame.new(floor - Vector3.new(0, 1, 0)), wallColor, Enum.Material.Slate)
	part(room, "Ceiling", Vector3.new(size.X, 2, size.Z), CFrame.new(floor + Vector3.new(0, size.Y + 1, 0)), wallColor, Enum.Material.Slate)
	for _, offset in { Vector3.new(size.X / 2 + 1, 0, 0), Vector3.new(-size.X / 2 - 1, 0, 0) } do
		part(room, "Wall", Vector3.new(2, size.Y, size.Z + 4), CFrame.new(floor + offset + Vector3.new(0, size.Y / 2, 0)), wallColor, Enum.Material.Slate)
	end
	for _, offset in { Vector3.new(0, 0, size.Z / 2 + 1), Vector3.new(0, 0, -size.Z / 2 - 1) } do
		part(room, "Wall", Vector3.new(size.X, size.Y, 2), CFrame.new(floor + offset + Vector3.new(0, size.Y / 2, 0)), wallColor, Enum.Material.Slate)
	end
	local glow = part(room, "RoomGlow", Vector3.one, CFrame.new(floor + Vector3.new(0, size.Y - 2, 0)), WATER)
	glow.Transparency = 1
	glow.CanCollide = false
	light(glow, Color3.fromRGB(120, 180, 255), 30, 1.2)
	local exit = part(room, "ExitPad", MapLayout.UNDER_EXIT.Size, CFrame.new(MapLayout.UNDER_EXIT.Position), Color3.fromRGB(120, 255, 200), Enum.Material.Neon)
	label(exit, "BACK UP", nil, Color3.fromRGB(120, 255, 200), 2.5)
	onTouch(exit, "WellExit", function(player)
		teleport(player, MapLayout.SPAWN + Vector3.new(0, 4, 0))
	end)
end

local function buildSecretOrbs(parent: Instance)
	local f = folder("SecretOrbs", parent)
	for _, secret in MapLayout.Secrets do
		local orb = part(f, secret.Key .. "Orb", Vector3.one * 2.4, CFrame.new(secret.Orb), ORB, Enum.Material.Neon, Enum.PartType.Ball)
		orb.CanCollide = false
		orb:SetAttribute("Bob", true)
		CollectionService:AddTag(orb, SPIN_TAG)
		light(orb, ORB, 14, 2)
		sparkles(orb, ORB)
		onTouch(orb, "Secret" .. secret.Key, function(player)
			findSecret(player, secret.Key)
		end)
	end
end


function MapService.build()
	local existing = workspace:FindFirstChild("Map")
	if existing then
		existing:Destroy()
	end
	mapFolder = folder("Map", workspace)
	Landscape.buildTerrain()
	buildHub(mapFolder)
	Landscape.dressPlaza(mapFolder:FindFirstChild("Hub") :: Instance)
	for _, obby in MapLayout.Obbies do
		buildObby(mapFolder, obby)
	end
	buildCave(mapFolder)
	buildPerch(mapFolder)
	buildWell(mapFolder)
	buildSecretOrbs(mapFolder)
	Landscape.scatter(mapFolder)
	Landscape.buildAreas(mapFolder)
	Landscape.setLighting()

	-- A shiny spawn pad.
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawn then
		spawn.Color = Color3.fromRGB(255, 214, 120)
		spawn.Material = Enum.Material.Marble
	end
end

function MapService.getFolder(): Folder
	return mapFolder
end

function MapService.foundSecrets(player: Player): { [string]: boolean }
	return table.clone(found[player] or {})
end

---------------------------------------------------------------------------
-- Studio-only test hooks
---------------------------------------------------------------------------

local function studioOnly()
	assert(RunService:IsStudio(), "MapService._test is Studio-only")
end

MapService._test = {
	startObby = function(player: Player, key: string)
		studioOnly()
		startObby(player, key)
	end,
	finishObby = function(player: Player, key: string): (boolean, string?)
		studioOnly()
		return finishObby(player, key)
	end,
	-- Pretend the run started `secondsAgo` seconds ago and landed on the
	-- platforms in order up to `reached` (all of them if left out).
	backdateStart = function(player: Player, key: string, secondsAgo: number, reached: number?)
		studioOnly()
		startObby(player, key)
		obbyStarts[player][key] = os.clock() - secondsAgo
		local obby = MapLayout.ObbyByKey[key]
		if obby then
			for index = 1, reached or #obby.Platforms do
				reachPlatform(player, key, index)
			end
		end
	end,
	reachPlatform = function(player: Player, key: string, index: number)
		studioOnly()
		reachPlatform(player, key, index)
	end,
	platformsReached = function(player: Player, key: string): number
		studioOnly()
		return platformsReached(player, key)
	end,
	findSecret = function(player: Player, key: string): boolean
		studioOnly()
		return findSecret(player, key)
	end,
	hitLava = function(player: Player, key: string)
		studioOnly()
		hitLava(player, key)
	end,
	reset = function(player: Player)
		studioOnly()
		obbyStarts[player] = nil
		obbyProgress[player] = nil
		found[player] = nil
		lastTouch[player] = nil
	end,
	mute = function(player: Player, value: boolean)
		studioOnly()
		if value then
			muted[player] = true
		else
			muted[player] = nil
		end
	end,
}

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function MapService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	mapEvent = Instance.new("RemoteEvent")
	mapEvent.Name = "MapEvent"
	mapEvent.Parent = remotes

	MapService.build()

	Players.PlayerRemoving:Connect(function(player)
		obbyStarts[player] = nil
		obbyProgress[player] = nil
		found[player] = nil
		lastTouch[player] = nil
		muted[player] = nil
	end)
end

return MapService
