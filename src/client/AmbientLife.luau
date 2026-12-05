--!strict
--[[
	AmbientLife
	Little bits of life round the island, made only on this client:
	butterflies fluttering over the meadows and the Blossom Garden, glowing
	wisps drifting in the Crystal Grove and dragonflies skimming the pond.
	They only animate when the camera is near.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MapLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapLayout"))

type Critter = {
	Body: Part,
	Left: Part?,
	Right: Part?,
	Home: Vector3,
	Radius: number,
	Height: number,
	Speed: number,
	Phase: number,
	Flap: number,
	Wobble: number,
}

local AmbientLife = {}

local NEAR = 160

local critters: { Critter } = {}
local folder: Folder

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = folder
	return p
end

local BUTTERFLY_COLORS = {
	Color3.fromRGB(255, 140, 200),
	Color3.fromRGB(255, 210, 80),
	Color3.fromRGB(130, 200, 255),
	Color3.fromRGB(190, 140, 255),
	Color3.fromRGB(255, 160, 90),
	Color3.fromRGB(140, 240, 170),
}

local function butterfly(home: Vector3, radius: number, index: number)
	local color = BUTTERFLY_COLORS[(index - 1) % #BUTTERFLY_COLORS + 1]
	local body = part("Butterfly", Vector3.new(0.12, 0.12, 0.5), Color3.fromRGB(50, 40, 40), nil, Enum.PartType.Block)
	local left = part("WingL", Vector3.new(0.5, 0.04, 0.6), color, Enum.Material.Neon)
	local right = part("WingR", Vector3.new(0.5, 0.04, 0.6), color, Enum.Material.Neon)
	table.insert(critters, {
		Body = body,
		Left = left,
		Right = right,
		Home = home,
		Radius = radius,
		Height = 2.5 + (index % 3) * 0.8,
		Speed = 0.25 + (index % 5) * 0.05,
		Phase = index * 1.91,
		Flap = 14 + (index % 4) * 2,
		Wobble = 0.8,
	})
end

local function wisp(home: Vector3, radius: number, index: number, color: Color3)
	local body = part("Wisp", Vector3.new(0.35, 0.35, 0.35), color, Enum.Material.Neon, Enum.PartType.Ball)
	body.Transparency = 0.15
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 6
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = body
	table.insert(critters, {
		Body = body,
		Home = home,
		Radius = radius,
		Height = 2 + (index % 4) * 1.1,
		Speed = 0.15 + (index % 3) * 0.05,
		Phase = index * 2.3,
		Flap = 0,
		Wobble = 1.4,
	})
end

local function dragonfly(home: Vector3, radius: number, index: number)
	local body = part("Dragonfly", Vector3.new(0.1, 0.1, 0.8), Color3.fromRGB(40, 170, 200), Enum.Material.Neon)
	local left = part("WingL", Vector3.new(0.7, 0.03, 0.18), Color3.fromRGB(220, 250, 255), Enum.Material.Glass)
	local right = part("WingR", Vector3.new(0.7, 0.03, 0.18), Color3.fromRGB(220, 250, 255), Enum.Material.Glass)
	left.Transparency = 0.4
	right.Transparency = 0.4
	table.insert(critters, {
		Body = body,
		Left = left,
		Right = right,
		Home = home,
		Radius = radius,
		Height = 1.4,
		Speed = 0.5 + (index % 3) * 0.1,
		Phase = index * 3.1,
		Flap = 40,
		Wobble = 0.3,
	})
end

-- Where the critter is at time t: a wandering loop round its home.
local function pathAt(c: Critter, t: number): Vector3
	local a = t * c.Speed + c.Phase
	local r = c.Radius * (0.6 + 0.4 * math.sin(a * 1.7 + c.Phase))
	return c.Home
		+ Vector3.new(math.cos(a) * r, c.Height + math.sin(a * 2.3) * c.Wobble, math.sin(a * 1.3) * r)
end

function AmbientLife.count(): number
	return #critters
end

function AmbientLife.start()
	folder = Instance.new("Folder")
	folder.Name = "AmbientLife"
	folder.Parent = workspace

	local area = MapLayout.AreaByKey
	local garden = area.BlossomGarden
	for i = 1, 8 do
		butterfly(garden.Center, garden.Radius * 0.8, i)
	end
	for i, spot in { Vector3.new(-70, 0, 0), Vector3.new(40, 0, 50), Vector3.new(-30, 0, -60), Vector3.new(70, 0, -30) } do
		butterfly(spot, 14, i + 10)
		butterfly(spot, 10, i + 20)
	end
	local grove = area.CrystalGrove
	for i = 1, 10 do
		wisp(grove.Center, grove.Radius * 0.9, i, if i % 2 == 0 then Color3.fromRGB(200, 150, 255) else Color3.fromRGB(120, 230, 255))
	end
	local pond = MapLayout.POND
	for i = 1, 4 do
		dragonfly(pond.Center, pond.Radius * 0.8, i)
	end

	local t = 0
	RunService.RenderStepped:Connect(function(dt: number)
		t += dt
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		for _, c in critters do
			if (c.Home - eye).Magnitude < NEAR + c.Radius then
				local here = pathAt(c, t)
				local ahead = pathAt(c, t + 0.05)
				local frame = if (ahead - here).Magnitude > 1e-3 then CFrame.lookAt(here, ahead) else CFrame.new(here)
				c.Body.CFrame = frame
				local left, right = c.Left, c.Right
				if left and right then
					local flap = math.sin(t * c.Flap + c.Phase) * 0.9
					local half = left.Size.X / 2
					left.CFrame = frame * CFrame.Angles(0, 0, flap) * CFrame.new(-half, 0, 0)
					right.CFrame = frame * CFrame.Angles(0, 0, -flap) * CFrame.new(half, 0, 0)
				end
			end
		end
	end)
end

return AmbientLife
