--!strict
--[[
	Kit: the building blocks every Brainrot model is made from, so they all
	share one smooth, rounded style: soft shapes (balls, stretched spheres,
	capsules, rounded boxes), big glossy eyes, chunky round limbs, and a set
	of props (signs, phones, food, hats...) that tie a figure to its name.

	Every model faces -Z and stands with its feet at y = 0.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BrainrotLooks = require(Shared:WaitForChild("BrainrotLooks"))

type Look = BrainrotLooks.Look

export type Ctx = {
	Model: Model,
	Look: Look,
	Head: Vector3,
	HeadR: number,
	Hands: { Vector3 }, -- [1] = left (-X), [2] = right (+X), when the figure has hands
}

local Kit = {}

Kit.WHITE = Color3.new(1, 1, 1)
Kit.INK = Color3.fromRGB(24, 18, 30)
Kit.GOLD = Color3.fromHex("FFC83D")
Kit.PINK = Color3.fromRGB(255, 140, 170)
Kit.RED = Color3.fromRGB(235, 50, 60)
Kit.METAL = Color3.fromRGB(150, 156, 168)
Kit.SHOE = Color3.fromRGB(245, 245, 245)
Kit.SM = Enum.Material.SmoothPlastic
Kit.NEON = Enum.Material.Neon

local WHITE, INK, PINK, SM, NEON = Kit.WHITE, Kit.INK, Kit.PINK, Kit.SM, Kit.NEON

function Kit.shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

function Kit.tint(color: Color3, amount: number): Color3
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

---------------------------------------------------------------------------
-- Shapes
---------------------------------------------------------------------------

function Kit.P(ctx: Ctx, name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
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
local P = Kit.P

function Kit.block(ctx: Ctx, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return P(ctx, name, Enum.PartType.Block, size, cf, color, material)
end
local block = Kit.block

function Kit.ball(ctx: Ctx, name: string, diameter: number, at: Vector3, color: Color3, material: Enum.Material?): Part
	return P(ctx, name, Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(at), color, material)
end
local ball = Kit.ball

-- A stretched sphere (any width, height, depth).
function Kit.egg(ctx: Ctx, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = block(ctx, name, size, cf, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end
local egg = Kit.egg

-- A cylinder from a to b.
function Kit.rod(ctx: Ctx, name: string, a: Vector3, b: Vector3, diameter: number, color: Color3, material: Enum.Material?): Part
	local mid = (a + b) / 2
	local dir = b - a
	local length = math.max(dir.Magnitude, 0.01)
	local up = if math.abs(dir.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt(mid, b, up) * CFrame.Angles(0, math.pi / 2, 0)
	return P(ctx, name, Enum.PartType.Cylinder, Vector3.new(length, diameter, diameter), cf, color, material)
end
local rod = Kit.rod

-- A rod with round ends: smooth limbs, handles, horns.
function Kit.capsule(ctx: Ctx, name: string, a: Vector3, b: Vector3, diameter: number, color: Color3, material: Enum.Material?): Part
	local main = rod(ctx, name, a, b, diameter, color, material)
	ball(ctx, name, diameter, a, color, material)
	ball(ctx, name, diameter, b, color, material)
	return main
end
local capsule = Kit.capsule

-- An upright disc/cylinder centred at `at`.
function Kit.drum(ctx: Ctx, name: string, at: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material?): Part
	return P(ctx, name, Enum.PartType.Cylinder, Vector3.new(height, diameter, diameter), CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2), color, material)
end
local drum = Kit.drum

-- A disc facing the viewer (-Z), e.g. a coin, a lens, a button.
function Kit.disc(ctx: Ctx, name: string, at: Vector3, thickness: number, diameter: number, color: Color3, material: Enum.Material?): Part
	return P(ctx, name, Enum.PartType.Cylinder, Vector3.new(thickness, diameter, diameter), CFrame.new(at) * CFrame.Angles(0, math.pi / 2, 0), color, material)
end
local disc = Kit.disc

function Kit.wedge(ctx: Ctx, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): WedgePart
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

-- A box with rounded corners (rounded as seen from the front). `radius`
-- defaults to a quarter of the smaller side.
function Kit.rbox(ctx: Ctx, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, radius: number?): Part
	local r = math.min(radius or math.min(size.X, size.Y) * 0.25, size.X / 2 - 0.001, size.Y / 2 - 0.001)
	local core = block(ctx, name, Vector3.new(size.X - 2 * r, size.Y, size.Z), cf, color, material)
	block(ctx, name, Vector3.new(size.X, size.Y - 2 * r, size.Z), cf, color, material)
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			P(ctx, name, Enum.PartType.Cylinder, Vector3.new(size.Z, 2 * r, 2 * r), cf * CFrame.new(sx * (size.X / 2 - r), sy * (size.Y / 2 - r), 0) * CFrame.Angles(0, math.pi / 2, 0), color, material)
		end
	end
	return core
end
local rbox = Kit.rbox

-- A ring of beads (a halo, a hoop, a collar), lying flat unless tilted.
function Kit.ring(ctx: Ctx, name: string, center: Vector3, radius: number, bead: number, color: Color3, material: Enum.Material?, tilt: CFrame?, count: number?)
	local n = count or math.max(10, math.floor(radius * 14))
	local turn = tilt or CFrame.identity
	for i = 1, n do
		local angle = i / n * math.pi * 2
		local offset = turn:VectorToWorldSpace(Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
		ball(ctx, name, bead, center + offset, color, material)
	end
end
local ring = Kit.ring

-- A five-point star facing the viewer.
function Kit.star(ctx: Ctx, name: string, at: Vector3, size: number, color: Color3, material: Enum.Material?)
	ball(ctx, name, size * 0.45, at, color, material)
	for i = 0, 4 do
		local angle = math.pi / 2 + i * math.pi * 2 / 5
		local tip = at + Vector3.new(math.cos(angle), math.sin(angle), 0) * size * 0.5
		rod(ctx, name, at, tip, size * 0.2, color, material)
		ball(ctx, name, size * 0.14, tip, color, material)
	end
end
local star = Kit.star

---------------------------------------------------------------------------
-- Faces: big glossy eyes, soft brows, round mouths
---------------------------------------------------------------------------

export type FaceOptions = {
	Mouth: string?, -- "Smile" | "Grin" | "Open" | "Flat" | "Teeth" | "Frown" | "Smirk" | "Wide" | "Zip" | "None"
	Brows: string?, -- nil | "Up" | "Angry" | "Sad" | "Raised"
	Cheeks: boolean?,
	Look: number?, -- pupils sideways: -1 left .. 1 right
	Eyes: number?, -- 1, 2 or 3
	EyeStyle: string?, -- nil | "Heart" | "Spiral" | "Star" | "Sleepy" | "Glow" | "Dot"
	EyeColor: Color3?,
	R: number?, -- radius of the surface, to wrap features round it
	EyeSize: number?,
}

-- `c` is the middle of the face on the front surface; `s` is the face's width.
function Kit.face(ctx: Ctx, c: Vector3, s: number, opts: FaceOptions?)
	local o: FaceOptions = opts or {}
	local radius = o.R
	local function at(x: number, y: number, out: number): Vector3
		local back = if radius then (x * x + y * y) / (2 * radius) else 0
		return c + Vector3.new(x, y, back - out)
	end
	local eyeSize = (o.EyeSize or 0.38) * s
	local look = (o.Look or 0) * eyeSize * 0.22
	local eyeXs: { number } = { -0.25 * s, 0.25 * s }
	if o.Eyes == 1 then
		eyeXs = { 0 }
	elseif o.Eyes == 3 then
		eyeXs = { -0.3 * s, 0, 0.3 * s }
	end
	local style = o.EyeStyle
	for index, x in eyeXs do
		local size = if o.Eyes == 1 then eyeSize * 1.5 elseif o.Eyes == 3 then eyeSize * 0.8 else eyeSize
		local y = if o.Eyes == 3 and index == 2 then 0.32 * s else 0.1 * s
		if style == "Heart" then
			for _, side in { -1, 1 } do
				ball(ctx, "HeartEye", size * 0.55, at(x + side * size * 0.17, y + size * 0.08, size * 0.15), Kit.RED, NEON)
			end
			egg(ctx, "HeartEye", Vector3.new(size * 0.5, size * 0.5, size * 0.3), CFrame.new(at(x, y - size * 0.18, size * 0.15)) * CFrame.Angles(0, 0, math.pi / 4), Kit.RED, NEON)
		elseif style == "Sleepy" then
			egg(ctx, "EyeWhite", Vector3.new(size, size * 0.5, size * 0.3), CFrame.new(at(x, y - size * 0.1, size * 0.08)), WHITE)
			egg(ctx, "Lid", Vector3.new(size * 1.05, size * 0.3, size * 0.32), CFrame.new(at(x, y + size * 0.05, size * 0.12)), INK)
			ball(ctx, "Pupil", size * 0.35, at(x, y - size * 0.15, size * 0.25), INK)
		elseif style == "Glow" then
			egg(ctx, "GlowEye", Vector3.new(size * 0.9, size * 0.55, size * 0.3), CFrame.new(at(x, y, size * 0.1)), o.EyeColor or Color3.fromRGB(120, 255, 255), NEON)
		elseif style == "Dot" then
			ball(ctx, "Pupil", size * 0.45, at(x, y, size * 0.1), INK)
		else
			ball(ctx, "EyeWhite", size, at(x, y, size * 0.1), WHITE)
			local pupilColor = o.EyeColor or INK
			if style == "Star" then
				star(ctx, "StarEye", at(x + look, y, size * 0.45), size * 0.7, Kit.GOLD, NEON)
			elseif style == "Spiral" then
				ring(ctx, "Spiral", at(x, y, size * 0.48), size * 0.3, size * 0.1, INK, nil, CFrame.Angles(math.pi / 2, 0, 0), 9)
				ball(ctx, "Pupil", size * 0.16, at(x, y, size * 0.5), INK)
			else
				ball(ctx, "Pupil", size * 0.58, at(x + look, y - 0.02 * s, size * 0.4), pupilColor)
				ball(ctx, "Shine", size * 0.2, at(x + look + size * 0.12, y + size * 0.12, size * 0.66), WHITE, NEON)
				ball(ctx, "Shine", size * 0.09, at(x + look - size * 0.1, y - size * 0.1, size * 0.66), WHITE, NEON)
			end
		end
	end
	if o.Brows then
		for _, side in { -1, 1 } do
			local tilt = if o.Brows == "Angry" then side * 0.4 elseif o.Brows == "Sad" then -side * 0.4 else -side * 0.15
			local lift = if o.Brows == "Raised" and side > 0 then 0.1 * s else 0
			local mid = at(side * 0.25 * s, 0.36 * s + lift, 0.06 * s)
			local half = Vector3.new(math.cos(tilt), math.sin(tilt), 0) * 0.12 * s
			capsule(ctx, "Brow", mid - half, mid + half, 0.07 * s, INK)
		end
	end
	local my = -0.24 * s
	local mouth = o.Mouth or "Smile"
	if mouth == "Smile" or mouth == "Frown" or mouth == "Smirk" then
		for i = -3, 3 do
			local x = i * 0.055 * s
			local curve = (i * i) * 0.011 * s
			local y = if mouth == "Frown" then my - curve + 0.07 * s else my + curve
			if mouth == "Smirk" then
				y = my + (i + 3) * 0.018 * s
			end
			ball(ctx, "Mouth", 0.075 * s, at(x, y, 0.02 * s), INK)
		end
	elseif mouth == "Grin" or mouth == "Teeth" then
		local width = if mouth == "Teeth" then 0.6 * s else 0.44 * s
		egg(ctx, "Mouth", Vector3.new(width, 0.2 * s, 0.06 * s), CFrame.new(at(0, my, 0.01 * s)), INK)
		egg(ctx, "Teeth", Vector3.new(width * 0.8, 0.08 * s, 0.04 * s), CFrame.new(at(0, my + 0.045 * s, 0.035 * s)), WHITE)
	elseif mouth == "Open" or mouth == "Wide" then
		local k = if mouth == "Wide" then 1.8 else 1
		egg(ctx, "Mouth", Vector3.new(0.22 * s * k, 0.26 * s * k, 0.06 * s), CFrame.new(at(0, my - 0.03 * s * (k - 1), 0.02 * s)), INK)
		egg(ctx, "Tongue", Vector3.new(0.13 * s * k, 0.08 * s * k, 0.03 * s), CFrame.new(at(0, my - 0.08 * s * k, 0.05 * s)), PINK)
	elseif mouth == "Zip" then
		capsule(ctx, "Mouth", at(-0.16 * s, my, 0.02 * s), at(0.16 * s, my, 0.02 * s), 0.06 * s, INK)
		for i = -2, 2 do
			block(ctx, "Zip", Vector3.new(0.025 * s, 0.1 * s, 0.03 * s), CFrame.new(at(i * 0.06 * s, my, 0.04 * s)), Kit.METAL)
		end
		ball(ctx, "ZipPull", 0.07 * s, at(0.2 * s, my, 0.04 * s), Kit.GOLD)
	elseif mouth ~= "None" then
		capsule(ctx, "Mouth", at(-0.12 * s, my, 0.02 * s), at(0.12 * s, my, 0.02 * s), 0.06 * s, INK)
	end
	if o.Cheeks then
		for _, side in { -1, 1 } do
			egg(ctx, "Cheek", Vector3.new(0.17 * s, 0.09 * s, 0.03 * s), CFrame.new(at(side * 0.4 * s, -0.1 * s, 0)), PINK)
		end
	end
end
local face = Kit.face

---------------------------------------------------------------------------
-- Glowing segment letters and digits (render everywhere, even in ViewportFrames)
---------------------------------------------------------------------------

local SEGMENTS: { [string]: string } = {
	["0"] = "abcdef", ["1"] = "bc", ["2"] = "abged", ["3"] = "abgcd", ["4"] = "fgbc",
	["5"] = "afgcd", ["6"] = "afgedc", ["7"] = "abc", ["8"] = "abcdefg", ["9"] = "abcdfg",
	["-"] = "g", ["="] = "dg",
	A = "abcefg", B = "cdefg", C = "adef", D = "bcdeg", E = "adefg", F = "aefg", G = "acdef",
	H = "bcefg", I = "ef", J = "bcde", L = "def", N = "ceg", O = "abcdef", P = "abefg",
	Q = "abcfg", R = "abefg", S = "afgcd", T = "defg", U = "bcdef", Y = "bcdfg", Z = "abged",
}

-- Draws `text` centred at `origin` (facing -Z), `height` tall. Letters,
-- digits and - = + . ? ! π and space; W, M, K, V and X get extra strokes.
function Kit.digits(ctx: Ctx, text: string, origin: CFrame, height: number, color: Color3)
	local chars = {}
	for _, code in utf8.codes(string.upper(text)) do
		table.insert(chars, utf8.char(code))
	end
	local w = height * 0.55
	local t = height * 0.13
	local gap = height * 0.22
	local total = #chars * w + (#chars - 1) * gap
	local x0 = -total / 2 + w / 2
	-- Figures face -Z, so turn the text round to read left to right from the front.
	origin = origin * CFrame.Angles(0, math.pi, 0)
	local half = height / 2
	for index, ch in chars do
		local cx = x0 + (index - 1) * (w + gap)
		local function seg(x: number, y: number, sx: number, sy: number)
			block(ctx, "Digit", Vector3.new(sx, sy, t * 0.6), origin * CFrame.new(cx + x, y, 0), color, NEON)
		end
		local function slash(x1: number, y1: number, x2: number, y2: number)
			local a = origin * Vector3.new(cx + x1, y1, 0)
			local b = origin * Vector3.new(cx + x2, y2, 0)
			local dir = (b - a).Unit
			block(ctx, "Digit", Vector3.new((b - a).Magnitude + t * 0.5, t, t * 0.6), CFrame.fromMatrix((a + b) / 2, dir, origin.LookVector:Cross(dir).Unit), color, NEON)
		end
		local left, right = -w / 2 + t / 2, w / 2 - t / 2
		if ch == " " then
			continue
		elseif ch == "." then
			seg(0, -half + t / 2, t, t)
		elseif ch == "!" then
			seg(0, t, t, height - 2.5 * t)
			seg(0, -half + t / 2, t, t)
		elseif ch == "+" then
			seg(0, 0, w, t)
			seg(0, 0, t, w)
		elseif ch == "?" then
			seg(0, half - t / 2, w, t)
			seg(right, half / 2, t, half)
			seg(0, 0, w * 0.5, t)
			seg(0, -half / 2 + t, t, half / 2)
			seg(0, -half + t / 2, t, t)
		elseif ch == "π" then
			seg(0, half - t / 2, w, t)
			seg(-w * 0.25, -t / 2, t, height - t)
			seg(w * 0.3, -t / 2, t, height - t)
		elseif ch == "W" or ch == "M" then
			seg(left, 0, t, height)
			seg(right, 0, t, height)
			if ch == "W" then
				seg(0, -half / 2, t, half)
				seg(0, -half + t / 2, w, t)
			else
				seg(0, half / 2, t, half)
				seg(0, half - t / 2, w, t)
			end
		elseif ch == "K" or ch == "X" or ch == "V" or ch == "R" then
			if ch == "R" then
				seg(0, half - t / 2, w, t)
				seg(0, 0, w, t)
				seg(left, 0, t, height)
				seg(right, half / 2, t, half)
				slash(0, 0, right, -half)
			elseif ch == "K" then
				seg(left, 0, t, height)
				slash(left, 0, right, half)
				slash(left, 0, right, -half)
			elseif ch == "X" then
				slash(left, half, right, -half)
				slash(left, -half, right, half)
			else
				slash(left, half, 0, -half)
				slash(0, -half, right, half)
			end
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
				seg(left, half / 2, t, half)
			end
			if has("b") then
				seg(right, half / 2, t, half)
			end
			if has("e") then
				seg(left, -half / 2, t, half)
			end
			if has("c") then
				seg(right, -half / 2, t, half)
			end
		end
	end
end
local digits = Kit.digits

---------------------------------------------------------------------------
-- Bodies
---------------------------------------------------------------------------

function Kit.setHead(ctx: Ctx, center: Vector3, radius: number)
	ctx.Head = center
	ctx.HeadR = radius
end

-- A chunky rounded shoe with its ankle at `at`.
function Kit.shoe(ctx: Ctx, at: Vector3, color: Color3, scale: number?)
	local k = scale or 1
	local base = Vector3.new(at.X, 0, at.Z)
	egg(ctx, "Shoe", Vector3.new(0.46, 0.34, 0.66) * k, CFrame.new(base + Vector3.new(0, 0.17, -0.1) * k), color)
	egg(ctx, "Sole", Vector3.new(0.5, 0.14, 0.72) * k, CFrame.new(base + Vector3.new(0, 0.06, -0.1) * k), WHITE)
end

function Kit.legs(ctx: Ctx, color: Color3, height: number, spread: number, shoeColor: Color3?)
	for _, side in { -1, 1 } do
		capsule(ctx, "Leg", Vector3.new(side * spread, 0.22, 0), Vector3.new(side * spread, height, 0), 0.32, color)
		Kit.shoe(ctx, Vector3.new(side * spread, 0, 0), shoeColor or Kit.shade(color, 0.4))
	end
end

-- "Down" | "Up" | "Out" | "Wave" | "Hip" | "Hold" | "Point" | "Face" | "Fist" | "Pray"
export type Pose = string

-- Arms with round mitten hands. `poses` is { left, right }. Hand positions
-- are kept in ctx.Hands for props.
function Kit.arms(ctx: Ctx, shoulderY: number, shoulderX: number, color: Color3, poses: { Pose }?, handColor: Color3?)
	local hands: { Vector3 } = {}
	for index, side in { -1, 1 } do
		local pose: Pose = if poses then poses[index] or "Down" else "Down"
		local shoulder = Vector3.new(side * shoulderX, shoulderY, 0)
		local hand: Vector3
		local elbow: Vector3? = nil
		if pose == "Up" then
			hand = shoulder + Vector3.new(side * 0.35, 0.85, 0)
		elseif pose == "Out" then
			hand = shoulder + Vector3.new(side * 0.85, 0.1, -0.1)
		elseif pose == "Wave" then
			elbow = shoulder + Vector3.new(side * 0.55, -0.05, 0)
			hand = shoulder + Vector3.new(side * 0.7, 0.6, -0.1)
		elseif pose == "Hip" then
			elbow = shoulder + Vector3.new(side * 0.55, -0.4, 0.05)
			hand = shoulder + Vector3.new(side * 0.15, -0.7, -0.05)
		elseif pose == "Hold" then
			elbow = shoulder + Vector3.new(side * 0.15, -0.45, -0.15)
			hand = shoulder + Vector3.new(-side * 0.1, -0.3, -0.65)
		elseif pose == "Point" then
			hand = shoulder + Vector3.new(side * 0.3, 0.1, -0.9)
		elseif pose == "Face" then
			elbow = shoulder + Vector3.new(side * 0.2, -0.35, -0.3)
			hand = Vector3.new(side * 0.1, ctx.Head.Y, ctx.Head.Z - ctx.HeadR * 0.95)
		elseif pose == "Fist" then
			elbow = shoulder + Vector3.new(side * 0.5, 0.05, 0)
			hand = shoulder + Vector3.new(side * 0.5, 0.65, -0.1)
		elseif pose == "Pray" then
			elbow = shoulder + Vector3.new(side * 0.2, -0.4, -0.2)
			hand = Vector3.new(side * 0.06, shoulderY - 0.1, -0.7)
		else
			hand = shoulder + Vector3.new(side * 0.28, -0.75, -0.1)
		end
		if elbow then
			capsule(ctx, "Arm", shoulder, elbow, 0.26, color)
			capsule(ctx, "Arm", elbow, hand, 0.26, color)
		else
			capsule(ctx, "Arm", shoulder, hand, 0.26, color)
		end
		ball(ctx, "Hand", 0.36, hand, handColor or color)
		hands[index] = hand
	end
	ctx.Hands = hands
end

-- A suited human body; returns the neck height.
function Kit.suitBody(ctx: Ctx, suit: Color3, shirt: Color3?, tie: Color3?, poses: { Pose }?): number
	Kit.legs(ctx, Kit.shade(suit, 0.15), 1.0, 0.28, INK)
	rbox(ctx, "Torso", Vector3.new(1.25, 1.15, 0.8), CFrame.new(0, 1.5, 0), suit, nil, 0.3)
	if shirt then
		egg(ctx, "Shirt", Vector3.new(0.4, 0.9, 0.06), CFrame.new(0, 1.55, -0.4), shirt)
	end
	if tie then
		egg(ctx, "Tie", Vector3.new(0.16, 0.62, 0.05), CFrame.new(0, 1.5, -0.43), tie)
	end
	Kit.arms(ctx, 1.85, 0.7, suit, poses)
	return 2.05
end

export type ChibiOptions = {
	Body: Color3,
	Skin: Color3?, -- head and hands; defaults to the body colour (a jellybean creature)
	Legs: Color3?,
	Shoes: Color3?,
	Poses: { Pose }?,
	Face: FaceOptions?,
	HeadSize: number?, -- diameter, default 1.9
	Belly: Color3?,
	Wide: number?, -- body width multiplier
}

-- The shared mascot body: a soft bean torso, a big round head, stubby round
-- limbs. Returns the head centre and radius.
function Kit.chibi(ctx: Ctx, o: ChibiOptions): (Vector3, number)
	local body = o.Body
	local skin = o.Skin or body
	local wide = o.Wide or 1
	Kit.legs(ctx, o.Legs or Kit.shade(body, 0.25), 0.75, 0.3 * wide, o.Shoes or Kit.SHOE)
	egg(ctx, "Body", Vector3.new(1.35 * wide, 1.35, 1.1 * wide), CFrame.new(0, 1.3, 0), body)
	if o.Belly then
		egg(ctx, "Belly", Vector3.new(0.85 * wide, 0.85, 0.2), CFrame.new(0, 1.2, -0.48 * wide), o.Belly)
	end
	local d = o.HeadSize or 1.9
	local head = Vector3.new(0, 1.85 + d * 0.42, 0)
	ctx.Head, ctx.HeadR = head, d / 2
	ball(ctx, "Head", d, head, skin)
	Kit.arms(ctx, 1.65, 0.62 * wide, body, o.Poses, skin)
	face(ctx, head - Vector3.new(0, 0.05 * d, d / 2 - 0.02), d * 0.72, o.Face or { Mouth = "Smile", Cheeks = true, R = d / 2 })
	return head, d / 2
end

---------------------------------------------------------------------------
-- Props. `at` is usually a hand (ctx.Hands[1] or [2]).
---------------------------------------------------------------------------

local Props = {}
Kit.Props = Props

-- A sign on a stick with glowing letters.
function Props.sign(ctx: Ctx, at: Vector3, text: string, color: Color3, board: Color3?)
	local count = math.max(1, utf8.len(text) or 1)
	local height = math.clamp(1.9 / (count * 0.8), 0.28, 0.6)
	local width = math.max(0.9, count * height * 0.78 + 0.35)
	-- Held up beside the head, leaning out on the side of the hand.
	local out = if at.X < 0 then -1 else 1
	local center = at + Vector3.new(out * math.max(0, width / 2 - 0.35), 0.95, -0.15)
	rod(ctx, "SignStick", at - Vector3.new(0, 0.2, 0), at + Vector3.new(0, 0.95, -0.12), 0.1, Color3.fromRGB(150, 105, 60))
	rbox(ctx, "Sign", Vector3.new(width, height + 0.36, 0.12), CFrame.new(center), board or INK, nil, 0.1)
	rbox(ctx, "SignFrame", Vector3.new(width + 0.12, height + 0.48, 0.08), CFrame.new(center + Vector3.new(0, 0, 0.05)), Kit.GOLD, Enum.Material.Metal, 0.14)
	digits(ctx, text, CFrame.new(center + Vector3.new(0, 0, -0.08)), height, color)
end

function Props.phone(ctx: Ctx, at: Vector3, color: Color3?)
	rbox(ctx, "Phone", Vector3.new(0.42, 0.78, 0.07), CFrame.new(at + Vector3.new(0, 0.2, -0.12)) * CFrame.Angles(0.35, 0, 0), INK, nil, 0.08)
	rbox(ctx, "PhoneScreen", Vector3.new(0.34, 0.66, 0.02), CFrame.new(at + Vector3.new(0, 0.2, -0.17)) * CFrame.Angles(0.35, 0, 0), color or Color3.fromRGB(120, 220, 255), NEON, 0.06)
end

function Props.mic(ctx: Ctx, at: Vector3)
	capsule(ctx, "MicHandle", at - Vector3.new(0, 0.15, 0), at + Vector3.new(0, 0.35, -0.08), 0.13, INK)
	ball(ctx, "MicHead", 0.32, at + Vector3.new(0, 0.5, -0.1), Kit.METAL, Enum.Material.Metal)
end

function Props.heart(ctx: Ctx, at: Vector3, size: number, color: Color3?, material: Enum.Material?)
	local c = color or Kit.RED
	for _, side in { -1, 1 } do
		ball(ctx, "Heart", size * 0.6, at + Vector3.new(side * size * 0.2, size * 0.1, 0), c, material)
	end
	egg(ctx, "Heart", Vector3.new(size * 0.6, size * 0.6, size * 0.45), CFrame.new(at - Vector3.new(0, size * 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 4), c, material)
end

function Props.coin(ctx: Ctx, at: Vector3, size: number)
	disc(ctx, "Coin", at, size * 0.18, size, Kit.GOLD, Enum.Material.Metal)
	disc(ctx, "CoinMark", at - Vector3.new(0, 0, size * 0.1), size * 0.04, size * 0.55, Kit.shade(Kit.GOLD, 0.2), Enum.Material.Metal)
end

function Props.moneyStack(ctx: Ctx, at: Vector3, layers: number)
	for i = 0, layers - 1 do
		rbox(ctx, "Cash", Vector3.new(0.7, 0.1, 0.4), CFrame.new(at + Vector3.new(0, i * 0.11, 0)) * CFrame.Angles(0, i * 0.15, 0), Color3.fromRGB(110, 200, 110), nil, 0.04)
	end
end

function Props.bubble(ctx: Ctx, at: Vector3, size: number, color: Color3?)
	local c = color or WHITE
	egg(ctx, "Bubble", Vector3.new(size * 1.4, size, size * 0.35), CFrame.new(at), c)
	egg(ctx, "BubbleTail", Vector3.new(size * 0.3, size * 0.45, size * 0.2), CFrame.new(at + Vector3.new(-size * 0.4, -size * 0.45, 0)) * CFrame.Angles(0, 0, 0.6), c)
	for i = -1, 1 do
		ball(ctx, "BubbleDot", size * 0.16, at + Vector3.new(i * size * 0.35, 0, -size * 0.18), INK)
	end
end

function Props.fork(ctx: Ctx, at: Vector3, length: number)
	capsule(ctx, "Fork", at - Vector3.new(0, length * 0.3, 0), at + Vector3.new(0, length * 0.55, 0), length * 0.08, Kit.METAL, Enum.Material.Metal)
	local top = at + Vector3.new(0, length * 0.6, 0)
	rbox(ctx, "ForkHead", Vector3.new(length * 0.3, length * 0.12, length * 0.06), CFrame.new(top), Kit.METAL, Enum.Material.Metal, length * 0.05)
	for i = -1.5, 1.5 do
		capsule(ctx, "Tine", top + Vector3.new(i * length * 0.09, 0, 0), top + Vector3.new(i * length * 0.09, length * 0.3, 0), length * 0.05, Kit.METAL, Enum.Material.Metal)
	end
end

function Props.fries(ctx: Ctx, at: Vector3)
	rbox(ctx, "FryBox", Vector3.new(0.5, 0.5, 0.3), CFrame.new(at + Vector3.new(0, 0.2, -0.1)), Kit.RED, nil, 0.06)
	for i = -2, 2 do
		block(ctx, "Fry", Vector3.new(0.07, 0.45, 0.07), CFrame.new(at + Vector3.new(i * 0.08, 0.55 + (i % 2) * 0.05, -0.1)) * CFrame.Angles(0, 0, i * 0.1), Color3.fromRGB(250, 205, 80))
	end
end

function Props.burger(ctx: Ctx, at: Vector3, size: number)
	egg(ctx, "Bun", Vector3.new(size, size * 0.42, size), CFrame.new(at + Vector3.new(0, size * 0.22, 0)), Color3.fromRGB(220, 150, 70))
	drum(ctx, "Lettuce", at + Vector3.new(0, 0.02, 0), size * 0.08, size * 1.05, Color3.fromRGB(110, 190, 60))
	drum(ctx, "Patty", at - Vector3.new(0, size * 0.08, 0), size * 0.16, size * 0.98, Color3.fromRGB(110, 62, 36))
	drum(ctx, "Bun", at - Vector3.new(0, size * 0.22, 0), size * 0.18, size * 0.95, Color3.fromRGB(220, 150, 70))
end

function Props.donut(ctx: Ctx, at: Vector3, size: number, glaze: Color3?)
	ring(ctx, "Donut", at, size * 0.32, size * 0.36, Color3.fromRGB(215, 155, 85), nil, CFrame.Angles(math.pi / 2, 0, 0), 12)
	ring(ctx, "Glaze", at - Vector3.new(0, 0, size * 0.08), size * 0.32, size * 0.28, glaze or Kit.PINK, nil, CFrame.Angles(math.pi / 2, 0, 0), 12)
end

function Props.ballSport(ctx: Ctx, at: Vector3, kind: string)
	if kind == "Football" then
		egg(ctx, "Football", Vector3.new(0.4, 0.4, 0.7), CFrame.new(at) * CFrame.Angles(0.5, 0.3, 0), Color3.fromRGB(140, 75, 40))
		block(ctx, "Lace", Vector3.new(0.05, 0.05, 0.3), CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0.5, 0.3, 0), WHITE)
	else
		ball(ctx, "Basketball", 0.6, at, Color3.fromRGB(235, 120, 40))
		ring(ctx, "Seam", at, 0.305, 0.03, INK, nil, CFrame.Angles(math.pi / 2, 0, 0), 16)
		ring(ctx, "Seam", at, 0.305, 0.03, INK, nil, CFrame.Angles(0, 0, math.pi / 2), 16)
	end
end

function Props.controller(ctx: Ctx, at: Vector3, color: Color3?)
	local c = color or Color3.fromRGB(40, 40, 48)
	rbox(ctx, "Controller", Vector3.new(0.8, 0.36, 0.2), CFrame.new(at), c, nil, 0.16)
	for _, side in { -1, 1 } do
		egg(ctx, "Grip", Vector3.new(0.26, 0.4, 0.22), CFrame.new(at + Vector3.new(side * 0.3, -0.16, 0)), c)
	end
	ball(ctx, "Button", 0.09, at + Vector3.new(0.2, 0.04, -0.1), Kit.RED, NEON)
	ball(ctx, "Button", 0.09, at + Vector3.new(0.28, -0.04, -0.1), Color3.fromRGB(80, 200, 255), NEON)
	ball(ctx, "Stick", 0.12, at + Vector3.new(-0.22, 0, -0.1), INK)
end

function Props.grass(ctx: Ctx, at: Vector3, width: number)
	egg(ctx, "Turf", Vector3.new(width, 0.2, width * 0.7), CFrame.new(at), Color3.fromRGB(95, 175, 70))
	for i = 1, 9 do
		local x = (i / 10 - 0.5) * width * 0.8
		local z = math.sin(i * 2.3) * width * 0.2
		local h = 0.3 + (i % 3) * 0.1
		rod(ctx, "Blade", at + Vector3.new(x, 0.05, z), at + Vector3.new(x + 0.05, h, z), 0.06, Color3.fromRGB(110, 205, 80))
	end
	ball(ctx, "Flower", 0.14, at + Vector3.new(width * 0.3, 0.32, 0), Color3.fromRGB(255, 230, 80))
end

function Props.cloud(ctx: Ctx, at: Vector3, size: number, color: Color3?, material: Enum.Material?)
	local c = color or WHITE
	for i, offset in { Vector3.new(-0.35, 0, 0), Vector3.new(0, 0.18, 0), Vector3.new(0.35, 0, 0), Vector3.new(0.12, -0.08, -0.1), Vector3.new(-0.15, -0.06, 0.1) } do
		ball(ctx, "Cloud", size * (if i == 2 then 0.62 else 0.5), at + offset * size, c, material)
	end
end

function Props.siren(ctx: Ctx, top: Vector3)
	drum(ctx, "SirenBase", top + Vector3.new(0, 0.06, 0), 0.12, 0.6, INK)
	local dome = egg(ctx, "Siren", Vector3.new(0.5, 0.45, 0.5), CFrame.new(top + Vector3.new(0, 0.3, 0)), Kit.RED, NEON)
	local light = Instance.new("PointLight")
	light.Color = Kit.RED
	light.Range = 6
	light.Brightness = 2
	light.Parent = dome
	ball(ctx, "SirenBlue", 0.18, top + Vector3.new(0.3, 0.12, 0), Color3.fromRGB(60, 120, 255), NEON)
	ball(ctx, "SirenBlue", 0.18, top + Vector3.new(-0.3, 0.12, 0), Color3.fromRGB(60, 120, 255), NEON)
end

function Props.notes(ctx: Ctx, at: Vector3, color: Color3, count: number)
	for i = 1, count do
		local p = at + Vector3.new(math.cos(i * 2.1) * 0.9, i * 0.32, math.sin(i * 2.1) * 0.4)
		egg(ctx, "Note", Vector3.new(0.22, 0.16, 0.08), CFrame.new(p) * CFrame.Angles(0, 0, 0.4), color, NEON)
		block(ctx, "NoteStem", Vector3.new(0.04, 0.34, 0.04), CFrame.new(p + Vector3.new(0.09, 0.17, 0)), color, NEON)
	end
end

function Props.sparkles(ctx: Ctx, center: Vector3, radius: number, color: Color3, count: number)
	for i = 1, count do
		local angle = i * 2.39
		local p = center + Vector3.new(math.cos(angle) * radius, math.sin(i * 1.7) * radius * 0.6, math.sin(angle) * radius * 0.5)
		star(ctx, "Sparkle", p, 0.22 + (i % 2) * 0.1, color, NEON)
	end
end

function Props.cape(ctx: Ctx, neck: Vector3, width: number, length: number, color: Color3)
	local cape = egg(ctx, "Cape", Vector3.new(width, length, 0.12), CFrame.new(neck + Vector3.new(0, -length * 0.45, 0.5)) * CFrame.Angles(-0.15, 0, 0), color, Enum.Material.Fabric)
	cape.Color = color
	drum(ctx, "Clasp", neck + Vector3.new(0, 0, -0.1), 0.1, 0.25, Kit.GOLD, Enum.Material.Metal)
end

function Props.sword(ctx: Ctx, at: Vector3, length: number, blade: Color3, material: Enum.Material?)
	capsule(ctx, "Hilt", at - Vector3.new(0, 0.25, 0), at + Vector3.new(0, 0.1, 0), 0.12, Color3.fromRGB(90, 55, 30))
	capsule(ctx, "Guard", at + Vector3.new(-0.3, 0.15, 0), at + Vector3.new(0.3, 0.15, 0), 0.12, Kit.GOLD, Enum.Material.Metal)
	local tip = at + Vector3.new(0, length, 0)
	block(ctx, "Blade", Vector3.new(0.2, length - 0.3, 0.06), CFrame.new(at + Vector3.new(0, 0.15 + (length - 0.3) / 2, 0)), blade, material or Enum.Material.Metal)
	Kit.wedge(ctx, "BladeTip", Vector3.new(0.06, 0.3, 0.1), CFrame.new(tip - Vector3.new(0.05, 0.15, 0)) * CFrame.Angles(0, math.pi / 2, 0), blade, material or Enum.Material.Metal)
	Kit.wedge(ctx, "BladeTip", Vector3.new(0.06, 0.3, 0.1), CFrame.new(tip - Vector3.new(-0.05, 0.15, 0)) * CFrame.Angles(0, -math.pi / 2, 0), blade, material or Enum.Material.Metal)
end

function Props.corn(ctx: Ctx, at: Vector3, size: number)
	egg(ctx, "Corn", Vector3.new(size * 0.35, size, size * 0.35), CFrame.new(at), Color3.fromRGB(250, 210, 60))
	for i = -1, 1 do
		egg(ctx, "Husk", Vector3.new(size * 0.18, size * 0.7, size * 0.12), CFrame.new(at + Vector3.new(i * size * 0.13, -size * 0.25, -0.02)) * CFrame.Angles(0, 0, i * 0.35), Color3.fromRGB(110, 175, 70))
	end
end

-- A floating "aura" of glowing beads around a point.
function Props.aura(ctx: Ctx, center: Vector3, radius: number, color: Color3, count: number)
	for i = 1, count do
		local angle = i / count * math.pi * 2
		local y = math.sin(i * 1.9) * radius * 0.5
		local p = center + Vector3.new(math.cos(angle) * radius, y, math.sin(angle) * radius)
		local orb = ball(ctx, "Aura", 0.18 + (i % 3) * 0.06, p, color, NEON)
		orb.Transparency = 0.15
	end
end

function Props.trophy(ctx: Ctx, at: Vector3, size: number)
	egg(ctx, "TrophyCup", Vector3.new(size * 0.7, size * 0.6, size * 0.7), CFrame.new(at + Vector3.new(0, size * 0.55, 0)), Kit.GOLD, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		ring(ctx, "TrophyHandle", at + Vector3.new(side * size * 0.38, size * 0.6, 0), size * 0.14, size * 0.06, Kit.GOLD, Enum.Material.Metal, CFrame.Angles(math.pi / 2, 0, 0), 8)
	end
	capsule(ctx, "TrophyStem", at + Vector3.new(0, size * 0.1, 0), at + Vector3.new(0, size * 0.3, 0), size * 0.12, Kit.GOLD, Enum.Material.Metal)
	rbox(ctx, "TrophyBase", Vector3.new(size * 0.5, size * 0.18, size * 0.4), CFrame.new(at), INK, nil, size * 0.05)
end

function Props.lollipop(ctx: Ctx, at: Vector3)
	rod(ctx, "Stick", at - Vector3.new(0, 0.1, 0), at + Vector3.new(0, 0.5, 0), 0.05, WHITE)
	disc(ctx, "Lolly", at + Vector3.new(0, 0.7, 0), 0.08, 0.5, Kit.PINK)
	ring(ctx, "Swirl", at + Vector3.new(0, 0.7, -0.05), 0.15, 0.06, WHITE, nil, CFrame.Angles(math.pi / 2, 0, 0), 8)
end

function Props.magnifier(ctx: Ctx, at: Vector3)
	capsule(ctx, "Handle", at - Vector3.new(0, 0.1, 0), at + Vector3.new(0.15, 0.4, -0.05), 0.1, Color3.fromRGB(110, 70, 40))
	local center = at + Vector3.new(0.27, 0.72, -0.08)
	ring(ctx, "LensRim", center, 0.25, 0.08, INK, nil, CFrame.Angles(math.pi / 2, 0, 0), 12)
	local glass = disc(ctx, "Lens", center, 0.03, 0.46, Color3.fromRGB(180, 230, 255), Enum.Material.Glass)
	glass.Transparency = 0.4
end

function Props.padlock(ctx: Ctx, at: Vector3, size: number)
	rbox(ctx, "Lock", Vector3.new(size, size * 0.8, size * 0.4), CFrame.new(at), Kit.GOLD, Enum.Material.Metal, size * 0.15)
	ring(ctx, "Shackle", at + Vector3.new(0, size * 0.42, 0), size * 0.3, size * 0.12, Kit.METAL, Enum.Material.Metal, CFrame.Angles(math.pi / 2, 0, 0), 12)
	ball(ctx, "Keyhole", size * 0.2, at - Vector3.new(0, 0, size * 0.21), INK)
end

function Props.discoBall(ctx: Ctx, at: Vector3, size: number)
	ball(ctx, "Disco", size, at, Color3.fromRGB(210, 215, 230), Enum.Material.Foil)
	for i = 1, 8 do
		local angle = i / 8 * math.pi * 2
		ball(ctx, "Glint", size * 0.12, at + Vector3.new(math.cos(angle) * size * 0.5, math.sin(i) * size * 0.3, math.sin(angle) * size * 0.5), Color3.fromHSV(i / 8, 0.6, 1), NEON)
	end
	rod(ctx, "DiscoString", at + Vector3.new(0, size / 2, 0), at + Vector3.new(0, size / 2 + 0.4, 0), 0.04, INK)
end

function Props.coffee(ctx: Ctx, at: Vector3)
	drum(ctx, "Cup", at + Vector3.new(0, 0.2, 0), 0.5, 0.36, WHITE)
	drum(ctx, "Lid", at + Vector3.new(0, 0.48, 0), 0.08, 0.4, Color3.fromRGB(110, 70, 40))
	drum(ctx, "Sleeve", at + Vector3.new(0, 0.22, 0), 0.18, 0.38, Color3.fromRGB(80, 160, 90))
end

function Props.toast(ctx: Ctx, at: Vector3)
	rbox(ctx, "Toast", Vector3.new(0.6, 0.6, 0.1), CFrame.new(at + Vector3.new(0, 0.2, -0.1)), Color3.fromRGB(220, 170, 100), nil, 0.2)
	egg(ctx, "Avocado", Vector3.new(0.45, 0.35, 0.06), CFrame.new(at + Vector3.new(0, 0.2, -0.17)), Color3.fromRGB(150, 200, 90))
end

function Props.scroll(ctx: Ctx, from: Vector3, length: number)
	local paper = Color3.fromRGB(245, 235, 205)
	block(ctx, "Scroll", Vector3.new(0.6, 0.03, length), CFrame.new(from + Vector3.new(0, -0.05, -length / 2)) * CFrame.Angles(0.15, 0, 0), paper)
	P(ctx, "ScrollRoll", Enum.PartType.Cylinder, Vector3.new(0.65, 0.22, 0.22), CFrame.new(from + Vector3.new(0, -0.05 - length * 0.15, -length)), paper)
	for i = 1, math.floor(length * 2.5) do
		block(ctx, "Line", Vector3.new(0.42, 0.035, 0.05), CFrame.new(from + Vector3.new(0, -0.02 - i * 0.06, -i * 0.38)) * CFrame.Angles(0.15, 0, 0), INK)
	end
end

function Props.wifi(ctx: Ctx, at: Vector3, color: Color3)
	ball(ctx, "Wifi", 0.16, at, color, NEON)
	for i = 1, 3 do
		local r = 0.2 + i * 0.16
		for k = -2, 2 do
			local angle = math.pi / 2 + k * 0.28
			ball(ctx, "Wifi", 0.09, at + Vector3.new(math.cos(angle) * r, math.sin(angle) * r - 0.05, 0), color, NEON)
		end
	end
end

function Props.lemon(ctx: Ctx, at: Vector3, size: number)
	egg(ctx, "Lemon", Vector3.new(size * 1.3, size, size), CFrame.new(at), Color3.fromRGB(255, 230, 60))
	for _, side in { -1, 1 } do
		ball(ctx, "LemonTip", size * 0.25, at + Vector3.new(side * size * 0.66, 0, 0), Color3.fromRGB(240, 210, 40))
	end
end

function Props.bouquet(ctx: Ctx, at: Vector3)
	for i = -1, 1 do
		rod(ctx, "Stem", at - Vector3.new(0, 0.2, 0), at + Vector3.new(i * 0.2, 0.5, -0.05), 0.05, Color3.fromRGB(80, 160, 70))
		ball(ctx, "Rose", 0.26, at + Vector3.new(i * 0.2, 0.58, -0.05), Kit.RED)
	end
end

---------------------------------------------------------------------------
-- Accessories (placed on ctx.Head)
---------------------------------------------------------------------------

local Accessories: { [string]: (Ctx) -> () } = {}
Kit.Accessories = Accessories

function Accessories.Sunglasses(ctx: Ctx)
	local h, r = ctx.Head, ctx.HeadR
	local y = h.Y + r * 0.15
	local z = h.Z - r * 0.98
	for _, side in { -1, 1 } do
		rbox(ctx, "Lens", Vector3.new(r * 0.55, r * 0.32, 0.06), CFrame.new(h.X + side * r * 0.33, y, z - 0.03), INK, Enum.Material.Glass, r * 0.1)
	end
	block(ctx, "Bridge", Vector3.new(r * 1.4, 0.05, 0.05), CFrame.new(h.X, y + r * 0.1, z - 0.03), INK)
end

function Accessories.Crown(ctx: Ctx)
	local top = ctx.Head + Vector3.new(0, ctx.HeadR * 0.95, 0)
	local r = ctx.HeadR
	drum(ctx, "CrownBand", top, 0.22, r * 1.1, Kit.GOLD, Enum.Material.Metal)
	for i = 1, 5 do
		local angle = (i - 1) / 5 * math.pi * 2
		local at = top + Vector3.new(math.cos(angle) * r * 0.45, 0.25, math.sin(angle) * r * 0.45)
		Kit.wedge(ctx, "CrownSpike", Vector3.new(0.08, 0.3, 0.2), CFrame.new(at) * CFrame.Angles(0, -angle, 0), Kit.GOLD, Enum.Material.Metal)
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
		ball(ctx, "ChainLink", 0.14, neck + Vector3.new(math.cos(angle) * r * 0.75, -math.sin(angle) * r * 0.4, -r * 0.55), Kit.GOLD, Enum.Material.Metal)
	end
	ball(ctx, "Pendant", 0.32, neck + Vector3.new(0, -r * 0.5, -r * 0.6), Kit.GOLD, NEON)
end

function Accessories.Cap(ctx: Ctx)
	local top = ctx.Head + Vector3.new(0, ctx.HeadR * 0.7, 0)
	local r = ctx.HeadR
	egg(ctx, "CapDome", Vector3.new(r * 2.05, r * 0.9, r * 2.05), CFrame.new(top), ctx.Look.Primary, Enum.Material.Fabric)
	egg(ctx, "CapBrim", Vector3.new(r * 1.5, 0.08, r * 1.1), CFrame.new(top + Vector3.new(0, -r * 0.12, -r * 1.1)), Kit.shade(ctx.Look.Primary, 0.3))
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
	ball(ctx, "MicHead", 0.3, hand + Vector3.new(-0.18, 0.55, -0.12), Kit.METAL, Enum.Material.Metal)
end

function Accessories.Money(ctx: Ctx)
	local h = ctx.Head
	for i = 1, 4 do
		local angle = i * 1.6
		local coin = drum(ctx, "Coin", h, 0.06, 0.42, Kit.GOLD, Enum.Material.Metal)
		coin.CFrame = CFrame.new(h + Vector3.new(math.cos(angle) * 1.4, -0.4 + i * 0.25, math.sin(angle) * 1.4)) * CFrame.Angles(0, angle, 0)
	end
end


return Kit
