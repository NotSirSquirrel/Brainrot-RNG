--!strict
--[[
	MaterialService
	The materials lying around the map (Shared/Materials) and how many of
	each every player has collected.

	  Pickups   a glowing floating thing at every spot, in Map.Materials.
	            Walk into it to collect it. It then grows back for you after
	            its respawn time; other players still see theirs.
	  Bag       material key -> count, saved with the rest of your progress
	            and spent by ForgeService on gauntlet recipes.

	The server decides everything: the touch must be close to the spot and
	the spot must have grown back. MaterialSync tells the client your bag and
	which spots are still growing back (the client hides those).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Materials = require(Shared:WaitForChild("Materials"))
local DataService = require(script.Parent.DataService)

type Bag = Materials.Bag
type Spot = Materials.Spot

type State = {
	Bag: Bag,
	Collected: { [string]: number }, -- spot id -> os.clock() when collected
}

local MaterialService = {}

local REACH = 9 -- how far from the spot your character may be when it touches

local states: { [Player]: State } = {}
local syncRemote: RemoteEvent

---------------------------------------------------------------------------
-- Pickups
---------------------------------------------------------------------------

local function piece(model: Model, name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Decor", true)
	p.Parent = model
	return p
end

local BALL = Enum.PartType.Ball
local BLOCK = Enum.PartType.Block
local CYL = Enum.PartType.Cylinder
local NEON = Enum.Material.Neon

-- The look of each material, built round `c`.
local function decorate(model: Model, material: Materials.Material, c: Vector3)
	local color = material.Color
	local look = material.Look
	local light = color:Lerp(Color3.new(1, 1, 1), 0.45)
	if look == "Scrap" then
		piece(model, "Gear", CYL, Vector3.new(0.3, 1.3, 1.3), CFrame.new(c) * CFrame.Angles(0, math.pi / 2, 0), color, Enum.Material.Metal)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			piece(model, "Tooth", BLOCK, Vector3.new(0.3, 0.3, 0.3), CFrame.new(c + Vector3.new(math.cos(a) * 0.72, math.sin(a) * 0.72, 0)) * CFrame.Angles(0, 0, a), color, Enum.Material.Metal)
		end
		piece(model, "Bolt", CYL, Vector3.new(0.4, 0.4, 0.4), CFrame.new(c) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(110, 114, 124), Enum.Material.Metal)
	elseif look == "Petal" then
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			piece(model, "Petal", BALL, Vector3.new(0.5, 0.5, 0.5), CFrame.new(c + Vector3.new(math.cos(a) * 0.38, math.sin(a) * 0.38, 0)), color)
		end
		piece(model, "Middle", BALL, Vector3.one * 0.36, CFrame.new(c + Vector3.new(0, 0, -0.1)), Color3.fromRGB(255, 230, 120), NEON)
	elseif look == "Corn" then
		piece(model, "Cob", BALL, Vector3.new(0.6, 1.3, 0.6), CFrame.new(c), color)
		-- Parts can't be stretched balls on the server without a mesh, so stack kernels.
		for i = 0, 2 do
			piece(model, "Kernels", BALL, Vector3.one * 0.62, CFrame.new(c + Vector3.new(0, -0.35 + i * 0.35, 0)), color)
		end
		for _, side in { -1, 1 } do
			piece(model, "Husk", BLOCK, Vector3.new(0.15, 0.9, 0.4), CFrame.new(c + Vector3.new(side * 0.3, -0.35, 0)) * CFrame.Angles(0, 0, side * 0.35), Color3.fromRGB(110, 190, 80))
		end
	elseif look == "Shard" or look == "Glass" or look == "Gem" then
		local tall = if look == "Shard" then 1.5 else 0.9
		local glass = if look == "Gem" then NEON else Enum.Material.Glass
		piece(model, "Crystal", BLOCK, Vector3.new(0.6, tall, 0.6), CFrame.new(c) * CFrame.Angles(0, math.pi / 4, 0.25), color, glass).Transparency = if look == "Gem" then 0 else 0.15
		piece(model, "Core", BALL, Vector3.one * 0.4, CFrame.new(c), light, NEON)
		if look == "Shard" then
			piece(model, "Crystal", BLOCK, Vector3.new(0.35, 0.9, 0.35), CFrame.new(c + Vector3.new(0.4, -0.2, 0)) * CFrame.Angles(0, 0.3, -0.5), color, glass)
		end
	elseif look == "Ember" then
		piece(model, "Rock", BALL, Vector3.one * 1.0, CFrame.new(c), Color3.fromRGB(60, 40, 36), Enum.Material.Basalt)
		for i = 0, 3 do
			local a = i / 4 * math.pi * 2
			piece(model, "Glow", BALL, Vector3.one * 0.42, CFrame.new(c + Vector3.new(math.cos(a) * 0.35, 0.2, math.sin(a) * 0.35)), color, NEON)
		end
		local fire = Instance.new("Fire")
		fire.Size = 2
		fire.Heat = 4
		fire.Color = color
		fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
		fire.Parent = model.PrimaryPart
	elseif look == "Star" then
		piece(model, "Star", BALL, Vector3.one * 0.6, CFrame.new(c), color, NEON)
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2 + math.pi / 2
			piece(model, "Point", BLOCK, Vector3.new(0.3, 0.6, 0.25), CFrame.new(c + Vector3.new(math.cos(a) * 0.45, math.sin(a) * 0.45, 0)) * CFrame.Angles(0, 0, a - math.pi / 2), color, NEON)
		end
	elseif look == "Feather" then
		piece(model, "Quill", CYL, Vector3.new(1.5, 0.08, 0.08), CFrame.new(c) * CFrame.Angles(0, 0, math.pi / 2 - 0.3), Color3.new(1, 1, 1))
		for i = -2, 2 do
			piece(model, "Vane", BALL, Vector3.new(0.5, 0.4, 0.12), CFrame.new(c + Vector3.new(-i * 0.09 + 0.12, i * 0.28, 0)), if i % 2 == 0 then color else light)
		end
	else -- Coin
		piece(model, "Coin", CYL, Vector3.new(0.18, 1.2, 1.2), CFrame.new(c) * CFrame.Angles(0, math.pi / 2, 0), color, Enum.Material.Metal)
		piece(model, "Shine", CYL, Vector3.new(0.2, 0.7, 0.7), CFrame.new(c) * CFrame.Angles(0, math.pi / 2, 0), light, NEON)
	end
	-- A soft glow so you can spot it from afar.
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = 8
	glow.Brightness = 1.2
	glow.Shadows = false
	glow.Parent = model.PrimaryPart
	if material.Order >= 6 then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = color
		sparkles.Parent = model.PrimaryPart
	end
end

local function buildPickup(parent: Instance, spot: Spot): Model?
	local material = Materials.ByKey[spot.Material]
	if not material then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = spot.Id
	model:SetAttribute("SpotId", spot.Id)
	model:SetAttribute("Material", spot.Material)
	-- The invisible ball you walk into.
	local hitbox = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Shape = Enum.PartType.Ball
	hitbox.Size = Vector3.one * 4
	hitbox.CFrame = CFrame.new(spot.Position)
	hitbox.Transparency = 1
	hitbox.Anchored = true
	hitbox.CanCollide = false
	hitbox.CanQuery = false
	hitbox.CanTouch = true
	hitbox:SetAttribute("Decor", true)
	hitbox.Parent = model
	model.PrimaryPart = hitbox
	decorate(model, material, spot.Position)
	model.Parent = parent
	return model
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

local function stateFor(player: Player): State
	local state = states[player]
	if not state then
		state = { Bag = {}, Collected = {} }
		states[player] = state
	end
	return state
end

local function sync(player: Player, picked: { Key: string, Amount: number, Spot: string }?)
	local state = stateFor(player)
	local now = os.clock()
	local cooldowns: { [string]: number } = {}
	for id, at in state.Collected do
		local spot = Materials.SpotById[id]
		local left = if spot then Materials.cooldownLeft(spot, at, now) else 0
		if left > 0 then
			cooldowns[id] = left
		else
			state.Collected[id] = nil
		end
	end
	syncRemote:FireClient(player, { Bag = state.Bag, Cooldowns = cooldowns, Picked = picked })
end

local function collect(player: Player, spot: Spot)
	if not DataService.isLoaded(player) then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) or (root.Position - spot.Position).Magnitude > REACH then
		return
	end
	local state = stateFor(player)
	if Materials.cooldownLeft(spot, state.Collected[spot.Id], os.clock()) > 0 then
		return
	end
	state.Collected[spot.Id] = os.clock()
	state.Bag[spot.Material] = math.min(Materials.MAX, (state.Bag[spot.Material] or 0) + 1)
	sync(player, { Key = spot.Material, Amount = 1, Spot = spot.Id })
end

---------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------

function MaterialService.getBag(player: Player): Bag
	return stateFor(player).Bag
end

-- Takes `cost` from the bag. Returns false (and takes nothing) if short.
function MaterialService.spend(player: Player, cost: Bag?): boolean
	local state = stateFor(player)
	if not Materials.has(state.Bag, cost) then
		return false
	end
	if cost then
		for key, n in cost do
			local left = (state.Bag[key] or 0) - n
			if left > 0 then
				state.Bag[key] = left
			else
				(state.Bag :: any)[key] = nil
			end
		end
		sync(player)
	end
	return true
end

-- Adds `gift` to the bag (daily rewards, playtime gifts), capped at MAX.
function MaterialService.give(player: Player, gift: Bag?)
	if not gift then
		return
	end
	local state = stateFor(player)
	for key, n in gift do
		if Materials.ByKey[key] and type(n) == "number" and n > 0 then
			state.Bag[key] = math.min(Materials.MAX, (state.Bag[key] or 0) + math.floor(n))
		end
	end
	sync(player)
end

MaterialService._test = {
	-- Studio checks: swap in a test bag; returns the real one to put back.
	swapBag = function(player: Player, bag: Bag): Bag
		assert(RunService:IsStudio(), "MaterialService test hooks are Studio-only")
		local state = stateFor(player)
		local old = state.Bag
		state.Bag = bag
		return old
	end,
}

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function MaterialService.build(parent: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Materials"
	for _, spot in Materials.SPOTS do
		local model = buildPickup(folder, spot)
		local hitbox = model and model.PrimaryPart
		if hitbox then
			hitbox.Touched:Connect(function(hit: BasePart)
				local character = hit.Parent
				local player = if character then Players:GetPlayerFromCharacter(character) else nil
				if player then
					collect(player, spot)
				end
			end)
		end
	end
	folder.Parent = parent
	return folder
end

function MaterialService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	syncRemote = Instance.new("RemoteEvent")
	syncRemote.Name = "MaterialSync"
	syncRemote.Parent = remotes

	local map = workspace:FindFirstChild("Map") or workspace
	MaterialService.build(map)

	DataService.provide(function(player, data)
		local state = states[player]
		if state then
			data.Materials = table.clone(state.Bag)
		end
	end)

	local function onPlayer(player: Player)
		local saved = DataService.load(player)
		if not saved or not player.Parent then
			return
		end
		local state = stateFor(player)
		state.Bag = table.clone(saved.Materials)
		sync(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		-- Deferred so DataService can take the final snapshot first.
		task.defer(function()
			states[player] = nil
		end)
	end)
end

return MaterialService
