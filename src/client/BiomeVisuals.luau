--!strict
--[[
	BiomeVisuals
	Makes every biome look and feel different. When the server changes the
	biome (ReplicatedStorage "Biome" attribute) the sky, light, fog and colour
	grade fade to that biome's look and its weather starts around the camera:

	  Normal          sunny island
	  Ohio Fog        thick green-grey fog, drifting mist
	  Sigma Eclipse   dark golden sky, embers rising
	  Grimace Storm   purple storm, rain and lightning flashes
	  brainrot.exe    washed-out colours, RGB glitch flickers and pixels
	  Brainrot Rave   night time, colour-cycling light and confetti

	Purely local: nothing here changes the game, only how it looks.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UIKit = require(script.Parent.UIKit)

type Look = {
	ClockTime: number,
	Brightness: number,
	OutdoorAmbient: Color3,
	Density: number,
	Haze: number,
	AtmosphereColor: Color3,
	Decay: Color3,
	Tint: Color3,
	Saturation: number,
	Contrast: number,
}

type Weather = {
	Rain: boolean,
	Mist: boolean,
	Embers: boolean,
	Pixels: boolean,
	Confetti: boolean,
	Lightning: boolean,
	Flicker: boolean,
	HueCycle: boolean,
}

local BiomeVisuals = {}

local FADE = 4 -- seconds to blend into a new biome

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

-- Normal is read from the server's lighting at start; the rest are relative looks.
local LOOKS: { [string]: Look } = {}

local WEATHER: { [string]: Weather } = {
	Normal = { Rain = false, Mist = false, Embers = false, Pixels = false, Confetti = false, Lightning = false, Flicker = false, HueCycle = false },
	OhioFog = { Rain = false, Mist = true, Embers = false, Pixels = false, Confetti = false, Lightning = false, Flicker = false, HueCycle = false },
	SigmaEclipse = { Rain = false, Mist = false, Embers = true, Pixels = false, Confetti = false, Lightning = false, Flicker = false, HueCycle = false },
	GrimaceStorm = { Rain = true, Mist = false, Embers = false, Pixels = false, Confetti = false, Lightning = true, Flicker = false, HueCycle = false },
	Glitch = { Rain = false, Mist = false, Embers = false, Pixels = true, Confetti = false, Lightning = false, Flicker = true, HueCycle = false },
	Rave = { Rain = false, Mist = false, Embers = false, Pixels = false, Confetti = true, Lightning = false, Flicker = false, HueCycle = true },
}

local current = "Normal"
local grade: ColorCorrectionEffect
local flash: ColorCorrectionEffect -- lightning / glitch spikes, on top of the grade
local rig: Part -- above the camera (rain, confetti, pixels)
local lowRig: Part -- round the camera (mist, embers)
local emitters: { [string]: ParticleEmitter } = {}
local lightningAt = 0
local flickerAt = 0

local function baseLook(): Look
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	return {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		Density = if atmosphere then atmosphere.Density else 0.3,
		Haze = if atmosphere then atmosphere.Haze else 1.4,
		AtmosphereColor = if atmosphere then atmosphere.Color else Color3.fromRGB(210, 225, 250),
		Decay = if atmosphere then atmosphere.Decay else Color3.fromRGB(140, 150, 200),
		Tint = Color3.new(1, 1, 1),
		Saturation = 0,
		Contrast = 0,
	}
end

local function buildLooks()
	local base = baseLook()
	local function with(changes: { [string]: any }): Look
		local look = table.clone(base) :: any
		for key, value in changes do
			look[key] = value
		end
		return look
	end
	LOOKS.Normal = base
	LOOKS.OhioFog = with({
		Brightness = base.Brightness * 0.7,
		OutdoorAmbient = Color3.fromRGB(140, 150, 130),
		Density = 0.62,
		Haze = 3,
		AtmosphereColor = Color3.fromRGB(185, 200, 165),
		Decay = Color3.fromRGB(120, 135, 105),
		Tint = Color3.fromRGB(232, 245, 218),
		Saturation = -0.15,
	})
	LOOKS.SigmaEclipse = with({
		ClockTime = 17.6,
		Brightness = base.Brightness * 0.55,
		OutdoorAmbient = Color3.fromRGB(120, 95, 60),
		Density = 0.4,
		Haze = 2,
		AtmosphereColor = Color3.fromRGB(255, 190, 110),
		Decay = Color3.fromRGB(90, 50, 30),
		Tint = Color3.fromRGB(255, 224, 170),
		Saturation = 0.1,
		Contrast = 0.2,
	})
	LOOKS.GrimaceStorm = with({
		Brightness = base.Brightness * 0.5,
		OutdoorAmbient = Color3.fromRGB(110, 90, 150),
		Density = 0.48,
		Haze = 2.4,
		AtmosphereColor = Color3.fromRGB(150, 120, 200),
		Decay = Color3.fromRGB(70, 40, 120),
		Tint = Color3.fromRGB(215, 195, 255),
		Saturation = -0.05,
		Contrast = 0.12,
	})
	LOOKS.Glitch = with({
		OutdoorAmbient = Color3.fromRGB(120, 170, 160),
		Density = 0.35,
		AtmosphereColor = Color3.fromRGB(150, 255, 220),
		Decay = Color3.fromRGB(40, 90, 80),
		Tint = Color3.fromRGB(210, 255, 240),
		Saturation = -0.35,
		Contrast = 0.25,
	})
	LOOKS.Rave = with({
		ClockTime = 21,
		Brightness = base.Brightness * 0.8,
		OutdoorAmbient = Color3.fromRGB(150, 90, 170),
		Density = 0.32,
		Haze = 1,
		AtmosphereColor = Color3.fromRGB(255, 120, 230),
		Decay = Color3.fromRGB(80, 30, 120),
		Tint = Color3.fromRGB(255, 220, 255),
		Saturation = 0.35,
		Contrast = 0.15,
	})
end

local function emitter(name: string, props: { [string]: any }, low: boolean?): ParticleEmitter
	local e = UIKit.make("ParticleEmitter", props)
	e.Name = name
	e.Enabled = false
	e.Parent = if low then lowRig else rig
	emitters[name] = e
	return e
end

local function buildWeather()
	rig = UIKit.make("Part", {
		Name = "BiomeWeather",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Transparency = 1,
		Size = Vector3.new(110, 1, 110),
		Parent = workspace.CurrentCamera,
	})
	lowRig = rig:Clone()
	lowRig.Name = "BiomeWeatherLow"
	lowRig.Size = Vector3.new(90, 10, 90)
	lowRig.Parent = workspace.CurrentCamera
	local NS = NumberSequence.new
	local NK = NumberSequenceKeypoint.new
	emitter("Rain", {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(200, 190, 255)),
		LightEmission = 0.2,
		Transparency = NS({ NK(0, 1), NK(0.1, 0.45), NK(1, 0.6) }),
		Size = NS(0.18),
		Squash = NS(4),
		Rate = 900,
		Lifetime = NumberRange.new(0.9, 1.1),
		Speed = NumberRange.new(75, 90),
		EmissionDirection = Enum.NormalId.Bottom,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Acceleration = Vector3.new(4, 0, 2),
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	emitter("Mist", {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(205, 220, 190)),
		Transparency = NS({ NK(0, 1), NK(0.3, 0.75), NK(0.7, 0.75), NK(1, 1) }),
		Size = NS({ NK(0, 14), NK(1, 22) }),
		Rate = 14,
		Lifetime = NumberRange.new(8, 12),
		Speed = NumberRange.new(0.2, 0.8),
		RotSpeed = NumberRange.new(-8, 8),
		Rotation = NumberRange.new(0, 360),
		EmissionDirection = Enum.NormalId.Bottom,
		Acceleration = Vector3.new(1.5, -0.1, 0.6),
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	}, true)
	emitter("Embers", {
		Texture = FIRE,
		Color = ColorSequence.new(Color3.fromRGB(255, 210, 90), Color3.fromRGB(255, 110, 30)),
		LightEmission = 1,
		Transparency = NS({ NK(0, 1), NK(0.2, 0.1), NK(1, 1) }),
		Size = NS({ NK(0, 0.35), NK(1, 0.05) }),
		Rate = 60,
		Lifetime = NumberRange.new(4, 7),
		Speed = NumberRange.new(2, 5),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0.6, 1.2, 0.4),
		SpreadAngle = Vector2.new(40, 40),
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	}, true)
	emitter("Pixels", {
		Texture = SMOKE,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 255, 178)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 40, 200)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 140, 255)),
		}),
		LightEmission = 1,
		Transparency = NS({ NK(0, 0.2), NK(1, 0.9) }),
		Size = NS(0.5),
		Squash = NS(-0.6),
		Rate = 70,
		Lifetime = NumberRange.new(1.2, 2.5),
		Speed = NumberRange.new(0, 3),
		EmissionDirection = Enum.NormalId.Bottom,
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	emitter("Confetti", {
		Texture = SPARKLE,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 200)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 230, 60)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(60, 230, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 255, 120)),
		}),
		LightEmission = 0.8,
		Transparency = NS({ NK(0, 0), NK(0.85, 0.2), NK(1, 1) }),
		Size = NS(0.45),
		Rate = 120,
		Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(6, 10),
		RotSpeed = NumberRange.new(-200, 200),
		Rotation = NumberRange.new(0, 360),
		EmissionDirection = Enum.NormalId.Bottom,
		Acceleration = Vector3.new(0, -2, 0),
		Drag = 0.6,
		SpreadAngle = Vector2.new(30, 30),
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
end

local function apply(name: string, instant: boolean)
	local look = LOOKS[name] or LOOKS.Normal
	local weather = WEATHER[name] or WEATHER.Normal
	current = if LOOKS[name] then name else "Normal"
	local time = if instant then 0.01 else FADE
	UIKit.tween(Lighting, time, {
		ClockTime = look.ClockTime,
		Brightness = look.Brightness,
		OutdoorAmbient = look.OutdoorAmbient,
	}, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		UIKit.tween(atmosphere, time, {
			Density = look.Density,
			Haze = look.Haze,
			Color = look.AtmosphereColor,
			Decay = look.Decay,
		}, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	end
	UIKit.tween(grade, time, {
		TintColor = look.Tint,
		Saturation = look.Saturation,
		Contrast = look.Contrast,
	}, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	emitters.Rain.Enabled = weather.Rain
	emitters.Mist.Enabled = weather.Mist
	emitters.Embers.Enabled = weather.Embers
	emitters.Pixels.Enabled = weather.Pixels
	emitters.Confetti.Enabled = weather.Confetti
	lightningAt = os.clock() + 3
	flickerAt = os.clock() + 1
end

local function strike()
	flash.Brightness = 0.55
	flash.TintColor = Color3.fromRGB(230, 220, 255)
	UIKit.tween(flash, 0.08, { Brightness = 0.1 })
	task.delay(0.12, function()
		flash.Brightness = 0.45
		UIKit.tween(flash, 0.5, { Brightness = 0, TintColor = Color3.new(1, 1, 1) })
	end)
	UIKit.shake(0.35, 0.4)
end

local function glitch()
	local colors = { Color3.fromRGB(120, 255, 230), Color3.fromRGB(255, 120, 230), Color3.fromRGB(140, 170, 255) }
	flash.TintColor = colors[math.random(1, #colors)]
	flash.Contrast = 0.5
	flash.Saturation = -0.6
	task.delay(0.06 + math.random() * 0.08, function()
		flash.TintColor = Color3.new(1, 1, 1)
		flash.Contrast = 0
		flash.Saturation = 0
	end)
end

function BiomeVisuals.current(): string
	return current
end

-- Studio checks / dev panel: show a biome's look without waiting for it.
function BiomeVisuals.preview(name: string)
	apply(name, true)
end

function BiomeVisuals.start()
	buildLooks()
	grade = UIKit.make("ColorCorrectionEffect", { Name = "BiomeGrade", Parent = Lighting })
	flash = UIKit.make("ColorCorrectionEffect", { Name = "BiomeFlash", Parent = Lighting })
	buildWeather()

	local function onBiome()
		local name = ReplicatedStorage:GetAttribute("Biome")
		if typeof(name) == "string" and name ~= current then
			apply(name, false)
		end
	end
	ReplicatedStorage:GetAttributeChangedSignal("Biome"):Connect(onBiome)
	onBiome()

	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if camera then
			if rig.Parent ~= camera then
				rig.Parent = camera
				lowRig.Parent = camera
			end
			local p = camera.CFrame.Position
			rig.CFrame = CFrame.new(p.X, p.Y + 24, p.Z)
			lowRig.CFrame = CFrame.new(p.X, p.Y - 3, p.Z)
		end
		local weather = WEATHER[current]
		local now = os.clock()
		if weather.Lightning and now >= lightningAt then
			lightningAt = now + 5 + math.random() * 9
			strike()
		end
		if weather.Flicker and now >= flickerAt then
			flickerAt = now + 0.6 + math.random() * 2.5
			glitch()
		end
		if weather.HueCycle then
			local hue = (now * 0.08) % 1
			grade.TintColor = Color3.fromHSV(hue, 0.18, 1)
		end
	end)
end

return BiomeVisuals
