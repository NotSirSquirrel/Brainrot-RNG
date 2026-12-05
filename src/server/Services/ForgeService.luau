--!strict
--[[
	ForgeService
	The blacksmith's hut off the west path, and the gauntlets you forge there.

	  Building  a small open-fronted workshop: stone floor, timber walls,
	            roof and chimney, glowing hearth, anvil, weapon rack and the
	            smith himself, with a "Talk" prompt (the client opens the
	            Forge window from it).
	  Forging   ForgeAction("Forge", key) melts down Brainrots to pay
	            (Shared/Forge picks which), spends the materials the recipe
	            needs (MaterialService) and adds the gauntlet to your
	            collection, worn at once.
	  Wearing   ForgeAction("Equip", key) / ("Unequip"). The worn gauntlet's
	            luck goes to RollService gear, and a gauntlet model is welded
	            to your right hand so everyone can see it.

	Everything is checked here; the client only asks. ForgeSync tells the
	client what it owns and wears.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Forge = require(Shared:WaitForChild("Forge"))
local GauntletModel = require(Shared:WaitForChild("GauntletModel"))
local MapLayout = require(Shared:WaitForChild("MapLayout"))
local Materials = require(Shared:WaitForChild("Materials"))
local RateLimit = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("RateLimit"))
local DataService = require(script.Parent.DataService)
local MaterialService = require(script.Parent.MaterialService)
local RollService = require(script.Parent.RollService)

type Gauntlet = Forge.Gauntlet

type State = {
	Owned: { [string]: boolean },
	Equipped: string?,
}

local ForgeService = {}

local STONE = Color3.fromRGB(128, 124, 132)
local DARK_STONE = Color3.fromRGB(86, 82, 90)
local TIMBER = Color3.fromRGB(104, 70, 44)
local PLANK = Color3.fromRGB(150, 108, 70)
local ROOF = Color3.fromRGB(150, 62, 48)
local IRON = Color3.fromRGB(70, 72, 80)
local EMBER = Color3.fromRGB(255, 120, 40)
local SKIN = Color3.fromRGB(214, 160, 120)
local LEATHER = Color3.fromRGB(92, 58, 34)

local states: { [Player]: State } = {}
local actionRemote: RemoteEvent
local syncRemote: RemoteEvent
local forgeFolder: Model?
local muted: { [Player]: boolean } = {}

---------------------------------------------------------------------------
-- Building helpers
---------------------------------------------------------------------------

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Decorations you can walk through (the map checks allow parts marked Decor).
local function deco(p: Part): Part
	p:SetAttribute("Decor", true)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

local function cylinderUp(parent: Instance, name: string, base: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material?): Part
	return part(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		material,
		Enum.PartType.Cylinder
	)
end

local function wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.SmoothPlastic
	w.Parent = parent
	return w
end

---------------------------------------------------------------------------
-- The hut
---------------------------------------------------------------------------

local function buildHut(parent: Instance)
	local spec = MapLayout.FORGE
	local c = spec.Center
	local sx, h, sz = spec.Size.X, spec.Size.Y, spec.Size.Z
	local back = c.Z + sz / 2
	local front = c.Z - sz / 2

	-- Raised stone floor with a step up from the path side.
	part(parent, "Floor", Vector3.new(sx, 1, sz), CFrame.new(c + Vector3.new(0, 0.5, 0)), STONE, Enum.Material.Cobblestone)
	part(parent, "Step", Vector3.new(sx * 0.5, 0.5, 2), CFrame.new(c.X, 0.25, front - 1), DARK_STONE, Enum.Material.Cobblestone)

	-- Back and side walls: plank infill between timber posts.
	part(parent, "BackWall", Vector3.new(sx, h, 1), CFrame.new(c.X, 1 + h / 2, back - 0.5), PLANK, Enum.Material.WoodPlanks)
	for _, side in { -1, 1 } do
		local x = c.X + side * (sx / 2 - 0.5)
		part(parent, "SideWall", Vector3.new(1, h, sz - 4), CFrame.new(x, 1 + h / 2, c.Z + 2), PLANK, Enum.Material.WoodPlanks)
		-- Low wall at the front corners, like a counter.
		part(parent, "Counter", Vector3.new(1, 3, 3), CFrame.new(x, 2.5, front + 1.5), DARK_STONE, Enum.Material.Cobblestone)
	end
	for _, x in { -sx / 2 + 0.6, sx / 2 - 0.6 } do
		for _, z in { front + 0.6, back - 0.6 } do
			part(parent, "Post", Vector3.new(1.2, h + 1, 1.2), CFrame.new(c.X + x, 1 + (h + 1) / 2, z), TIMBER, Enum.Material.Wood)
		end
	end
	part(parent, "Beam", Vector3.new(sx, 1, 1.2), CFrame.new(c.X, h + 1.5, front + 0.6), TIMBER, Enum.Material.Wood)

	-- Pitched roof (two wedges) with overhang, ridge along X.
	local roofRise = 5
	local overhang = 1.5
	local half = sz / 2 + overhang
	for _, side in { -1, 1 } do
		local zMid = c.Z + side * half / 2
		local w = wedge(
			parent,
			"Roof",
			Vector3.new(sx + 2 * overhang, roofRise, half),
			CFrame.new(c.X, h + 2 + roofRise / 2, zMid) * CFrame.Angles(0, if side < 0 then 0 else math.pi, 0),
			ROOF,
			Enum.Material.Slate
		)
		w.CanCollide = true
	end
	-- Gable ends
	for _, side in { -1, 1 } do
		for _, zside in { -1, 1 } do
			wedge(
				parent,
				"Gable",
				Vector3.new(0.6, roofRise, sz / 2),
				CFrame.new(c.X + side * (sx / 2 - 0.3), h + 2 + roofRise / 2, c.Z + zside * sz / 4) * CFrame.Angles(0, if zside < 0 then 0 else math.pi, 0),
				PLANK,
				Enum.Material.WoodPlanks
			)
		end
	end

	-- Chimney above the hearth, smoking.
	local hearth = spec.Hearth
	local chimney = part(parent, "Chimney", Vector3.new(3, h + roofRise + 4, 3), CFrame.new(hearth.X - 1, (h + roofRise + 4) / 2 + 1, back - 1.5), STONE, Enum.Material.Brick)
	local smokeAt = part(parent, "SmokeVent", Vector3.new(2, 0.4, 2), CFrame.new(hearth.X - 1, h + roofRise + 5.2, back - 1.5), DARK_STONE, Enum.Material.Slate)
	deco(smokeAt)
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(170, 170, 175)
	smoke.Opacity = 0.18
	smoke.RiseVelocity = 4
	smoke.Size = 2
	smoke.Parent = smokeAt
	chimney.CastShadow = true

	-- Hearth: stone box with glowing coals and fire.
	part(parent, "Hearth", Vector3.new(5, 3, 4), CFrame.new(hearth.X, 2.5, hearth.Z), DARK_STONE, Enum.Material.Brick)
	local coals = deco(part(parent, "Coals", Vector3.new(4, 0.5, 3), CFrame.new(hearth.X, 4.2, hearth.Z), EMBER, Enum.Material.Neon))
	local fire = Instance.new("Fire")
	fire.Heat = 6
	fire.Size = 4
	fire.Color = EMBER
	fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
	fire.Parent = coals
	local glow = Instance.new("PointLight")
	glow.Color = EMBER
	glow.Range = 18
	glow.Brightness = 2.5
	glow.Parent = coals

	-- Anvil on a stump.
	local anvil = spec.Anvil
	cylinderUp(parent, "Stump", Vector3.new(anvil.X, 1, anvil.Z), 2, 2.4, TIMBER, Enum.Material.Wood)
	part(parent, "AnvilBase", Vector3.new(1.4, 0.8, 1), CFrame.new(anvil.X, 3.4, anvil.Z), IRON, Enum.Material.Metal)
	part(parent, "AnvilTop", Vector3.new(2.6, 0.6, 1.2), CFrame.new(anvil.X, 4.1, anvil.Z), IRON, Enum.Material.Metal)
	wedge(parent, "AnvilHorn", Vector3.new(1, 0.6, 1.2), CFrame.new(anvil.X - 1.8, 4.1, anvil.Z) * CFrame.Angles(0, -math.pi / 2, 0), IRON, Enum.Material.Metal)
	deco(part(parent, "HotIron", Vector3.new(1.2, 0.2, 0.3), CFrame.new(anvil.X + 0.2, 4.5, anvil.Z), EMBER, Enum.Material.Neon))

	-- Weapon rack with a few gauntlets and tools on the wall.
	local rack = spec.Rack
	-- Two shelves, six gauntlets each.
	for shelf = 0, 1 do
		part(parent, "Rack", Vector3.new(9, 0.3, 1), CFrame.new(rack.X - 2.1, 6.9 - shelf * 2.3, back - 1.2), TIMBER, Enum.Material.Wood)
	end
	for index, gauntlet in Forge.GAUNTLETS do
		local column = (index - 1) % 6
		local shelf = (index - 1) // 6
		local shown = GauntletModel.build(gauntlet, 0.75)
		shown.Name = "RackGauntlet"
		shown:PivotTo(CFrame.new(rack.X - 5.85 + column * 1.5, 7.75 - shelf * 2.3, back - 1.5))
		shown.Parent = parent
	end
	part(parent, "Barrel", Vector3.new(2.4, 2.4, 2.4), CFrame.new(rack.X + 1, 2.2, rack.Z - 4) * CFrame.Angles(0, 0, math.pi / 2), TIMBER, Enum.Material.Wood, Enum.PartType.Cylinder)
	local water = deco(part(parent, "QuenchWater", Vector3.new(0.1, 2, 2), CFrame.new(rack.X + 1, 3.42, rack.Z - 4) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(60, 120, 200), Enum.Material.Glass, Enum.PartType.Cylinder))
	water.Transparency = 0.2

	-- Hanging sign over the front.
	local board = part(parent, "SignBoard", Vector3.new(9, 2.2, 0.4), CFrame.new(c.X, h + 0.2, front + 0.2), TIMBER, Enum.Material.Wood)
	deco(board)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.3
	gui.Parent = board
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Text = "⚒ THE FORGE ⚒"
	text.TextColor3 = Color3.fromRGB(255, 210, 120)
	text.TextStrokeTransparency = 0.2
	text.Parent = gui

	-- Lanterns either side of the opening.
	for _, side in { -1, 1 } do
		local lantern = deco(part(parent, "Lantern", Vector3.new(0.8, 1.2, 0.8), CFrame.new(c.X + side * (sx / 2 - 0.6), h - 1, front - 0.3), Color3.fromRGB(255, 210, 120), Enum.Material.Neon))
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 190, 110)
		light.Range = 12
		light.Brightness = 1.2
		light.Parent = lantern
	end
end

---------------------------------------------------------------------------
-- The smith: a chunky blocky character with an apron and a hammer
---------------------------------------------------------------------------

local function buildSmith(parent: Instance): Model
	local spec = MapLayout.FORGE
	local base = Vector3.new(spec.Smith.X, 1, spec.Smith.Z) -- standing on the floor
	-- Faces the anvil and the path (-Z).
	local model = Instance.new("Model")
	model.Name = "Smith"
	local function piece(name: string, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
		local p = part(model, name, size, CFrame.new(base + offset), color, material, shape)
		return p
	end
	for _, side in { -1, 1 } do
		piece("Leg", Vector3.new(0.9, 2.2, 1), Vector3.new(side * 0.55, 1.1, 0), Color3.fromRGB(70, 60, 55))
		piece("Boot", Vector3.new(1, 0.6, 1.3), Vector3.new(side * 0.55, 0.3, -0.15), LEATHER)
	end
	local torso = piece("Torso", Vector3.new(2.4, 2.4, 1.3), Vector3.new(0, 3.4, 0), Color3.fromRGB(170, 60, 50), Enum.Material.Fabric)
	piece("Apron", Vector3.new(2.2, 3.2, 0.15), Vector3.new(0, 2.7, -0.72), LEATHER, Enum.Material.Leather)
	piece("Belt", Vector3.new(2.5, 0.35, 1.4), Vector3.new(0, 2.35, 0), Color3.fromRGB(50, 34, 22), Enum.Material.Leather)
	piece("LeftArm", Vector3.new(0.9, 2.3, 0.9), Vector3.new(-1.65, 3.4, 0), SKIN)
	local head = piece("Head", Vector3.new(1.5, 1.5, 1.5), Vector3.new(0, 5.35, 0), SKIN)
	piece("Beard", Vector3.new(1.55, 1.0, 0.5), Vector3.new(0, 4.9, -0.6), Color3.fromRGB(120, 70, 36))
	piece("Hair", Vector3.new(1.6, 0.35, 1.6), Vector3.new(0, 6.15, 0.05), Color3.fromRGB(120, 70, 36))
	piece("Bandana", Vector3.new(1.62, 0.3, 1.62), Vector3.new(0, 5.85, 0), Color3.fromRGB(40, 90, 160), Enum.Material.Fabric)
	for _, side in { -1, 1 } do
		deco(piece("Eye", Vector3.new(0.2, 0.25, 0.1), Vector3.new(side * 0.32, 5.5, -0.76), Color3.fromRGB(20, 16, 24)))
		deco(piece("Brow", Vector3.new(0.4, 0.12, 0.1), Vector3.new(side * 0.32, 5.75, -0.77), Color3.fromRGB(110, 64, 32)))
	end
	deco(piece("Nose", Vector3.new(0.35, 0.35, 0.3), Vector3.new(0, 5.25, -0.85), Color3.fromRGB(200, 140, 105)))
	-- Hammer arm: the client swings this (shoulder pivot in the "Shoulder" attribute,
	-- turned with the hut in ForgeService.build).
	local arm = Instance.new("Model")
	arm.Name = "HammerArm"
	arm.Parent = model
	local shoulder = base + Vector3.new(1.65, 4.4, 0)
	local upper = part(arm, "RightArm", Vector3.new(0.9, 2.3, 0.9), CFrame.new(shoulder - Vector3.new(0, 1, 0)), SKIN)
	part(arm, "Handle", Vector3.new(0.25, 0.25, 2.2), CFrame.new(shoulder + Vector3.new(0, -2.0, -1.0)), TIMBER, Enum.Material.Wood)
	part(arm, "HammerHead", Vector3.new(0.7, 0.7, 1.1), CFrame.new(shoulder + Vector3.new(0, -2.0, -2.2)) * CFrame.Angles(math.pi / 2, 0, 0), IRON, Enum.Material.Metal)
	arm.PrimaryPart = upper
	arm:SetAttribute("Shoulder", shoulder)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = p.Name == "Torso" or p.Name == "Leg"
			if not p.CanCollide then
				p:SetAttribute("Decor", true)
			end
		end
	end
	model.PrimaryPart = torso

	local nameTag = Instance.new("BillboardGui")
	nameTag.Name = "NameTag"
	nameTag.Size = UDim2.fromOffset(200, 50)
	nameTag.StudsOffset = Vector3.new(0, 2, 0)
	nameTag.AlwaysOnTop = false
	nameTag.MaxDistance = 60
	nameTag.Parent = head
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(1, 0.6)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.Text = "Smith Gronk"
	title.TextColor3 = Color3.fromRGB(255, 210, 120)
	title.TextStrokeTransparency = 0
	title.Parent = nameTag
	local subtitle = title:Clone()
	subtitle.Position = UDim2.fromScale(0, 0.6)
	subtitle.Size = UDim2.fromScale(1, 0.4)
	subtitle.Text = "Gauntlet upgrades"
	subtitle.TextColor3 = Color3.new(1, 1, 1)
	subtitle.Parent = nameTag

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ForgePrompt"
	prompt.ActionText = "Forge gauntlets"
	prompt.ObjectText = "Smith Gronk"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso

	model.Parent = parent
	return model
end

---------------------------------------------------------------------------
-- Gauntlet on the player's hand
---------------------------------------------------------------------------

local function removeWorn(character: Model)
	local old = character:FindFirstChild("WornGauntlet")
	if old then
		old:Destroy()
	end
end

-- Puts `piece` on `part` (offset in the part's space) and welds every bit to it.
local function attach(piece: Model, part: BasePart, offset: CFrame, parent: Instance)
	piece:PivotTo(part.CFrame * offset)
	for _, p in piece:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = part
			weld.Part1 = p
			weld.Parent = p
		end
	end
	piece.Parent = parent
end

local function wear(character: Model, gauntlet: Gauntlet?)
	removeWorn(character)
	character:SetAttribute("Gauntlet", if gauntlet then gauntlet.Key else "")
	if not gauntlet then
		return
	end
	local holder = Instance.new("Model")
	holder.Name = "WornGauntlet"
	local hand = character:FindFirstChild("RightHand")
	local forearm = character:FindFirstChild("RightLowerArm")
	local r6Arm = character:FindFirstChild("Right Arm")
	if hand and hand:IsA("BasePart") then
		-- R15: the glove wraps the hand part, the bracer wraps the forearm.
		local armSize = if forearm and forearm:IsA("BasePart") then forearm.Size else nil
		local glove, bracer = GauntletModel.buildWorn(gauntlet, hand.Size, armSize)
		attach(glove, hand, CFrame.new(), holder)
		if bracer and forearm and forearm:IsA("BasePart") then
			attach(bracer, forearm, CFrame.new(), holder)
		end
	elseif r6Arm and r6Arm:IsA("BasePart") then
		-- R6: one long arm part; the hand is its bottom fifth.
		local size = r6Arm.Size
		local handSize = Vector3.new(size.X, size.Y * 0.2, size.Z)
		local armSize = Vector3.new(size.X, size.Y * 0.45, size.Z)
		local glove, bracer = GauntletModel.buildWorn(gauntlet, handSize, armSize)
		attach(glove, r6Arm, CFrame.new(0, -size.Y / 2 + handSize.Y / 2, 0), holder)
		if bracer then
			attach(bracer, r6Arm, CFrame.new(0, -size.Y / 2 + handSize.Y + armSize.Y / 2, 0), holder)
		end
	else
		holder:Destroy()
		return
	end
	holder.Parent = character
end

---------------------------------------------------------------------------
-- State and actions
---------------------------------------------------------------------------

local function stateFor(player: Player): State
	local state = states[player]
	if not state then
		state = { Owned = {}, Equipped = nil }
		states[player] = state
	end
	return state
end

local function sync(player: Player, message: string?, ok: boolean?)
	if muted[player] then
		return
	end
	local state = stateFor(player)
	local owned = {}
	for key in state.Owned do
		table.insert(owned, key)
	end
	syncRemote:FireClient(player, { Owned = owned, Equipped = state.Equipped, Message = message, Ok = ok })
end

local function applyWorn(player: Player)
	local state = stateFor(player)
	local gauntlet = if state.Equipped then Forge.ByKey[state.Equipped] else nil
	RollService.setGear(player, Forge.GEAR_SLOT, if gauntlet then gauntlet.Luck else nil)
	local character = player.Character
	if character then
		wear(character, gauntlet)
	end
end

local function equip(player: Player, key: string?): (boolean, string?)
	local state = stateFor(player)
	if key ~= nil and not state.Owned[key] then
		return false, "You haven't forged that one yet."
	end
	state.Equipped = key
	applyWorn(player)
	return true, nil
end

-- Melts down Brainrots and gives the gauntlet. Returns ok and a message.
local function forge(player: Player, key: string): (boolean, string)
	local gauntlet = Forge.ByKey[key]
	if not gauntlet then
		return false, "Unknown gauntlet."
	end
	local state = stateFor(player)
	if state.Owned[key] then
		return false, "You already have the " .. gauntlet.Name .. "."
	end
	local profile = RollService.getProfile(player)
	if not profile then
		return false, "Still loading, try again."
	end
	local plan = Forge.payPlan(profile.Inventory, gauntlet.Cost, profile.Equipped)
	if not plan then
		return false, "You need " .. Forge.costText(gauntlet.Cost) .. " Brainrots."
	end
	if not Materials.has(MaterialService.getBag(player), gauntlet.Materials) then
		return false, "You need " .. Materials.costText(gauntlet.Materials) .. ". Explore the map!"
	end
	-- Check every stack is still there before taking anything.
	for id, count in plan do
		if (profile.Inventory[id] or 0) < count then
			return false, "Your Brainrots changed, try again."
		end
	end
	if not MaterialService.spend(player, gauntlet.Materials) then
		return false, "Your materials changed, try again."
	end
	for id, count in plan do
		RollService.consumeBrainrot(player, id, count)
	end
	state.Owned[key] = true
	-- Wear the new one if it's better than what you have on.
	local current = if state.Equipped then Forge.ByKey[state.Equipped] else nil
	if not current or current.Luck < gauntlet.Luck then
		equip(player, key)
	end
	return true, "Forged the " .. gauntlet.Name .. "! +" .. tostring(gauntlet.Luck) .. " luck"
end

local function handleAction(player: Player, action: unknown, key: unknown)
	if not RateLimit.allow(player, "ForgeAction", 3, 5) then
		return
	end
	if action == "Forge" and type(key) == "string" and #key <= 32 then
		local ok, message = forge(player, key)
		sync(player, message, ok)
	elseif action == "Equip" and type(key) == "string" and #key <= 32 then
		local ok, message = equip(player, key)
		sync(player, message, ok)
	elseif action == "Unequip" then
		equip(player, nil)
		sync(player, nil, true)
	elseif action == "Sync" then
		sync(player)
	end
end

---------------------------------------------------------------------------
-- Public API and Studio test hooks
---------------------------------------------------------------------------

function ForgeService.getState(player: Player): State
	return stateFor(player)
end

function ForgeService.getFolder(): Model?
	return forgeFolder
end

local function studioOnly()
	assert(RunService:IsStudio(), "ForgeService test hooks are Studio-only")
end

ForgeService._test = {
	handleAction = function(player: Player, action: unknown, key: unknown)
		studioOnly()
		handleAction(player, action, key)
	end,
	forge = function(player: Player, key: string): (boolean, string)
		studioOnly()
		return forge(player, key)
	end,
	-- Clear a player's gauntlets (returns the old state so tests can restore it).
	reset = function(player: Player): State?
		studioOnly()
		local previous = states[player]
		states[player] = { Owned = {}, Equipped = nil }
		applyWorn(player)
		return previous
	end,
	restore = function(player: Player, state: State?)
		studioOnly()
		if state then
			states[player] = state
		else
			states[player] = nil
		end
		applyWorn(player)
	end,
	mute = function(player: Player, value: boolean)
		studioOnly()
		if value then
			muted[player] = true
		else
			muted[player] = nil
		end
	end,
}

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function ForgeService.build(parent: Instance)
	local f = Instance.new("Model")
	f.Name = "Forge"
	buildHut(f)
	buildSmith(f)
	-- Built facing north; turn the whole hut to face the spawn.
	local center = MapLayout.FORGE.Center
	f.WorldPivot = CFrame.new(center)
	local facing = CFrame.lookAt(center, center + MapLayout.FORGE.Facing)
	f:PivotTo(facing)
	local turn = facing * CFrame.new(center):Inverse()
	local arm = f:FindFirstChild("HammerArm", true)
	if arm then
		local shoulder = arm:GetAttribute("Shoulder")
		if typeof(shoulder) == "Vector3" then
			arm:SetAttribute("ShoulderCFrame", turn * CFrame.new(shoulder))
		end
	end
	f.Parent = parent
	forgeFolder = f
end

function ForgeService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	actionRemote = Instance.new("RemoteEvent")
	actionRemote.Name = "ForgeAction"
	actionRemote.Parent = remotes
	syncRemote = Instance.new("RemoteEvent")
	syncRemote.Name = "ForgeSync"
	syncRemote.Parent = remotes
	actionRemote.OnServerEvent:Connect(handleAction)

	local map = workspace:FindFirstChild("Map") or workspace
	ForgeService.build(map)

	DataService.provide(function(player, data)
		local state = states[player]
		if not state then
			return
		end
		local owned = {}
		for key in state.Owned do
			table.insert(owned, key)
		end
		table.sort(owned)
		data.Forge = { Owned = owned, Equipped = state.Equipped }
	end)

	local function onPlayer(player: Player)
		local saved = DataService.load(player)
		if not saved or not player.Parent then
			return
		end
		local state = stateFor(player)
		for _, key in saved.Forge.Owned do
			state.Owned[key] = true
		end
		state.Equipped = saved.Forge.Equipped
		applyWorn(player)
		sync(player)
		player.CharacterAdded:Connect(function(character)
			-- Wait for the hand to exist before welding.
			character:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.5)
			if character.Parent then
				applyWorn(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		-- Deferred so DataService can take the final snapshot first.
		task.defer(function()
			states[player] = nil
			muted[player] = nil
		end)
	end)
end

return ForgeService
