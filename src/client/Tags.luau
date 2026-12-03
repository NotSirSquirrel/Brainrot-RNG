--!strict
--[[
	Tags
	- Chat: [VIP+] / [VIP] prefixes for pass owners.
	- Overhead nameplate above every other player: VIP badge, display name,
	  and their equipped Brainrot in its colour with its tier.
	Built on each client from server-owned attributes (Pass_VIP, Pass_VIPPlus
	on the Player; Brainrot on the character), so tags can't be faked.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BrainrotData = require(Shared:WaitForChild("BrainrotData"))
local ColorUtil = require(Shared:WaitForChild("ColorUtil"))
local Gamepasses = require(Shared:WaitForChild("Gamepasses"))
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local INK = Color3.fromRGB(14, 8, 30)
local WHITE = Color3.new(1, 1, 1)

local Tags = {}

type Badge = { Text: string, Color: Color3 }

-- The best badge a player has, or nil.
function Tags.badgeFor(player: Player): Badge?
	if player:GetAttribute("Pass_VIPPlus") then
		return { Text = "VIP+", Color = (Gamepasses.ByKey :: any).VIPPlus.Color }
	elseif player:GetAttribute("Pass_VIP") then
		return { Text = "VIP", Color = (Gamepasses.ByKey :: any).VIP.Color }
	end
	return nil
end

---------------------------------------------------------------------------
-- Chat
---------------------------------------------------------------------------

local function installChatTags()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local properties = Instance.new("TextChatMessageProperties")
		local source = message.TextSource
		local sender = source and Players:GetPlayerByUserId(source.UserId)
		local badge = sender and Tags.badgeFor(sender)
		if badge then
			properties.PrefixText = string.format(
				"<font color=\"#%s\"><b>[%s]</b></font> %s",
				badge.Color:ToHex(),
				badge.Text,
				message.PrefixText
			)
		end
		return properties
	end
end

---------------------------------------------------------------------------
-- Nameplates
---------------------------------------------------------------------------

local function buildPlate(player: Player, character: Model)
	local head = character:WaitForChild("Head", 10)
	if not head or not head:IsA("BasePart") then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Our plate replaces the default name (only on this client).
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	local plate = make("BillboardGui", {
		Name = "BrainrotNameplate",
		Adornee = head,
		Size = UDim2.fromOffset(240, 62),
		StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0),
		MaxDistance = 90,
		LightInfluence = 0,
		ResetOnSpawn = false,
		Parent = head,
	})

	local row = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 30),
		Parent = plate,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = row,
	})

	local badgeLabel = make("TextLabel", {
		LayoutOrder = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		BackgroundColor3 = WHITE,
		Font = UIKit.FONT_HEAVY,
		Text = "",
		TextSize = 12,
		TextColor3 = INK,
		Visible = false,
		Parent = row,
	})
	UIKit.round(badgeLabel)
	make("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7), Parent = badgeLabel })
	UIKit.stroke(badgeLabel, INK, 1.5, 0.2)

	local nameLabel = make("TextLabel", {
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 30),
		BackgroundTransparency = 1,
		Font = UIKit.FONT_DISPLAY,
		Text = player.DisplayName,
		TextSize = 22,
		TextColor3 = WHITE,
		Parent = row,
	})
	UIKit.textStroke(nameLabel, INK, 2.5, 0)

	local brainrotLabel = make("TextLabel", {
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 1,
		Font = UIKit.FONT_DISPLAY,
		RichText = true,
		Text = "",
		TextScaled = true,
		TextColor3 = WHITE,
		Parent = plate,
	})
	make("UITextSizeConstraint", { MaxTextSize = 18, Parent = brainrotLabel })
	UIKit.textStroke(brainrotLabel, INK, 2, 0)

	local function refresh()
		local badge = Tags.badgeFor(player)
		badgeLabel.Visible = badge ~= nil
		if badge then
			badgeLabel.Text = badge.Text
			badgeLabel.BackgroundColor3 = badge.Color
			nameLabel.TextColor3 = UIKit.lighten(badge.Color, 0.55)
		else
			nameLabel.TextColor3 = WHITE
		end

		local id = character:GetAttribute("Brainrot")
		local item = if typeof(id) == "string" then BrainrotData.ById[id] else nil
		if item then
			local color = ColorUtil.readableOn(item.StarColor, INK)
			local tier = BrainrotData.TierByName[item.Tier]
			brainrotLabel.Text = string.format(
				"<font color=\"#%s\">%s</font> <font color=\"#%s\" size=\"13\">%s</font>",
				color:ToHex(),
				item.Name,
				tier.Color:ToHex(),
				string.upper(tier.Name)
			)
		else
			brainrotLabel.Text = ""
		end
	end

	character:GetAttributeChangedSignal("Brainrot"):Connect(refresh)
	player:GetAttributeChangedSignal("Pass_VIP"):Connect(refresh)
	player:GetAttributeChangedSignal("Pass_VIPPlus"):Connect(refresh)
	refresh()
end

local function watchPlayer(player: Player)
	if player == Players.LocalPlayer then
		return -- you don't need your own nameplate
	end
	player.CharacterAdded:Connect(function(character)
		buildPlate(player, character)
	end)
	if player.Character then
		task.spawn(buildPlate, player, player.Character)
	end
end

function Tags.start()
	installChatTags()
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

return Tags
