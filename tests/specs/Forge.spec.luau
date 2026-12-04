--!strict
-- The Forge: gauntlet prices make sense, and paying spends the right Brainrots.

return function(t: any, deps: any)
	local Forge = deps.Forge
	local BrainrotData = deps.BrainrotData

	-- The commonest Brainrots of a tier, commonest first.
	local function ofTier(tier: string): { any }
		local list = {}
		for _, item in BrainrotData.List do
			if item.Tier == tier then
				table.insert(list, item)
			end
		end
		table.sort(list, function(a, b)
			return a.Rarity < b.Rarity
		end)
		return list
	end

	t.it("sells gauntlets that get better and pricier", function()
		t.check(#Forge.GAUNTLETS >= 4, "too few gauntlets")
		local previous: any = nil
		for index, gauntlet in Forge.GAUNTLETS do
			t.eq(gauntlet.Order, index, gauntlet.Key .. " order")
			t.eq(Forge.ByKey[gauntlet.Key], gauntlet)
			t.check(gauntlet.Luck > 0 and gauntlet.Luck <= 3, gauntlet.Key .. " luck")
			for tier, n in gauntlet.Cost do
				t.check(table.find(Forge.TIER_ORDER, tier) ~= nil, gauntlet.Key .. " unknown tier " .. tostring(tier))
				t.check(n >= 1 and n == math.floor(n), gauntlet.Key .. " cost count")
				t.check(#ofTier(tier) > 0, gauntlet.Key .. " costs a tier with no Brainrots")
			end
			if previous then
				t.check(gauntlet.Luck > previous.Luck, gauntlet.Key .. " should beat " .. previous.Key)
			end
			previous = gauntlet
		end
		t.eq(Forge.costText({ Common = 30, Uncommon = 8 }), "30 Common + 8 Uncommon")
	end)

	t.it("spends the commonest Brainrots first", function()
		local commons = ofTier("Common")
		local inventory = { [commons[1].Id] = 10, [commons[2].Id] = 10, [commons[3].Id] = 10 }
		local plan = Forge.payPlan(inventory, { Common = 15 })
		t.check(plan ~= nil, "should afford 15 Common with 30")
		if plan then
			t.eq(plan[commons[1].Id], 10)
			t.eq(plan[commons[2].Id], 5)
			t.eq(plan[commons[3].Id], nil)
		end
	end)

	t.it("refuses when you're short, and counts each tier separately", function()
		local commons = ofTier("Common")
		local uncommons = ofTier("Uncommon")
		local inventory = { [commons[1].Id] = 40, [uncommons[1].Id] = 7 }
		t.eq(Forge.payPlan(inventory, { Common = 30, Uncommon = 8 }), nil)
		t.check(not Forge.canAfford(inventory, { Common = 41 }), "41 of 40")
		inventory[uncommons[1].Id] = 8
		t.check(Forge.canAfford(inventory, { Common = 30, Uncommon = 8 }), "exactly enough")
		local counts = Forge.countByTier(inventory)
		t.eq(counts.Common, 40)
		t.eq(counts.Uncommon, 8)
	end)

	t.it("never melts your last copy of the equipped Brainrot", function()
		local commons = ofTier("Common")
		local inventory = { [commons[1].Id] = 1, [commons[2].Id] = 15 }
		local plan = Forge.payPlan(inventory, { Common = 15 }, commons[1].Id)
		t.check(plan ~= nil, "should pay from the others")
		if plan then
			t.eq(plan[commons[1].Id], nil, "equipped copy kept")
			t.eq(plan[commons[2].Id], 15)
		end
		t.eq(Forge.payPlan({ [commons[1].Id] = 15 }, { Common = 15 }, commons[1].Id), nil)
		t.eq(Forge.countByTier({ [commons[1].Id] = 15 }, commons[1].Id).Common, 14)
	end)

	t.it("ignores unknown ids and empty stacks", function()
		local commons = ofTier("Common")
		t.eq(Forge.payPlan({ NotARealBrainrot = 99, [commons[1].Id] = 0 }, { Common = 1 }), nil)
	end)
end
