--!strict
--[[
	Mascots: slang words and famous people, each acting out its name on the
	shared round chibi body (Kit.chibi). Fanum Tax steals fries with a fork,
	Touch Grass stands on a patch of grass, L Ratio holds up an "L", Yap is
	all mouth. Picked by BrainrotLooks.MASCOTS.
]]

local Kit = require(script.Parent:WaitForChild("Kit"))

type Ctx = Kit.Ctx

local Props = Kit.Props
local WHITE, INK, GOLD, RED, PINK, NEON = Kit.WHITE, Kit.INK, Kit.GOLD, Kit.RED, Kit.PINK, Kit.NEON
local ball, egg, capsule, drum, rbox, ring, star = Kit.ball, Kit.egg, Kit.capsule, Kit.drum, Kit.rbox, Kit.ring, Kit.star
local shade, tint = Kit.shade, Kit.tint

local Mascots: { [string]: (Ctx) -> () } = {}

local BLUE = Color3.fromRGB(70, 140, 255)
local DENIM = Color3.fromRGB(60, 90, 150)
local HAIR = Color3.fromRGB(45, 30, 22)

local function top(ctx: Ctx): Vector3
	return ctx.Head + Vector3.new(0, ctx.HeadR * 0.8, 0)
end

local function hand(ctx: Ctx, index: number): Vector3
	return ctx.Hands[index] or ctx.Head
end

---------------------------------------------------------------------------
-- Hats and hair
---------------------------------------------------------------------------

local function cap(ctx: Ctx, color: Color3, backwards: boolean?)
	local r = ctx.HeadR
	local t = ctx.Head + Vector3.new(0, r * 0.55, 0)
	egg(ctx, "CapDome", Vector3.new(r * 2.05, r * 1.0, r * 2.05), CFrame.new(t), color, Enum.Material.Fabric)
	local dir = if backwards then 1 else -1
	egg(ctx, "CapBrim", Vector3.new(r * 1.3, 0.1, r * 1.1), CFrame.new(t + Vector3.new(0, -r * 0.08, dir * r * 1.05)), shade(color, 0.25))
end

local function beanie(ctx: Ctx, color: Color3, propeller: boolean?)
	local r = ctx.HeadR
	local t = ctx.Head + Vector3.new(0, r * 0.6, 0)
	egg(ctx, "Beanie", Vector3.new(r * 2.05, r * 1.05, r * 2.05), CFrame.new(t), color, Enum.Material.Fabric)
	if propeller then
		capsule(ctx, "PropStem", t + Vector3.new(0, r * 0.45, 0), t + Vector3.new(0, r * 0.75, 0), 0.08, INK)
		for _, side in { -1, 1 } do
			egg(ctx, "Propeller", Vector3.new(0.7, 0.06, 0.22), CFrame.new(t + Vector3.new(side * 0.35, r * 0.78, 0)) * CFrame.Angles(0, 0, side * 0.15), if side > 0 then RED else BLUE)
		end
	else
		ball(ctx, "Pompom", r * 0.5, t + Vector3.new(0, r * 0.55, 0), WHITE, Enum.Material.Fabric)
	end
end

local function hair(ctx: Ctx, color: Color3, style: string?)
	local r = ctx.HeadR
	local h = ctx.Head
	if style == "Fade" then
		egg(ctx, "Hair", Vector3.new(r * 1.9, r * 0.9, r * 1.9), CFrame.new(h + Vector3.new(0, r * 0.62, 0.05)), color)
		egg(ctx, "HairTop", Vector3.new(r * 1.5, r * 0.8, r * 1.4), CFrame.new(h + Vector3.new(0, r * 0.95, -0.05)), color)
	elseif style == "Afro" then
		ball(ctx, "Hair", r * 2.4, h + Vector3.new(0, r * 0.55, 0.15), color)
	elseif style == "Long" then
		egg(ctx, "Hair", Vector3.new(r * 2.15, r * 2.3, r * 2.1), CFrame.new(h + Vector3.new(0, -r * 0.05, 0.12)), color)
	elseif style == "Bun" then
		egg(ctx, "Hair", Vector3.new(r * 2.05, r * 1.0, r * 2.05), CFrame.new(h + Vector3.new(0, r * 0.5, 0.06)), color)
		ball(ctx, "HairBun", r * 0.8, h + Vector3.new(0, r * 1.15, 0.1), color)
	else
		egg(ctx, "Hair", Vector3.new(r * 2.0, r * 0.85, r * 2.0), CFrame.new(h + Vector3.new(0, r * 0.62, 0.06)), color)
	end
end

local function shades(ctx: Ctx, color: Color3?)
	local h, r = ctx.Head, ctx.HeadR
	local y = h.Y + r * 0.12
	local z = h.Z - r * 0.93
	for _, side in { -1, 1 } do
		rbox(ctx, "Lens", Vector3.new(r * 0.62, r * 0.34, 0.06), CFrame.new(h.X + side * r * 0.34, y, z), color or INK, Enum.Material.Glass, r * 0.12)
	end
	capsule(ctx, "Bridge", Vector3.new(h.X - r * 0.9, y + r * 0.08, z + 0.05), Vector3.new(h.X + r * 0.9, y + r * 0.08, z + 0.05), 0.06, INK)
end

local function chain(ctx: Ctx)
	local neck = ctx.Head - Vector3.new(0, ctx.HeadR * 1.0, 0)
	for i = 0, 10 do
		local angle = math.pi * (0.1 + i * 0.08)
		ball(ctx, "ChainLink", 0.13, neck + Vector3.new(math.cos(angle) * 0.5, -math.sin(angle) * 0.3, -0.5), GOLD, Enum.Material.Metal)
	end
	ball(ctx, "Pendant", 0.3, neck + Vector3.new(0, -0.38, -0.55), GOLD, NEON)
end

local function headset(ctx: Ctx, light: Color3)
	local h, r = ctx.Head, ctx.HeadR
	capsule(ctx, "Band", h + Vector3.new(-r * 0.98, 0.15, 0), h + Vector3.new(0, r * 1.02, 0), 0.1, INK)
	capsule(ctx, "Band", h + Vector3.new(0, r * 1.02, 0), h + Vector3.new(r * 0.98, 0.15, 0), 0.1, INK)
	for _, side in { -1, 1 } do
		local cup = drum(ctx, "EarCup", h, 0.2, r * 0.65, INK)
		cup.CFrame = CFrame.new(h + Vector3.new(side * r * 0.98, 0, 0))
		ball(ctx, "Light", 0.14, h + Vector3.new(side * (r * 0.98 + 0.11), 0, 0), light, NEON)
	end
	capsule(ctx, "MicArm", h + Vector3.new(-r * 0.98, -0.05, 0), h + Vector3.new(-r * 0.4, -r * 0.55, -r * 0.85), 0.06, INK)
	ball(ctx, "MicTip", 0.16, h + Vector3.new(-r * 0.4, -r * 0.55, -r * 0.85), INK)
end

local function crown(ctx: Ctx, size: number?)
	local r = ctx.HeadR * (size or 1)
	local t = top(ctx) + Vector3.new(0, 0.1, 0)
	drum(ctx, "CrownBand", t, 0.26, r * 1.2, GOLD, Enum.Material.Metal)
	for i = 1, 5 do
		local angle = (i - 1) / 5 * math.pi * 2
		local at = t + Vector3.new(math.cos(angle) * r * 0.5, 0.25, math.sin(angle) * r * 0.5)
		capsule(ctx, "CrownSpike", at - Vector3.new(0, 0.12, 0), at + Vector3.new(0, 0.12, 0), 0.14, GOLD, Enum.Material.Metal)
		ball(ctx, "Gem", 0.13, at + Vector3.new(0, 0.2, 0), Color3.fromRGB(255, 60, 90), NEON)
	end
end

-- Three eyes on the forehead: everything is a little off in Ohio.
local function ohioEye(ctx: Ctx)
	local h, r = ctx.Head, ctx.HeadR
	local at = h + Vector3.new(0, r * 0.55, -r * 0.8)
	ball(ctx, "ThirdEye", r * 0.36, at, WHITE)
	ball(ctx, "ThirdPupil", r * 0.2, at + Vector3.new(0, 0, -r * 0.12), Color3.fromRGB(120, 40, 160))
end

---------------------------------------------------------------------------
-- Slang
---------------------------------------------------------------------------

function Mascots.Default(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Wave", "Down" } })
end

function Mascots.Rizz(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Hip", "Point" }, Face = { Mouth = "Smirk", Brows = "Raised", R = 0.95, Cheeks = true } })
	hair(ctx, HAIR, "Fade")
	chain(ctx)
	Props.heart(ctx, hand(ctx, 2) + Vector3.new(0.2, 0.5, -0.2), 0.45, PINK, NEON)
end

function Mascots.Bro(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Down", "Fist" }, Face = { Mouth = "Grin", Brows = "Up", R = 0.95 } })
	cap(ctx, Color3.fromRGB(240, 120, 40), true)
end

function Mascots.Sus(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Down", "Hold" }, Face = { Mouth = "Flat", Brows = "Angry", Look = 1, R = 0.95 } })
	Props.magnifier(ctx, hand(ctx, 2))
end

function Mascots.Bet(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Down", "Fist" }, Face = { Mouth = "Grin", R = 0.95, Cheeks = true } })
	-- A big thumbs-up and a poker chip
	capsule(ctx, "Thumb", hand(ctx, 2), hand(ctx, 2) + Vector3.new(0, 0.35, 0), 0.16, ctx.Look.Primary)
	Props.coin(ctx, hand(ctx, 1) + Vector3.new(0, 0.1, -0.2), 0.5)
end

function Mascots.Cap(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Hip", "Down" }, Face = { Mouth = "Smirk", Look = -1, R = 0.95 } })
	cap(ctx, Color3.fromRGB(40, 110, 230))
	-- Telling fibs: the nose grows.
	capsule(ctx, "Nose", ctx.Head + Vector3.new(0, 0, -ctx.HeadR * 0.9), ctx.Head + Vector3.new(0, 0.05, -ctx.HeadR * 1.9), 0.18, tint(ctx.Look.Primary, 0.2))
end

function Mascots.Fr(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Down", "Up" }, Face = { Mouth = "Flat", Brows = "Angry", R = 0.95 } })
	Props.sign(ctx, hand(ctx, 2), "FR", Color3.fromRGB(120, 255, 160))
end

function Mascots.Ong(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Pray", "Pray" }, Face = { Mouth = "Flat", EyeStyle = "Sleepy", R = 0.95 } })
	ring(ctx, "Glow", top(ctx) + Vector3.new(0, 0.4, 0), 0.45, 0.12, Color3.fromRGB(255, 240, 170), NEON)
	Props.sparkles(ctx, ctx.Head, 1.3, Color3.fromRGB(255, 240, 170), 4)
end

function Mascots.Bruh(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Face", "Down" }, Face = { Mouth = "Flat", EyeStyle = "Sleepy", Brows = "Sad", R = 0.95 } })
end

function Mascots.Blud(ctx: Ctx)
	local hoodie = Color3.fromRGB(70, 70, 82)
	Kit.chibi(ctx, { Body = hoodie, Skin = ctx.Look.Primary, Poses = { "Down", "Point" }, Face = { Mouth = "Grin", Brows = "Angry", R = 0.95 } })
	egg(ctx, "Hood", Vector3.new(2.15, 2.1, 2.1), CFrame.new(ctx.Head + Vector3.new(0, 0.08, 0.2)), hoodie, Enum.Material.Fabric)
end

function Mascots.Yeet(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Up", "Out" }, Face = { Mouth = "Wide", Brows = "Up", R = 0.95 } })
	local throwFrom = hand(ctx, 1)
	ball(ctx, "Yeeted", 0.6, throwFrom + Vector3.new(-0.6, 0.9, 0), Color3.fromRGB(255, 120, 60))
	for i = 1, 3 do
		capsule(ctx, "Whoosh", throwFrom + Vector3.new(-0.2 + i * 0.15, 0.4 + i * 0.12, 0.1), throwFrom + Vector3.new(-0.5 + i * 0.15, 0.75 + i * 0.12, 0.1), 0.06, WHITE)
	end
end

function Mascots.Jit(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, HeadSize = 2.1, Poses = { "Wave", "Hold" }, Face = { Mouth = "Open", Cheeks = true, R = 1.05, EyeSize = 0.44 } })
	beanie(ctx, Color3.fromRGB(255, 210, 60), true)
	Props.lollipop(ctx, hand(ctx, 2))
end

function Mascots.OhioCitizen(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(200, 60, 60), Skin = ctx.Look.Primary, Poses = { "Down", "Hold" }, Face = { Mouth = "Grin", Look = 0.6, R = 0.95 } })
	ohioEye(ctx)
	Props.corn(ctx, hand(ctx, 2) + Vector3.new(0, 0.35, -0.1), 0.8)
end

function Mascots.Yap(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Out", "Out" }, Face = { Mouth = "Wide", Brows = "Up", R = 0.95 } })
	Props.bubble(ctx, ctx.Head + Vector3.new(1.4, 0.8, 0), 0.7)
end

function Mascots.Goofy(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Up", "Out" }, Face = { Mouth = "Teeth", EyeStyle = "Spiral", R = 0.95 } })
	beanie(ctx, Color3.fromRGB(80, 200, 255), true)
	-- Buck teeth
	for _, side in { -1, 1 } do
		rbox(ctx, "BuckTooth", Vector3.new(0.16, 0.24, 0.06), CFrame.new(ctx.Head + Vector3.new(side * 0.09, -0.42, -0.92)), WHITE, nil, 0.04)
	end
end

function Mascots.Zesty(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(255, 225, 60), Poses = { "Hip", "Wave" }, Face = { Mouth = "Smile", Brows = "Raised", Cheeks = true, R = 0.95 } })
	-- A lemon head-slice and a little leaf
	Props.lemon(ctx, top(ctx) + Vector3.new(0.3, 0.25, 0), 0.6)
	Props.sparkles(ctx, ctx.Head, 1.4, Color3.fromRGB(255, 250, 150), 4)
end

function Mascots.Cheugy(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(230, 190, 200), Skin = ctx.Look.Primary, Poses = { "Hold", "Hold" }, Face = { Mouth = "Smile", R = 0.95 } })
	hair(ctx, Color3.fromRGB(150, 100, 60), "Bun")
	Props.toast(ctx, hand(ctx, 1))
	Props.coffee(ctx, hand(ctx, 2) + Vector3.new(0, 0, -0.05))
end

function Mascots.Impostor(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(120, 90, 70), Skin = ctx.Look.Primary, Poses = { "Down", "Down" }, Face = { Mouth = "None", Look = 1, R = 0.95 } })
	-- A cheap disguise: trench coat, glasses and a fake moustache.
	shades(ctx, Color3.fromRGB(40, 40, 50))
	local h, r = ctx.Head, ctx.HeadR
	for _, side in { -1, 1 } do
		egg(ctx, "Moustache", Vector3.new(r * 0.55, r * 0.22, 0.12), CFrame.new(h + Vector3.new(side * r * 0.22, -r * 0.3, -r * 0.92)) * CFrame.Angles(0, 0, side * -0.25), HAIR)
	end
	egg(ctx, "Hat", Vector3.new(r * 2.6, 0.12, r * 2.6), CFrame.new(top(ctx) + Vector3.new(0, 0.05, 0)), Color3.fromRGB(90, 70, 55))
	drum(ctx, "HatTop", top(ctx) + Vector3.new(0, 0.3, 0), 0.5, r * 1.3, Color3.fromRGB(90, 70, 55))
end

function Mascots.Simp(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Hold", "Hold" }, Face = { Mouth = "Open", EyeStyle = "Heart", Cheeks = true, R = 0.95 } })
	Props.bouquet(ctx, (hand(ctx, 1) + hand(ctx, 2)) / 2)
	Props.heart(ctx, ctx.Head + Vector3.new(1.2, 0.9, 0), 0.4, PINK, NEON)
	Props.heart(ctx, ctx.Head + Vector3.new(-1.3, 0.5, 0), 0.3, PINK, NEON)
end

function Mascots.Brain(ctx: Ctx)
	-- A walking brain looking for the meaning of it all.
	local pinkBrain = Color3.fromRGB(245, 160, 180)
	Kit.legs(ctx, shade(pinkBrain, 0.3), 0.7, 0.32, Kit.SHOE)
	local c = Vector3.new(0, 1.9, 0)
	for i, offset in { Vector3.new(-0.45, 0.2, 0), Vector3.new(0.45, 0.2, 0), Vector3.new(-0.3, 0.6, 0.1), Vector3.new(0.3, 0.6, 0.1), Vector3.new(0, 0.85, 0.2), Vector3.new(-0.6, -0.2, 0.1), Vector3.new(0.6, -0.2, 0.1) } do
		ball(ctx, "Brain", if i <= 2 then 1.3 else 0.95, c + offset, if i % 2 == 0 then pinkBrain else shade(pinkBrain, 0.08))
	end
	Kit.setHead(ctx, c + Vector3.new(0, 0.3, 0), 0.9)
	Kit.face(ctx, c + Vector3.new(0, 0, -0.95), 1.1, { Mouth = "Open", Brows = "Up", R = 0.9 })
	Kit.arms(ctx, 1.5, 0.85, pinkBrain, { "Down", "Up" })
	Props.sign(ctx, hand(ctx, 2), "42", Color3.fromRGB(255, 240, 120))
end

function Mascots.Delulu(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(200, 170, 255), Skin = ctx.Look.Primary, Poses = { "Up", "Up" }, Face = { Mouth = "Smile", EyeStyle = "Star", Cheeks = true, R = 0.95 } })
	capsule(ctx, "UnicornHorn", top(ctx) + Vector3.new(0, -0.05, -0.3), top(ctx) + Vector3.new(0, 0.7, -0.45), 0.2, GOLD, NEON)
	Props.cloud(ctx, ctx.Head + Vector3.new(1.4, 0.6, 0.2), 0.8, Color3.fromRGB(255, 220, 245))
	Props.cloud(ctx, ctx.Head + Vector3.new(-1.4, 0.2, 0.2), 0.7, Color3.fromRGB(220, 230, 255))
end

function Mascots.Slay(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(255, 80, 170), Skin = ctx.Look.Primary, Poses = { "Hip", "Wave" }, Face = { Mouth = "Smile", Brows = "Raised", R = 0.95 } })
	hair(ctx, Color3.fromRGB(255, 220, 120), "Long")
	shades(ctx, Color3.fromRGB(255, 60, 160))
	Props.sparkles(ctx, ctx.Head, 1.5, WHITE, 5)
end

function Mascots.LRatio(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Down", "Up" }, Face = { Mouth = "Frown", Brows = "Sad", R = 0.95 } })
	Props.sign(ctx, hand(ctx, 2), "L", RED)
	-- A tiny rain cloud of shame
	Props.cloud(ctx, top(ctx) + Vector3.new(-0.4, 0.8, 0), 0.6, Color3.fromRGB(140, 145, 160))
end

function Mascots.StackOfRizz(ctx: Ctx)
	-- Three rizzlers stacked in a trench coat.
	local color = ctx.Look.Primary
	Kit.legs(ctx, shade(color, 0.4), 0.7, 0.3, Kit.SHOE)
	for i = 0, 2 do
		local c = Vector3.new(0, 1.2 + i * 1.05, 0)
		ball(ctx, "Stacked", 1.15 - i * 0.05, c, tint(color, i * 0.1))
		Kit.face(ctx, c - Vector3.new(0, 0, 0.56), 0.8, { Mouth = "Smirk", Brows = "Raised", R = 0.57 })
		if i == 2 then
			Kit.setHead(ctx, c, 0.57)
		end
	end
	Kit.arms(ctx, 1.6, 0.55, color, { "Hip", "Point" })
	chain(ctx)
end

function Mascots.WMans(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Fist", "Up" }, Face = { Mouth = "Grin", Brows = "Up", Cheeks = true, R = 0.95 } })
	Props.sign(ctx, hand(ctx, 2), "W", Color3.fromRGB(120, 255, 140))
end

function Mascots.Tweaking(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Up", "Out" }, Face = { Mouth = "Teeth", EyeStyle = "Spiral", R = 0.95 } })
	-- Jittery after-images
	for _, side in { -1, 1 } do
		local ghost = ball(ctx, "Jitter", 1.9, ctx.Head + Vector3.new(side * 0.3, 0.05, 0.25), ctx.Look.Primary)
		ghost.Transparency = 0.7
	end
	for i = 1, 4 do
		local angle = i * 1.6
		capsule(ctx, "Shake", ctx.Head + Vector3.new(math.cos(angle) * 1.3, math.sin(angle) * 1.1, 0), ctx.Head + Vector3.new(math.cos(angle) * 1.6, math.sin(angle) * 1.35, 0), 0.08, INK)
	end
end

function Mascots.TouchGrass(ctx: Ctx)
	Props.grass(ctx, Vector3.new(0, 0.05, 0), 2.6)
	Kit.chibi(ctx, { Body = Color3.fromRGB(220, 225, 235), Skin = ctx.Look.Primary, Poses = { "Down", "Out" }, Face = { Mouth = "Open", Brows = "Up", R = 0.95 } })
	-- Squinting at the sun, gamer-pale.
	Props.sparkles(ctx, ctx.Head + Vector3.new(0, 1.2, 0), 0.7, Color3.fromRGB(255, 230, 90), 3)
end

function Mascots.Drip(ctx: Ctx)
	local jacket = Color3.fromRGB(40, 40, 50)
	Kit.chibi(ctx, { Body = jacket, Skin = ctx.Look.Primary, Poses = { "Hip", "Down" }, Face = { Mouth = "Smirk", R = 0.95 }, Wide = 1.15 })
	shades(ctx)
	chain(ctx)
	for i = 1, 5 do
		local p = ctx.Head + Vector3.new(math.cos(i * 1.3) * 1.2, -0.6 - i * 0.25, math.sin(i * 1.3) * 0.5 - 0.3)
		egg(ctx, "Drip", Vector3.new(0.16, 0.26, 0.16), CFrame.new(p), Color3.fromRGB(120, 200, 255), Enum.Material.Glass)
	end
end

function Mascots.Online(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(90, 90, 110), Skin = ctx.Look.Primary, Poses = { "Hold", "Hold" }, Face = { Mouth = "Flat", EyeStyle = "Sleepy", R = 0.95 } })
	Props.phone(ctx, (hand(ctx, 1) + hand(ctx, 2)) / 2)
	Props.wifi(ctx, top(ctx) + Vector3.new(0, 0.6, 0), Color3.fromRGB(120, 220, 255))
	-- Eye bags
	for _, side in { -1, 1 } do
		egg(ctx, "EyeBag", Vector3.new(0.4, 0.1, 0.05), CFrame.new(ctx.Head + Vector3.new(side * 0.33, -0.12, -0.9)), Color3.fromRGB(110, 80, 120))
	end
end

function Mascots.FanumTax(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Up", "Hold" }, Face = { Mouth = "Open", Look = 1, Brows = "Angry", R = 0.95 } })
	Props.fork(ctx, hand(ctx, 1), 1.1)
	Props.fries(ctx, hand(ctx, 2))
end

function Mascots.Glazing(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(215, 155, 85), Poses = { "Hold", "Wave" }, Face = { Mouth = "Smile", EyeStyle = "Star", Cheeks = true, R = 0.95 } })
	-- Dripping in pink glaze, with a donut to share.
	egg(ctx, "Glaze", Vector3.new(2.0, 1.1, 2.0), CFrame.new(ctx.Head + Vector3.new(0, 0.55, 0)), PINK)
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2
		egg(ctx, "GlazeDrip", Vector3.new(0.22, 0.45, 0.22), CFrame.new(ctx.Head + Vector3.new(math.cos(angle) * 0.85, 0.05, math.sin(angle) * 0.85)), PINK)
	end
	for i = 1, 8 do
		local angle = i * 0.8
		rbox(ctx, "Sprinkle", Vector3.new(0.14, 0.05, 0.05), CFrame.new(ctx.Head + Vector3.new(math.cos(angle) * 0.55, 0.92, math.sin(angle) * 0.55)) * CFrame.Angles(0, angle, 0), Color3.fromHSV(i / 8, 0.7, 1), nil, 0.02)
	end
	Props.donut(ctx, hand(ctx, 1) + Vector3.new(0, 0.15, -0.15), 0.8)
end

function Mascots.Gyatt(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Face", "Face" }, Face = { Mouth = "Wide", Brows = "Up", R = 0.95, EyeSize = 0.5 } })
	-- Eyes popping out on springs
	for _, side in { -1, 1 } do
		local eye = ctx.Head + Vector3.new(side * 0.34, 0.15, -1.6)
		capsule(ctx, "Spring", ctx.Head + Vector3.new(side * 0.34, 0.15, -0.95), eye, 0.08, Kit.METAL)
		ball(ctx, "PopEye", 0.55, eye, WHITE)
		ball(ctx, "PopPupil", 0.28, eye - Vector3.new(0, 0, 0.2), INK)
	end
end

function Mascots.MLG(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(30, 30, 40), Skin = ctx.Look.Primary, Poses = { "Hold", "Hold" }, Face = { Mouth = "Smirk", R = 0.95 } })
	headset(ctx, Color3.fromRGB(80, 255, 120))
	-- Pixel "deal with it" shades
	for i = -3, 3 do
		rbox(ctx, "Pixel", Vector3.new(0.18, 0.18, 0.06), CFrame.new(ctx.Head + Vector3.new(i * 0.18, 0.15 - (if math.abs(i) == 1 then 0.12 else 0), -0.95)), INK, nil, 0.02)
	end
	Props.controller(ctx, (hand(ctx, 1) + hand(ctx, 2)) / 2)
	Props.notes(ctx, ctx.Head + Vector3.new(0, 0.6, 0), Color3.fromRGB(80, 255, 120), 3)
end

function Mascots.QuadYap(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Out", "Out" }, Face = { Mouth = "Wide", Brows = "Up", R = 0.95 } })
	for i = 1, 4 do
		local angle = (i - 0.5) / 4 * math.pi
		Props.bubble(ctx, ctx.Head + Vector3.new(math.cos(angle) * 1.7, math.sin(angle) * 1.1 + 0.3, 0.1), 0.5, Color3.fromHSV(i / 5, 0.3, 1))
	end
end

function Mascots.RizzEmergency(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(240, 240, 245), Skin = ctx.Look.Primary, Poses = { "Wave", "Hold" }, Face = { Mouth = "Open", Brows = "Up", R = 0.95 } })
	Props.siren(ctx, top(ctx))
	Props.heart(ctx, hand(ctx, 2) + Vector3.new(0, 0.2, -0.1), 0.5, RED, NEON)
	-- A red cross on the chest
	rbox(ctx, "Cross", Vector3.new(0.42, 0.14, 0.05), CFrame.new(0, 1.35, -0.56), RED, nil, 0.04)
	rbox(ctx, "Cross", Vector3.new(0.14, 0.42, 0.05), CFrame.new(0, 1.35, -0.56), RED, nil, 0.04)
end

function Mascots.Cyberpunk(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(30, 25, 45), Skin = ctx.Look.Primary, Poses = { "Hip", "Fist" }, Face = { Mouth = "Flat", EyeStyle = "Glow", EyeColor = Color3.fromRGB(255, 60, 200), R = 0.95 } })
	-- Neon visor and cyber arm
	rbox(ctx, "Visor", Vector3.new(1.7, 0.36, 0.08), CFrame.new(ctx.Head + Vector3.new(0, 0.15, -0.88)), Color3.fromRGB(0, 240, 255), NEON, 0.15)
	capsule(ctx, "CyberArm", hand(ctx, 2), hand(ctx, 2) - Vector3.new(0.5, 0.6, 0), 0.3, Kit.METAL, Enum.Material.Metal)
	ring(ctx, "NeonTrim", Vector3.new(0, 0.95, 0), 0.62, 0.08, Color3.fromRGB(255, 60, 200), NEON)
	ohioEye(ctx)
end

function Mascots.YapSession(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Hold", "Out" }, Face = { Mouth = "Wide", Brows = "Up", R = 0.95 } })
	Props.scroll(ctx, ctx.Head + Vector3.new(0, -0.45, -0.9), 2.4)
end

function Mascots.EnglishOrSpanish(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(60, 60, 75), Skin = ctx.Look.Primary, Poses = { "Hold", "Up" }, Face = { Mouth = "Open", Brows = "Raised", R = 0.95 } })
	Props.mic(ctx, hand(ctx, 1))
	Props.sign(ctx, hand(ctx, 2), "?", Color3.fromRGB(255, 220, 90))
end

function Mascots.Party(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Up", "Hip" }, Face = { Mouth = "Grin", EyeStyle = "Star", R = 0.95 } })
	Props.discoBall(ctx, top(ctx) + Vector3.new(0, 1.1, 0), 0.9)
	Props.notes(ctx, ctx.Head, Color3.fromRGB(255, 80, 200), 4)
	Props.phone(ctx, hand(ctx, 2), Color3.fromRGB(255, 60, 140))
end

function Mascots.NegativeAura(ctx: Ctx)
	local gloom = shade(ctx.Look.Primary, 0.55)
	Kit.chibi(ctx, { Body = gloom, Poses = { "Down", "Down" }, Face = { Mouth = "Frown", Brows = "Sad", EyeStyle = "Sleepy", R = 0.95 } })
	Props.cloud(ctx, top(ctx) + Vector3.new(0, 0.9, 0), 1.0, Color3.fromRGB(70, 70, 85))
	for i = -2, 2 do
		capsule(ctx, "Rain", top(ctx) + Vector3.new(i * 0.25, 0.3, 0), top(ctx) + Vector3.new(i * 0.25 - 0.05, 0.05, 0), 0.06, Color3.fromRGB(110, 160, 255))
	end
	Props.aura(ctx, Vector3.new(0, 1.8, 0), 1.6, Color3.fromRGB(60, 20, 90), 10)
end

function Mascots.LockedIn(ctx: Ctx)
	local hoodie = Color3.fromRGB(35, 35, 45)
	Kit.chibi(ctx, { Body = hoodie, Skin = ctx.Look.Primary, Poses = { "Hold", "Hold" }, Face = { Mouth = "Flat", Brows = "Angry", R = 0.95 } })
	egg(ctx, "Hood", Vector3.new(2.15, 2.1, 2.1), CFrame.new(ctx.Head + Vector3.new(0, 0.08, 0.22)), hoodie, Enum.Material.Fabric)
	headset(ctx, Color3.fromRGB(255, 80, 80))
	Props.padlock(ctx, (hand(ctx, 1) + hand(ctx, 2)) / 2 + Vector3.new(0, 0.1, -0.1), 0.6)
end

function Mascots.UnspokenRizz(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Hip", "Down" }, Face = { Mouth = "Zip", Brows = "Raised", R = 0.95 } })
	hair(ctx, HAIR, "Fade")
	chain(ctx)
	Props.sparkles(ctx, ctx.Head, 1.4, PINK, 4)
end

function Mascots.KingOfOhio(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(150, 30, 50), Skin = ctx.Look.Primary, Poses = { "Hold", "Down" }, Face = { Mouth = "Grin", Brows = "Angry", R = 0.95 } })
	crown(ctx)
	ohioEye(ctx)
	Props.cape(ctx, ctx.Head - Vector3.new(0, 0.9, 0), 1.6, 1.7, Color3.fromRGB(150, 30, 50))
	-- A corn sceptre
	capsule(ctx, "Sceptre", hand(ctx, 1) - Vector3.new(0, 0.4, 0), hand(ctx, 1) + Vector3.new(0, 0.9, 0), 0.12, GOLD, Enum.Material.Metal)
	Props.corn(ctx, hand(ctx, 1) + Vector3.new(0, 1.25, 0), 0.6)
end

function Mascots.UltimateTaxer(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Up", "Hold" }, Face = { Mouth = "Grin", Brows = "Angry", R = 0.95 }, Wide = 1.2 })
	Props.fork(ctx, hand(ctx, 1), 2.0)
	-- A sack of everyone's food
	ball(ctx, "Sack", 1.2, hand(ctx, 2) + Vector3.new(0.3, 0.1, 0.4), Color3.fromRGB(190, 150, 100))
	Props.burger(ctx, hand(ctx, 2) + Vector3.new(0.3, 0.8, 0.4), 0.6)
	Props.fries(ctx, hand(ctx, 2) + Vector3.new(-0.2, 0.55, 0.3))
	crown(ctx, 0.8)
end

function Mascots.FinalBoss(ctx: Ctx)
	local armor = Color3.fromRGB(70, 70, 90)
	Kit.chibi(ctx, { Body = armor, Skin = ctx.Look.Primary, Poses = { "Up", "Fist" }, Face = { Mouth = "Teeth", Brows = "Angry", EyeStyle = "Glow", EyeColor = RED, R = 0.95 }, Wide = 1.25 })
	ohioEye(ctx)
	for _, side in { -1, 1 } do
		egg(ctx, "Pauldron", Vector3.new(0.8, 0.5, 0.8), CFrame.new(side * 0.85, 1.75, 0), shade(armor, 0.2), Enum.Material.Metal)
		capsule(ctx, "Horn", ctx.Head + Vector3.new(side * 0.6, 0.7, 0), ctx.Head + Vector3.new(side * 1.0, 1.4, 0), 0.22, Color3.fromRGB(230, 220, 200))
	end
	Props.sword(ctx, hand(ctx, 1), 2.4, Color3.fromRGB(255, 80, 60), NEON)
	Props.cape(ctx, ctx.Head - Vector3.new(0, 0.9, 0), 1.8, 1.9, Color3.fromRGB(120, 20, 30))
end

function Mascots.MemeLord(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(110, 40, 160), Skin = ctx.Look.Primary, Poses = { "Up", "Up" }, Face = { Mouth = "Grin", EyeStyle = "Star", R = 0.95 } })
	crown(ctx)
	Props.cape(ctx, ctx.Head - Vector3.new(0, 0.9, 0), 1.7, 1.8, Color3.fromRGB(110, 40, 160))
	-- Orbiting meme faces
	for i = 1, 5 do
		local angle = i / 5 * math.pi * 2
		local c = ctx.Head + Vector3.new(math.cos(angle) * 1.8, math.sin(i * 1.3) * 0.6, math.sin(angle) * 1.8)
		ball(ctx, "MemeFace", 0.5, c, Color3.fromRGB(255, 220, 80))
		ball(ctx, "MemeEye", 0.1, c + Vector3.new(-0.09, 0.06, -0.24), INK)
		ball(ctx, "MemeEye", 0.1, c + Vector3.new(0.09, 0.06, -0.24), INK)
	end
	for _, side in { -1, 1 } do
		egg(ctx, "Booster", Vector3.new(0.35, 0.6, 0.35), CFrame.new(side * 0.35, 1.3, 0.65), Kit.METAL, Enum.Material.Metal)
		egg(ctx, "Flame", Vector3.new(0.25, 0.6, 0.25), CFrame.new(side * 0.35, 0.8, 0.65), Color3.fromRGB(255, 150, 40), NEON)
	end
end

function Mascots.EternalYap(ctx: Ctx)
	Kit.chibi(ctx, { Body = ctx.Look.Primary, Poses = { "Out", "Out" }, Face = { Mouth = "Wide", Brows = "Up", R = 0.95 }, HeadSize = 2.2 })
	-- A never-ending ring of speech bubbles
	for i = 1, 8 do
		local angle = i / 8 * math.pi * 2
		Props.bubble(ctx, ctx.Head + Vector3.new(math.cos(angle) * 2.0, math.sin(angle) * 0.4 + 0.3, math.sin(angle) * 2.0), 0.45, Color3.fromHSV(i / 8, 0.25, 1))
	end
	ring(ctx, "Infinity", top(ctx) + Vector3.new(0, 0.5, 0), 0.5, 0.12, GOLD, NEON)
end

function Mascots.Wanted(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(40, 40, 50), Skin = ctx.Look.Primary, Poses = { "Down", "Hold" }, Face = { Mouth = "Grin", Look = -1, R = 0.95 } })
	rbox(ctx, "Mask", Vector3.new(1.85, 0.4, 0.08), CFrame.new(ctx.Head + Vector3.new(0, 0.15, -0.86)), INK, nil, 0.15)
	for _, side in { -1, 1 } do
		ball(ctx, "MaskEye", 0.3, ctx.Head + Vector3.new(side * 0.33, 0.15, -0.92), WHITE)
	end
	for i = 1, 5 do
		star(ctx, "WantedStar", top(ctx) + Vector3.new((i - 3) * 0.5, 0.7, 0), 0.42, GOLD, NEON)
	end
	ball(ctx, "LootBag", 1.0, hand(ctx, 2) + Vector3.new(0, 0.1, -0.2), Color3.fromRGB(190, 150, 100))
	Props.coin(ctx, hand(ctx, 2) + Vector3.new(0, 0.1, -0.62), 0.45)
	ohioEye(ctx)
end

function Mascots.CrashingOut(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(230, 60, 50), Poses = { "Fist", "Fist" }, Face = { Mouth = "Teeth", Brows = "Angry", R = 0.95 } })
	-- Steaming mad
	for _, side in { -1, 1 } do
		for i = 1, 3 do
			local puff = ball(ctx, "Steam", 0.3 + i * 0.1, ctx.Head + Vector3.new(side * (1.0 + i * 0.2), 0.4 + i * 0.3, 0), WHITE)
			puff.Transparency = 0.2 + i * 0.15
		end
	end
	for i = 1, 3 do
		capsule(ctx, "Vein", ctx.Head + Vector3.new(0.45 + i * 0.04, 0.55, -0.7), ctx.Head + Vector3.new(0.6, 0.45 + i * 0.05, -0.65), 0.06, Color3.fromRGB(140, 0, 0))
	end
end

---------------------------------------------------------------------------
-- People
---------------------------------------------------------------------------

local function person(ctx: Ctx, outfit: Color3, poses: { Kit.Pose }, faceOpts: Kit.FaceOptions?, legs: Color3?)
	Kit.chibi(ctx, { Body = outfit, Skin = ctx.Look.Skin, Legs = legs or DENIM, Poses = poses, Face = faceOpts or { Mouth = "Smile", Brows = "Up", Cheeks = true, R = 0.95 } })
end

local function jersey(ctx: Ctx, number: string, color: Color3)
	Kit.digits(ctx, number, CFrame.new(0, 1.35, -0.6), 0.36, color)
end

function Mascots.Kobe(ctx: Ctx)
	person(ctx, Color3.fromRGB(85, 37, 130), { "Down", "Up" }, nil, Color3.fromRGB(85, 37, 130))
	jersey(ctx, "24", GOLD)
	hair(ctx, HAIR)
	Props.ballSport(ctx, hand(ctx, 2) + Vector3.new(0, 0.3, 0), "Basketball")
end

function Mascots.Streamer(ctx: Ctx)
	person(ctx, Color3.fromRGB(230, 60, 60), { "Wave", "Hold" }, { Mouth = "Wide", Brows = "Up", R = 0.95 })
	hair(ctx, HAIR, "Fade")
	headset(ctx, Color3.fromRGB(255, 60, 60))
	Props.phone(ctx, hand(ctx, 2))
end

function Mascots.Speed(ctx: Ctx)
	person(ctx, Color3.fromRGB(255, 255, 255), { "Out", "Up" }, { Mouth = "Wide", Brows = "Up", R = 0.95 }, Color3.fromRGB(30, 30, 40))
	jersey(ctx, "7", RED)
	hair(ctx, HAIR, "Fade")
	Props.ballSport(ctx, Vector3.new(0.7, 0.3, -0.6), "Soccer")
	for i = 1, 3 do
		capsule(ctx, "SpeedLine", Vector3.new(-1.2, 0.8 + i * 0.5, 0.5), Vector3.new(-2.0, 0.8 + i * 0.5, 0.5), 0.08, Color3.fromRGB(255, 200, 60))
	end
end

function Mascots.CaseOh(ctx: Ctx)
	Kit.chibi(ctx, { Body = Color3.fromRGB(40, 40, 50), Skin = ctx.Look.Skin, Legs = DENIM, Poses = { "Hold", "Hold" }, Face = { Mouth = "Grin", Cheeks = true, R = 0.95 }, Wide = 1.4 })
	cap(ctx, Color3.fromRGB(230, 230, 235), true)
	headset(ctx, Color3.fromRGB(120, 220, 255))
	Props.burger(ctx, (hand(ctx, 1) + hand(ctx, 2)) / 2 + Vector3.new(0, 0.2, -0.1), 0.7)
end

function Mascots.Duke(ctx: Ctx)
	person(ctx, Color3.fromRGB(30, 30, 35), { "Hip", "Point" }, { Mouth = "Smirk", Brows = "Raised", R = 0.95 })
	hair(ctx, HAIR, "Fade")
	shades(ctx)
	chain(ctx)
end

function Mascots.Gronk(ctx: Ctx)
	person(ctx, Color3.fromRGB(0, 60, 130), { "Up", "Hold" }, { Mouth = "Grin", Cheeks = true, R = 0.95 }, Color3.fromRGB(230, 230, 235))
	jersey(ctx, "12", WHITE)
	cap(ctx, Color3.fromRGB(0, 60, 130), true)
	shades(ctx)
	Props.ballSport(ctx, hand(ctx, 1) + Vector3.new(0, 0.3, 0), "Football")
end

function Mascots.Gymnast(ctx: Ctx)
	person(ctx, Color3.fromRGB(150, 60, 200), { "Up", "Up" }, { Mouth = "Smile", Cheeks = true, R = 0.95 }, Color3.fromRGB(150, 60, 200))
	hair(ctx, Color3.fromRGB(240, 210, 130), "Bun")
	-- A twirling ribbon
	for i = 0, 12 do
		local t = i / 12
		ball(ctx, "Ribbon", 0.16, hand(ctx, 2) + Vector3.new(math.sin(t * 9) * 0.6 + 0.3, t * 1.6, math.cos(t * 9) * 0.3), Color3.fromRGB(255, 90, 160))
	end
end

function Mascots.Rizzler(ctx: Ctx)
	person(ctx, ctx.Look.Primary, { "Hip", "Point" }, { Mouth = "Smirk", Brows = "Raised", Cheeks = true, R = 0.95 })
	hair(ctx, HAIR, "Fade")
	chain(ctx)
	Props.heart(ctx, hand(ctx, 2) + Vector3.new(0, 0.4, -0.2), 0.4, PINK, NEON)
end

function Mascots.Quandale(ctx: Ctx)
	person(ctx, Color3.fromRGB(90, 140, 200), { "Wave", "Down" }, { Mouth = "Grin", Brows = "Up", R = 0.95, EyeSize = 0.46 })
	hair(ctx, HAIR, "Afro")
	-- Big round glasses
	for _, side in { -1, 1 } do
		ring(ctx, "Glasses", ctx.Head + Vector3.new(side * 0.34, 0.1, -0.95), 0.25, 0.07, INK, nil, CFrame.Angles(math.pi / 2, 0, 0), 12)
	end
end

function Mascots.ChillGuy(ctx: Ctx)
	person(ctx, Color3.fromRGB(150, 150, 155), { "Hip", "Hip" }, { Mouth = "Smirk", EyeStyle = "Sleepy", R = 0.95 })
	-- Hands in pockets, relaxed, sneakers and jeans.
	egg(ctx, "Sweater", Vector3.new(1.45, 0.5, 1.15), CFrame.new(0, 1.85, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Fabric)
	Props.notes(ctx, ctx.Head + Vector3.new(0.4, 0.5, 0), Color3.fromRGB(180, 220, 255), 2)
end

function Mascots.Taper(ctx: Ctx)
	person(ctx, ctx.Look.Primary, { "Face", "Hip" }, { Mouth = "Smirk", Brows = "Raised", R = 0.95 })
	hair(ctx, HAIR, "Fade")
	-- The fade: lighter sides
	for _, side in { -1, 1 } do
		egg(ctx, "Fade", Vector3.new(0.3, 0.6, 1.3), CFrame.new(ctx.Head + Vector3.new(side * 0.88, 0.25, 0.1)), tint(HAIR, 0.35))
	end
end

function Mascots.Jenny(ctx: Ctx)
	person(ctx, Color3.fromRGB(255, 120, 170), { "Down", "Up" }, { Mouth = "Smile", Cheeks = true, R = 0.95 })
	hair(ctx, Color3.fromRGB(110, 60, 30), "Long")
	Props.sign(ctx, hand(ctx, 2), "8675309", Color3.fromRGB(255, 200, 230))
end

function Mascots.Snoop(ctx: Ctx)
	person(ctx, Color3.fromRGB(60, 40, 90), { "Hip", "Wave" }, { Mouth = "Smirk", EyeStyle = "Sleepy", R = 0.95 })
	shades(ctx)
	chain(ctx)
	for _, side in { -1, 1 } do
		capsule(ctx, "Braid", ctx.Head + Vector3.new(side * 0.7, 0.2, 0.3), ctx.Head + Vector3.new(side * 0.75, -0.9, 0.3), 0.16, HAIR)
	end
	-- A purple haze aura
	for i = 1, 8 do
		local angle = i / 8 * math.pi * 2
		local puff = ball(ctx, "Haze", 0.6, Vector3.new(math.cos(angle) * 1.4, 1.2 + math.sin(i * 1.7) * 0.8, math.sin(angle) * 1.4), Color3.fromRGB(170, 120, 230))
		puff.Transparency = 0.55
	end
end

function Mascots.Rick(ctx: Ctx)
	person(ctx, Color3.fromRGB(70, 65, 70), { "Hold", "Wave" }, { Mouth = "Open", Brows = "Up", R = 0.95 }, Color3.fromRGB(40, 40, 45))
	hair(ctx, Color3.fromRGB(190, 120, 70), "Fade")
	Props.mic(ctx, hand(ctx, 1))
	Props.notes(ctx, ctx.Head + Vector3.new(0, 0.4, 0), Color3.fromRGB(255, 220, 120), 4)
end

function Mascots.Shaggy(ctx: Ctx)
	person(ctx, Color3.fromRGB(120, 170, 60), { "Fist", "Fist" }, { Mouth = "Flat", EyeStyle = "Glow", EyeColor = Color3.fromRGB(220, 230, 255), R = 0.95 }, Color3.fromRGB(140, 100, 60))
	hair(ctx, Color3.fromRGB(150, 110, 50), "Fade")
	egg(ctx, "Goatee", Vector3.new(0.3, 0.3, 0.15), CFrame.new(ctx.Head + Vector3.new(0, -0.75, -0.6)), Color3.fromRGB(150, 110, 50))
	-- Silver ultra instinct aura
	for i = 1, 12 do
		local angle = i / 12 * math.pi * 2
		local spike = capsule(ctx, "Aura", Vector3.new(math.cos(angle) * 1.2, 0.4, math.sin(angle) * 1.0 + 0.3), Vector3.new(math.cos(angle) * 1.45, 2.4 + (i % 3) * 0.6, math.sin(angle) * 1.2 + 0.3), 0.2, Color3.fromRGB(210, 220, 255), NEON)
		spike.Transparency = 0.35
	end
end

function Mascots.BigBrain(ctx: Ctx)
	-- A huge blue head, smug.
	Kit.chibi(ctx, { Body = INK, Skin = Color3.fromRGB(90, 150, 230), Legs = INK, Poses = { "Hip", "Point" }, HeadSize = 2.7, Face = { Mouth = "Smirk", Brows = "Raised", R = 1.35 } })
	egg(ctx, "Collar", Vector3.new(1.4, 0.6, 0.8), CFrame.new(0, 2.0, 0.25) * CFrame.Angles(-0.4, 0, 0), INK)
end

function Mascots.Maestro(ctx: Ctx)
	person(ctx, INK, { "Up", "Wave" }, { Mouth = "Smirk", Brows = "Raised", R = 0.95 }, INK)
	hair(ctx, HAIR, "Fade")
	capsule(ctx, "Baton", hand(ctx, 1), hand(ctx, 1) + Vector3.new(-0.3, 0.8, -0.1), 0.06, WHITE)
	Props.notes(ctx, ctx.Head + Vector3.new(0, 0.2, 0), GOLD, 6)
	egg(ctx, "BowTie", Vector3.new(0.45, 0.2, 0.1), CFrame.new(0, 1.92, -0.52), RED)
	chain(ctx)
end

-- Builds the named design; unknown names fall back to Default.
local function build(ctx: Ctx, design: string)
	local builder = Mascots[design] or Mascots.Default
	builder(ctx)
end

return { build = build, Designs = Mascots }
