--!strict
--[[
	GauntletModel
	Builds a forged gauntlet that is actually worn: a glove that wraps the
	hand (fingers, knuckle plate, thumb and a glowing gem on the back) and a
	bracer that wraps the forearm, with a flared cuff. Both are sized from
	the real body parts, so the gauntlet fits any avatar instead of floating
	next to the hand.

	Better gauntlets add knuckle spikes (Order 4+), fins (6+), sparkles (7+),
	a crown of gems on the cuff (8+) and orbiting rings (10+). Some have a
	theme too: the Lava gauntlet burns, the Sky one has little wings, the
	Cosmic one is ringed with stars.

	  buildWorn(spec, handSize, armSize)  two models: the glove (pivot = the
	      centre of the hand part) and the bracer (pivot = the centre of the
	      forearm part). ForgeService puts each on its part and welds it.
	  build(spec, scale)  both together on a standard arm, for the picture
	      in the Forge window and the rack in the smithy (gem facing -Z).

	Part space: +Y runs up the arm, fingers point down, the back of the right
	hand (where the gem goes) faces +X, the thumb faces -Z. Each model pivots
	on the origin (WorldPivot, no PrimaryPart), so PivotTo(part.CFrame) puts
	it exactly on the part. Parts come back anchored and walk-through;
	callers weld them where needed.
]]

export type Spec = {
	Key: string,
	Color: Color3,
	Order: number,
}

local GauntletModel = {}

local GOLD = Color3.fromRGB(255, 205, 90)
local DARK = Color3.fromRGB(40, 36, 44)
local NEON = Enum.Material.Neon
local METAL = Enum.Material.Metal

-- A standard R15 hand and forearm (studs), used for the display model.
GauntletModel.STANDARD_HAND = Vector3.new(1, 0.3, 1)
GauntletModel.STANDARD_ARM = Vector3.new(1, 1.05, 1)

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local function tint(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

local function piece(model: Model, name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or METAL
	p.Reflectance = if material == NEON then 0 else 0.1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Decor", true)
	p.Parent = model
	return p
end

local BLOCK = Enum.PartType.Block
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- cylinders along Y

-- A box with its four upright edges rounded off (smooth all the way round the arm).
local function column(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, radius: number?): Part
	local r = math.min(radius or 0.14, size.X / 2 - 0.01, size.Z / 2 - 0.01)
	local core = piece(model, name, BLOCK, Vector3.new(size.X - 2 * r, size.Y, size.Z), cf, color, material)
	piece(model, name, BLOCK, Vector3.new(size.X, size.Y, size.Z - 2 * r), cf, color, material)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			piece(model, name, CYL, Vector3.new(size.Y, 2 * r, 2 * r), cf * CFrame.new(sx * (size.X / 2 - r), 0, sz * (size.Z / 2 - r)) * UPRIGHT, color, material)
		end
	end
	return core
end

-- A short rod from a to b with round ends.
local function rod(model: Model, name: string, a: Vector3, b: Vector3, diameter: number, color: Color3, material: Enum.Material?)
	local length = math.max((b - a).Magnitude, 0.01)
	local up = if math.abs((b - a).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	piece(model, name, CYL, Vector3.new(length, diameter, diameter), CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.pi / 2, 0), color, material)
	piece(model, name, BALL, Vector3.one * diameter, CFrame.new(a), color, material)
	piece(model, name, BALL, Vector3.one * diameter, CFrame.new(b), color, material)
end

local function newModel(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	return model
end

---------------------------------------------------------------------------
-- The glove, in hand space
---------------------------------------------------------------------------

local function buildGlove(spec: Spec, hand: Vector3): Model
	local model = newModel("Glove")
	local metal = spec.Color
	local trim = if spec.Order >= 2 then GOLD else tint(metal, 0.35)
	local k = (hand.X + hand.Z) / 2 -- detail scale: 1 on a standard hand
	local pad = 0.08 * k
	local depth = 0.32 * k -- how far the fingers reach below the hand part
	local outer = hand.X / 2 + pad
	local bottom = -hand.Y / 2 - depth
	local top = hand.Y / 2 + 0.06 * k

	-- The glove shell round the hand, down over the fingers.
	column(model, "Glove", Vector3.new(hand.X + 2 * pad, top - bottom, hand.Z + 2 * pad), CFrame.new(0, (top + bottom) / 2, 0), metal, METAL, 0.16 * k)
	-- Four rounded finger ridges along the bottom.
	for i = 0, 3 do
		local z = (-0.36 + i * 0.24) * hand.Z
		piece(model, "Finger", CYL, Vector3.new(hand.X + 2 * pad, 0.24 * k, 0.24 * k), CFrame.new(0, bottom + 0.02 * k, z), shade(metal, 0.06))
		piece(model, "FingerTip", BALL, Vector3.one * 0.25 * k, CFrame.new(-outer + 0.04 * k, bottom + 0.02 * k, z), trim)
	end
	-- Knuckle plate across the back of the hand.
	column(model, "Knuckles", Vector3.new(0.12 * k, 0.24 * k, hand.Z + 0.04 * k), CFrame.new(outer + 0.05 * k, bottom + 0.16 * k, 0), trim, METAL, 0.05 * k)
	-- Thumb on the front, folded down.
	rod(model, "Thumb", Vector3.new(-0.18 * k, top - 0.12 * k, -(hand.Z / 2 + pad + 0.04 * k)), Vector3.new(-0.05 * k, bottom + 0.1 * k, -(hand.Z / 2 + pad + 0.08 * k)), 0.22 * k, shade(metal, 0.06))

	-- The gem on the back of the hand.
	local gemColor = tint(metal, 0.55)
	local gemAt = Vector3.new(outer + 0.06 * k, (top + bottom) / 2 + 0.06 * k, 0)
	piece(model, "GemSetting", CYL, Vector3.new(0.06 * k, 0.44 * k, 0.44 * k), CFrame.new(gemAt), trim)
	local gem = piece(model, "Gem", BALL, Vector3.new(0.14, 0.3, 0.3) * k, CFrame.new(gemAt + Vector3.new(0.05 * k, 0, 0)), gemColor, NEON)
	if spec.Order >= 3 then
		local light = Instance.new("PointLight")
		light.Color = metal
		light.Range = 6
		light.Brightness = 1
		light.Shadows = false
		light.Parent = gem
	end
	if spec.Order >= 7 then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = metal
		sparkles.Parent = gem
	end

	-- Knuckle spikes for the meaner ones.
	if spec.Order >= 4 then
		for i = 0, 3 do
			local z = (-0.36 + i * 0.24) * hand.Z
			local base = Vector3.new(outer + 0.1 * k, bottom + 0.16 * k, z)
			piece(model, "Spike", CYL, Vector3.new(0.22, 0.1, 0.1) * k, CFrame.new(base + Vector3.new(0.1 * k, 0, 0)), tint(metal, 0.2))
			piece(model, "SpikeTip", BALL, Vector3.one * 0.12 * k, CFrame.new(base + Vector3.new(0.22 * k, 0, 0)), if spec.Order >= 8 then gemColor else tint(metal, 0.3), if spec.Order >= 8 then NEON else METAL)
		end
	end

	model.WorldPivot = CFrame.new()
	return model
end

---------------------------------------------------------------------------
-- The bracer, in forearm space
---------------------------------------------------------------------------

local function buildBracer(spec: Spec, arm: Vector3): Model
	local model = newModel("Bracer")
	local metal = spec.Color
	local trim = if spec.Order >= 2 then GOLD else tint(metal, 0.35)
	local k = (arm.X + arm.Z) / 2
	local pad = 0.09 * k
	local bottom = -arm.Y / 2 - 0.02 * k
	local height = arm.Y * 0.72
	local top = bottom + height
	local gemColor = tint(metal, 0.55)

	local bracer = column(model, "Bracer", Vector3.new(arm.X + 2 * pad, height, arm.Z + 2 * pad), CFrame.new(0, (top + bottom) / 2, 0), shade(metal, 0.1), METAL, 0.18 * k)
	for _, y in { bottom + 0.12 * k } do
		column(model, "Band", Vector3.new(arm.X + 2 * pad + 0.06 * k, 0.1 * k, arm.Z + 2 * pad + 0.06 * k), CFrame.new(0, y, 0), trim, METAL, 0.2 * k)
	end
	-- Flared cuff at the top.
	column(model, "Cuff", Vector3.new(arm.X + 2 * pad + 0.22 * k, 0.24 * k, arm.Z + 2 * pad + 0.22 * k), CFrame.new(0, top, 0), metal, METAL, 0.26 * k)
	column(model, "CuffRim", Vector3.new(arm.X + 2 * pad + 0.28 * k, 0.07 * k, arm.Z + 2 * pad + 0.28 * k), CFrame.new(0, top + 0.12 * k, 0), trim, METAL, 0.28 * k)

	local outer = arm.X / 2 + pad
	if spec.Order >= 6 then
		-- Swept-back fins on the outside of the arm.
		for i, y in { 0.15, -0.1 } do
			piece(model, "Fin", BLOCK, Vector3.new(0.3, 0.07, 0.5 - i * 0.12) * k, CFrame.new(outer + 0.12 * k, (top + bottom) / 2 + y * k, 0) * CFrame.Angles(0, 0, 0.45), trim)
		end
	end
	if spec.Order >= 8 then
		-- A crown of gems round the cuff.
		local n = 8
		local r = (arm.X + 2 * pad + 0.2 * k) / 2
		for i = 1, n do
			local angle = i / n * math.pi * 2
			piece(model, "CrownGem", BALL, Vector3.one * 0.17 * k, CFrame.new(math.cos(angle) * r, top + 0.22 * k, math.sin(angle) * r), gemColor, NEON)
		end
	end
	if spec.Order >= 10 then
		-- A glowing ring of beads orbiting the wrist.
		local rings = if spec.Order >= 12 then 2 else 1
		for ring = 1, rings do
			local n = 14
			local r = 0.95 * k + ring * 0.12 * k
			local tilt = CFrame.Angles(if ring == 1 then 0.35 else -0.35, 0, if ring == 1 then 0.2 else -0.25)
			for i = 1, n do
				local angle = i / n * math.pi * 2
				local at = tilt:VectorToWorldSpace(Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r))
				piece(model, "Orbit", BALL, Vector3.one * 0.1 * k, CFrame.new(Vector3.new(0, bottom + 0.1 * k, 0) + at), if ring == 1 then gemColor else Color3.new(1, 1, 1), NEON)
			end
		end
	end

	-- Themes
	if spec.Key == "Lava" then
		local fire = Instance.new("Fire")
		fire.Size = 2
		fire.Heat = 3
		fire.Color = metal
		fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
		fire.Parent = bracer
	elseif spec.Key == "Sky" then
		for _, z in { -0.15, 0.15 } do
			for i = 1, 3 do
				piece(model, "Wing", BALL, Vector3.new(0.06, 0.18, 0.55 - i * 0.1) * k, CFrame.new(outer + 0.08 * k, top - 0.1 * k - i * 0.12 * k, z * k + (if z > 0 then 0.25 else -0.25) * k) * CFrame.Angles(0, 0, -0.5), Color3.new(1, 1, 1), NEON)
			end
		end
	elseif spec.Key == "Blossom" then
		for i = 1, 5 do
			local angle = i / 5 * math.pi * 2
			piece(model, "Petal", BALL, Vector3.new(0.06, 0.16, 0.16) * k, CFrame.new(outer + 0.03 * k, (top + bottom) / 2 + math.sin(angle) * 0.13 * k, math.cos(angle) * 0.13 * k), tint(metal, 0.4))
		end
		piece(model, "PetalMiddle", BALL, Vector3.new(0.08, 0.12, 0.12) * k, CFrame.new(outer + 0.05 * k, (top + bottom) / 2, 0), GOLD, NEON)
	end

	model.WorldPivot = CFrame.new()
	return model
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------

-- The glove (around the hand part's centre) and the bracer (around the
-- forearm part's centre). `armSize` nil skips the bracer.
function GauntletModel.buildWorn(spec: Spec, handSize: Vector3, armSize: Vector3?): (Model, Model?)
	local glove = buildGlove(spec, handSize)
	glove.Name = spec.Key .. "Glove"
	local bracer = if armSize then buildBracer(spec, armSize) else nil
	if bracer then
		bracer.Name = spec.Key .. "Bracer"
	end
	return glove, bracer
end

-- Both pieces on a standard arm, turned so the gem faces -Z, centred on the
-- origin. For pictures and the smithy's rack.
function GauntletModel.build(spec: Spec, scale: number?): Model
	local s = scale or 1
	local hand = GauntletModel.STANDARD_HAND * s
	local arm = GauntletModel.STANDARD_ARM * s
	local model = newModel(spec.Key .. "Gauntlet")
	local glove, bracer = GauntletModel.buildWorn(spec, hand, arm)
	local turn = CFrame.Angles(0, math.pi / 2, 0) -- +X (gem) to -Z
	local middle = (arm.Y - hand.Y) / 4 -- centre the pair on the origin
	local gloveAt = turn * CFrame.new(0, -arm.Y / 2 + middle, 0)
	local bracerAt = turn * CFrame.new(0, hand.Y / 2 + middle, 0)
	local function merge(piece: Model?, at: CFrame)
		if not piece then
			return
		end
		for _, child in piece:GetChildren() do
			if child:IsA("BasePart") then
				child.CFrame = at * child.CFrame
			end
			child.Parent = model
		end
		piece:Destroy()
	end
	merge(glove, gloveAt)
	merge(bracer, bracerAt)
	model.WorldPivot = CFrame.new()
	return model
end

GauntletModel.DARK = DARK

return GauntletModel
