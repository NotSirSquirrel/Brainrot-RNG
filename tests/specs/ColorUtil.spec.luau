--!strict
-- Every Brainrot name must be readable on the dark UI cards.

return function(t: any, deps: any)
	local ColorUtil = deps.ColorUtil
	local BrainrotData = deps.BrainrotData
	local white = Color3.new(1, 1, 1)
	local black = Color3.new(0, 0, 0)
	local background = ColorUtil.CARD_BACKGROUND

	t.describe("contrast maths", function()
		t.it("matches the WCAG extremes", function()
			t.near(ColorUtil.contrast(white, black), 21, 0.01)
			t.near(ColorUtil.contrast(white, white), 1, 1e-9)
		end)
		t.it("is symmetric", function()
			local a, b = Color3.fromRGB(255, 0, 128), Color3.fromRGB(20, 40, 60)
			t.near(ColorUtil.contrast(a, b), ColorUtil.contrast(b, a), 1e-9)
		end)
	end)

	t.describe("readableOn", function()
		t.it("leaves colours that already pass untouched", function()
			local bright = Color3.fromHex("FFD700")
			t.eq(ColorUtil.readableOn(bright, background), bright)
		end)

		t.it("makes every Brainrot name readable on the result card", function()
			local lifted = {}
			for _, item in BrainrotData.List do
				local shown = ColorUtil.readableOn(item.StarColor, background)
				local ratio = ColorUtil.contrast(shown, background)
				t.check(
					ratio >= ColorUtil.MIN_TEXT_CONTRAST,
					string.format("%s only reaches %.2f:1", item.Name, ratio)
				)
				if shown ~= item.StarColor then
					table.insert(lifted, item.Name)
				end
			end
			if #lifted > 0 then
				t.note(#lifted .. " dark star colours are lightened for text: " .. table.concat(lifted, ", "))
			end
		end)
	end)
end
