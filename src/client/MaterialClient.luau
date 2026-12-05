--!strict
--[[
	MaterialClient
	Makes the materials on the map feel alive: they bob and turn, the ones
	you've already taken vanish (just for you) until they grow back, and you
	get a "+1 Crystal Shard" pop when you collect one. The server decides
	everything (MaterialService); this only shows it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Materials = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Materials"))
local UIKit = require(script.Parent.UIKit)

type Pickup = {
	Model: Model,
	Center: Vector3,
	Parts: { [BasePart]: CFrame }, -- offset from the centre
	Effects: { Instance },
	Hidden: boolean,
	Phase: number,
}

local MaterialClient = {}

local NEAR = 140 -- only animate pickups this close to the camera

local pickups: { [string]: Pickup } = {}
local readyAt: { [string]: number } = {} -- spot id -> os.clock() when it grows back
local bag: Materials.Bag = {}
local listeners: { (Materials.Bag) -> () } = {}
local popupGui: ScreenGui? = nil

local function setHidden(pickup: Pickup, hidden: boolean)
	if pickup.Hidden == hidden then
		return
	end
	pickup.Hidden = hidden
	for p in pickup.Parts do
		p.LocalTransparencyModifier = if hidden then 1 else 0
	end
	for _, effect in pickup.Effects do
		if effect:IsA("Light") or effect:IsA("Fire") or effect:IsA("Sparkles") then
			(effect :: any).Enabled = not hidden
		end
	end
end

local function register(model: Model)
	local id = model:GetAttribute("SpotId")
	local spot = if type(id) == "string" then Materials.SpotById[id] else nil
	if not spot then
		return
	end
	local parts: { [BasePart]: CFrame } = {}
	local effects: { Instance } = {}
	local center = CFrame.new(spot.Position)
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") and child.Name ~= "Hitbox" then
			parts[child] = center:ToObjectSpace(child.CFrame)
		elseif child:IsA("Light") or child:IsA("Fire") or child:IsA("Sparkles") then
			table.insert(effects, child)
		end
	end
	local pickup: Pickup = { Model = model, Center = spot.Position, Parts = parts, Effects = effects, Hidden = false, Phase = (#spot.Id % 7) * 0.9 }
	pickups[spot.Id] = pickup
	if (readyAt[spot.Id] or 0) > os.clock() then
		setHidden(pickup, true)
	end
end

local function popup(text: string, color: Color3)
	local gui = popupGui
	if not gui then
		return
	end
	local label = UIKit.make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.62),
		Size = UDim2.fromOffset(420, 44),
		BackgroundTransparency = 1,
		Font = UIKit.FONT_DISPLAY,
		Text = text,
		TextSize = 30,
		TextColor3 = color,
		Parent = gui,
	})
	UIKit.textStroke(label, Color3.fromRGB(14, 8, 30), 2.5, 0)
	UIKit.tween(label, 1.4, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	task.delay(0.9, function()
		UIKit.tween(label, 0.5, { TextTransparency = 1 })
	end)
	task.delay(1.5, function()
		label:Destroy()
	end)
end

function MaterialClient.getBag(): Materials.Bag
	return bag
end

-- Called with the bag whenever it changes (the Forge window shows it).
function MaterialClient.onChanged(callback: (Materials.Bag) -> ())
	table.insert(listeners, callback)
	callback(bag)
end

function MaterialClient.start(remotes: Folder)
	popupGui = UIKit.make("ScreenGui", {
		Name = "MaterialPopups",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 45,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	}) :: ScreenGui

	task.spawn(function()
		local sync = remotes:WaitForChild("MaterialSync") :: RemoteEvent
		sync.OnClientEvent:Connect(function(data: any)
			if type(data) ~= "table" then
				return
			end
			if type(data.Bag) == "table" then
				bag = {}
				for key, n in data.Bag do
					if type(key) == "string" and type(n) == "number" then
						bag[key] = n
					end
				end
			end
			if type(data.Cooldowns) == "table" then
				local now = os.clock()
				for id, left in data.Cooldowns do
					if type(id) == "string" and type(left) == "number" then
						readyAt[id] = now + left
						local pickup = pickups[id]
						if pickup then
							setHidden(pickup, true)
						end
					end
				end
			end
			local picked = data.Picked
			if type(picked) == "table" and type(picked.Key) == "string" then
				local material = Materials.ByKey[picked.Key]
				if material then
					popup(string.format("+%d %s  (%d)", tonumber(picked.Amount) or 1, material.Name, bag[picked.Key] or 0), material.Color)
				end
			end
			for _, callback in listeners do
				callback(bag)
			end
		end)
	end)

	task.spawn(function()
		local map = workspace:WaitForChild("Map", 60)
		local folder = map and map:WaitForChild("Materials", 60)
		if not folder then
			return
		end
		for _, child in folder:GetChildren() do
			if child:IsA("Model") then
				register(child)
			end
		end
		folder.ChildAdded:Connect(function(child)
			if child:IsA("Model") then
				task.wait()
				register(child)
			end
		end)
	end)

	local t = 0
	RunService.RenderStepped:Connect(function(dt: number)
		t += dt
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local now = os.clock()
		for id, pickup in pickups do
			if pickup.Hidden and (readyAt[id] or 0) <= now then
				readyAt[id] = nil
				setHidden(pickup, false)
			end
			if not pickup.Hidden and (pickup.Center - eye).Magnitude < NEAR then
				local pose = CFrame.new(pickup.Center + Vector3.new(0, math.sin(t * 2 + pickup.Phase) * 0.35, 0)) * CFrame.Angles(0, t * 1.4 + pickup.Phase, 0)
				for p, offset in pickup.Parts do
					p.CFrame = pose * offset
				end
			end
		end
	end)
end

return MaterialClient
