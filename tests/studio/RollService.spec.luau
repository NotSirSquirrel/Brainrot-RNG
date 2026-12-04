--!strict
--[[
	RollService integration checks. Studio only: runs against the real
	service with the play-tester's player. Each case starts from a fresh
	profile; the real profile is restored afterwards and output to the
	client is muted so no cutscenes fire during the checks.
]]

return function(t: any, deps: any)
	local RollService = deps.RollService
	local RateLimit = deps.RateLimit
	local BrainrotData = deps.BrainrotData
	local Storage = deps.Storage
	local ReplicatedStorage = deps.ReplicatedStorage
	local player: Player = deps.Player
	local hooks = RollService._test
	local GamepassService = deps.GamepassService
	local PASS_KEYS = { "VIP", "VIPPlus", "QuickRoll", "SpeedRoll", "StoragePlus", "DoubleCash" }

	-- These checks assume no game passes (luck = 1, base storage);
	-- tests/studio/Gamepasses.spec.luau covers the passes.
	local originalPasses = GamepassService.ownedSet(player)
	for _, key in PASS_KEYS do
		GamepassService._test.set(player, key, false)
	end
	local original = hooks.swapProfile(player, nil)
	hooks.mute(player, true)

	local function fresh()
		hooks.swapProfile(player, nil)
		RateLimit.reset(player)
		return RollService.getProfile(player)
	end

	local function forceRoll(id: string)
		hooks.forceNext(player, id)
		return hooks.doRoll(player)
	end

	local ok, err = pcall(function()
		t.describe("remotes", function()
			t.it("creates every remote as a server-owned RemoteEvent", function()
				local folder = ReplicatedStorage:FindFirstChild("Remotes")
				t.check(folder ~= nil, "ReplicatedStorage.Remotes is missing")
				for _, name in { "RequestRoll", "SetSetting", "EquipBrainrot", "UpgradeStorage", "DeleteBrainrot", "RollResult", "StateSync", "Announce" } do
					local remote = folder:FindFirstChild(name)
					t.check(remote ~= nil and remote:IsA("RemoteEvent"), name .. " is missing or not a RemoteEvent")
				end
			end)
		end)

		t.describe("SetSetting rejects hostile input", function()
			t.it("keeps thresholds finite and in range", function()
				local profile = fresh()
				local hostile: { any } = { 0 / 0, math.huge, -math.huge, "10", {}, true, Vector3.zero }
				for _, value in hostile do
					hooks.handleSetSetting(player, "AutoSkipBelow", value)
					RateLimit.reset(player)
				end
				t.eq(profile.Settings.AutoSkipBelow, 0, "AutoSkipBelow changed by bad input")

				hooks.handleSetSetting(player, "AutoEquipAbove", -500)
				t.eq(profile.Settings.AutoEquipAbove, 0, "negative threshold not clamped")
				RateLimit.reset(player)
				hooks.handleSetSetting(player, "AutoEquipAbove", 1e30)
				t.eq(profile.Settings.AutoEquipAbove, 1e12, "huge threshold not clamped")
				RateLimit.reset(player)
				hooks.handleSetSetting(player, "AutoSkipBelow", 12.9)
				t.eq(profile.Settings.AutoSkipBelow, 12, "threshold not floored")
			end)

			t.it("only accepts booleans for toggles", function()
				local profile = fresh()
				hooks.handleSetSetting(player, "AutoRoll", 1)
				hooks.handleSetSetting(player, "QuickRoll", "yes")
				t.eq(profile.Settings.AutoRoll, false)
				t.eq(profile.Settings.QuickRoll, false)
				hooks.handleSetSetting(player, "AutoRoll", true)
				t.eq(profile.Settings.AutoRoll, true)
				profile.Settings.AutoRoll = false
			end)

			t.it("ignores unknown setting names", function()
				local profile = fresh()
				hooks.handleSetSetting(player, "Cash", 1e9)
				hooks.handleSetSetting(player, nil, 5)
				hooks.handleSetSetting(player, { "AutoRoll" }, true)
				t.eq(profile.Cash, 0)
				t.eq(profile.Settings.AutoRoll, false)
			end)
		end)

		t.describe("EquipBrainrot", function()
			t.it("refuses Brainrots the player does not own", function()
				local profile = fresh()
				hooks.handleEquip(player, "gigachad")
				t.eq(profile.Equipped, nil)
			end)

			t.it("refuses junk ids", function()
				local profile = fresh()
				profile.Inventory.gigachad = 1
				local junk: { any } = { 5, {}, string.rep("a", 500), "not_a_brainrot" }
				for _, value in junk do
					hooks.handleEquip(player, value)
					RateLimit.reset(player)
				end
				t.eq(profile.Equipped, nil)
			end)

			t.it("equips owned Brainrots and sets the aura attribute", function()
				local profile = fresh()
				profile.Inventory.gigachad = 1
				hooks.handleEquip(player, "gigachad")
				t.eq(profile.Equipped, "gigachad")
				t.eq(player:GetAttribute("Brainrot"), "gigachad")
				if player.Character then
					t.eq(player.Character:GetAttribute("Brainrot"), "gigachad", "character attribute")
				end
				RateLimit.reset(player)
				hooks.handleEquip(player, "")
				t.eq(profile.Equipped, nil)
				t.eq(player:GetAttribute("Brainrot"), "")
			end)
		end)

		t.describe("rolling", function()
			t.it("refuses a second roll while the first is still playing", function()
				local profile = fresh()
				hooks.handleRequestRoll(player)
				hooks.handleRequestRoll(player)
				hooks.handleRequestRoll(player)
				t.eq(profile.RollCount, 1)
			end)

			t.it("refuses manual rolls while Auto Roll is on", function()
				local profile = fresh()
				profile.Settings.AutoRoll = true
				hooks.handleRequestRoll(player)
				t.eq(profile.RollCount, 0)
				profile.Settings.AutoRoll = false
			end)

			t.it("rate-limits remote spam", function()
				local profile = fresh()
				for _ = 1, 30 do
					profile.BusyUntil = 0 -- remove pacing so only the rate limiter can block
					hooks.handleRequestRoll(player)
				end
				t.check(profile.RollCount <= 7, "rate limiter let " .. profile.RollCount .. " rolls through")
				t.check(profile.RollCount >= 1, "rate limiter blocked everything")
			end)

			t.it("reserves time matching the cutscene", function()
				fresh()
				local common = forceRoll("skibidi")
				local mythic = forceRoll("chronos_of_the_brainrot")
				t.check(common.Duration > 0, "no cooldown on common roll")
				t.check(mythic.Duration > common.Duration, "mythic roll should reserve more time")
			end)

			t.it("makes every 10th roll a 2x bonus roll", function()
				fresh()
				for n = 1, 20 do
					local result = hooks.doRoll(player)
					t.eq(result.Bonus, n % 10 == 0, "roll " .. n)
				end
			end)

			t.it("doubles luck on the bonus roll", function()
				fresh()
				local results = {}
				for n = 1, 10 do
					results[n] = hooks.doRoll(player)
				end
				t.near(results[10].Luck, results[9].Luck * 2, 1e-9)
			end)
		end)

		t.describe("inventory", function()
			t.it("stacks duplicates", function()
				local profile = fresh()
				forceRoll("sigma")
				forceRoll("sigma")
				t.eq(profile.Inventory.sigma, 2)
			end)

			t.it("auto-skips rolls below the threshold", function()
				local profile = fresh()
				profile.Settings.AutoSkipBelow = 100
				local result = forceRoll("skibidi")
				t.eq(result.Outcome, "Skipped")
				t.eq(profile.Inventory.skibidi, nil)
				t.eq(result.Sold, Storage.sellValue(BrainrotData.ById.skibidi), "auto-deleted rolls are sold")
				t.eq(profile.Cash, result.Sold)
				local kept = forceRoll("alpha_wolf")
				t.eq(kept.Outcome, "Stored")
			end)

			t.it("reports storage full and still stacks owned Brainrots", function()
				local profile = fresh()
				local slots = RollService.storageSlots(player)
				for i = 1, slots do
					profile.Inventory[BrainrotData.List[i].Id] = 1
				end
				local result = forceRoll(BrainrotData.List[slots + 1].Id)
				t.eq(result.Outcome, "StorageFull")
				t.eq(profile.Inventory[BrainrotData.List[slots + 1].Id], nil)
				local dup = forceRoll(BrainrotData.List[1].Id)
				t.eq(dup.Outcome, "Stored")
			end)

			t.it("auto-equips only rarer Brainrots", function()
				local profile = fresh()
				profile.Settings.AutoEquipAbove = 1
				t.check(forceRoll("gigachad").Equipped, "first roll should equip")
				t.check(not forceRoll("chad").Equipped, "should not downgrade to a commoner roll")
				t.eq(profile.Equipped, "gigachad")
				t.check(forceRoll("grimace_shake").Equipped, "rarer roll should equip")
				t.eq(profile.Equipped, "grimace_shake")
			end)

			t.it("never auto-equips when Auto-Equip is off", function()
				local profile = fresh()
				profile.Settings.AutoEquipAbove = 0
				forceRoll("grimace_shake")
				t.eq(profile.Equipped, nil)
			end)

			t.it("charges the right price for storage upgrades and refuses when broke", function()
				local profile = fresh()
				hooks.handleUpgradeStorage(player)
				t.eq(profile.StorageLevel, 0, "upgraded without cash")
				local cost = RollService.storageUpgradeCost(0)
				RollService.addCash(player, cost + 5)
				RateLimit.reset(player)
				hooks.handleUpgradeStorage(player)
				t.eq(profile.StorageLevel, 1)
				t.eq(profile.Cash, 5)
			end)

			t.it("deletes Brainrots for cash and refuses bad requests", function()
				local profile = fresh()
				profile.Inventory.gigachad = 3
				hooks.handleEquip(player, "gigachad")
				local value = Storage.sellValue(BrainrotData.ById.gigachad)
				RateLimit.reset(player)
				hooks.handleDelete(player, "gigachad", 1)
				t.eq(profile.Inventory.gigachad, 2)
				t.eq(profile.Cash, value)
				local bads: { any } = { 0, -2, 0 / 0, math.huge, "lots", {} }
				for _, bad in bads do
					hooks.handleDelete(player, "gigachad", bad)
				end
				hooks.handleDelete(player, "not_a_brainrot", "All")
				hooks.handleDelete(player, "sigma", "All") -- not owned
				t.eq(profile.Inventory.gigachad, 2, "bad deletes changed the inventory")
				t.eq(profile.Cash, value)
				RateLimit.reset(player)
				hooks.handleDelete(player, "gigachad", 99)
				t.eq(profile.Inventory.gigachad, nil, "deleting more than owned deletes them all")
				t.eq(profile.Cash, value * 3)
				t.eq(profile.Equipped, nil, "deleting the last copy unequips it")
			end)

			t.it("consumes Brainrots for crafting and unequips when the last copy goes", function()
				local profile = fresh()
				profile.Inventory.gigachad = 2
				hooks.handleEquip(player, "gigachad")
				t.check(not RollService.consumeBrainrot(player, "gigachad", 3), "consumed more than owned")
				t.check(RollService.consumeBrainrot(player, "gigachad", 2), "could not consume owned copies")
				t.eq(profile.Inventory.gigachad, nil)
				t.eq(profile.Equipped, nil)
			end)
		end)

		t.describe("luck sources", function()
			t.it("adds obby buffs and multiplies potions", function()
				fresh()
				RollService.addBuff(player, "ObbyEasy", "Additive", 0.3, 60)
				t.near(RollService.getDisplayLuck(player), 1.3, 1e-9)
				RollService.addBuff(player, "RizzPotion", "Multiplicative", 2, 60)
				t.near(RollService.getDisplayLuck(player), 2.6, 1e-9)
			end)

			t.it("refreshes a buff from the same source instead of stacking", function()
				fresh()
				RollService.addBuff(player, "ObbyEasy", "Additive", 0.3, 60)
				RollService.addBuff(player, "ObbyEasy", "Additive", 0.3, 60)
				t.near(RollService.getDisplayLuck(player), 1.3, 1e-9)
			end)

			t.it("expires buffs", function()
				fresh()
				RollService.addBuff(player, "ObbyHard", "Additive", 0.5, 0.05)
				task.wait(0.1)
				t.near(RollService.getDisplayLuck(player), 1, 1e-9)
			end)

			t.it("adds gauntlet luck per hand slot", function()
				fresh()
				RollService.setGear(player, "LeftHand", 0.5)
				RollService.setGear(player, "RightHand", 0.8)
				t.near(RollService.getDisplayLuck(player), 2.3, 1e-9)
				RollService.setGear(player, "RightHand", nil)
				t.near(RollService.getDisplayLuck(player), 1.5, 1e-9)
			end)

			t.it("uses a mega-potion on exactly one roll", function()
				fresh()
				t.check(RollService.queueSingleRollPotion(player, 10), "could not queue potion")
				t.check(not RollService.queueSingleRollPotion(player, 10), "queued a second potion")
				local first = hooks.doRoll(player)
				local second = hooks.doRoll(player)
				t.near(first.Luck, 10, 1e-9)
				t.near(second.Luck, 1, 1e-9)
			end)

			t.it("rejects NaN and infinite buff values", function()
				fresh()
				RollService.addBuff(player, "Bad", "Additive", 0 / 0, 60)
				RollService.addBuff(player, "Bad2", "Multiplicative", math.huge, 60)
				RollService.addCash(player, 0 / 0)
				t.near(RollService.getDisplayLuck(player), 1, 1e-9)
				t.eq(RollService.getProfile(player).Cash, 0)
			end)
		end)
	end)

	-- Always restore the real profile and passes, even if a case crashed.
	for _, key in PASS_KEYS do
		GamepassService._test.set(player, key, originalPasses[key] == true)
	end
	hooks.swapProfile(player, original)
	hooks.mute(player, false)
	RateLimit.reset(player)
	hooks.resync(player)
	if not ok then
		error(err, 0)
	end
end
