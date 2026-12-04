--!strict
--[[
	InventoryUI
	Your Brainrot collection, with two tabs:

	  INVENTORY  a grid of every Brainrot you hold (rarest first) with a 3D
	             picture, its odds and how many copies. Pick one to see it
	             spin, equip it, or delete copies for cash. The storage bar
	             shows used/total slots with a button to buy 10 more.
	  SETTINGS   auto-delete (rolls below the rarity you pick are sold
	             automatically, so you keep rolling) and auto-equip.

	The server decides everything (EquipBrainrot, DeleteBrainrot,
	UpgradeStorage, SetSetting); this only shows StateSync and asks.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BrainrotData = require(Shared:WaitForChild("BrainrotData"))
local Storage = require(Shared:WaitForChild("Storage"))
local BrainrotFigure = require(script.Parent.BrainrotFigure)
local Portrait = require(script.Parent.Portrait)
local UIKit = require(script.Parent.UIKit)

type Brainrot = BrainrotData.Brainrot

local make = UIKit.make
local INK = Color3.fromRGB(14, 8, 30)
local WHITE = Color3.new(1, 1, 1)
local SOFT = Color3.fromRGB(200, 195, 230)
local GREEN = Color3.fromHex("5CFF9D")
local RED = Color3.fromHex("FF5A5A")
local GOLD = Color3.fromHex("FFC83D")
local BLUE = Color3.fromHex("5FB8FF")

local PANEL_SIZE = Vector2.new(780, 500)
local CARD_SIZE = Vector2.new(100, 132)
local GRID_WIDTH = 470

local AUTO_EQUIP_CHOICES = { 0, 1, 1_000, 100_000, 10_000_000 } :: { number }

type Card = {
	Item: Brainrot,
	Holder: any,
	Count: TextLabel,
	Stroke: UIStroke,
	Equipped: TextLabel,
}

type Chip = { Value: number, Button: TextButton, Gradient: UIGradient }

local InventoryUI = {}
InventoryUI.fitScale = 1

local remotes: Folder
local gui: any
local dim: any
local panel: any
local panelScale: UIScale
local isOpen = false
local tab = "Inventory"
local pages: { [string]: any } = {}
local tabButtons: { [string]: { Button: TextButton, Gradient: UIGradient } } = {}

local grid: any
local cards: { [string]: Card } = {}
local cashLabel: TextLabel
local storageLabel: TextLabel
local storageFill: Frame
local upgradeButton: TextButton
local upgradeGradient: UIGradient
local emptyLabel: TextLabel

local detail: any
local detailPortrait: Portrait.Portrait
local detailName: TextLabel
local detailTier: TextLabel
local detailOdds: TextLabel
local detailCopies: TextLabel
local equipButton: TextButton
local deleteOneButton: TextButton
local deleteAllButton: TextButton
local confirmAll = false

local deleteChips: { Chip } = {}
local equipChips: { Chip } = {}
local customBox: TextBox

local toast: TextLabel

local state: any = nil
local selected: string? = nil
local dirty = true

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

local function remote(name: string): RemoteEvent?
	local r = remotes and remotes:FindFirstChild(name)
	return if r and r:IsA("RemoteEvent") then r else nil
end

local function fire(name: string, ...: any)
	local r = remote(name)
	if r then
		r:FireServer(...)
	end
end

local function showToast(text: string, color: Color3)
	toast.Text = text
	toast.TextColor3 = color
	toast.TextTransparency = 0
	task.delay(2.4, function()
		if toast.Text == text then
			UIKit.tween(toast, 0.5, { TextTransparency = 1 })
		end
	end)
end

local function label(props: { [string]: any }): TextLabel
	local defaults: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = UIKit.FONT_BODY,
		TextColor3 = WHITE,
		ZIndex = 4,
	}
	for key, value in props do
		defaults[key] = value
	end
	return make("TextLabel", defaults)
end

local function button(parent: Instance, text: string, size: UDim2, position: UDim2, color: Color3, anchor: Vector2?): (TextButton, UIGradient)
	local b = make("TextButton", {
		AnchorPoint = anchor or Vector2.zero,
		Position = position,
		Size = size,
		BackgroundColor3 = WHITE,
		Font = UIKit.FONT_DISPLAY,
		Text = text,
		TextSize = 16,
		TextColor3 = WHITE,
		ZIndex = 6,
		Parent = parent,
	})
	UIKit.corner(b, UDim.new(0, 10))
	UIKit.textStroke(b, INK, 1.5, 0.2)
	local g = UIKit.gradient(b, UIKit.lighten(color, 0.2), UIKit.darken(color, 0.25), 90)
	UIKit.pressable(b, make("UIScale", { Parent = b }))
	return b, g
end

local function paint(gradient: UIGradient, color: Color3)
	gradient.Color = ColorSequence.new(UIKit.lighten(color, 0.2), UIKit.darken(color, 0.25))
end

-- A still 3D picture of a Brainrot (cheaper than a spinning Portrait).
local function stillPicture(parent: Instance, item: Brainrot, size: UDim2, position: UDim2): ViewportFrame
	local viewport = make("ViewportFrame", {
		BackgroundTransparency = 1,
		Size = size,
		Position = position,
		Ambient = Color3.fromRGB(170, 160, 200),
		LightColor = WHITE,
		LightDirection = Vector3.new(-0.4, -1, -0.6),
		ZIndex = 5,
		Parent = parent,
	})
	local camera = make("Camera", { FieldOfView = 30, Parent = viewport })
	viewport.CurrentCamera = camera
	local model = BrainrotFigure.build(item)
	model:PivotTo(CFrame.Angles(0, -0.35, 0))
	model.Parent = viewport
	local cframe, extents = model:GetBoundingBox()
	local radius = extents.Magnitude / 2
	local distance = radius / math.tan(math.rad(15)) * 1.02
	camera.CFrame = CFrame.lookAt(cframe.Position + Vector3.new(0, radius * 0.15, -distance), cframe.Position)
	return viewport
end

---------------------------------------------------------------------------
-- Inventory tab
---------------------------------------------------------------------------

local function sortedIds(): { string }
	local ids = {}
	local inventory = if state then state.Inventory else {}
	for id, copies in inventory do
		if BrainrotData.ById[id] and copies > 0 then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return BrainrotData.ById[a].Rarity > BrainrotData.ById[b].Rarity
	end)
	return ids
end

local function renderDetail()
	local inventory = if state then state.Inventory else {}
	local item = if selected then BrainrotData.ById[selected] else nil
	local copies = if item then inventory[item.Id] or 0 else 0
	if not item or copies <= 0 then
		selected = nil
		detail.Visible = false
		return
	end
	detail.Visible = true
	detailPortrait:set(item)
	local tier = BrainrotData.tierFor(item.Rarity)
	detailName.Text = item.Name
	detailName.TextColor3 = item.StarColor
	detailTier.Text = string.upper(tier.Name)
	detailTier.TextColor3 = tier.Color
	detailOdds.Text = Storage.oddsText(item.Rarity)
	local each = Storage.sellValue(item)
	detailCopies.Text = string.format("You have %d  •  sells for %s each", copies, Storage.cashText(each))
	local isEquipped = state and state.Equipped == item.Id
	equipButton.Text = if isEquipped then "UNEQUIP" else "EQUIP"
	deleteOneButton.Text = "DELETE 1  +" .. Storage.cashText(each)
	deleteAllButton.Text = if confirmAll
		then "SURE? +" .. Storage.cashText(each * copies)
		else "DELETE ALL  +" .. Storage.cashText(each * copies)
	deleteOneButton.Visible = copies > 1
end

local function selectCard(id: string?)
	selected = id
	confirmAll = false
	for cardId, card in cards do
		card.Stroke.Thickness = if cardId == id then 4 else 2
	end
	renderDetail()
end

local function makeCard(item: Brainrot): Card
	local tier = BrainrotData.tierFor(item.Rarity)
	local holder = make("TextButton", {
		Name = item.Id,
		LayoutOrder = BrainrotData.Count - item.Index,
		BackgroundColor3 = WHITE,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 3,
		Parent = grid,
	})
	UIKit.corner(holder, UDim.new(0, 12))
	UIKit.gradient(holder, Color3.fromRGB(48, 40, 74), Color3.fromRGB(24, 18, 40), 90)
	local stroke = UIKit.stroke(holder, tier.Color, 2, 0.1)
	stillPicture(holder, item, UDim2.fromOffset(84, 70), UDim2.fromOffset(8, 4))
	local name = label({
		Name = "ItemName",
		Position = UDim2.fromOffset(4, 76),
		Size = UDim2.new(1, -8, 0, 30),
		Font = UIKit.FONT_DISPLAY,
		Text = item.Name,
		TextScaled = true,
		TextWrapped = true,
		TextColor3 = item.StarColor,
		Parent = holder,
	})
	make("UITextSizeConstraint", { MaxTextSize = 14, MinTextSize = 7, Parent = name })
	UIKit.textStroke(name, INK, 1.2, 0)
	label({
		Name = "Odds",
		Position = UDim2.fromOffset(4, 108),
		Size = UDim2.new(1, -8, 0, 18),
		Text = Storage.oddsText(item.Rarity),
		TextScaled = true,
		TextColor3 = tier.Color,
		Parent = holder,
	})
	local count = label({
		Name = "Copies",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 4),
		Size = UDim2.fromOffset(40, 18),
		Font = UIKit.FONT_DISPLAY,
		Text = "x1",
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6,
		Parent = holder,
	})
	UIKit.textStroke(count, INK, 1.5, 0)
	local equipped = label({
		Name = "EquippedTag",
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.fromOffset(30, 18),
		Font = UIKit.FONT_DISPLAY,
		Text = "ON",
		TextSize = 13,
		TextColor3 = GREEN,
		ZIndex = 6,
		Visible = false,
		Parent = holder,
	})
	UIKit.textStroke(equipped, INK, 1.5, 0)
	holder.Activated:Connect(function()
		selectCard(item.Id)
	end)
	return { Item = item, Holder = holder, Count = count, Stroke = stroke, Equipped = equipped }
end

local function renderInventory()
	if not state then
		return
	end
	local inventory = state.Inventory or {}
	-- Add new cards, drop deleted ones, update counts.
	local keep: { [string]: boolean } = {}
	for _, id in sortedIds() do
		keep[id] = true
		local card = cards[id]
		if not card then
			card = makeCard(BrainrotData.ById[id])
			cards[id] = card
		end
		card.Count.Text = "x" .. tostring(inventory[id])
		card.Equipped.Visible = state.Equipped == id
	end
	for id, card in cards do
		if not keep[id] then
			card.Holder:Destroy()
			cards[id] = nil
		end
	end
	emptyLabel.Visible = next(keep) == nil

	local used, slots = state.StorageUsed or 0, state.StorageSlots or Storage.BASE_SLOTS
	storageLabel.Text = string.format("STORAGE %d / %d", used, slots)
	storageLabel.TextColor3 = if used >= slots then RED else WHITE
	storageFill.Size = UDim2.fromScale(math.clamp(used / math.max(1, slots), 0, 1), 1)
	storageFill.BackgroundColor3 = if used >= slots then RED elseif used >= slots * 0.8 then GOLD else GREEN
	cashLabel.Text = Storage.cashText(state.Cash or 0)
	local cost = state.StorageUpgradeCost
	if type(cost) == "number" then
		upgradeButton.Text = "+" .. Storage.SLOTS_PER_LEVEL .. " SLOTS  " .. Storage.cashText(cost)
		paint(upgradeGradient, if (state.Cash or 0) >= cost then BLUE else Color3.fromRGB(80, 76, 104))
	else
		upgradeButton.Text = "MAX STORAGE"
		paint(upgradeGradient, Color3.fromRGB(80, 76, 104))
	end
	renderDetail()
end

local function buildInventoryPage(page: any)
	-- Storage bar + buy slots
	local bar = make("Frame", {
		Name = "StorageBar",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(GRID_WIDTH - 180, 34),
		BackgroundColor3 = Color3.fromRGB(20, 16, 34),
		ZIndex = 3,
		Parent = page,
	})
	UIKit.corner(bar, UDim.new(0, 10))
	UIKit.stroke(bar, Color3.fromRGB(90, 86, 120), 1.5, 0.2)
	storageFill = make("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = GREEN,
		BackgroundTransparency = 0.35,
		ZIndex = 3,
		Parent = bar,
	})
	UIKit.corner(storageFill, UDim.new(0, 10))
	storageLabel = label({
		Size = UDim2.fromScale(1, 1),
		Font = UIKit.FONT_DISPLAY,
		Text = "STORAGE 0 / 30",
		TextSize = 17,
		Parent = bar,
	})
	UIKit.textStroke(storageLabel, INK, 1.5, 0)
	upgradeButton, upgradeGradient = button(page, "+10 SLOTS", UDim2.fromOffset(170, 34), UDim2.fromOffset(GRID_WIDTH - 170, 0), BLUE)
	upgradeButton.Name = "BuySlots"
	upgradeButton.Activated:Connect(function()
		local cost = state and state.StorageUpgradeCost
		if type(cost) ~= "number" then
			showToast("Storage is maxed out!", GOLD)
		elseif (state.Cash or 0) < cost then
			showToast("Need " .. Storage.cashText(cost) .. ". Delete Brainrots or turn on auto-delete to earn cash.", RED)
		else
			fire("UpgradeStorage")
			showToast("+" .. Storage.SLOTS_PER_LEVEL .. " storage slots!", GREEN)
		end
	end)

	-- The grid
	grid = make("ScrollingFrame", {
		Name = "Grid",
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(0, GRID_WIDTH, 1, -44),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = SOFT,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 3,
		Parent = page,
	})
	make("UIGridLayout", {
		CellSize = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), Parent = grid })
	emptyLabel = label({
		Position = UDim2.fromOffset(0, 120),
		Size = UDim2.fromOffset(GRID_WIDTH, 60),
		Text = "Nothing here yet. Press ROLL!",
		TextSize = 20,
		TextColor3 = SOFT,
		Parent = page,
	})

	-- Detail panel on the right
	detail = make("Frame", {
		Name = "Detail",
		Position = UDim2.fromOffset(GRID_WIDTH + 14, 0),
		Size = UDim2.new(1, -(GRID_WIDTH + 14), 1, 0),
		BackgroundColor3 = WHITE,
		Visible = false,
		ZIndex = 3,
		Parent = page,
	})
	UIKit.corner(detail, UDim.new(0, 14))
	UIKit.gradient(detail, Color3.fromRGB(52, 44, 82), Color3.fromRGB(26, 20, 44), 90)
	UIKit.stroke(detail, Color3.fromRGB(110, 100, 150), 1.5, 0.2)
	detailPortrait = Portrait.new({
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(170, 150),
		ZIndex = 5,
	})
	detailPortrait.Viewport.Parent = detail
	detailName = label({
		Name = "ItemName",
		Position = UDim2.fromOffset(10, 160),
		Size = UDim2.new(1, -20, 0, 30),
		Font = UIKit.FONT_DISPLAY,
		TextScaled = true,
		Parent = detail,
	})
	make("UITextSizeConstraint", { MaxTextSize = 24, Parent = detailName })
	UIKit.textStroke(detailName, INK, 2, 0)
	detailTier = label({
		Name = "Tier",
		Position = UDim2.fromOffset(10, 190),
		Size = UDim2.new(0.5, -10, 0, 20),
		Font = UIKit.FONT_DISPLAY,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = detail,
	})
	UIKit.textStroke(detailTier, INK, 1.5, 0)
	detailOdds = label({
		Name = "Odds",
		Position = UDim2.new(0.5, 0, 0, 190),
		Size = UDim2.new(0.5, -10, 0, 20),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = detail,
	})
	detailCopies = label({
		Name = "Copies",
		Position = UDim2.fromOffset(10, 214),
		Size = UDim2.new(1, -20, 0, 18),
		TextScaled = true,
		TextColor3 = SOFT,
		Parent = detail,
	})
	make("UITextSizeConstraint", { MaxTextSize = 13, Parent = detailCopies })

	local width = UDim2.new(1, -20, 0, 38)
	equipButton = button(detail, "EQUIP", width, UDim2.fromOffset(10, 244), GREEN)
	equipButton.Name = "Equip"
	equipButton.Activated:Connect(function()
		if not selected then
			return
		end
		if state and state.Equipped == selected then
			fire("EquipBrainrot", "")
		else
			fire("EquipBrainrot", selected)
		end
	end)
	deleteOneButton = button(detail, "DELETE 1", width, UDim2.fromOffset(10, 290), Color3.fromRGB(255, 150, 60))
	deleteOneButton.Name = "DeleteOne"
	deleteOneButton.Activated:Connect(function()
		if selected then
			fire("DeleteBrainrot", selected, 1)
		end
	end)
	deleteAllButton = button(detail, "DELETE ALL", width, UDim2.fromOffset(10, 336), RED)
	deleteAllButton.Name = "DeleteAll"
	deleteAllButton.Activated:Connect(function()
		if not selected then
			return
		end
		if confirmAll then
			fire("DeleteBrainrot", selected, "All")
			confirmAll = false
		else
			confirmAll = true
			task.delay(3, function()
				confirmAll = false
				renderDetail()
			end)
		end
		renderDetail()
	end)
end

---------------------------------------------------------------------------
-- Settings tab
---------------------------------------------------------------------------

local function choiceText(value: number, offText: string): string
	if value <= 0 then
		return offText
	elseif value == 1 then
		return "ANY"
	end
	return Storage.oddsText(value)
end

local function renderSettings()
	if not state then
		return
	end
	local settings = state.Settings or {}
	for _, chip in deleteChips do
		paint(chip.Gradient, if settings.AutoSkipBelow == chip.Value then GREEN else Color3.fromRGB(70, 64, 100))
	end
	for _, chip in equipChips do
		paint(chip.Gradient, if settings.AutoEquipAbove == chip.Value then GREEN else Color3.fromRGB(70, 64, 100))
	end
	if not customBox:IsFocused() then
		customBox.Text = if (settings.AutoSkipBelow or 0) > 0 then tostring(settings.AutoSkipBelow) else ""
	end
end

local function chipRow(parent: Instance, y: number, values: { number }, offText: string, setting: string, list: { Chip })
	local row = make("Frame", {
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = parent,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = row,
	})
	for index, value in values do
		local chip, gradient = button(row, choiceText(value, offText), UDim2.fromOffset(96, 36), UDim2.new(), Color3.fromRGB(70, 64, 100))
		chip.LayoutOrder = index
		chip.TextScaled = true
		make("UITextSizeConstraint", { MaxTextSize = 14, Parent = chip })
		make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = chip })
		chip.Activated:Connect(function()
			fire("SetSetting", setting, value)
		end)
		table.insert(list, { Value = value, Button = chip, Gradient = gradient })
	end
end

local function heading(parent: Instance, y: number, title: string, text: string)
	local t = label({
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, 26),
		Font = UIKit.FONT_DISPLAY,
		Text = title,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = parent,
	})
	UIKit.textStroke(t, INK, 2, 0)
	label({
		Position = UDim2.fromOffset(0, y + 26),
		Size = UDim2.new(1, 0, 0, 34),
		Text = text,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = SOFT,
		Parent = parent,
	})
end

local function buildSettingsPage(page: any)
	heading(page, 0, "AUTO-DELETE", "Rolls more common than this are deleted and sold for cash straight away, so your storage doesn't fill up and you keep rolling.")
	chipRow(page, 64, Storage.AUTO_DELETE_CHOICES, "OFF", "AutoSkipBelow", deleteChips)
	label({
		Position = UDim2.fromOffset(0, 112),
		Size = UDim2.fromOffset(240, 32),
		Text = "Or your own number:  1 in",
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = page,
	})
	customBox = make("TextBox", {
		Name = "CustomAutoDelete",
		Position = UDim2.fromOffset(200, 112),
		Size = UDim2.fromOffset(140, 32),
		BackgroundColor3 = Color3.fromRGB(20, 16, 34),
		ClearTextOnFocus = false,
		Font = UIKit.FONT_DISPLAY,
		PlaceholderText = "e.g. 500",
		PlaceholderColor3 = Color3.fromRGB(120, 116, 150),
		Text = "",
		TextSize = 16,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = page,
	})
	UIKit.corner(customBox, UDim.new(0, 8))
	UIKit.stroke(customBox, Color3.fromRGB(110, 100, 150), 1.5, 0.2)
	customBox.FocusLost:Connect(function()
		local digits = string.gsub(customBox.Text, "[^%d]", "")
		local value = tonumber(digits)
		if value then
			fire("SetSetting", "AutoSkipBelow", value)
			showToast(if value > 0 then "Auto-deleting below " .. Storage.oddsText(value) else "Auto-delete off", GREEN)
		end
	end)

	heading(page, 170, "AUTO-EQUIP", "Wear a new roll straight away when it's at least this rare and rarer than what you have on.")
	chipRow(page, 234, AUTO_EQUIP_CHOICES, "OFF", "AutoEquipAbove", equipChips)

	label({
		Position = UDim2.fromOffset(0, 300),
		Size = UDim2.new(1, 0, 0, 60),
		Text = "Tip: Brainrots you delete or auto-delete sell for more the rarer they are. Use the cash to buy storage slots.",
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = GOLD,
		Parent = page,
	})
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local function showTab(name: string)
	tab = name
	for key, page in pages do
		page.Visible = key == name
	end
	for key, entry in tabButtons do
		paint(entry.Gradient, if key == name then Color3.fromHex("FF4FD8") else Color3.fromRGB(70, 64, 100))
	end
	if name == "Inventory" then
		renderInventory()
	else
		renderSettings()
	end
end

local function build()
	gui = make("ScreenGui", {
		Name = "BrainrotInventory",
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
		InventoryUI.close()
	end)

	local holder, surface = UIKit.card(gui, UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y), UDim2.fromScale(0.5, 0.5))
	holder.ZIndex = 5
	panel = holder
	panelScale = holder.Scale
	surface.BackgroundColor3 = WHITE
	UIKit.gradient(surface, Color3.fromRGB(32, 26, 54), Color3.fromRGB(14, 10, 26), 90)
	UIKit.stroke(surface, Color3.fromHex("7FE7FF"), 2.5, 0.1)

	-- Tabs
	for index, name in { "Inventory", "Settings" } do
		local b, g = button(surface, string.upper(name), UDim2.fromOffset(150, 40), UDim2.fromOffset(18 + (index - 1) * 160, 14), Color3.fromRGB(70, 64, 100))
		b.Name = name .. "Tab"
		b.TextSize = 20
		b.Activated:Connect(function()
			showTab(name)
		end)
		tabButtons[name] = { Button = b, Gradient = g }
	end

	cashLabel = label({
		Name = "Cash",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -68, 0, 18),
		Size = UDim2.fromOffset(200, 32),
		Font = UIKit.FONT_DISPLAY,
		Text = "$0",
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = GREEN,
		Parent = surface,
	})
	UIKit.textStroke(cashLabel, INK, 2, 0)

	local close = make("TextButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = RED,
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
		InventoryUI.close()
	end)

	for _, name in { "Inventory", "Settings" } do
		pages[name] = make("Frame", {
			Name = name .. "Page",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(20, 68),
			Size = UDim2.new(1, -40, 1, -82),
			ZIndex = 3,
			Parent = surface,
		})
	end
	buildInventoryPage(pages.Inventory)
	buildSettingsPage(pages.Settings)

	toast = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 10),
		Size = UDim2.new(1, 0, 0, 30),
		Font = UIKit.FONT_DISPLAY,
		Text = "",
		TextSize = 20,
		TextTransparency = 1,
		ZIndex = 8,
		Parent = holder,
	})
	UIKit.textStroke(toast, INK, 2, 0)

	local function rescale()
		local viewport = workspace.CurrentCamera.ViewportSize
		InventoryUI.fitScale = math.min(1, (viewport.X - 24) / PANEL_SIZE.X, (viewport.Y - 60) / PANEL_SIZE.Y)
		if isOpen then
			panelScale.Scale = InventoryUI.fitScale
		end
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()
	showTab("Inventory")
end

function InventoryUI.open(which: string?)
	if not gui then
		return
	end
	isOpen = true
	gui.Enabled = true
	showTab(which or tab)
	dirty = false
	dim.BackgroundTransparency = 1
	UIKit.tween(dim, 0.25, { BackgroundTransparency = 0.45 })
	panelScale.Scale = InventoryUI.fitScale * 0.8
	UIKit.tween(panelScale, 0.4, { Scale = InventoryUI.fitScale }, Enum.EasingStyle.Back)
end

function InventoryUI.close()
	if not isOpen then
		return
	end
	isOpen = false
	UIKit.tween(dim, 0.2, { BackgroundTransparency = 1 })
	UIKit.tween(panelScale, 0.2, { Scale = InventoryUI.fitScale * 0.85 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.2, function()
		if not isOpen then
			gui.Enabled = false
		end
	end)
end

function InventoryUI.isOpen(): boolean
	return isOpen
end

-- Called with every StateSync. Only redraws while open; otherwise it
-- catches up when you next open the window.
function InventoryUI.applyState(newState: any)
	if type(newState) ~= "table" then
		return
	end
	state = newState
	if not gui then
		return
	end
	if isOpen then
		if tab == "Inventory" then
			renderInventory()
		else
			renderSettings()
		end
	else
		dirty = true
	end
end

function InventoryUI.start(remoteFolder: Folder)
	remotes = remoteFolder
	build()
end

-- Exposed for the Studio visual checks.
InventoryUI._test = {
	getPanel = function()
		return panel
	end,
	getCards = function(): { [string]: Card }
		return cards
	end,
	getPages = function()
		return pages
	end,
	select = function(id: string?)
		selectCard(id)
	end,
	showTab = function(name: string)
		showTab(name)
	end,
	isDirty = function(): boolean
		return dirty
	end,
}

return InventoryUI
