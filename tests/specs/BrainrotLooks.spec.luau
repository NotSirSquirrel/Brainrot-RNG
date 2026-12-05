--!strict
-- Every Brainrot gets a meme-creature look: a known kind, a sensible label and a few accessories.

return function(t: any, deps: any)
	local BrainrotLooks = deps.BrainrotLooks
	local BrainrotData = deps.BrainrotData

	local function byName(name: string): any
		for _, item in BrainrotData.List do
			if item.Name == name then
				return item
			end
		end
		return nil
	end

	t.it("gives every Brainrot a known kind", function()
		for _, item in BrainrotData.List do
			local look = BrainrotLooks.forItem(item)
			t.check(table.find(BrainrotLooks.KINDS, look.Kind) ~= nil, item.Id .. " kind " .. tostring(look.Kind))
			t.eq(look.Primary, item.StarColor, item.Id .. " colour")
			t.check(#look.Accessories <= BrainrotLooks.MAX_ACCESSORIES, item.Id .. " too many accessories")
		end
	end)

	t.it("gives the Italian crew their own creatures", function()
		local expected: { [string]: string } = {
			["Tralalero Tralala"] = "Shark",
			["Tung Tung Tung Sahur"] = "Log",
			["Bombardino Crocodilo"] = "CrocPlane",
			["Cappuccino Assassino"] = "Cup",
			["Ballerina Cappuccina"] = "Ballerina",
			["Lirili Larila"] = "ElephantCactus",
			["Chimpanzini Bananini"] = "BananaMonkey",
			["John Pork"] = "Pig",
			["Dabbing Harambe"] = "Gorilla",
			["Oddly Specific Frog"] = "Frog",
		}
		for name, kind in expected do
			local item = byName(name)
			t.check(item ~= nil, name .. " is in the roster")
			if item then
				t.eq(BrainrotLooks.forItem(item).Kind, kind, name)
			end
		end
	end)

	t.it("uses lots of different creatures", function()
		local used: { [string]: number } = {}
		local count = 0
		for _, item in BrainrotData.List do
			local kind = BrainrotLooks.forItem(item).Kind
			if not used[kind] then
				count += 1
			end
			used[kind] = (used[kind] or 0) + 1
		end
		t.check(count >= 12, "only " .. count .. " kinds used")
		t.note(count .. " kinds across " .. #BrainrotData.List .. " Brainrots")
	end)

	t.it("acts out slang names and people with their own mascot design", function()
		for id, design in BrainrotLooks.MASCOTS do
			t.check(BrainrotData.ById[id] ~= nil, "mascot for unknown Brainrot " .. id)
			local item = BrainrotData.ById[id]
			if item and item.Rarity < BrainrotLooks.LEGEND_FROM then
				local look = BrainrotLooks.forItem(item)
				t.eq(look.Kind, "Mascot", id)
				t.eq(look.Variant, design, id)
			end
		end
		local defaults = {}
		for _, item in BrainrotData.List do
			local look = BrainrotLooks.forItem(item)
			if look.Kind == "Mascot" and look.Variant == "Default" then
				table.insert(defaults, item.Id)
			end
		end
		t.eq(#defaults, 0, "Brainrots with no design of their own: " .. table.concat(defaults, ", "))
	end)

	t.it("makes every Brainrot rarer than 1 in a million a one-off Legend", function()
		local designs: { [string]: boolean } = {}
		for _, item in BrainrotData.List do
			if item.Rarity >= BrainrotLooks.LEGEND_FROM then
				local look = BrainrotLooks.forItem(item)
				t.eq(look.Kind, "Legend", item.Id)
				t.check(BrainrotLooks.LEGENDS[item.Id] ~= nil, item.Id .. " has no legend design")
				designs[look.Variant] = true
			end
		end
		local count = 0
		for _ in designs do
			count += 1
		end
		t.check(count >= 18, "only " .. count .. " legend designs")
		t.note(count .. " legend designs")
	end)

	t.it("only draws labels it has segments for", function()
		for _, item in BrainrotData.List do
			local look = BrainrotLooks.forItem(item)
			if look.Label then
				t.check(#look.Label > 0, item.Id .. " empty label")
				for _, code in utf8.codes(look.Label) do
					local ch = utf8.char(code)
					t.check(string.find(BrainrotLooks.LABEL_CHARS, ch, 1, true) ~= nil, item.Id .. " label char " .. ch)
				end
				t.check((utf8.len(look.Label) or 0) <= 7, item.Id .. " label too long: " .. look.Label)
			end
		end
	end)

	t.it("is the same every time", function()
		for _, item in BrainrotData.List do
			local a, b = BrainrotLooks.forItem(item), BrainrotLooks.forItem(item)
			t.eq(a.Kind, b.Kind)
			t.eq(a.Label, b.Label)
			t.eq(a.Skin, b.Skin)
		end
	end)
end
