--!strict
--[[
	GauntletModel
	Builds a forged gauntlet as a 3D model: flared cuff, banded bracer,
	armoured hand with knuckle plate and fingers, and a glowing gem. Better
	gauntlets grow knuckle spikes, side fins and a spiked crown on the cuff.

	Used for the picture in the Forge window, the rack in the smithy and the
	gauntlet worn on your hand, so they always match.

	Built round the origin in "hand space": +Y runs up the arm, the fingers
	point down (-Y), and the back of the hand (with the gem) faces -Z.
	Parts come back anchored and walk-through; callers weld them if needed.
]]

export type Spec = {
	Key: string,
	Color: Color3,
	Order: number,
}

local GauntletModel = {}

local GOLD = Color3.fromRGB(255, 205, 90)
local DARK = Color3.fromRGB(40, 36, 44)

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local function tint(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

function GauntletModel.build(spec: Spec, scale: number?): Model
	local s = scale or 1
	local model = Instance.new("Model")
	model.Name = spec.Key .. "Gauntlet"
	local metal = spec.Color
	local trim = if spec.Order >= 2 then GOLD else tint(metal, 0.35)

	local function piece(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size * s
		p.CFrame = CFrame.new(cf.Position * s) * cf.Rotation
		p.Color = color
		p.Material = material or Enum.Material.Metal
		p.Reflectance = if material == Enum.Material.Neon then 0 else 0.12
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
	local upright = CFrame.Angles(0, 0, math.pi / 2) -- cylinders along Y

	-- Cuff and bracer
	local cuff = piece("Cuff", CYL, Vector3.new(0.45, 1.5, 1.5), CFrame.new(0, 1.05, 0) * upright, metal)
	piece("CuffRim", CYL, Vector3.new(0.12, 1.62, 1.62), CFrame.new(0, 1.3, 0) * upright, trim)
	piece("Bracer", CYL, Vector3.new(0.75, 1.25, 1.25), CFrame.new(0, 0.5, 0) * upright, shade(metal, 0.12))
	piece("Band", CYL, Vector3.new(0.12, 1.32, 1.32), CFrame.new(0, 0.62, 0) * upright, trim)
	piece("Band", CYL, Vector3.new(0.12, 1.32, 1.32), CFrame.new(0, 0.25, 0) * upright, trim)

	-- Hand: plate, knuckles, fingers, thumb
	piece("Hand", BLOCK, Vector3.new(1.15, 0.7, 0.72), CFrame.new(0, -0.2, 0), metal)
	piece("BackPlate", BLOCK, Vector3.new(0.95, 0.55, 0.12), CFrame.new(0, -0.18, -0.4), shade(metal, 0.2))
	piece("Knuckles", BLOCK, Vector3.new(1.22, 0.22, 0.8), CFrame.new(0, -0.58, -0.02), trim)
	for index = 0, 3 do
		local x = -0.42 + index * 0.28
		local length = if index == 1 or index == 2 then 0.55 else 0.46
		piece("Finger", BLOCK, Vector3.new(0.22, length, 0.28), CFrame.new(x, -0.7 - length / 2, 0.04) * CFrame.Angles(0.25, 0, 0), shade(metal, 0.05))
		piece("FingerTip", BLOCK, Vector3.new(0.22, 0.12, 0.3), CFrame.new(x, -0.72 - length, 0.12) * CFrame.Angles(0.5, 0, 0), trim)
	end
	piece("Thumb", BLOCK, Vector3.new(0.24, 0.5, 0.28), CFrame.new(-0.66, -0.3, 0.05) * CFrame.Angles(0, 0, -0.5), shade(metal, 0.05))

	-- The gem on the back of the hand
	local gemColor = tint(metal, 0.55)
	local gem = piece("Gem", BLOCK, Vector3.new(0.36, 0.36, 0.2), CFrame.new(0, -0.18, -0.5) * CFrame.Angles(0, 0, math.pi / 4), gemColor, Enum.Material.Neon)
	piece("GemSetting", BLOCK, Vector3.new(0.5, 0.5, 0.1), CFrame.new(0, -0.18, -0.46) * CFrame.Angles(0, 0, math.pi / 4), trim)

	-- Better gauntlets look meaner.
	if spec.Order >= 3 then
		for index = 0, 3 do
			local x = -0.42 + index * 0.28
			local spike = Instance.new("WedgePart")
			spike.Name = "Spike"
			spike.Size = Vector3.new(0.14, 0.3, 0.24) * s
			spike.CFrame = CFrame.new(Vector3.new(x, -0.58, -0.5) * s) * CFrame.Angles(-math.pi / 2, 0, 0)
			spike.Color = tint(metal, 0.2)
			spike.Material = Enum.Material.Metal
			spike.Anchored = true
			spike.CanCollide = false
			spike.CanQuery = false
			spike.CanTouch = false
			spike.Massless = true
			spike.CastShadow = false
			spike:SetAttribute("Decor", true)
			spike.Parent = model
		end
	end
	if spec.Order >= 4 then
		for _, side in { -1, 1 } do
			piece("Fin", BLOCK, Vector3.new(0.1, 0.9, 0.5), CFrame.new(side * 0.8, 0.75, 0) * CFrame.Angles(0, 0, side * -0.35), trim)
		end
	end
	if spec.Order >= 5 then
		for index = 0, 5 do
			local angle = index / 6 * math.pi * 2
			piece("CrownSpike", BALL, Vector3.one * 0.22, CFrame.new(math.cos(angle) * 0.72, 1.42, math.sin(angle) * 0.72), gemColor, Enum.Material.Neon)
		end
	end

	-- Glow and sparkle for the good stuff.
	if spec.Order >= 3 then
		local light = Instance.new("PointLight")
		light.Color = metal
		light.Range = 6
		light.Brightness = 1
		light.Shadows = false
		light.Parent = gem
	end
	if spec.Order >= 4 then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = metal
		sparkles.Parent = gem
	end

	model.PrimaryPart = cuff
	model.WorldPivot = CFrame.new()
	return model
end

-- Size of the finished model (for framing it in a picture).
GauntletModel.HEIGHT = 3
GauntletModel.DARK = DARK

return GauntletModel
