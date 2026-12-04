--!strict
-- Storage: slots, upgrade prices, sell values and the number labels.

return function(t: any, deps: any)
	local Storage = deps.Storage
	local BrainrotData = deps.BrainrotData

	t.it("starts at 30 slots and grows with upgrades and Storage+", function()
		t.eq(Storage.slots(0, false), 30)
		t.eq(Storage.slots(1, false), 40)
		t.eq(Storage.slots(0, true), 80)
		t.eq(Storage.slots(Storage.MAX_LEVEL, true), 30 + 250 + 50)
	end)

	t.it("makes every upgrade dearer than the last", function()
		t.eq(Storage.upgradeCost(0), 250)
		for level = 1, Storage.MAX_LEVEL do
			t.check(Storage.upgradeCost(level) > Storage.upgradeCost(level - 1), "upgrade " .. level .. " is not dearer")
		end
	end)

	t.it("sells rarer Brainrots for more, and everything for at least $1", function()
		local previous = 0
		for _, item in BrainrotData.List do
			local value = Storage.sellValue(item)
			t.check(value >= 1 and value == math.floor(value), item.Id .. " sell value")
			t.check(value >= previous, item.Id .. " sells for less than a commoner Brainrot")
			previous = value
		end
	end)

	t.it("counts used slots by different Brainrots, not copies", function()
		t.eq(Storage.used({ a = 5, b = 1, c = 0 }), 2)
		t.eq(Storage.used({}), 0)
	end)

	t.it("offers auto-delete choices from off upwards", function()
		t.eq(Storage.AUTO_DELETE_CHOICES[1], 0)
		for i = 2, #Storage.AUTO_DELETE_CHOICES do
			t.check(Storage.AUTO_DELETE_CHOICES[i] > Storage.AUTO_DELETE_CHOICES[i - 1], "choices out of order")
		end
	end)

	t.it("writes odds and cash the way players read them", function()
		t.eq(Storage.oddsText(2), "1 in 2")
		t.eq(Storage.oddsText(1000), "1 in 1,000")
		t.eq(Storage.oddsText(999999), "1 in 999,999")
		t.eq(Storage.oddsText(2500000), "1 in 2.5M")
		t.eq(Storage.oddsText(1e12), "1 in 1000B")
		t.eq(Storage.cashText(1234), "$1,234")
		t.eq(Storage.cashText(100), "$100")
		t.eq(Storage.cashText(1500000), "$1.5M")
	end)
end
