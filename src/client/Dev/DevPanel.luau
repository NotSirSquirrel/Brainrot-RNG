--!strict
--[[
	DevPanel (client, Studio only)
	A collapsible panel on the left of the screen during Studio play tests:
	  CHECKS    Run all checks (server + client, including a live cutscene)
	  CUTSCENE  Preview Spin / Star 4 / Star 8 / Global with a real Brainrot
	  AURA      Step through every Brainrot's aura on your own character
	Results appear in the panel and in the Output window.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BrainrotData = require(Shared:WaitForChild("BrainrotData"))
local Presentation = require(Shared:WaitForChild("Presentation"))
local TestKit = require(Shared:WaitForChild("TestKit"))

local DevPanel = {}

-- Filled in by start(); declared here so strict mode knows the shape.
DevPanel.addLine = nil :: ((text: string, color: Color3?) -> ())?
DevPanel.showResults = nil :: ((title: string, results: any) -> ())?

local INK = Color3.fromRGB(14, 8, 30)
local PASS = Color3.fromHex("5CFF9D")
local FAIL = Color3.fromHex("FF5A5A")

function DevPanel.start(deps: any)
	local UIKit = deps.UIKit
	local Cutscenes = deps.Cutscenes
	local runClientChecks: (full: boolean) -> TestKit.Results = deps.RunClientChecks
	local make = UIKit.make
	local player = Players.LocalPlayer
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local devRemote = remotes:WaitForChild("DevChecks", 10) :: RemoteEvent?

	local gui = make("ScreenGui", {
		Name = "BrainrotDevPanel",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 100,
		Parent = player:WaitForChild("PlayerGui"),
	})

	local holder, surface = UIKit.card(gui, UDim2.fromOffset(250, 420), UDim2.new(0, 12, 0.5, 0), Vector2.new(0, 0.5))
	surface.BackgroundColor3 = Color3.fromRGB(22, 20, 34)
	surface.BackgroundTransparency = 0.05
	UIKit.stroke(surface, Color3.fromRGB(110, 100, 160), 1.5, 0.3)

	local open = true
	local toggle = make("TextButton", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(1, 6, 0, 0),
		Size = UDim2.fromOffset(34, 34),
		BackgroundColor3 = Color3.fromRGB(22, 20, 34),
		Font = UIKit.FONT_DISPLAY,
		Text = "DEV",
		TextSize = 11,
		TextColor3 = Color3.new(1, 1, 1),
		Parent = holder,
	})
	UIKit.round(toggle)
	toggle.Activated:Connect(function()
		open = not open
		UIKit.tween(holder, 0.35, {
			Position = if open then UDim2.new(0, 12, 0.5, 0) else UDim2.new(0, -256, 0.5, 0),
		}, Enum.EasingStyle.Quint)
	end)

	local list = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.new(1, -20, 1, -20),
		ZIndex = 3,
		Parent = surface,
	})
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	local function heading(text: string)
		make("TextLabel", {
			LayoutOrder = nextOrder(),
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 16),
			Font = UIKit.FONT_HEAVY,
			Text = text,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.fromRGB(170, 160, 220),
			ZIndex = 4,
			Parent = list,
		})
	end

	local function row(): any
		local frame = make("Frame", {
			LayoutOrder = nextOrder(),
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 28),
			ZIndex = 4,
			Parent = list,
		})
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 4),
			Parent = frame,
		})
		return frame
	end

	local function button(parent: any, text: string, widthScale: number, onClick: () -> ())
		local b = make("TextButton", {
			Size = UDim2.new(widthScale, -4, 1, 0),
			BackgroundColor3 = Color3.fromRGB(70, 60, 120),
			AutoButtonColor = true,
			Font = UIKit.FONT_BODY,
			Text = text,
			TextSize = 13,
			TextColor3 = Color3.new(1, 1, 1),
			ZIndex = 5,
			Parent = parent,
		})
		UIKit.corner(b, UDim.new(0, 8))
		b.Activated:Connect(function()
			task.spawn(onClick)
		end)
		return b
	end

	local status = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Font = UIKit.FONT_BODY,
		Text = "",
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.new(1, 1, 1),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 4,
	})

	local log = make("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 150),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 4,
	})
	UIKit.corner(log, UDim.new(0, 8))
	local logText = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Code,
		Text = "",
		TextSize = 11,
		TextWrapped = true,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Color3.fromRGB(220, 220, 235),
		ZIndex = 5,
		Parent = log,
	})

	local lines: { string } = {}
	local function addLine(text: string, color: Color3?)
		local escaped = string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
		if color then
			escaped = string.format("<font color=\"#%s\">%s</font>", color:ToHex(), escaped)
		end
		table.insert(lines, escaped)
		while #lines > 60 do
			table.remove(lines, 1)
		end
		logText.Text = table.concat(lines, "\n")
		log.CanvasPosition = Vector2.new(0, 100000)
	end

	local function showResults(title: string, results: any)
		local ok = results.Failed == 0
		addLine(string.format("%s: %d passed, %d failed", title, results.Passed, results.Failed), if ok then PASS else FAIL)
		for _, failure in results.Failures do
			addLine("x " .. failure.Name, FAIL)
			addLine("  " .. failure.Message)
		end
		for _, note in results.Notes or {} do
			addLine("i " .. note, Color3.fromRGB(150, 180, 255))
		end
	end

	-- CHECKS
	heading("CHECKS")
	local checksRow = row()
	button(checksRow, "Run all checks", 1, function()
		addLine("Running checks...")
		if devRemote then
			devRemote:FireServer("Run")
		else
			addLine("Server checks unavailable (DevChecks remote missing)", FAIL)
		end
		local results = runClientChecks(true)
		showResults("Client", results)
		print(TestKit.format("[DevChecks] Client", results))
	end)

	-- CUTSCENES
	heading("CUTSCENE PREVIEW")
	local function preview(kind: string)
		local pool = {}
		for _, item in BrainrotData.List do
			if item.Cutscene == kind then
				table.insert(pool, item)
			end
		end
		local item = pool[math.random(1, #pool)]
		status.Text = "Playing: " .. item.Name
		Cutscenes.play({
			Id = item.Id,
			RollCount = 0,
			Bonus = false,
			Luck = 1,
			Biome = "Normal",
			Outcome = "Stored",
			Equipped = false,
			Quick = false,
			Duration = Presentation.reservedTime(kind :: any, false),
		})
		status.Text = ""
	end
	local cutsceneRow = row()
	button(cutsceneRow, "Spin", 0.25, function()
		preview("None")
	end)
	button(cutsceneRow, "Star 4", 0.25, function()
		preview("Star4")
	end)
	button(cutsceneRow, "Star 8", 0.25, function()
		preview("Star8")
	end)
	button(cutsceneRow, "Global", 0.25, function()
		preview("Global")
	end)

	-- AURAS
	heading("AURA PREVIEW")
	local auraIndex = 0
	local function showAura(index: number)
		local character = player.Character
		if not character then
			return
		end
		auraIndex = (index - 1) % #BrainrotData.List + 1
		local item = BrainrotData.List[auraIndex]
		character:SetAttribute("Brainrot", item.Id)
		status.Text = string.format("%s · %s · %s", item.Name, item.Tier, BrainrotData.formatOdds(item.Rarity))
	end
	local function jumpTier(direction: number)
		local current = BrainrotData.List[math.max(auraIndex, 1)]
		local tierOrder = BrainrotData.TierByName[current.Tier].Order
		local target = BrainrotData.Tiers[(tierOrder - 1 + direction) % #BrainrotData.Tiers + 1]
		showAura(BrainrotData.ByTier[target.Name][1].Index)
	end
	local auraRow = row()
	button(auraRow, "<< Tier", 0.25, function()
		jumpTier(-1)
	end)
	button(auraRow, "< Prev", 0.25, function()
		showAura(auraIndex - 1)
	end)
	button(auraRow, "Next >", 0.25, function()
		showAura(auraIndex + 1)
	end)
	button(auraRow, "Tier >>", 0.25, function()
		jumpTier(1)
	end)
	local clearRow = row()
	button(clearRow, "Back to my equipped Brainrot", 1, function()
		local character = player.Character
		if character then
			character:SetAttribute("Brainrot", player:GetAttribute("Brainrot") or "")
		end
		status.Text = ""
	end)

	status.LayoutOrder = nextOrder()
	status.Parent = list
	log.LayoutOrder = nextOrder()
	log.Parent = list

	if devRemote then
		devRemote.OnClientEvent:Connect(function(results)
			showResults("Server", results)
		end)
	end

	DevPanel.addLine = addLine
	DevPanel.showResults = showResults
end

return DevPanel
