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
			}
			for name, gui in parts do
				local min, max = rectOf(gui)
				t.check(
					min.X >= 0 and min.Y >= 0 and max.X <= viewport.X and max.Y <= viewport.Y,
					string.format("%s is off-screen (%d,%d)-(%d,%d) in %dx%d", name, min.X, min.Y, max.X, max.Y, viewport.X, viewport.Y)
				)
			end
			local names = { "Roll", "AutoRoll", "QuickRoll", "Luck", "Store" }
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

		-- Put back whatever the server had equipped.
		character:SetAttribute("Brainrot", originalId)
		frames(2)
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
