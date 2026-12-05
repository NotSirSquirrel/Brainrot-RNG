--!strict
-- Materials: every spot is on the map, every recipe asks for real materials.

return function(t: any, deps: any)
	local Materials = deps.Materials
	local Forge = deps.Forge
	local MapLayout = deps.MapLayout

	t.it("has spots for every material, all on the island", function()
		local seen: { [string]: number } = {}
		local ids: { [string]: boolean } = {}
		for _, spot in Materials.SPOTS do
			t.check(Materials.ByKey[spot.Material] ~= nil, spot.Id .. " unknown material")
			t.check(not ids[spot.Id], spot.Id .. " repeated")
			ids[spot.Id] = true
			seen[spot.Material] = (seen[spot.Material] or 0) + 1
			local p = spot.Position
			t.check(math.abs(p.X) < MapLayout.ISLAND_HALF and math.abs(p.Z) < MapLayout.ISLAND_HALF, spot.Id .. " off the island")
			-- The well room is the only place below ground.
			t.check(p.Y > 0 or spot.Material == "WishCoin", spot.Id .. " underground")
		end
		for index, material in Materials.LIST do
			t.eq(material.Order, index, material.Key .. " order")
			t.check((seen[material.Key] or 0) >= 2, material.Key .. " needs at least 2 spots")
			t.check(material.Respawn >= 30, material.Key .. " respawns too fast")
		end
	end)

	t.it("asks for materials in recipes, and more of them for better gauntlets", function()
		local withMaterials = 0
		local used: { [string]: boolean } = {}
		for _, gauntlet in Forge.GAUNTLETS do
			if gauntlet.Materials then
				withMaterials += 1
				for key, n in gauntlet.Materials do
					t.check(Materials.ByKey[key] ~= nil, gauntlet.Key .. " needs unknown material " .. key)
					t.check(n >= 1 and n == math.floor(n), gauntlet.Key .. " material count")
					used[key] = true
				end
			end
		end
		t.check(#Forge.GAUNTLETS >= 10, "at least 10 gauntlets")
		t.check(withMaterials >= #Forge.GAUNTLETS - 1, "every gauntlet after the first needs materials")
		for _, material in Materials.LIST do
			t.check(used[material.Key], material.Key .. " is never used in a recipe")
		end
	end)

	t.it("checks a whole recipe: Brainrots and materials", function()
		local gold = Forge.ByKey.Gold
		local commons, uncommons = {}, {}
		for _, item in deps.BrainrotData.List do
			if item.Tier == "Common" then
				table.insert(commons, item)
			elseif item.Tier == "Uncommon" then
				table.insert(uncommons, item)
			end
		end
		local inventory = { [commons[1].Id] = 100, [uncommons[1].Id] = 100 }
		t.check(not Forge.canForge(inventory, {}, gold), "no scrap")
		t.check(Forge.canForge(inventory, { Scrap = gold.Materials.Scrap }, gold), "enough scrap")
		t.check(not Forge.canForge({}, { Scrap = 99 }, gold), "no Brainrots")
		t.eq(Materials.costText({ Ember = 2, Scrap = 5 }), "5 Scrap Metal + 2 Lava Ember")
		t.check(Materials.has({ Scrap = 5 }, { Scrap = 5 }), "exactly enough")
		t.check(not Materials.has({ Scrap = 4 }, { Scrap = 5 }), "one short")
	end)

	t.it("grows spots back after their respawn time", function()
		local spot = Materials.SPOTS[1]
		local respawn = Materials.ByKey[spot.Material].Respawn
		t.eq(Materials.cooldownLeft(spot, nil, 100), 0)
		t.eq(Materials.cooldownLeft(spot, 100, 100), respawn)
		t.eq(Materials.cooldownLeft(spot, 100, 100 + respawn + 1), 0)
	end)
end
