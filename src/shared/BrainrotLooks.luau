--!strict
--[[
	BrainrotLooks
	Picks each Brainrot's 3D design from its name: which creature it is (the
	shark in sneakers, the log with a bat, the toilet head, the calculator...),
	what it wears, and any number it shows. The client builds the model from
	this (src/client/BrainrotFigure.luau). Pure data, tested in
	tests/specs/BrainrotLooks.spec.luau.

	Rules are checked in order, first match wins, against the lower-case name.
	Famous people become a "Noggin": a big-headed meme guy whose outfit, skin
	and accessories vary. Names that match nothing become a "Hybrid": an
	absurd meme creature with an animal head, a fruit or object body and
	sneakers (or wheels, or a jet), picked from the name so it never changes.
]]

local BrainrotData = require(script.Parent.BrainrotData)
local FigureStyle = require(script.Parent.FigureStyle)

type Brainrot = BrainrotData.Brainrot

export type Kind =
	"Noggin"
	| "Chad"
	| "Npc"
	| "Toilet"
	| "Shark"
	| "Log"
	| "CrocPlane"
	| "TreeMonkey"
	| "Cup"
	| "Ballerina"
	| "ElephantCactus"
	| "BananaMonkey"
	| "Blob"
	| "Ogre"
	| "Frog"
	| "Pig"
	| "Rat"
	| "Dog"
	| "Cat"
	| "Bear"
	| "Gorilla"
	| "Wolf"
	| "Screen"
	| "Calculator"
	| "SlotMachine"
	| "Eye"
	| "Flame"
	| "Orb"
	| "Number"
	| "Ghost"
	| "Hybrid"

export type Accessory = "Sunglasses" | "Crown" | "ChefHat" | "Headset" | "Horns" | "Chain" | "Cap" | "TopHat" | "Mic" | "Money"

export type Look = {
	Kind: Kind,
	Variant: string, -- kind-specific detail, e.g. Screen: "TV" | "Camera" | "Speaker" | "Computer"
	Primary: Color3, -- main colour (the Brainrot's star colour)
	Skin: Color3, -- for anything with a face
	Accessories: { Accessory },
	Label: string?, -- digits / symbols shown by Number, Screen, Calculator and SlotMachine
	Style: FigureStyle.Style, -- tier extras (wings, halo, glow, shell) and size
}

local BrainrotLooks = {}

BrainrotLooks.KINDS = {
	"Noggin", "Chad", "Npc", "Toilet", "Shark", "Log", "CrocPlane", "TreeMonkey", "Cup", "Ballerina",
	"ElephantCactus", "BananaMonkey", "Blob", "Ogre", "Frog", "Pig", "Rat", "Dog", "Cat", "Bear",
	"Gorilla", "Wolf", "Screen", "Calculator", "SlotMachine", "Eye", "Flame", "Orb", "Number", "Ghost",
	"Hybrid",
} :: { Kind }

-- Parts a Hybrid is put together from. Its Variant is "Head/Body/Legs".
BrainrotLooks.HYBRID_HEADS = { "Cat", "Dog", "Frog", "Duck", "Monkey", "Shark", "Croc", "Hippo" }
BrainrotLooks.HYBRID_BODIES = { "Watermelon", "Pineapple", "Strawberry", "Avocado", "Burger", "Can", "Teapot", "Rocket" }
BrainrotLooks.HYBRID_LEGS = { "Sneakers", "Tripod", "Sandals", "Wheels", "Hover" }

BrainrotLooks.MAX_ACCESSORIES = 3

-- Characters a label may use (BrainrotFigure draws them as glowing segments).
BrainrotLooks.LABEL_CHARS = "0123456789E-=+.π?"

-- { patterns, kind, variant? }. Patterns are Lua patterns on the lower-case name.
type Rule = { Patterns: { string }, Kind: Kind, Variant: string? }

local KIND_RULES: { Rule } = {
	-- The Italian brainrot crew
	{ Patterns = { "tralalero", "pantheon" }, Kind = "Shark" },
	{ Patterns = { "tung tung", "sahur" }, Kind = "Log" },
	{ Patterns = { "bombardino", "crocodilo" }, Kind = "CrocPlane" },
	{ Patterns = { "patapim" }, Kind = "TreeMonkey" },
	{ Patterns = { "ballerina" }, Kind = "Ballerina" },
	{ Patterns = { "cappuccino" }, Kind = "Cup" },
	{ Patterns = { "lirili" }, Kind = "ElephantCactus" },
	{ Patterns = { "chimpanzini", "banan" }, Kind = "BananaMonkey" },
	-- Animals and characters
	{ Patterns = { "toilet", "skibidi" }, Kind = "Toilet" },
	{ Patterns = { "grimace" }, Kind = "Blob" },
	{ Patterns = { "shrek", "swamp" }, Kind = "Ogre" },
	{ Patterns = { "frog" }, Kind = "Frog" },
	{ Patterns = { "pork" }, Kind = "Pig" },
	{ Patterns = { "%f[%a]rat%f[%A]" }, Kind = "Rat" },
	{ Patterns = { "doge" }, Kind = "Dog" },
	{ Patterns = { "%f[%a]cat%f[%A]" }, Kind = "Cat" },
	{ Patterns = { "fazbear", "freddy" }, Kind = "Bear" },
	{ Patterns = { "harambe" }, Kind = "Gorilla" },
	{ Patterns = { "wolf" }, Kind = "Wolf" },
	-- Gadgets
	{ Patterns = { "cameraman" }, Kind = "Screen", Variant = "Camera" },
	{ Patterns = { "speakerman", "bass boosted", "vine boom" }, Kind = "Screen", Variant = "Speaker" },
	{ Patterns = { "tv man" }, Kind = "Screen", Variant = "TV" },
	{ Patterns = { "calculator" }, Kind = "Calculator" },
	{ Patterns = { "slot machine", "casino", "jackpot", "lucky seven" }, Kind = "SlotMachine" },
	{
		Patterns = { "l33t", "h4x0r", "matrix", "%.exe", "%.dll", "glitch", "error", "integer", "overflow", "%-bit", "byte", "crash", "not found" },
		Kind = "Screen",
		Variant = "Computer",
	},
	-- Things
	{ Patterns = { "side eye", "see it" }, Kind = "Eye" },
	{ Patterns = { "blaz", "crashing out", "boiling", "deep%-fried", "cook" }, Kind = "Flame" },
	{ Patterns = { "backrooms", "entity", "anomaly", "wanderer" }, Kind = "Ghost" },
	{
		Patterns = {
			"singularity", "celestial", "galactic", "cosmic", "astro", "universe", "verse", "void",
			"reality", "planetary", "chronos", "heaven", "infinite", "reactor", "trinity", "omega",
		},
		Kind = "Orb",
	},
	-- Big-headed meme guys, before the number rule so "Mewing Streak Day 1000" stays a guy
	{
		Patterns = { "chad", "jawline", "mogging", "lookmaxx", "sigma", "mewing", "turboflex", "alpha", "aura farmer" },
		Kind = "Chad",
	},
	{ Patterns = { "npc", "beta", "noob", "unlucky" }, Kind = "Npc" },
	-- Famous people stay people
	{
		Patterns = {
			"kai cenat", "ishowspeed", "caseoh", "duke dennis", "baby gronk", "livvy", "kobe", "snoop",
			"quandale", "shaggy", "megamind", "rizzler", "rickroll", "chill guy", "low taper", "jenny",
		},
		Kind = "Noggin",
	},
	-- Numbers
	{
		Patterns = {
			"%d", "%f[%a]pi%f[%A]", "nice", "eci", "counting", "countdown", "sequen", "equation",
			"constant", "euler", "meme number", "angel number", "six seven", "pi%-rot",
		},
		Kind = "Number",
	},
}

-- What a Number (or gadget screen) shows. Matched in order on the lower-case name.
local LABEL_RULES: { { Pattern: string, Label: string } } = {
	{ Pattern = "six seven", Label = "67" },
	{ Pattern = "9%+10", Label = "21" },
	{ Pattern = "eci", Label = "96" },
	{ Pattern = "nice", Label = "69" },
	{ Pattern = "meme number", Label = "69" },
	{ Pattern = "angel number", Label = "777" },
	{ Pattern = "9000", Label = "9001" },
	{ Pattern = "100k", Label = "99999" },
	{ Pattern = "million", Label = "999999" },
	{ Pattern = "countdown", Label = "3-2-1" },
	{ Pattern = "counting", Label = "10" },
	{ Pattern = "euler", Label = "E" },
	{ Pattern = "kaprekar", Label = "6174" },
	{ Pattern = "equation", Label = "1+1=3" },
	{ Pattern = "grand sequence", Label = "123" },
	{ Pattern = "sequential", Label = "12345" },
	{ Pattern = "%f[%a]pi", Label = "π" },
	{ Pattern = "calculator", Label = "07734" },
	{ Pattern = "slot", Label = "777" },
	{ Pattern = "casino", Label = "777" },
	{ Pattern = "jackpot", Label = "777" },
	{ Pattern = "lucky seven", Label = "777" },
	{ Pattern = "deadbeef", Label = "0" },
	{ Pattern = "32%-bit", Label = "-2147" },
	{ Pattern = "overflow", Label = "-1" },
	{ Pattern = "half%-bit", Label = "8" },
	{ Pattern = "16%-bit", Label = "16" },
	{ Pattern = "not found", Label = "404" },
}

-- Accessory picks, in priority order (an item keeps at most MAX_ACCESSORIES).
local ACCESSORY_RULES: { { Accessory: Accessory, Patterns: { string } } } = {
	{ Accessory = "Crown", Patterns = { "king", "lord", "emperor", "monarch", "sovereign", "overlord", "god", "boss", "pantheon", "architect" } },
	{ Accessory = "Horns", Patterns = { "cursed", "demon", "pentagram", "forbidden", "doom", "apocalypse", "madness" } },
	{ Accessory = "ChefHat", Patterns = { "cook", "fanum" } },
	{ Accessory = "Headset", Patterns = { "online", "kai cenat", "speed", "gamer", "mlg", "scope", "tiktok", "caseoh", "locked in", "l33t" } },
	{ Accessory = "Sunglasses", Patterns = { "chill", "drip", "sigma", "slay", "zesty", "snoop", "gronk", "duke", "dunne", "cool", "low taper" } },
	{ Accessory = "TopHat", Patterns = { "freddy", "symphony", "jenny", "dingle", "rickroll" } },
	{ Accessory = "Mic", Patterns = { "yap", "symphony", "rickroll", "english or spanish" } },
	{ Accessory = "Chain", Patterns = { "rizz", "drip", "snoop", "duke", "w mans", "glazing", "gronk" } },
	{ Accessory = "Money", Patterns = { "jackpot", "casino", "slot", "lucky", "tax", "million", "wish" } },
	{ Accessory = "Cap", Patterns = { "^bro$", "^bet$", "^cap$", "^fr$", "^ong$", "^blud$", "^jit$", "^yeet$", "touch grass", "baby gronk", "^bruh$" } },
}

local SKIN_TONES = {
	Color3.fromRGB(255, 219, 172),
	Color3.fromRGB(241, 194, 125),
	Color3.fromRGB(224, 172, 105),
	Color3.fromRGB(198, 134, 66),
	Color3.fromRGB(141, 85, 36),
	Color3.fromRGB(102, 62, 32),
}

local function matchesAny(name: string, patterns: { string }): boolean
	for _, pattern in patterns do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end

function BrainrotLooks.kindFor(name: string): (Kind, string)
	local lower = string.lower(name)
	for _, rule in KIND_RULES do
		if matchesAny(lower, rule.Patterns) then
			return rule.Kind, rule.Variant or ""
		end
	end
	return "Hybrid", ""
end

-- Hybrids take turns through the parts in roster order, so every head and
-- body is used about equally and Brainrots next to each other never match.
local hybridIndex: { [string]: number }? = nil

function BrainrotLooks.hybridVariant(id: string): string
	local index: { [string]: number } = hybridIndex or {}
	if not hybridIndex then
		local count = 0
		for _, other in BrainrotData.List do
			local kind = BrainrotLooks.kindFor(other.Name)
			if kind == "Hybrid" then
				index[other.Id] = count
				count += 1
			end
		end
		hybridIndex = index
	end
	local i = index[id] or (FigureStyle.hash(id) % 997)
	local heads, bodies, legs = BrainrotLooks.HYBRID_HEADS, BrainrotLooks.HYBRID_BODIES, BrainrotLooks.HYBRID_LEGS
	local round = i // #heads
	return table.concat({
		heads[(i % #heads) + 1],
		bodies[((3 * i + round) % #bodies) + 1],
		legs[((2 * i + round) % #legs) + 1],
	}, "/")
end

-- The parts of a Hybrid, from its Variant ("Cat/Watermelon/Sneakers").
function BrainrotLooks.hybridParts(variant: string): (string, string, string)
	local head, body, legs = string.match(variant, "^(%a+)/(%a+)/(%a+)$")
	return head or "Cat", body or "Watermelon", legs or "Sneakers"
end

function BrainrotLooks.labelFor(name: string): string?
	local lower = string.lower(name)
	for _, rule in LABEL_RULES do
		if string.find(lower, rule.Pattern) then
			return rule.Label
		end
	end
	-- Otherwise the first run of digits in the name ("180 No-Scope" -> "180").
	local digits = string.match(lower, "%d+")
	if digits then
		return string.sub(digits, 1, 6)
	end
	return nil
end

function BrainrotLooks.accessoriesFor(name: string): { Accessory }
	local lower = string.lower(name)
	local picked: { Accessory } = {}
	for _, rule in ACCESSORY_RULES do
		if #picked >= BrainrotLooks.MAX_ACCESSORIES then
			break
		end
		if matchesAny(lower, rule.Patterns) and not table.find(picked, rule.Accessory) then
			table.insert(picked, rule.Accessory)
		end
	end
	return picked
end

function BrainrotLooks.forItem(item: Brainrot): Look
	local kind, variant = BrainrotLooks.kindFor(item.Name)
	local h = FigureStyle.hash(item.Id)
	local label: string? = nil
	if kind == "Number" or kind == "Screen" or kind == "Calculator" or kind == "SlotMachine" then
		label = BrainrotLooks.labelFor(item.Name)
		if not label and kind == "Number" then
			label = "?"
		end
		if not label and kind == "Screen" and variant == "Computer" then
			label = "404"
		end
	end
	if kind == "Hybrid" then
		variant = BrainrotLooks.hybridVariant(item.Id)
	end
	local accessories = BrainrotLooks.accessoriesFor(item.Name)
	-- The crown is a tier accessory too; don't stack it under a halo.
	local style = FigureStyle.forItem(item)
	if style.Crown and not table.find(accessories, "Crown") and #accessories < BrainrotLooks.MAX_ACCESSORIES then
		table.insert(accessories, "Crown")
	end
	local look: any = {
		Kind = kind,
		Variant = variant,
		Primary = item.StarColor,
		Skin = SKIN_TONES[(h % #SKIN_TONES) + 1],
		Accessories = accessories,
		Label = label,
		Style = style,
	}
	return look
end

return BrainrotLooks
