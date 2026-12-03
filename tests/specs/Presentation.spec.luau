--!strict
-- Server pacing vs client cutscene timings.

return function(t: any, deps: any)
	local Presentation = deps.Presentation
	local BrainrotData = deps.BrainrotData
	local kinds = { "None", "Star4", "Star8", "Global" }

	t.describe("timings", function()
		t.it("never lets a cutscene run past the time the server reserves", function()
			for _, kind in kinds do
				local length = Presentation.cutsceneLength(kind)
				local reserved = Presentation.RESERVED[kind]
				t.check(
					length <= reserved,
					string.format("%s cutscene runs %.2fs but only %.2fs is reserved", kind, length, reserved)
				)
			end
		end)

		t.it("leaves under 2.5 seconds of dead time after each cutscene", function()
			for _, kind in kinds do
				local slack = Presentation.RESERVED[kind] - Presentation.cutsceneLength(kind)
				t.check(slack < 2.5, string.format("%s leaves %.2fs of dead time", kind, slack))
			end
		end)

		t.it("makes Quick Roll faster than a normal roll but never instant", function()
			for _, kind in kinds do
				local quick = Presentation.reservedTime(kind, true)
				local normal = Presentation.reservedTime(kind, false)
				t.check(quick < normal, kind .. ": quick roll is not faster")
				t.check(quick >= Presentation.QUICK_ROLL_COOLDOWN, kind .. ": quick roll beats the cooldown")
			end
		end)

		t.it("escalates: rarer cutscenes are longer", function()
			t.check(Presentation.cutsceneLength("Star4") < Presentation.cutsceneLength("Star8"), "Star8 should outlast Star4")
			t.check(Presentation.cutsceneLength("Star8") < Presentation.cutsceneLength("Global"), "Global should outlast Star8")
		end)

		t.it("has star settings for every cutscene the roster uses", function()
			for _, item in BrainrotData.List do
				if item.Cutscene ~= "None" then
					t.check(Presentation.Stars[item.Cutscene] ~= nil, item.Name .. " has no star settings")
				end
			end
		end)

		t.it("uses a 4-point star for Star4 and 8-point stars above", function()
			t.eq(Presentation.Stars.Star4.Points, 4)
			t.eq(Presentation.Stars.Star8.Points, 8)
			t.eq(Presentation.Stars.Global.Points, 8)
			t.check(Presentation.Stars.Global.Glitch, "Global star should glitch")
			t.check(Presentation.Stars.Global.CameraTime > 0, "Global needs its cinematic camera")
		end)
	end)
end
