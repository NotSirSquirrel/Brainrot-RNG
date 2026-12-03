--!strict
-- Game pass catalog and perk maths.

return function(t: any, deps: any)
	local Gamepasses = deps.Gamepasses
	local Presentation = deps.Presentation
	local ColorUtil = deps.ColorUtil

	t.describe("catalog", function()
		t.it("has the six passes, each with a unique key", function()
			t.eq(#Gamepasses.List, 6)
			local seen = {}
			for _, pass in Gamepasses.List do
				t.check(not seen[pass.Key], "duplicate key " .. pass.Key)
				seen[pass.Key] = true
				t.eq(Gamepasses.ByKey[pass.Key], pass, pass.Key)
			end
			for _, key in { "VIP", "VIPPlus", "QuickRoll", "SpeedRoll", "StoragePlus", "DoubleCash" } do
				t.check(seen[key], "missing pass " .. key)
			end
		end)

		t.it("gives every pass a name, tagline, perks and a price", function()
			for _, pass in Gamepasses.List do
				t.check(#pass.Name > 0 and #pass.Name <= 14, pass.Key .. " name missing or too long for its card")
				t.check(#pass.Tagline > 0 and #pass.Tagline <= 34, pass.Key .. " tagline missing or too long")
				t.check(#pass.Perks >= 1 and #pass.Perks <= 3, pass.Key .. " needs 1-3 perks to fit its card")
				for _, perk in pass.Perks do
					t.check(#perk <= 40, pass.Key .. " perk too long: " .. perk)
				end
				t.check(pass.Price > 0 and pass.Price == math.floor(pass.Price), pass.Key .. " price must be whole Robux")
			end
		end)

		t.it("has unique store order", function()
			local orders = {}
			for _, pass in Gamepasses.List do
				t.check(not orders[pass.Order], pass.Key .. " shares an Order")
				orders[pass.Order] = true
			end
		end)

		t.it("uses whole, non-negative ids that are unique once set", function()
			local ids = {}
			local unset = {}
			for _, pass in Gamepasses.List do
				t.check(pass.Id >= 0 and pass.Id == math.floor(pass.Id), pass.Key .. " has a bad id")
				if pass.Id == 0 then
					table.insert(unset, pass.Name)
				else
					t.check(not ids[pass.Id], pass.Key .. " reuses id " .. pass.Id)
					ids[pass.Id] = true
					t.eq(Gamepasses.byId(pass.Id), pass, "byId " .. pass.Key)
				end
			end
			if #unset > 0 then
				t.note("not on sale yet (Id = 0): " .. table.concat(unset, ", "))
			end
		end)

		t.it("never matches id 0 to a pass", function()
			t.eq(Gamepasses.byId(0), nil)
			t.eq(Gamepasses.byId(123456789), nil)
		end)

		t.it("uses pass colours that read on the dark store cards", function()
			for _, pass in Gamepasses.List do
				local ratio = ColorUtil.contrast(pass.Color, ColorUtil.CARD_BACKGROUND)
				t.check(ratio >= ColorUtil.MIN_TEXT_CONTRAST, string.format("%s colour only %.2f:1", pass.Key, ratio))
			end
		end)
	end)

	t.describe("perks", function()
		t.it("gives VIP x1.2, VIP+ x1.25, both x1.5 luck", function()
			local function product(owned)
				local total = 1
				for _, value in Gamepasses.luckMultipliers(owned) do
					total *= value
				end
				return total
			end
			t.near(product({}), 1, 1e-9)
			t.near(product({ VIP = true }), 1.2, 1e-9)
			t.near(product({ VIPPlus = true }), 1.25, 1e-9)
			t.near(product({ VIP = true, VIPPlus = true }), 1.5, 1e-9)
			t.near(product({ QuickRoll = true, SpeedRoll = true }), 1, 1e-9, "non-luck passes add luck")
		end)

		t.it("makes Speed Roll faster without cutting any cutscene short", function()
			for _, kind in { "None", "Star4", "Star8", "Global" } do
				local normal = Presentation.reservedTime(kind, false, false)
				local fast = Presentation.reservedTime(kind, false, true)
				t.check(fast < normal, kind .. ": Speed Roll is not faster")
				t.check(
					fast >= Presentation.cutsceneLength(kind),
					kind .. ": Speed Roll leaves less time than the cutscene needs"
				)
				t.check(
					Presentation.reservedTime(kind, true, true) <= Presentation.reservedTime(kind, true, false),
					kind .. ": Speed Roll slows Quick Roll down"
				)
			end
			t.near(Presentation.spinTime(true), Presentation.SPIN_TIME * Gamepasses.SPEED_ROLL_SPIN, 1e-9)
		end)
	end)
end
