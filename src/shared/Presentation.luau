--!strict
--[[
	Presentation
	Roll pacing and cutscene timings, shared by the server (which reserves
	time for each roll) and the client (which plays the cutscene in it).
	Keeping both in one module means they cannot drift apart; the check
	"cutsceneLength <= reserved time" lives in tests/specs/Presentation.spec.luau.
]]

local Gamepasses = require(script.Parent.Gamepasses)

local Presentation = {}

export type CutsceneKind = "None" | "Star4" | "Star8" | "Global"

export type StarOptions = {
	Points: number,
	Size: number,
	SpinTime: number,
	Shake: boolean,
	Particles: boolean,
	Glitch: boolean,
	Shards: number,
	RevealHold: number,
	CameraTime: number, -- Global tier: cinematic camera before the star
}

Presentation.SPIN_TIME = 2.4 -- Sol's-style name spin, skipped by Quick Roll
Presentation.ROLL_COOLDOWN = 0.9
Presentation.QUICK_ROLL_COOLDOWN = 0.45

-- Fixed beats inside every star sequence (seconds).
Presentation.FADE_IN = 0.35
Presentation.INHALE = 0.18
Presentation.FADE_OUT = 0.4

-- Time the server reserves for each cutscene, on top of the spin.
Presentation.RESERVED = {
	None = 0,
	Star4 = 4.6,
	Star8 = 7.4,
	Global = 14.0,
} :: { [CutsceneKind]: number }

Presentation.Stars = {
	Star4 = {
		Points = 4,
		Size = 360,
		SpinTime = 1.9,
		Shake = false,
		Particles = false,
		Glitch = false,
		Shards = 36,
		RevealHold = 1.2,
		CameraTime = 0,
	},
	Star8 = {
		Points = 8,
		Size = 440,
		SpinTime = 3.4,
		Shake = true,
		Particles = true,
		Glitch = false,
		Shards = 70,
		RevealHold = 1.8,
		CameraTime = 0,
	},
	Global = {
		Points = 8,
		Size = 520,
		SpinTime = 4.0,
		Shake = true,
		Particles = true,
		Glitch = true,
		Shards = 130,
		RevealHold = 2.6,
		CameraTime = 4.2,
	},
} :: { [string]: StarOptions }

-- How long the client's cutscene actually runs (excluding the spin).
function Presentation.cutsceneLength(kind: CutsceneKind): number
	local star = Presentation.Stars[kind]
	if not star then
		return 0
	end
	return star.CameraTime
		+ Presentation.FADE_IN
		+ star.SpinTime
		+ Presentation.INHALE
		+ star.RevealHold
		+ Presentation.FADE_OUT
end

-- Spin length; the Speed Roll pass shortens it.
function Presentation.spinTime(fast: boolean?): number
	return Presentation.SPIN_TIME * (if fast then Gamepasses.SPEED_ROLL_SPIN else 1)
end

-- How long the server makes the player wait before the next roll.
-- quick: Quick Roll (skip the spin). fast: Speed Roll pass.
function Presentation.reservedTime(kind: CutsceneKind, quick: boolean, fast: boolean?): number
	local presentation = (if quick then 0 else Presentation.spinTime(fast)) + Presentation.RESERVED[kind]
	local cooldown = if quick then Presentation.QUICK_ROLL_COOLDOWN else Presentation.ROLL_COOLDOWN
	if fast then
		cooldown *= Gamepasses.SPEED_ROLL_COOLDOWN
	end
	return math.max(presentation, cooldown)
end

-- When the server may announce: after the roller's own reveal.
function Presentation.announceDelay(kind: CutsceneKind, quick: boolean, fast: boolean?): number
	return (if quick then 0 else Presentation.spinTime(fast)) + Presentation.RESERVED[kind]
end

return Presentation
