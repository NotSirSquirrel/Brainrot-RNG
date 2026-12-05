--!strict
-- Rewards: daily streaks, playtime gifts and the friend boost.

return function(t: any, deps: any)
	local Rewards = deps.Rewards
	local Materials = deps.Materials

	local function checkReward(reward: any, label: string)
		local any = false
		if reward.Cash then
			t.check(reward.Cash > 0, label .. " cash")
			any = true
		end
		if reward.Materials then
			for key, n in reward.Materials do
				t.check(Materials.ByKey[key] ~= nil, label .. " unknown material " .. tostring(key))
				t.check(n > 0, label .. " material count")
			end
			any = true
		end
		if reward.Luck then
			t.check(reward.Luck.Duration > 0, label .. " luck duration")
			if reward.Luck.Kind == "Multiplicative" then
				t.check(reward.Luck.Value > 1, label .. " luck multiplier")
			else
				t.check(reward.Luck.Value > 0, label .. " luck bonus")
			end
			any = true
		end
		t.check(any, label .. " gives nothing")
		t.check(Rewards.describe(reward) ~= "", label .. " has no description")
	end

	t.it("has a reward every day of the week, growing to day 7", function()
		t.eq(#Rewards.DAILY, 7)
		for day, reward in Rewards.DAILY do
			checkReward(reward, "day " .. day)
			if day > 1 then
				t.check((reward.Cash or 0) >= (Rewards.DAILY[day - 1].Cash or 0), "day " .. day .. " pays less than the day before")
			end
		end
		checkReward(Rewards.INVITE_REWARD, "invite")
	end)

	t.it("grows the streak on consecutive days and resets after a gap", function()
		local first = Rewards.daily(0, 0, 100)
		t.eq(first.CanClaim, true)
		t.eq(first.Streak, 1)
		t.eq(first.Day, 1)
		local claimed = Rewards.daily(100, 1, 100)
		t.eq(claimed.CanClaim, false)
		t.eq(claimed.Streak, 1)
		local tomorrow = Rewards.daily(100, 1, 101)
		t.eq(tomorrow.CanClaim, true)
		t.eq(tomorrow.Streak, 2)
		t.eq(tomorrow.Day, 2)
		local missed = Rewards.daily(100, 5, 102)
		t.eq(missed.Streak, 1)
		local week2 = Rewards.daily(100, 7, 101)
		t.eq(week2.Streak, 8)
		t.eq(week2.Day, 1)
		t.eq(Rewards.cardFor(14), 7)
		t.eq(Rewards.dayNumber(86400 * 3 + 5), 3)
	end)

	t.it("unlocks gifts in order the longer you play", function()
		local previous = 0
		for i, gift in Rewards.GIFTS do
			t.check(gift.Minutes > previous, "gift " .. i .. " out of order")
			previous = gift.Minutes
			checkReward(gift.Reward, "gift " .. i)
		end
		local gift = Rewards.GIFTS[1]
		t.eq(Rewards.giftWait(gift, 0), gift.Minutes * 60)
		t.eq(Rewards.giftWait(gift, gift.Minutes * 60 + 5), 0)
	end)

	t.it("adds luck per friend, capped", function()
		t.eq(Rewards.friendLuck(0), 0)
		t.near(Rewards.friendLuck(2), 0.2, 1e-9)
		t.eq(Rewards.friendLuck(50), Rewards.FRIEND_LUCK_MAX)
	end)
end
