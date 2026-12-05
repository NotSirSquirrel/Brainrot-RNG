--!strict
--[[
	RollHUD
	The bottom-center Roll bar (Sol's RNG layout):
	  [ AUTO ROLL ]  [   ROLL   ]  [ QUICK ROLL ]
	with a luck pill and the 10-roll bonus pips above, and a biome pill at
	the top of the screen. It only sends requests; the server answers with
	StateSync / RollResult and this module renders them.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BrainrotData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BrainrotData"))
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make

local ROLL_FROM = Color3.fromHex("FF4FD8")
local ROLL_TO = Color3.fromHex("7B3BFF")
local BONUS_FROM = Color3.fromHex("FFE36B")
local BONUS_TO = Color3.fromHex("FF8A00")
local ON_FROM = Color3.fromHex("5CFF9D")
local ON_TO = Color3.fromHex("13B86A")
local OFF_COLOR = Color3.fromRGB(32, 30, 48)
local INK = Color3.fromRGB(18, 10, 36)

local BUFF_LABELS: { [string]: string } = {
	ObbyEasy = "Easy Obby",
	ObbyHard = "Hard Obby",
	RizzPotion = "Rizz Potion",
	StealBoost = "Steal Boost",
	DailyLuck = "Daily Reward",
	GiftLuck = "Playtime Gift",
	InviteLuck = "Invite Bonus",
}

local RollHUD = {}
RollHUD.__index = RollHUD

type Toggle = {
	Setting: string,
	Holder: any,
	Surface: any,
	Track: any,
	Knob: any,
	Stroke: UIStroke,
	Gradient: UIGradient,
	On: boolean,
	Locked: boolean,
	LockBadge: any,
}

function RollHUD.new(remotes: Folder)
	local self = setmetatable({}, RollHUD) :: any
	self.Remotes = remotes
	self.State = nil :: any
	self.BusyUntil = 0
	self.Visible = true

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = make("ScreenGui", {
		Name = "BrainrotHUD",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
		Parent = playerGui,
	})
	self.Gui = gui

	local root = make("Frame", {
		Name = "RollBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(620, 170),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	self.Root = root

	-- Shrink the whole bar on narrow screens (phones) so nothing runs off-edge.
	local responsive = make("UIScale", { Name = "Responsive", Parent = root })
	local function rescale()
		responsive.Scale = RollHUD.scaleFor(workspace.CurrentCamera.ViewportSize)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	self:_buildRollButton(root)
	self.AutoToggle = self:_buildToggle(root, "AUTO ROLL", "AutoRoll", UDim2.new(0.5, -132, 1, -12), Vector2.new(1, 1))
	self.QuickToggle = self:_buildToggle(root, "QUICK ROLL", "QuickRoll", UDim2.new(0.5, 132, 1, -12), Vector2.new(0, 1))
	self:_buildLuckPill(root)
	self:_buildBiomePill(gui)
	self:_buildStoreButton(root)
	self:_buildInventoryButton(root)

	-- Set by the client bootstrap: open the store (optionally at a pass).
	self.OpenStore = nil :: ((passKey: string?) -> ())?
	-- Set by the client bootstrap: open the inventory window.
	self.OpenInventory = nil :: (() -> ())?

	return self
end

-- Bar design size, and the scale it needs to fit a given screen with margins.
RollHUD.DESIGN_SIZE = Vector2.new(620, 170)

function RollHUD.scaleFor(viewport: Vector2): number
	local byWidth = (viewport.X - 24) / RollHUD.DESIGN_SIZE.X
	local byHeight = (viewport.Y * 0.4) / RollHUD.DESIGN_SIZE.Y
	return math.clamp(math.min(byWidth, byHeight), 0.4, 1)
end

---------------------------------------------------------------------------
-- Roll button
---------------------------------------------------------------------------

function RollHUD._buildRollButton(self: any, root: any)
	local holder, surface = UIKit.card(root, UDim2.fromOffset(236, 80), UDim2.fromScale(0.5, 1), Vector2.new(0.5, 1))
	surface.BackgroundColor3 = Color3.new(1, 1, 1)
	self.RollGradient = UIKit.gradient(surface, ROLL_FROM, ROLL_TO, 100)
	self.RollStroke = UIKit.stroke(surface, Color3.new(1, 1, 1), 2.5, 0.15)
	UIKit.sheen(surface)
	UIKit.flowGradient(self.RollGradient, 0.8)

	local title = make("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromOffset(0, 8),
		Font = UIKit.FONT_DISPLAY,
		Text = "ROLL",
		TextSize = 38,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(title, INK, 2.5, 0.1)
	self.RollTitle = title

	local sub = make("TextLabel", {
		Name = "Sub",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 50),
		Font = UIKit.FONT_BODY,
		Text = "Bonus roll in 10",
		TextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
		TextTransparency = 0.1,
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(sub, INK, 1.5, 0.3)
	self.RollSub = sub

	-- Cooldown bar along the bottom edge, drained over each roll's duration.
	local barTrack = make("Frame", {
		Name = "Cooldown",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.new(1, -28, 0, 5),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.6,
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.round(barTrack)
	local bar = make("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 5,
		Parent = barTrack,
	})
	UIKit.round(bar)
	self.CooldownBar = bar

	local button = make("TextButton", {
		Name = "Hitbox",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 10,
		Parent = surface,
	})
	UIKit.pressable(button, holder.Scale)
	button.Activated:Connect(function()
		self:requestRoll()
	end)
	self.RollHolder = holder
	self.RollSurface = surface
end

function RollHUD.requestRoll(self: any)
	local state = self.State
	if state and state.Settings.AutoRoll then
		return -- the server rolls for you while Auto Roll is on
	end
	if os.clock() < self.BusyUntil then
		-- Small "no" wiggle instead of silently ignoring the click.
		local surface = self.RollSurface
		surface.Rotation = -3
		UIKit.tween(surface, 0.4, { Rotation = 0 }, Enum.EasingStyle.Elastic)
		return
	end
	self.BusyUntil = os.clock() + 0.35 -- until the server's RollResult sets the real value
	self.Remotes.RequestRoll:FireServer()
end

function RollHUD.onRollResult(self: any, result: any)
	self.BusyUntil = os.clock() + result.Duration
	local bar = self.CooldownBar
	bar.Size = UDim2.fromScale(1, 1)
	UIKit.tween(bar, result.Duration, { Size = UDim2.fromScale(0, 1) }, Enum.EasingStyle.Linear)
	UIKit.punch(self.RollHolder.Scale, 0.06, 0.3)
end

---------------------------------------------------------------------------
-- Toggles
---------------------------------------------------------------------------

function RollHUD._buildToggle(self: any, root: any, text: string, setting: string, position: UDim2, anchor: Vector2): Toggle
	local holder, surface = UIKit.card(root, UDim2.fromOffset(160, 54), position, anchor)
	surface.BackgroundColor3 = Color3.new(1, 1, 1)
	local gradient = UIKit.gradient(surface, OFF_COLOR, UIKit.darken(OFF_COLOR, 0.3), 90)
	local stroke = UIKit.stroke(surface, Color3.fromRGB(90, 86, 120), 2, 0.2)
	UIKit.sheen(surface)

	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -70, 1, 0),
		Font = UIKit.FONT_DISPLAY,
		Text = text,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(label, INK, 1.5, 0.3)

	local track = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(44, 24),
		BackgroundColor3 = Color3.fromRGB(12, 10, 22),
		BackgroundTransparency = 0.2,
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.round(track)
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = Color3.fromRGB(200, 200, 215),
		ZIndex = 5,
		Parent = track,
	})
	UIKit.round(knob)

	local toggle: Toggle = {
		Setting = setting,
		Holder = holder,
		Surface = surface,
		Track = track,
		Knob = knob,
		Stroke = stroke,
		Gradient = gradient,
		On = false,
		Locked = false,
		LockBadge = nil,
	}

	-- "PASS" badge shown while the toggle needs a game pass.
	local badge = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0, 2),
		Size = UDim2.fromOffset(58, 20),
		BackgroundColor3 = Color3.fromHex("FFC83D"),
		Font = UIKit.FONT_HEAVY,
		Text = "PASS",
		TextSize = 12,
		TextColor3 = INK,
		Visible = false,
		ZIndex = 12,
		Parent = holder,
	})
	UIKit.round(badge)
	UIKit.stroke(badge, INK, 1.5, 0.2)
	toggle.LockBadge = badge

	local button = make("TextButton", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 10,
		Parent = surface,
	})
	UIKit.pressable(button, holder.Scale)
	button.Activated:Connect(function()
		if toggle.Locked then
			local open = self.OpenStore
			if open then
				open(setting)
			end
			return
		end
		local nextValue = not toggle.On
		self:_renderToggle(toggle, nextValue) -- optimistic; StateSync confirms
		self.Remotes.SetSetting:FireServer(setting, nextValue)
	end)
	return toggle
end

function RollHUD._setLocked(_self: any, toggle: Toggle, locked: boolean)
	if toggle.Locked == locked then
		return
	end
	toggle.Locked = locked
	toggle.LockBadge.Visible = locked
	toggle.Track.BackgroundTransparency = if locked then 0.7 else 0.2
	toggle.Knob.BackgroundTransparency = if locked then 0.6 else 0
end

function RollHUD._renderToggle(_self: any, toggle: Toggle, on: boolean)
	if toggle.On == on then
		return
	end
	toggle.On = on
	if on then
		toggle.Gradient.Color = ColorSequence.new(ON_FROM, ON_TO)
		UIKit.tween(toggle.Knob, 0.3, { Position = UDim2.new(1, -21, 0.5, 0), BackgroundColor3 = Color3.new(1, 1, 1) }, Enum.EasingStyle.Back)
		UIKit.tween(toggle.Stroke, 0.3, { Color = Color3.fromHex("C9FFE0"), Thickness = 3, Transparency = 0 })
	else
		toggle.Gradient.Color = ColorSequence.new(OFF_COLOR, UIKit.darken(OFF_COLOR, 0.3))
		UIKit.tween(toggle.Knob, 0.3, { Position = UDim2.new(0, 3, 0.5, 0), BackgroundColor3 = Color3.fromRGB(200, 200, 215) }, Enum.EasingStyle.Back)
		UIKit.tween(toggle.Stroke, 0.3, { Color = Color3.fromRGB(90, 86, 120), Thickness = 2, Transparency = 0.2 })
	end
	UIKit.punch(toggle.Holder.Scale, 0.08)
end

---------------------------------------------------------------------------
-- Store button (above Auto Roll)
---------------------------------------------------------------------------

function RollHUD._buildStoreButton(self: any, root: any)
	local holder, surface = UIKit.card(root, UDim2.fromOffset(150, 40), UDim2.new(0.5, -140, 1, -74), Vector2.new(1, 1))
	surface.BackgroundColor3 = Color3.new(1, 1, 1)
	local gradient = UIKit.gradient(surface, Color3.fromHex("FFE36B"), Color3.fromHex("FF8A00"), 100)
	UIKit.stroke(surface, Color3.new(1, 1, 1), 2, 0.15)
	UIKit.sheen(surface)
	UIKit.flowGradient(gradient, 0.7)
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = UIKit.FONT_DISPLAY,
		Text = "STORE",
		TextSize = 20,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(label, INK, 2, 0.1)
	local button = make("TextButton", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 10,
		Parent = surface,
	})
	UIKit.pressable(button, holder.Scale)
	button.Activated:Connect(function()
		local open = self.OpenStore
		if open then
			open(nil)
		end
	end)
	self.StoreHolder = holder
end

---------------------------------------------------------------------------
-- Inventory button (above Quick Roll), with the storage count
---------------------------------------------------------------------------

function RollHUD._buildInventoryButton(self: any, root: any)
	local holder, surface = UIKit.card(root, UDim2.fromOffset(150, 40), UDim2.new(0.5, 140, 1, -74), Vector2.new(0, 1))
	surface.BackgroundColor3 = Color3.new(1, 1, 1)
	local gradient = UIKit.gradient(surface, Color3.fromHex("7FE7FF"), Color3.fromHex("3A6BFF"), 100)
	UIKit.stroke(surface, Color3.new(1, 1, 1), 2, 0.15)
	UIKit.sheen(surface)
	UIKit.flowGradient(gradient, 0.7)
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.fromScale(1, 0.62),
		Font = UIKit.FONT_DISPLAY,
		Text = "INVENTORY",
		TextSize = 18,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(label, INK, 2, 0.1)
	local count = make("TextLabel", {
		Name = "Count",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0, 0.58),
		Size = UDim2.fromScale(1, 0.38),
		Font = UIKit.FONT_BODY,
		Text = "0/30",
		TextSize = 12,
		TextColor3 = Color3.fromRGB(230, 244, 255),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(count, INK, 1.2, 0.3)
	local button = make("TextButton", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 10,
		Parent = surface,
	})
	UIKit.pressable(button, holder.Scale)
	button.Activated:Connect(function()
		local open = self.OpenInventory
		if open then
			open()
		end
	end)
	self.InventoryHolder = holder
	self.InventoryCount = count
end

---------------------------------------------------------------------------
-- Luck pill + bonus pips
---------------------------------------------------------------------------

function RollHUD._buildLuckPill(self: any, root: any)
	local holder, surface = UIKit.card(root, UDim2.fromOffset(270, 36), UDim2.new(0.5, 0, 1, -94), Vector2.new(0.5, 1))
	surface.BackgroundColor3 = Color3.fromRGB(20, 18, 32)
	surface.BackgroundTransparency = 0.1
	UIKit.round(surface)
	UIKit.stroke(surface, Color3.fromHex("7CFFB2"), 1.5, 0.35)

	local luckLabel = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = UIKit.FONT_DISPLAY,
		RichText = true,
		Text = "LUCK x1.00",
		TextSize = 19,
		TextColor3 = Color3.fromHex("B9FFD6"),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(luckLabel, INK, 1.5, 0.3)
	self.LuckLabel = luckLabel
	self.LuckHolder = holder

	-- Count the number up/down smoothly when luck changes.
	local luckValue = make("NumberValue", { Value = 1 })
	luckValue.Changed:Connect(function(value: number)
		luckLabel.Text = string.format("LUCK <font color=\"#FFFFFF\">x%.2f</font>", value)
	end)
	self.LuckValue = luckValue

	local buffs = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -4),
		Size = UDim2.new(2, 0, 0, 16),
		BackgroundTransparency = 1,
		Font = UIKit.FONT_BODY,
		Text = "",
		TextSize = 13,
		TextColor3 = Color3.fromHex("DDFBEA"),
		ZIndex = 4,
		Parent = holder,
	})
	UIKit.textStroke(buffs, INK, 1.2, 0.3)
	self.BuffLabel = buffs

	-- Ten pips; the 10th lights gold when the next roll is a 2x bonus roll.
	local pipRow = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -86),
		Size = UDim2.fromOffset(200, 8),
		BackgroundTransparency = 1,
		Parent = root,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 6),
		Parent = pipRow,
	})
	self.Pips = {}
	for i = 1, 10 do
		local pip = make("Frame", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(14, 6),
			BackgroundColor3 = Color3.fromRGB(60, 56, 84),
			Parent = pipRow,
		})
		UIKit.round(pip)
		self.Pips[i] = pip
	end
	-- The pill sits above the pips.
	holder.Position = UDim2.new(0.5, 0, 1, -100)
end

---------------------------------------------------------------------------
-- Biome pill (top center)
---------------------------------------------------------------------------

function RollHUD._buildBiomePill(_self: any, gui: any)
	local holder, surface = UIKit.card(gui, UDim2.fromOffset(280, 40), UDim2.new(0.5, 0, 0, 14), Vector2.new(0.5, 0))
	surface.BackgroundColor3 = Color3.new(1, 1, 1)
	UIKit.round(surface)
	local gradient = UIKit.gradient(surface, Color3.fromRGB(34, 32, 50), Color3.fromRGB(18, 16, 28), 90)
	local stroke = UIKit.stroke(surface, Color3.new(1, 1, 1), 2, 0.4)
	UIKit.sheen(surface)
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = UIKit.FONT_DISPLAY,
		RichText = true,
		Text = "Normal",
		TextSize = 18,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(label, INK, 1.5, 0.3)

	local lastBiome = ""
	local function refresh()
		local biomeName = ReplicatedStorage:GetAttribute("Biome")
		local endsAt = ReplicatedStorage:GetAttribute("BiomeEndsAt")
		if typeof(biomeName) ~= "string" then
			return
		end
		local info = BrainrotData.Biomes[biomeName :: BrainrotData.BiomeName]
		if not info then
			return
		end
		local remaining = if typeof(endsAt) == "number" then math.max(0, endsAt - workspace:GetServerTimeNow()) else 0
		label.Text = string.format(
			"%s  <font transparency=\"0.35\">%d:%02d</font>",
			info.DisplayName,
			remaining // 60,
			math.floor(remaining % 60)
		)
		if biomeName ~= lastBiome then
			lastBiome = biomeName
			gradient.Color = ColorSequence.new(UIKit.darken(info.Tint, 0.55), UIKit.darken(info.Tint, 0.8))
			UIKit.tween(stroke, 0.5, { Color = info.Tint })
			UIKit.punch(holder.Scale, 0.18, 0.6)
		end
	end
	ReplicatedStorage:GetAttributeChangedSignal("Biome"):Connect(refresh)
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= 0.5 then
			accumulator = 0
			refresh()
		end
	end)
	refresh()
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

function RollHUD.applyState(self: any, state: any)
	local previous = self.State
	self.State = state

	local passes = state.Passes or {}
	self:_setLocked(self.QuickToggle, not passes.QuickRoll)
	self:_renderToggle(self.AutoToggle, state.Settings.AutoRoll)
	self:_renderToggle(self.QuickToggle, state.Settings.QuickRoll)

	-- Storage count on the inventory button (red when full).
	if type(state.StorageUsed) == "number" and type(state.StorageSlots) == "number" then
		self.InventoryCount.Text = string.format("%d/%d", state.StorageUsed, state.StorageSlots)
		self.InventoryCount.TextColor3 = if state.StorageUsed >= state.StorageSlots
			then Color3.fromHex("FF8A8A")
			else Color3.fromRGB(230, 244, 255)
	end

	if not previous or math.abs(previous.Luck - state.Luck) > 1e-6 then
		UIKit.tween(self.LuckValue, 0.6, { Value = state.Luck }, Enum.EasingStyle.Quart)
		if previous then
			UIKit.punch(self.LuckHolder.Scale, 0.1)
		end
	end

	-- Buff summary line: "Easy Obby +30% 0:42 • Rizz Potion x1.5 1:58"
	local parts = {}
	for _, buff in state.Buffs do
		local name = BUFF_LABELS[buff.Source] or buff.Source
		local amount = if buff.Kind == "Additive"
			then string.format("+%d%%", math.floor(buff.Value * 100 + 0.5))
			else string.format("x%.2g", buff.Value)
		local remaining = math.floor(buff.Remaining)
		table.insert(parts, string.format("%s %s %d:%02d", name, amount, remaining // 60, remaining % 60))
	end
	if state.PendingSingleRoll then
		table.insert(parts, string.format("Mega Potion x%.2g (next roll)", state.PendingSingleRoll))
	end
	self.BuffLabel.Text = table.concat(parts, "  •  ")

	-- Bonus pips
	local filled = 10 - state.RollsUntilBonus
	local bonusNext = state.RollsUntilBonus == 1
	for i, pip in self.Pips do
		local target = if i <= filled
			then Color3.fromHex("FFE36B")
			elseif bonusNext and i == 10 then Color3.fromHex("FF8A00")
			else Color3.fromRGB(60, 56, 84)
		UIKit.tween(pip, 0.25, { BackgroundColor3 = target })
	end

	if bonusNext then
		self.RollGradient.Color = ColorSequence.new(BONUS_FROM, BONUS_TO)
		self.RollTitle.Text = "BONUS x2"
		self.RollSub.Text = "2x luck on this roll!"
		if not self.BonusPulse then
			self.BonusPulse = UIKit.tween(self.RollStroke, 0.5, { Thickness = 5, Transparency = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		end
	else
		self.RollGradient.Color = ColorSequence.new(ROLL_FROM, ROLL_TO)
		self.RollTitle.Text = if state.Settings.AutoRoll then "AUTO" else "ROLL"
		self.RollSub.Text = string.format("Bonus roll in %d", state.RollsUntilBonus)
		if self.BonusPulse then
			self.BonusPulse:Cancel()
			self.BonusPulse = nil
			UIKit.tween(self.RollStroke, 0.3, { Thickness = 2.5, Transparency = 0.15 })
		end
	end
end

-- Slides the bar off-screen during cutscenes and back afterwards.
function RollHUD.setVisible(self: any, visible: boolean)
	if self.Visible == visible then
		return
	end
	self.Visible = visible
	local target = if visible then UDim2.new(0.5, 0, 1, -24) else UDim2.new(0.5, 0, 1, 220)
	UIKit.tween(self.Root, if visible then 0.5 else 0.35, { Position = target }, if visible then Enum.EasingStyle.Back else Enum.EasingStyle.Quint)
end

return RollHUD
