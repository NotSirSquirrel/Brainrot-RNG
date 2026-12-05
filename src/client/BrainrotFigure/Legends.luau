--!strict
--[[
	Legends: one-off showpieces for the Brainrots rarer than 1 in a million.
	Each stands on a glowing pedestal and is built from the same soft shapes
	as everything else (Kit), with neon, orbiting rings, wings, crowns and
	giant props on top. Picked by BrainrotLooks.LEGENDS.
]]

local Kit = require(script.Parent:WaitForChild("Kit"))

type Ctx = Kit.Ctx

local Props = Kit.Props
local WHITE, INK, GOLD, RED, NEON = Kit.WHITE, Kit.INK, Kit.GOLD, Kit.RED, Kit.NEON
local ball, egg, capsule, drum, rbox, ring, star = Kit.ball, Kit.egg, Kit.capsule, Kit.drum, Kit.rbox, Kit.ring, Kit.star
local shade, tint = Kit.shade, Kit.tint

local Legends: { [string]: (Ctx) -> () } = {}

local CYAN = Color3.fromRGB(0, 235, 255)
local MAGENTA = Color3.fromRGB(255, 50, 200)
local VIOLET = Color3.fromRGB(140, 70, 255)
local MATRIX = Color3.fromRGB(60, 255, 110)
local SPACE = Color3.fromRGB(20, 12, 40)

---------------------------------------------------------------------------
-- Shared pieces
---------------------------------------------------------------------------

-- A two-step glowing pedestal; figures stand on top of it (y = 0.5).
local function pedestal(ctx: Ctx, color: Color3, glow: Color3?)
	drum(ctx, "Pedestal", Vector3.new(0, 0.18, 0), 0.36, 3.6, shade(color, 0.55), Enum.Material.Marble)
	drum(ctx, "Pedestal", Vector3.new(0, 0.42, 0), 0.16, 2.9, shade(color, 0.35), Enum.Material.Marble)
	ring(ctx, "PedestalGlow", Vector3.new(0, 0.38, 0), 1.75, 0.16, glow or color, NEON, nil, 24)
end

-- Lifts everything built inside `fn` by `y` (so figures stand on a pedestal).
local function raised(ctx: Ctx, y: number, fn: () -> ())
	local before: { [Instance]: boolean } = {}
	for _, child in ctx.Model:GetChildren() do
		before[child] = true
	end
	fn()
	local lift = CFrame.new(0, y, 0)
	for _, child in ctx.Model:GetChildren() do
		if not before[child] and child:IsA("BasePart") then
			child.CFrame = lift * child.CFrame
		end
	end
	ctx.Head += Vector3.new(0, y, 0)
	for index, hand in ctx.Hands do
		ctx.Hands[index] = hand + Vector3.new(0, y, 0)
	end
end

local function hero(ctx: Ctx, opts: Kit.ChibiOptions)
	raised(ctx, 0.5, function()
		Kit.chibi(ctx, opts)
	end)
end

local function top(ctx: Ctx): Vector3
	return ctx.Head + Vector3.new(0, ctx.HeadR * 0.85, 0)
end

local function hand(ctx: Ctx, index: number): Vector3
	return ctx.Hands[index] or ctx.Head
end

local function crown(ctx: Ctx, color: Color3, gem: Color3, scale: number?)
	local k = scale or 1
	local t = top(ctx) + Vector3.new(0, 0.12 * k, 0)
	drum(ctx, "CrownBand", t, 0.3 * k, ctx.HeadR * 1.25 * k, color, Enum.Material.Metal)
	for i = 1, 7 do
		local angle = (i - 1) / 7 * math.pi * 2
		local at = t + Vector3.new(math.cos(angle) * ctx.HeadR * 0.55 * k, 0.3 * k, math.sin(angle) * ctx.HeadR * 0.55 * k)
		capsule(ctx, "CrownSpike", at - Vector3.new(0, 0.15 * k, 0), at + Vector3.new(0, 0.2 * k, 0), 0.16 * k, color, Enum.Material.Metal)
		ball(ctx, "CrownGem", 0.15 * k, at + Vector3.new(0, 0.3 * k, 0), gem, NEON)
	end
end

-- Big feathered wings behind the body.
local function wings(ctx: Ctx, color: Color3, span: number, material: Enum.Material?)
	local back = Vector3.new(0, 2.4, 0.55)
	for _, side in { -1, 1 } do
		for k = 1, 4 do
			local length = span * (1.15 - k * 0.18)
			local tilt = 0.9 - k * 0.32
			local root = back + Vector3.new(side * 0.3, -k * 0.08, k * 0.04)
			local tip = root + Vector3.new(side * math.cos(tilt) * length, math.sin(tilt) * length, 0.25)
			capsule(ctx, "Feather", root, tip, 0.55 - k * 0.07, tint(color, k * 0.08), material or NEON).Transparency = 0.1
		end
	end
end

-- A tilted ring of beads around the figure, like a planet's.
local function orbit(ctx: Ctx, y: number, radius: number, color: Color3, tilt: number, beads: number?)
	ring(ctx, "Orbit", Vector3.new(0, y, 0), radius, 0.18, color, NEON, CFrame.Angles(tilt, 0, tilt * 0.4), beads or 28)
end

-- Little moons circling at `y`.
local function moons(ctx: Ctx, y: number, radius: number, colors: { Color3 })
	for i, color in colors do
		local angle = i / #colors * math.pi * 2 + 0.4
		ball(ctx, "Moon", 0.55, Vector3.new(math.cos(angle) * radius, y + math.sin(i * 2.1) * 0.5, math.sin(angle) * radius), color, NEON)
	end
end

local function aura(ctx: Ctx, color: Color3, height: number)
	for i = 1, 14 do
		local angle = i / 14 * math.pi * 2
		local r = 1.6 + (i % 2) * 0.25
		local spike = capsule(ctx, "Aura", Vector3.new(math.cos(angle) * r, 0.6, math.sin(angle) * r), Vector3.new(math.cos(angle) * (r + 0.3), height + (i % 3) * 0.5, math.sin(angle) * (r + 0.3)), 0.24, color, NEON)
		spike.Transparency = 0.45
	end
end

local function monolith(ctx: Ctx, at: Vector3, size: Vector3, color: Color3, text: string, glow: Color3)
	rbox(ctx, "Panel", size, CFrame.new(at), color, nil, 0.2)
	Kit.digits(ctx, text, CFrame.new(at - Vector3.new(0, 0, size.Z / 2 + 0.04)), math.min(size.Y * 0.4, size.X / (#text * 0.8)), glow)
end

---------------------------------------------------------------------------
-- Glitch and computer
---------------------------------------------------------------------------

function Legends.Matrix(ctx: Ctx)
	pedestal(ctx, INK, MATRIX)
	hero(ctx, { Body = INK, Skin = Color3.fromRGB(30, 40, 35), Poses = { "Out", "Out" }, Face = { Mouth = "Smirk", EyeStyle = "Glow", EyeColor = MATRIX, R = 0.95 } })
	-- Trench coat tails and shades
	for _, side in { -1, 1 } do
		egg(ctx, "CoatTail", Vector3.new(0.6, 1.4, 0.3), CFrame.new(side * 0.4, 1.1, 0.35) * CFrame.Angles(0.25, 0, side * 0.15), INK)
		rbox(ctx, "Lens", Vector3.new(0.55, 0.26, 0.06), CFrame.new(ctx.Head + Vector3.new(side * 0.32, 0.12, -0.9)), INK, Enum.Material.Glass, 0.1)
	end
	-- Falling code rain on every side
	for column = 1, 12 do
		local angle = column / 12 * math.pi * 2
		local x, z = math.cos(angle) * 2.1, math.sin(angle) * 2.1
		if z < -1.2 then
			continue -- keep the face clear
		end
		for row = 0, 4 + column % 3 do
			local glyph = rbox(ctx, "Code", Vector3.new(0.16, 0.24, 0.05), CFrame.new(x, 1.0 + row * 0.42 + (column % 4) * 0.2, z) * CFrame.Angles(0, -angle - math.pi / 2, 0), if row == 0 then WHITE else MATRIX, NEON, 0.03)
			glyph.Transparency = row * 0.1
		end
	end
	-- Dodged bullets
	for i = 1, 3 do
		capsule(ctx, "Bullet", Vector3.new(-1.6 + i * 0.4, 3.2 + i * 0.25, -0.9), Vector3.new(-1.3 + i * 0.4, 3.2 + i * 0.25, -0.9), 0.14, Kit.METAL, Enum.Material.Metal)
	end
end

function Legends.Glitch(ctx: Ctx)
	pedestal(ctx, INK, MAGENTA)
	local body = ctx.Look.Primary
	hero(ctx, { Body = body, Poses = { "Up", "Out" }, Face = { Mouth = "Teeth", EyeStyle = "Spiral", R = 0.95 } })
	-- Split RGB copies and pixel shards
	for _, side in { -1, 1 } do
		local ghost = ball(ctx, "Glitch", 1.9, ctx.Head + Vector3.new(side * 0.35, 0, 0.2), if side < 0 then Color3.fromRGB(255, 40, 60) else Color3.fromRGB(40, 220, 255), NEON)
		ghost.Transparency = 0.7
	end
	for i = 1, 22 do
		local angle = i * 2.4
		local r = 1.5 + (i % 4) * 0.3
		rbox(ctx, "Pixel", Vector3.one * (0.2 + (i % 3) * 0.12), CFrame.new(math.cos(angle) * r, 0.9 + (i * 0.37) % 3.8, math.sin(angle) * r), Color3.fromHSV((i * 0.13) % 1, 0.8, 1), NEON, 0.03)
	end
	monolith(ctx, Vector3.new(0, 5.0, 0), Vector3.new(2.2, 0.6, 0.15), INK, "0.5 BIT", MAGENTA)
end

function Legends.SystemCrash(ctx: Ctx)
	pedestal(ctx, Color3.fromRGB(20, 60, 160), CYAN)
	-- A giant monitor showing the crash screen, with a melting face.
	local screenBlue = Color3.fromRGB(20, 70, 200)
	raised(ctx, 0.5, function()
		Kit.legs(ctx, Kit.METAL, 0.8, 0.35, INK)
		rbox(ctx, "Monitor", Vector3.new(3.2, 2.4, 0.7), CFrame.new(0, 2.3, 0), Color3.fromRGB(40, 40, 50), nil, 0.25)
		rbox(ctx, "Screen", Vector3.new(2.8, 2.0, 0.08), CFrame.new(0, 2.3, -0.36), screenBlue, NEON, 0.15)
		Kit.setHead(ctx, Vector3.new(0, 2.5, 0), 1.0)
		Kit.face(ctx, Vector3.new(0, 2.55, -0.42), 1.6, { Mouth = "Frown", Brows = "Sad", EyeStyle = "Spiral", EyeColor = WHITE })
		Kit.digits(ctx, "2147483647", CFrame.new(0, 1.55, -0.42), 0.24, WHITE)
		Kit.arms(ctx, 2.1, 1.55, Color3.fromRGB(40, 40, 50), { "Up", "Face" })
	end)
	-- Error windows popping out all around
	for i = 1, 7 do
		local angle = i / 7 * math.pi * 2
		local at = Vector3.new(math.cos(angle) * 2.3, 1.6 + (i % 3) * 1.1, math.sin(angle) * 1.6)
		local window = rbox(ctx, "ErrorWindow", Vector3.new(1.0, 0.65, 0.06), CFrame.lookAt(at, Vector3.new(0, at.Y, 0)) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(230, 230, 235), nil, 0.06)
		rbox(ctx, "TitleBar", Vector3.new(1.0, 0.15, 0.07), window.CFrame * CFrame.new(0, 0.25, 0), screenBlue, NEON, 0.03)
		ball(ctx, "ErrorX", 0.22, window.CFrame * Vector3.new(-0.3, -0.05, 0.05), RED, NEON)
	end
	for i = 1, 6 do
		capsule(ctx, "Spark", Vector3.new(math.sin(i) * 1.6, 3.6 + i * 0.1, -0.5), Vector3.new(math.sin(i) * 1.9, 3.9 + i * 0.15, -0.6), 0.1, Color3.fromRGB(255, 240, 120), NEON)
	end
end

function Legends.Creator(ctx: Ctx)
	pedestal(ctx, INK, RED)
	-- A hooded programmer god at a floating terminal, reality's code orbiting.
	local robe = Color3.fromRGB(25, 20, 35)
	hero(ctx, { Body = robe, Skin = Color3.fromRGB(15, 10, 20), Poses = { "Hold", "Hold" }, Face = { Mouth = "None", EyeStyle = "Glow", EyeColor = RED, R = 0.95 } })
	egg(ctx, "Hood", Vector3.new(2.25, 2.3, 2.2), CFrame.new(ctx.Head + Vector3.new(0, 0.12, 0.22)), robe)
	egg(ctx, "Robe", Vector3.new(1.8, 1.8, 1.4), CFrame.new(0, 1.3, 0.1), robe)
	rbox(ctx, "Keyboard", Vector3.new(1.6, 0.1, 0.6), CFrame.new(0, 2.0, -1.0) * CFrame.Angles(-0.3, 0, 0), INK, nil, 0.05)
	rbox(ctx, "Hologram", Vector3.new(2.6, 1.4, 0.05), CFrame.new(0, 3.1, -1.6) * CFrame.Angles(-0.15, 0, 0), RED, NEON, 0.1).Transparency = 0.55
	Kit.digits(ctx, "DEADBEEF", CFrame.new(0, 3.1, -1.66) * CFrame.Angles(-0.15, 0, 0), 0.3, WHITE)
	for i = 1, 3 do
		orbit(ctx, 2.4, 2.0 + i * 0.3, Color3.fromHSV(0.0 + i * 0.04, 0.9, 1), 0.35 * i - 0.7, 20)
	end
	-- Planets being written into existence
	moons(ctx, 4.6, 2.4, { CYAN, MAGENTA, GOLD, MATRIX })
end

---------------------------------------------------------------------------
-- Cosmic
---------------------------------------------------------------------------

function Legends.Trinity(ctx: Ctx)
	pedestal(ctx, GOLD, Color3.fromRGB(255, 240, 160))
	-- Three heads on one body: the holy trinity of brainrot.
	local body = ctx.Look.Primary
	hero(ctx, { Body = body, Poses = { "Up", "Up" }, Face = { Mouth = "Grin", EyeStyle = "Star", R = 0.95 } })
	local main = ctx.Head
	for _, side in { -1, 1 } do
		local h = main + Vector3.new(side * 1.25, -0.35, 0.15)
		ball(ctx, "SideHead", 1.4, h, tint(body, 0.15))
		Kit.face(ctx, h - Vector3.new(0, 0, 0.68), 1.0, { Mouth = if side < 0 then "Open" else "Smirk", R = 0.7 })
	end
	for i = 1, 3 do
		local x = (i - 2) * 1.25
		ring(ctx, "Halo", Vector3.new(x, main.Y + (if i == 2 then 1.35 else 0.95), main.Z), 0.5, 0.14, Color3.fromRGB(255, 245, 180), NEON, nil, 14)
	end
	wings(ctx, WHITE, 2.6, Enum.Material.SmoothPlastic)
	-- A glowing triangle behind
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + math.pi / 2
		local b = (i + 1) / 3 * math.pi * 2 + math.pi / 2
		capsule(ctx, "Triangle", Vector3.new(math.cos(a) * 2.4, 3.2 + math.sin(a) * 2.4, 1.0), Vector3.new(math.cos(b) * 2.4, 3.2 + math.sin(b) * 2.4, 1.0), 0.2, GOLD, NEON)
	end
end

function Legends.Jester(ctx: Ctx)
	pedestal(ctx, VIOLET, MAGENTA)
	hero(ctx, { Body = VIOLET, Skin = WHITE, Poses = { "Wave", "Hold" }, Face = { Mouth = "Grin", Brows = "Raised", EyeStyle = "Star", EyeColor = MAGENTA, R = 0.95 } })
	-- Three-pointed jester hat with bells
	local t = top(ctx)
	for i, angle in { -0.9, 0, 0.9 } do
		local tip = t + Vector3.new(math.sin(angle) * 1.3, 0.9 + math.cos(angle) * 0.3, 0.2)
		capsule(ctx, "HatPoint", t, tip, 0.5 - math.abs(angle) * 0.1, if i == 2 then GOLD else MAGENTA)
		ball(ctx, "Bell", 0.28, tip, GOLD, NEON)
	end
	-- A cosmic joke: a laughing moon on a stick and stars spinning.
	capsule(ctx, "Stick", hand(ctx, 2), hand(ctx, 2) + Vector3.new(0.2, 1.4, -0.2), 0.12, GOLD, Enum.Material.Metal)
	local moon = hand(ctx, 2) + Vector3.new(0.25, 1.8, -0.25)
	ball(ctx, "Moon", 0.9, moon, Color3.fromRGB(255, 245, 190), NEON)
	Kit.face(ctx, moon - Vector3.new(0, 0, 0.44), 0.6, { Mouth = "Grin", EyeStyle = "Sleepy", R = 0.45 })
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2
		star(ctx, "Star", Vector3.new(math.cos(angle) * 2.2, 3.4 + math.sin(i * 1.7) * 0.8, math.sin(angle) * 2.2), 0.5, Color3.fromHSV(i / 6, 0.6, 1), NEON)
	end
end

function Legends.Void(ctx: Ctx)
	pedestal(ctx, SPACE, VIOLET)
	-- A silhouette made of night sky, holding the lost number.
	hero(ctx, { Body = SPACE, Poses = { "Hold", "Hold" }, Face = { Mouth = "None", EyeStyle = "Glow", EyeColor = WHITE, R = 0.95 } })
	for i = 1, 24 do
		local angle = i * 2.39
		local y = 0.9 + (i * 0.17) % 3.4
		ball(ctx, "StarDust", 0.12 + (i % 3) * 0.05, Vector3.new(math.cos(angle) * 0.55, y, -0.4 + math.sin(angle) * 0.2), WHITE, NEON)
	end
	local orb = (hand(ctx, 1) + hand(ctx, 2)) / 2 + Vector3.new(0, 0.35, -0.2)
	ball(ctx, "LostOrb", 0.9, orb, VIOLET, NEON).Transparency = 0.3
	Kit.digits(ctx, "?", CFrame.new(orb - Vector3.new(0, 0, 0.5)), 0.5, WHITE)
	orbit(ctx, 2.6, 2.2, VIOLET, 0.5)
	orbit(ctx, 2.6, 2.5, Color3.fromRGB(60, 40, 120), -0.4)
	ring(ctx, "VoidHalo", top(ctx) + Vector3.new(0, 0.5, 0.3), 0.7, 0.18, INK, Enum.Material.SmoothPlastic, nil, 16)
end

function Legends.BlackHole(ctx: Ctx)
	pedestal(ctx, SPACE, Color3.fromRGB(255, 140, 40))
	-- A black sphere with a blazing accretion disc, eyes peering out.
	local c = Vector3.new(0, 3.0, 0)
	ball(ctx, "EventHorizon", 2.6, c, Color3.new(0, 0, 0))
	Kit.setHead(ctx, c, 1.3)
	Kit.face(ctx, c - Vector3.new(0, 0, 1.28), 1.6, { Mouth = "Wide", EyeStyle = "Glow", EyeColor = Color3.fromRGB(255, 170, 60), R = 1.3 })
	for i, color in { Color3.fromRGB(255, 240, 180), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 80, 30), Color3.fromRGB(200, 40, 120) } do
		ring(ctx, "AccretionDisc", c, 1.55 + i * 0.32, 0.32 - i * 0.03, color, NEON, CFrame.Angles(0.35, 0, 0.12), 34)
	end
	ring(ctx, "PhotonRing", c, 1.45, 0.12, WHITE, NEON, CFrame.Angles(math.pi / 2, 0, 0), 26)
	-- Memes being pulled in
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2
		local r = 3.0 + (i % 2) * 0.4
		capsule(ctx, "Spaghettified", c + Vector3.new(math.cos(angle) * r, math.sin(i) * 0.7, math.sin(angle) * r), c + Vector3.new(math.cos(angle + 0.3) * (r - 0.7), math.sin(i) * 0.5, math.sin(angle + 0.3) * (r - 0.7)), 0.22, Color3.fromHSV(i / 6, 0.6, 1), NEON)
	end
	-- A slim stand so it floats above the pedestal
	capsule(ctx, "Stem", Vector3.new(0, 0.5, 0), Vector3.new(0, 1.6, 0), 0.3, Color3.fromRGB(255, 140, 40), NEON).Transparency = 0.4
end

function Legends.Stairway(ctx: Ctx)
	pedestal(ctx, WHITE, Color3.fromRGB(255, 245, 190))
	-- A spiral of glowing steps up to a haloed figure in the clouds.
	for i = 0, 9 do
		local angle = i * 0.62
		local y = 0.55 + i * 0.34
		rbox(ctx, "Step", Vector3.new(0.9, 0.18, 0.6), CFrame.new(math.cos(angle) * 1.4, y, math.sin(angle) * 1.4) * CFrame.Angles(0, -angle, 0), tint(GOLD, 0.4 + i * 0.05), NEON, 0.06)
	end
	raised(ctx, 3.4, function()
		Props.cloud(ctx, Vector3.new(0, 0.1, 0), 2.0, WHITE)
		Kit.chibi(ctx, { Body = WHITE, Skin = ctx.Look.Primary, Poses = { "Up", "Up" }, Face = { Mouth = "Smile", EyeStyle = "Sleepy", Cheeks = true, R = 0.95 } })
	end)
	ring(ctx, "Halo", top(ctx) + Vector3.new(0, 0.4, 0), 0.6, 0.16, Color3.fromRGB(255, 245, 180), NEON, nil, 16)
	for _, side in { -1, 1 } do
		for k = 1, 3 do
			local root = ctx.Head + Vector3.new(side * 0.5, -1.2, 0.5)
			capsule(ctx, "Feather", root, root + Vector3.new(side * (2.2 - k * 0.4), 1.4 - k * 0.5, 0.3), 0.5, WHITE, NEON).Transparency = 0.15
		end
	end
	-- Light beams from above
	for i = 1, 5 do
		local x = (i - 3) * 0.8
		local beam = capsule(ctx, "Beam", Vector3.new(x, 9.5, 0.8), Vector3.new(x * 1.6, 1.0, 0.8), 0.35, Color3.fromRGB(255, 250, 220), NEON)
		beam.Transparency = 0.75
	end
end

function Legends.Monarch(ctx: Ctx)
	pedestal(ctx, Color3.fromRGB(70, 30, 110), GOLD)
	-- A celestial chad king, jaw sharp as a blade, on a starry robe.
	local robe = Color3.fromRGB(90, 40, 160)
	hero(ctx, { Body = robe, Skin = ctx.Look.Skin, Poses = { "Hip", "Hold" }, Face = { Mouth = "Flat", Brows = "Angry", EyeStyle = "Glow", EyeColor = CYAN, R = 0.95 }, Wide = 1.2 })
	-- The jawline
	capsule(ctx, "Jaw", ctx.Head + Vector3.new(-0.75, -0.35, -0.3), ctx.Head + Vector3.new(0, -0.95, -0.55), 0.35, ctx.Look.Skin)
	capsule(ctx, "Jaw", ctx.Head + Vector3.new(0.75, -0.35, -0.3), ctx.Head + Vector3.new(0, -0.95, -0.55), 0.35, ctx.Look.Skin)
	crown(ctx, GOLD, CYAN, 1.1)
	Props.cape(ctx, ctx.Head - Vector3.new(0, 0.95, 0), 2.4, 2.4, robe)
	for i = 1, 10 do
		ball(ctx, "RobeStar", 0.16, Vector3.new(math.sin(i * 2.1) * 1.0, 0.9 + i * 0.22, 1.15), WHITE, NEON)
	end
	capsule(ctx, "Sceptre", hand(ctx, 2) - Vector3.new(0, 0.6, 0), hand(ctx, 2) + Vector3.new(0, 1.6, 0), 0.16, GOLD, Enum.Material.Metal)
	star(ctx, "SceptreStar", hand(ctx, 2) + Vector3.new(0, 1.95, 0), 0.8, CYAN, NEON)
	orbit(ctx, 3.0, 2.4, GOLD, 0.25)
end

function Legends.PiArchitect(ctx: Ctx)
	pedestal(ctx, Color3.fromRGB(20, 60, 110), CYAN)
	hero(ctx, { Body = Color3.fromRGB(40, 90, 160), Skin = ctx.Look.Primary, Poses = { "Hold", "Up" }, Face = { Mouth = "Smirk", Brows = "Raised", EyeStyle = "Glow", EyeColor = CYAN, R = 0.95 } })
	-- Hard hat and blueprints; a huge glowing pi held aloft.
	egg(ctx, "HardHat", Vector3.new(2.05, 1.0, 2.05), CFrame.new(ctx.Head + Vector3.new(0, 0.55, 0)), GOLD)
	egg(ctx, "HatBrim", Vector3.new(2.3, 0.14, 2.3), CFrame.new(ctx.Head + Vector3.new(0, 0.35, 0)), GOLD)
	Kit.digits(ctx, "π", CFrame.new(hand(ctx, 2) + Vector3.new(0, 0.95, -0.1)), 1.3, CYAN)
	rbox(ctx, "Blueprint", Vector3.new(1.3, 0.9, 0.05), CFrame.new(hand(ctx, 1) + Vector3.new(0, 0.2, -0.15)) * CFrame.Angles(-0.4, 0, 0), Color3.fromRGB(40, 100, 220), NEON, 0.05)
	-- Digits of pi spiralling round
	local text = "3.14159265"
	for i = 1, #text do
		local angle = i / #text * math.pi * 2
		local at = Vector3.new(math.cos(angle) * 2.3, 1.2 + i * 0.36, math.sin(angle) * 2.3)
		Kit.digits(ctx, string.sub(text, i, i), CFrame.lookAt(at, Vector3.new(at.X * 2, at.Y, at.Z * 2)), 0.45, WHITE)
	end
	-- A wireframe planet being built
	ring(ctx, "Wire", Vector3.new(0, 5.1, 0.4), 0.9, 0.1, CYAN, NEON, nil, 18)
	ring(ctx, "Wire", Vector3.new(0, 5.1, 0.4), 0.9, 0.1, CYAN, NEON, CFrame.Angles(math.pi / 2, 0, 0), 18)
	ring(ctx, "Wire", Vector3.new(0, 5.1, 0.4), 0.9, 0.1, CYAN, NEON, CFrame.Angles(0, 0, math.pi / 2), 18)
end

function Legends.Omega(ctx: Ctx)
	pedestal(ctx, INK, GOLD)
	-- The final form: armoured, six-winged, with an omega crest.
	local armor = Color3.fromRGB(240, 235, 255)
	hero(ctx, { Body = armor, Skin = ctx.Look.Primary, Poses = { "Up", "Fist" }, Face = { Mouth = "Grin", Brows = "Angry", EyeStyle = "Glow", EyeColor = GOLD, R = 0.95 }, Wide = 1.2 })
	for _, side in { -1, 1 } do
		egg(ctx, "Pauldron", Vector3.new(0.9, 0.6, 0.9), CFrame.new(side * 0.95, 2.3, 0), GOLD, Enum.Material.Metal)
	end
	wings(ctx, GOLD, 3.2)
	wings(ctx, MAGENTA, 2.2)
	-- Omega crest: a horseshoe of beads with two feet
	local crest = top(ctx) + Vector3.new(0, 0.7, 0)
	for i = 0, 10 do
		local a = math.pi * (-0.15 + i * 0.13)
		ball(ctx, "Omega", 0.26, crest + Vector3.new(math.cos(a) * 0.55, math.sin(a) * 0.55, 0), GOLD, NEON)
	end
	for _, side in { -1, 1 } do
		capsule(ctx, "OmegaFoot", crest + Vector3.new(side * 0.5, -0.15, 0), crest + Vector3.new(side * 0.85, -0.15, 0), 0.24, GOLD, NEON)
	end
	aura(ctx, GOLD, 4.2)
end

function Legends.Galactic(ctx: Ctx)
	pedestal(ctx, SPACE, CYAN)
	-- A cosmic overlord with a galaxy for a cape and planets for moons.
	hero(ctx, { Body = SPACE, Skin = ctx.Look.Primary, Poses = { "Out", "Up" }, Face = { Mouth = "Smirk", EyeStyle = "Star", EyeColor = CYAN, R = 0.95 } })
	crown(ctx, CYAN, MAGENTA)
	Props.cape(ctx, ctx.Head - Vector3.new(0, 0.95, 0), 2.4, 2.4, VIOLET)
	for i = 1, 30 do
		local angle = i * 0.55
		local r = 0.3 + i * 0.07
		ball(ctx, "Galaxy", 0.18, Vector3.new(math.cos(angle) * r, 2.4 + math.sin(angle) * r * 0.6, 1.3), Color3.fromHSV(0.55 + (i % 5) * 0.06, 0.5, 1), NEON)
	end
	ball(ctx, "Planet", 1.0, hand(ctx, 2) + Vector3.new(0, 0.5, 0), Color3.fromRGB(255, 140, 80))
	ring(ctx, "PlanetRing", hand(ctx, 2) + Vector3.new(0, 0.5, 0), 0.75, 0.1, GOLD, NEON, CFrame.Angles(0.4, 0, 0.2), 18)
	moons(ctx, 3.2, 2.5, { CYAN, MAGENTA, GOLD, MATRIX, WHITE })
end

---------------------------------------------------------------------------
-- Slots, numbers and the rest
---------------------------------------------------------------------------

function Legends.SlotTitan(ctx: Ctx)
	pedestal(ctx, Color3.fromRGB(120, 20, 30), GOLD)
	-- A towering golden slot machine with a face, hitting the jackpot.
	raised(ctx, 0.5, function()
		rbox(ctx, "Cabinet", Vector3.new(2.6, 3.4, 1.4), CFrame.new(0, 1.9, 0), Color3.fromRGB(200, 30, 50), nil, 0.4)
		rbox(ctx, "Topper", Vector3.new(2.2, 0.9, 1.2), CFrame.new(0, 4.0, 0), GOLD, Enum.Material.Metal, 0.35)
		Kit.setHead(ctx, Vector3.new(0, 4.0, 0), 1.0)
		Kit.face(ctx, Vector3.new(0, 4.0, -0.62), 1.3, { Mouth = "Grin", EyeStyle = "Star", EyeColor = GOLD })
		rbox(ctx, "Window", Vector3.new(2.2, 1.0, 0.1), CFrame.new(0, 2.6, -0.7), WHITE, nil, 0.1)
		Kit.digits(ctx, "777", CFrame.new(0, 2.6, -0.77), 0.7, RED)
		rbox(ctx, "Tray", Vector3.new(1.8, 0.35, 0.5), CFrame.new(0, 0.6, -0.8), GOLD, Enum.Material.Metal, 0.12)
		capsule(ctx, "Lever", Vector3.new(1.4, 2.4, 0), Vector3.new(1.75, 3.6, 0), 0.16, Kit.METAL, Enum.Material.Metal)
		ball(ctx, "LeverKnob", 0.45, Vector3.new(1.75, 3.7, 0), RED, NEON)
		Kit.arms(ctx, 2.4, 1.3, Color3.fromRGB(200, 30, 50), { "Up", "Down" })
	end)
	-- Bulbs round the topper and a fountain of coins
	for i = 1, 12 do
		local angle = i / 12 * math.pi * 2
		ball(ctx, "Bulb", 0.2, Vector3.new(math.cos(angle) * 1.15, 4.5 + math.sin(angle) * 0.5, -0.62), if i % 2 == 0 then GOLD else WHITE, NEON)
	end
	for i = 1, 14 do
		local angle = i * 0.9
		local side = if i % 2 == 0 then 1 else -1
		Props.coin(ctx, Vector3.new(side * (1.6 + (i % 3) * 0.35), 0.9 + i * 0.22, -0.6 + math.sin(angle) * 0.4), 0.45)
	end
end

function Legends.Countdown(ctx: Ctx)
	pedestal(ctx, INK, RED)
	-- A rocket-strapped figure counting down to launch.
	hero(ctx, { Body = Color3.fromRGB(230, 230, 240), Skin = ctx.Look.Primary, Poses = { "Up", "Point" }, Face = { Mouth = "Open", Brows = "Up", R = 0.95 } })
	-- Space helmet bubble
	ball(ctx, "Helmet", 2.4, ctx.Head, Color3.fromRGB(180, 220, 255), Enum.Material.Glass).Transparency = 0.6
	for _, side in { -1, 1 } do
		capsule(ctx, "Rocket", Vector3.new(side * 0.85, 1.5, 0.75), Vector3.new(side * 0.85, 3.0, 0.75), 0.6, Color3.fromRGB(230, 230, 240))
		egg(ctx, "RocketNose", Vector3.new(0.6, 0.6, 0.6), CFrame.new(side * 0.85, 3.2, 0.75), RED)
		egg(ctx, "Flame", Vector3.new(0.5, 1.3, 0.5), CFrame.new(side * 0.85, 0.9, 0.75), Color3.fromRGB(255, 150, 40), NEON)
	end
	monolith(ctx, Vector3.new(0, 5.6, 0), Vector3.new(2.8, 1.0, 0.2), INK, "3 2 1", RED)
end

function Legends.Apocalypse(ctx: Ctx)
	pedestal(ctx, Color3.fromRGB(60, 10, 10), Color3.fromRGB(255, 90, 30))
	-- A meteor-riding doom bringer showing the cursed number.
	hero(ctx, { Body = Color3.fromRGB(50, 20, 20), Skin = Color3.fromRGB(255, 110, 60), Poses = { "Up", "Up" }, Face = { Mouth = "Teeth", Brows = "Angry", EyeStyle = "Glow", EyeColor = GOLD, R = 0.95 } })
	for _, side in { -1, 1 } do
		capsule(ctx, "Horn", ctx.Head + Vector3.new(side * 0.6, 0.7, 0), ctx.Head + Vector3.new(side * 1.2, 1.6, 0.1), 0.28, INK)
	end
	-- Meteors raining down
	for i = 1, 5 do
		local at = Vector3.new(-2.4 + i * 0.95, 5.0 + (i % 2) * 0.8, 0.6)
		ball(ctx, "Meteor", 0.55, at, Color3.fromRGB(90, 60, 50))
		capsule(ctx, "MeteorTrail", at, at + Vector3.new(0.8, 1.0, 0), 0.35, Color3.fromRGB(255, 130, 40), NEON).Transparency = 0.3
	end
	monolith(ctx, Vector3.new(0, 2.0, -1.4), Vector3.new(2.2, 0.8, 0.2), INK, "69 420", Color3.fromRGB(255, 90, 30))
	aura(ctx, Color3.fromRGB(255, 80, 30), 3.6)
end

function Legends.Sequence(ctx: Ctx)
	pedestal(ctx, Color3.fromRGB(10, 40, 50), CYAN)
	-- A golden spiral of growing orbs (1 1 2 3 5 8) round a calm sage.
	hero(ctx, { Body = Color3.fromRGB(30, 90, 110), Skin = ctx.Look.Primary, Poses = { "Pray", "Pray" }, Face = { Mouth = "Smile", EyeStyle = "Sleepy", R = 0.95 } })
	local sizes = { 1, 1, 2, 3, 5, 8, 13 }
	for i, n in sizes do
		local angle = i * 1.1
		local r = 0.9 + i * 0.3
		local at = Vector3.new(math.cos(angle) * r, 1.5 + i * 0.5, math.sin(angle) * r)
		ball(ctx, "SpiralOrb", 0.25 + n * 0.06, at, Color3.fromHSV(0.12 + i * 0.07, 0.7, 1), NEON)
	end
	monolith(ctx, Vector3.new(0, 5.9, 0.4), Vector3.new(2.6, 0.6, 0.15), INK, "1 1 2 3 5 8", CYAN)
end

function Legends.Equation(ctx: Ctx)
	pedestal(ctx, INK, Color3.fromRGB(255, 220, 90))
	-- A wild-haired genius surrounded by a forbidden blackboard.
	hero(ctx, { Body = WHITE, Skin = ctx.Look.Primary, Poses = { "Point", "Hold" }, Face = { Mouth = "Open", Brows = "Up", EyeStyle = "Spiral", R = 0.95 } })
	for i = 1, 9 do
		local angle = i / 9 * math.pi * 2
		ball(ctx, "WildHair", 0.7, ctx.Head + Vector3.new(math.cos(angle) * 0.85, 0.6 + math.sin(angle) * 0.35, math.sin(angle) * 0.5 + 0.2), WHITE)
	end
	rbox(ctx, "Chalkboard", Vector3.new(4.2, 2.2, 0.15), CFrame.new(0, 3.4, 1.2), Color3.fromRGB(30, 60, 45), nil, 0.1)
	Kit.digits(ctx, "E=MC", CFrame.new(-0.6, 3.9, 1.1), 0.6, WHITE)
	Kit.digits(ctx, "?=π+1", CFrame.new(0.4, 3.0, 1.1), 0.5, Color3.fromRGB(255, 220, 90))
	Props.sparkles(ctx, ctx.Head, 1.6, Color3.fromRGB(255, 220, 90), 6)
end

function Legends.DemonCore(ctx: Ctx)
	pedestal(ctx, Color3.fromRGB(40, 40, 45), Color3.fromRGB(90, 160, 255))
	-- A glowing metal core between two hemispheres, held open by a screwdriver.
	local c = Vector3.new(0, 2.6, 0)
	ball(ctx, "Core", 2.2, c, Color3.fromRGB(110, 115, 125), Enum.Material.Metal)
	Kit.setHead(ctx, c, 1.1)
	Kit.face(ctx, c - Vector3.new(0, 0, 1.08), 1.4, { Mouth = "Teeth", Brows = "Angry", EyeStyle = "Glow", EyeColor = Color3.fromRGB(120, 200, 255), R = 1.1 })
	egg(ctx, "UpperShell", Vector3.new(2.6, 1.3, 2.6), CFrame.new(c + Vector3.new(0, 1.5, 0.2)) * CFrame.Angles(0.35, 0, 0), Color3.fromRGB(140, 145, 155), Enum.Material.Metal)
	capsule(ctx, "Screwdriver", c + Vector3.new(0.9, 0.9, -0.7), c + Vector3.new(2.0, 1.5, -1.2), 0.12, Kit.METAL, Enum.Material.Metal)
	capsule(ctx, "ScrewHandle", c + Vector3.new(2.0, 1.5, -1.2), c + Vector3.new(2.5, 1.8, -1.45), 0.3, GOLD)
	-- The blue flash
	for i = 1, 3 do
		ring(ctx, "Flash", c, 1.4 + i * 0.4, 0.14, Color3.fromRGB(120, 200, 255), NEON, CFrame.Angles(i * 0.9, i * 0.5, 0), 22)
	end
	local glow = ball(ctx, "Radiance", 3.2, c, Color3.fromRGB(110, 180, 255), NEON)
	glow.Transparency = 0.85
	drum(ctx, "Stand", Vector3.new(0, 0.95, 0), 0.9, 1.0, Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
end

function Legends.Backrooms(ctx: Ctx)
	local wall = Color3.fromRGB(215, 200, 120)
	pedestal(ctx, Color3.fromRGB(150, 135, 80), Color3.fromRGB(255, 250, 200))
	-- A sovereign of endless yellow rooms: carpet, buzzing lights, a throne.
	raised(ctx, 0.5, function()
		rbox(ctx, "Wall", Vector3.new(3.4, 3.6, 0.3), CFrame.new(0, 1.8, 1.5), wall, Enum.Material.Fabric, 0.05)
		for _, side in { -1, 1 } do
			rbox(ctx, "Wall", Vector3.new(0.3, 3.6, 2.6), CFrame.new(side * 1.55, 1.8, 0.35), wall, Enum.Material.Fabric, 0.05)
		end
		rbox(ctx, "Throne", Vector3.new(1.6, 1.2, 1.1), CFrame.new(0, 0.6, 0.6), shade(wall, 0.35), nil, 0.2)
		rbox(ctx, "ThroneBack", Vector3.new(1.6, 1.8, 0.3), CFrame.new(0, 1.5, 1.15), shade(wall, 0.35), nil, 0.12)
	end)
	for i = -1, 1 do
		rbox(ctx, "Light", Vector3.new(0.8, 0.08, 0.4), CFrame.new(i * 1.0, 4.0, 0.4), Color3.fromRGB(255, 252, 220), NEON, 0.03)
	end
	-- The sovereign: a pale, faceless smiler wearing a crown
	raised(ctx, 0.9, function()
		Kit.chibi(ctx, { Body = INK, Skin = Color3.fromRGB(240, 240, 235), Poses = { "Hip", "Wave" }, Face = { Mouth = "Grin", EyeStyle = "Dot", R = 0.95 } })
	end)
	crown(ctx, GOLD, Color3.fromRGB(255, 250, 200))
end

function Legends.OhioOverlord(ctx: Ctx)
	pedestal(ctx, Color3.fromRGB(140, 30, 40), GOLD)
	-- A colossal corn-crowned overlord with extra eyes and a cornfield.
	hero(ctx, { Body = Color3.fromRGB(160, 30, 50), Skin = ctx.Look.Primary, Poses = { "Up", "Hold" }, Face = { Mouth = "Teeth", Brows = "Angry", Eyes = 3, EyeStyle = "Glow", EyeColor = Color3.fromRGB(200, 80, 255), R = 0.95 }, Wide = 1.2 })
	for i = 1, 5 do
		local angle = (i - 1) / 5 * math.pi * 2
		Props.corn(ctx, top(ctx) + Vector3.new(math.cos(angle) * 0.6, 0.35, math.sin(angle) * 0.6), 0.6)
	end
	for _, at in { Vector3.new(-0.8, 0.55, -0.7), Vector3.new(0.8, 0.55, -0.7) } do
		local eye = ctx.Head + at
		ball(ctx, "ExtraEye", 0.45, eye, WHITE)
		ball(ctx, "ExtraPupil", 0.22, eye + Vector3.new(0, 0, -0.18), Color3.fromRGB(160, 40, 220))
	end
	Props.cape(ctx, ctx.Head - Vector3.new(0, 0.95, 0), 2.2, 2.3, Color3.fromRGB(140, 30, 40))
	capsule(ctx, "Sceptre", hand(ctx, 1) - Vector3.new(0, 0.8, 0), hand(ctx, 1) + Vector3.new(0, 1.2, 0), 0.16, GOLD, Enum.Material.Metal)
	Props.corn(ctx, hand(ctx, 1) + Vector3.new(0, 1.6, 0), 0.9)
	-- Cornfield ring on the pedestal
	for i = 1, 10 do
		local angle = i / 10 * math.pi * 2
		Props.corn(ctx, Vector3.new(math.cos(angle) * 1.55, 0.9, math.sin(angle) * 1.55), 0.55)
	end
	orbit(ctx, 3.4, 2.4, Color3.fromRGB(200, 80, 255), 0.3)
end

function Legends.GamerGod(ctx: Ctx)
	pedestal(ctx, INK, MAGENTA)
	-- RGB everything: a headset-wearing deity on a gaming throne.
	raised(ctx, 0.5, function()
		rbox(ctx, "ChairBack", Vector3.new(1.8, 2.6, 0.4), CFrame.new(0, 1.9, 0.9), INK, nil, 0.3)
		rbox(ctx, "ChairStripe", Vector3.new(0.4, 2.4, 0.42), CFrame.new(0, 1.95, 0.88), MAGENTA, NEON, 0.15)
	end)
	hero(ctx, { Body = Color3.fromRGB(30, 30, 40), Skin = ctx.Look.Primary, Poses = { "Hold", "Hold" }, Face = { Mouth = "Grin", Brows = "Angry", EyeStyle = "Glow", EyeColor = CYAN, R = 0.95 } })
	-- Headset with glowing cups
	for _, side in { -1, 1 } do
		local cup = drum(ctx, "EarCup", ctx.Head, 0.25, 0.75, INK)
		cup.CFrame = CFrame.new(ctx.Head + Vector3.new(side * 0.98, 0, 0))
		ring(ctx, "CupLight", ctx.Head + Vector3.new(side * 1.12, 0, 0), 0.3, 0.1, if side < 0 then CYAN else MAGENTA, NEON, CFrame.Angles(0, 0, math.pi / 2), 12)
	end
	capsule(ctx, "Band", ctx.Head + Vector3.new(-0.98, 0.1, 0), ctx.Head + Vector3.new(0, 1.0, 0), 0.12, INK)
	capsule(ctx, "Band", ctx.Head + Vector3.new(0, 1.0, 0), ctx.Head + Vector3.new(0.98, 0.1, 0), 0.12, INK)
	Props.controller(ctx, (hand(ctx, 1) + hand(ctx, 2)) / 2, Color3.fromRGB(60, 60, 75))
	crown(ctx, Color3.fromRGB(230, 230, 240), MAGENTA, 0.9)
	-- Floating trophies and an RGB ring
	Props.trophy(ctx, Vector3.new(-2.0, 3.6, 0.4), 0.9)
	Props.trophy(ctx, Vector3.new(2.0, 3.6, 0.4), 0.9)
	for i = 1, 24 do
		local angle = i / 24 * math.pi * 2
		ball(ctx, "RGB", 0.24, Vector3.new(math.cos(angle) * 2.3, 2.4, math.sin(angle) * 2.3), Color3.fromHSV(i / 24, 0.9, 1), NEON)
	end
end

function Legends.AncientChad(ctx: Ctx)
	pedestal(ctx, Color3.fromRGB(110, 100, 90), Color3.fromRGB(180, 220, 255))
	-- A stone statue of a chad, cracked with light after ten billion years.
	local stone = Color3.fromRGB(170, 165, 155)
	raised(ctx, 0.5, function()
		Kit.legs(ctx, stone, 0.95, 0.34, shade(stone, 0.2))
		egg(ctx, "Waist", Vector3.new(1.2, 0.8, 0.8), CFrame.new(0, 1.3, 0), stone, Enum.Material.Slate)
		egg(ctx, "Chest", Vector3.new(2.0, 1.1, 1.0), CFrame.new(0, 1.95, 0), stone, Enum.Material.Slate)
		Kit.arms(ctx, 2.2, 1.05, stone, { "Fist", "Hip" })
		local head = Vector3.new(0, 3.2, 0)
		egg(ctx, "Head", Vector3.new(1.35, 1.6, 1.4), CFrame.new(head), stone, Enum.Material.Slate)
		capsule(ctx, "Jaw", head + Vector3.new(-0.55, -0.4, -0.2), head + Vector3.new(0, -0.82, -0.55), 0.4, stone, Enum.Material.Slate)
		capsule(ctx, "Jaw", head + Vector3.new(0.55, -0.4, -0.2), head + Vector3.new(0, -0.82, -0.55), 0.4, stone, Enum.Material.Slate)
		Kit.setHead(ctx, head, 0.75)
		Kit.face(ctx, head - Vector3.new(0, 0, 0.68), 1.0, { Mouth = "Flat", Brows = "Angry", EyeStyle = "Glow", EyeColor = Color3.fromRGB(180, 220, 255), R = 0.7 })
	end)
	-- Glowing cracks and floating moss-covered rubble
	for i = 1, 6 do
		capsule(ctx, "Crack", Vector3.new(-0.5 + i * 0.15, 1.5 + i * 0.18, -0.52), Vector3.new(-0.3 + i * 0.12, 1.75 + i * 0.18, -0.52), 0.07, Color3.fromRGB(180, 220, 255), NEON)
	end
	for i = 1, 7 do
		local angle = i / 7 * math.pi * 2
		local rock = egg(ctx, "Rubble", Vector3.new(0.5, 0.35, 0.45), CFrame.new(math.cos(angle) * 2.1, 2.0 + math.sin(i * 1.9) * 1.0, math.sin(angle) * 2.1) * CFrame.Angles(i, i * 0.5, 0), stone, Enum.Material.Slate)
		egg(ctx, "Moss", Vector3.new(0.45, 0.12, 0.4), rock.CFrame * CFrame.new(0, 0.15, 0), Color3.fromRGB(90, 150, 70))
	end
	ring(ctx, "Halo", top(ctx) + Vector3.new(0, 0.35, 0), 0.55, 0.14, Color3.fromRGB(180, 220, 255), NEON, nil, 14)
end

local function build(ctx: Ctx, design: string)
	local builder = Legends[design] or Legends.Galactic
	builder(ctx)
end

return { build = build, Designs = Legends }
