--!strict
--[[
	BrainrotData
	The full Brainrot roster, rarity tiers, biomes and display helpers.

	Shared by the server (rolling) and the client (UI / VFX). Nothing in here is
	secret: odds are public in an RNG game, and all rolling happens on the server.

	Rarity is "1 in Rarity". Values are stored as Luau numbers (IEEE-754 doubles),
	which represent every integer exactly up to 2^53 (~9.007e15), so even
	999,999,999,999 is exact. Never pass these to math.random(1, n): that path
	is limited to 32-bit integers. See RNG.luau for the float-based roll.
]]

export type TierName = "Common" | "Uncommon" | "Epic" | "Legendary" | "Mythic" | "Transcendent"
export type BiomeName = "Normal" | "OhioFog" | "SigmaEclipse" | "GrimaceStorm" | "Glitch" | "Rave"
export type CutsceneKind = "None" | "Star4" | "Star8" | "Global"

export type Brainrot = {
	Id: string, -- stable key used in saves and remotes
	Name: string,
	Rarity: number, -- 1 in Rarity
	StarColor: Color3,
	NativeBiome: BiomeName?,
	Tier: TierName,
	Cutscene: CutsceneKind,
	Index: number, -- position in the roster, sorted by rarity ascending
}

export type TierInfo = {
	Name: TierName,
	Min: number, -- inclusive lower bound of Rarity
	Order: number,
	Color: Color3, -- UI accent colour for the tier label
	GradientTo: Color3, -- second stop for tier-label gradients
}

export type BiomeInfo = {
	Name: BiomeName,
	DisplayName: string,
	NativeMultiplier: number, -- native Brainrots become this many times easier
	ChooseWeight: number, -- relative chance of being picked at a biome shift
	Tint: Color3, -- used by the client for UI accents / lighting tint
}

local BrainrotData = {}

---------------------------------------------------------------------------
-- Tiers
---------------------------------------------------------------------------

BrainrotData.Tiers = {
	{ Name = "Common", Min = 1, Order = 1, Color = Color3.fromHex("C9D1D9"), GradientTo = Color3.fromHex("8B949E") },
	{ Name = "Uncommon", Min = 100, Order = 2, Color = Color3.fromHex("56F28A"), GradientTo = Color3.fromHex("1DB954") },
	{ Name = "Epic", Min = 1_000, Order = 3, Color = Color3.fromHex("B46BFF"), GradientTo = Color3.fromHex("6A2CFF") },
	{ Name = "Legendary", Min = 10_000, Order = 4, Color = Color3.fromHex("FFC83D"), GradientTo = Color3.fromHex("FF7A00") },
	{ Name = "Mythic", Min = 100_000, Order = 5, Color = Color3.fromHex("FF3D7F"), GradientTo = Color3.fromHex("C800FF") },
	{ Name = "Transcendent", Min = 10_000_000, Order = 6, Color = Color3.fromHex("FFFFFF"), GradientTo = Color3.fromHex("00F0FF") },
} :: { TierInfo }

BrainrotData.TierByName = {} :: { [TierName]: TierInfo }
for _, tier in BrainrotData.Tiers do
	BrainrotData.TierByName[tier.Name] = tier
end

function BrainrotData.tierFor(rarity: number): TierInfo
	local result = BrainrotData.Tiers[1]
	for _, tier in BrainrotData.Tiers do
		if rarity >= tier.Min then
			result = tier
		end
	end
	return result
end

-- Which reveal plays for a given rarity (design doc section 2).
function BrainrotData.cutsceneFor(rarity: number): CutsceneKind
	if rarity >= 10_000_000 then
		return "Global"
	elseif rarity >= 100_000 then
		return "Star8"
	elseif rarity >= 1_000 then
		return "Star4"
	end
	return "None"
end

---------------------------------------------------------------------------
-- Biomes
---------------------------------------------------------------------------

local BIOMES: { [BiomeName]: BiomeInfo } = {
	Normal = { Name = "Normal", DisplayName = "Normal", NativeMultiplier = 1, ChooseWeight = 40, Tint = Color3.fromHex("FFFFFF") },
	OhioFog = { Name = "OhioFog", DisplayName = "Ohio Fog", NativeMultiplier = 5, ChooseWeight = 14, Tint = Color3.fromHex("9DB58A") },
	SigmaEclipse = { Name = "SigmaEclipse", DisplayName = "Sigma Eclipse", NativeMultiplier = 8, ChooseWeight = 10, Tint = Color3.fromHex("FFD36B") },
	GrimaceStorm = { Name = "GrimaceStorm", DisplayName = "Grimace Storm", NativeMultiplier = 6, ChooseWeight = 12, Tint = Color3.fromHex("8A3FFC") },
	Glitch = { Name = "Glitch", DisplayName = "brainrot.exe Glitch", NativeMultiplier = 10, ChooseWeight = 8, Tint = Color3.fromHex("00FFB2") },
	Rave = { Name = "Rave", DisplayName = "Brainrot Rave", NativeMultiplier = 7, ChooseWeight = 16, Tint = Color3.fromHex("FF2BD6") },
}
BrainrotData.Biomes = BIOMES

local BIOME_ORDER: { BiomeName } = { "Normal", "OhioFog", "SigmaEclipse", "GrimaceStorm", "Glitch", "Rave" }
BrainrotData.BiomeOrder = BIOME_ORDER

---------------------------------------------------------------------------
-- Optional custom animations per tier, applied on equip by the client.
-- Fill in your own published animation ids ("rbxassetid://123..."). Empty
-- strings keep the default Roblox animation.
---------------------------------------------------------------------------

BrainrotData.TierAnimations = {
	Common = { Idle = "", Walk = "" },
	Uncommon = { Idle = "", Walk = "" },
	Epic = { Idle = "", Walk = "" },
	Legendary = { Idle = "", Walk = "" },
	Mythic = { Idle = "", Walk = "" },
	Transcendent = { Idle = "", Walk = "" },
} :: { [TierName]: { Idle: string, Walk: string } }

---------------------------------------------------------------------------
-- Roster
---------------------------------------------------------------------------

BrainrotData.List = {} :: { Brainrot }
BrainrotData.ById = {} :: { [string]: Brainrot }
BrainrotData.ByTier = {} :: { [TierName]: { Brainrot } }

local function slug(name: string): string
	local s = string.lower(name)
	s = (string.gsub(s, "[^%w]+", "_"))
	s = (string.gsub(s, "^_+", ""))
	s = (string.gsub(s, "_+$", ""))
	return s
end

local function add(rarity: number, name: string, hex: string, biome: BiomeName?)
	local id = slug(name)
	assert(BrainrotData.ById[id] == nil, "Duplicate Brainrot id: " .. id)
	local entry: Brainrot = {
		Id = id,
		Name = name,
		Rarity = rarity,
		StarColor = Color3.fromHex(hex),
		NativeBiome = biome,
		Tier = BrainrotData.tierFor(rarity).Name,
		Cutscene = BrainrotData.cutsceneFor(rarity),
		Index = 0,
	}
	table.insert(BrainrotData.List, entry)
	BrainrotData.ById[id] = entry
end

-- Common (1 in 2 to 1 in 99)
add(2, "Skibidi", "9BE7FF")
add(3, "Rizz", "FF7AD9")
add(4, "Bro", "8FA3B8")
add(5, "NPC", "B0B0B0")
add(6, "Sus", "FF4D4D")
add(7, "Bet", "7CFF8A")
add(8, "Cap", "4DA6FF")
add(9, "Fr", "FFD166")
add(10, "Sigma", "C0C8D8")
add(11, "Ong", "FF9F43")
add(12, "Bruh", "A47148")
add(13, "Unlucky Bro", "6B7A8F")
add(14, "Blud", "E0E0FF")
add(15, "Yeet", "00E5FF")
add(17, "Jit", "B8FF5C")
add(18, "Ohio Citizen", "8AA67A")
add(20, "Mewing", "F5D0A9")
add(21, "What's 9+10", "FFB347")
add(24, "Kobe", "FDB927")
add(25, "Yap", "FF85A1")
add(27, "Goofy Ahh", "FFE14D")
add(30, "Noob", "F5CD30")
add(33, "Zesty", "CCFF00")
add(35, "Cheugy", "E6B8A2")
add(37, "Sus Impostor", "C51111")
add(40, "Simp", "FF9ECF")
add(42, "Meaning of Brainrot", "6A5ACD")
add(45, "Delulu", "D9A6FF")
add(50, "Slay", "FF2E93")
add(55, "Side Eye", "9A8C98")
add(60, "L Ratio", "FF3B30")
add(64, "Stack of Rizz", "FF5EBC")
add(67, "Six Seven", "39FF14", "Rave")
add(69, "Nice", "FF69B4")
add(75, "W Mans", "34C759")
add(82, "Tweaking", "FF6F00")
add(90, "Touch Grass", "4CAF50")
add(96, "eciN", "B469FF")

-- Uncommon (1 in 100 to 1 in 999)
add(100, "Alpha Wolf", "7A8BA6")
add(111, "Angel Number Rizz", "FFF4C2")
add(125, "Beta", "A0A0A0")
add(137, "Crashing Out", "FF3D00")
add(150, "Chad", "FFC857")
add(169, "Double Nice", "FF4FA3")
add(175, "Drip", "3DDCFF")
add(180, "180 No-Scope", "FF8C00")
add(200, "Mogging", "8E44AD")
add(212, "Boiling Point Yap", "FF5722")
add(225, "Lookmaxxing", "E8C39E")
add(247, "Chronically Online", "00B894")
add(250, "Fanum Tax", "F39C12")
add(275, "Glazing", "FFDFA0")
add(300, "Cooked", "D35400")
add(314, "Pi-rot", "2ECC71")
add(333, "Let Him Cook", "FF7043")
add(350, "Gyatt", "FF4081")
add(360, "360 Quickscope", "00E676")
add(400, "Skibidi Toilet", "E0F7FA")
add(404, "Braincells Not Found", "00FF9C", "Glitch")
add(420, "MLG Pro", "76FF03")
add(444, "Quadruple Yap", "F06292")
add(450, "Doge", "E1B054")
add(489, "Random NPC #489", "90A4AE")
add(500, "Gigachad", "DCDCDC")
add(512, "Byte of Brainrot", "00FFCC")
add(550, "Rizzler", "FF1493")
add(600, "Backrooms Wanderer", "D8C96B")
add(616, "Earth-616 Ohio", "7F9C6E", "OhioFog")
add(650, "Smurf Cat", "5DADE2")
add(666, "Cursed Skibidi", "8B0000")
add(700, "Grimace", "7B2CBF")
add(727, "When You See It", "FF00FF")
add(750, "Kai Cenat", "FF4757")
add(777, "Jackpot Rizz", "FFD700")
add(800, "IShowSpeed", "FF1E1E")
add(808, "Bass Boosted Vine Boom", "3F00FF")
add(850, "CaseOh", "A0522D")
add(900, "Duke Dennis", "2F80ED")
add(911, "Rizz Emergency", "FF2D2D")
add(950, "Baby Gronk", "1E90FF")
add(987, "Countdown to Madness", "C0392B")
add(999, "Livvy Dunne", "9B59B6")

-- Epic (1 in 1,000 to 1 in 9,876)
add(1_000, "Grimace Shake", "9D4EDD", "GrimaceStorm")
add(1_111, "Make a Wish Sigma", "FFF1A8", "SigmaEclipse")
add(1_250, "Bombardino Crocodilo", "5A8F29")
add(1_337, "L33T H4X0R", "00FF41", "Glitch")
add(1_420, "Blazing Skibidi", "FF6A00")
add(1_500, "Tralalero Tralala", "1CA3EC")
add(1_618, "Golden Ratio Jawline", "D4AF37")
add(1_750, "Tung Tung Tung Sahur", "A0703C")
add(1_984, "Literally 1984", "B22222")
add(2_000, "Brr Brr Patapim", "6B8E23")
add(2_016, "Dabbing Harambe", "5D4037")
add(2_077, "Cyberpunk Ohio", "FCEE0A", "OhioFog")
add(2_250, "Cappuccino Assassino", "6F4E37")
add(2_345, "Counting to Ten", "4FC3F7")
add(2_500, "Lirili Larila", "9CCC65")
add(2_718, "Euler's Brainrot", "26C6DA")
add(3_000, "Chimpanzini Bananini", "FFE135")
add(3_141, "Pi Unleashed", "00C853")
add(3_500, "Ballerina Cappuccina", "F8BBD0")
add(3_650, "10-Year Mewing Streak", "FFCCBC")
add(4_000, "Skibidi Overdrive", "00B0FF")
add(4_206, "Oddly Specific Frog", "43A047")
add(4_500, "John Pork", "FFB6C1")
add(4_762, "Unnamed Sewer Rat", "757575")
add(5_000, "Quandale Dingle", "FF9800")
add(5_280, "Mile-Long Yap Session", "EC407A")
add(5_500, "Freddy Fazbear", "8D6E63")
add(6_000, "Chill Guy", "C8A27A")
add(6_174, "Kaprekar's Constant", "7E57C2")
add(6_500, "Low Taper Fade", "424242")
add(6_969, "Giga-Nice", "FF33CC")
add(7_000, "English or Spanish", "E53935")
add(7_412, "Glitched Toilet Seat", "00FFD5", "Glitch")
add(7_500, "TikTok Rizz Party", "FE2C55")
add(8_000, "Aura Farmer", "FFF59D")
add(8_008, "Calculator Classic", "B0BEC5")
add(8_500, "Negative Aura", "1A1A2E")
add(8_675, "Jenny's Rizz", "F48FB1")
add(9_000, "Locked In", "00E5FF")
add(9_001, "IT'S OVER 9000", "FFEB3B")
add(9_500, "Unspoken Rizz", "E1BEE7")
add(9_876, "Reverse Singularity", "311B92")

-- Legendary (1 in 10,000 to 1 in 99,999)
add(10_000, "Sigma Unleashed", "FFE082", "SigmaEclipse")
add(11_111, "Pentagram of Skibidi", "D50000")
add(12_500, "King of Ohio", "9CCC65", "OhioFog")
add(13_337, "Supreme L33T Meme Lord", "00FF66")
add(15_000, "G-Man Toilet", "CFD8DC")
add(16_384, "16-Bit Brainrot", "18FFFF", "Glitch")
add(17_500, "Titan Cameraman", "546E7A")
add(20_000, "Titan Speakerman", "37474F")
add(21_420, "Snoop Dogg Smoke Aura", "8BC34A")
add(25_000, "Titan TV Man", "7C4DFF")
add(27_891, "Deep-Fried Meme", "FF6D00", "Rave")
add(30_000, "Mewing Streak Day 1000", "FFAB91")
add(32_768, "Integer Overflow", "FF1744", "Glitch")
add(35_000, "Shrek Swamp Lord", "689F38")
add(40_000, "Rickroll", "F4511E")
add(42_069, "The Sacred Meme Number", "FF00AA")
add(45_000, "Ultra Instinct Shaggy", "B3E5FC")
add(50_000, "CaseOh Planetary Mass", "FF7043")
add(53_180, "Upside-Down Calculator", "90CAF9")
add(60_000, "Fanum Ultimate Taxer", "FFA000")
add(64_000, "Nintendo 64 Shrek", "2E7D32")
add(69_420, "Nice Blaze It Ascended", "76FF03")
add(70_000, "Backrooms Entity 0", "C9B458")
add(75_000, "Glitch brainrot.exe", "00FFAA", "Glitch")
add(77_777, "Casino of Doom", "FFC400", "Rave")
add(85_000, "Rave Skibidi", "E040FB", "Rave")
add(88_888, "Infinite Eightfold Rizz", "FF4081")
add(90_000, "Megamind No Bitches", "3D5AFE")
add(94_321, "Unstable Ohio Reactor", "64DD17")
add(99_420, "Just Shy of 100k", "FFD54F")

-- Mythic (1 in 100,000 to 1 in 9,999,999)
add(100_000, "Ohio Final Boss", "4E7D3A", "OhioFog")
add(123_456, "Sequential Perfection", "40C4FF")
add(150_000, "Grimace Void Consumption", "6A0DAD", "GrimaceStorm")
add(200_000, "Chronos of the Brainrot", "FFD180")
add(222_222, "Twins of the Backrooms", "E6D690")
add(250_000, "Skibidi Astro Emperor", "536DFE")
add(314_159, "Pi Celestial Circle", "1DE9B6")
add(333_333, "Italian Brainrot Pantheon", "009246")
add(400_000, "Turboflexing Gigachad", "ECEFF1")
add(420_690, "Meme Lord Overdrive", "76FF03")
add(500_000, "Eternal Yap", "FF80AB")
add(555_555, "Five-Star Wanted Level in Ohio", "FFC107")
add(666_666, "Cursed Ohio Anomaly", "B71C1C", "OhioFog")
add(696_969, "Triple Nice Reality Bender", "FF00CC")
add(750_000, "Symphony of the Rizzler", "F50057")
add(777_777, "Slot Machine God", "FFD600")
add(888_888, "Infinite Aura", "84FFFF")
add(999_999, "One Off From a Million", "FFAB00")
add(1_337_420, "Matrix Code Rizz.dll", "00FF41", "Glitch")
add(2_147_483, "Half-Bit Limit", "2979FF")
add(3_333_333, "Trinity of Brainrot", "EA80FC")
add(4_206_969, "Hyper-Specific Cosmic Joke", "7C4DFF")
add(6_666_666, "Demon Core of Grimace", "AA00FF", "GrimaceStorm")
add(7_777_777, "Lucky Seven Overlord", "FFEA00")
add(8_675_309, "Lost Number of the Void", "0D0D2B")
add(9_876_543, "Final Countdown", "FF3D00")

-- Transcendent (1 in 10,000,000 to 1 in 999,999,999,999)
add(10_000_000, "Brainrot Singularity", "00FFE0", "Glitch")
add(12_345_678, "Stairway to Brainrot Heaven", "FFF8E1")
add(25_000_000, "Celestial Mewing Monarch", "B388FF")
add(42_069_420, "Forbidden Meme Singularity", "FF0080")
add(50_000_000, "Sovereign of the Backrooms", "F2E394")
add(69_420_666, "Cursed Nice Apocalypse", "FF1744")
add(100_000_000, "Omniversal Ohio Overlord", "A5D6A7", "OhioFog")
add(123_456_789, "The Grand Sequence", "80D8FF")
add(314_159_265, "Pi Architect of the Universe", "1DE9B6")
add(420_691_337, "True Gamer God", "00E676", "Glitch")
add(777_777_777, "Jackpot of the Multiverse", "FFD700")
add(1_000_000_000, "THE ULTIMATE BRAINROT OMEGA", "FF00FF", "Rave")
add(2_147_483_647, "32-BIT INTEGER LIMIT SYSTEM CRASH", "FF0033", "Glitch")
add(4_206_969_420, "THE FORBIDDEN EQUATION", "6200EA")
add(9_999_999_999, "TEN BILLION YEARS OF MEWING", "FFE57F", "SigmaEclipse")
add(69_420_000_000, "GALACTIC MEME OVERLORD", "D500F9", "Rave")
add(999_999_999_999, "ERROR 0xDEADBEEF CREATOR OF REALITY", "FFFFFF", "Glitch")

table.sort(BrainrotData.List, function(a, b)
	return a.Rarity < b.Rarity
end)

for index, entry in BrainrotData.List do
	entry.Index = index
	local bucket = BrainrotData.ByTier[entry.Tier]
	if not bucket then
		bucket = {}
		BrainrotData.ByTier[entry.Tier] = bucket
	end
	table.insert(bucket, entry)
end

BrainrotData.Count = #BrainrotData.List

---------------------------------------------------------------------------
-- Formatting helpers
---------------------------------------------------------------------------

-- 999999999999 -> "999,999,999,999". Uses %.0f, never %d, so it is safe past 2^31.
function BrainrotData.commas(n: number): string
	local s = string.format("%.0f", math.floor(n + 0.5))
	local sign = ""
	if string.sub(s, 1, 1) == "-" then
		sign = "-"
		s = string.sub(s, 2)
	end
	local out = s
	while true do
		local replaced, count = string.gsub(out, "^(%d+)(%d%d%d)", "%1,%2")
		out = replaced
		if count == 0 then
			break
		end
	end
	return sign .. out
end

local SUFFIXES = { "", "K", "M", "B", "T", "Qd" }

-- 4206969420 -> "4.21B"
function BrainrotData.short(n: number): string
	local i = 1
	local v = n
	while math.abs(v) >= 1000 and i < #SUFFIXES do
		v /= 1000
		i += 1
	end
	if i == 1 then
		return BrainrotData.commas(v)
	end
	local text = if v >= 100 then string.format("%.0f", v) elseif v >= 10 then string.format("%.1f", v) else string.format("%.2f", v)
	if text == "1000" and i < #SUFFIXES then
		-- 999,999,999,999 rounds up: show "1T", not "1000B".
		text = "1"
		i += 1
	end
	if string.find(text, ".", 1, true) then
		-- trim trailing zeros only after a decimal point: "4.20" -> "4.2", "3.00" -> "3"
		text = (string.gsub(text, "0+$", ""))
		text = (string.gsub(text, "%.$", ""))
	end
	return text .. SUFFIXES[i]
end

function BrainrotData.formatOdds(rarity: number): string
	return "1 in " .. BrainrotData.commas(rarity)
end

return BrainrotData
