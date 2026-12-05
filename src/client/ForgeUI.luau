--!strict
--[[
	ForgeUI
	The blacksmith's window, opened by talking to Smith Gronk at the Forge.
	Your materials along the top, then a scrolling list with one row per
	gauntlet: its colour, luck, price in Brainrots and in materials found
	round the map (green when you have enough, red when short), and a
	Forge / Wear / Worn button. The server decides
	everything (ForgeAction / ForgeSync); this only shows it.

	Also animates the smith: he hammers the anvil and sparks fly.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Forge = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Forge"))
local GauntletModel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GauntletModel"))
local Materials = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Materials"))
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local INK = Color3.fromRGB(14, 8, 30)
local WHITE = Color3.new(1, 1, 1)
local EMBER = Color3.fromRGB(255, 140, 60)
local OK_COLOR = Color3.fromHex("5CFF9D")
local SHORT_COLOR = Color3.fromRGB(255, 110, 110)

local PANEL_SIZE = Vector2.new(600, 580)
local ROW_HEIGHT = 96
local PICTURE = 70

type Row = {
	Gauntlet: Forge.Gauntlet,
	Frame: any,
	Cost: TextLabel,
	MaterialCost: TextLabel,
	Button: TextButton,
	ButtonGradient: UIGradient,
	Stroke: UIStroke,
}

local ForgeUI = {}

local gui: any
local dim: any
local panel: any
local panelScale: UIScale
local toast: any
local rows: { [string]: Row } = {}
local isOpen = false
local owned: { [string]: boolean } = {}
local equipped: string? = nil
local inventory: { [string]: number } = {}
local equippedBrainrot: string? = nil
local bag: Materials.Bag = {}
local chips: { [string]: TextLabel } = {}
local actionRemote: RemoteEvent? = nil
local previews: { Model } = {}

ForgeUI.fitScale = 1

local function send(action: string, key: string?)
	if actionRemote then
		actionRemote:FireServer(action, key)
	end
end

local function showToast(text: string, color: Color3)
	toast.Text = text
	toast.TextColor3 = color
	toast.TextTransparency = 0
	task.delay(2.6, function()
		if toast.Text == text then
			UIKit.tween(toast, 0.5, { TextTransparency = 1 })
		end
	end)
end

local function setButton(row: Row, text: string, color: Color3, active: boolean)
	row.Button.Text = text
	row.ButtonGradient.Color = ColorSequence.new(UIKit.lighten(color, 0.2), UIKit.darken(color, 0.25))
	row.Button.AutoButtonColor = active
end

local function render()
	local counts = Forge.countByTier(inventory, equippedBrainrot)
	for key, row in rows do
		local gauntlet = row.Gauntlet
		-- Price, each tier green or red depending on what you have.
		local parts: { string } = {}
		for _, tier in Forge.TIER_ORDER do
			local need = gauntlet.Cost[tier]
			if need then
				local have = counts[tier] or 0
				local color = if have >= need then OK_COLOR else SHORT_COLOR
				table.insert(parts, string.format('<font color="#%s">%d/%d %s</font>', color:ToHex(), math.min(have, need), need, tier))
			end
		end
		row.Cost.Text = table.concat(parts, "  ")
		local needs: { string } = {}
		if gauntlet.Materials then
			for _, material in Materials.LIST do
				local need = gauntlet.Materials[material.Key]
				if need then
					local have = bag[material.Key] or 0
					local color = if have >= need then OK_COLOR else SHORT_COLOR
					table.insert(needs, string.format('<font color="#%s">%d/%d %s</font>', color:ToHex(), math.min(have, need), need, material.Name))
				end
			end
		end
		row.MaterialCost.Text = table.concat(needs, "  ")
		if equipped == key then
			setButton(row, "WORN", OK_COLOR, true)
			row.Stroke.Color = OK_COLOR
		elseif owned[key] then
			setButton(row, "WEAR", gauntlet.Color, true)
			row.Stroke.Color = gauntlet.Color
		elseif Forge.canForge(inventory, bag, gauntlet, equippedBrainrot) then
			setButton(row, "FORGE", EMBER, true)
			row.Stroke.Color = EMBER
		else
			setButton(row, "FORGE", Color3.fromRGB(80, 76, 104), false)
			row.Stroke.Color = Color3.fromRGB(70, 66, 96)
		end
	end
	for key, chip in chips do
		local material = Materials.ByKey[key]
		chip.Text = string.format("%s  %d", material.Name, bag[key] or 0)
		chip.TextTransparency = if (bag[key] or 0) > 0 then 0 else 0.45
	end
end

local function buildRow(parent: Instance, gauntlet: Forge.Gauntlet)
	local frame = make("Frame", {
		Name = gauntlet.Key,
		LayoutOrder = gauntlet.Order,
		Size = UDim2.new(1, -10, 0, ROW_HEIGHT),
		BackgroundColor3 = WHITE,
		ZIndex = 3,
		Parent = parent,
	})
	UIKit.corner(frame, UDim.new(0, 12))
	UIKit.gradient(frame, Color3.fromRGB(46, 38, 70), Color3.fromRGB(26, 20, 42), 90)
	local stroke = UIKit.stroke(frame, gauntlet.Color, 2, 0.15)

	-- 3D picture of the gauntlet on a glowing tile (it turns slowly while the window is open).
	local tile = make("Frame", {
		Name = "Picture",
		Position = UDim2.fromOffset(8, (ROW_HEIGHT - PICTURE) / 2),
		Size = UDim2.fromOffset(PICTURE, PICTURE),
		BackgroundColor3 = WHITE,
		ZIndex = 4,
		Parent = frame,
	})
	UIKit.corner(tile, UDim.new(0, 12))
	UIKit.gradient(tile, UIKit.darken(gauntlet.Color, 0.45), Color3.fromRGB(16, 12, 26), 90)
	UIKit.stroke(tile, gauntlet.Color, 1.5, 0.3)
	local viewport = make("ViewportFrame", {
		Name = "Preview",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Ambient = Color3.fromRGB(150, 140, 170),
		LightColor = WHITE,
		LightDirection = Vector3.new(-0.5, -0.8, 0.6),
		ZIndex = 5,
		Parent = tile,
	})
	local camera = make("Camera", { FieldOfView = 30, Parent = viewport })
	viewport.CurrentCamera = camera
	local model = GauntletModel.build(gauntlet, 1)
	model.Parent = viewport
	local _, extents = model:GetBoundingBox()
	local radius = extents.Magnitude / 2
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.2, -radius / math.tan(math.rad(15)) * 1.05), Vector3.new(0, 0.1, 0))
	table.insert(previews, model)

	local name = make("TextLabel", {
		Name = "GauntletName",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(PICTURE + 20, 10),
		Size = UDim2.new(1, -(PICTURE + 150), 0, 26),
		Font = UIKit.FONT_DISPLAY,
		Text = gauntlet.Name .. "  +" .. tostring(gauntlet.Luck) .. " luck",
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = frame,
	})
	UIKit.gradient(name, UIKit.lighten(gauntlet.Color, 0.6), gauntlet.Color, 90)
	UIKit.textStroke(name, INK, 2, 0)
	make("UITextSizeConstraint", { MaxTextSize = 22, Parent = name })
	name.TextScaled = true

	local cost = make("TextLabel", {
		Name = "Cost",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(PICTURE + 20, 42),
		Size = UDim2.new(1, -(PICTURE + 150), 0, 20),
		Font = UIKit.FONT_BODY,
		RichText = true,
		Text = "",
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = frame,
	})
	make("UITextSizeConstraint", { MaxTextSize = 14, Parent = cost })
	cost.TextScaled = true
	local materialCost = cost:Clone()
	materialCost.Name = "MaterialCost"
	materialCost.Position = UDim2.fromOffset(PICTURE + 20, 64)
	materialCost.Size = UDim2.new(1, -(PICTURE + 150), 0, 28)
	materialCost.TextWrapped = true
	materialCost.TextYAlignment = Enum.TextYAlignment.Top
	materialCost.Parent = frame

	local button = make("TextButton", {
		Name = "Action",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(110, 42),
		BackgroundColor3 = WHITE,
		Font = UIKit.FONT_DISPLAY,
		Text = "",
		TextSize = 20,
		TextColor3 = WHITE,
		ZIndex = 5,
		Parent = frame,
	})
	UIKit.corner(button, UDim.new(0, 10))
	UIKit.textStroke(button, INK, 1.5, 0.2)
	local buttonGradient = UIKit.gradient(button, WHITE, WHITE, 90)
	UIKit.pressable(button, make("UIScale", { Parent = button }))

	local row: Row = {
		Gauntlet = gauntlet,
		Frame = frame,
		Cost = cost,
		MaterialCost = materialCost,
		Button = button,
		ButtonGradient = buttonGradient,
		Stroke = stroke,
	}
	rows[gauntlet.Key] = row

	button.Activated:Connect(function()
		if equipped == gauntlet.Key then
			send("Unequip")
		elseif owned[gauntlet.Key] then
			send("Equip", gauntlet.Key)
		elseif Forge.canForge(inventory, bag, gauntlet, equippedBrainrot) then
			send("Forge", gauntlet.Key)
		elseif not Forge.canAfford(inventory, gauntlet.Cost, equippedBrainrot) then
			showToast("Roll more Brainrots: " .. Forge.costText(gauntlet.Cost), SHORT_COLOR)
		else
			-- Say where to find the first missing material.
			for _, material in Materials.LIST do
				local need = gauntlet.Materials and gauntlet.Materials[material.Key]
				if need and (bag[material.Key] or 0) < need then
					showToast(string.format("Need %d more %s: %s", need - (bag[material.Key] or 0), material.Name, material.Where), SHORT_COLOR)
					break
				end
			end
		end
	end)
end

local function build()
	gui = make("ScreenGui", {
		Name = "ForgeWindow",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 40,
		Enabled = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	dim = make("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Parent = gui,
	})
	dim.Activated:Connect(function()
		ForgeUI.close()
	end)

	local holder, surface = UIKit.card(gui, UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y), UDim2.fromScale(0.5, 0.5))
	holder.ZIndex = 5
	panel = holder
	panelScale = holder.Scale
	surface.BackgroundColor3 = WHITE
	UIKit.gradient(surface, Color3.fromRGB(54, 32, 26), Color3.fromRGB(22, 12, 14), 90)
	UIKit.stroke(surface, EMBER, 2.5, 0.1)

	local title = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(22, 12),
		Size = UDim2.new(1, -90, 0, 36),
		Font = UIKit.FONT_DISPLAY,
		Text = "THE FORGE",
		TextSize = 34,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = surface,
	})
	local titleGradient = UIKit.gradient(title, Color3.fromHex("FFE08A"), Color3.fromHex("FF5A1F"), 90)
	UIKit.textStroke(title, INK, 3, 0)
	UIKit.flowGradient(titleGradient, 0.5)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(22, 48),
		Size = UDim2.new(1, -44, 0, 18),
		Font = UIKit.FONT_BODY,
		Text = "\"Bring me Brainrots and stuff from round the island.\" Spends your commonest first.",
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(240, 210, 190),
		ZIndex = 4,
		Parent = surface,
	})

	local close = make("TextButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 12),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = Color3.fromHex("FF5A5A"),
		Font = UIKit.FONT_DISPLAY,
		Text = "X",
		TextSize = 22,
		TextColor3 = WHITE,
		ZIndex = 6,
		Parent = surface,
	})
	UIKit.round(close)
	UIKit.stroke(close, INK, 2, 0.2)
	UIKit.pressable(close, make("UIScale", { Parent = close }))
	close.Activated:Connect(function()
		ForgeUI.close()
	end)

	-- Your materials: two rows of chips.
	local chipBox = make("Frame", {
		Name = "Materials",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(18, 72),
		Size = UDim2.new(1, -36, 0, 50),
		ZIndex = 3,
		Parent = surface,
	})
	make("UIGridLayout", {
		CellSize = UDim2.new(0.2, -4, 0, 22),
		CellPadding = UDim2.fromOffset(4, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = chipBox,
	})
	for _, material in Materials.LIST do
		local chip = make("TextLabel", {
			Name = material.Key,
			LayoutOrder = material.Order,
			BackgroundColor3 = UIKit.darken(material.Color, 0.55),
			Font = UIKit.FONT_BODY,
			Text = material.Name,
			TextSize = 12,
			TextColor3 = UIKit.lighten(material.Color, 0.5),
			ZIndex = 4,
			Parent = chipBox,
		})
		chip.TextScaled = true
		make("UITextSizeConstraint", { MaxTextSize = 12, Parent = chip })
		make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), Parent = chip })
		UIKit.corner(chip, UDim.new(0, 6))
		UIKit.stroke(chip, material.Color, 1, 0.3)
		chips[material.Key] = chip
	end

	local list = make("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(18, 130),
		Size = UDim2.new(1, -30, 1, -144),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = EMBER,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 3,
		Parent = surface,
	})
	make("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = list,
	})
	for _, gauntlet in Forge.GAUNTLETS do
		buildRow(list, gauntlet)
	end

	toast = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 10),
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Font = UIKit.FONT_DISPLAY,
		Text = "",
		TextSize = 22,
		TextColor3 = WHITE,
		TextTransparency = 1,
		ZIndex = 8,
		Parent = holder,
	})
	UIKit.textStroke(toast, INK, 2, 0)

	local function rescale()
		local viewport = workspace.CurrentCamera.ViewportSize
		ForgeUI.fitScale = math.min(1, (viewport.X - 24) / PANEL_SIZE.X, (viewport.Y - 60) / PANEL_SIZE.Y)
		if isOpen then
			panelScale.Scale = ForgeUI.fitScale
		end
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()
	render()
end

function ForgeUI.open()
	if not gui then
		return
	end
	isOpen = true
	gui.Enabled = true
	render()
	dim.BackgroundTransparency = 1
	UIKit.tween(dim, 0.25, { BackgroundTransparency = 0.45 })
	panelScale.Scale = ForgeUI.fitScale * 0.8
	UIKit.tween(panelScale, 0.4, { Scale = ForgeUI.fitScale }, Enum.EasingStyle.Back)
end

function ForgeUI.close()
	if not isOpen then
		return
	end
	isOpen = false
	UIKit.tween(dim, 0.2, { BackgroundTransparency = 1 })
	UIKit.tween(panelScale, 0.2, { Scale = ForgeUI.fitScale * 0.85 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.2, function()
		if not isOpen then
			gui.Enabled = false
		end
	end)
end

function ForgeUI.isOpen(): boolean
	return isOpen
end

-- Called whenever your materials change (MaterialClient).
function ForgeUI.applyMaterials(newBag: Materials.Bag)
	bag = newBag
	if gui then
		render()
	end
end

-- Called with every StateSync: the inventory decides what you can afford.
function ForgeUI.applyState(state: any)
	if type(state) ~= "table" then
		return
	end
	if type(state.Inventory) == "table" then
		inventory = state.Inventory
	end
	equippedBrainrot = if type(state.Equipped) == "string" then state.Equipped else nil
	if gui then
		render()
	end
end

---------------------------------------------------------------------------
-- The smith hammers away; sparks fly from the anvil on each strike.
---------------------------------------------------------------------------

local function animateSmith()
	local map = workspace:WaitForChild("Map", 30)
	local forge = map and map:WaitForChild("Forge", 30)
	local smith = forge and forge:WaitForChild("Smith", 30)
	local arm = smith and smith:WaitForChild("HammerArm", 10)
	local hot = forge and forge:FindFirstChild("HotIron")
	if not (arm and arm:IsA("Model")) then
		return
	end
	-- The hut is turned to face the spawn; the server stores the turned shoulder.
	local shoulder = arm:GetAttribute("ShoulderCFrame")
	if typeof(shoulder) ~= "CFrame" then
		return
	end
	local pivot = shoulder
	local rest: { [BasePart]: CFrame } = {}
	for _, p in arm:GetChildren() do
		if p:IsA("BasePart") then
			rest[p] = pivot:ToObjectSpace(p.CFrame)
		end
	end
	local sparks: ParticleEmitter? = nil
	if hot and hot:IsA("BasePart") then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), Color3.fromRGB(255, 100, 30))
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new(0.18, 0)
		emitter.Lifetime = NumberRange.new(0.25, 0.6)
		emitter.Speed = NumberRange.new(10, 18)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.Acceleration = Vector3.new(0, -40, 0)
		emitter.Rate = 0
		emitter.Parent = hot
		sparks = emitter
	end
	local t = 0
	local struck = false
	RunService.RenderStepped:Connect(function(dt: number)
		t += dt
		-- Lift slowly, strike fast: one blow every 1.4 seconds.
		local phase = (t % 1.4) / 1.4
		local lift = if phase < 0.8 then phase / 0.8 else 1 - (phase - 0.8) / 0.2
		local angle = -0.2 + lift * 1.7
		local swing = pivot * CFrame.Angles(angle, 0, 0)
		for p, offset in rest do
			p.CFrame = swing * offset
		end
		if phase > 0.97 and not struck then
			struck = true
			if sparks then
				sparks:Emit(14)
			end
		elseif phase < 0.5 then
			struck = false
		end
	end)
end

function ForgeUI.start(remotes: Folder)
	build()
	task.spawn(function()
		actionRemote = remotes:WaitForChild("ForgeAction") :: RemoteEvent
		local sync = remotes:WaitForChild("ForgeSync") :: RemoteEvent
		sync.OnClientEvent:Connect(function(data: any)
			if type(data) ~= "table" then
				return
			end
			owned = {}
			if type(data.Owned) == "table" then
				for _, key in data.Owned do
					if type(key) == "string" then
						owned[key] = true
					end
				end
			end
			equipped = if type(data.Equipped) == "string" then data.Equipped else nil
			if type(data.Message) == "string" then
				showToast(data.Message, if data.Ok then OK_COLOR else SHORT_COLOR)
			end
			render()
		end)
		send("Sync")
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt.Name == "ForgePrompt" then
			ForgeUI.open()
		end
	end)
	task.spawn(animateSmith)
	-- Turn the gauntlet pictures slowly while the window is open.
	local spin = 0
	RunService.RenderStepped:Connect(function(dt: number)
		if not isOpen then
			return
		end
		spin += dt * 0.9
		for _, model in previews do
			model:PivotTo(CFrame.Angles(0, math.sin(spin) * 0.7, 0))
		end
	end)
end

-- Exposed for the Studio visual checks.
ForgeUI._test = {
	getPanel = function()
		return panel
	end,
	getRows = function(): { [string]: Row }
		return rows
	end,
	getChips = function(): { TextLabel }
		local list = {}
		for _, chip in chips do
			table.insert(list, chip)
		end
		return list
	end,
}

return ForgeUI
