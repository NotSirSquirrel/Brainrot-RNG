--!strict
--[[
	Rewards integration checks (Studio only): the daily reward pays once a
	day and grows the streak, gifts open only when unlocked and only once,
	and bad requests are ignored. Runs on a fresh profile and reward state,
	then puts back your real ones.
]]

return function(t: any, deps: any)
	local RewardsService = deps.RewardsService
	local Rewards = deps.Rewards
	local RollService = deps.RollService
	local player: Player = deps.Player
	local hooks = RollService._test
	local rewardHooks = RewardsService._test
	local materialHooks = deps.MaterialService._test

	local originalProfile = hooks.swapProfile(player, nil)
	local originalBag = materialHooks.swapBag(player, {})
	local originalState = rewardHooks.swapState(player, rewardHooks.newState())
	hooks.mute(player, true)

	local function cash(): number
		local profile = RollService.getProfile(player)
		return if profile then profile.Cash else -1
	end

	local ok, err = pcall(function()
		t.describe("daily reward", function()
			t.it("pays day 1, then nothing more today", function()
				local day = 20000
				rewardHooks.setClock(function()
					return day * Rewards.DAY_SECONDS + 100
				end)
				local before = cash()
				local claimed = rewardHooks.claimDaily(player)
				t.eq(claimed, true)
				t.eq(cash(), before + (Rewards.DAILY[1].Cash or 0))
				t.eq((rewardHooks.claimDaily(player)), false)
				t.eq(cash(), before + (Rewards.DAILY[1].Cash or 0))
				-- Next day: the streak grows.
				day += 1
				t.eq((rewardHooks.claimDaily(player)), true)
				local state = RewardsService.getState(player)
				t.eq(state and state.Streak, 2)
				-- Skip a day: back to day 1.
				day += 2
				t.eq((rewardHooks.claimDaily(player)), true)
				state = RewardsService.getState(player)
				t.eq(state and state.Streak, 1)
			end)
		end)

		t.describe("playtime gifts", function()
			t.it("open only once they've unlocked, and only once", function()
				rewardHooks.setPlayed(player, 0)
				t.eq((rewardHooks.claimGift(player, 1)), false)
				rewardHooks.setPlayed(player, Rewards.GIFTS[1].Minutes * 60 + 1)
				t.eq((rewardHooks.claimGift(player, 1)), true)
				t.eq((rewardHooks.claimGift(player, 1)), false)
				t.eq((rewardHooks.claimGift(player, 999)), false)
				t.eq((rewardHooks.claimGift(player, 2)), false)
			end)

			t.it("gives materials from a gift", function()
				local index = 2
				rewardHooks.setPlayed(player, Rewards.GIFTS[index].Minutes * 60 + 1)
				local bag = deps.MaterialService.getBag(player)
				local before = bag.Scrap or 0
				t.eq((rewardHooks.claimGift(player, index)), true)
				t.eq(deps.MaterialService.getBag(player).Scrap or 0, before + (Rewards.GIFTS[index].Reward.Materials.Scrap or 0))
			end)
		end)
	end)

	rewardHooks.setClock(nil)
	rewardHooks.swapState(player, originalState)
	materialHooks.swapBag(player, originalBag)
	hooks.swapProfile(player, originalProfile)
	hooks.mute(player, false)
	if not ok then
		error(err, 0)
	end
end
