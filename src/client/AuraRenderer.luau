--!strict
--[[
	AuraRenderer
	Builds the equipped Brainrot's aura on EVERY character, on every client.

	The server only sets one attribute, Character:GetAttribute("Brainrot") = id.
	Each client builds the particles locally, so auras cost no network traffic
	and nobody can spoof one: the attribute is server-owned.

	Layers by tier (each tier keeps everything below it):
	  Common        soft sparkle emitter, point light
	  Uncommon      + motion trail
	  Epic          + Highlight outline, smoke wisps at the feet, 2 orbiting neon motes
	  Legendary     + twisting helix Beams, rising light-pillar particles, 3 motes
	  Mythic        + 5 motes with trails, stronger emission
	  Transcendent  + 8-mote crown, localized ColorCorrection + Bloom and a
	                  gentle camera rumble for anyone standing near it

	Native-biome themes modify the look: Rave hue-cycles, Glitch flickers and
	jitters, Ohio Fog adds heavy smoke, Grimace Storm adds fast sparks,
	Sigma Eclipse adds a dark core.

	Companion: the equipped Brainrot's 3D figure (BrainrotFigure) floats
	behind its owner, follows with a little lag, bobs, and turns to face the
	camera so you can always see it. A Model in ReplicatedStorage.BrainrotModels
	named after the Id replaces the built figure.

	The local player's equipped tier also swaps the default Animate script's
	idle / walk animations (see BrainrotData.TierAnimations).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BrainrotData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BrainrotData"))
local UIKit = require(script.Parent.UIKit)
local BrainrotFigure = require(script.Parent.BrainrotFigure)

type Brainrot = BrainrotData.Brainrot
type TierName = BrainrotData.TierName

local make = UIKit.make
local WHITE = Color3.new(1, 1, 1)

local TEX_SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"

-- Roblox renders at most 31 Highlights per client; leave headroom for gameplay.
local MAX_HIGHLIGHTS = 24
local GOD_FX_RADIUS = 80

-- Where a normal-sized companion floats, relative to its owner's root (+Z is
-- behind). Bigger ones float further out so they never swallow their owner.
local COMPANION_OFFSET = Vector3.new(2.6, 1.4, 4)

local HOP_EVERY = 7 -- seconds between the companion's happy hops
local HOP_TIME = 0.7
local HOP_HEIGHT = 1.3

local function companionOffset(model: Model): Vector3
	local _, extents = model:GetBoundingBox()
	local radius = math.max(extents.X, extents.Z) / 2
	return Vector3.new(
		math.max(COMPANION_OFFSET.X, 1.2 + radius),
		math.max(COMPANION_OFFSET.Y, extents.Y / 2 - 1.2),
		math.max(COMPANION_OFFSET.Z, 2.4 + radius)
	)
end
local COMPANION_FOLLOW = 7 -- higher = snappier

type Style = {
	Rate: number,
	Size: number,
	Light: number,
	LightRange: number,
	Trail: boolean,
	Highlight: boolean,
	Wisps: boolean,
	Pillar: boolean,
	Beams: number,
	Motes: number,
	MoteTrails: boolean,
	God: boolean,
}

local STYLES: { [TierName]: Style } = {
	Common = { Rate = 6, Size = 0.45, Light = 0.35, LightRange = 6, Trail = false, Highlight = false, Wisps = false, Pillar = false, Beams = 0, Motes = 0, MoteTrails = false, God = false },
	Uncommon = { Rate = 12, Size = 0.6, Light = 0.55, LightRange = 8, Trail = true, Highlight = false, Wisps = false, Pillar = false, Beams = 0, Motes = 0, MoteTrails = false, God = false },
	Epic = { Rate = 22, Size = 0.8, Light = 0.75, LightRange = 10, Trail = true, Highlight = true, Wisps = true, Pillar = false, Beams = 0, Motes = 2, MoteTrails = false, God = false },
	Legendary = { Rate = 34, Size = 1.0, Light = 0.9, LightRange = 12, Trail = true, Highlight = true, Wisps = true, Pillar = true, Beams = 2, Motes = 3, MoteTrails = false, God = false },
	Mythic = { Rate = 50, Size = 1.2, Light = 1, LightRange = 14, Trail = true, Highlight = true, Wisps = true, Pillar = true, Beams = 3, Motes = 5, MoteTrails = true, God = false },
	Transcendent = { Rate = 70, Size = 1.5, Light = 1, LightRange = 18, Trail = true, Highlight = true, Wisps = true, Pillar = true, Beams = 4, Motes = 8, MoteTrails = true, God = true },
}

type Aura = {
	Character: Model,
	Item: Brainrot,
	Folder: Folder, -- lives in workspace (motes, model) - destroyed with the aura
	Instances: { Instance }, -- parented under the character - destroyed with the aura
	Emitters: { ParticleEmitter },
	Beams: { { Beam: Beam, A0: Attachment, A1: Attachment, Offset: number } },
	Motes: { { Part: BasePart, Radius: number, Height: number, Speed: number, Offset: number } },
	Highlight: Highlight?,
	Light: PointLight?,
	Model: Model?,
	ModelCFrame: CFrame?,
	ModelOffset: Vector3,
	Eyes: { BasePart }, -- hidden for a blink now and then
	BlinkAt: number,
	Root: BasePart,
	Time: number,
}

local AuraRenderer = {}

local auras: { [Model]: Aura } = {}
local highlightCount = 0
local clientFolder: Folder

---------------------------------------------------------------------------
-- Sequences
---------------------------------------------------------------------------

local function richColor(color: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, UIKit.lighten(color, 0.7)),
		ColorSequenceKeypoint.new(0.35, color),
		ColorSequenceKeypoint.new(1, UIKit.darken(color, 0.35)),
	})
end

local function swellSize(peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, peak),
		NumberSequenceKeypoint.new(0.7, peak * 0.6),
		NumberSequenceKeypoint.new(1, 0),
	})
end

local function fadeInOut(peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, peak),
		NumberSequenceKeypoint.new(0.75, peak + (1 - peak) * 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
end

---------------------------------------------------------------------------
-- Animations (local player only)
---------------------------------------------------------------------------

local function setAnimation(animate: Instance, folderName: string, animName: string, id: string)
	local folder = animate:FindFirstChild(folderName)
	local animation = folder and folder:FindFirstChild(animName)
	if not animation or not animation:IsA("Animation") then
		return
	end
	-- Remember the default once so unequipping restores it.
	local original = animation:GetAttribute("DefaultAnimationId")
	if original == nil then
		animation:SetAttribute("DefaultAnimationId", animation.AnimationId)
		original = animation.AnimationId
	end
	local target = if id ~= "" then id else original :: string
	if animation.AnimationId ~= target then
		animation.AnimationId = target
	end
end

local function applyAnimations(character: Model, item: Brainrot?)
	local animate = character:FindFirstChild("Animate")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not animate or not humanoid then
		return
	end
	local set = if item then BrainrotData.TierAnimations[item.Tier] else { Idle = "", Walk = "" }
	setAnimation(animate, "idle", "Animation1", set.Idle)
	setAnimation(animate, "idle", "Animation2", set.Idle)
	setAnimation(animate, "walk", "WalkAnim", set.Walk)
	-- The default Animate script reloads its set when these values change;
	-- stopping current tracks makes the swap immediate.
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			track:Stop(0.25)
		end
	end
end

---------------------------------------------------------------------------
-- Build / destroy
---------------------------------------------------------------------------

local function destroyAura(character: Model)
	local aura = auras[character]
	if not aura then
		return
	end
	auras[character] = nil
	if aura.Highlight then
		highlightCount -= 1
	end
	for _, instance in aura.Instances do
		instance:Destroy()
	end
	aura.Folder:Destroy()
end

local function track<T>(aura: Aura, instance: T): T
	table.insert(aura.Instances, instance :: any)
	return instance
end

local function buildAura(character: Model, item: Brainrot)
	destroyAura(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local style = STYLES[item.Tier]
	local color = item.StarColor
	local biome = item.NativeBiome

	local folder = make("Folder", { Name = character.Name .. "_Aura", Parent = clientFolder })
	local aura: Aura = {
		Character = character,
		Item = item,
		Folder = folder,
		Instances = {},
		Emitters = {},
		Beams = {},
		Motes = {},
		Highlight = nil,
		Light = nil,
		Model = nil,
		ModelOffset = COMPANION_OFFSET,
		Eyes = {},
		BlinkAt = 0,
		Root = root,
		Time = math.random() * 10,
	}
	auras[character] = aura

	-- Core sparkles, emitted from the torso volume.
	local core = track(aura, make("ParticleEmitter", {
		Name = "AuraCore",
		Texture = TEX_SPARKLE,
		Color = richColor(color),
		Size = swellSize(style.Size),
		Transparency = fadeInOut(0.05),
		LightEmission = style.Light,
		LightInfluence = 0,
		Lifetime = NumberRange.new(0.8, 1.6),
		Speed = NumberRange.new(0.4, 1.8),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 2.5, 0),
		Drag = 1.5,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-120, 120),
		Rate = style.Rate,
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Parent = root,
	}))
	table.insert(aura.Emitters, core)

	local light = track(aura, make("PointLight", {
		Color = color,
		Brightness = 0.8 + style.Light * 1.5,
		Range = style.LightRange,
		Shadows = false,
		Parent = root,
	}))
	aura.Light = light

	-- Attachment rig
	local top = track(aura, make("Attachment", { Name = "AuraTop", Position = Vector3.new(0, 1.1, 0), Parent = root }))
	local bottom = track(aura, make("Attachment", { Name = "AuraBottom", Position = Vector3.new(0, -1.1, 0), Parent = root }))
	local feet = track(aura, make("Attachment", { Name = "AuraFeet", Position = Vector3.new(0, -2.9, 0), Parent = root }))

	if style.Trail then
		track(aura, make("Trail", {
			Attachment0 = top,
			Attachment1 = bottom,
			Color = richColor(color),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.25),
				NumberSequenceKeypoint.new(1, 1),
			}),
			WidthScale = NumberSequence.new(1, 0),
			Lifetime = 0.45,
			LightEmission = 1,
			LightInfluence = 0,
			FaceCamera = true,
			MinLength = 0.05,
			Parent = root,
		}))
	end

	if style.Highlight and highlightCount < MAX_HIGHLIGHTS then
		local highlight = track(aura, make("Highlight", {
			Adornee = character,
			FillColor = color,
			FillTransparency = 0.85,
			OutlineColor = UIKit.lighten(color, 0.4),
			OutlineTransparency = 0.15,
			DepthMode = Enum.HighlightDepthMode.Occluded,
			Parent = character,
		}))
		aura.Highlight = highlight
		highlightCount += 1
	end

	if style.Wisps then
		local wisps = track(aura, make("ParticleEmitter", {
			Name = "AuraWisps",
			Texture = TEX_SMOKE,
			Color = ColorSequence.new(color, UIKit.darken(color, 0.5)),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.2),
				NumberSequenceKeypoint.new(1, 3.5),
			}),
			Transparency = fadeInOut(if biome == "OhioFog" then 0.45 else 0.7),
			LightEmission = 0.4,
			Lifetime = NumberRange.new(1.5, 2.5),
			Speed = NumberRange.new(0.5, 1.2),
			SpreadAngle = Vector2.new(70, 70),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-30, 30),
			Rate = if biome == "OhioFog" then 14 else 6,
			Parent = feet,
		}))
		table.insert(aura.Emitters, wisps)
	end

	if style.Pillar then
		local pillar = track(aura, make("ParticleEmitter", {
			Name = "AuraPillar",
			Texture = TEX_SPARKLE,
			Color = ColorSequence.new(WHITE, color),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.15),
				NumberSequenceKeypoint.new(0.5, 0.35),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Transparency = fadeInOut(0),
			LightEmission = 1,
			Lifetime = NumberRange.new(1, 1.6),
			Speed = NumberRange.new(4, 9),
			SpreadAngle = Vector2.new(10, 10),
			Rate = style.Rate * 0.6,
			Parent = feet,
		}))
		table.insert(aura.Emitters, pillar)
	end

	if biome == "GrimaceStorm" then
		local sparks = track(aura, make("ParticleEmitter", {
			Name = "AuraSparks",
			Texture = TEX_FIRE,
			Color = ColorSequence.new(Color3.fromHex("E2C6FF"), color),
			Size = NumberSequence.new(0.25, 0),
			LightEmission = 1,
			Lifetime = NumberRange.new(0.2, 0.45),
			Speed = NumberRange.new(14, 24),
			SpreadAngle = Vector2.new(180, 180),
			Rate = 18,
			Parent = top,
		}))
		table.insert(aura.Emitters, sparks)
	elseif biome == "SigmaEclipse" then
		local eclipse = track(aura, make("ParticleEmitter", {
			Name = "AuraEclipse",
			Texture = TEX_SPARKLE,
			Color = ColorSequence.new(Color3.new(0, 0, 0), color),
			Size = NumberSequence.new(2.6, 3.2),
			Transparency = NumberSequence.new(0.35, 1),
			LightEmission = 0,
			Lifetime = NumberRange.new(0.6, 0.9),
			Speed = NumberRange.new(0, 0),
			LockedToPart = true,
			Rate = 6,
			Parent = top,
		}))
		table.insert(aura.Emitters, eclipse)
	end

	-- Twisting helix beams from feet to above the head.
	for i = 1, style.Beams do
		local a0 = track(aura, make("Attachment", { Parent = root }))
		local a1 = track(aura, make("Attachment", { Parent = root }))
		local beam = track(aura, make("Beam", {
			Attachment0 = a0,
			Attachment1 = a1,
			Color = richColor(color),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.2, 0.2),
				NumberSequenceKeypoint.new(0.8, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Texture = TEX_SPARKLE,
			TextureMode = Enum.TextureMode.Wrap,
			TextureLength = 2,
			TextureSpeed = 1.5,
			LightEmission = 1,
			LightInfluence = 0,
			Width0 = 0.5,
			Width1 = 0.12,
			CurveSize0 = 2.4,
			CurveSize1 = -2.4,
			Segments = 24,
			FaceCamera = true,
			Parent = root,
		}))
		table.insert(aura.Beams, { Beam = beam, A0 = a0, A1 = a1, Offset = (i - 1) * (math.pi * 2 / style.Beams) })
	end

	-- Orbiting neon motes (client-only anchored parts, never collide).
	for i = 1, style.Motes do
		local crown = style.God and i > style.Motes / 2
		local mote = make("Part", {
			Name = "Mote",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (if crown then 0.28 else 0.4),
			Material = Enum.Material.Neon,
			Color = if i % 2 == 0 then UIKit.lighten(color, 0.5) else color,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = folder,
		})
		if style.MoteTrails then
			local m0 = make("Attachment", { Position = Vector3.new(0, 0.15, 0), Parent = mote })
			local m1 = make("Attachment", { Position = Vector3.new(0, -0.15, 0), Parent = mote })
			make("Trail", {
				Attachment0 = m0,
				Attachment1 = m1,
				Color = ColorSequence.new(WHITE, color),
				Transparency = NumberSequence.new(0.2, 1),
				WidthScale = NumberSequence.new(1, 0),
				Lifetime = 0.35,
				LightEmission = 1,
				FaceCamera = true,
				Parent = mote,
			})
		end
		local count = if style.God then style.Motes / 2 else style.Motes
		local index = if crown then i - style.Motes / 2 else i
		table.insert(aura.Motes, {
			Part = mote,
			Radius = if crown then 1.1 else 2.6,
			Height = if crown then 2.9 else 0.2,
			Speed = if crown then 3.2 else 1.6,
			Offset = (index - 1) * (math.pi * 2 / count),
		})
	end

	-- The Brainrot itself, floating behind its owner, with its name over it.
	local model = BrainrotFigure.build(item)
	local offset = companionOffset(model)
	local start = root.CFrame * CFrame.new(offset)
	model:PivotTo(start)
	local anchor = model.PrimaryPart
	if anchor then
		local tier = BrainrotData.tierFor(item.Rarity)
		local tag = make("BillboardGui", {
			Name = "CompanionName",
			Size = UDim2.fromOffset(200, 40),
			StudsOffsetWorldSpace = Vector3.new(0, anchor.Size.Y * 0.5 + 1.6, 0),
			MaxDistance = 45,
			LightInfluence = 0,
			Parent = anchor,
		})
		local label = make("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Font = UIKit.FONT_DISPLAY,
			Text = item.Name,
			TextScaled = true,
			TextColor3 = tier.Color,
			Parent = tag,
		})
		make("UITextSizeConstraint", { MaxTextSize = 20, Parent = label })
		UIKit.textStroke(label, Color3.fromRGB(20, 16, 30), 2, 0)
	end
	model.Parent = folder
	aura.Model = model
	aura.ModelCFrame = start
	aura.ModelOffset = offset
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") and (child.Name == "EyeWhite" or child.Name == "Pupil") then
			table.insert(aura.Eyes, child)
		end
	end
	aura.BlinkAt = os.clock() + 2 + math.random() * 3

	if character == Players.LocalPlayer.Character then
		applyAnimations(character, item)
	end
end

local function refreshCharacter(character: Model)
	local id = character:GetAttribute("Brainrot")
	local item = if typeof(id) == "string" then BrainrotData.ById[id] else nil
	if item then
		buildAura(character, item)
	else
		destroyAura(character)
		if character == Players.LocalPlayer.Character then
			applyAnimations(character, nil)
		end
	end
end

local function watchCharacter(character: Model)
	character:GetAttributeChangedSignal("Brainrot"):Connect(function()
		refreshCharacter(character)
	end)
	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			destroyAura(character)
		end
	end)
	-- Wait for the root part so emitters have somewhere to live.
	task.spawn(function()
		if character:WaitForChild("HumanoidRootPart", 10) then
			refreshCharacter(character)
		end
	end)
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
end

---------------------------------------------------------------------------
-- Per-frame animation
---------------------------------------------------------------------------

local godGrade: ColorCorrectionEffect
local godBloom: BloomEffect

local function step(dt: number)
	local cameraPosition = workspace.CurrentCamera.CFrame.Position
	local godIntensity = 0
	local godColor = WHITE

	for _, aura in auras do
		if not aura.Root.Parent then
			continue
		end
		aura.Time += dt
		local t = aura.Time
		local rootCFrame = aura.Root.CFrame
		local rootPosition = rootCFrame.Position
		local item = aura.Item
		local biome = item.NativeBiome
		local color = item.StarColor

		-- Rave: hue-cycle everything. Glitch: random flicker.
		if biome == "Rave" then
			local hue = (t * 0.35) % 1
			color = Color3.fromHSV(hue, 0.85, 1)
			local sequence = richColor(color)
			for _, emitter in aura.Emitters do
				emitter.Color = sequence
			end
			if aura.Light then
				aura.Light.Color = color
			end
		end
		local glitchOff = biome == "Glitch" and math.random() < 0.06

		if aura.Highlight then
			aura.Highlight.OutlineTransparency = if glitchOff then 1 else 0.15 + math.sin(t * 3) * 0.12
			aura.Highlight.FillTransparency = 0.82 + math.sin(t * 2) * 0.06
			if biome == "Rave" then
				aura.Highlight.FillColor = color
				aura.Highlight.OutlineColor = UIKit.lighten(color, 0.4)
			end
		end
		if aura.Light then
			aura.Light.Brightness = if glitchOff then 0 else 1 + math.sin(t * 4) * 0.35
		end

		for _, beam in aura.Beams do
			local angle = t * 1.8 + beam.Offset
			beam.A0.CFrame = CFrame.new(0, -2.8, 0) * CFrame.Angles(0, angle, 0)
			beam.A1.CFrame = CFrame.new(0, 2.8, 0) * CFrame.Angles(0, angle + math.pi * 0.5, 0)
		end

		for _, mote in aura.Motes do
			local angle = t * mote.Speed + mote.Offset
			local bob = math.sin(t * 2.1 + mote.Offset) * 0.45
			local jitter = if biome == "Glitch" and math.random() < 0.1
				then Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
				else Vector3.zero
			mote.Part.Position = rootPosition
				+ Vector3.new(math.cos(angle) * mote.Radius, mote.Height + bob, math.sin(angle) * mote.Radius)
				+ jitter
			if biome == "Rave" then
				mote.Part.Color = color
			end
		end

		local companion = aura.Model
		local current = aura.ModelCFrame
		if companion and current then
			-- Trail behind the owner, bob, and turn to face the camera.
			local target = (rootCFrame * CFrame.new(aura.ModelOffset)).Position + Vector3.new(0, math.sin(t * 2.2) * 0.35, 0)
			local alpha = 1 - math.exp(-COMPANION_FOLLOW * dt)
			local position = current.Position:Lerp(target, alpha)
			if (position - target).Magnitude > 40 then
				position = target -- teleported: don't fly across the map
			end
			local look = Vector3.new(cameraPosition.X - position.X, 0, cameraPosition.Z - position.Z)
			-- The figure's face is its -Z side; lookAt points -Z at the camera.
			local facing = if look.Magnitude > 0.1 then CFrame.lookAt(position, position + look.Unit) else CFrame.new(position)
			local cframe = CFrame.new(position) * current.Rotation:Lerp(facing.Rotation, alpha)
			aura.ModelCFrame = cframe
			-- Blink: the eyes close for a moment every few seconds.
			local clockNow = os.clock()
			if #aura.Eyes > 0 and clockNow >= aura.BlinkAt then
				aura.BlinkAt = clockNow + 2.5 + math.random() * 3.5
				for _, eye in aura.Eyes do
					eye.LocalTransparencyModifier = 1
				end
				local eyes = aura.Eyes
				task.delay(0.12, function()
					for _, eye in eyes do
						eye.LocalTransparencyModifier = 0
					end
				end)
			end
			-- Every few seconds: a happy hop with a full spin.
			local seed = #item.Id * 1.37
			local phase = (t + seed) % HOP_EVERY
			local hop, spin = 0, 0
			if phase < HOP_TIME then
				local k = phase / HOP_TIME
				hop = math.sin(k * math.pi) * HOP_HEIGHT
				spin = (1 - (1 - k) ^ 3) * math.pi * 2
			end
			-- Lean into the run when following its owner.
			local speed = (position - current.Position).Magnitude / math.max(dt, 1 / 240)
			local lean = math.clamp(speed / 40, 0, 1) * 0.22
			companion:PivotTo(
				cframe
					* CFrame.new(0, hop, 0)
					* CFrame.Angles(math.sin(t * 1.7) * 0.06 - lean, spin, math.sin(t * 1.3) * 0.08)
			)
		end

		if STYLES[item.Tier].God then
			local distance = (rootPosition - cameraPosition).Magnitude
			local intensity = math.clamp(1 - (distance - 8) / (GOD_FX_RADIUS - 8), 0, 1)
			if intensity > godIntensity then
				godIntensity = intensity
				godColor = color
			end
		end
	end

	-- Localized god-tier post processing: fades in as you approach.
	local smooth = math.clamp(godIntensity, 0, 1)
	godGrade.Enabled = smooth > 0.001
	godBloom.Enabled = smooth > 0.001
	godGrade.TintColor = WHITE:Lerp(godColor, 0.22 * smooth)
	godGrade.Saturation = 0.25 * smooth
	godGrade.Contrast = 0.12 * smooth
	godGrade.Brightness = 0.04 * smooth
	godBloom.Intensity = 0.4 + 1.1 * smooth
	godBloom.Size = 24 + 30 * smooth
	godBloom.Threshold = 1.6 - 0.75 * smooth
	UIKit.setAmbientShake("GodAura", 0.035 * smooth * smooth)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function AuraRenderer.start()
	clientFolder = make("Folder", { Name = "ClientAuras", Parent = workspace })
	godGrade = make("ColorCorrectionEffect", { Name = "GodAuraGrade", Enabled = false, Parent = Lighting })
	godBloom = make("BloomEffect", { Name = "GodAuraBloom", Enabled = false, Parent = Lighting })

	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	RunService.RenderStepped:Connect(step)
end

-- Exposed for the Studio visual checks and preview panel (src/client/Dev).
AuraRenderer._test = {
	STYLES = STYLES,
	MAX_HIGHLIGHTS = MAX_HIGHLIGHTS,
	getAura = function(character: Model): Aura?
		return auras[character]
	end,
	COMPANION_OFFSET = COMPANION_OFFSET,
	refresh = function(character: Model)
		refreshCharacter(character)
	end,
	highlightCount = function(): number
		return highlightCount
	end,
	godEffects = function(): (ColorCorrectionEffect, BloomEffect)
		return godGrade, godBloom
	end,
}

return AuraRenderer
