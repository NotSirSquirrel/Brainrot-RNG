--!strict
--[[
	BrainrotFigure
	Builds a Brainrot's 3D model from its look (Shared/BrainrotLooks). Every
	model uses the same soft style (rounded boxes, capsules, big glossy eyes;
	the shapes live in Kit), so the whole roster looks like one family.

	- Creatures (this file): the shark in sneakers, the log with a bat, the
	  toilet head, the calculator and the other meme creatures.
	- Mascots: slang words and famous people act out their names on one
	  round chibi body (Fanum Tax steals fries, Touch Grass stands on grass).
	- Legends: one-off showpieces for everything rarer than 1 in a million.

	Tier extras go on top: sparkles (Epic), crown and glow (Legendary), wings
	(Mythic), halo and shimmering shell (Transcendent). Every figure is scaled
	to the same height, except the extremely rare ones, which grow up to 6x
	(FigureStyle.sizeFor).

	Used for the companion that floats behind its owner (AuraRenderer) and
	for the spinning pictures shown when you roll it (Portrait).

	Real art: a Model named after the Brainrot's Id in
	ReplicatedStorage.BrainrotModels (assets/BrainrotModels in the repo)
	replaces the built model.

	Every model faces -Z, like a character, and pivots on its centre.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BrainrotData = require(Shared:WaitForChild("BrainrotData"))
local BrainrotLooks = require(Shared:WaitForChild("BrainrotLooks"))

type Brainrot = BrainrotData.Brainrot
type Look = BrainrotLooks.Look

local Kit = require(script:WaitForChild("Kit"))
local Mascots = require(script:WaitForChild("Mascots"))
local Legends = require(script:WaitForChild("Legends"))

type Ctx = Kit.Ctx

local WHITE, INK, GOLD, PINK, METAL, SHOE = Kit.WHITE, Kit.INK, Kit.GOLD, Kit.PINK, Kit.METAL, Kit.SHOE
local SM, NEON = Kit.SM, Kit.NEON
local shade, tint = Kit.shade, Kit.tint
local ball, egg, drum, wedge = Kit.ball, Kit.egg, Kit.drum, Kit.wedge
local capsule, rbox = Kit.capsule, Kit.rbox
local face, digits, setHead = Kit.face, Kit.digits, Kit.setHead
local legs, suitBody = Kit.legs, Kit.suitBody

-- Every box is drawn with rounded corners and every stick with round ends,
-- so the older creatures match the soft style of the mascots.
local function block(ctx: Ctx, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	if math.min(size.X, size.Y) >= 0.3 then
		return rbox(ctx, name, size, cf, color, material)
	end
	return Kit.block(ctx, name, size, cf, color, material)
end

local function rod(ctx: Ctx, name: string, a: Vector3, b: Vector3, diameter: number, color: Color3, material: Enum.Material?): Part
	return capsule(ctx, name, a, b, diameter, color, material)
end

-- Old builders pass a single pose name.
local function arms(ctx: Ctx, shoulderY: number, shoulderX: number, color: Color3, pose: string?)
	local p: Kit.Pose = if pose == "Up" or pose == "Out" then pose else "Down"
	Kit.arms(ctx, shoulderY, shoulderX, color, { p, p })
end

local BrainrotFigure = {}

---------------------------------------------------------------------------
-- Creatures. Each builds round (0, 0, 0) with feet at y = 0, facing -Z.
---------------------------------------------------------------------------

local Builders: { [string]: (Ctx) -> () } = {}

function Builders.Chad(ctx: Ctx)
	local look = ctx.Look
	local outfit = look.Primary
	legs(ctx, shade(outfit, 0.45), 0.95, 0.32, SHOE)
	-- V-shaped torso with pecs
	egg(ctx, "Waist", Vector3.new(1.1, 0.8, 0.75), CFrame.new(0, 1.25, 0), outfit)
	egg(ctx, "Chest", Vector3.new(1.75, 0.95, 0.9), CFrame.new(0, 1.72, 0), outfit)
	for _, side in { -1, 1 } do
		egg(ctx, "Pec", Vector3.new(0.6, 0.4, 0.2), CFrame.new(side * 0.33, 1.78, -0.4), tint(outfit, 0.15))
		egg(ctx, "Bicep", Vector3.new(0.45, 0.6, 0.45), CFrame.new(side * 1.0, 1.65, 0), look.Skin)
	end
	arms(ctx, 1.95, 0.95, look.Skin)
	local head = Vector3.new(0, 2.95, 0)
	egg(ctx, "Head", Vector3.new(1.35, 1.6, 1.4), CFrame.new(head), look.Skin)
	-- The famous jawline: two thick round bars meeting at a square chin.
	for _, side in { -1, 1 } do
		capsule(ctx, "Jaw", head + Vector3.new(side * 0.55, -0.35, -0.05), head + Vector3.new(side * 0.2, -0.85, -0.45), 0.5, look.Skin)
	end
	capsule(ctx, "Chin", head + Vector3.new(-0.2, -0.85, -0.45), head + Vector3.new(0.2, -0.85, -0.45), 0.5, shade(look.Skin, 0.04))
	egg(ctx, "Hair", Vector3.new(1.4, 0.6, 1.35), CFrame.new(head + Vector3.new(0, 0.62, 0.1)), shade(look.Skin, 0.75))
	face(ctx, head - Vector3.new(0, 0, 0.7), 1.1, { Mouth = "Flat", Brows = "Angry", EyeSize = 0.26 })
	setHead(ctx, head, 0.75)
end

function Builders.Npc(ctx: Ctx)
	local grey = Color3.fromRGB(170, 172, 178)
	local isNoob = string.find(string.lower(ctx.Model.Name), "noob") ~= nil
	local skin = if isNoob then Color3.fromRGB(245, 205, 48) else grey
	legs(ctx, if isNoob then Color3.fromRGB(75, 151, 75) else shade(grey, 0.35), 1.0, 0.3, INK)
	block(ctx, "Torso", Vector3.new(1.3, 1.1, 0.7), CFrame.new(0, 1.5, 0), if isNoob then Color3.fromRGB(13, 105, 172) else ctx.Look.Primary)
	arms(ctx, 1.85, 0.75, skin)
	local head = Vector3.new(0, 2.65, 0)
	block(ctx, "Head", Vector3.new(1.1, 1.1, 1.1), CFrame.new(head), skin)
	face(ctx, head - Vector3.new(0, 0, 0.56), 0.95, { Mouth = if isNoob then "Smile" else "Flat", EyeSize = 0.22 })
	setHead(ctx, head, 0.6)
end

function Builders.Toilet(ctx: Ctx)
	local porcelain = Color3.fromRGB(240, 244, 248)
	drum(ctx, "Base", Vector3.new(0, 0.45, 0.1), 0.9, 1.0, porcelain, Enum.Material.Marble)
	drum(ctx, "Bowl", Vector3.new(0, 1.15, 0), 0.7, 1.9, porcelain, Enum.Material.Marble)
	drum(ctx, "Seat", Vector3.new(0, 1.56, 0), 0.14, 2.0, tint(ctx.Look.Primary, 0.3))
	block(ctx, "Tank", Vector3.new(1.6, 1.5, 0.6), CFrame.new(0, 2.05, 0.95), porcelain, Enum.Material.Marble)
	block(ctx, "Lid", Vector3.new(1.75, 0.14, 0.75), CFrame.new(0, 2.85, 0.95), porcelain, Enum.Material.Marble)
	block(ctx, "Handle", Vector3.new(0.35, 0.08, 0.1), CFrame.new(-0.55, 2.5, 0.63), METAL, Enum.Material.Metal)
	local head = Vector3.new(0, 2.25, -0.15)
	ball(ctx, "Head", 1.35, head, ctx.Look.Skin)
	block(ctx, "Hair", Vector3.new(1.0, 0.18, 0.9), CFrame.new(head + Vector3.new(0, 0.62, 0.1)), shade(ctx.Look.Skin, 0.7))
	face(ctx, head - Vector3.new(0, 0, 0.67), 1.05, { Mouth = "Open", Brows = "Up", R = 0.675 })
	setHead(ctx, head, 0.675)
end

-- A chunky sneaker centred under `at` (ankle on the ground), toe toward -Z.
local function sneaker(ctx: Ctx, at: Vector3, color: Color3, scale: number?)
	local k = scale or 1
	local base = Vector3.new(at.X, 0, at.Z)
	egg(ctx, "Sneaker", Vector3.new(0.46, 0.34, 0.74) * k, CFrame.new(base + Vector3.new(0, 0.2, -0.1) * k), color)
	egg(ctx, "ToeCap", Vector3.new(0.4, 0.22, 0.3) * k, CFrame.new(base + Vector3.new(0, 0.14, -0.38) * k), WHITE)
	block(ctx, "Sole", Vector3.new(0.48, 0.1, 0.8) * k, CFrame.new(base + Vector3.new(0, 0.05, -0.1) * k), WHITE)
	block(ctx, "Stripe", Vector3.new(0.48, 0.06, 0.36) * k, CFrame.new(base + Vector3.new(0, 0.22, -0.04) * k) * CFrame.Angles(-0.45, 0, 0), WHITE)
	drum(ctx, "Collar", base + Vector3.new(0, 0.36, 0.06) * k, 0.06 * k, 0.36 * k, shade(color, 0.3))
end

-- Big cartoon eyes on a creature's side (for sharks and crocodiles).
local function sideEye(ctx: Ctx, at: Vector3, size: number, side: number)
	ball(ctx, "EyeWhite", size, at, WHITE)
	ball(ctx, "Pupil", size * 0.55, at + Vector3.new(side * size * 0.22, 0, -size * 0.12), INK)
	ball(ctx, "Shine", size * 0.2, at + Vector3.new(side * size * 0.38, size * 0.12, -size * 0.2), WHITE, NEON)
end

local SHARK_BLUE = Color3.fromRGB(78, 138, 206)
local CROC_GREEN = Color3.fromRGB(92, 150, 70)
local LIGHT_WOOD = Color3.fromRGB(196, 150, 100)

-- Tralalero Tralala: a blue shark standing on three legs in sneakers.
function Builders.Shark(ctx: Ctx)
	local blue = SHARK_BLUE:Lerp(ctx.Look.Primary, 0.25)
	local belly = Color3.fromRGB(245, 248, 250)
	local y = 2.15
	-- Body: head, middle and tail, tapering toward the back (+Z).
	egg(ctx, "Body", Vector3.new(1.6, 1.5, 2.4), CFrame.new(0, y, 0.25), blue)
	egg(ctx, "Head", Vector3.new(1.45, 1.35, 1.7), CFrame.new(0, y + 0.02, -1.05), blue)
	egg(ctx, "Snout", Vector3.new(1.05, 0.85, 0.9), CFrame.new(0, y + 0.12, -1.75), blue)
	egg(ctx, "TailBody", Vector3.new(0.95, 0.9, 1.7), CFrame.new(0, y + 0.12, 1.55), blue)
	egg(ctx, "TailTip", Vector3.new(0.55, 0.55, 0.9), CFrame.new(0, y + 0.2, 2.35), blue)
	egg(ctx, "Belly", Vector3.new(1.3, 0.9, 3.4), CFrame.new(0, y - 0.32, -0.35), belly)
	-- Mouth with two rows of teeth.
	egg(ctx, "Mouth", Vector3.new(0.95, 0.32, 0.5), CFrame.new(0, y - 0.22, -1.75), Color3.fromRGB(150, 40, 60))
	for _, row in { 1, -1 } do
		for i = -3, 3 do
			local x = i * 0.12
			local z = -1.92 + math.abs(i) * 0.06
			local cf = CFrame.new(x, y - 0.22 + row * 0.1, z) * CFrame.Angles(if row > 0 then math.pi else 0, 0, 0)
			wedge(ctx, "Tooth", Vector3.new(0.09, 0.14, 0.08), cf, WHITE)
		end
	end
	for _, side in { -1, 1 } do
		sideEye(ctx, Vector3.new(side * 0.55, y + 0.38, -1.45), 0.34, side)
		block(ctx, "Brow", Vector3.new(0.3, 0.07, 0.1), CFrame.new(side * 0.55, y + 0.62, -1.5) * CFrame.Angles(0, 0, side * 0.35), INK)
		for g = 0, 2 do
			block(ctx, "Gill", Vector3.new(0.04, 0.45, 0.05), CFrame.new(side * 0.74, y + 0.05, -0.45 + g * 0.18) * CFrame.Angles(0, 0, side * 0.15), shade(blue, 0.35))
		end
		-- Side fins
		wedge(ctx, "Fin", Vector3.new(0.1, 0.65, 0.75), CFrame.new(side * 0.95, y - 0.35, -0.3) * CFrame.Angles(0, 0, side * 1.1), shade(blue, 0.08))
	end
	-- Dorsal fin and the crescent tail.
	wedge(ctx, "DorsalFin", Vector3.new(0.16, 1.15, 1.1), CFrame.new(0, y + 1.25, 0.25), blue)
	wedge(ctx, "TailTop", Vector3.new(0.14, 1.2, 0.75), CFrame.new(0, y + 0.85, 2.75) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(-0.35, 0, 0), blue)
	wedge(ctx, "TailBottom", Vector3.new(0.14, 0.8, 0.6), CFrame.new(0, y - 0.25, 2.65) * CFrame.Angles(math.pi, 0, 0) * CFrame.Angles(0.35, 0, 0), blue)
	-- Three strong legs in sneakers.
	local shoe = Color3.fromRGB(40, 110, 230):Lerp(ctx.Look.Primary, 0.3)
	for _, foot in { Vector3.new(-0.42, 0, -0.55), Vector3.new(0.42, 0, -0.55), Vector3.new(0, 0, 0.75) } do
		local hip = Vector3.new(foot.X * 0.8, y - 0.55, foot.Z)
		local knee = Vector3.new(foot.X, 0.95, foot.Z - 0.12)
		egg(ctx, "Thigh", Vector3.new(0.48, 0.75, 0.52), CFrame.lookAt((hip + knee) / 2, knee) * CFrame.Angles(math.pi / 2, 0, 0), blue)
		rod(ctx, "Shin", knee, foot + Vector3.new(0, 0.35, 0), 0.32, blue)
		sneaker(ctx, foot, shoe)
	end
	setHead(ctx, Vector3.new(0, y + 0.3, -1.2), 0.7)
end

-- Tung Tung Tung Sahur: a wide-eyed wooden log holding a baseball bat.
function Builders.Log(ctx: Ctx)
	local wood = LIGHT_WOOD:Lerp(ctx.Look.Primary, 0.2)
	local bottom, height, width = 0.75, 2.9, 1.4
	local mid = Vector3.new(0, bottom + height / 2, 0)
	drum(ctx, "Trunk", mid, height, width, wood, Enum.Material.Wood)
	-- Bark ridges round the sides, and the cut rings on top.
	for i = 0, 11 do
		local angle = i / 12 * math.pi * 2
		local at = mid + Vector3.new(math.cos(angle) * width * 0.49, ((i * 37) % 7) * 0.08 - 0.25, math.sin(angle) * width * 0.49)
		block(ctx, "Bark", Vector3.new(0.1, height * (0.55 + (i % 3) * 0.12), 0.12), CFrame.lookAt(at, at + Vector3.new(math.cos(angle), 0, math.sin(angle))), shade(wood, 0.22), Enum.Material.Wood)
	end
	local top = mid + Vector3.new(0, height / 2, 0)
	drum(ctx, "CutTop", top, 0.04, width * 0.96, tint(wood, 0.35), Enum.Material.WoodPlanks)
	for k, d in { 0.75, 0.5, 0.25 } do
		drum(ctx, "Ring", top + Vector3.new(0, 0.02 + k * 0.004, 0), 0.02, width * d, shade(wood, 0.2), Enum.Material.Wood)
	end
	-- That stare.
	local faceAt = Vector3.new(0, bottom + height * 0.66, -width / 2)
	face(ctx, faceAt, 1.25, { Mouth = "Open", Brows = "Up", R = width / 2, EyeSize = 0.46 })
	-- Thin wooden arms and legs.
	local limb = shade(wood, 0.12)
	for _, side in { -1, 1 } do
		local hip = Vector3.new(side * 0.32, bottom + 0.1, 0)
		local foot = Vector3.new(side * 0.36, 0.12, -0.05)
		rod(ctx, "Leg", hip, foot, 0.2, limb, Enum.Material.Wood)
		egg(ctx, "Foot", Vector3.new(0.34, 0.2, 0.55), CFrame.new(foot + Vector3.new(0, -0.02, -0.15)), limb, Enum.Material.Wood)
	end
	local leftShoulder = mid + Vector3.new(-width / 2, 0.35, 0)
	local leftHand = leftShoulder + Vector3.new(-0.45, -0.75, -0.15)
	rod(ctx, "Arm", leftShoulder, leftHand, 0.18, limb, Enum.Material.Wood)
	ball(ctx, "Hand", 0.26, leftHand, limb, Enum.Material.Wood)
	local rightShoulder = mid + Vector3.new(width / 2, 0.35, 0)
	local rightHand = rightShoulder + Vector3.new(0.55, 0.2, -0.35)
	rod(ctx, "Arm", rightShoulder, rightHand, 0.18, limb, Enum.Material.Wood)
	ball(ctx, "Hand", 0.26, rightHand, limb, Enum.Material.Wood)
	-- The bat, raised over the shoulder: knob, handle, then a fat barrel.
	local bat = Color3.fromRGB(150, 98, 52)
	local grip = rightHand + Vector3.new(0, -0.35, 0.05)
	local barrelStart = rightHand + Vector3.new(0.12, 0.7, 0.25)
	local barrelEnd = rightHand + Vector3.new(0.3, 2.0, 0.55)
	ball(ctx, "BatKnob", 0.22, grip, bat, Enum.Material.Wood)
	rod(ctx, "BatHandle", grip, barrelStart, 0.14, bat, Enum.Material.Wood)
	rod(ctx, "BatBarrel", barrelStart, barrelEnd, 0.34, bat, Enum.Material.Wood)
	ball(ctx, "BatEnd", 0.34, barrelEnd, bat, Enum.Material.Wood)
	setHead(ctx, top - Vector3.new(0, 0.4, 0), width / 2)
end

-- Bombardiro Crocodilo: a crocodile that is also a bomber plane.
function Builders.CrocPlane(ctx: Ctx)
	local green = CROC_GREEN:Lerp(ctx.Look.Primary, 0.25)
	local belly = Color3.fromRGB(214, 208, 150)
	local y = 1.9
	egg(ctx, "Fuselage", Vector3.new(1.35, 1.25, 3.6), CFrame.new(0, y, 0.35), green)
	egg(ctx, "Belly", Vector3.new(1.05, 0.7, 3.2), CFrame.new(0, y - 0.35, 0.3), belly)
	-- Scales: rows of bumps along the back.
	for i = 0, 5 do
		for _, side in { -1, 1 } do
			ball(ctx, "Scale", 0.26, Vector3.new(side * 0.22, y + 0.58, -0.6 + i * 0.42), shade(green, 0.15))
		end
	end
	-- The crocodile head: long upper jaw, lower jaw, teeth, nostrils and eyes on top.
	local head = Vector3.new(0, y + 0.1, -1.55)
	egg(ctx, "Head", Vector3.new(1.15, 0.85, 1.1), CFrame.new(head), green)
	egg(ctx, "UpperJaw", Vector3.new(0.95, 0.42, 1.9), CFrame.new(head + Vector3.new(0, 0.02, -1.0)), green)
	egg(ctx, "LowerJaw", Vector3.new(0.85, 0.3, 1.7), CFrame.new(head + Vector3.new(0, -0.32, -0.9)) * CFrame.Angles(-0.12, 0, 0), belly)
	egg(ctx, "MouthInside", Vector3.new(0.8, 0.12, 1.5), CFrame.new(head + Vector3.new(0, -0.17, -0.9)), Color3.fromRGB(150, 40, 60))
	for _, side in { -1, 1 } do
		for i = 0, 5 do
			local z = head.Z - 0.35 - i * 0.26
			wedge(ctx, "Tooth", Vector3.new(0.07, 0.15, 0.1), CFrame.new(side * 0.36, head.Y - 0.12, z) * CFrame.Angles(math.pi, 0, 0), WHITE)
			wedge(ctx, "Tooth", Vector3.new(0.07, 0.12, 0.1), CFrame.new(side * 0.32, head.Y - 0.24, z - 0.13), WHITE)
		end
		ball(ctx, "Nostril", 0.14, head + Vector3.new(side * 0.15, 0.24, -1.8), shade(green, 0.3))
		ball(ctx, "EyeBump", 0.5, head + Vector3.new(side * 0.3, 0.45, -0.1), green)
		sideEye(ctx, head + Vector3.new(side * 0.33, 0.55, -0.24), 0.3, side)
		block(ctx, "Brow", Vector3.new(0.3, 0.07, 0.1), CFrame.new(head + Vector3.new(side * 0.32, 0.78, -0.3)) * CFrame.Angles(0, 0, side * 0.4), INK)
	end
	-- Wings with roundels, engines with spinning-looking propellers, bombs.
	local metal = Color3.fromRGB(128, 136, 120)
	block(ctx, "Wing", Vector3.new(3.8, 0.14, 1.15), CFrame.new(0, y + 0.05, 0.05), metal, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		wedge(ctx, "WingTip", Vector3.new(0.14, 0.8, 1.15), CFrame.new(side * 2.3, y + 0.05, 0.05) * CFrame.Angles(0, 0, side * math.pi / 2), metal, Enum.Material.Metal)
		drum(ctx, "Roundel", Vector3.new(side * 1.5, y + 0.13, 0.05), 0.03, 0.62, WHITE)
		drum(ctx, "RoundelInner", Vector3.new(side * 1.5, y + 0.15, 0.05), 0.03, 0.36, Color3.fromRGB(210, 45, 45))
		local engine = Vector3.new(side * 1.05, y - 0.05, -0.5)
		rod(ctx, "Engine", engine + Vector3.new(0, 0, 0.9), engine, 0.48, shade(metal, 0.25), Enum.Material.Metal)
		drum(ctx, "Spinner", engine - Vector3.new(0, 0, 0.05), 0.1, 0.3, INK).CFrame = CFrame.new(engine - Vector3.new(0, 0, 0.08)) * CFrame.Angles(0, math.pi / 2, 0)
		for blade = 0, 2 do
			block(ctx, "Propeller", Vector3.new(0.13, 1.0, 0.04), CFrame.new(engine - Vector3.new(0, 0, 0.14)) * CFrame.Angles(0, 0, blade * math.pi * 2 / 3 + 0.3), INK)
		end
		local bomb = Vector3.new(side * 0.45, y - 0.72, 0.4)
		egg(ctx, "Bomb", Vector3.new(0.34, 0.34, 0.95), CFrame.new(bomb), Color3.fromRGB(60, 62, 70))
		wedge(ctx, "BombFin", Vector3.new(0.04, 0.2, 0.2), CFrame.new(bomb + Vector3.new(0, 0.12, 0.5)), Color3.fromRGB(60, 62, 70))
	end
	-- Tail: the crocodile's own tail ending in tail planes.
	egg(ctx, "Tail", Vector3.new(0.75, 0.7, 1.6), CFrame.new(0, y + 0.15, 2.4), green)
	block(ctx, "TailPlane", Vector3.new(1.9, 0.1, 0.6), CFrame.new(0, y + 0.3, 2.9), metal, Enum.Material.Metal)
	wedge(ctx, "TailFin", Vector3.new(0.12, 0.95, 0.8), CFrame.new(0, y + 0.8, 2.85), green)
	setHead(ctx, head + Vector3.new(0, 0.3, 0), 0.55)
end

-- Brr Brr Patapim: a leafy forest creature with a monkey face, a big nose
-- and enormous feet.
function Builders.TreeMonkey(ctx: Ctx)
	local bark = Color3.fromRGB(112, 78, 48)
	local leaf = Color3.fromRGB(86, 150, 60):Lerp(ctx.Look.Primary, 0.2)
	local skin = Color3.fromRGB(224, 182, 140)
	-- Trunk legs and huge bare feet.
	for _, side in { -1, 1 } do
		rod(ctx, "Leg", Vector3.new(side * 0.42, 1.4, 0), Vector3.new(side * 0.5, 0.35, -0.05), 0.36, bark, Enum.Material.Wood)
		egg(ctx, "BigFoot", Vector3.new(0.85, 0.42, 1.55), CFrame.new(side * 0.55, 0.2, -0.45), skin)
		for toe = -1, 1 do
			ball(ctx, "Toe", 0.24, Vector3.new(side * 0.55 + toe * 0.22, 0.25, -1.17), skin)
		end
	end
	-- A bushy body of leaves round a trunk.
	drum(ctx, "Trunk", Vector3.new(0, 2.0, 0.05), 1.6, 1.1, bark, Enum.Material.Wood)
	local clumps = {
		Vector3.new(0, 3.35, 0.15), Vector3.new(-0.75, 3.0, 0.2), Vector3.new(0.75, 3.05, 0.2),
		Vector3.new(-0.5, 3.55, 0.45), Vector3.new(0.5, 3.6, 0.4), Vector3.new(0, 3.75, 0.55),
		Vector3.new(-0.95, 2.45, 0.3), Vector3.new(0.95, 2.5, 0.3),
	}
	for index, at in clumps do
		ball(ctx, "Leaves", 1.0 + (index % 3) * 0.18, at, if index % 2 == 0 then leaf else shade(leaf, 0.12), Enum.Material.Grass)
	end
	-- Twiggy arms.
	for _, side in { -1, 1 } do
		local hand = Vector3.new(side * 1.35, 1.65, -0.35)
		rod(ctx, "Arm", Vector3.new(side * 0.5, 2.3, 0), hand, 0.16, bark, Enum.Material.Wood)
		rod(ctx, "Twig", hand, hand + Vector3.new(side * 0.25, 0.3, 0), 0.08, bark, Enum.Material.Wood)
		ball(ctx, "Hand", 0.28, hand, skin)
	end
	-- The monkey face, with that nose.
	local head = Vector3.new(0, 2.55, -0.5)
	egg(ctx, "Face", Vector3.new(1.15, 1.1, 0.5), CFrame.new(head), skin)
	egg(ctx, "Nose", Vector3.new(0.38, 0.62, 0.5), CFrame.new(head + Vector3.new(0, -0.08, -0.35)) * CFrame.Angles(0.35, 0, 0), shade(skin, 0.18))
	for _, side in { -1, 1 } do
		ball(ctx, "Nostril", 0.09, head + Vector3.new(side * 0.08, -0.33, -0.52), shade(skin, 0.55))
		egg(ctx, "Ear", Vector3.new(0.14, 0.42, 0.36), CFrame.new(head + Vector3.new(side * 0.6, 0.05, 0.1)), skin)
	end
	face(ctx, head + Vector3.new(0, 0.05, -0.25), 0.85, { Mouth = "Grin", Brows = "Up", EyeSize = 0.34, R = 0.55 })
	setHead(ctx, Vector3.new(0, 3.4, 0.2), 0.8)
end

local function cup(ctx: Ctx, center: Vector3, height: number, diameter: number, coffee: Color3, foamHeart: boolean?): Vector3
	drum(ctx, "Cup", center, height, diameter, WHITE)
	drum(ctx, "CupBottom", center - Vector3.new(0, height * 0.42, 0), height * 0.16, diameter * 0.86, WHITE)
	drum(ctx, "CupRim", center + Vector3.new(0, height / 2, 0), 0.05, diameter * 1.04, Color3.fromRGB(235, 235, 240))
	drum(ctx, "Coffee", center + Vector3.new(0, height / 2 - 0.02, 0), 0.06, diameter * 0.92, coffee)
	if foamHeart then
		for _, side in { -1, 1 } do
			ball(ctx, "Foam", diameter * 0.22, center + Vector3.new(side * diameter * 0.08, height / 2 + 0.01, diameter * 0.02), tint(coffee, 0.8))
		end
		wedge(ctx, "Foam", Vector3.new(diameter * 0.3, 0.02, diameter * 0.2), CFrame.new(center + Vector3.new(0, height / 2 + 0.03, -diameter * 0.15)) * CFrame.Angles(0, math.pi, 0), tint(coffee, 0.8))
	else
		ball(ctx, "Foam", diameter * 0.4, center + Vector3.new(0, height / 2 - 0.02, 0), tint(coffee, 0.75))
	end
	drum(ctx, "Saucer", center - Vector3.new(0, height / 2 + 0.02, 0), 0.08, diameter * 1.45, WHITE)
	local handle = center + Vector3.new(diameter / 2 + 0.2, 0, 0)
	drum(ctx, "Handle", handle, 0.14, height * 0.6, WHITE).CFrame = CFrame.new(handle) * CFrame.Angles(0, math.pi / 2, 0)
	drum(ctx, "HandleHole", handle, 0.16, height * 0.32, shade(coffee, 0.3)).CFrame = CFrame.new(handle) * CFrame.Angles(0, math.pi / 2, 0)
	return center
end

-- Cappuccino Assassino: a coffee-cup-headed ninja with two katanas.
function Builders.Cup(ctx: Ctx)
	local coffee = Color3.fromRGB(111, 74, 48):Lerp(ctx.Look.Primary, 0.2)
	local suit = Color3.fromRGB(36, 34, 44)
	-- Ninja body.
	legs(ctx, suit, 1.0, 0.3, INK)
	block(ctx, "Torso", Vector3.new(1.15, 1.05, 0.7), CFrame.new(0, 1.55, 0), suit, Enum.Material.Fabric)
	block(ctx, "Sash", Vector3.new(1.2, 0.2, 0.75), CFrame.new(0, 1.12, 0), Color3.fromRGB(190, 40, 50), Enum.Material.Fabric)
	-- Arms out, a katana in each hand.
	for _, side in { -1, 1 } do
		local shoulder = Vector3.new(side * 0.62, 1.92, 0)
		local hand = shoulder + Vector3.new(side * 0.55, -0.55, -0.35)
		rod(ctx, "Arm", shoulder, hand, 0.24, suit, Enum.Material.Fabric)
		ball(ctx, "Hand", 0.3, hand, suit)
		local blade = CFrame.lookAt(hand, hand + Vector3.new(side * 0.35, 0.9, -0.5))
		block(ctx, "Hilt", Vector3.new(0.12, 0.12, 0.5), blade * CFrame.new(0, 0, 0.05), INK)
		drum(ctx, "Guard", (blade * CFrame.new(0, 0, -0.22)).Position, 0.05, 0.3, GOLD).CFrame = blade * CFrame.new(0, 0, -0.22) * CFrame.Angles(0, math.pi / 2, 0)
		block(ctx, "Katana", Vector3.new(0.05, 0.16, 1.7), blade * CFrame.new(0, 0, -1.1), Color3.fromRGB(215, 225, 235), Enum.Material.Metal)
	end
	-- The cup head with its mask.
	local center = cup(ctx, Vector3.new(0, 2.75, 0), 1.25, 1.35, coffee)
	drum(ctx, "Mask", center + Vector3.new(0, 0.12, 0), 0.34, 1.4, INK, Enum.Material.Fabric)
	for _, side in { -1, 1 } do
		block(ctx, "MaskTail", Vector3.new(0.14, 0.7, 0.08), CFrame.new(center + Vector3.new(side * 0.18, -0.15, 0.75)) * CFrame.Angles(0.5, 0, side * 0.35), INK, Enum.Material.Fabric)
	end
	face(ctx, center + Vector3.new(0, 0.05, -0.7), 1.0, { Mouth = "Flat", Brows = "Angry", R = 0.68, EyeSize = 0.3 })
	setHead(ctx, center + Vector3.new(0, 0.35, 0), 0.68)
end

-- Ballerina Cappuccina: a ballerina in a pink tutu with a cappuccino for a head.
function Builders.Ballerina(ctx: Ctx)
	local pink = Color3.fromRGB(255, 160, 200):Lerp(ctx.Look.Primary, 0.3)
	local skin = Color3.fromRGB(250, 214, 190)
	-- On her toes.
	for _, side in { -1, 1 } do
		rod(ctx, "Leg", Vector3.new(side * 0.16, 1.45, 0), Vector3.new(side * 0.14, 0.22, -0.02), 0.2, skin)
		egg(ctx, "PointeShoe", Vector3.new(0.2, 0.36, 0.24), CFrame.new(side * 0.14, 0.17, -0.02), pink, Enum.Material.Fabric)
		for k = 0, 1 do
			block(ctx, "Ribbon", Vector3.new(0.22, 0.03, 0.24), CFrame.new(side * 0.14, 0.36 + k * 0.12, -0.02) * CFrame.Angles(0, 0, side * 0.3), tint(pink, 0.3))
		end
	end
	-- Layered tutu.
	for k, d in { 2.3, 2.0, 1.7 } do
		drum(ctx, "Tutu", Vector3.new(0, 1.55 - k * 0.07, 0), 0.12, d, if k % 2 == 1 then tint(pink, 0.25) else pink, Enum.Material.Fabric)
	end
	egg(ctx, "Bodice", Vector3.new(0.72, 0.95, 0.52), CFrame.new(0, 2.0, 0), pink, Enum.Material.Fabric)
	-- Arms up in a hoop over her head.
	local top = Vector3.new(0, 4.05, -0.05)
	for _, side in { -1, 1 } do
		local shoulder = Vector3.new(side * 0.33, 2.35, 0)
		local elbow = Vector3.new(side * 0.75, 3.2, -0.05)
		rod(ctx, "Arm", shoulder, elbow, 0.15, skin)
		rod(ctx, "Arm", elbow, top + Vector3.new(side * 0.1, 0, 0), 0.13, skin)
	end
	ball(ctx, "Hands", 0.24, top, skin)
	local center = cup(ctx, Vector3.new(0, 2.95, 0), 0.95, 1.1, Color3.fromRGB(111, 78, 55), true)
	face(ctx, center + Vector3.new(0, 0.05, -0.56), 0.75, { Mouth = "Smile", Cheeks = true, R = 0.55 })
	setHead(ctx, center + Vector3.new(0, 0.35, 0), 0.55)
end

-- Lirili Larila: an elephant head on a cactus body, in sandals, with a clock.
function Builders.ElephantCactus(ctx: Ctx)
	local cactus = Color3.fromRGB(96, 160, 80):Lerp(ctx.Look.Primary, 0.2)
	local grey = Color3.fromRGB(150, 152, 162)
	-- Elephant legs in sandals.
	for _, side in { -1, 1 } do
		drum(ctx, "Leg", Vector3.new(side * 0.32, 0.4, 0), 0.6, 0.42, grey)
		block(ctx, "Sandal", Vector3.new(0.5, 0.08, 0.75), CFrame.new(side * 0.32, 0.04, -0.1), Color3.fromRGB(150, 100, 60))
		block(ctx, "Strap", Vector3.new(0.52, 0.1, 0.1), CFrame.new(side * 0.32, 0.16, -0.28), Color3.fromRGB(120, 78, 44))
		for toe = -1, 1 do
			ball(ctx, "Toenail", 0.1, Vector3.new(side * 0.32 + toe * 0.12, 0.12, -0.21), WHITE)
		end
	end
	-- Ribbed cactus body with two cactus arms.
	local mid = Vector3.new(0, 1.75, 0)
	drum(ctx, "Cactus", mid, 2.1, 1.2, cactus, Enum.Material.SmoothPlastic)
	ball(ctx, "CactusTop", 1.2, mid + Vector3.new(0, 1.05, 0), cactus)
	for i = 0, 7 do
		local angle = i / 8 * math.pi * 2
		local at = mid + Vector3.new(math.cos(angle) * 0.6, 0, math.sin(angle) * 0.6)
		egg(ctx, "Rib", Vector3.new(0.18, 2.1, 0.18), CFrame.new(at), shade(cactus, 0.12))
	end
	for _, side in { -1, 1 } do
		rod(ctx, "CactusArm", mid + Vector3.new(side * 0.55, -0.1, 0), mid + Vector3.new(side * 1.1, -0.1, 0), 0.42, cactus)
		rod(ctx, "CactusArm", mid + Vector3.new(side * 1.1, -0.15, 0), mid + Vector3.new(side * 1.1, 0.6, 0), 0.42, cactus)
		ball(ctx, "ArmTop", 0.42, mid + Vector3.new(side * 1.1, 0.6, 0), cactus)
	end
	for i = 1, 18 do
		local angle = i * 2.4
		local yy = 0.9 + (i % 9) * 0.2
		local from = Vector3.new(math.cos(angle) * 0.62, yy, math.sin(angle) * 0.62)
		block(ctx, "Spine", Vector3.new(0.03, 0.03, 0.22), CFrame.lookAt(from, from * 2 - Vector3.new(0, yy, 0)), Color3.fromRGB(250, 245, 220))
	end
	-- A pocket clock hanging from one cactus arm.
	local clock = mid + Vector3.new(1.1, -0.55, -0.2)
	rod(ctx, "ClockChain", mid + Vector3.new(1.1, -0.1, -0.15), clock, 0.04, GOLD)
	drum(ctx, "Clock", clock, 0.12, 0.5, GOLD).CFrame = CFrame.new(clock) * CFrame.Angles(0, math.pi / 2, 0)
	drum(ctx, "ClockFace", clock - Vector3.new(0, 0, 0.06), 0.02, 0.4, WHITE).CFrame = CFrame.new(clock - Vector3.new(0, 0, 0.07)) * CFrame.Angles(0, math.pi / 2, 0)
	block(ctx, "ClockHand", Vector3.new(0.03, 0.16, 0.02), CFrame.new(clock + Vector3.new(0, 0.05, -0.09)), INK)
	-- The elephant head.
	local head = Vector3.new(0, 3.35, -0.1)
	egg(ctx, "Head", Vector3.new(1.4, 1.25, 1.25), CFrame.new(head), grey)
	for _, side in { -1, 1 } do
		egg(ctx, "Ear", Vector3.new(0.12, 1.15, 1.0), CFrame.new(head + Vector3.new(side * 0.82, -0.05, 0.15)) * CFrame.Angles(0, side * 0.5, 0), shade(grey, 0.08))
		egg(ctx, "EarInner", Vector3.new(0.06, 0.8, 0.7), CFrame.new(head + Vector3.new(side * 0.8, -0.05, 0.08)) * CFrame.Angles(0, side * 0.5, 0), Color3.fromRGB(230, 170, 170))
		egg(ctx, "Tusk", Vector3.new(0.12, 0.12, 0.45), CFrame.new(head + Vector3.new(side * 0.25, -0.45, -0.7)) * CFrame.Angles(-0.5, 0, 0), WHITE)
	end
	local trunk = {
		head + Vector3.new(0, -0.1, -0.6),
		head + Vector3.new(0, -0.6, -0.85),
		head + Vector3.new(0, -1.05, -0.85),
		head + Vector3.new(0, -1.3, -0.65),
	}
	for i = 2, #trunk do
		rod(ctx, "Trunk", trunk[i - 1], trunk[i], 0.36 - i * 0.04, grey)
		ball(ctx, "TrunkJoint", 0.36 - i * 0.04, trunk[i], grey)
	end
	face(ctx, head + Vector3.new(0, 0.2, -0.6), 0.85, { Mouth = "Flat", R = 0.6, EyeSize = 0.3, Brows = "Up" })
	setHead(ctx, head, 0.65)
end

-- Chimpanzini Bananini: a chimp popping out of a peeled banana.
function Builders.BananaMonkey(ctx: Ctx)
	local yellow = Color3.fromRGB(250, 214, 60):Lerp(ctx.Look.Primary, 0.15)
	local brown = Color3.fromRGB(104, 70, 44)
	local skin = Color3.fromRGB(232, 194, 154)
	-- The banana: a curved stack ending in a brown tip, standing on little monkey feet.
	for _, side in { -1, 1 } do
		egg(ctx, "Foot", Vector3.new(0.38, 0.2, 0.55), CFrame.new(side * 0.28, 0.1, -0.12), skin)
	end
	local curve = { Vector3.new(0, 0.45, 0.15), Vector3.new(0, 0.95, 0.02), Vector3.new(0, 1.5, -0.04), Vector3.new(0, 2.0, 0) }
	for index, at in curve do
		egg(ctx, "Banana", Vector3.new(1.15 - index * 0.04, 0.85, 1.05), CFrame.new(at), yellow)
	end
	ball(ctx, "BananaTip", 0.28, Vector3.new(0, 0.1, 0.22), Color3.fromRGB(80, 60, 40))
	-- Peel flaps hanging down round the waist.
	for i = 0, 3 do
		local angle = i * math.pi / 2 + math.pi / 4
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local at = dir * 0.62 + Vector3.new(0, 2.05, 0)
		egg(ctx, "Peel", Vector3.new(0.6, 1.35, 0.14), CFrame.lookAt(at, at + dir) * CFrame.new(0, -0.35, 0) * CFrame.Angles(-0.35, 0, 0), yellow)
		egg(ctx, "PeelInside", Vector3.new(0.48, 1.2, 0.08), CFrame.lookAt(at, at + dir) * CFrame.new(0, -0.35, -0.06) * CFrame.Angles(-0.35, 0, 0), Color3.fromRGB(250, 242, 200))
	end
	-- The chimp: shoulders, arms up, head.
	egg(ctx, "Chest", Vector3.new(1.0, 0.75, 0.8), CFrame.new(0, 2.5, 0), brown)
	for _, side in { -1, 1 } do
		local hand = Vector3.new(side * 0.95, 3.4, -0.2)
		rod(ctx, "Arm", Vector3.new(side * 0.45, 2.65, 0), hand, 0.22, brown)
		ball(ctx, "Hand", 0.3, hand, skin)
	end
	local head = Vector3.new(0, 3.3, -0.05)
	ball(ctx, "Head", 1.15, head, brown)
	egg(ctx, "Face", Vector3.new(0.85, 0.78, 0.35), CFrame.new(head + Vector3.new(0, -0.08, -0.45)), skin)
	egg(ctx, "Muzzle", Vector3.new(0.6, 0.36, 0.3), CFrame.new(head + Vector3.new(0, -0.28, -0.56)), tint(skin, 0.15))
	for _, side in { -1, 1 } do
		egg(ctx, "Ear", Vector3.new(0.14, 0.42, 0.38), CFrame.new(head + Vector3.new(side * 0.6, 0.05, 0)), skin)
	end
	face(ctx, head + Vector3.new(0, 0.0, -0.6), 0.75, { Mouth = "Grin", Brows = "Up" })
	setHead(ctx, head, 0.58)
end

function Builders.Blob(ctx: Ctx)
	local purple = ctx.Look.Primary
	local body = Vector3.new(0, 1.5, 0)
	egg(ctx, "Body", Vector3.new(2.2, 2.6, 1.9), CFrame.new(body), purple)
	for _, side in { -1, 1 } do
		egg(ctx, "Arm", Vector3.new(0.5, 0.9, 0.5), CFrame.new(body + Vector3.new(side * 1.1, -0.1, 0)) * CFrame.Angles(0, 0, side * 0.5), purple)
		egg(ctx, "Foot", Vector3.new(0.6, 0.3, 0.75), CFrame.new(side * 0.5, 0.12, -0.2), shade(purple, 0.2))
	end
	if string.find(string.lower(ctx.Model.Name), "shake") then
		local shake = body + Vector3.new(1.35, 0.1, -0.4)
		drum(ctx, "Shake", shake, 0.9, 0.55, purple)
		drum(ctx, "Lid", shake + Vector3.new(0, 0.47, 0), 0.08, 0.6, WHITE)
		rod(ctx, "Straw", shake + Vector3.new(0, 0.4, 0), shake + Vector3.new(0.1, 1.0, 0), 0.08, Color3.fromRGB(230, 50, 50))
	end
	face(ctx, body + Vector3.new(0, 0.45, -0.92), 1.0, { Mouth = "Smile", R = 1.0, EyeSize = 0.22 })
	setHead(ctx, body + Vector3.new(0, 0.6, 0), 1.0)
end

function Builders.Ogre(ctx: Ctx)
	local green = Color3.fromRGB(125, 170, 60)
	legs(ctx, Color3.fromRGB(120, 90, 60), 0.95, 0.35, Color3.fromRGB(70, 50, 30))
	block(ctx, "Shirt", Vector3.new(1.5, 1.15, 0.95), CFrame.new(0, 1.5, 0), Color3.fromRGB(235, 225, 200), Enum.Material.Fabric)
	block(ctx, "Vest", Vector3.new(1.55, 1.0, 0.98), CFrame.new(0, 1.55, 0.02), Color3.fromRGB(95, 65, 40), Enum.Material.Fabric)
	block(ctx, "Belt", Vector3.new(1.6, 0.18, 1.0), CFrame.new(0, 1.0, 0), Color3.fromRGB(60, 40, 25))
	arms(ctx, 1.9, 0.85, green)
	local head = Vector3.new(0, 2.75, 0)
	egg(ctx, "Head", Vector3.new(1.5, 1.35, 1.35), CFrame.new(head), green)
	for _, side in { -1, 1 } do
		rod(ctx, "Ear", head + Vector3.new(side * 0.7, 0.2, 0), head + Vector3.new(side * 1.0, 0.45, 0), 0.22, green)
		drum(ctx, "EarTip", head + Vector3.new(side * 1.02, 0.47, 0), 0.12, 0.3, shade(green, 0.2))
	end
	face(ctx, head + Vector3.new(0, 0.05, -0.66), 1.1, { Mouth = "Grin", Brows = "Up", R = 0.7 })
	setHead(ctx, head, 0.7)
end

function Builders.Frog(ctx: Ctx)
	local green = ctx.Look.Primary
	egg(ctx, "Body", Vector3.new(2.0, 1.35, 1.9), CFrame.new(0, 0.85, 0), green)
	egg(ctx, "Belly", Vector3.new(1.4, 0.9, 0.4), CFrame.new(0, 0.7, -0.8), tint(green, 0.5))
	for _, side in { -1, 1 } do
		egg(ctx, "Thigh", Vector3.new(0.6, 0.55, 1.1), CFrame.new(side * 0.95, 0.35, 0.1), shade(green, 0.1))
		egg(ctx, "Foot", Vector3.new(0.6, 0.12, 0.6), CFrame.new(side * 0.6, 0.06, -0.85), shade(green, 0.15))
	end
	local eyeY = 1.6
	for _, side in { -1, 1 } do
		ball(ctx, "EyeBump", 0.75, Vector3.new(side * 0.5, eyeY, -0.4), green)
	end
	face(ctx, Vector3.new(0, eyeY - 0.12, -0.78), 1.6, { Mouth = "Smile", EyeSize = 0.36 })
	setHead(ctx, Vector3.new(0, 1.4, -0.2), 0.8)
end

function Builders.Pig(ctx: Ctx)
	local pink = ctx.Look.Primary
	local neck = suitBody(ctx, Color3.fromRGB(35, 35, 45), WHITE, Color3.fromRGB(200, 30, 40))
	local head = Vector3.new(0, neck + 0.75, 0)
	ball(ctx, "Head", 1.55, head, pink)
	drum(ctx, "Snout", head + Vector3.new(0, -0.15, -0.78), 0.3, 0.55, shade(pink, 0.15)).CFrame =
		CFrame.new(head + Vector3.new(0, -0.15, -0.78)) * CFrame.Angles(0, math.pi / 2, 0)
	for _, side in { -1, 1 } do
		ball(ctx, "Nostril", 0.12, head + Vector3.new(side * 0.1, -0.15, -0.94), shade(pink, 0.5))
		wedge(ctx, "Ear", Vector3.new(0.1, 0.45, 0.4), CFrame.new(head + Vector3.new(side * 0.5, 0.7, 0)) * CFrame.Angles(0, math.pi / 2, side * 0.4), shade(pink, 0.1))
	end
	face(ctx, head + Vector3.new(0, 0.15, -0.74), 1.0, { Mouth = "Flat", R = 0.78, EyeSize = 0.24 })
	setHead(ctx, head, 0.78)
end

function Builders.Rat(ctx: Ctx)
	local grey = ctx.Look.Primary
	egg(ctx, "Body", Vector3.new(1.2, 1.1, 2.0), CFrame.new(0, 0.75, 0.2), grey)
	local head = Vector3.new(0, 1.2, -0.9)
	egg(ctx, "Head", Vector3.new(0.9, 0.85, 1.1), CFrame.new(head), grey)
	ball(ctx, "Nose", 0.18, head + Vector3.new(0, -0.05, -0.57), PINK)
	for _, side in { -1, 1 } do
		drum(ctx, "Ear", head + Vector3.new(side * 0.4, 0.5, 0.1), 0.06, 0.55, PINK).CFrame =
			CFrame.new(head + Vector3.new(side * 0.4, 0.5, 0.1)) * CFrame.Angles(0, math.pi / 2, 0)
		for k = -1, 1 do
			block(ctx, "Whisker", Vector3.new(0.45, 0.02, 0.02), CFrame.new(head + Vector3.new(side * 0.35, -0.1 + k * 0.06, -0.45)) * CFrame.Angles(0, side * 0.2, k * 0.15 * side), INK)
		end
		egg(ctx, "Foot", Vector3.new(0.25, 0.12, 0.35), CFrame.new(side * 0.4, 0.06, -0.4), PINK)
	end
	local tail = { Vector3.new(0, 0.6, 1.2), Vector3.new(0.3, 0.4, 1.8), Vector3.new(0.1, 0.5, 2.4), Vector3.new(-0.3, 0.8, 2.7) }
	for i = 2, #tail do
		rod(ctx, "Tail", tail[i - 1], tail[i], 0.1, PINK)
	end
	face(ctx, head + Vector3.new(0, 0.15, -0.5), 0.7, { Mouth = "Teeth", R = 0.5 })
	setHead(ctx, head, 0.45)
end

function Builders.Dog(ctx: Ctx)
	local fur = ctx.Look.Primary
	local cream = Color3.fromRGB(250, 236, 205)
	egg(ctx, "Body", Vector3.new(1.3, 1.2, 2.0), CFrame.new(0, 1.05, 0.25), fur)
	for _, x in { -0.4, 0.4 } do
		for _, z in { -0.4, 0.85 } do
			rod(ctx, "Leg", Vector3.new(x, 0.9, z), Vector3.new(x, 0.12, z), 0.28, fur)
			ball(ctx, "Paw", 0.3, Vector3.new(x, 0.12, z - 0.05), cream)
		end
	end
	ball(ctx, "Tail", 0.45, Vector3.new(0, 1.7, 1.25), cream)
	local head = Vector3.new(0, 2.0, -0.7)
	ball(ctx, "Head", 1.4, head, fur)
	egg(ctx, "Muzzle", Vector3.new(0.75, 0.5, 0.6), CFrame.new(head + Vector3.new(0, -0.25, -0.55)), cream)
	ball(ctx, "Nose", 0.18, head + Vector3.new(0, -0.12, -0.86), INK)
	for _, side in { -1, 1 } do
		wedge(ctx, "Ear", Vector3.new(0.12, 0.5, 0.4), CFrame.new(head + Vector3.new(side * 0.38, 0.7, 0)) * CFrame.Angles(0, math.pi / 2, side * 0.2), fur)
	end
	face(ctx, head + Vector3.new(0, 0.15, -0.66), 0.95, { Mouth = "Flat", Look = 0.9, Brows = "Up", R = 0.7 })
	setHead(ctx, head, 0.7)
end

function Builders.Cat(ctx: Ctx)
	local blue = ctx.Look.Primary
	egg(ctx, "Body", Vector3.new(1.2, 1.4, 1.0), CFrame.new(0, 1.0, 0), blue)
	for _, side in { -1, 1 } do
		egg(ctx, "Foot", Vector3.new(0.4, 0.25, 0.5), CFrame.new(side * 0.35, 0.12, -0.25), tint(blue, 0.6))
	end
	rod(ctx, "Tail", Vector3.new(0, 0.6, 0.45), Vector3.new(0.4, 1.4, 0.8), 0.18, blue)
	local head = Vector3.new(0, 2.15, 0)
	ball(ctx, "Head", 1.4, head, blue)
	egg(ctx, "Muzzle", Vector3.new(0.6, 0.35, 0.3), CFrame.new(head + Vector3.new(0, -0.3, -0.6)), WHITE)
	for _, side in { -1, 1 } do
		wedge(ctx, "Ear", Vector3.new(0.12, 0.45, 0.4), CFrame.new(head + Vector3.new(side * 0.45, 0.62, 0.1)) * CFrame.Angles(0, math.pi / 2, side * 0.25), blue)
	end
	-- The floppy white hat
	egg(ctx, "Hat", Vector3.new(1.3, 0.9, 1.4), CFrame.new(head + Vector3.new(0, 0.6, 0.1)), WHITE, Enum.Material.Fabric)
	egg(ctx, "HatTip", Vector3.new(0.6, 0.5, 0.7), CFrame.new(head + Vector3.new(0, 0.95, -0.45)) * CFrame.Angles(0.6, 0, 0), WHITE, Enum.Material.Fabric)
	face(ctx, head + Vector3.new(0, 0.05, -0.68), 0.9, { Mouth = "Smile", R = 0.7, EyeSize = 0.36 })
	setHead(ctx, head + Vector3.new(0, 0.4, 0), 0.7)
end

function Builders.Bear(ctx: Ctx)
	local brown = ctx.Look.Primary
	legs(ctx, brown, 0.9, 0.35, shade(brown, 0.3))
	egg(ctx, "Body", Vector3.new(1.5, 1.5, 1.1), CFrame.new(0, 1.6, 0), brown)
	egg(ctx, "Belly", Vector3.new(1.0, 1.0, 0.3), CFrame.new(0, 1.5, -0.45), tint(brown, 0.4))
	arms(ctx, 2.0, 0.75, brown)
	local head = Vector3.new(0, 2.95, 0)
	ball(ctx, "Head", 1.4, head, brown)
	egg(ctx, "Muzzle", Vector3.new(0.7, 0.45, 0.4), CFrame.new(head + Vector3.new(0, -0.25, -0.55)), tint(brown, 0.4))
	ball(ctx, "Nose", 0.2, head + Vector3.new(0, -0.15, -0.76), INK)
	for _, side in { -1, 1 } do
		ball(ctx, "Ear", 0.45, head + Vector3.new(side * 0.55, 0.55, 0), brown)
		wedge(ctx, "BowTie", Vector3.new(0.1, 0.2, 0.25), CFrame.new(side * 0.15, 2.3, -0.55) * CFrame.Angles(0, -math.pi / 2 * side, 0), INK)
	end
	face(ctx, head + Vector3.new(0, 0.15, -0.66), 0.9, { Mouth = "Grin", R = 0.7 })
	setHead(ctx, head, 0.7)
end

function Builders.Gorilla(ctx: Ctx)
	local fur = ctx.Look.Primary
	local skin = Color3.fromRGB(70, 60, 60)
	egg(ctx, "Body", Vector3.new(1.8, 1.7, 1.3), CFrame.new(0, 1.5, 0.1), fur)
	egg(ctx, "Chest", Vector3.new(1.1, 0.9, 0.3), CFrame.new(0, 1.65, -0.5), skin)
	legs(ctx, fur, 0.7, 0.45, skin)
	local head = Vector3.new(0, 2.65, -0.15)
	ball(ctx, "Head", 1.1, head, fur)
	egg(ctx, "Face", Vector3.new(0.8, 0.75, 0.35), CFrame.new(head + Vector3.new(0, -0.08, -0.42)), skin)
	-- The dab
	rod(ctx, "Arm", Vector3.new(-0.85, 2.1, 0), head + Vector3.new(-0.1, 0.05, -0.65), 0.38, fur)
	rod(ctx, "Arm", Vector3.new(0.85, 2.1, 0), Vector3.new(1.9, 2.9, -0.2), 0.38, fur)
	ball(ctx, "Fist", 0.45, Vector3.new(1.95, 2.95, -0.2), skin)
	face(ctx, head + Vector3.new(0, 0.05, -0.6), 0.7, { Mouth = "Flat", Brows = "Angry" })
	setHead(ctx, head, 0.55)
end

function Builders.Wolf(ctx: Ctx)
	local fur = ctx.Look.Primary
	egg(ctx, "Body", Vector3.new(1.2, 1.2, 2.1), CFrame.new(0, 1.15, 0.3), fur)
	egg(ctx, "Chest", Vector3.new(0.9, 0.9, 0.6), CFrame.new(0, 1.15, -0.55), tint(fur, 0.6))
	for _, x in { -0.38, 0.38 } do
		for _, z in { -0.35, 1.0 } do
			rod(ctx, "Leg", Vector3.new(x, 1.0, z), Vector3.new(x, 0.1, z), 0.26, fur)
		end
	end
	rod(ctx, "Tail", Vector3.new(0, 1.3, 1.3), Vector3.new(0, 1.0, 2.1), 0.36, fur)
	local head = Vector3.new(0, 2.05, -0.75)
	ball(ctx, "Head", 1.15, head, fur)
	egg(ctx, "Snout", Vector3.new(0.5, 0.42, 0.8), CFrame.new(head + Vector3.new(0, -0.2, -0.6)), tint(fur, 0.5))
	ball(ctx, "Nose", 0.18, head + Vector3.new(0, -0.1, -1.0), INK)
	for _, side in { -1, 1 } do
		wedge(ctx, "Ear", Vector3.new(0.1, 0.55, 0.35), CFrame.new(head + Vector3.new(side * 0.32, 0.65, 0)) * CFrame.Angles(0, math.pi / 2, side * 0.15), fur)
	end
	face(ctx, head + Vector3.new(0, 0.18, -0.52), 0.75, { Mouth = "Flat", Brows = "Angry", R = 0.58 })
	setHead(ctx, head, 0.58)
end

---------------------------------------------------------------------------
function Builders.Screen(ctx: Ctx)
	local look = ctx.Look
	local neck = suitBody(ctx, Color3.fromRGB(40, 42, 52), WHITE, look.Primary)
	local variant = look.Variant
	if variant == "Camera" then
		local head = Vector3.new(0, neck + 0.55, 0)
		block(ctx, "CameraBody", Vector3.new(1.3, 0.95, 1.0), CFrame.new(head), Color3.fromRGB(30, 30, 36), Enum.Material.Metal)
		local lens = drum(ctx, "Lens", head, 0.6, 0.75, Color3.fromRGB(20, 20, 26), Enum.Material.Metal)
		lens.CFrame = CFrame.new(head + Vector3.new(0, 0, -0.75)) * CFrame.Angles(0, math.pi / 2, 0)
		local glass = drum(ctx, "Glass", head, 0.05, 0.55, look.Primary, Enum.Material.Glass)
		glass.CFrame = CFrame.new(head + Vector3.new(0, 0, -1.06)) * CFrame.Angles(0, math.pi / 2, 0)
		ball(ctx, "RecLight", 0.14, head + Vector3.new(0.45, 0.3, -0.51), Color3.fromRGB(255, 40, 40), NEON)
		setHead(ctx, head, 0.55)
	elseif variant == "Speaker" then
		local head = Vector3.new(0, neck + 0.75, 0)
		block(ctx, "SpeakerBox", Vector3.new(1.2, 1.5, 0.9), CFrame.new(head), Color3.fromRGB(28, 28, 34), Enum.Material.Wood)
		for _, y in { -0.35, 0.35 } do
			local cone = drum(ctx, "Cone", head, 0.08, if y < 0 then 0.85 else 0.55, shade(METAL, 0.4), Enum.Material.Metal)
			cone.CFrame = CFrame.new(head + Vector3.new(0, y, -0.46)) * CFrame.Angles(0, math.pi / 2, 0)
			local cap = drum(ctx, "DustCap", head, 0.06, 0.22, look.Primary, NEON)
			cap.CFrame = CFrame.new(head + Vector3.new(0, y, -0.51)) * CFrame.Angles(0, math.pi / 2, 0)
		end
		setHead(ctx, head, 0.7)
	else
		-- TV or computer monitor with a glowing screen
		local head = Vector3.new(0, neck + 0.65, 0)
		local casing = if variant == "TV" then Color3.fromRGB(80, 60, 50) else Color3.fromRGB(210, 210, 200)
		block(ctx, "Monitor", Vector3.new(1.6, 1.25, 0.9), CFrame.new(head), casing, if variant == "TV" then Enum.Material.Wood else SM)
		block(ctx, "Screen", Vector3.new(1.3, 0.95, 0.05), CFrame.new(head + Vector3.new(0, 0.02, -0.46)), Color3.fromRGB(10, 20, 16), Enum.Material.Glass)
		local text = look.Label
		local glow = if variant == "TV" then look.Primary else Color3.fromRGB(60, 255, 120)
		if text then
			digits(ctx, text, CFrame.new(head + Vector3.new(0, 0.02, -0.5)), math.min(0.55, 1.15 / math.max(1, utf8.len(text) or 1) / 0.8), glow)
		else
			face(ctx, head + Vector3.new(0, 0.05, -0.49), 0.9, { Mouth = "Smile", EyeSize = 0.25 })
		end
		if variant == "TV" then
			for _, side in { -1, 1 } do
				rod(ctx, "Antenna", head + Vector3.new(side * 0.2, 0.62, 0), head + Vector3.new(side * 0.6, 1.3, 0), 0.05, METAL, Enum.Material.Metal)
			end
		end
		setHead(ctx, head, 0.7)
	end
end

function Builders.Calculator(ctx: Ctx)
	local casing = ctx.Look.Primary
	legs(ctx, INK, 0.6, 0.4)
	local body = Vector3.new(0, 1.85, 0)
	block(ctx, "Body", Vector3.new(1.5, 2.4, 0.45), CFrame.new(body), casing)
	block(ctx, "Screen", Vector3.new(1.25, 0.5, 0.05), CFrame.new(body + Vector3.new(0, 0.78, -0.24)), Color3.fromRGB(150, 175, 140), Enum.Material.Glass)
	digits(ctx, ctx.Look.Label or "0", CFrame.new(body + Vector3.new(0, 0.78, -0.27)), 0.3, Color3.fromRGB(30, 40, 30))
	for row = 0, 3 do
		for col = 0, 3 do
			local key = if col == 3 then Color3.fromRGB(255, 150, 40) else Color3.fromRGB(70, 70, 80)
			block(ctx, "Key", Vector3.new(0.26, 0.2, 0.08), CFrame.new(body + Vector3.new(-0.48 + col * 0.32, 0.25 - row * 0.3, -0.25)), key)
		end
	end
	arms(ctx, 2.2, 0.75, INK, "Out")
	setHead(ctx, body + Vector3.new(0, 0.9, 0), 0.75)
end

function Builders.SlotMachine(ctx: Ctx)
	local red = Color3.fromRGB(200, 30, 40)
	local body = Vector3.new(0, 1.55, 0)
	block(ctx, "Cabinet", Vector3.new(1.7, 2.3, 1.1), CFrame.new(body), red, Enum.Material.Metal)
	block(ctx, "Trim", Vector3.new(1.78, 0.14, 1.15), CFrame.new(body + Vector3.new(0, 1.1, 0)), GOLD, Enum.Material.Metal)
	block(ctx, "Trim", Vector3.new(1.78, 0.14, 1.15), CFrame.new(body + Vector3.new(0, -0.4, 0)), GOLD, Enum.Material.Metal)
	block(ctx, "ReelWindow", Vector3.new(1.4, 0.6, 0.06), CFrame.new(body + Vector3.new(0, 0.25, -0.55)), WHITE)
	digits(ctx, ctx.Look.Label or "777", CFrame.new(body + Vector3.new(0, 0.25, -0.6)), 0.42, Color3.fromRGB(230, 30, 30))
	rod(ctx, "Lever", body + Vector3.new(0.85, 0.1, 0), body + Vector3.new(1.1, 1.0, 0), 0.1, METAL, Enum.Material.Metal)
	ball(ctx, "LeverKnob", 0.35, body + Vector3.new(1.12, 1.05, 0), red)
	egg(ctx, "Dome", Vector3.new(1.4, 0.7, 1.0), CFrame.new(body + Vector3.new(0, 1.2, 0)), ctx.Look.Primary, NEON)
	face(ctx, body + Vector3.new(0, 0.82, -0.56), 0.9, { Mouth = "Flat", EyeSize = 0.26 })
	for _, side in { -1, 1 } do
		block(ctx, "Foot", Vector3.new(0.4, 0.4, 0.8), CFrame.new(side * 0.55, 0.2, 0), GOLD, Enum.Material.Metal)
	end
	setHead(ctx, body + Vector3.new(0, 1.3, 0), 0.7)
end

function Builders.Eye(ctx: Ctx)
	local center = Vector3.new(0, 1.75, 0)
	ball(ctx, "Eyeball", 2.3, center, WHITE)
	local side = if string.find(string.lower(ctx.Model.Name), "side") then 0.6 else 0
	local iris = drum(ctx, "Iris", center, 0.1, 1.1, ctx.Look.Primary)
	local irisAt = center + Vector3.new(side, 0, -math.sqrt(1.15 ^ 2 - side ^ 2) + 0.02)
	iris.CFrame = CFrame.lookAt(irisAt, irisAt + (irisAt - center)) * CFrame.Angles(0, math.pi / 2, 0)
	local pupil = drum(ctx, "Pupil", center, 0.12, 0.5, INK)
	pupil.CFrame = iris.CFrame * CFrame.new(-0.02, 0, 0)
	for i = 1, 6 do
		local angle = i * 1.05
		local a = center + Vector3.new(math.cos(angle) * 1.0, math.sin(angle) * 0.9, -0.5)
		rod(ctx, "Vein", a, a + Vector3.new(math.cos(angle) * 0.3, math.sin(angle) * 0.3, -0.05), 0.04, Color3.fromRGB(220, 60, 60))
	end
	-- Heavy eyelid
	egg(ctx, "Lid", Vector3.new(2.4, 0.9, 2.3), CFrame.new(center + Vector3.new(0, 0.95, 0.05)), shade(ctx.Look.Primary, 0.2))
	legs(ctx, INK, 0.7, 0.4)
	setHead(ctx, center, 1.15)
end

function Builders.Flame(ctx: Ctx)
	local hot = ctx.Look.Primary
	local layers = {
		{ y = 0.7, d = 1.8, c = Color3.fromRGB(255, 90, 20) },
		{ y = 1.45, d = 1.5, c = Color3.fromRGB(255, 140, 30) },
		{ y = 2.1, d = 1.15, c = Color3.fromRGB(255, 190, 50) },
		{ y = 2.65, d = 0.75, c = Color3.fromRGB(255, 230, 120) },
		{ y = 3.05, d = 0.4, c = Color3.fromRGB(255, 250, 200) },
	}
	for index, layer in layers do
		local wobble = if index % 2 == 0 then 0.1 else -0.1
		ball(ctx, "Flame", layer.d, Vector3.new(wobble, layer.y, 0), layer.c:Lerp(hot, 0.25), NEON)
	end
	for _, side in { -1, 1 } do
		ball(ctx, "Spark", 0.35, Vector3.new(side * 0.95, 1.9, 0.1), Color3.fromRGB(255, 200, 60), NEON)
	end
	local fire = Instance.new("Fire")
	fire.Heat = 4
	fire.Size = 3
	fire.Color = hot
	fire.SecondaryColor = Color3.fromRGB(255, 220, 80)
	fire.Parent = ctx.Model:FindFirstChild("Flame")
	face(ctx, Vector3.new(0, 1.35, -0.74), 1.1, { Mouth = "Open", Brows = "Angry", R = 0.75 })
	setHead(ctx, Vector3.new(0, 2.3, 0), 0.6)
end

function Builders.Orb(ctx: Ctx)
	local color = ctx.Look.Primary
	local center = Vector3.new(0, 1.9, 0)
	ball(ctx, "Planet", 2.2, center, color)
	ball(ctx, "Glow", 2.45, center, tint(color, 0.3), Enum.Material.ForceField).Transparency = 0.3
	local ring = drum(ctx, "Ring", center, 0.06, 3.6, tint(color, 0.5), NEON)
	ring.CFrame = CFrame.new(center) * CFrame.Angles(0.35, 0, 0.25) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Transparency = 0.25
	for i = 1, 5 do
		local angle = i * 1.26
		ball(ctx, "Star", 0.16 + (i % 2) * 0.08, center + Vector3.new(math.cos(angle) * 1.9, math.sin(angle * 1.7) * 0.9, math.sin(angle) * 1.9), WHITE, NEON)
	end
	ball(ctx, "Moon", 0.45, center + Vector3.new(1.45, 0.8, 0.4), Color3.fromRGB(220, 220, 230))
	face(ctx, center + Vector3.new(0, 0.05, -1.1), 1.2, { Mouth = "Smile", R = 1.1, EyeSize = 0.3, Brows = "Up" })
	setHead(ctx, center, 1.1)
end

function Builders.Number(ctx: Ctx)
	local color = ctx.Look.Primary
	legs(ctx, shade(color, 0.4), 0.7, 0.35)
	local body = Vector3.new(0, 1.55, 0)
	egg(ctx, "Body", Vector3.new(1.6, 1.7, 1.25), CFrame.new(body), color)
	face(ctx, body + Vector3.new(0, 0.15, -0.6), 1.15, { Mouth = "Grin", Brows = "Up", R = 0.7, Cheeks = true })
	-- Holding up a glowing sign with the number
	local text = ctx.Look.Label or "?"
	local count = math.max(1, utf8.len(text) or 1)
	local height = math.clamp(2.4 / (count * 0.85), 0.35, 0.8)
	local signWidth = math.max(1.4, count * height * 0.8 + 0.4)
	local signAt = body + Vector3.new(0, 1.6, -0.2)
	block(ctx, "Sign", Vector3.new(signWidth, height + 0.35, 0.12), CFrame.new(signAt), INK)
	block(ctx, "SignFrame", Vector3.new(signWidth + 0.12, height + 0.47, 0.08), CFrame.new(signAt + Vector3.new(0, 0, 0.05)), GOLD, Enum.Material.Metal)
	digits(ctx, text, CFrame.new(signAt + Vector3.new(0, 0, -0.08)), height, tint(color, 0.35))
	for _, side in { -1, 1 } do
		rod(ctx, "Arm", body + Vector3.new(side * 0.75, 0.2, 0), signAt + Vector3.new(side * signWidth * 0.4, -0.3, 0.1), 0.18, color)
	end
	setHead(ctx, body + Vector3.new(0, 0.5, 0), 0.75)
end

function Builders.Ghost(ctx: Ctx)
	local color = ctx.Look.Primary
	local dark = shade(color, 0.75)
	egg(ctx, "Body", Vector3.new(1.0, 3.0, 0.8), CFrame.new(0, 1.9, 0), dark)
	for _, side in { -1, 1 } do
		rod(ctx, "Arm", Vector3.new(side * 0.4, 2.8, 0), Vector3.new(side * 0.9, 1.0, -0.2), 0.12, dark)
		rod(ctx, "Leg", Vector3.new(side * 0.2, 0.7, 0), Vector3.new(side * 0.25, 0.0, 0), 0.14, dark)
	end
	local head = Vector3.new(0, 3.5, 0)
	egg(ctx, "Head", Vector3.new(0.8, 0.95, 0.75), CFrame.new(head), dark)
	for _, side in { -1, 1 } do
		ball(ctx, "Eye", 0.16, head + Vector3.new(side * 0.17, 0.05, -0.37), WHITE, NEON)
	end
	for i = 1, 3 do
		block(ctx, "Glitch", Vector3.new(1.1, 0.05, 0.05), CFrame.new(0, 1.0 + i * 0.7, -0.42), color, NEON)
	end
	setHead(ctx, head, 0.45)
end

local Accessories = Kit.Accessories

---------------------------------------------------------------------------
-- Tier extras (around the finished model)
---------------------------------------------------------------------------

local function tierExtras(ctx: Ctx)
	local style = ctx.Look.Style
	local cf, size = ctx.Model:GetBoundingBox()
	local center = cf.Position
	local top = center.Y + size.Y / 2
	-- Legends are finished showpieces; they only get the glow.
	local legend = ctx.Look.Kind == "Legend"
	if style.Antennae and not legend then
		-- Epic: a few sparkles drifting round the head.
		for i = 1, 4 do
			local angle = i / 4 * math.pi * 2 + 0.4
			local at = ctx.Head + Vector3.new(math.cos(angle) * ctx.HeadR * 1.45, ctx.HeadR * (0.3 + (i % 2) * 0.5), math.sin(angle) * ctx.HeadR * 0.8)
			Kit.star(ctx, "Sparkle", at, ctx.HeadR * 0.32, tint(ctx.Look.Primary, 0.5), NEON)
		end
	end
	if style.Wings and not legend then
		for _, side in { -1, 1 } do
			for k, scale in { 1, 0.7 } do
				local wing = egg(
					ctx,
					"Wing",
					Vector3.new(size.X * 0.55 * scale + 0.8, size.Y * 0.32 * scale + 0.4, 0.08),
					CFrame.new(center + Vector3.new(side * (size.X * 0.32 + 0.5 * scale), size.Y * 0.12 - (k - 1) * 0.35, size.Z / 2 + 0.15)) * CFrame.Angles(0, side * 0.45, side * (0.35 - (k - 1) * 0.5)),
					tint(ctx.Look.Primary, 0.3),
					NEON
				)
				wing.Transparency = 0.25
			end
		end
	end
	if style.Halo and not legend then
		for i = 1, 14 do
			local angle = i / 14 * math.pi * 2
			ball(ctx, "Halo", 0.2, Vector3.new(center.X + math.cos(angle) * 0.6, top + 0.35, center.Z + math.sin(angle) * 0.6), Color3.fromRGB(255, 245, 190), NEON)
		end
	end
	if style.Shell and not legend then
		local shell = ball(ctx, "Shell", math.max(size.X, size.Y, size.Z) * 1.15, center, ctx.Look.Primary, Enum.Material.ForceField)
		shell.Transparency = 0.15
	end
	if style.Glow then
		local light = Instance.new("PointLight")
		light.Color = ctx.Look.Primary
		light.Range = 10
		light.Brightness = 1.4
		light.Shadows = false
		local primary = ctx.Model.PrimaryPart
		if primary then
			light.Parent = primary
		end
	end
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------

-- Turns any model into a harmless decoration.
function BrainrotFigure.makeInert(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
		end
	end
end

-- Puts the pivot at the bounding-box centre, facing -Z.
local function centrePivot(model: Model)
	local primary = model.PrimaryPart
	if not primary then
		return
	end
	local cf = model:GetBoundingBox()
	primary.PivotOffset = primary.CFrame:ToObjectSpace(CFrame.new(cf.Position))
end

local function customModel(item: Brainrot): Model?
	local folder = ReplicatedStorage:FindFirstChild("BrainrotModels")
	local template = folder and folder:FindFirstChild(item.Id)
	if template and template:IsA("Model") then
		local model = template:Clone()
		BrainrotFigure.makeInert(model)
		if not model.PrimaryPart then
			model.PrimaryPart = model:FindFirstChildWhichIsA("BasePart", true)
		end
		return model
	end
	return nil
end

BrainrotFigure.Builders = Builders
BrainrotFigure.Accessories = Accessories

function BrainrotFigure.build(item: Brainrot): Model
	local custom = customModel(item)
	if custom then
		custom.Name = item.Id
		centrePivot(custom)
		return custom
	end

	local look = BrainrotLooks.forItem(item)
	local model = Instance.new("Model")
	model.Name = item.Id
	local ctx: Ctx = { Model = model, Look = look, Head = Vector3.new(0, 2.5, 0), HeadR = 0.7, Hands = {} }

	if look.Kind == "Mascot" then
		Mascots.build(ctx, look.Variant)
	elseif look.Kind == "Legend" then
		Legends.build(ctx, look.Variant)
	else
		local builder = Builders[look.Kind] or Builders.Blob
		builder(ctx)
	end
	for _, accessory in look.Accessories do
		local add = Accessories[accessory]
		if add then
			add(ctx)
		end
	end

	-- A part to pivot on and to carry the glow.
	local cf0, size0 = model:GetBoundingBox()
	local core = Kit.block(ctx, "Core", Vector3.one * 0.2, CFrame.new(cf0.Position), WHITE)
	core.Transparency = 1
	model.PrimaryPart = core

	-- Scale every creature to the same height (wide ones like the plane a
	-- little less, so they don't look huge), then add the tier extras. Only
	-- the extremely rare ones get a bigger Style.Size.
	local target = look.Style.Size
	local measure = math.max(size0.Y, math.max(size0.X, size0.Z) * 0.8)
	if measure > 0 then
		local factor = target / measure
		model:ScaleTo(factor)
		-- Stretched-sphere meshes take their size from the part; keep them 1:1.
		for _, mesh in model:GetDescendants() do
			if mesh:IsA("SpecialMesh") then
				mesh.Scale = Vector3.one
				mesh.Offset = Vector3.zero
			end
		end
		ctx.Head = cf0.Position + (ctx.Head - cf0.Position) * factor
		ctx.HeadR *= factor
	end
	tierExtras(ctx)
	centrePivot(model)
	return model
end

return BrainrotFigure
