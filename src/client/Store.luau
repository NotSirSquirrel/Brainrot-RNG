--!strict
--[[
	Store
	Game pass shop: a dimmed modal with one card per pass (colour stripe,
	name, tagline, perks, live Robux price, Buy / OWNED button).

	Buying uses MarketplaceService:PromptGamePassPurchase. The server grants
	the pass from PromptGamePassPurchaseFinished and sends a StateSync; the
	store only ever reflects what the server says is owned.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gamepasses = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Gamepasses"))
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local INK = Color3.fromRGB(14, 8, 30)
local WHITE = Color3.new(1, 1, 1)
local OWNED_COLOR = Color3.fromHex("5CFF9D")

local PANEL_SIZE = Vector2.new(760, 470)
local CARD_SIZE = Vector2.new(232, 182)

type Card = {
	Pass: Gamepasses.Pass,
	Holder: any,
	Stroke: UIStroke,
	Button: TextButton,
	ButtonGradient: UIGradient,
	Price: number?,
}

local Store = {}

local gui: any
local dim: any
local panel: any
local panelScale: UIScale
local isOpen = false
local owned: { [string]: boolean } = {}
local cards: { [string]: Card } = {}
local toast: any
local toastScale: UIScale

local function priceText(card: Card): string
	if card.Pass.Id == 0 then
		return "COMING SOON"
	end
	return "R$ " .. tostring(card.Price or card.Pass.Price)
end

local function renderCard(card: Card)
	local button = card.Button
	if owned[card.Pass.Key] then
		button.Text = "OWNED"
		card.ButtonGradient.Color = ColorSequence.new(OWNED_COLOR, UIKit.darken(OWNED_COLOR, 0.3))
		button.AutoButtonColor = false
		card.Stroke.Color = OWNED_COLOR
	elseif card.Pass.Id == 0 then
		button.Text = priceText(card)
		card.ButtonGradient.Color = ColorSequence.new(Color3.fromRGB(80, 76, 104), Color3.fromRGB(50, 46, 70))
		button.AutoButtonColor = false
		card.Stroke.Color = Color3.fromRGB(90, 86, 120)
	else
		button.Text = priceText(card)
		card.ButtonGradient.Color = ColorSequence.new(UIKit.lighten(card.Pass.Color, 0.2), UIKit.darken(card.Pass.Color, 0.25))
		button.AutoButtonColor = true
		card.Stroke.Color = card.Pass.Color
	end
end

local function showToast(text: string, color: Color3)
	toast.Text = text
	toast.TextColor3 = color
	toast.TextTransparency = 0
	UIKit.punch(toastScale, 0.25, 0.5)
	task.delay(2.2, function()
		if toast.Text == text then
			UIKit.tween(toast, 0.5, { TextTransparency = 1 })
		end
	end)
end

local function buildCard(parent: Instance, pass: Gamepasses.Pass)
	local holder, surface = UIKit.card(parent, UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y), UDim2.new(), Vector2.zero)
	holder.LayoutOrder = pass.Order
	surface.BackgroundColor3 = WHITE
	UIKit.gradient(surface, Color3.fromRGB(40, 34, 66), Color3.fromRGB(20, 16, 34), 90)
	local stroke = UIKit.stroke(surface, pass.Color, 2, 0.15)

	-- Colour stripe across the top
	local stripe = make("Frame", {
		Size = UDim2.new(1, 0, 0, 8),
		BackgroundColor3 = WHITE,
		ZIndex = 3,
		Parent = surface,
	})
	UIKit.corner(stripe, UDim.new(0, 16))
	UIKit.gradient(stripe, UIKit.lighten(pass.Color, 0.3), pass.Color, 0)

	local name = make("TextLabel", {
		Name = "PassName",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 14),
		Size = UDim2.new(1, -28, 0, 28),
		Font = UIKit.FONT_DISPLAY,
		Text = pass.Name,
		TextSize = 24,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.gradient(name, UIKit.lighten(pass.Color, 0.6), pass.Color, 90)
	UIKit.textStroke(name, INK, 2, 0)

	make("TextLabel", {
		Name = "Tagline",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 42),
		Size = UDim2.new(1, -28, 0, 16),
		Font = UIKit.FONT_BODY,
		Text = pass.Tagline,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(200, 195, 230),
		ZIndex = 4,
		Parent = surface,
	})

	local perkLines = {}
	for _, perk in pass.Perks do
		table.insert(perkLines, "• " .. perk)
	end
	make("TextLabel", {
		Name = "Perks",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 64),
		Size = UDim2.new(1, -28, 0, 58),
		Font = UIKit.FONT_BODY,
		Text = table.concat(perkLines, "\n"),
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = surface,
	})

	local button = make("TextButton", {
		Name = "Buy",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -28, 0, 38),
		BackgroundColor3 = WHITE,
		Font = UIKit.FONT_DISPLAY,
		Text = "",
		TextSize = 18,
		TextColor3 = WHITE,
		ZIndex = 5,
		Parent = surface,
	})
	UIKit.corner(button, UDim.new(0, 10))
	UIKit.textStroke(button, INK, 1.5, 0.2)
	local buttonGradient = UIKit.gradient(button, WHITE, WHITE, 90)
	local buttonScale = make("UIScale", { Parent = button })
	UIKit.pressable(button, buttonScale)

	local card: Card = {
		Pass = pass,
		Holder = holder,
		Stroke = stroke,
		Button = button,
		ButtonGradient = buttonGradient,
		Price = nil,
	}
	cards[pass.Key] = card

	button.Activated:Connect(function()
		if owned[pass.Key] then
			return
		end
		if pass.Id == 0 then
			showToast(pass.Name .. " isn't on sale yet", Color3.fromRGB(200, 195, 230))
			return
		end
		MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, pass.Id)
	end)

	-- Live price from Roblox (falls back to the catalog label).
	if pass.Id ~= 0 then
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(pass.Id, Enum.InfoType.GamePass)
			end)
			if ok and typeof(info) == "table" and typeof(info.PriceInRobux) == "number" then
				card.Price = info.PriceInRobux
				renderCard(card)
			end
		end)
	end
	renderCard(card)
end

function Store.init()
	gui = make("ScreenGui", {
		Name = "BrainrotStore",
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
		Store.close()
	end)

	local holder, surface = UIKit.card(gui, UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y), UDim2.fromScale(0.5, 0.5))
	holder.ZIndex = 5
	panel = holder
	panelScale = holder.Scale
	surface.BackgroundColor3 = WHITE
	UIKit.gradient(surface, Color3.fromRGB(32, 26, 54), Color3.fromRGB(14, 10, 26), 90)
	UIKit.stroke(surface, Color3.fromHex("FFC83D"), 2.5, 0.1)

	local title = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(22, 12),
		Size = UDim2.new(1, -90, 0, 36),
		Font = UIKit.FONT_DISPLAY,
		Text = "STORE",
		TextSize = 34,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = surface,
	})
	local titleGradient = UIKit.gradient(title, Color3.fromHex("FFF1A8"), Color3.fromHex("FF8A00"), 90)
	UIKit.textStroke(title, INK, 3, 0)
	UIKit.flowGradient(titleGradient, 0.5)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(150, 22),
		Size = UDim2.new(1, -240, 0, 20),
		Font = UIKit.FONT_BODY,
		Text = "Game passes are permanent and work in every server.",
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(200, 195, 230),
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
		Store.close()
	end)

	local grid = make("Frame", {
		Name = "Grid",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 70),
		Size = UDim2.new(1, -40, 1, -84),
		ZIndex = 3,
		Parent = surface,
	})
	make("UIGridLayout", {
		CellSize = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y),
		CellPadding = UDim2.fromOffset(12, 12),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	for _, pass in Gamepasses.List do
		buildCard(grid, pass)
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
	toastScale = make("UIScale", { Parent = toast })
	UIKit.textStroke(toast, INK, 2, 0)

	-- Keep the panel on screen on small displays.
	local function rescale()
		local viewport = workspace.CurrentCamera.ViewportSize
		Store.fitScale = math.min(1, (viewport.X - 24) / PANEL_SIZE.X, (viewport.Y - 60) / PANEL_SIZE.Y)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		rescale()
		if isOpen then
			panelScale.Scale = Store.fitScale
		end
	end)
	rescale()
end

Store.fitScale = 1

function Store.open(focusKey: string?)
	if not gui then
		return
	end
	isOpen = true
	gui.Enabled = true
	dim.BackgroundTransparency = 1
	UIKit.tween(dim, 0.25, { BackgroundTransparency = 0.45 })
	panelScale.Scale = Store.fitScale * 0.8
	UIKit.tween(panelScale, 0.4, { Scale = Store.fitScale }, Enum.EasingStyle.Back)
	-- Highlight the pass the player was trying to use (e.g. Quick Roll).
	local card = if focusKey then cards[focusKey] else nil
	if card then
		task.delay(0.35, function()
			UIKit.punch(card.Holder.Scale, 0.1, 0.6)
			card.Stroke.Thickness = 6
			UIKit.tween(card.Stroke, 0.8, { Thickness = 2 })
		end)
	end
end

function Store.close()
	if not isOpen then
		return
	end
	isOpen = false
	UIKit.tween(dim, 0.2, { BackgroundTransparency = 1 })
	UIKit.tween(panelScale, 0.2, { Scale = Store.fitScale * 0.85 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.2, function()
		if not isOpen then
			gui.Enabled = false
		end
	end)
end

function Store.isOpen(): boolean
	return isOpen
end

function Store.applyState(state: any)
	local passes = state.Passes or {}
	for key, card in cards do
		local now = passes[key] == true
		if now and not owned[key] then
			-- Celebrate a pass that just arrived (not ones loaded on join).
			if next(owned) ~= nil or isOpen then
				showToast(card.Pass.Name .. " unlocked!", OWNED_COLOR)
			end
		end
		owned[key] = now
		renderCard(card)
	end
end

-- Exposed for the Studio visual checks.
Store._test = {
	getPanel = function()
		return panel
	end,
	getCards = function(): { [string]: Card }
		return cards
	end,
}

return Store
