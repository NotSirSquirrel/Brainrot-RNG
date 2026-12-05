--!strict
--[[
	RewardsUI
	The buttons down the left side of the screen and the Rewards window.

	  INVITE    opens Roblox's invite-friends prompt. Shows how much luck the
	            friends already here give you.
	  DAILY     the 7-day login streak. A red dot when today's is ready.
	  GIFTS     playtime presents. Counts down to the next one.

	The server (RewardsService) decides what can be claimed; this only asks.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")

local Rewards = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rewards"))
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(14, 8, 30)
local GOLD = Color3.fromHex("FFC83D")

local PANEL_SIZE = Vector2.new(780, 470)
local DAY_SIZE = Vector2.new(94, 118)
local GIFT_SIZE = Vector2.new(84, 104)

type SideButton = { Holder: any, Sub: TextLabel, Badge: TextLabel }
type DayCard = { Holder: any, Surface: Frame, Stroke: UIStroke, Check: TextLabel }
type GiftCard = { Holder: any, Surface: Frame, Stroke: UIStroke, Status: TextLabel, Button: TextButton }

local RewardsUI = {}

local actionRemote: RemoteEvent? = nil
local state: any = nil
local giftReadyAt: { number } = {} -- os.clock() when each gift unlocks
local dailyNextAt = 0
local isOpen = false

local sideGui: ScreenGui
local panelGui: ScreenGui
local dim: TextButton
local panelScale: UIScale
local panelHolder: Frame
local toast: TextLabel
local toastScale: UIScale
local inviteButton: SideButton
local dailyButton: SideButton
local giftsButton: SideButton
local dayCards: { DayCard } = {}
local giftCards: { GiftCard } = {}
local claimButton: TextButton
local claimHolder: any
local streakLabel: TextLabel

RewardsUI.fitScale = 1

local function clockText(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	if seconds >= 3600 then
		return string.format("%d:%02d:%02d", seconds // 3600, (seconds % 3600) // 60, seconds % 60)
	end
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function showToast(text: string, color: Color3)
	toast.Text = text
	toast.TextColor3 = color
	toast.TextTransparency = 0
	UIKit.punch(toastScale, 0.25, 0.5)
	task.delay(3, function()
		if toast.Text == text then
			UIKit.tween(toast, 0.6, { TextTransparency = 1 })
		end
	end)
end

local function send(action: string, index: number?)
	local remote = actionRemote
	if remote then
		remote:FireServer(action, index)
	end
end

---------------------------------------------------------------------------
-- Invite
---------------------------------------------------------------------------

function RewardsUI.invite()
	task.spawn(function()
		local player = Players.LocalPlayer
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if not ok or not can then
			showToast("Invites aren't available right now", Color3.fromHex("FF8A8A"))
			return
		end
		local prompted = pcall(function()
			local options: any = Instance.new("ExperienceInviteOptions")
			options.PromptMessage = "Roll Brainrots with me! Every friend in the server gives +10% luck."
			SocialService:PromptGameInvite(player, options)
		end)
		if not prompted then
			pcall(function()
				SocialService:PromptGameInvite(player)
			end)
		end
	end)
end

---------------------------------------------------------------------------
-- Side buttons
---------------------------------------------------------------------------

local function sideButton(parent: Instance, order: number, title: string, from: Color3, to: Color3, onClick: () -> ()): SideButton
	local holder, surface = UIKit.card(parent, UDim2.fromOffset(150, 54), UDim2.new(), Vector2.zero)
	holder.LayoutOrder = order
	surface.BackgroundColor3 = WHITE
	local gradient = UIKit.gradient(surface, from, to, 100)
	UIKit.stroke(surface, WHITE, 2, 0.15)
	UIKit.sheen(surface)
	UIKit.flowGradient(gradient, 0.6)
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 0, 26),
		Font = UIKit.FONT_DISPLAY,
		Text = title,
		TextSize = 21,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(label, INK, 2, 0.1)
	local sub = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(4, 30),
		Size = UDim2.new(1, -8, 0, 18),
		Font = UIKit.FONT_BODY,
		Text = "",
		TextSize = 12,
		TextScaled = false,
		TextColor3 = Color3.fromRGB(245, 245, 255),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(sub, INK, 1.2, 0.3)
	local badge = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = Color3.fromHex("FF3B3B"),
		Font = UIKit.FONT_DISPLAY,
		Text = "!",
		TextSize = 16,
		TextColor3 = WHITE,
		Visible = false,
		ZIndex = 8,
		Parent = surface,
	})
	UIKit.round(badge)
	UIKit.stroke(badge, WHITE, 2, 0)
	local button = make("TextButton", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 10,
		Parent = surface,
	})
	UIKit.pressable(button, holder.Scale)
	button.Activated:Connect(onClick)
	return { Holder = holder, Sub = sub, Badge = badge }
end

local function setBadge(side: SideButton, text: string?)
	local was = side.Badge.Visible
	side.Badge.Visible = text ~= nil
	if text then
		side.Badge.Text = text
		if not was then
			UIKit.punch(side.Holder.Scale, 0.15, 0.5)
		end
	end
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------

local function sectionTitle(parent: Instance, text: string, y: number): TextLabel
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(24, y),
		Size = UDim2.new(1, -48, 0, 24),
		Font = UIKit.FONT_DISPLAY,
		Text = text,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = parent,
	})
	UIKit.textStroke(label, INK, 2, 0.2)
	return label
end

local function rewardIcon(reward: Rewards.Reward): string
	if reward.Luck and not reward.Cash then
		return "LUCK"
	elseif reward.Materials and reward.Luck then
		return "MEGA"
	elseif reward.Materials then
		return "$+"
	end
	return "$"
end

local function rewardShort(reward: Rewards.Reward): string
	local lines: { string } = {}
	if reward.Cash then
		table.insert(lines, "$" .. tostring(reward.Cash))
	end
	if reward.Materials then
		local n = 0
		for _, count in reward.Materials do
			n += count
		end
		table.insert(lines, n .. " materials")
	end
	local luck = reward.Luck
	if luck then
		table.insert(lines, if luck.Kind == "Additive"
			then string.format("+%d%% luck", math.floor(luck.Value * 100 + 0.5))
			else string.format("x%g luck", luck.Value))
	end
	return table.concat(lines, "\n")
end

local function buildDay(parent: Instance, day: number, reward: Rewards.Reward): DayCard
	local holder, surface = UIKit.card(parent, UDim2.fromOffset(DAY_SIZE.X, DAY_SIZE.Y), UDim2.new(), Vector2.zero)
	holder.LayoutOrder = day
	surface.BackgroundColor3 = WHITE
	local big = day == #Rewards.DAILY
	UIKit.gradient(surface, if big then Color3.fromHex("FFB347") else Color3.fromRGB(70, 60, 110), if big then Color3.fromHex("C2410C") else Color3.fromRGB(36, 30, 60), 90)
	local stroke = UIKit.stroke(surface, if big then GOLD else Color3.fromRGB(120, 110, 170), 2, 0.2)
	UIKit.sheen(surface)
	local top = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 0, 20),
		Font = UIKit.FONT_DISPLAY,
		Text = "DAY " .. day,
		TextSize = 17,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(top, INK, 1.5, 0.2)
	local icon = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 26),
		Size = UDim2.fromOffset(44, 34),
		BackgroundColor3 = if reward.Luck then Color3.fromHex("56F28A") else GOLD,
		Font = UIKit.FONT_DISPLAY,
		Text = rewardIcon(reward),
		TextSize = 16,
		TextColor3 = INK,
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.corner(icon, UDim.new(0, 10))
	UIKit.stroke(icon, WHITE, 1.5, 0.2)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(2, 64),
		Size = UDim2.new(1, -4, 1, -66),
		Font = UIKit.FONT_BODY,
		Text = rewardShort(reward),
		TextSize = 12,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Color3.fromRGB(235, 230, 255),
		ZIndex = 4,
		Parent = surface,
	})
	local check = make("TextLabel", {
		BackgroundTransparency = 0.25,
		BackgroundColor3 = Color3.fromRGB(10, 40, 20),
		Size = UDim2.fromScale(1, 1),
		Font = UIKit.FONT_DISPLAY,
		Text = "GOT IT",
		TextSize = 18,
		TextColor3 = Color3.fromHex("56F28A"),
		Visible = false,
		ZIndex = 6,
		Parent = surface,
	})
	UIKit.corner(check, UDim.new(0, 16))
	UIKit.textStroke(check, INK, 2, 0)
	return { Holder = holder, Surface = surface, Stroke = stroke, Check = check }
end

local function buildGift(parent: Instance, index: number, gift: Rewards.Gift): GiftCard
	local holder, surface = UIKit.card(parent, UDim2.fromOffset(GIFT_SIZE.X, GIFT_SIZE.Y), UDim2.new(), Vector2.zero)
	holder.LayoutOrder = index
	surface.BackgroundColor3 = WHITE
	UIKit.gradient(surface, Color3.fromRGB(150, 80, 230), Color3.fromRGB(60, 30, 110), 90)
	local stroke = UIKit.stroke(surface, Color3.fromRGB(200, 160, 255), 2, 0.3)
	UIKit.sheen(surface)
	-- A little present: box, lid and ribbon.
	local box = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(36, 28),
		BackgroundColor3 = Color3.fromHex("FF5AA8"),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.corner(box, UDim.new(0, 5))
	make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.new(1, 6, 0, 9), BackgroundColor3 = Color3.fromHex("FF7FC0"), ZIndex = 5, Parent = box })
	make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.new(0, 7, 1, 4), BackgroundColor3 = GOLD, ZIndex = 6, Parent = box })
	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(2, 44),
		Size = UDim2.new(1, -4, 0, 30),
		Font = UIKit.FONT_BODY,
		Text = rewardShort(gift.Reward),
		TextSize = 10,
		TextWrapped = true,
		TextColor3 = Color3.fromRGB(240, 230, 255),
		ZIndex = 4,
		Parent = surface,
	})
	local status = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.new(1, -8, 0, 20),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.4,
		Font = UIKit.FONT_DISPLAY,
		Text = gift.Minutes .. " min",
		TextSize = 13,
		TextColor3 = WHITE,
		ZIndex = 5,
		Parent = surface,
	})
	UIKit.round(status)
	local button = make("TextButton", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 10,
		Parent = surface,
	})
	UIKit.pressable(button, holder.Scale)
	button.Activated:Connect(function()
		send("ClaimGift", index)
	end)
	return { Holder = holder, Surface = surface, Stroke = stroke, Status = status, Button = button }
end

local function buildPanel()
	panelGui = make("ScreenGui", {
		Name = "BrainrotRewards",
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
		Parent = panelGui,
	})
	dim.Activated:Connect(function()
		RewardsUI.close()
	end)

	local holder, surface = UIKit.card(panelGui, UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y), UDim2.fromScale(0.5, 0.5))
	holder.ZIndex = 5
	panelHolder = holder
	panelScale = holder.Scale
	surface.BackgroundColor3 = WHITE
	UIKit.gradient(surface, Color3.fromRGB(32, 26, 54), Color3.fromRGB(14, 10, 26), 90)
	UIKit.stroke(surface, Color3.fromHex("FF7FC0"), 2.5, 0.1)

	local title = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(22, 12),
		Size = UDim2.new(1, -90, 0, 36),
		Font = UIKit.FONT_DISPLAY,
		Text = "REWARDS",
		TextSize = 34,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = surface,
	})
	local titleGradient = UIKit.gradient(title, Color3.fromHex("FFD1EC"), Color3.fromHex("FF5AA8"), 90)
	UIKit.textStroke(title, INK, 3, 0)
	UIKit.flowGradient(titleGradient, 0.5)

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
		RewardsUI.close()
	end)

	-- Daily row
	sectionTitle(surface, "DAILY STREAK", 58)
	streakLabel = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(200, 60),
		Size = UDim2.new(1, -230, 0, 22),
		Font = UIKit.FONT_BODY,
		Text = "",
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(210, 200, 240),
		ZIndex = 4,
		Parent = surface,
	})
	local days = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 88),
		Size = UDim2.new(1, -40, 0, DAY_SIZE.Y + 6),
		ZIndex = 3,
		Parent = surface,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = days,
	})
	for day, reward in Rewards.DAILY do
		dayCards[day] = buildDay(days, day, reward)
	end

	local claimSurface
	claimHolder, claimSurface = UIKit.card(surface, UDim2.fromOffset(200, 44), UDim2.new(0.5, 0, 0, 240), Vector2.new(0.5, 0))
	claimSurface.BackgroundColor3 = WHITE
	UIKit.flowGradient(UIKit.gradient(claimSurface, Color3.fromHex("7CFFB0"), Color3.fromHex("1DB954"), 100), 0.7)
	UIKit.stroke(claimSurface, WHITE, 2, 0.15)
	UIKit.sheen(claimSurface)
	claimButton = make("TextButton", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = UIKit.FONT_DISPLAY,
		Text = "CLAIM",
		TextSize = 22,
		TextColor3 = WHITE,
		ZIndex = 10,
		Parent = claimSurface,
	})
	UIKit.textStroke(claimButton, INK, 2, 0.1)
	UIKit.pressable(claimButton, claimHolder.Scale)
	claimButton.Activated:Connect(function()
		send("ClaimDaily")
	end)

	-- Gifts row
	sectionTitle(surface, "PLAYTIME GIFTS", 300)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(220, 302),
		Size = UDim2.new(1, -250, 0, 22),
		Font = UIKit.FONT_BODY,
		Text = "Keep playing to open more. They reset each time you join.",
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(210, 200, 240),
		ZIndex = 4,
		Parent = surface,
	})
	local gifts = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 332),
		Size = UDim2.new(1, -40, 0, GIFT_SIZE.Y + 6),
		ZIndex = 3,
		Parent = surface,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = gifts,
	})
	for i, gift in Rewards.GIFTS do
		giftCards[i] = buildGift(gifts, i, gift)
	end

	toast = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 10),
		Size = UDim2.new(1.2, 0, 0, 30),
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

	local function rescale()
		local viewport = workspace.CurrentCamera.ViewportSize
		RewardsUI.fitScale = math.min(1, (viewport.X - 24) / PANEL_SIZE.X, (viewport.Y - 70) / PANEL_SIZE.Y)
		if isOpen then
			panelScale.Scale = RewardsUI.fitScale
		end
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()
end

local function buildSide()
	sideGui = make("ScreenGui", {
		Name = "BrainrotSideButtons",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 6,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local stack = make("Frame", {
		Name = "Stack",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, -10),
		Size = UDim2.fromOffset(150, 3 * 54 + 2 * 12),
		BackgroundTransparency = 1,
		Parent = sideGui,
	})
	local scale = make("UIScale", { Parent = stack })
	make("UIListLayout", {
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = stack,
	})
	inviteButton = sideButton(stack, 1, "INVITE", Color3.fromHex("7CFFB0"), Color3.fromHex("12A150"), RewardsUI.invite)
	inviteButton.Sub.Text = "+10% luck per friend"
	dailyButton = sideButton(stack, 2, "DAILY", Color3.fromHex("FFE36B"), Color3.fromHex("FF6A00"), function()
		RewardsUI.open()
	end)
	giftsButton = sideButton(stack, 3, "GIFTS", Color3.fromHex("E3A8FF"), Color3.fromHex("8A3FFC"), function()
		RewardsUI.open()
	end)
	-- Smaller on short screens (phones held sideways).
	local function rescale()
		local viewport = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(viewport.Y / 760, 0.62, 1)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()
	RewardsUI.SideStack = stack
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

local function render()
	if not state then
		return
	end
	local now = os.clock()
	local daily = state.Daily

	-- Invite button: what the friends here already give.
	if state.Friends > 0 then
		inviteButton.Sub.Text = string.format("%d friend%s: +%d%% luck", state.Friends, if state.Friends == 1 then "" else "s", math.floor(state.FriendLuck * 100 + 0.5))
	else
		inviteButton.Sub.Text = "+10% luck per friend"
	end

	-- Daily button and cards
	if daily.CanClaim then
		dailyButton.Sub.Text = "Day " .. daily.Day .. " ready!"
		setBadge(dailyButton, "!")
	else
		dailyButton.Sub.Text = "Next in " .. clockText(dailyNextAt - now)
		setBadge(dailyButton, nil)
	end
	for day, card in dayCards do
		local done = if daily.CanClaim then day < daily.Day else day <= daily.Day
		card.Check.Visible = done
		local current = day == daily.Day
		card.Stroke.Thickness = if current then 4 else 2
		card.Stroke.Color = if current then Color3.fromHex("7CFFB0") elseif day == #dayCards then GOLD else Color3.fromRGB(120, 110, 170)
	end
	streakLabel.Text = if daily.CanClaim
		then string.format("Streak: %d day%s. Come back every day for bigger rewards!", daily.Streak, if daily.Streak == 1 then "" else "s")
		else string.format("Streak: %d day%s. Next reward in %s", daily.Streak, if daily.Streak == 1 then "" else "s", clockText(dailyNextAt - now))
	claimButton.Text = if daily.CanClaim then "CLAIM DAY " .. daily.Day else "CLAIMED"
	claimButton.AutoButtonColor = daily.CanClaim
	claimHolder.Visible = true

	-- Gifts
	local ready = 0
	local nextWait: number? = nil
	for i, card in giftCards do
		local info = state.Gifts[i]
		if info then
			local wait = math.max(0, (giftReadyAt[i] or 0) - now)
			if info.Claimed then
				card.Status.Text = "OPENED"
				card.Status.TextColor3 = Color3.fromRGB(160, 150, 190)
				card.Surface.BackgroundTransparency = 0
				card.Stroke.Color = Color3.fromRGB(90, 80, 120)
			elseif wait <= 0 then
				ready += 1
				card.Status.Text = "OPEN!"
				card.Status.TextColor3 = Color3.fromHex("7CFFB0")
				card.Stroke.Color = Color3.fromHex("7CFFB0")
			else
				card.Status.Text = clockText(wait)
				card.Status.TextColor3 = WHITE
				card.Stroke.Color = Color3.fromRGB(200, 160, 255)
				if not nextWait or wait < nextWait then
					nextWait = wait
				end
			end
		end
	end
	if ready > 0 then
		giftsButton.Sub.Text = ready .. " ready to open!"
		setBadge(giftsButton, tostring(ready))
	else
		giftsButton.Sub.Text = if nextWait then "Next in " .. clockText(nextWait) else "All opened!"
		setBadge(giftsButton, nil)
	end
end

function RewardsUI.applyState(data: any)
	if type(data) ~= "table" or type(data.Daily) ~= "table" or type(data.Gifts) ~= "table" then
		return
	end
	state = data
	local now = os.clock()
	dailyNextAt = now + (tonumber(data.Daily.NextIn) or 0)
	for i, info in data.Gifts do
		giftReadyAt[i] = now + (tonumber(info.Wait) or 0)
	end
	if type(data.Message) == "string" then
		local good = not string.find(data.Message, "^Come back") and not string.find(data.Message, "^Not ready") and not string.find(data.Message, "^Already")
		showToast(data.Message, if good then Color3.fromHex("7CFFB0") else Color3.fromHex("FFB0B0"))
		if good and isOpen then
			UIKit.punch(panelScale, 0.03, 0.4)
		end
	end
	render()
end

function RewardsUI.open()
	if isOpen or not panelGui then
		return
	end
	isOpen = true
	panelGui.Enabled = true
	dim.BackgroundTransparency = 1
	UIKit.tween(dim, 0.25, { BackgroundTransparency = 0.45 })
	panelScale.Scale = RewardsUI.fitScale * 0.8
	UIKit.tween(panelScale, 0.4, { Scale = RewardsUI.fitScale }, Enum.EasingStyle.Back)
	render()
end

function RewardsUI.close()
	if not isOpen then
		return
	end
	isOpen = false
	UIKit.tween(dim, 0.2, { BackgroundTransparency = 1 })
	UIKit.tween(panelScale, 0.2, { Scale = RewardsUI.fitScale * 0.85 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.2, function()
		if not isOpen then
			panelGui.Enabled = false
		end
	end)
end

function RewardsUI.isOpen(): boolean
	return isOpen
end

function RewardsUI.start(remotes: Folder)
	buildSide()
	buildPanel()
	task.spawn(function()
		actionRemote = remotes:WaitForChild("RewardsAction") :: RemoteEvent
		local sync = remotes:WaitForChild("RewardsSync") :: RemoteEvent
		sync.OnClientEvent:Connect(RewardsUI.applyState)
		send("Sync")
	end)
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= 0.5 then
			accumulator = 0
			render()
		end
	end)
end

RewardsUI._test = {
	getPanel = function(): Frame
		return panelHolder
	end,
	getSideButtons = function(): { any }
		return { inviteButton.Holder, dailyButton.Holder, giftsButton.Holder }
	end,
	getDayCards = function(): { DayCard }
		return dayCards
	end,
	getGiftCards = function(): { GiftCard }
		return giftCards
	end,
}

return RewardsUI
