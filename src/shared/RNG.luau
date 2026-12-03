--!strict
--[[
	RNG
	Floating-point weighted rolling and luck math. Pure functions: no Roblox
	services, no state, so the server owns every call that matters and the
	client can reuse the same math to show odds in UI.

	WHY FLOATS
	math.random(1, n) only accepts 32-bit integers, so it cannot express
	"1 in 999,999,999,999". Instead every Brainrot gets a weight of
	1 / effectiveRarity, and we draw a single uniform float in [0, 1),
	scale it by the total weight, and walk the cumulative sum.

	PRECISION
	The rarest weight (1e-12) is ~3e-13 of the total weight. A double has
	53 bits of mantissa (~1.1e-16 relative error), so that slice is several
	thousand units of precision wide. We walk the pool from RAREST to most
	common so the tiny weights are summed while the running total is still
	near zero, where absolute float error is smallest. Summing common-first
	would bury them under the rounding error of a total near 3.

	LUCK
	luck = (Base + sum(Additive)) * product(Multiplicative)
	       * (2 if bonus roll) * (single-roll mega-potion, if consumed)
	Luck divides each Brainrot's rarity, but never below the most common
	rarity (1 in 2), so luck shifts probability toward rare items instead of
	letting commons "overflow". Native biomes divide rarity again by the
	biome's NativeMultiplier (5x-10x).

	DISPLAYED VS TRUE ODDS
	"1 in N" is the item's label and its relative weight. Because all weights
	share one pool, the true chance of an item is weight / totalWeight; use
	RNG.chanceOf for the exact number (for example in a "true odds" tooltip).
]]

local BrainrotData = require(script.Parent.BrainrotData)

type Brainrot = BrainrotData.Brainrot
type BiomeName = BrainrotData.BiomeName

export type LuckInputs = {
	Base: number, -- 1 for every player
	Additive: { number }, -- gauntlets, obby buffs, steal buffs: 0.3 means +30%
	Multiplicative: { number }, -- potions: 2 means x2
	BonusRoll: boolean, -- every 10th roll
	SingleRollMultiplier: number?, -- crafted mega-potion consumed by this roll
}

local RNG = {}

RNG.BONUS_ROLL_EVERY = 10
RNG.BONUS_ROLL_MULTIPLIER = 2
RNG.MAX_LUCK = 1e12

-- Pool sorted rarest first (see PRECISION above).
local POOL: { Brainrot } = table.clone(BrainrotData.List)
table.sort(POOL, function(a, b)
	return a.Rarity > b.Rarity
end)

local MIN_EFFECTIVE_RARITY = BrainrotData.List[1].Rarity

local function isFinite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

function RNG.isBonusRoll(rollNumber: number): boolean
	return rollNumber % RNG.BONUS_ROLL_EVERY == 0
end

function RNG.computeLuck(inputs: LuckInputs): number
	local base = if isFinite(inputs.Base) then inputs.Base else 1
	local luck = base
	for _, value in inputs.Additive do
		if isFinite(value) then
			luck += value
		end
	end
	for _, value in inputs.Multiplicative do
		if isFinite(value) and value > 0 then
			luck *= value
		end
	end
	if inputs.BonusRoll then
		luck *= RNG.BONUS_ROLL_MULTIPLIER
	end
	local single = inputs.SingleRollMultiplier
	if single and isFinite(single) and single > 0 then
		luck *= single
	end
	if not isFinite(luck) then
		return 1
	end
	return math.clamp(luck, 1, RNG.MAX_LUCK)
end

function RNG.effectiveRarity(item: Brainrot, luck: number, biome: BiomeName?): number
	local boost = luck
	if biome and item.NativeBiome == biome then
		boost *= BrainrotData.Biomes[biome].NativeMultiplier
	end
	return math.max(MIN_EFFECTIVE_RARITY, item.Rarity / boost)
end

-- Weights aligned with the rarest-first pool, plus their total.
function RNG.buildWeights(luck: number, biome: BiomeName?): ({ number }, number)
	local weights = table.create(#POOL, 0)
	local total = 0
	for i, item in POOL do
		local weight = 1 / RNG.effectiveRarity(item, luck, biome)
		weights[i] = weight
		total += weight
	end
	return weights, total
end

--[[
	Rolls one Brainrot.
	nextNumber must return a uniform float in [0, 1): on the server pass
	function() return rng:NextNumber() end with rng = Random.new(), which is
	the floating-point equivalent of math.random() with its own seeded state.
]]
function RNG.roll(luck: number, biome: BiomeName?, nextNumber: () -> number): Brainrot
	local weights, total = RNG.buildWeights(luck, biome)
	local target = nextNumber() * total
	local cumulative = 0
	for i, weight in weights do
		cumulative += weight
		if target < cumulative then
			return POOL[i]
		end
	end
	-- Only reachable through float rounding at the very top of the range.
	return POOL[#POOL]
end

-- True probability (0..1) of rolling this item with the given luck and biome.
function RNG.chanceOf(item: Brainrot, luck: number, biome: BiomeName?): number
	local _, total = RNG.buildWeights(luck, biome)
	return (1 / RNG.effectiveRarity(item, luck, biome)) / total
end

return RNG
