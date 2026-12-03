--!strict
--[[
	Game pass integration checks (Studio only). Grants and revokes passes on
	the play-tester through GamepassService's test hook, on a fresh profile,
	then restores the real profile and the real pass set.
]]

local ALL_KEYS = { "VIP", "VIPPlus", "QuickRoll", "SpeedRoll", "StoragePlus", "DoubleCash" }

return function(t: any, deps: any)
	local RollService = deps.RollService
	local GamepassService = deps.GamepassService
	local Gamepasses = deps.Gamepasses
	local RateLimit = deps.RateLimit
	local player: Player = deps.Player
	local hooks = RollService._test

	local originalProfile = hooks.swapProfile(player, nil)
	local originalPasses = GamepassService.ownedSet(player)
	hooks.mute(player, true)

	local function withPasses(passes: { [string]: boolean })
		for _, key in ALL_KEYS do
			GamepassService._test.set(player, key, passes[key] == true)
		end
		hooks.swapProfile(player, nil)
		RateLimit.reset(player)
		return RollService.getProfile(player)
	end

	local ok, err = pcall(function()
		t.describe("ownership", function()
			t.it("mirrors owned passes to player attributes", function()
				withPasses({ VIP = true })
				t.eq(player:GetAttribute("Pass_VIP"), true)
				t.eq(player:GetAttribute("Pass_VIPPlus"), nil)
				withPasses({})
				t.eq(player:GetAttribute("Pass_VIP"), nil)
			end)
		end)

		t.describe("VIP luck", function()
			t.it("multiplies luck by 1.2 / 1.25 / 1.5", function()
				withPasses({})
				t.near(RollService.getDisplayLuck(player), 1, 1e-9)
				withPasses({ VIP = true })
				t.near(RollService.getDisplayLuck(player), 1.2, 1e-9)
				withPasses({ VIPPlus = true })
				t.near(RollService.getDisplayLuck(player), 1.25, 1e-9)
				withPasses({ VIP = true, VIPPlus = true })
				t.near(RollService.getDisplayLuck(player), 1.5, 1e-9)
			end)

			t.it("applies to real rolls and stacks with potions and the bonus roll", function()
				withPasses({ VIP = true })
				RollService.addBuff(player, "RizzPotion", "Multiplicative", 2, 60)
				local results = {}
				for n = 1, 10 do
					results[n] = hooks.doRoll(player)
				end
				t.near(results[1].Luck, 2.4, 1e-9)
				t.near(results[10].Luck, 4.8, 1e-9, "bonus roll")
			end)
		end)

		t.describe("Quick Roll", function()
			t.it("can't be switched on without the pass", function()
				local profile = withPasses({})
				hooks.handleSetSetting(player, "QuickRoll", true)
				t.eq(profile.Settings.QuickRoll, false)
			end)

			t.it("is ignored at roll time even if the setting were forced on", function()
				local profile = withPasses({})
				profile.Settings.QuickRoll = true
				local result = hooks.doRoll(player)
				t.eq(result.Quick, false)
			end)

			t.it("works with the pass", function()
				local profile = withPasses({ QuickRoll = true })
				hooks.handleSetSetting(player, "QuickRoll", true)
				t.eq(profile.Settings.QuickRoll, true)
				t.eq(hooks.doRoll(player).Quick, true)
			end)

			t.it("switches off if the pass goes away", function()
				local profile = withPasses({ QuickRoll = true })
				hooks.handleSetSetting(player, "QuickRoll", true)
				GamepassService._test.set(player, "QuickRoll", false)
				t.eq(profile.Settings.QuickRoll, false)
			end)
		end)

		t.describe("Speed Roll", function()
			t.it("shortens the wait between rolls", function()
				withPasses({})
				hooks.forceNext(player, "skibidi")
				local normal = hooks.doRoll(player)
				withPasses({ SpeedRoll = true })
				hooks.forceNext(player, "skibidi")
				local fast = hooks.doRoll(player)
				t.eq(fast.Fast, true)
				t.eq(normal.Fast, false)
				t.check(fast.Duration < normal.Duration, "Speed Roll did not shorten the roll")
			end)
		end)

		t.describe("Storage+", function()
			t.it("adds 50 slots", function()
				withPasses({})
				local base = RollService.storageSlots(player)
				withPasses({ StoragePlus = true })
				t.eq(RollService.storageSlots(player), base + Gamepasses.STORAGE_PLUS_SLOTS)
			end)
		end)

		t.describe("2x Cash", function()
			t.it("doubles earned income but not raw cash changes", function()
				local profile = withPasses({ DoubleCash = true })
				RollService.addIncome(player, 50)
				t.eq(profile.Cash, 100)
				RollService.addCash(player, 10)
				t.eq(profile.Cash, 110)
			end)

			t.it("pays normal income without the pass", function()
				local profile = withPasses({})
				RollService.addIncome(player, 50)
				t.eq(profile.Cash, 50)
			end)

			t.it("ignores bad income values", function()
				local profile = withPasses({ DoubleCash = true })
				RollService.addIncome(player, -50)
				RollService.addIncome(player, 0 / 0)
				RollService.addIncome(player, math.huge)
				t.eq(profile.Cash, 0)
			end)
		end)
	end)

	-- Restore the real passes and profile.
	for _, key in ALL_KEYS do
		GamepassService._test.set(player, key, originalPasses[key] == true)
	end
	hooks.swapProfile(player, originalProfile)
	hooks.mute(player, false)
	RateLimit.reset(player)
	hooks.resync(player)
	if not ok then
		error(err, 0)
	end
end
