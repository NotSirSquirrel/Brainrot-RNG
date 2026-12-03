--!strict
-- Float-based rolling and luck maths.

-- Park-Miller PRNG: deterministic, and every product stays below 2^53 so it
-- is exact in doubles. Gives reproducible Monte Carlo runs on any machine.
local function seeded(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 16807) % 2147483647
		return (state - 1) / 2147483646
	end
end

return function(t: any, deps: any)
	local BrainrotData = deps.BrainrotData
	local RNG = deps.RNG
	local List = BrainrotData.List
	local rarest = List[#List]
	local commonest = List[1]

	t.describe("computeLuck", function()
		local function luck(additive: { number }, multiplicative: { number }, bonus: boolean?, single: number?)
			return RNG.computeLuck({
				Base = 1,
				Additive = additive,
				Multiplicative = multiplicative,
				BonusRoll = bonus == true,
				SingleRollMultiplier = single,
			})
		end

		t.it("is 1 with nothing active", function()
			t.eq(luck({}, {}), 1)
		end)
		t.it("adds gear and obby buffs", function()
			t.near(luck({ 0.3, 0.5 }, {}), 1.8, 1e-9)
		end)
		t.it("multiplies potions after adding", function()
			t.near(luck({ 0.3 }, { 2 }), 2.6, 1e-9)
			t.near(luck({ 0.3 }, { 2, 1.5 }), 3.9, 1e-9)
		end)
		t.it("doubles on a bonus roll", function()
			t.near(luck({ 0.3 }, { 2 }, true), 5.2, 1e-9)
		end)
		t.it("applies a one-roll mega-potion", function()
			t.near(luck({}, {}, false, 10), 10, 1e-9)
			t.near(luck({}, {}, true, 10), 20, 1e-9)
		end)
		t.it("ignores NaN and infinite inputs", function()
			local nan = 0 / 0
			t.eq(luck({ nan, math.huge }, { nan, -math.huge, math.huge }), 1)
			t.eq(luck({}, {}, false, nan), 1)
		end)
		t.it("ignores zero and negative potion multipliers", function()
			t.eq(luck({}, { 0, -3 }), 1)
		end)
		t.it("never drops below 1 or exceeds MAX_LUCK", function()
			t.eq(luck({ -50 }, {}), 1)
			t.eq(luck({}, { 1e9, 1e9 }), RNG.MAX_LUCK)
		end)
	end)

	t.describe("bonus rolls", function()
		t.it("lands on every 10th roll", function()
			for n = 1, 40 do
				t.eq(RNG.isBonusRoll(n), n % 10 == 0, "roll " .. n)
			end
		end)
	end)

	t.describe("effectiveRarity", function()
		t.it("divides rarity by luck but never goes below 1 in 2", function()
			local alpha = BrainrotData.ById.alpha_wolf
			t.eq(RNG.effectiveRarity(alpha, 1, nil), 100)
			t.eq(RNG.effectiveRarity(alpha, 10, nil), 10)
			t.eq(RNG.effectiveRarity(alpha, 1000, nil), 2)
		end)
		t.it("applies the native biome multiplier only in that biome", function()
			local shake = BrainrotData.ById.grimace_shake
			local storm = BrainrotData.Biomes.GrimaceStorm.NativeMultiplier
			t.eq(RNG.effectiveRarity(shake, 1, "GrimaceStorm"), 1000 / storm)
			t.eq(RNG.effectiveRarity(shake, 1, "Rave"), 1000)
			t.eq(RNG.effectiveRarity(shake, 1, nil), 1000)
		end)
	end)

	t.describe("roll", function()
		t.it("returns the rarest Brainrot at the bottom of the range", function()
			t.eq(RNG.roll(1, nil, function()
				return 0
			end), rarest)
		end)

		t.it("returns the most common Brainrot at the top of the range", function()
			t.eq(RNG.roll(1, nil, function()
				return 1 - 2 ^ -53
			end), commonest)
		end)

		t.it("can actually land 1 in 999,999,999,999 (float precision)", function()
			local weights, total = RNG.buildWeights(1, nil)
			local slice = weights[1] / total
			t.check(slice > 2 ^ -53 * 1000, "rarest slice is too thin to resolve")
			-- Just inside the slice -> rarest; just past it -> the next item.
			t.eq(RNG.roll(1, nil, function()
				return slice * 0.5
			end), rarest)
			t.check(RNG.roll(1, nil, function()
				return slice * 1.5
			end) ~= rarest, "rolls past the slice still returned the rarest")
		end)

		t.it("gives every Brainrot a non-zero chance", function()
			for _, item in List do
				t.check(RNG.chanceOf(item, 1, nil) > 0, item.Name .. " can never roll")
			end
		end)

		t.it("has chances that sum to 1", function()
			for _, luck in { 1, 10, 1e6 } do
				local sum = 0
				for _, item in List do
					sum += RNG.chanceOf(item, luck, nil)
				end
				t.near(sum, 1, 1e-9, "luck " .. luck)
			end
		end)

		t.it("always returns a Brainrot for any input in [0, 1)", function()
			local next = seeded(7)
			for _ = 1, 5000 do
				local item = RNG.roll(1, nil, next)
				t.check(item ~= nil and BrainrotData.ById[item.Id] == item, "roll returned an unknown item")
			end
		end)

		t.it("matches the predicted frequency (Monte Carlo, seeded)", function()
			local next = seeded(12345)
			local targets = { BrainrotData.ById.skibidi, BrainrotData.ById.sigma, BrainrotData.ById.alpha_wolf }
			local counts = {}
			local n = 200_000
			for _ = 1, n do
				local item = RNG.roll(1, nil, next)
				counts[item] = (counts[item] or 0) + 1
			end
			for _, item in targets do
				local p = RNG.chanceOf(item, 1, nil)
				local sd = math.sqrt(n * p * (1 - p))
				local observed = counts[item] or 0
				t.check(
					math.abs(observed - n * p) <= 5 * sd,
					string.format("%s: observed %d, expected %.1f ± %.1f", item.Name, observed, n * p, 5 * sd)
				)
			end
		end)

		t.it("makes rare Brainrots likelier and commons less likely as luck rises", function()
			local rare = BrainrotData.ById.grimace_shake
			t.check(RNG.chanceOf(rare, 10, nil) > RNG.chanceOf(rare, 1, nil), "luck did not help a rare")
			t.check(RNG.chanceOf(commonest, 10, nil) < RNG.chanceOf(commonest, 1, nil), "luck did not shift away from commons")
		end)

		t.it("makes native Brainrots about NativeMultiplier times likelier in their biome", function()
			local shake = BrainrotData.ById.grimace_shake
			local ratio = RNG.chanceOf(shake, 1, "GrimaceStorm") / RNG.chanceOf(shake, 1, nil)
			local expected = BrainrotData.Biomes.GrimaceStorm.NativeMultiplier
			t.near(ratio, expected, expected * 0.05)
		end)

		t.it("documents how far labels are from true odds", function()
			local _, total = RNG.buildWeights(1, nil)
			t.note(string.format(
				"true odds are about %.2fx harder than '1 in N' labels at luck 1 (single weighted pool)",
				total
			))
		end)
	end)
end
