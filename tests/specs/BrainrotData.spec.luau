--!strict
-- Roster integrity: counts, ordering, tiers, biomes, formatting.

return function(t: any, deps: any)
	local BrainrotData = deps.BrainrotData
	local List = BrainrotData.List

	t.describe("roster", function()
		t.it("has all 197 Brainrots from the brief", function()
			t.eq(#List, 197)
			t.eq(BrainrotData.Count, 197)
		end)

		t.it("has the expected count per tier", function()
			local expected = { Common = 38, Uncommon = 44, Epic = 42, Legendary = 30, Mythic = 26, Transcendent = 17 }
			for tier, count in expected do
				t.eq(#(BrainrotData.ByTier[tier] or {}), count, tier)
			end
		end)

		t.it("is sorted by rarity with no duplicate rarities", function()
			for i = 2, #List do
				t.check(
					List[i].Rarity > List[i - 1].Rarity,
					string.format("%s (%s) is not rarer than %s", List[i].Name, tostring(List[i].Rarity), List[i - 1].Name)
				)
			end
		end)

		t.it("keeps Index in step with list position", function()
			for i, item in List do
				t.eq(item.Index, i, item.Name)
			end
		end)

		t.it("spans 1 in 2 to 1 in 999,999,999,999", function()
			t.eq(List[1].Rarity, 2)
			t.eq(List[#List].Rarity, 999_999_999_999)
		end)

		t.it("stores every rarity as an exact whole number", function()
			for _, item in List do
				t.check(item.Rarity == math.floor(item.Rarity), item.Name .. " rarity is not whole")
				t.check(item.Rarity < 2 ^ 53, item.Name .. " rarity exceeds exact float range")
			end
		end)

		t.it("includes rarities past the 32-bit integer limit", function()
			local past = 0
			for _, item in List do
				if item.Rarity > 2_147_483_647 then
					past += 1
				end
			end
			t.eq(past, 4)
		end)
	end)

	t.describe("ids and names", function()
		t.it("has unique, save-safe ids", function()
			local seen = {}
			for _, item in List do
				t.check(string.match(item.Id, "^[a-z0-9_]+$") ~= nil, "bad id: " .. item.Id)
				t.check(not seen[item.Id], "duplicate id: " .. item.Id)
				seen[item.Id] = true
				t.eq(BrainrotData.ById[item.Id], item, item.Id)
			end
		end)

		t.it("has non-empty names no longer than 40 characters", function()
			for _, item in List do
				t.check(#item.Name > 0, "empty name")
				t.check(#item.Name <= 40, item.Name .. " is too long for the UI")
			end
		end)

		t.it("keeps a few well-known entries exact", function()
			t.eq(BrainrotData.ById.skibidi.Rarity, 2)
			t.eq(BrainrotData.ById.six_seven.NativeBiome, "Rave")
			t.eq(BrainrotData.ById.random_npc_489.Rarity, 489)
			t.eq(BrainrotData.ById.error_0xdeadbeef_creator_of_reality.NativeBiome, "Glitch")
		end)
	end)

	t.describe("tiers and cutscenes", function()
		t.it("puts every Brainrot in the tier its rarity belongs to", function()
			for _, item in List do
				local r = item.Rarity
				local expected = if r >= 10_000_000
					then "Transcendent"
					elseif r >= 100_000 then "Mythic"
					elseif r >= 10_000 then "Legendary"
					elseif r >= 1_000 then "Epic"
					elseif r >= 100 then "Uncommon"
					else "Common"
				t.eq(item.Tier, expected, item.Name)
			end
		end)

		t.it("gives every Brainrot the cutscene its rarity calls for", function()
			for _, item in List do
				local r = item.Rarity
				local expected = if r >= 10_000_000
					then "Global"
					elseif r >= 100_000 then "Star8"
					elseif r >= 1_000 then "Star4"
					else "None"
				t.eq(item.Cutscene, expected, item.Name)
			end
		end)

		t.it("has animation slots for every tier", function()
			for _, tier in BrainrotData.Tiers do
				local set = BrainrotData.TierAnimations[tier.Name]
				t.check(set ~= nil, "missing TierAnimations." .. tier.Name)
				t.check(type(set.Idle) == "string" and type(set.Walk) == "string", tier.Name .. " ids must be strings")
				if set.Idle == "" and set.Walk == "" then
					t.note(tier.Name .. " uses default animations (no custom ids yet)")
				end
			end
		end)
	end)

	t.describe("colours and biomes", function()
		t.it("gives every Brainrot a Color3 star colour", function()
			for _, item in List do
				t.eq(typeof(item.StarColor), "Color3", item.Name)
			end
		end)

		t.it("only uses real biomes as native biomes", function()
			for _, item in List do
				if item.NativeBiome then
					t.check(BrainrotData.Biomes[item.NativeBiome] ~= nil, item.Name .. " has unknown biome")
					t.check(item.NativeBiome ~= "Normal", item.Name .. " cannot be native to Normal")
				end
			end
		end)

		t.it("gives every special biome at least one native Brainrot", function()
			for _, name in BrainrotData.BiomeOrder do
				if name ~= "Normal" then
					local found = false
					for _, item in List do
						if item.NativeBiome == name then
							found = true
							break
						end
					end
					t.check(found, name .. " has no native Brainrots")
				end
			end
		end)

		t.it("boosts native Brainrots 5x to 10x", function()
			for _, name in BrainrotData.BiomeOrder do
				local info = BrainrotData.Biomes[name]
				t.eq(info.Name, name)
				if name == "Normal" then
					t.eq(info.NativeMultiplier, 1)
				else
					t.check(info.NativeMultiplier >= 5 and info.NativeMultiplier <= 10, name .. " multiplier out of range")
				end
				t.check(info.ChooseWeight > 0, name .. " can never be picked")
			end
		end)
	end)

	t.describe("formatting", function()
		t.it("adds commas without 32-bit overflow", function()
			t.eq(BrainrotData.commas(2), "2")
			t.eq(BrainrotData.commas(1000), "1,000")
			t.eq(BrainrotData.commas(2_147_483_647), "2,147,483,647")
			t.eq(BrainrotData.commas(999_999_999_999), "999,999,999,999")
			t.eq(BrainrotData.commas(-1234), "-1,234")
		end)

		t.it("shortens large numbers", function()
			t.eq(BrainrotData.short(999), "999")
			t.eq(BrainrotData.short(1500), "1.5K")
			t.eq(BrainrotData.short(100_000), "100K")
			t.eq(BrainrotData.short(4_206_969_420), "4.21B")
			t.eq(BrainrotData.short(3_000_000), "3M")
			t.eq(BrainrotData.short(999_999_999_999), "1T")
			t.eq(BrainrotData.short(69_420_000_000), "69.4B")
		end)

		t.it("formats odds", function()
			t.eq(BrainrotData.formatOdds(69_420), "1 in 69,420")
		end)
	end)
end
