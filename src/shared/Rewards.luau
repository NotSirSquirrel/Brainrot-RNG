--!strict
--[[
	Rewards
	The reasons to come back and to stay a bit longer, as pure data and maths
	(RewardsService hands them out, the client shows them, Lune tests them).

	  Daily       claim once per day (UTC). Coming back the next day grows
	              your streak; skip a day and it starts again at Day 1. The
	              7 days repeat, and Day 7 is the big one.
	  Gifts       presents that unlock the longer you play in one session.
	  Friends     every friend in your server adds luck, up to a cap.
	  Invites     a friend who joins from your invite gives you a gift too.
]]

local Materials = require(script.Parent.Materials)

export type LuckGift = { Kind: "Additive" | "Multiplicative", Value: number, Duration: number }

export type Reward = {
	Cash: number?,
	Materials: Materials.Bag?,
	Luck: LuckGift?,
}

export type Gift = { Minutes: number, Reward: Reward }

export type DailyState = {
	CanClaim: boolean,
	Streak: number, -- the streak you'd have after claiming (or have, if claimed today)
	Day: number, -- 1..7: which reward card that is
}

local Rewards = {}

Rewards.DAY_SECONDS = 86400

-- Day 1..7, repeating.
Rewards.DAILY = {
	{ Cash = 150 },
	{ Cash = 300, Materials = { Scrap = 5 } },
	{ Cash = 500, Luck = { Kind = "Additive", Value = 0.5, Duration = 300 } },
	{ Cash = 800, Materials = { Petal = 4, Corn = 4 } },
	{ Cash = 1200, Materials = { Crystal = 4, SeaGlass = 3 } },
	{ Cash = 2000, Luck = { Kind = "Multiplicative", Value = 1.5, Duration = 600 } },
	{ Cash = 5000, Materials = { Star = 3, Ember = 3, CaveGem = 2 }, Luck = { Kind = "Multiplicative", Value = 2, Duration = 900 } },
} :: { Reward }

-- Unlocked by minutes played this session.
Rewards.GIFTS = {
	{ Minutes = 2, Reward = { Cash = 50 } },
	{ Minutes = 5, Reward = { Cash = 100, Materials = { Scrap = 3 } } },
	{ Minutes = 10, Reward = { Luck = { Kind = "Additive", Value = 0.3, Duration = 300 } } },
	{ Minutes = 15, Reward = { Cash = 300, Materials = { Petal = 2, Corn = 2 } } },
	{ Minutes = 25, Reward = { Cash = 500, Materials = { Crystal = 3 } } },
	{ Minutes = 40, Reward = { Luck = { Kind = "Multiplicative", Value = 1.5, Duration = 600 } } },
	{ Minutes = 60, Reward = { Cash = 1500, Materials = { Ember = 2, Star = 2 } } },
	{ Minutes = 90, Reward = { Cash = 3000, Materials = { CaveGem = 2, Feather = 2, WishCoin = 1 }, Luck = { Kind = "Multiplicative", Value = 2, Duration = 600 } } },
} :: { Gift }

Rewards.FRIEND_LUCK_EACH = 0.1
Rewards.FRIEND_LUCK_MAX = 0.5

-- A friend joining from your invite.
Rewards.INVITE_REWARD = { Cash = 500, Luck = { Kind = "Additive", Value = 0.5, Duration = 600 } } :: Reward

-- Days since 1970 (UTC) for a unix time.
function Rewards.dayNumber(unixTime: number): number
	return math.floor(unixTime / Rewards.DAY_SECONDS)
end

-- Which card (1..7) a streak lands on.
function Rewards.cardFor(streak: number): number
	return ((math.max(1, streak) - 1) % #Rewards.DAILY) + 1
end

-- Where you stand today, given the day you last claimed and your streak then.
function Rewards.daily(lastDay: number, streak: number, today: number): DailyState
	if lastDay == today and streak > 0 then
		return { CanClaim = false, Streak = streak, Day = Rewards.cardFor(streak) }
	end
	local nextStreak = if lastDay == today - 1 then streak + 1 else 1
	return { CanClaim = true, Streak = nextStreak, Day = Rewards.cardFor(nextStreak) }
end

-- Seconds until a gift unlocks (0 = ready).
function Rewards.giftWait(gift: Gift, playedSeconds: number): number
	return math.max(0, gift.Minutes * 60 - playedSeconds)
end

-- Extra additive luck for `count` friends in the server.
function Rewards.friendLuck(count: number): number
	return math.min(Rewards.FRIEND_LUCK_MAX, math.max(0, count) * Rewards.FRIEND_LUCK_EACH)
end

-- "$500 + 5 Scrap Metal + x1.5 luck (10 min)"
function Rewards.describe(reward: Reward): string
	local parts: { string } = {}
	if reward.Cash then
		table.insert(parts, "$" .. tostring(reward.Cash))
	end
	local stuff = Materials.costText(reward.Materials)
	if stuff ~= "" then
		table.insert(parts, stuff)
	end
	local luck = reward.Luck
	if luck then
		local amount = if luck.Kind == "Additive"
			then string.format("+%d%% luck", math.floor(luck.Value * 100 + 0.5))
			else string.format("x%g luck", luck.Value)
		table.insert(parts, string.format("%s (%d min)", amount, math.floor(luck.Duration / 60 + 0.5)))
	end
	return table.concat(parts, " + ")
end

return Rewards
