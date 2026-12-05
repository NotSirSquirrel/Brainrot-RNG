--!strict
-- SaveData: cleaning up saves and the one-server-at-a-time lock.

return function(t: any, deps: any)
	local SaveData = deps.SaveData
	local BrainrotData = deps.BrainrotData
	local Forge = deps.Forge

	local someId = BrainrotData.List[1].Id
	local gauntletKey = Forge.GAUNTLETS[1].Key

	t.it("starts new players with an empty save", function()
		local data = SaveData.fromStored(nil)
		t.eq(data.Version, SaveData.VERSION)
		t.eq(data.RollCount, 0)
		t.eq(data.Cash, 0)
		t.eq(next(data.Inventory), nil)
		t.eq(#data.Forge.Owned, 0)
	end)

	t.it("keeps good data and throws away junk", function()
		local data = SaveData.fromStored({
			Version = SaveData.VERSION,
			RollCount = 42.7,
			Cash = -5,
			StorageLevel = 9999,
			Inventory = { [someId] = 3, NotARealBrainrot = 5, [1] = 2 },
			Equipped = "NotARealBrainrot",
			Settings = { AutoRoll = true, QuickRoll = "yes", AutoSkipBelow = 0 / 0, AutoEquipAbove = 100 },
			Forge = { Owned = { gauntletKey, gauntletKey, "Fake" }, Equipped = "Fake" },
			Materials = { Scrap = 12, Fake = 3, Ember = -2, Crystal = 1e9 },
			Daily = { LastDay = 20000.7, Streak = "lots" },
		})
		t.eq(data.RollCount, 42)
		t.eq(data.Cash, 0)
		t.check(data.StorageLevel <= deps.Storage.MAX_LEVEL, "storage level capped")
		t.eq(data.Inventory[someId], 3)
		t.eq(data.Inventory.NotARealBrainrot, nil)
		t.eq(data.Equipped, nil)
		t.eq(data.Settings.AutoRoll, true)
		t.eq(data.Settings.QuickRoll, false)
		t.eq(data.Settings.AutoSkipBelow, 0)
		t.eq(data.Settings.AutoEquipAbove, 100)
		t.eq(#data.Forge.Owned, 1)
		t.eq(data.Forge.Equipped, nil)
		t.eq(data.Materials.Scrap, 12)
		t.eq(data.Materials.Fake, nil)
		t.eq(data.Materials.Ember, nil)
		t.eq(data.Materials.Crystal, deps.Materials.MAX)
		t.eq(data.Daily.LastDay, 20000)
		t.eq(data.Daily.Streak, 0)
	end)

	t.it("keeps the equipped Brainrot and gauntlet when you own them", function()
		local data = SaveData.fromStored({
			Inventory = { [someId] = 1 },
			Equipped = someId,
			Forge = { Owned = { gauntletKey }, Equipped = gauntletKey },
		})
		t.eq(data.Equipped, someId)
		t.eq(data.Forge.Equipped, gauntletKey)
	end)

	t.it("refuses saves from a newer version of the game", function()
		t.check(not pcall(SaveData.fromStored, { Version = SaveData.VERSION + 1 }), "newer save accepted")
	end)

	t.it("lets only one server hold a save at a time", function()
		local now = 1_000_000
		t.eq(SaveData.canClaim(nil, "A", now), "ok")
		local record = SaveData.claim(nil, "A", now)
		t.eq(record.Lock.Job, "A")
		t.eq(SaveData.canClaim(record, "A", now), "ok")
		t.eq(SaveData.canClaim(record, "B", now + 10), "locked")
		-- A crashed server's lock goes stale.
		t.eq(SaveData.canClaim(record, "B", now + SaveData.LOCK_STALE), "ok")
	end)

	t.it("only writes from the server holding the lock, and clears it on leave", function()
		local now = 1_000_000
		local record = SaveData.claim({ Data = { RollCount = 5 } }, "A", now)
		t.eq(record.Data.RollCount, 5)
		local data = SaveData.fromStored(record.Data)
		data.RollCount = 9
		t.eq(SaveData.commit(record, data, "B", now, false), nil)
		local saved = SaveData.commit(record, data, "A", now + 60, false)
		t.eq(saved.Data.RollCount, 9)
		t.eq(saved.Lock.At, now + 60)
		local released = SaveData.commit(saved, data, "A", now + 70, true)
		t.eq(released.Lock, nil)
		t.eq(SaveData.canClaim(released, "B", now + 71), "ok")
	end)
end
