--!strict
--[[
	Announcer
	  Mythic (100k+)          server-wide chat message in the Brainrot's colours
	  Transcendent (10M+)     chat message + animated banner sliding down from
	                          the top of the screen, delivered to every server
	                          through MessagingService (see RollService)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local BrainrotData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BrainrotData"))
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local INK = Color3.fromRGB(14, 8, 30)

local Announcer = {}

local bannerGui: any
local bannerQueue: { any } = {}
local bannerBusy = false

local function escape(text: string): string
	text = (string.gsub(text, "&", "&amp;"))
	text = (string.gsub(text, "<", "&lt;"))
	text = (string.gsub(text, ">", "&gt;"))
	return text
end

local function chat(text: string)
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if general and general:IsA("TextChannel") then
		general:DisplaySystemMessage(text)
	end
end

local function playBanner(data: any)
	local item = BrainrotData.ById[data.Id]
	if not item then
		return
	end
	local holder, surface = UIKit.card(bannerGui, UDim2.fromOffset(640, 92), UDim2.new(0.5, 0, 0, -120), Vector2.new(0.5, 0))
	surface.BackgroundColor3 = Color3.new(1, 1, 1)
	local gradient = UIKit.gradient(surface, UIKit.darken(item.StarColor, 0.55), Color3.fromRGB(10, 6, 24), 0)
	local stroke = UIKit.stroke(surface, item.StarColor, 3, 0)
	UIKit.sheen(surface)
	local stopFlow = UIKit.flowGradient(gradient, 1.4)

	local header = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 8),
		Size = UDim2.new(1, 0, 0, 22),
		Font = UIKit.FONT_HEAVY,
		Text = "GLOBAL ROLL",
		TextSize = 16,
		TextColor3 = UIKit.lighten(item.StarColor, 0.6),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(header, INK, 1.5, 0.2)

	local body = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 30),
		Size = UDim2.new(1, -32, 0, 52),
		Font = UIKit.FONT_DISPLAY,
		RichText = true,
		TextScaled = true,
		Text = string.format(
			"%s rolled <font color=\"#%s\">%s</font>  %s",
			escape(data.Player),
			item.StarColor:ToHex(),
			escape(item.Name),
			BrainrotData.formatOdds(item.Rarity)
		),
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 4,
		Parent = surface,
	})
	make("UITextSizeConstraint", { MaxTextSize = 30, Parent = body })
	UIKit.textStroke(body, INK, 2, 0)

	local pulse = UIKit.tween(stroke, 0.6, { Thickness = 6 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	UIKit.tween(holder, 0.7, { Position = UDim2.new(0.5, 0, 0, 70) }, Enum.EasingStyle.Back)
	task.wait(6)
	UIKit.tween(holder, 0.5, { Position = UDim2.new(0.5, 0, 0, -140) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	task.wait(0.5)
	pulse:Cancel()
	stopFlow()
	holder:Destroy()
end

local function pumpBanners()
	if bannerBusy then
		return
	end
	bannerBusy = true
	task.spawn(function()
		while #bannerQueue > 0 do
			playBanner(table.remove(bannerQueue, 1))
		end
		bannerBusy = false
	end)
end

function Announcer.init(remotes: Folder)
	bannerGui = make("ScreenGui", {
		Name = "BrainrotBanners",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 60,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})

	local announce = remotes:WaitForChild("Announce") :: RemoteEvent
	announce.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" or typeof(data.Player) ~= "string" then
			return
		end
		local item = BrainrotData.ById[data.Id]
		if not item then
			return
		end
		local tier = BrainrotData.TierByName[item.Tier]
		chat(string.format(
			"<font color=\"#%s\"><b>[%s]</b></font> %s rolled <font color=\"#%s\"><b>%s</b></font> (%s)",
			tier.Color:ToHex(),
			if data.Global then "GLOBAL" else string.upper(tier.Name),
			escape(data.Player),
			item.StarColor:ToHex(),
			escape(item.Name),
			BrainrotData.formatOdds(item.Rarity)
		))
		if data.Global then
			table.insert(bannerQueue, data)
			pumpBanners()
		end
	end)
end

return Announcer
