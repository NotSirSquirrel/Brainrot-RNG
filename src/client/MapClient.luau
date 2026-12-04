--!strict
--[[
	MapClient
	Shows the map's toasts (obby complete, secret found) and animates map
	decorations locally: parts tagged "MapSpin" turn slowly, and those with a
	Bob attribute float up and down. Purely visual: the server still uses the
	parts' real positions for touches.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local INK = Color3.fromRGB(20, 16, 30)
local SPIN_TAG = "MapSpin"
local TOAST_TIME = 3.2

local MapClient = {}

local spinning: { [BasePart]: CFrame } = {}
local toastHolder: any
local toastTitle: any
local toastText: any
local toastScale: UIScale
local toastStroke: UIStroke
local toastToken = 0

local function buildToast()
	local gui = make("ScreenGui", {
		Name = "MapToasts",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 5,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local holder, surface = UIKit.card(gui, UDim2.fromOffset(420, 84), UDim2.new(0.5, 0, 0, 96), Vector2.new(0.5, 0))
	holder.Visible = false
	surface.BackgroundColor3 = Color3.new(1, 1, 1)
	UIKit.gradient(surface, Color3.fromRGB(40, 34, 66), Color3.fromRGB(20, 16, 34), 90)
	toastStroke = UIKit.stroke(surface, Color3.new(1, 1, 1), 2.5, 0.1)
	toastTitle = make("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -24, 0, 36),
		Font = UIKit.FONT_DISPLAY,
		TextScaled = true,
		Text = "",
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 4,
		Parent = surface,
	})
	make("UITextSizeConstraint", { MaxTextSize = 30, Parent = toastTitle })
	UIKit.textStroke(toastTitle, INK, 2.5, 0)
	toastText = make("TextLabel", {
		Name = "Text",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 46),
		Size = UDim2.new(1, -24, 0, 26),
		Font = UIKit.FONT_BODY,
		TextScaled = true,
		Text = "",
		TextColor3 = Color3.fromRGB(230, 225, 255),
		ZIndex = 4,
		Parent = surface,
	})
	make("UITextSizeConstraint", { MaxTextSize = 20, Parent = toastText })
	toastHolder = holder
	toastScale = holder:FindFirstChildOfClass("UIScale") or make("UIScale", { Scale = 1, Parent = holder })
end

function MapClient.showToast(title: string, text: string, color: Color3)
	toastToken += 1
	local token = toastToken
	toastTitle.Text = title
	toastTitle.TextColor3 = color
	toastText.Text = text
	toastStroke.Color = color
	toastHolder.Visible = true
	toastScale.Scale = 0.6
	UIKit.tween(toastScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(TOAST_TIME, function()
		if token == toastToken then
			UIKit.tween(toastScale, 0.25, { Scale = 0 })
			task.delay(0.25, function()
				if token == toastToken then
					toastHolder.Visible = false
				end
			end)
		end
	end)
end

local function track(instance: Instance)
	if instance:IsA("BasePart") then
		spinning[instance] = instance.CFrame
	end
end

function MapClient.start(remotes: Folder)
	buildToast()

	task.spawn(function()
		local event = remotes:WaitForChild("MapEvent") :: RemoteEvent
		event.OnClientEvent:Connect(function(data: any)
			if type(data) ~= "table" or type(data.Title) ~= "string" or type(data.Text) ~= "string" then
				return
			end
			local ok, color = pcall(Color3.fromHex, data.Color)
			MapClient.showToast(data.Title, data.Text, if ok then color else Color3.new(1, 1, 1))
			if data.Kind == "Secret" or data.Kind == "Obby" then
				UIKit.punch(toastScale, 0.15, 0.4)
			end
		end)
	end)

	for _, instance in CollectionService:GetTagged(SPIN_TAG) do
		track(instance)
	end
	CollectionService:GetInstanceAddedSignal(SPIN_TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(SPIN_TAG):Connect(function(instance)
		spinning[instance :: any] = nil
	end)

	local t = 0
	RunService.RenderStepped:Connect(function(dt: number)
		t += dt
		for spinPart, base in spinning do
			if not spinPart.Parent then
				spinning[spinPart] = nil
				continue
			end
			local speed = spinPart:GetAttribute("SpinSpeed")
			local angle = t * (if type(speed) == "number" then speed else 1.2)
			local bob = if spinPart:GetAttribute("Bob") then math.sin(t * 2 + base.Position.X) * 0.5 else 0
			spinPart.CFrame = CFrame.new(base.Position + Vector3.new(0, bob, 0)) * CFrame.Angles(0, angle, 0) * base.Rotation
		end
	end)
end

MapClient._test = {
	getToast = function()
		return toastHolder
	end,
	spinCount = function(): number
		local n = 0
		for _ in spinning do
			n += 1
		end
		return n
	end,
}

return MapClient
