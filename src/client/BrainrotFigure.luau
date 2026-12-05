--!strict
--[[
	BrainrotFigure
	Builds a Brainrot's 3D model from its look (Shared/BrainrotLooks): a meme
	creature such as the shark in sneakers, the log with a bat, the toilet
	head or the calculator. It gets a face, its accessories and tier extras
	(antennae, wings, halo, glow, shimmering shell). Every figure is scaled
	to the same height, except the extremely rare ones (1 in a million and
	rarer), which grow up to 6x (FigureStyle.sizeFor).

	The Italian crew follow the original memes: Tralalero's three legs in
	sneakers, Tung Tung's bat, Bombardiro's bomber body, Patapim's huge feet,
	Lirili's clock. Brainrots named after slang become Hybrids: an animal
	head on a fruit or object body, on sneakers, sandals, wheels or a jet.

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

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(24, 18, 30)
local GOLD = Color3.fromHex("FFC83D")
local PINK = Color3.fromRGB(255, 140, 170)
local METAL = Color3.fromRGB(150, 156, 168)
local SHOE = Color3.fromRGB(245, 245, 245)

local SM = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon

-- Build context: the model and where its head is, for faces and hats.
type Ctx = {
	Model: Model,
	Look: Look,
	Head: Vector3,
	HeadR: number,
}

local BrainrotFigure = {}

---------------------------------------------------------------------------
-- Part helpers
---------------------------------------------------------------------------

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local function tint(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

local function inert(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end

local function P(ctx: Ctx, name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or SM
	inert(p)
	p.Parent = ctx.Model
	return p
end

local function block(ctx: Ctx, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return P(ctx, name, Enum.PartType.Block, size, cf, color, material)
end

local function ball(ctx: Ctx, name: string, diameter: number, at: Vector3, color: Color3, material: Enum.Material?): Part
	return P(ctx, name, Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(at), color, material)
end

-- A stretched sphere (any width, height, depth).
local function egg(ctx: Ctx, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = block(ctx, name, size, cf, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- A cylinder from a to b.
local function rod(ctx: Ctx, name: string, a: Vector3, b: Vector3, diameter: number, color: Color3, material: Enum.Material?): Part
	local mid = (a + b) / 2
	local dir = b - a
	local length = math.max(dir.Magnitude, 0.01)
	local up = if math.abs(dir.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt(mid, b, up) * CFrame.Angles(0, math.pi / 2, 0)
	return P(ctx, name, Enum.PartType.Cylinder, Vector3.new(length, diameter, diameter), cf, color, material)
end

-- An upright disc/cylinder centred at `at`.
local function drum(ctx: Ctx, name: string, at: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material?): Part
	return P(
		ctx,
		name,
		Enum.PartType.Cylinder,
		Vector3.new(height, diameter, diameter),
		CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		material
	)
end

local function wedge(ctx: Ctx, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): WedgePart
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or SM
	inert(p)
	p.Parent = ctx.Model
	return p
end

---------------------------------------------------------------------------
-- Faces
---------------------------------------------------------------------------

type FaceOptions = {
	Mouth: string?, -- "Smile" | "Grin" | "Open" | "Flat" | "Teeth" | "Frown" | "None"
	Brows: string?, -- nil | "Up" | "Angry"
	Cheeks: boolean?,
	Look: number?, -- pupils sideways: -1 left .. 1 right
	Eyes: number?, -- 1 or 2
	R: number?, -- radius of the surface, to wrap features round it
	EyeSize: number?,
}

-- `c` is the middle of the face on the front surface; `s` is the face's width.
local function face(ctx: Ctx, c: Vector3, s: number, opts: FaceOptions?)
	local o: FaceOptions = opts or {}
	local radius = o.R
	local function at(x: number, y: number, out: number): Vector3
		local back = if radius then (x * x + y * y) / (2 * radius) else 0
		return c + Vector3.new(x, y, back - out)
	end
	local eyeSize = (o.EyeSize or 0.34) * s
	local look = (o.Look or 0) * eyeSize * 0.22
	local eyeXs: { number } = { -0.24 * s, 0.24 * s }
	if o.Eyes == 1 then
		eyeXs = { 0 }
	end
	for _, x in eyeXs do
		local size = if o.Eyes == 1 then eyeSize * 1.5 else eyeSize
		ball(ctx, "EyeWhite", size, at(x, 0.1 * s, size * 0.1), WHITE)
		ball(ctx, "Pupil", size * 0.52, at(x + look, 0.08 * s, size * 0.42), INK)
		ball(ctx, "Shine", size * 0.18, at(x + look + size * 0.1, 0.08 * s + size * 0.12, size * 0.62), WHITE, NEON)
	end
	if o.Brows then
		for _, side in { -1, 1 } do
			local tilt = if o.Brows == "Angry" then side * 0.35 else -side * 0.25
			block(ctx, "Brow", Vector3.new(0.3 * s, 0.07 * s, 0.07 * s), CFrame.new(at(side * 0.24 * s, 0.34 * s, 0.05 * s)) * CFrame.Angles(0, 0, tilt), INK)
		end
	end
	local my = -0.24 * s
	local mouth = o.Mouth or "Smile"
	if mouth == "Smile" or mouth == "Frown" then
		for i = -2, 2 do
			local x = i * 0.07 * s
			local curve = (i * i) * 0.018 * s
			local y = if mouth == "Smile" then my + curve else my - curve + 0.07 * s
			ball(ctx, "Mouth", 0.075 * s, at(x, y, 0.02 * s), INK)
		end
	elseif mouth == "Grin" or mouth == "Teeth" then
		local width = if mouth == "Teeth" then 0.6 * s else 0.4 * s
		block(ctx, "Mouth", Vector3.new(width, 0.16 * s, 0.05 * s), CFrame.new(at(0, my, 0.01 * s)), INK)
		block(ctx, "Teeth", Vector3.new(width * 0.9, 0.07 * s, 0.03 * s), CFrame.new(at(0, my + 0.03 * s, 0.04 * s)), WHITE)
	elseif mouth == "Open" then
		egg(ctx, "Mouth", Vector3.new(0.2 * s, 0.24 * s, 0.06 * s), CFrame.new(at(0, my, 0.02 * s)), INK)
		egg(ctx, "Tongue", Vector3.new(0.12 * s, 0.07 * s, 0.03 * s), CFrame.new(at(0, my - 0.07 * s, 0.05 * s)), PINK)
	elseif mouth ~= "None" then
		block(ctx, "Mouth", Vector3.new(0.26 * s, 0.05 * s, 0.04 * s), CFrame.new(at(0, my, 0.02 * s)), INK)
	end
	if o.Cheeks then
		for _, side in { -1, 1 } do
			egg(ctx, "Cheek", Vector3.new(0.16 * s, 0.09 * s, 0.03 * s), CFrame.new(at(side * 0.38 * s, -0.12 * s, 0)), PINK)
		end
	end
end

---------------------------------------------------------------------------
-- Glowing segment digits (render everywhere, even in ViewportFrames)
---------------------------------------------------------------------------

local SEGMENTS: { [string]: string } = {
	["0"] = "abcdef", ["1"] = "bc", ["2"] = "abged", ["3"] = "abgcd", ["4"] = "fgbc",
	["5"] = "afgcd", ["6"] = "afgedc", ["7"] = "abc", ["8"] = "abcdefg", ["9"] = "abcdfg",
	["E"] = "adefg", ["-"] = "g", ["="] = "dg",
}

-- Draws `text` centred at `origin` (facing -Z), `height` tall.
local function digits(ctx: Ctx, text: string, origin: CFrame, height: number, color: Color3)
	local chars = {}
	for _, code in utf8.codes(text) do
		table.insert(chars, utf8.char(code))
	end
	local w = height * 0.55
	local t = height * 0.12
	local gap = height * 0.22
	local total = #chars * w + (#chars - 1) * gap
	local x0 = -total / 2 + w / 2
	-- Figures face -Z, so turn the text round to read left to right from the front.
	origin = origin * CFrame.Angles(0, math.pi, 0)
	for index, ch in chars do
		local cx = x0 + (index - 1) * (w + gap)
		local function seg(x: number, y: number, sx: number, sy: number)
			block(ctx, "Digit", Vector3.new(sx, sy, t * 0.6), origin * CFrame.new(cx + x, y, 0), color, NEON)
		end
		local half = height / 2
		if ch == "." then
			seg(0, -half + t / 2, t, t)
		elseif ch == "+" then
			seg(0, 0, w, t)
			seg(0, 0, t, w)
		elseif ch == "?" then
			seg(0, half - t / 2, w, t)
			seg(w / 2 - t / 2, half / 2, t, half)
			seg(0, 0, w * 0.5, t)
			seg(0, -half / 2 + t, t, half / 2)
			seg(0, -half + t / 2, t, t)
		elseif ch == "π" then
			seg(0, half - t / 2, w, t)
			seg(-w * 0.25, -t / 2, t, height - t)
			seg(w * 0.3, -t / 2, t, height - t)
		else
			local on = SEGMENTS[ch] or ""
			local function has(letter: string): boolean
				return string.find(on, letter, 1, true) ~= nil
			end
			if has("a") then
				seg(0, half - t / 2, w, t)
			end
			if has("g") then
				seg(0, 0, w, t)
			end
			if has("d") then
				seg(0, -half + t / 2, w, t)
			end
			if has("f") then
				seg(-w / 2 + t / 2, half / 2, t, half)
			end
			if has("b") then
				seg(w / 2 - t / 2, half / 2, t, half)
			end
			if has("e") then
				seg(-w / 2 + t / 2, -half / 2, t, half)
			end
			if has("c") then
				seg(w / 2 - t / 2, -half / 2, t, half)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Shared bodies
---------------------------------------------------------------------------

local function legs(ctx: Ctx, color: Color3, height: number, spread: number, shoe: Color3?)
	for _, side in { -1, 1 } do
		rod(ctx, "Leg", Vector3.new(side * spread, 0.15, 0), Vector3.new(side * spread, height, 0), 0.28, color)
		egg(ctx, "Shoe", Vector3.new(0.38, 0.24, 0.55), CFrame.new(side * spread, 0.12, -0.08), shoe or shade(color, 0.4))
	end
end

local function arms(ctx: Ctx, shoulderY: number, shoulderX: number, color: Color3, pose: string?)
	for _, side in { -1, 1 } do
		local shoulder = Vector3.new(side * shoulderX, shoulderY, 0)
		local hand = if pose == "Up" then shoulder + Vector3.new(side * 0.35, 0.8, 0)
			elseif pose == "Out" then shoulder + Vector3.new(side * 0.85, 0.1, -0.1)
			else shoulder + Vector3.new(side * 0.25, -0.75, -0.1)
		rod(ctx, "Arm", shoulder, hand, 0.24, color)
		ball(ctx, "Hand", 0.32, hand, color)
	end
end

-- A suited human body; returns the neck height.
local function suitBody(ctx: Ctx, suit: Color3, shirt: Color3?, tie: Color3?): number
	legs(ctx, shade(suit, 0.15), 1.0, 0.28, INK)
	block(ctx, "Torso", Vector3.new(1.2, 1.1, 0.75), CFrame.new(0, 1.5, 0), suit)
	if shirt then
		block(ctx, "Shirt", Vector3.new(0.36, 0.9, 0.05), CFrame.new(0, 1.55, -0.38), shirt)
	end
	if tie then
		block(ctx, "Tie", Vector3.new(0.14, 0.6, 0.05), CFrame.new(0, 1.55, -0.41), tie)
	end
	arms(ctx, 1.85, 0.66, suit)
	return 2.05
end

local function setHead(ctx: Ctx, center: Vector3, radius: number)
	ctx.Head = center
	ctx.HeadR = radius
end

---------------------------------------------------------------------------
-- Creatures. Each builds round (0, 0, 0) with feet at y = 0, facing -Z.
---------------------------------------------------------------------------

local Builders: { [string]: (Ctx) -> () } = {}

function Builders.Noggin(ctx: Ctx)
	local look = ctx.Look
	local outfit = look.Primary
	legs(ctx, shade(outfit, 0.45), 0.95, 0.3, SHOE)
	block(ctx, "Torso", Vector3.new(1.25, 1.05, 0.8), CFrame.new(0, 1.45, 0), outfit)
	block(ctx, "Collar", Vector3.new(0.7, 0.12, 0.6), CFrame.new(0, 1.98, 0), tint(outfit, 0.4))
	arms(ctx, 1.8, 0.7, outfit)
	local head = Vector3.new(0, 2.85, 0)
	ball(ctx, "Head", 1.75, head, look.Skin)
	drum(ctx, "Hair", head + Vector3.new(0, 0.62, 0.08), 0.42, 1.5, shade(look.Skin, 0.7))
	face(ctx, head - Vector3.new(0, 0, 0.86), 1.4, { Mouth = "Smile", Brows = "Up", R = 0.875, Cheeks = true })
	setHead(ctx, head, 0.875)
end

function Builders.Chad(ctx: Ctx)
	local look = ctx.Look
	local outfit = look.Primary
	legs(ctx, shade(outfit, 0.45), 0.95, 0.32, SHOE)
	-- V-shaped torso with pecs
	block(ctx, "Waist", Vector3.new(1.1, 0.6, 0.7), CFrame.new(0, 1.2, 0), outfit)
	block(ctx, "Chest", Vector3.new(1.6, 0.7, 0.82), CFrame.new(0, 1.7, 0), outfit)
	for _, side in { -1, 1 } do
		egg(ctx, "Pec", Vector3.new(0.6, 0.4, 0.2), CFrame.new(side * 0.33, 1.78, -0.4), tint(outfit, 0.15))
		egg(ctx, "Bicep", Vector3.new(0.45, 0.6, 0.45), CFrame.new(side * 1.0, 1.65, 0), look.Skin)
	end
	arms(ctx, 1.95, 0.95, look.Skin)
	local head = Vector3.new(0, 2.95, 0)
	egg(ctx, "Head", Vector3.new(1.35, 1.6, 1.4), CFrame.new(head), look.Skin)
	block(ctx, "Jaw", Vector3.new(1.3, 0.6, 1.2), CFrame.new(head + Vector3.new(0, -0.55, -0.05)), look.Skin)
	block(ctx, "Chin", Vector3.new(0.6, 0.25, 0.4), CFrame.new(head + Vector3.new(0, -0.82, -0.5)), shade(look.Skin, 0.05))
	block(ctx, "Hair", Vector3.new(1.3, 0.35, 1.2), CFrame.new(head + Vector3.new(0, 0.72, 0.1)), shade(look.Skin, 0.75))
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
-- Hybrids: an animal head on a fruit or object body, on sneakers (or
-- wheels, or a jet). Put together from Look.Variant = "Head/Body/Legs".
---------------------------------------------------------------------------

local HYBRID_FUR: { [string]: Color3 } = {
	Cat = Color3.fromRGB(240, 160, 80),
	Dog = Color3.fromRGB(205, 160, 110),
	Frog = Color3.fromRGB(110, 190, 80),
	Duck = Color3.fromRGB(250, 220, 80),
	Monkey = Color3.fromRGB(120, 82, 52),
	Shark = SHARK_BLUE,
	Croc = CROC_GREEN,
	Hippo = Color3.fromRGB(160, 140, 175),
}

-- Each head sits on `hc` (its centre), facing -Z, roughly `r` in radius.
local HybridHeads: { [string]: (Ctx, Vector3, number, Color3) -> () } = {}

function HybridHeads.Cat(ctx: Ctx, hc: Vector3, r: number, fur: Color3)
	ball(ctx, "Head", r * 2, hc, fur)
	egg(ctx, "Muzzle", Vector3.new(r * 0.95, r * 0.55, r * 0.5), CFrame.new(hc + Vector3.new(0, -r * 0.35, -r * 0.8)), WHITE)
	ball(ctx, "Nose", r * 0.22, hc + Vector3.new(0, -r * 0.15, -r * 1.02), PINK)
	for _, side in { -1, 1 } do
		wedge(ctx, "Ear", Vector3.new(r * 0.18, r * 0.75, r * 0.6), CFrame.new(hc + Vector3.new(side * r * 0.6, r * 0.9, 0)) * CFrame.Angles(0, math.pi / 2 * side, side * 0.2), fur)
		wedge(ctx, "EarInner", Vector3.new(r * 0.1, r * 0.5, r * 0.4), CFrame.new(hc + Vector3.new(side * r * 0.6, r * 0.88, -r * 0.08)) * CFrame.Angles(0, math.pi / 2 * side, side * 0.2), PINK)
		for k = -1, 1 do
			block(ctx, "Whisker", Vector3.new(r * 0.7, 0.025, 0.025), CFrame.new(hc + Vector3.new(side * r * 0.62, -r * 0.3 + k * r * 0.1, -r * 0.82)) * CFrame.Angles(0, side * 0.2, k * 0.15 * side), INK)
		end
	end
	face(ctx, hc + Vector3.new(0, r * 0.1, -r), r * 1.5, { Mouth = "Smile", R = r, EyeSize = 0.36 })
end

function HybridHeads.Dog(ctx: Ctx, hc: Vector3, r: number, fur: Color3)
	local cream = Color3.fromRGB(250, 236, 205)
	ball(ctx, "Head", r * 2, hc, fur)
	egg(ctx, "Muzzle", Vector3.new(r * 1.1, r * 0.75, r * 0.9), CFrame.new(hc + Vector3.new(0, -r * 0.4, -r * 0.75)), cream)
	ball(ctx, "Nose", r * 0.3, hc + Vector3.new(0, -r * 0.2, -r * 1.2), INK)
	egg(ctx, "Tongue", Vector3.new(r * 0.3, r * 0.1, r * 0.4), CFrame.new(hc + Vector3.new(0, -r * 0.75, -r * 1.0)) * CFrame.Angles(-0.4, 0, 0), PINK)
	for _, side in { -1, 1 } do
		egg(ctx, "Ear", Vector3.new(r * 0.35, r * 1.1, r * 0.6), CFrame.new(hc + Vector3.new(side * r * 0.95, -r * 0.1, 0.05)) * CFrame.Angles(0, 0, side * 0.25), shade(fur, 0.3))
	end
	face(ctx, hc + Vector3.new(0, r * 0.25, -r), r * 1.5, { Mouth = "Flat", Brows = "Up", R = r, EyeSize = 0.32 })
end

function HybridHeads.Frog(ctx: Ctx, hc: Vector3, r: number, fur: Color3)
	egg(ctx, "Head", Vector3.new(r * 2.3, r * 1.5, r * 1.9), CFrame.new(hc), fur)
	egg(ctx, "Chin", Vector3.new(r * 1.9, r * 0.6, r * 1.4), CFrame.new(hc + Vector3.new(0, -r * 0.45, -r * 0.2)), tint(fur, 0.5))
	for _, side in { -1, 1 } do
		local bump = hc + Vector3.new(side * r * 0.6, r * 0.7, -r * 0.35)
		ball(ctx, "EyeBump", r * 1.0, bump, fur)
		ball(ctx, "EyeWhite", r * 0.75, bump + Vector3.new(0, r * 0.05, -r * 0.2), WHITE)
		ball(ctx, "Pupil", r * 0.4, bump + Vector3.new(0, r * 0.05, -r * 0.5), INK)
		ball(ctx, "Shine", r * 0.12, bump + Vector3.new(side * r * 0.1, r * 0.17, -r * 0.62), WHITE, NEON)
	end
	-- A wide grin across the front.
	for i = -4, 4 do
		local x = i * r * 0.17
		ball(ctx, "Mouth", r * 0.1, hc + Vector3.new(x, -r * 0.2 + (i * i) * r * 0.012, -r * 0.92 + math.abs(i) * r * 0.04), INK)
	end
end

function HybridHeads.Duck(ctx: Ctx, hc: Vector3, r: number, fur: Color3)
	local orange = Color3.fromRGB(255, 150, 40)
	ball(ctx, "Head", r * 2, hc, fur)
	egg(ctx, "Bill", Vector3.new(r * 1.1, r * 0.3, r * 1.0), CFrame.new(hc + Vector3.new(0, -r * 0.25, -r * 1.05)), orange)
	egg(ctx, "LowerBill", Vector3.new(r * 0.9, r * 0.2, r * 0.8), CFrame.new(hc + Vector3.new(0, -r * 0.45, -r * 0.95)), shade(orange, 0.15))
	for k = -1, 1 do
		egg(ctx, "Tuft", Vector3.new(r * 0.12, r * 0.5, r * 0.25), CFrame.new(hc + Vector3.new(k * r * 0.12, r * 1.05, 0)) * CFrame.Angles(0, 0, k * 0.4), fur)
	end
	face(ctx, hc + Vector3.new(0, r * 0.3, -r), r * 1.4, { Mouth = "None", R = r, EyeSize = 0.36, Brows = "Up" })
end

function HybridHeads.Monkey(ctx: Ctx, hc: Vector3, r: number, fur: Color3)
	local skin = Color3.fromRGB(232, 194, 154)
	ball(ctx, "Head", r * 2, hc, fur)
	egg(ctx, "Face", Vector3.new(r * 1.5, r * 1.35, r * 0.6), CFrame.new(hc + Vector3.new(0, -r * 0.1, -r * 0.72)), skin)
	egg(ctx, "Muzzle", Vector3.new(r * 1.0, r * 0.6, r * 0.5), CFrame.new(hc + Vector3.new(0, -r * 0.45, -r * 0.95)), tint(skin, 0.15))
	for _, side in { -1, 1 } do
		egg(ctx, "Ear", Vector3.new(r * 0.25, r * 0.7, r * 0.6), CFrame.new(hc + Vector3.new(side * r * 1.02, 0, 0)), skin)
	end
	face(ctx, hc + Vector3.new(0, r * 0.05, -r * 1.02), r * 1.3, { Mouth = "Grin", Brows = "Up", R = r })
end

function HybridHeads.Shark(ctx: Ctx, hc: Vector3, r: number, fur: Color3)
	egg(ctx, "Head", Vector3.new(r * 1.9, r * 1.8, r * 2.3), CFrame.new(hc), fur)
	egg(ctx, "Snout", Vector3.new(r * 1.4, r * 1.0, r * 1.0), CFrame.new(hc + Vector3.new(0, r * 0.1, -r * 1.05)), fur)
	egg(ctx, "Jaw", Vector3.new(r * 1.5, r * 0.6, r * 1.5), CFrame.new(hc + Vector3.new(0, -r * 0.55, -r * 0.45)), WHITE)
	egg(ctx, "Mouth", Vector3.new(r * 1.2, r * 0.35, r * 0.4), CFrame.new(hc + Vector3.new(0, -r * 0.4, -r * 1.12)), Color3.fromRGB(150, 40, 60))
	for i = -3, 3 do
		wedge(ctx, "Tooth", Vector3.new(r * 0.13, r * 0.2, r * 0.1), CFrame.new(hc + Vector3.new(i * r * 0.15, -r * 0.3, -r * 1.24 + math.abs(i) * r * 0.05)) * CFrame.Angles(math.pi, 0, 0), WHITE)
	end
	wedge(ctx, "Fin", Vector3.new(r * 0.18, r * 1.1, r * 1.1), CFrame.new(hc + Vector3.new(0, r * 1.25, r * 0.3)), fur)
	for _, side in { -1, 1 } do
		sideEye(ctx, hc + Vector3.new(side * r * 0.72, r * 0.35, -r * 0.6), r * 0.5, side)
	end
end

function HybridHeads.Croc(ctx: Ctx, hc: Vector3, r: number, fur: Color3)
	egg(ctx, "Head", Vector3.new(r * 1.8, r * 1.3, r * 1.6), CFrame.new(hc), fur)
	egg(ctx, "Snout", Vector3.new(r * 1.3, r * 0.6, r * 2.4), CFrame.new(hc + Vector3.new(0, -r * 0.2, -r * 1.5)), fur)
	egg(ctx, "Jaw", Vector3.new(r * 1.2, r * 0.4, r * 2.1), CFrame.new(hc + Vector3.new(0, -r * 0.6, -r * 1.3)), Color3.fromRGB(214, 208, 150))
	for _, side in { -1, 1 } do
		for i = 0, 4 do
			wedge(ctx, "Tooth", Vector3.new(r * 0.1, r * 0.22, r * 0.14), CFrame.new(hc + Vector3.new(side * r * 0.52, -r * 0.48, -r * (0.8 + i * 0.4))) * CFrame.Angles(math.pi, 0, 0), WHITE)
		end
		ball(ctx, "EyeBump", r * 0.75, hc + Vector3.new(side * r * 0.45, r * 0.6, -r * 0.2), fur)
		sideEye(ctx, hc + Vector3.new(side * r * 0.48, r * 0.72, -r * 0.42), r * 0.48, side)
		ball(ctx, "Nostril", r * 0.16, hc + Vector3.new(side * r * 0.22, r * 0.1, -r * 2.55), shade(fur, 0.35))
	end
end

function HybridHeads.Hippo(ctx: Ctx, hc: Vector3, r: number, fur: Color3)
	egg(ctx, "Head", Vector3.new(r * 2.0, r * 1.7, r * 1.8), CFrame.new(hc), fur)
	egg(ctx, "Snout", Vector3.new(r * 2.1, r * 1.1, r * 1.2), CFrame.new(hc + Vector3.new(0, -r * 0.45, -r * 0.85)), tint(fur, 0.15))
	for _, side in { -1, 1 } do
		ball(ctx, "Nostril", r * 0.22, hc + Vector3.new(side * r * 0.4, -r * 0.1, -r * 1.42), shade(fur, 0.45))
		ball(ctx, "Ear", r * 0.42, hc + Vector3.new(side * r * 0.72, r * 0.85, 0.1), shade(fur, 0.1))
		wedge(ctx, "Tusk", Vector3.new(r * 0.14, r * 0.3, r * 0.14), CFrame.new(hc + Vector3.new(side * r * 0.55, -r * 0.6, -r * 1.35)), WHITE)
	end
	face(ctx, hc + Vector3.new(0, r * 0.45, -r * 0.82), r * 1.2, { Mouth = "None", R = r, EyeSize = 0.34 })
end

-- Each body is centred on `bc`, `w` wide and HYBRID_BODY_HEIGHT[kind] * w tall.
local HybridBodies: { [string]: (Ctx, Vector3, number, Color3) -> () } = {}
local HYBRID_BODY_HEIGHT: { [string]: number } = {
	Watermelon = 0.95,
	Pineapple = 1.2,
	Strawberry = 1.1,
	Avocado = 1.2,
	Burger = 0.95,
	Can = 1.25,
	Teapot = 0.9,
	Rocket = 1.35,
}

function HybridBodies.Watermelon(ctx: Ctx, bc: Vector3, w: number, _primary: Color3)
	local green = Color3.fromRGB(70, 150, 60)
	egg(ctx, "Melon", Vector3.new(w, w * 0.95, w * 0.92), CFrame.new(bc), green)
	for i = 0, 7 do
		local angle = i / 8 * math.pi
		egg(ctx, "Stripe", Vector3.new(w * 0.14, w * 0.96, w * 0.93), CFrame.new(bc) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, 0.005), shade(green, 0.45))
	end
	-- A bitten-out slice showing the red inside and seeds.
	egg(ctx, "Inside", Vector3.new(w * 0.55, w * 0.5, w * 0.12), CFrame.new(bc + Vector3.new(0, -w * 0.05, -w * 0.42)), Color3.fromRGB(240, 70, 80))
	for k = -1, 1 do
		egg(ctx, "Seed", Vector3.new(w * 0.05, w * 0.08, w * 0.03), CFrame.new(bc + Vector3.new(k * w * 0.12, -w * 0.05 + math.abs(k) * w * 0.06, -w * 0.48)), INK)
	end
end

function HybridBodies.Pineapple(ctx: Ctx, bc: Vector3, w: number, _primary: Color3)
	local gold = Color3.fromRGB(235, 170, 50)
	local h = w * 1.2
	egg(ctx, "Pineapple", Vector3.new(w * 0.95, h, w * 0.9), CFrame.new(bc), gold)
	for row = 0, 4 do
		for col = 0, 7 do
			local angle = col / 8 * math.pi * 2 + row * 0.4
			local y = (row - 2) * h * 0.18
			local radius = w * 0.47 * math.sqrt(math.max(0.1, 1 - (y / (h / 2)) ^ 2))
			ball(ctx, "Scale", w * 0.12, bc + Vector3.new(math.cos(angle) * radius, y, math.sin(angle) * radius * 0.95), shade(gold, 0.3))
		end
	end
	for i = 0, 6 do
		local angle = i / 7 * math.pi * 2
		local at = bc + Vector3.new(math.cos(angle) * w * 0.28, h * 0.48, math.sin(angle) * w * 0.28)
		wedge(ctx, "Leaf", Vector3.new(w * 0.06, w * 0.45, w * 0.25), CFrame.lookAt(at, at + Vector3.new(math.cos(angle), 0, math.sin(angle))) * CFrame.Angles(0.5, 0, 0), Color3.fromRGB(70, 150, 60))
	end
end

function HybridBodies.Strawberry(ctx: Ctx, bc: Vector3, w: number, _primary: Color3)
	local red = Color3.fromRGB(225, 40, 60)
	local h = w * 1.1
	egg(ctx, "Berry", Vector3.new(w, h * 0.75, w * 0.95), CFrame.new(bc + Vector3.new(0, h * 0.12, 0)), red)
	egg(ctx, "BerryTip", Vector3.new(w * 0.7, h * 0.65, w * 0.65), CFrame.new(bc + Vector3.new(0, -h * 0.18, 0)), red)
	for i = 0, 17 do
		local angle = i * 2.4
		local y = ((i % 6) - 2.5) * h * 0.11
		local radius = w * (0.5 - math.max(0, -y) * 0.35)
		ball(ctx, "Seed", w * 0.06, bc + Vector3.new(math.cos(angle) * radius, y + h * 0.05, math.sin(angle) * radius), Color3.fromRGB(255, 230, 120))
	end
	for i = 0, 5 do
		local angle = i / 6 * math.pi * 2
		local at = bc + Vector3.new(math.cos(angle) * w * 0.3, h * 0.46, math.sin(angle) * w * 0.3)
		egg(ctx, "Leaf", Vector3.new(w * 0.22, w * 0.05, w * 0.45), CFrame.lookAt(at, at + Vector3.new(math.cos(angle), -0.4, math.sin(angle))), Color3.fromRGB(70, 160, 60))
	end
end

function HybridBodies.Avocado(ctx: Ctx, bc: Vector3, w: number, _primary: Color3)
	local h = w * 1.2
	egg(ctx, "Skin", Vector3.new(w, h, w * 0.85), CFrame.new(bc), Color3.fromRGB(60, 90, 40))
	egg(ctx, "Flesh", Vector3.new(w * 0.85, h * 0.88, w * 0.3), CFrame.new(bc + Vector3.new(0, -h * 0.02, -w * 0.3)), Color3.fromRGB(200, 225, 120))
	ball(ctx, "Pit", w * 0.42, bc + Vector3.new(0, -h * 0.12, -w * 0.4), Color3.fromRGB(130, 80, 45))
end

function HybridBodies.Burger(ctx: Ctx, bc: Vector3, w: number, _primary: Color3)
	local bun = Color3.fromRGB(225, 160, 80)
	local h = w * 0.95
	local base = bc - Vector3.new(0, h / 2, 0)
	drum(ctx, "BottomBun", base + Vector3.new(0, h * 0.1, 0), h * 0.2, w, bun)
	drum(ctx, "Patty", base + Vector3.new(0, h * 0.29, 0), h * 0.18, w * 1.04, Color3.fromRGB(100, 55, 35))
	block(ctx, "Cheese", Vector3.new(w * 0.82, h * 0.05, w * 0.82), CFrame.new(base + Vector3.new(0, h * 0.4, 0)) * CFrame.Angles(0, math.pi / 4, 0), Color3.fromRGB(255, 200, 40))
	drum(ctx, "Lettuce", base + Vector3.new(0, h * 0.45, 0), h * 0.06, w * 1.1, Color3.fromRGB(110, 190, 60))
	drum(ctx, "Tomato", base + Vector3.new(0, h * 0.5, 0), h * 0.06, w * 0.9, Color3.fromRGB(220, 50, 40))
	egg(ctx, "TopBun", Vector3.new(w, h * 0.6, w), CFrame.new(base + Vector3.new(0, h * 0.62, 0)), bun)
	for i = 0, 6 do
		local angle = i * 2.1
		egg(ctx, "Sesame", Vector3.new(w * 0.05, w * 0.03, w * 0.08), CFrame.new(base + Vector3.new(math.cos(angle) * w * 0.3, h * 0.85, math.sin(angle) * w * 0.3)) * CFrame.Angles(0, angle, 0), Color3.fromRGB(255, 245, 210))
	end
end

function HybridBodies.Can(ctx: Ctx, bc: Vector3, w: number, primary: Color3)
	local h = w * 1.25
	local silver = Color3.fromRGB(200, 205, 212)
	drum(ctx, "Can", bc, h * 0.9, w * 0.85, primary, Enum.Material.Metal)
	drum(ctx, "Label", bc + Vector3.new(0, -h * 0.05, 0), h * 0.3, w * 0.86, WHITE)
	drum(ctx, "LabelStripe", bc + Vector3.new(0, -h * 0.05, 0), h * 0.1, w * 0.87, shade(primary, 0.3))
	drum(ctx, "Top", bc + Vector3.new(0, h * 0.47, 0), h * 0.05, w * 0.78, silver, Enum.Material.Metal)
	drum(ctx, "Bottom", bc - Vector3.new(0, h * 0.47, 0), h * 0.05, w * 0.78, silver, Enum.Material.Metal)
	block(ctx, "Tab", Vector3.new(w * 0.15, w * 0.03, w * 0.25), CFrame.new(bc + Vector3.new(w * 0.2, h * 0.5, 0)), silver, Enum.Material.Metal)
end

function HybridBodies.Teapot(ctx: Ctx, bc: Vector3, w: number, primary: Color3)
	local china = tint(primary, 0.55)
	local h = w * 0.9
	egg(ctx, "Pot", Vector3.new(w, h, w * 0.95), CFrame.new(bc), china)
	drum(ctx, "Band", bc + Vector3.new(0, h * 0.05, 0), h * 0.1, w * 0.98, shade(primary, 0.1))
	drum(ctx, "Foot", bc - Vector3.new(0, h * 0.45, 0), h * 0.1, w * 0.6, china)
	local spoutBase = bc + Vector3.new(w * 0.42, -h * 0.1, 0)
	rod(ctx, "Spout", spoutBase, spoutBase + Vector3.new(w * 0.4, h * 0.45, 0), w * 0.16, china)
	local handle = bc + Vector3.new(-w * 0.55, 0, 0)
	drum(ctx, "Handle", handle, w * 0.1, h * 0.6, china).CFrame = CFrame.new(handle) * CFrame.Angles(0, math.pi / 2, 0)
end

function HybridBodies.Rocket(ctx: Ctx, bc: Vector3, w: number, primary: Color3)
	local h = w * 1.35
	drum(ctx, "Rocket", bc, h, w * 0.8, Color3.fromRGB(240, 240, 245), Enum.Material.Metal)
	drum(ctx, "Stripe", bc + Vector3.new(0, h * 0.3, 0), h * 0.12, w * 0.82, primary)
	drum(ctx, "Stripe", bc - Vector3.new(0, h * 0.3, 0), h * 0.12, w * 0.82, primary)
	local window = bc + Vector3.new(0, h * 0.02, -w * 0.38)
	drum(ctx, "WindowRim", window, 0.06, w * 0.38, GOLD).CFrame = CFrame.new(window) * CFrame.Angles(0, math.pi / 2, 0)
	ball(ctx, "Window", w * 0.3, window, Color3.fromRGB(120, 200, 255), Enum.Material.Glass)
	for i = 0, 2 do
		local angle = i / 3 * math.pi * 2 + math.pi / 2
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local at = bc + dir * w * 0.45 - Vector3.new(0, h * 0.3, 0)
		wedge(ctx, "Fin", Vector3.new(w * 0.06, h * 0.4, w * 0.4), CFrame.lookAt(at, at - dir) * CFrame.new(0, 0, -w * 0.1), primary)
	end
end

-- Legs: return how high the body's bottom sits.
local function hybridLegs(ctx: Ctx, kind: string, fur: Color3, primary: Color3, bodyWidth: number): number
	if kind == "Wheels" then
		local axleY = 0.38
		rod(ctx, "Axle", Vector3.new(-bodyWidth * 0.45, axleY, 0), Vector3.new(bodyWidth * 0.45, axleY, 0), 0.12, METAL, Enum.Material.Metal)
		for _, side in { -1, 1 } do
			local hub = Vector3.new(side * bodyWidth * 0.45, axleY, 0)
			P(ctx, "Tyre", Enum.PartType.Cylinder, Vector3.new(0.28, 0.76, 0.76), CFrame.new(hub), INK)
			P(ctx, "Hub", Enum.PartType.Cylinder, Vector3.new(0.3, 0.36, 0.36), CFrame.new(hub), primary, Enum.Material.Metal)
		end
		return 0.5
	elseif kind == "Hover" then
		drum(ctx, "Nozzle", Vector3.new(0, 0.72, 0), 0.25, 0.5, METAL, Enum.Material.Metal)
		egg(ctx, "Jet", Vector3.new(0.4, 0.6, 0.4), CFrame.new(0, 0.32, 0), Color3.fromRGB(255, 160, 40), NEON).Transparency = 0.15
		egg(ctx, "JetCore", Vector3.new(0.22, 0.4, 0.22), CFrame.new(0, 0.42, 0), Color3.fromRGB(255, 240, 150), NEON)
		return 0.8
	elseif kind == "Tripod" then
		for _, foot in { Vector3.new(-0.38, 0, -0.25), Vector3.new(0.38, 0, -0.25), Vector3.new(0, 0, 0.4) } do
			rod(ctx, "Leg", foot + Vector3.new(0, 0.95, 0), foot + Vector3.new(0, 0.3, 0), 0.22, fur)
			sneaker(ctx, foot, primary, 0.8)
		end
		return 0.85
	elseif kind == "Sandals" then
		for _, side in { -1, 1 } do
			local foot = Vector3.new(side * 0.32, 0, -0.05)
			egg(ctx, "Leg", Vector3.new(0.38, 0.85, 0.38), CFrame.new(foot + Vector3.new(0, 0.52, 0)), fur)
			egg(ctx, "Foot", Vector3.new(0.4, 0.2, 0.6), CFrame.new(foot + Vector3.new(0, 0.14, -0.1)), fur)
			block(ctx, "FlipFlop", Vector3.new(0.46, 0.06, 0.72), CFrame.new(foot + Vector3.new(0, 0.03, -0.1)), primary)
			block(ctx, "Strap", Vector3.new(0.44, 0.06, 0.08), CFrame.new(foot + Vector3.new(0, 0.22, -0.2)) * CFrame.Angles(0.2, 0, 0), shade(primary, 0.3))
		end
		return 0.85
	end
	for _, side in { -1, 1 } do
		local foot = Vector3.new(side * 0.32, 0, -0.05)
		rod(ctx, "Leg", foot + Vector3.new(0, 0.95, 0.05), foot + Vector3.new(0, 0.3, 0.05), 0.24, fur)
		sneaker(ctx, foot, primary, 0.85)
	end
	return 0.85
end

function Builders.Hybrid(ctx: Ctx)
	local look = ctx.Look
	local headKind, bodyKind, legKind = BrainrotLooks.hybridParts(look.Variant)
	local fur = (HYBRID_FUR[headKind] or WHITE):Lerp(look.Primary, 0.25)
	local width = 1.45
	local bottom = hybridLegs(ctx, legKind, fur, look.Primary, width)
	local buildBody = HybridBodies[bodyKind] or HybridBodies.Watermelon
	local height = width * (HYBRID_BODY_HEIGHT[bodyKind] or 1)
	buildBody(ctx, Vector3.new(0, bottom + height / 2, 0), width, look.Primary)
	local top = bottom + height
	-- Little arms out of the sides.
	for _, side in { -1, 1 } do
		local shoulder = Vector3.new(side * width * 0.45, bottom + height * 0.55, 0)
		local hand = shoulder + Vector3.new(side * 0.45, -0.35, -0.2)
		rod(ctx, "Arm", shoulder, hand, 0.18, fur)
		ball(ctx, "Hand", 0.28, hand, fur)
	end
	local r = 0.62
	local hc = Vector3.new(0, top + r * 0.75, -0.05)
	local buildHead = HybridHeads[headKind] or HybridHeads.Cat
	buildHead(ctx, hc, r, fur)
	setHead(ctx, hc, r)
end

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

---------------------------------------------------------------------------
-- Accessories (placed on ctx.Head)
---------------------------------------------------------------------------

local Accessories: { [string]: (Ctx) -> () } = {}

function Accessories.Sunglasses(ctx: Ctx)
	local h, r = ctx.Head, ctx.HeadR
	local y = h.Y + r * 0.15
	local z = h.Z - r * 0.98
	for _, side in { -1, 1 } do
		block(ctx, "Lens", Vector3.new(r * 0.55, r * 0.3, 0.05), CFrame.new(h.X + side * r * 0.33, y, z - 0.03), INK, Enum.Material.Glass)
	end
	block(ctx, "Bridge", Vector3.new(r * 1.4, 0.05, 0.05), CFrame.new(h.X, y + r * 0.1, z - 0.03), INK)
end

function Accessories.Crown(ctx: Ctx)
	local top = ctx.Head + Vector3.new(0, ctx.HeadR * 0.95, 0)
	local r = ctx.HeadR
	drum(ctx, "CrownBand", top, 0.22, r * 1.1, GOLD, Enum.Material.Metal)
	for i = 1, 5 do
		local angle = (i - 1) / 5 * math.pi * 2
		local at = top + Vector3.new(math.cos(angle) * r * 0.45, 0.25, math.sin(angle) * r * 0.45)
		wedge(ctx, "CrownSpike", Vector3.new(0.08, 0.3, 0.2), CFrame.new(at) * CFrame.Angles(0, -angle, 0), GOLD, Enum.Material.Metal)
		ball(ctx, "Gem", 0.1, at + Vector3.new(0, 0.18, 0), Color3.fromRGB(255, 60, 90), NEON)
	end
end

function Accessories.ChefHat(ctx: Ctx)
	local top = ctx.Head + Vector3.new(0, ctx.HeadR * 0.9, 0)
	drum(ctx, "HatBand", top + Vector3.new(0, 0.15, 0), 0.3, ctx.HeadR * 1.3, WHITE, Enum.Material.Fabric)
	ball(ctx, "HatPuff", ctx.HeadR * 1.5, top + Vector3.new(0, 0.6, 0), WHITE, Enum.Material.Fabric)
end

function Accessories.Headset(ctx: Ctx)
	local h, r = ctx.Head, ctx.HeadR
	rod(ctx, "Band", h + Vector3.new(-r * 1.02, 0.1, 0), h + Vector3.new(0, r * 1.05, 0), 0.08, INK)
	rod(ctx, "Band", h + Vector3.new(0, r * 1.05, 0), h + Vector3.new(r * 1.02, 0.1, 0), 0.08, INK)
	for _, side in { -1, 1 } do
		local cup0 = drum(ctx, "EarCup", h, 0.18, r * 0.6, INK)
		cup0.CFrame = CFrame.new(h + Vector3.new(side * r * 1.02, 0, 0))
		ball(ctx, "Light", 0.12, h + Vector3.new(side * (r * 1.02 + 0.1), 0, 0), ctx.Look.Primary, NEON)
	end
	rod(ctx, "MicArm", h + Vector3.new(-r * 1.02, -0.05, 0), h + Vector3.new(-r * 0.4, -r * 0.55, -r * 0.9), 0.05, INK)
	ball(ctx, "MicTip", 0.14, h + Vector3.new(-r * 0.4, -r * 0.55, -r * 0.9), INK)
end

function Accessories.Horns(ctx: Ctx)
	local h, r = ctx.Head, ctx.HeadR
	for _, side in { -1, 1 } do
		local base = h + Vector3.new(side * r * 0.5, r * 0.8, 0)
		rod(ctx, "Horn", base, base + Vector3.new(side * 0.2, 0.35, 0), 0.2, Color3.fromRGB(170, 20, 30))
		rod(ctx, "Horn", base + Vector3.new(side * 0.2, 0.35, 0), base + Vector3.new(side * 0.15, 0.6, 0), 0.1, Color3.fromRGB(120, 10, 20))
	end
end

function Accessories.Chain(ctx: Ctx)
	local h, r = ctx.Head, ctx.HeadR
	local neck = h - Vector3.new(0, r * 1.15, 0)
	for i = 0, 8 do
		local angle = math.pi * (0.15 + i * 0.0875)
		ball(ctx, "ChainLink", 0.14, neck + Vector3.new(math.cos(angle) * r * 0.75, -math.sin(angle) * r * 0.4, -r * 0.55), GOLD, Enum.Material.Metal)
	end
	ball(ctx, "Pendant", 0.32, neck + Vector3.new(0, -r * 0.5, -r * 0.6), GOLD, NEON)
end

function Accessories.Cap(ctx: Ctx)
	local top = ctx.Head + Vector3.new(0, ctx.HeadR * 0.7, 0)
	local r = ctx.HeadR
	egg(ctx, "CapDome", Vector3.new(r * 2.05, r * 0.9, r * 2.05), CFrame.new(top), ctx.Look.Primary, Enum.Material.Fabric)
	block(ctx, "CapBrim", Vector3.new(r * 1.4, 0.06, r * 0.8), CFrame.new(top + Vector3.new(0, -r * 0.12, -r * 1.1)), shade(ctx.Look.Primary, 0.3))
end

function Accessories.TopHat(ctx: Ctx)
	local top = ctx.Head + Vector3.new(0, ctx.HeadR * 0.9, 0)
	drum(ctx, "HatBrim", top, 0.08, ctx.HeadR * 1.7, INK)
	drum(ctx, "HatTop", top + Vector3.new(0, 0.45, 0), 0.85, ctx.HeadR * 1.05, INK)
	drum(ctx, "HatBand", top + Vector3.new(0, 0.15, 0), 0.14, ctx.HeadR * 1.08, Color3.fromRGB(180, 30, 40))
end

function Accessories.Mic(ctx: Ctx)
	local hand = ctx.Head + Vector3.new(ctx.HeadR * 1.3, -ctx.HeadR * 0.9, -ctx.HeadR * 0.6)
	rod(ctx, "MicHandle", hand, hand + Vector3.new(-0.15, 0.45, -0.1), 0.12, INK)
	ball(ctx, "MicHead", 0.3, hand + Vector3.new(-0.18, 0.55, -0.12), METAL, Enum.Material.Metal)
end

function Accessories.Money(ctx: Ctx)
	local h = ctx.Head
	for i = 1, 4 do
		local angle = i * 1.6
		local coin = drum(ctx, "Coin", h, 0.06, 0.42, GOLD, Enum.Material.Metal)
		coin.CFrame = CFrame.new(h + Vector3.new(math.cos(angle) * 1.4, -0.4 + i * 0.25, math.sin(angle) * 1.4)) * CFrame.Angles(0, angle, 0)
	end
end

---------------------------------------------------------------------------
-- Tier extras (around the finished model)
---------------------------------------------------------------------------

local function tierExtras(ctx: Ctx)
	local style = ctx.Look.Style
	local cf, size = ctx.Model:GetBoundingBox()
	local center = cf.Position
	local top = center.Y + size.Y / 2
	if style.Antennae then
		for _, side in { -1, 1 } do
			local base = ctx.Head + Vector3.new(side * ctx.HeadR * 0.4, ctx.HeadR * 0.85, 0)
			local tip = base + Vector3.new(side * 0.25, 0.6, 0)
			rod(ctx, "Antenna", base, tip, 0.06, shade(ctx.Look.Primary, 0.3))
			ball(ctx, "AntennaTip", 0.2, tip, ctx.Look.Primary, NEON)
		end
	end
	if style.Wings then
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
	if style.Halo then
		for i = 1, 14 do
			local angle = i / 14 * math.pi * 2
			ball(ctx, "Halo", 0.2, Vector3.new(center.X + math.cos(angle) * 0.6, top + 0.35, center.Z + math.sin(angle) * 0.6), Color3.fromRGB(255, 245, 190), NEON)
		end
	end
	if style.Shell then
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
	local ctx: Ctx = { Model = model, Look = look, Head = Vector3.new(0, 2.5, 0), HeadR = 0.7 }

	local builder = Builders[look.Kind] or Builders.Noggin
	builder(ctx)
	for _, accessory in look.Accessories do
		local add = Accessories[accessory]
		if add then
			add(ctx)
		end
	end

	-- A part to pivot on and to carry the glow.
	local cf0, size0 = model:GetBoundingBox()
	local core = block(ctx, "Core", Vector3.one * 0.2, CFrame.new(cf0.Position), WHITE)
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
