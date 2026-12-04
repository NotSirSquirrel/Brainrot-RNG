--!strict
--[[
	BrainrotFigure
	Builds a Brainrot's 3D figure from its FigureStyle. Used for the companion
	that floats behind its owner (AuraRenderer) and for the spinning picture
	shown when you roll it (Portrait).

	Real art: put a Model named after the Brainrot's Id in
	ReplicatedStorage.BrainrotModels (assets/BrainrotModels in the repo) and it
	is used instead of the built figure.

	The figure faces -Z, like a character, and is centred on its body.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BrainrotData = require(Shared:WaitForChild("BrainrotData"))
local FigureStyle = require(Shared:WaitForChild("FigureStyle"))

type Brainrot = BrainrotData.Brainrot

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(20, 16, 30)
local GOLD = Color3.fromHex("FFC83D")

local BrainrotFigure = {}

local function newPart(model: Model, name: string, shape: Enum.PartType, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.Parent = model
	return part
end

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

function BrainrotFigure.build(item: Brainrot): Model
	local custom = customModel(item)
	if custom then
		custom.Name = item.Id
		return custom
	end

	local style = FigureStyle.forItem(item)
	local s = style.Size
	local r = s / 2
	local model = Instance.new("Model")
	model.Name = item.Id

	-- Body
	local body: Part
	if style.Body == "Ball" then
		body = newPart(model, "Body", Enum.PartType.Ball, Vector3.one * s, CFrame.new(), style.Color)
	elseif style.Body == "Block" then
		body = newPart(model, "Body", Enum.PartType.Block, Vector3.new(s, s * 0.9, s * 0.8), CFrame.new(), style.Color)
	else
		-- Upright cylinder: a Roblox cylinder's axis is X, so roll it onto Y.
		body = newPart(
			model,
			"Body",
			Enum.PartType.Cylinder,
			Vector3.new(s * 1.1, s * 0.85, s * 0.85),
			CFrame.Angles(0, 0, math.pi / 2),
			style.Color
		)
	end
	model.PrimaryPart = body

	-- Where the front surface is at (x, y), so face parts sit on it.
	local function frontZ(x: number, y: number): number
		if style.Body == "Ball" then
			return -math.sqrt(math.max(r * r - x * x - y * y, 0.01))
		elseif style.Body == "Block" then
			return -s * 0.4
		end
		local radius = s * 0.425
		return -math.sqrt(math.max(radius * radius - x * x, 0.01))
	end
	local top = if style.Body == "Ball" then r elseif style.Body == "Block" then s * 0.45 else s * 0.55
	local bottom = -top

	-- Eyes
	local function eye(x: number, y: number, size: number)
		local z = frontZ(x, y)
		newPart(model, "Eye", Enum.PartType.Ball, Vector3.one * size, CFrame.new(x, y, z + size * 0.15), WHITE)
		newPart(model, "Pupil", Enum.PartType.Ball, Vector3.one * size * 0.5, CFrame.new(x, y - size * 0.05, z - size * 0.3), INK)
	end
	if style.Eyes == 1 then
		eye(0, s * 0.12, s * 0.42)
	else
		eye(-s * 0.2, s * 0.12, s * 0.28)
		eye(s * 0.2, s * 0.12, s * 0.28)
		if style.Eyes == 3 then
			eye(0, s * 0.34, s * 0.2)
		end
	end

	-- Mouth
	local mouthY = -s * 0.17
	local mouthZ = frontZ(0, mouthY)
	if style.Mouth == "Shock" then
		newPart(model, "Mouth", Enum.PartType.Ball, Vector3.new(s * 0.16, s * 0.2, s * 0.08), CFrame.new(0, mouthY, mouthZ), INK)
	else
		local width = if style.Mouth == "Grin" then s * 0.42 else s * 0.28
		local height = if style.Mouth == "Grin" then s * 0.12 else s * 0.06
		newPart(model, "Mouth", Enum.PartType.Block, Vector3.new(width, height, s * 0.06), CFrame.new(0, mouthY, mouthZ), INK)
		if style.Mouth == "Grin" then
			newPart(model, "Teeth", Enum.PartType.Block, Vector3.new(width * 0.8, height * 0.4, s * 0.02), CFrame.new(0, mouthY + height * 0.2, mouthZ - s * 0.035), WHITE)
		end
	end

	-- Limbs
	if style.Legs then
		for _, side in { -1, 1 } do
			newPart(
				model,
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(s * 0.32, s * 0.16, s * 0.16),
				CFrame.new(side * s * 0.2, bottom - s * 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2),
				style.Accent
			)
			newPart(model, "Foot", Enum.PartType.Ball, Vector3.new(s * 0.22, s * 0.12, s * 0.28), CFrame.new(side * s * 0.2, bottom - s * 0.28, -s * 0.04), style.Accent)
		end
	end
	if style.Arms then
		local armX = if style.Body == "Ball" then r else s * 0.5
		for _, side in { -1, 1 } do
			newPart(
				model,
				"Arm",
				Enum.PartType.Ball,
				Vector3.new(s * 0.32, s * 0.16, s * 0.16),
				CFrame.new(side * (armX + s * 0.08), -s * 0.08, 0) * CFrame.Angles(0, 0, side * 0.5),
				style.Accent
			)
		end
	end

	-- Tier accessories
	if style.Antennae then
		for _, side in { -1, 1 } do
			local base = Vector3.new(side * s * 0.18, top, 0)
			local tip = base + Vector3.new(side * s * 0.15, s * 0.4, 0)
			local mid = (base + tip) / 2
			newPart(
				model,
				"Antenna",
				Enum.PartType.Cylinder,
				Vector3.new((tip - base).Magnitude, s * 0.05, s * 0.05),
				CFrame.lookAt(mid, tip) * CFrame.Angles(0, math.pi / 2, 0),
				style.Accent
			)
			newPart(model, "AntennaTip", Enum.PartType.Ball, Vector3.one * s * 0.13, CFrame.new(tip), style.Color, Enum.Material.Neon)
		end
	end
	if style.Crown then
		local crownY = top + s * 0.05
		newPart(
			model,
			"CrownBand",
			Enum.PartType.Cylinder,
			Vector3.new(s * 0.12, s * 0.5, s * 0.5),
			CFrame.new(0, crownY, 0) * CFrame.Angles(0, 0, math.pi / 2),
			GOLD,
			Enum.Material.Metal
		)
		for i = 1, 5 do
			local angle = (i - 1) / 5 * math.pi * 2
			newPart(
				model,
				"CrownSpike",
				Enum.PartType.Block,
				Vector3.new(s * 0.08, s * 0.22, s * 0.08),
				CFrame.new(math.cos(angle) * s * 0.2, crownY + s * 0.14, math.sin(angle) * s * 0.2) * CFrame.Angles(0, angle, 0.2),
				GOLD,
				Enum.Material.Metal
			)
		end
	end
	if style.Halo then
		for i = 1, 10 do
			local angle = (i - 1) / 10 * math.pi * 2
			newPart(
				model,
				"Halo",
				Enum.PartType.Ball,
				Vector3.one * s * 0.12,
				CFrame.new(math.cos(angle) * s * 0.32, top + s * 0.3, math.sin(angle) * s * 0.32),
				WHITE,
				Enum.Material.Neon
			)
		end
	end
	if style.Wings then
		for _, side in { -1, 1 } do
			local wing = newPart(
				model,
				"Wing",
				Enum.PartType.Block,
				Vector3.new(s * 0.8, s * 0.45, s * 0.05),
				CFrame.new(side * s * 0.62, s * 0.18, s * 0.3) * CFrame.Angles(0, side * 0.5, side * 0.35),
				style.Color,
				Enum.Material.Neon
			)
			wing.Transparency = 0.3
		end
	end
	if style.Shell then
		local shell = newPart(model, "Shell", Enum.PartType.Ball, Vector3.one * s * 1.35, CFrame.new(), style.Color, Enum.Material.ForceField)
		shell.Transparency = 0.2
	end
	if style.Glow then
		local light = Instance.new("PointLight")
		light.Color = style.Color
		light.Range = s * 4
		light.Brightness = 1.2
		light.Shadows = false
		light.Parent = body
	end

	return model
end

return BrainrotFigure
