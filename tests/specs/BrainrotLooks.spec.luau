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

	t.it("turns slang names into varied hybrid creatures and keeps people as people", function()
		local heads: { [string]: boolean } = {}
		local bodies: { [string]: boolean } = {}
		local legs: { [string]: boolean } = {}
		local combos: { [string]: boolean } = {}
		local hybrids, distinct = 0, 0
		for _, item in BrainrotData.List do
			local look = BrainrotLooks.forItem(item)
			if look.Kind == "Hybrid" then
				hybrids += 1
				local head, body, leg = BrainrotLooks.hybridParts(look.Variant)
				t.check(table.find(BrainrotLooks.HYBRID_HEADS, head) ~= nil, item.Id .. " head " .. head)
				t.check(table.find(BrainrotLooks.HYBRID_BODIES, body) ~= nil, item.Id .. " body " .. body)
				t.check(table.find(BrainrotLooks.HYBRID_LEGS, leg) ~= nil, item.Id .. " legs " .. leg)
				heads[head], bodies[body], legs[leg] = true, true, true
				if not combos[look.Variant] then
					distinct += 1
				end
				combos[look.Variant] = true
			end
		end
		local function count(set: { [string]: boolean }): number
			local n = 0
			for _ in set do
				n += 1
			end
			return n
		end
		t.check(hybrids >= 30, "only " .. hybrids .. " hybrids")
		t.check(count(heads) >= 7 and count(bodies) >= 7 and count(legs) >= 4, "hybrids don't use enough different parts")
		t.check(distinct >= hybrids * 0.8, "too many hybrids look the same")
		for _, name in { "Kai Cenat", "IShowSpeed", "Duke Dennis", "Baby Gronk" } do
			local item = byName(name)
			if item then
				t.eq(BrainrotLooks.forItem(item).Kind, "Noggin", name)
			end
		end
		t.note(hybrids .. " hybrids, " .. distinct .. " different")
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
