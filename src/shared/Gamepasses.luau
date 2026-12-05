--!strict
--[[
	Gamepasses
	The game pass catalog, in the spirit of Sol's RNG's store: VIP luck tiers,
	Quick Roll as a paid unlock, faster rolling, more storage and a cash boost.

	SETUP: create each pass on the Creator Dashboard (your experience ->
	Monetization -> Passes), then paste its id into `Id` below. A pass with
	Id = 0 shows as "coming soon" in the store and can never be owned in a
	live server. In Studio you can pretend to own passes with
	DevConfig.SimulateGamepasses.

	`Price` is only a fallback label; the store shows the live Robux price
	from Roblox once the pass exists.

	Ownership is decided ONLY on the server (GamepassService). The client
	never tells the server what it owns.
]]

export type PassKey = "VIP" | "VIPPlus" | "QuickRoll" | "SpeedRoll" | "StoragePlus" | "DoubleCash"

export type Pass = {
	Key: PassKey,
	Id: number,
	Name: string,
	Tagline: string,
	Perks: { string },
	Price: number,
	Color: Color3,
	Order: number,
}

local Gamepasses = {}

-- Perk tuning (used by RollService, Presentation and the store text).
Gamepasses.VIP_LUCK = 1.2 -- x1.2 luck
Gamepasses.VIP_PLUS_LUCK = 1.25 -- x1.25 luck, stacks with VIP (x1.5 total)
Gamepasses.SPEED_ROLL_SPIN = 0.55 -- spin takes 55% as long
Gamepasses.SPEED_ROLL_COOLDOWN = 0.75 -- roll cooldowns are 25% shorter
Gamepasses.STORAGE_PLUS_SLOTS = 50
Gamepasses.CASH_MULTIPLIER = 2

local LIST: { Pass } = {
	{
		Key = "VIP",
		Id = 2110765684,
		Name = "VIP",
		Tagline = "Roll luckier, forever.",
		Perks = { "x1.2 luck on every roll", "Green [VIP] chat tag", "VIP badge over your head" },
		Price = 199,
		Color = Color3.fromHex("43E97B"),
		Order = 1,
	},
	{
		Key = "VIPPlus",
		Id = 2108197746,
		Name = "VIP+",
		Tagline = "Stacks with VIP for x1.5 luck.",
		Perks = { "x1.25 luck on every roll", "Gold [VIP+] chat tag", "Gold badge over your head" },
		Price = 499,
		Color = Color3.fromHex("FFC83D"),
		Order = 2,
	},
	{
		Key = "QuickRoll",
		Id = 2111089707,
		Name = "Quick Roll",
		Tagline = "Skip the spin animation.",
		Perks = { "Unlocks the Quick Roll toggle", "Roll as fast as the cooldown allows", "Star cutscenes still play" },
		Price = 99,
		Color = Color3.fromHex("38B6FF"),
		Order = 3,
	},
	{
		Key = "SpeedRoll",
		Id = 2107280306,
		Name = "Speed Roll",
		Tagline = "Every roll, faster.",
		Perks = { "Spin animation 45% shorter", "Roll cooldown 25% shorter", "Works with Auto Roll" },
		Price = 149,
		Color = Color3.fromHex("FF5EBC"),
		Order = 4,
	},
	{
		Key = "StoragePlus",
		Id = 2111319732,
		Name = "Storage+",
		Tagline = "Keep more Brainrots.",
		Perks = { "+50 storage slots", "Stacks with storage upgrades" },
		Price = 79,
		Color = Color3.fromHex("B46BFF"),
		Order = 5,
	},
	{
		Key = "DoubleCash",
		Id = 2104916182,
		Name = "2x Cash",
		Tagline = "Every sale pays double.",
		Perks = { "2x cash when you sell Brainrots", "2x cash from auto-delete" },
		Price = 249,
		Color = Color3.fromHex("2EE6A8"),
		Order = 6,
	},
}

Gamepasses.List = LIST
Gamepasses.ByKey = {} :: { [PassKey]: Pass }
for _, pass in LIST do
	Gamepasses.ByKey[pass.Key] = pass
end

function Gamepasses.byId(id: number): Pass?
	if id == 0 then
		return nil
	end
	for _, pass in LIST do
		if pass.Id == id then
			return pass
		end
	end
	return nil
end

-- Luck multipliers granted by the passes a player owns.
function Gamepasses.luckMultipliers(owned: { [string]: boolean }): { number }
	local multipliers = {}
	if owned.VIP then
		table.insert(multipliers, Gamepasses.VIP_LUCK)
	end
	if owned.VIPPlus then
		table.insert(multipliers, Gamepasses.VIP_PLUS_LUCK)
	end
	return multipliers
end

return Gamepasses
