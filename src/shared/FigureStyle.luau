--!strict
--[[
	FigureStyle
	Decides what each Brainrot's 3D figure looks like: body shape, eyes,
	mouth, limbs and tier accessories. Pure data, so it is the same on every
	client and testable outside Roblox. The client builds the parts from it
	(src/client/BrainrotFigure.luau).

	Shape details come from a hash of the Id, so each Brainrot always looks
	the same, and neighbours in the roster still look different. Accessories
	come from the tier, so rarer Brainrots look rarer:
	  Epic          antennae
	  Legendary     crown, glow
	  Mythic        crown, glow, wings
	  Transcendent  halo, wings, glow, shimmering shell
]]

local BrainrotData = require(script.Parent.BrainrotData)

type Brainrot = BrainrotData.Brainrot

export type BodyShape = "Ball" | "Block" | "Pillar"
export type MouthShape = "Smile" | "Grin" | "Shock"

export type Style = {
	Body: BodyShape,
	Size: number, -- figure height in studs (see FigureStyle.sizeFor)
	Color: Color3,
	Accent: Color3, -- limbs, wings
	Eyes: number, -- 1, 2 or 3
	Mouth: MouthShape,
	Legs: boolean,
	Arms: boolean,
	Antennae: boolean,
	Crown: boolean,
	Wings: boolean,
	Halo: boolean,
	Glow: boolean,
	Shell: boolean,
}

local FigureStyle = {}

local BODIES: { BodyShape } = { "Ball", "Block", "Pillar" }
local MOUTHS: { MouthShape } = { "Smile", "Grin", "Shock" }
FigureStyle.BODIES = BODIES
FigureStyle.MOUTHS = MOUTHS

-- Every Brainrot is about the same size, except the extremely rare ones
-- (1 in a million and rarer), which grow with their rarity: 1.5x at 1 in 1M,
-- 2.5x at 1 in 10M, up to 6x at 1 in a trillion.
FigureStyle.BASE_SIZE = 3.2
FigureStyle.GIANT_FROM = 1_000_000

function FigureStyle.scaleFor(rarity: number): number
	if rarity < FigureStyle.GIANT_FROM then
		return 1
	end
	local digits = math.log10(rarity)
	if digits < 7 then
		return 1.5 + (digits - 6)
	end
	return math.min(6, 2.5 + (digits - 7) * 0.7)
end

function FigureStyle.sizeFor(rarity: number): number
	return FigureStyle.BASE_SIZE * FigureStyle.scaleFor(rarity)
end

-- djb2, kept in 32 bits so it is identical everywhere.
function FigureStyle.hash(text: string): number
	local h = 5381
	for i = 1, #text do
		h = bit32.band(h * 33 + string.byte(text, i), 0xFFFFFFFF)
	end
	return h
end

-- A 1-based index into a list of `count` items, chosen by the hash.
local function pick(count: number, h: number, salt: number): number
	return (math.floor(h / salt) % count) + 1
end

local function darker(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

function FigureStyle.forItem(item: Brainrot): Style
	local h = FigureStyle.hash(item.Id)
	local tier = item.Tier
	local order = BrainrotData.tierFor(item.Rarity).Order
	local eyeRoll = math.floor(h / 7) % 10
	local bodyIndex = pick(#BODIES, h, 1)
	local body: BodyShape = if bodyIndex == 1 then "Ball" elseif bodyIndex == 2 then "Block" else "Pillar"
	local mouthIndex = pick(#MOUTHS, h, 11)
	local mouth: MouthShape = if mouthIndex == 1 then "Smile" elseif mouthIndex == 2 then "Grin" else "Shock"
	local size = FigureStyle.sizeFor(item.Rarity)
	local style: Style = {
		Body = body,
		Size = size,
		Color = item.StarColor,
		Accent = darker(item.StarColor, 0.35),
		-- Mostly two eyes; some cyclopes; Mythic and up can grow a third.
		Eyes = if eyeRoll == 0 then 1 elseif order >= 5 and eyeRoll >= 7 then 3 else 2,
		Mouth = mouth,
		Legs = math.floor(h / 13) % 3 ~= 0,
		Arms = math.floor(h / 17) % 2 == 0,
		Antennae = tier == "Epic",
		Crown = tier == "Legendary" or tier == "Mythic",
		Wings = order >= 5,
		Halo = tier == "Transcendent",
		Glow = order >= 4,
		Shell = tier == "Transcendent",
	}
	return style
end

return FigureStyle
