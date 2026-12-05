--!strict
--[[
	VisualChecks (client, Studio only)
	Checks that things LOOK right, using the real UI and the real renderer:
	  - HUD fits on screen (this window, and simulated phone/tablet/desktop)
	    and the buttons don't overlap
	  - every Brainrot name fits its card and reveal at a readable size
	  - every name colour is readable on the dark card
	  - 4- and 8-point stars are built with the right number of rays
	  - every tier's aura has exactly the layers it should, motes can't
	    collide with anything, god-tier post effects switch on and off
	  - auras clean up fully when unequipped
	  - every Brainrot has a 3D figure; the equipped one floats behind its
	    owner facing the camera; the roll pictures frame it on screen
	  - every creature kind has a builder and faces the viewer
	  - map toasts fit on screen and the map's decorations animate
	  - the inventory window fits, has a picture on every card, and the
	    settings tab is readable
	  - the Forge window fits on screen with every gauntlet row readable
	  - (full run only) a real Star4 cutscene plays in its time budget and
	    leaves the screen clean afterwards
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local MIN_CARD_TEXT = 18
local MIN_REVEAL_TEXT = 28

local function frames(n: number)
	for _ = 1, n do
		RunService.RenderStepped:Wait()
	end
end

local function rectOf(gui: GuiObject): (Vector2, Vector2)
	return gui.AbsolutePosition, gui.AbsolutePosition + gui.AbsoluteSize
end

local function overlaps(a: GuiObject, b: GuiObject): boolean
	local aMin, aMax = rectOf(a)
	local bMin, bMax = rectOf(b)
	return aMin.X < bMax.X and bMin.X < aMax.X and aMin.Y < bMax.Y and bMin.Y < aMax.Y
end

-- Largest text size (<= max) at which `text` fits on one line in `width`.
local function fittingSize(text: string, font: Enum.Font, width: number, max: number): number
	for size = max, 6, -1 do
		local bounds = TextService:GetTextSize(text, size, font, Vector2.new(100000, 100000))
		if bounds.X <= width then
			return size
		end
	end
	return 0
end

return function(t: any, deps: any)
	local hud = deps.Hud
	local Cutscenes = deps.Cutscenes
	local AuraRenderer = deps.AuraRenderer
	local BrainrotData = deps.BrainrotData
	local ColorUtil = deps.ColorUtil
	local Presentation = deps.Presentation
	local RollHUD = deps.RollHUD
	local UIKit = deps.UIKit
	local full: boolean = deps.Full == true
	local player = Players.LocalPlayer

	t.describe("HUD layout", function()
		t.it("fits on this screen with no overlapping buttons", function()
			hud:setVisible(true)
			frames(40) -- let the slide-in tween settle
			local viewport = workspace.CurrentCamera.ViewportSize
			local parts: { [string]: GuiObject } = {
				Roll = hud.RollHolder,
				AutoRoll = hud.AutoToggle.Holder,
				QuickRoll = hud.QuickToggle.Holder,
				Luck = hud.LuckHolder,
				Store = hud.StoreHolder,
				Inventory = hud.InventoryHolder,
			}
			for name, gui in parts do
				local min, max = rectOf(gui)
				t.check(
					min.X >= 0 and min.Y >= 0 and max.X <= viewport.X and max.Y <= viewport.Y,
					string.format("%s is off-screen (%d,%d)-(%d,%d) in %dx%d", name, min.X, min.Y, max.X, max.Y, viewport.X, viewport.Y)
				)
			end
			local names = { "Roll", "AutoRoll", "QuickRoll", "Luck", "Store", "Inventory" }
			for i = 1, #names do
				for j = i + 1, #names do
					t.check(not overlaps(parts[names[i]], parts[names[j]]), names[i] .. " overlaps " .. names[j])
				end
			end
		end)

		t.it("scales to fit phone, tablet and desktop screens", function()
			local screens: { [string]: Vector2 } = {
				["iPhone SE landscape"] = Vector2.new(667, 375),
				["Small Android landscape"] = Vector2.new(640, 360),
				["iPad"] = Vector2.new(1024, 768),
				["1080p"] = Vector2.new(1920, 1080),
			}
			for name, size in screens do
				local scale = RollHUD.scaleFor(size)
				local width = RollHUD.DESIGN_SIZE.X * scale
				local height = RollHUD.DESIGN_SIZE.Y * scale
				t.check(width <= size.X - 20, string.format("%s: bar is %dpx wide on a %dpx screen", name, width, size.X))
				t.check(height <= size.Y * 0.45, string.format("%s: bar covers too much height", name))
				t.check(scale >= 0.5, string.format("%s: bar shrinks to %.2f, buttons too small to tap", name, scale))
			end
		end)
	end)

	t.describe("store", function()
		local Store = deps.Store

		local function textFits(label: any, what: string)
			t.check(label.TextFits, what .. " text is cut off: " .. string.gsub(label.Text, "\n", " / "))
		end

		t.it("opens on screen with every pass card inside the panel", function()
			Store.open(nil)
			frames(40) -- let the open tween settle
			local viewport = workspace.CurrentCamera.ViewportSize
			local panel = Store._test.getPanel()
			local pMin, pMax = rectOf(panel)
			t.check(
				pMin.X >= 0 and pMin.Y >= 0 and pMax.X <= viewport.X and pMax.Y <= viewport.Y,
				string.format("store panel is off-screen in a %dx%d window", viewport.X, viewport.Y)
			)
			local count = 0
			for key, card in Store._test.getCards() do
				count += 1
				local cMin, cMax = rectOf(card.Holder)
				t.check(
					cMin.X >= pMin.X and cMin.Y >= pMin.Y and cMax.X <= pMax.X and cMax.Y <= pMax.Y,
					key .. " card spills out of the store panel"
				)
			end
			t.eq(count, #deps.Gamepasses.List, "store cards")
		end)

		t.it("fits every pass's name, tagline, perks and button text", function()
			for key, card in Store._test.getCards() do
				local surface = card.Holder:FindFirstChild("Surface")
				textFits(surface:FindFirstChild("PassName"), key .. " name")
				textFits(surface:FindFirstChild("Tagline"), key .. " tagline")
				textFits(surface:FindFirstChild("Perks"), key .. " perks")
				textFits(card.Button, key .. " button")
			end
		end)

		t.it("closes cleanly", function()
			Store.close()
			frames(20)
			t.check(not Store.isOpen(), "store still open")
		end)

		t.it("locks the Quick Roll toggle unless the pass is owned", function()
			local state = hud.State
			t.check(state ~= nil, "no StateSync received yet")
			local ownsQuick = state.Passes and state.Passes.QuickRoll == true
			t.eq(hud.QuickToggle.Locked, not ownsQuick, "Quick Roll lock")
			t.eq(hud.QuickToggle.LockBadge.Visible, not ownsQuick, "PASS badge")
		end)
	end)

	t.describe("text", function()
		t.it("fits every Brainrot name on the result card at a readable size", function()
			local label = Cutscenes._test.getCardName()
			local width = label.AbsoluteSize.X - 32 -- UIPadding left + right
			t.check(width > 100, "result card name label has no width")
			local tooSmall = {}
			for _, item in BrainrotData.List do
				local size = fittingSize(item.Name, label.Font, width, 42)
				if size < MIN_CARD_TEXT then
					table.insert(tooSmall, string.format("%s (%dpx)", item.Name, size))
				end
			end
			t.check(#tooSmall == 0, "names too small on the card: " .. table.concat(tooSmall, ", "))
		end)

		t.it("fits every Brainrot name in the big reveal at a readable size", function()
			local label = Cutscenes._test.getRevealName()
			local width = workspace.CurrentCamera.ViewportSize.X * 0.9
			local tooSmall = {}
			for _, item in BrainrotData.List do
				local size = fittingSize(item.Name, label.Font, width, 96)
				if size < MIN_REVEAL_TEXT then
					table.insert(tooSmall, string.format("%s (%dpx)", item.Name, size))
				end
			end
			t.check(#tooSmall == 0, "names too small in the reveal: " .. table.concat(tooSmall, ", "))
		end)

		t.it("colours every name readably on the dark card", function()
			for _, item in BrainrotData.List do
				local gradient = Cutscenes._test.nameGradientFor(item)
				for _, keypoint in gradient.Keypoints do
					local ratio = ColorUtil.contrast(keypoint.Value, ColorUtil.CARD_BACKGROUND)
					t.check(
						ratio >= ColorUtil.MIN_TEXT_CONTRAST,
						string.format("%s name colour is only %.2f:1", item.Name, ratio)
					)
				end
			end
		end)
	end)

	t.describe("stars", function()
		t.it("builds 4- and 8-point stars with the right rays", function()
			local holder = UIKit.make("ScreenGui", { Name = "StarCheck", Enabled = false, Parent = player.PlayerGui })
			for _, points in { 4, 8 } do
				local star = Cutscenes._test.buildStar(holder, Color3.new(1, 0, 1), points, 300, 5)
				-- one coloured body + one white core per ray, so 2 frames per bar
				t.eq(#star.Rays, points, points .. "-point star ray frames")
				t.eq(#star.Glows, 4, "glow layers")
				t.check(star.Core ~= nil, "star has no core")
			end
			holder:Destroy()
		end)
	end)

	t.describe("auras", function()
		local character = player.Character or player.CharacterAdded:Wait()
		local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart
		local originalId = character:GetAttribute("Brainrot")

		local function equipLocally(id: string)
			character:SetAttribute("Brainrot", id)
			frames(3)
		end

		local function expectedEmitters(item: any, style: any): number
			local count = 1
			if style.Wisps then
				count += 1
			end
			if style.Pillar then
				count += 1
			end
			if item.NativeBiome == "GrimaceStorm" or item.NativeBiome == "SigmaEclipse" then
				count += 1
			end
			return count
		end

		local previousInstances: { Instance } = {}

		for _, tier in BrainrotData.Tiers do
			t.it(tier.Name .. " aura has every layer it should", function()
				local item = BrainrotData.ByTier[tier.Name][1]
				local style = AuraRenderer._test.STYLES[tier.Name]
				equipLocally(item.Id)
				local aura = AuraRenderer._test.getAura(character)
				t.check(aura ~= nil, "no aura was built for " .. item.Name)
				t.eq(aura.Item, item, "aura shows the wrong Brainrot")

				t.eq(#aura.Emitters, expectedEmitters(item, style), "particle emitter count")
				for _, emitter in aura.Emitters do
					t.check(emitter.Enabled and emitter.Rate > 0, emitter.Name .. " is not emitting")
					t.check(emitter.Texture ~= "", emitter.Name .. " has no texture")
					t.check(emitter.LightEmission >= 0 and emitter.LightEmission <= 1, emitter.Name .. " LightEmission out of range")
					t.check(emitter:IsDescendantOf(character), emitter.Name .. " is not on the character")
				end

				local trails, highlights, lights = 0, 0, 0
				for _, instance in aura.Instances do
					if instance:IsA("Trail") then
						trails += 1
					elseif instance:IsA("Highlight") then
						highlights += 1
					elseif instance:IsA("PointLight") then
						lights += 1
					end
				end
				t.eq(trails, if style.Trail then 1 else 0, "trails")
				t.eq(lights, 1, "point lights")
				if style.Highlight and AuraRenderer._test.highlightCount() <= AuraRenderer._test.MAX_HIGHLIGHTS then
					t.eq(highlights, 1, "highlight outline")
				elseif not style.Highlight then
					t.eq(highlights, 0, "highlight outline")
				end

				t.eq(#aura.Beams, style.Beams, "helix beams")
				for _, beam in aura.Beams do
					t.check(beam.Beam.Attachment0 == beam.A0 and beam.Beam.Attachment1 == beam.A1, "beam is not wired to its attachments")
				end

				t.eq(#aura.Motes, style.Motes, "orbiting motes")
				frames(5)
				for _, mote in aura.Motes do
					local part = mote.Part
					t.check(part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch, "a mote can affect physics or raycasts")
					t.check((part.Position - root.Position).Magnitude < 6, "a mote drifted away from its owner")
				end

				-- The previous tier's aura must have been fully removed.
				for _, instance in previousInstances do
					t.check(instance.Parent == nil, "previous aura left behind " .. instance.ClassName)
				end
				previousInstances = table.clone(aura.Instances)
			end)
		end

		t.it("god-tier post effects switch on nearby and off when unequipped", function()
			local god = BrainrotData.ByTier.Transcendent[1]
			equipLocally(god.Id)
			frames(5)
			local grade, bloom = AuraRenderer._test.godEffects()
			t.check(grade.Enabled and bloom.Enabled, "post effects stayed off right next to a god aura")
			equipLocally("")
			frames(5)
			t.check(not grade.Enabled and not bloom.Enabled, "post effects stayed on after unequipping")
			t.eq(AuraRenderer._test.getAura(character), nil, "aura still exists after unequipping")
		end)

		t.it("hue-cycles Rave auras", function()
			local rave = BrainrotData.ById.six_seven
			equipLocally(rave.Id)
			local aura = AuraRenderer._test.getAura(character)
			local first = aura.Light.Color
			frames(20)
			t.check(aura.Light.Color ~= first, "Rave aura colour did not change")
		end)

		t.it("floats every tier's Brainrot behind its owner, facing the camera", function()
			local camera = workspace.CurrentCamera
			for _, tier in BrainrotData.Tiers do
				local item = BrainrotData.ByTier[tier.Name][1]
				equipLocally(item.Id)
				frames(40) -- let it catch up and turn
				local aura = AuraRenderer._test.getAura(character)
				local model = aura and aura.Model
				t.check(model ~= nil and model.Parent ~= nil, tier.Name .. ": no companion")
				if not model then
					continue
				end
				local pivot = model:GetPivot()
				local offset = root.CFrame:PointToObjectSpace(pivot.Position)
				t.check(offset.Z > 1.5, tier.Name .. " companion isn't behind its owner")
				local reach = 10 + aura.ModelOffset.Magnitude
				t.check((pivot.Position - root.Position).Magnitude < reach, tier.Name .. " companion is too far away")
				local toCamera = (camera.CFrame.Position - pivot.Position) * Vector3.new(1, 0, 1)
				if toCamera.Magnitude > 1 then
					t.check(pivot.LookVector:Dot(toCamera.Unit) > 0.5, tier.Name .. " companion isn't facing the camera")
				end
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") then
						t.check(part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch, tier.Name .. " companion part can affect physics")
					end
				end
				t.check(model:FindFirstChild("CompanionName", true) ~= nil, tier.Name .. " companion has no name tag")
			end
		end)

		-- Put back whatever the server had equipped.
		character:SetAttribute("Brainrot", originalId)
		frames(2)
	end)

	t.describe("brainrot pictures", function()
		local BrainrotFigure = deps.BrainrotFigure

		t.it("builds a sensible figure for every Brainrot", function()
			local problems = {}
			for _, item in BrainrotData.List do
				local model = BrainrotFigure.build(item)
				local parts = 0
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") then
						parts += 1
						if not (part.Anchored and not part.CanCollide and not part.CanTouch) then
							table.insert(problems, item.Id .. " has a physical part")
							break
						end
					end
				end
				local size = model:GetExtentsSize()
				if not model.PrimaryPart then
					table.insert(problems, item.Id .. " has no PrimaryPart")
				elseif parts < 5 then
					table.insert(problems, item.Id .. " has only " .. parts .. " parts")
				elseif size.Magnitude > 12 then
					table.insert(problems, string.format("%s is too big (%.1f studs)", item.Id, size.Magnitude))
				end
				model:Destroy()
			end
			t.check(#problems == 0, table.concat(problems, ", "))
		end)

		t.it("has a creature builder for every kind, with the face toward the viewer", function()
			local BrainrotLooks = deps.BrainrotLooks
			for _, kind in BrainrotLooks.KINDS do
				t.check(BrainrotFigure.Builders[kind] ~= nil, "no builder for " .. kind)
			end
			local backwards = {}
			for _, item in BrainrotData.List do
				local model = BrainrotFigure.build(item)
				local pivot = model:GetPivot()
				local sum, count = 0, 0
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") and part.Name == "Pupil" then
						sum += pivot:PointToObjectSpace(part.Position).Z
						count += 1
					end
				end
				if count > 0 and sum / count > 0 then
					table.insert(backwards, item.Id)
				end
				model:Destroy()
			end
			t.check(#backwards == 0, "faces on the back: " .. table.concat(backwards, ", "))
		end)

		for _, which in { "Card", "Reveal" } do
			t.it("frames the Brainrot in the " .. string.lower(which) .. " picture", function()
				local portrait = if which == "Card" then Cutscenes._test.getCardPortrait() else Cutscenes._test.getRevealPortrait()
				local item = BrainrotData.ByTier.Mythic[1]
				portrait:set(item)
				frames(2)
				local model = portrait.Model
				t.check(model ~= nil and model.Parent == portrait.Viewport, "no figure in the picture")
				if not model then
					return
				end
				-- Every part of the figure is inside the camera's view.
				local camera = portrait.Camera
				local halfFov = math.rad(camera.FieldOfView / 2)
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") then
						local local3 = camera.CFrame:PointToObjectSpace(part.Position)
						local depth = -local3.Z
						t.check(depth > 0, part.Name .. " is behind the picture's camera")
						t.check(math.abs(local3.Y) / depth < math.tan(halfFov), part.Name .. " is cut off the picture")
					end
				end
				-- And the camera sees the face (-Z side) of the figure.
				local toCamera = (camera.CFrame.Position - model:GetPivot().Position).Unit
				t.check(model:GetPivot().LookVector:Dot(toCamera) > 0.3, "the picture shows the back of the figure")
			end)
		end

		t.it("keeps the card picture on screen", function()
			local viewport = workspace.CurrentCamera.ViewportSize
			local picture = Cutscenes._test.getCardPortrait().Viewport
			local pMin, pMax = rectOf(picture)
			t.check(pMin.X >= 0 and pMin.Y >= 0 and pMax.X <= viewport.X and pMax.Y <= viewport.Y, "card picture is off-screen")
			t.check(pMax.Y - pMin.Y >= 48, "card picture is too small to see")
		end)
	end)

	t.describe("map", function()
		local MapClient = deps.MapClient

		t.it("shows toasts on screen with readable text", function()
			MapClient.showToast("SECRET FOUND! (3/3)", "Wishing Well: +20% luck for 120 seconds", Color3.fromRGB(255, 230, 120))
			frames(30)
			local toast = MapClient._test.getToast()
			local viewport = workspace.CurrentCamera.ViewportSize
			local tMin, tMax = rectOf(toast)
			t.check(tMin.X >= 0 and tMin.Y >= 0 and tMax.X <= viewport.X and tMax.Y <= viewport.Y, "map toast is off-screen")
			for _, label in toast:GetDescendants() do
				if label:IsA("TextLabel") then
					t.check(label.TextFits, "toast text cut off: " .. label.Text)
				end
			end
		end)

		t.it("animates the crystal and the secret orbs", function()
			t.check(MapClient._test.spinCount() >= 4, "map decorations aren't animating")
		end)
	end)

	t.describe("inventory window", function()
		local InventoryUI = deps.InventoryUI

		local function inside(child: GuiObject, parent: GuiObject): boolean
			local cMin, cMax = rectOf(child)
			local pMin, pMax = rectOf(parent)
			return cMin.X >= pMin.X - 1 and cMin.Y >= pMin.Y - 1 and cMax.X <= pMax.X + 1 and cMax.Y <= pMax.Y + 1
		end

		t.it("opens on screen with cards, storage bar and buttons inside", function()
			InventoryUI.open("Inventory")
			frames(40)
			local viewport = workspace.CurrentCamera.ViewportSize
			local panel = InventoryUI._test.getPanel()
			local pMin, pMax = rectOf(panel)
			t.check(
				pMin.X >= 0 and pMin.Y >= 0 and pMax.X <= viewport.X and pMax.Y <= viewport.Y,
				string.format("inventory is off-screen in a %dx%d window", viewport.X, viewport.Y)
			)
			local page = InventoryUI._test.getPages().Inventory
			for _, name in { "StorageBar", "BuySlots", "Grid" } do
				local child = page:FindFirstChild(name)
				t.check(child ~= nil and inside(child, panel), name .. " is missing or spills out")
			end
			local state = hud.State
			local owned = state and state.Inventory or {}
			local count = 0
			for id, card in InventoryUI._test.getCards() do
				count += 1
				t.check(owned[id] ~= nil and owned[id] > 0, id .. " has a card but isn't owned")
				local picture = card.Holder:FindFirstChildOfClass("ViewportFrame")
				t.check(picture ~= nil and picture:FindFirstChildOfClass("Model") ~= nil, id .. " card has no picture")
			end
			t.eq(count, deps.Storage.used(owned), "one card per owned Brainrot")
		end)

		t.it("shows a selected Brainrot with readable buttons", function()
			local first: string? = nil
			for id in InventoryUI._test.getCards() do
				first = id
				break
			end
			if not first then
				t.note("no Brainrots owned yet; roll once to check the detail panel")
				return
			end
			InventoryUI._test.select(first)
			frames(5)
			local detail = InventoryUI._test.getPages().Inventory:FindFirstChild("Detail")
			t.check(detail.Visible, "detail panel didn't open")
			for _, name in { "Equip", "DeleteAll" } do
				local b = detail:FindFirstChild(name)
				t.check(b ~= nil and b.TextFits and inside(b, detail), name .. " button is cut off")
			end
		end)

		t.it("fits the settings tab", function()
			InventoryUI._test.showTab("Settings")
			frames(5)
			local page = InventoryUI._test.getPages().Settings
			for _, child in page:GetDescendants() do
				if child:IsA("TextLabel") or child:IsA("TextButton") then
					t.check(child.TextFits, "settings text cut off: " .. child.Text)
					t.check(inside(child, page), "settings item spills out: " .. child.Text)
				end
			end
			InventoryUI._test.showTab("Inventory")
			InventoryUI.close()
			frames(20)
			t.check(not InventoryUI.isOpen(), "inventory still open")
		end)
	end)

	t.describe("forge window", function()
		local ForgeUI = deps.ForgeUI

		t.it("opens on screen with every gauntlet row inside the panel", function()
			t.check(#ForgeUI._test.getChips() == #deps.Materials.LIST, "material chips missing")
			ForgeUI.open()
			frames(40)
			local viewport = workspace.CurrentCamera.ViewportSize
			local panel = ForgeUI._test.getPanel()
			local pMin, pMax = rectOf(panel)
			t.check(
				pMin.X >= 0 and pMin.Y >= 0 and pMax.X <= viewport.X and pMax.Y <= viewport.Y,
				string.format("forge panel is off-screen in a %dx%d window", viewport.X, viewport.Y)
			)
			for key, row in ForgeUI._test.getRows() do
				local rMin, rMax = rectOf(row.Frame)
				-- The list scrolls, so rows only have to fit across the panel.
				t.check(rMin.X >= pMin.X and rMin.Y >= pMin.Y and rMax.X <= pMax.X, key .. " row spills out of the forge panel")
				t.check(row.Button.TextFits, key .. " button text cut off")
				local preview = row.Frame:FindFirstChild("Preview", true)
				t.check(preview ~= nil and preview:FindFirstChildOfClass("Model") ~= nil, key .. " has no 3D picture")
				for _, label in row.Frame:GetDescendants() do
					if label:IsA("TextLabel") then
						t.check(label.TextFits, key .. " text cut off: " .. label.Text)
					end
				end
			end
		end)

		t.it("closes cleanly", function()
			ForgeUI.close()
			frames(20)
			t.check(not ForgeUI.isOpen(), "forge window still open")
		end)
	end)

	t.describe("rewards", function()
		local RewardsUI = deps.RewardsUI
		local Rewards = deps.Rewards

		t.it("has invite, daily and gift buttons on screen, clear of the roll bar", function()
			local viewport = workspace.CurrentCamera.ViewportSize
			local bMin, bMax = rectOf(hud.Root)
			for i, holder in RewardsUI._test.getSideButtons() do
				local min, max = rectOf(holder)
				t.check(min.X >= 0 and min.Y >= 0 and max.X <= viewport.X and max.Y <= viewport.Y, "side button " .. i .. " off-screen")
				local overlaps = min.X < bMax.X and max.X > bMin.X and min.Y < bMax.Y and max.Y > bMin.Y
				t.check(not overlaps, "side button " .. i .. " overlaps the roll bar")
				for _, label in holder:GetDescendants() do
					if label:IsA("TextLabel") and label.Text ~= "" then
						t.check(label.TextFits, "side button text cut off: " .. label.Text)
					end
				end
			end
		end)

		t.it("opens the rewards window on screen with every card inside", function()
			t.eq(#RewardsUI._test.getDayCards(), #Rewards.DAILY)
			t.eq(#RewardsUI._test.getGiftCards(), #Rewards.GIFTS)
			RewardsUI.open()
			frames(40)
			local viewport = workspace.CurrentCamera.ViewportSize
			local pMin, pMax = rectOf(RewardsUI._test.getPanel())
			t.check(
				pMin.X >= 0 and pMin.Y >= 0 and pMax.X <= viewport.X and pMax.Y <= viewport.Y,
				string.format("rewards panel is off-screen in a %dx%d window", viewport.X, viewport.Y)
			)
			local cards = {}
			for _, card in RewardsUI._test.getDayCards() do
				table.insert(cards, card)
			end
			for _, card in RewardsUI._test.getGiftCards() do
				table.insert(cards, card)
			end
			for i, card in cards do
				local min, max = rectOf(card.Holder)
				t.check(min.X >= pMin.X and min.Y >= pMin.Y and max.X <= pMax.X and max.Y <= pMax.Y, "reward card " .. i .. " spills out of the panel")
				for _, label in card.Holder:GetDescendants() do
					if label:IsA("TextLabel") and label.Visible and label.Text ~= "" then
						t.check(label.TextFits, "reward text cut off: " .. label.Text)
					end
				end
			end
			RewardsUI.close()
			frames(20)
			t.check(not RewardsUI.isOpen(), "rewards window still open")
		end)
	end)

	t.describe("biome looks", function()
		local BiomeVisuals = deps.BiomeVisuals
		t.it("switches every biome's look on and back off", function()
			local Lighting = game:GetService("Lighting")
			local before = BiomeVisuals.current()
			local camera = workspace.CurrentCamera
			t.check(camera:FindFirstChild("BiomeWeather") ~= nil, "no weather rig on the camera")
			for _, name in BrainrotData.BiomeOrder do
				BiomeVisuals.preview(name)
				frames(3)
				t.eq(BiomeVisuals.current(), name)
			end
			BiomeVisuals.preview("GrimaceStorm")
			frames(3)
			local rain = camera:FindFirstChild("BiomeWeather")
			local emitter = rain and rain:FindFirstChild("Rain")
			t.check(emitter ~= nil and (emitter :: ParticleEmitter).Enabled, "no rain in the storm")
			BiomeVisuals.preview(before)
			frames(3)
			t.check(Lighting:FindFirstChild("BiomeGrade") ~= nil, "no biome colour grade")
		end)
	end)

	t.describe("assets", function()
		t.it("lists missing optional assets", function()
			local missing = {}
			for name, id in Cutscenes._test.SOUNDS do
				if id == "" then
					table.insert(missing, name)
				end
			end
			if #missing > 0 then
				table.sort(missing)
				t.note("no sound id yet for: " .. table.concat(missing, ", "))
			end
		end)
	end)

	if full then
		t.describe("cutscene playback", function()
			t.it("plays a Star4 cutscene inside its time budget and cleans up", function()
				local item = BrainrotData.ByTier.Epic[1]
				local start = os.clock()
				Cutscenes.play({
					Id = item.Id,
					RollCount = 0,
					Bonus = false,
					Luck = 1,
					Biome = "Normal",
					Outcome = "Stored",
					Equipped = false,
					Quick = true,
					Duration = Presentation.reservedTime("Star4", true),
				})
				local elapsed = os.clock() - start
				local expected = Presentation.cutsceneLength("Star4")
				t.check(
					elapsed <= Presentation.RESERVED.Star4 + 0.3,
					string.format("took %.2fs, server reserves %.2fs", elapsed, Presentation.RESERVED.Star4)
				)
				t.check(elapsed >= expected - 0.3, string.format("ended early: %.2fs of %.2fs", elapsed, expected))
				frames(30)
				t.eq(Cutscenes._test.getBlackout().BackgroundTransparency, 1, "screen stayed dark")
				t.check(not Cutscenes._test.isRevealVisible(), "reveal text stayed on screen")
				t.check(hud.Visible, "roll bar did not come back")
			end)
		end)
	end
end
