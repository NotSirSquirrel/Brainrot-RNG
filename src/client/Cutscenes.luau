--!strict
--[[
	Cutscenes
	Everything the roller sees after pressing Roll.

	  Rarity            Presentation
	  < 1,000           Sol's-style name spin -> result card
	  1,000 - 99,999    spin -> blackout, glowing 4-point star spins & pulses,
	                    bass drop, star shatters -> reveal
	  100k - 9,999,999  spin -> extended 8-point star, screen + camera shake,
	                    themed screen particles, 3D burst -> reveal
	  10,000,000+       letterboxed cinematic camera around your character,
	                    glitching RGB-split star, double shatter, theme music
	                    -> reveal (the global banner comes from Announcer)

	Quick Roll skips the spin only; star cutscenes always play.
	Each sequence fits inside the time the server reserves for it (see
	CUTSCENE_TIME in RollService), so auto-roll never queues up.

	The star is built purely from UI frames (UIGradient-tapered rays, layered
	glow discs, a stroked core), so it needs no image uploads. Sounds are
	optional: put your own asset ids in SOUNDS.
]]

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BrainrotData = require(Shared:WaitForChild("BrainrotData"))
local RNG = require(Shared:WaitForChild("RNG"))
local Presentation = require(Shared:WaitForChild("Presentation"))
local ColorUtil = require(Shared:WaitForChild("ColorUtil"))
local UIKit = require(script.Parent.UIKit)
local Portrait = require(script.Parent.Portrait)

type Brainrot = BrainrotData.Brainrot

local make = UIKit.make
local tween = UIKit.tween

-- Fill with "rbxassetid://<id>" to enable. Empty strings are skipped.
local SOUNDS = {
	Tick = "",
	Reveal = "",
	RareReveal = "",
	Riser = "",
	BassDrop = "",
	Shatter = "",
	Glitch = "",
	GlobalTheme = "",
}

local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local INK = Color3.fromRGB(14, 8, 30)
local WHITE = Color3.new(1, 1, 1)

local player = Players.LocalPlayer

local Cutscenes = {}

-- UI references, created in init
local gui: any
local blackout: any
local stage: any
local fx: any
local flash: any
local letterTop: any
local letterBottom: any
local cardGroup: any
local cardScale: any
local cardName: any
local cardNameGradient: any
local cardTier: any
local cardOdds: any
local cardBadge: any
local cardStroke: any
local reveal: any
local revealName: any
local revealNameGradient: any
local revealTier: any
local revealTierGradient: any
local revealOdds: any
local revealScale: any
local hud: any
local cardToken = 0
local cardPortrait: Portrait.Portrait
local cardPortraitScale: UIScale
local revealPortrait: Portrait.Portrait

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

local function playSound(id: string, volume: number?, speed: number?): Sound?
	if id == "" then
		return nil
	end
	local sound = make("Sound", {
		SoundId = id,
		Volume = volume or 0.6,
		PlaybackSpeed = speed or 1,
		Parent = SoundService,
	})
	sound:Play()
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	return sound
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function rand(min: number, max: number): number
	return min + math.random() * (max - min)
end

local function tierInfo(item: Brainrot): BrainrotData.TierInfo
	return BrainrotData.TierByName[item.Tier]
end

-- Name colours are lifted just enough to stay readable on the dark card
-- (near-black stars like "Negative Aura" would otherwise vanish).
local function nameGradientFor(item: Brainrot): ColorSequence
	local c = ColorUtil.readableOn(item.StarColor, ColorUtil.CARD_BACKGROUND)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, UIKit.lighten(c, 0.55)),
		ColorSequenceKeypoint.new(0.5, c),
		ColorSequenceKeypoint.new(1, UIKit.lighten(c, 0.55)),
	})
end

---------------------------------------------------------------------------
-- Init: build the persistent layers once
---------------------------------------------------------------------------

function Cutscenes.init(hudRef: any)
	hud = hudRef
	gui = make("ScreenGui", {
		Name = "BrainrotCutscene",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 50,
		Parent = player:WaitForChild("PlayerGui"),
	})

	blackout = make("Frame", {
		Name = "Blackout",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 1,
		Parent = gui,
	})
	-- Subtle vignette so the black never looks flat.
	local vignette = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(30, 12, 60),
		BackgroundTransparency = 0,
		ZIndex = 1,
		Parent = blackout,
	})
	make("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(1, 0.55),
		}),
		Parent = vignette,
	})

	stage = make("Frame", {
		Name = "Stage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = gui,
	})
	fx = make("Frame", {
		Name = "Fx",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 8,
		Parent = gui,
	})
	flash = make("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		ZIndex = 30,
		Parent = gui,
	})
	letterTop = make("Frame", {
		Size = UDim2.fromScale(1, 0.12),
		Position = UDim2.fromScale(0, -0.12),
		BackgroundColor3 = Color3.new(0, 0, 0),
		ZIndex = 25,
		Parent = gui,
	})
	letterBottom = make("Frame", {
		Size = UDim2.fromScale(1, 0.12),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		ZIndex = 25,
		Parent = gui,
	})

	Cutscenes._buildCard()
	Cutscenes._buildReveal()
end

-- The spin / result card (center, slightly above the roll bar).
function Cutscenes._buildCard()
	cardGroup = make("CanvasGroup", {
		Name = "ResultCard",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.fromOffset(500, 150),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 12,
		Parent = gui,
	})
	cardScale = make("UIScale", { Scale = 1, Parent = cardGroup })
	local holder, surface = UIKit.card(cardGroup, UDim2.fromOffset(460, 112), UDim2.fromScale(0.5, 0.5))
	holder.ZIndex = 12
	surface.BackgroundColor3 = WHITE
	UIKit.gradient(surface, Color3.fromRGB(38, 32, 64), Color3.fromRGB(16, 12, 30), 90)
	cardStroke = UIKit.stroke(surface, WHITE, 2.5, 0.2)
	UIKit.sheen(surface)

	cardName = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 12),
		Size = UDim2.new(1, 0, 0, 50),
		Font = UIKit.FONT_DISPLAY,
		Text = "",
		TextScaled = true,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = surface,
	})
	make("UITextSizeConstraint", { MaxTextSize = 42, Parent = cardName })
	make("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), Parent = cardName })
	cardNameGradient = make("UIGradient", { Parent = cardName })
	UIKit.textStroke(cardName, INK, 3, 0)
	UIKit.flowGradient(cardNameGradient, 1.2)

	cardTier = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 66),
		Size = UDim2.new(0.5, -20, 0, 26),
		Font = UIKit.FONT_DISPLAY,
		Text = "",
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = WHITE,
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(cardTier, INK, 2, 0.1)

	cardOdds = make("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 66),
		Size = UDim2.new(0.5, -20, 0, 26),
		Font = UIKit.FONT_BODY,
		Text = "",
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(225, 220, 255),
		ZIndex = 4,
		Parent = surface,
	})
	UIKit.textStroke(cardOdds, INK, 1.5, 0.2)

	cardBadge = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromOffset(170, 26),
		BackgroundColor3 = WHITE,
		Font = UIKit.FONT_DISPLAY,
		Text = "",
		TextSize = 15,
		TextColor3 = INK,
		Visible = false,
		ZIndex = 20,
		Parent = cardGroup,
	})
	UIKit.round(cardBadge)
	UIKit.stroke(cardBadge, INK, 2, 0.2)

	-- A spinning 3D picture of the Brainrot, above the card.
	cardPortrait = Portrait.new({
		Name = "CardPortrait",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.38, -58),
		Size = UDim2.fromScale(0.2, 0.2),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		ImageTransparency = 1,
		ZIndex = 12,
		Parent = gui,
	})
	make("UISizeConstraint", { MaxSize = Vector2.new(110, 110), Parent = cardPortrait.Viewport })
	cardPortraitScale = make("UIScale", { Scale = 1, Parent = cardPortrait.Viewport })
end

-- The big centered reveal shown on top of the blackout.
function Cutscenes._buildReveal()
	reveal = make("Frame", {
		Name = "Reveal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.9, 0, 0, 220),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 20,
		Parent = gui,
	})
	revealScale = make("UIScale", { Scale = 1, Parent = reveal })

	revealTier = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 40),
		Font = UIKit.FONT_DISPLAY,
		Text = "",
		TextSize = 34,
		TextColor3 = WHITE,
		ZIndex = 21,
		Parent = reveal,
	})
	revealTierGradient = make("UIGradient", { Parent = revealTier })
	UIKit.textStroke(revealTier, INK, 3, 0)

	revealName = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0, 110),
		Font = UIKit.FONT_DISPLAY,
		Text = "",
		TextScaled = true,
		TextColor3 = WHITE,
		ZIndex = 21,
		Parent = reveal,
	})
	make("UITextSizeConstraint", { MaxTextSize = 96, Parent = revealName })
	revealNameGradient = make("UIGradient", { Parent = revealName })
	UIKit.textStroke(revealName, INK, 5, 0)
	UIKit.flowGradient(revealNameGradient, 1.6)

	revealOdds = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 160),
		Size = UDim2.new(1, 0, 0, 40),
		Font = UIKit.FONT_HEAVY,
		Text = "",
		TextSize = 30,
		TextColor3 = WHITE,
		ZIndex = 21,
		Parent = reveal,
	})
	UIKit.textStroke(revealOdds, INK, 3, 0.1)

	-- Big spinning 3D picture above the name.
	-- Sized when shown, to the room above the text (see showReveal).
	revealPortrait = Portrait.new({
		Name = "RevealPortrait",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.5, -116),
		Size = UDim2.fromOffset(200, 200),
		ImageTransparency = 1,
		Visible = false,
		ZIndex = 21,
		Parent = gui,
	})
end

---------------------------------------------------------------------------
-- Result card
---------------------------------------------------------------------------

-- While a window (inventory, settings, store, forge) is open, results show as a
-- small card at the top of the screen instead of over the window.
local COMPACT_SCALE = 0.62
local cardBase = 1

local function placeCard(compact: boolean)
	cardBase = if compact then COMPACT_SCALE else 1
	cardGroup.AnchorPoint = if compact then Vector2.new(0.5, 0) else Vector2.new(0.5, 0.5)
	cardGroup.Position = if compact then UDim2.new(0.5, 0, 0, 2) else UDim2.fromScale(0.5, 0.38)
end

local function setCardItem(item: Brainrot, hidden: boolean?)
	local tier = tierInfo(item)
	if hidden then
		cardName.Text = "? ? ?"
		cardTier.Text = ""
		cardOdds.Text = ""
	else
		cardName.Text = item.Name
		cardTier.Text = string.upper(tier.Name)
		cardOdds.Text = BrainrotData.formatOdds(item.Rarity)
	end
	cardNameGradient.Color = nameGradientFor(item)
	cardTier.TextColor3 = tier.Color
	cardStroke.Color = item.StarColor
end

local function showCard()
	cardToken += 1
	cardGroup.GroupTransparency = 0
	cardBadge.Visible = false
	cardPortrait.Viewport.ImageTransparency = 1
end

local function hideCardLater(delay: number)
	cardToken += 1
	local token = cardToken
	task.delay(delay, function()
		if token == cardToken then
			tween(cardGroup, 0.4, { GroupTransparency = 1 })
			tween(cardScale, 0.4, { Scale = 0.92 * cardBase })
			tween(cardPortrait.Viewport, 0.4, { ImageTransparency = 1 })
		end
	end)
end

local function badgeFor(result: any, item: Brainrot): (string?, Color3?)
	if result.Outcome == "StorageFull" then
		local sold = if type(result.Sold) == "number" and result.Sold > 0 then " - SOLD $" .. tostring(result.Sold) else ""
		return "STORAGE FULL" .. sold, Color3.fromHex("FF5A5A")
	elseif result.Outcome == "Skipped" then
		local sold = if type(result.Sold) == "number" and result.Sold > 0 then " +$" .. tostring(result.Sold) else ""
		return "AUTO-DELETED" .. sold, Color3.fromHex("A9A3C9")
	elseif result.Equipped then
		return "EQUIPPED!", Color3.fromHex("5CFF9D")
	elseif result.Bonus then
		return "BONUS ROLL", Color3.fromHex("FFE36B")
	elseif item.NativeBiome and item.NativeBiome == result.Biome then
		return "NATIVE BIOME", BrainrotData.Biomes[item.NativeBiome].Tint
	end
	return nil, nil
end

local function finalizeCard(item: Brainrot, result: any, hold: number)
	showCard()
	setCardItem(item)
	cardScale.Scale = 1.25 * cardBase
	tween(cardScale, 0.45, { Scale = cardBase }, Enum.EasingStyle.Back)
	cardPortrait:set(item)
	cardPortrait.Viewport.ImageTransparency = 0
	cardPortraitScale.Scale = 0.4
	tween(cardPortraitScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	local badgeText, badgeColor = badgeFor(result, item)
	if badgeText and badgeColor then
		cardBadge.Text = badgeText
		cardBadge.BackgroundColor3 = badgeColor
		cardBadge.Visible = true
		cardBadge.Size = UDim2.fromOffset(0, 26)
		tween(cardBadge, 0.35, { Size = UDim2.fromOffset(170, 26) }, Enum.EasingStyle.Back)
	end
	hideCardLater(hold)
end

---------------------------------------------------------------------------
-- Sol's-style spin
---------------------------------------------------------------------------

local function spin(final: Brainrot, duration: number, hideFinal: boolean)
	showCard()
	cardScale.Scale = 0.7 * cardBase
	tween(cardScale, 0.3, { Scale = cardBase }, Enum.EasingStyle.Back)

	local elapsed = 0
	local interval = 0.035
	local nameScale = cardName:FindFirstChildOfClass("UIScale") or make("UIScale", { Parent = cardName })
	while elapsed < duration - 0.3 do
		-- Show names weighted like a real roll so the spin "feels" honest.
		local pick = RNG.roll(1, nil, function()
			return math.random()
		end)
		setCardItem(pick)
		UIKit.punch(nameScale, 0.08, math.min(interval, 0.2))
		playSound(SOUNDS.Tick, 0.25, 1 + elapsed * 0.15)
		task.wait(interval)
		elapsed += interval
		interval = math.min(interval * 1.13, 0.32)
	end
	setCardItem(final, hideFinal)
	if hideFinal then
		-- Something big is coming: the card glows in the star's colour and swells.
		tween(cardStroke, 0.25, { Thickness = 6, Transparency = 0 })
		tween(cardScale, 0.3, { Scale = 1.15 * cardBase }, Enum.EasingStyle.Back)
	end
	task.wait(0.3)
end

---------------------------------------------------------------------------
-- The star
---------------------------------------------------------------------------

type Star = {
	Holder: any,
	Scale: UIScale,
	Rays: { any },
	Glows: { any },
	Core: any,
}

-- points: 4 or 8. size: pixels across.
local function buildStar(parent: Instance, color: Color3, points: number, size: number, zIndex: number): Star
	local holder = make("Frame", {
		Name = "Star",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		Parent = parent,
	})
	local scale = make("UIScale", { Scale = 0, Parent = holder })

	-- Layered glow discs fake a radial bloom.
	local glows = {}
	for i = 1, 4 do
		local disc = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.18 + i * 0.16, 0.18 + i * 0.16),
			BackgroundColor3 = if i == 1 then UIKit.lighten(color, 0.5) else color,
			BackgroundTransparency = 0.45 + i * 0.12,
			ZIndex = zIndex,
			Parent = holder,
		})
		UIKit.round(disc)
		table.insert(glows, disc)
	end

	-- Rays: each is a bar through the centre, tapered by a transparency
	-- gradient, so N bars make a 2N-point star. Alternate bars are shorter.
	local rays = {}
	local bars = points // 2
	for i = 0, bars - 1 do
		local long = i % 2 == 0 or points == 4
		local length = if long then 1 else 0.62
		local thickness = if long then 0.075 else 0.05
		for layer = 1, 2 do
			-- Layer 1: coloured body. Layer 2: thin white-hot core line.
			local ray = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(if layer == 1 then thickness else thickness * 0.35, length),
				Rotation = i * (180 / bars),
				BackgroundColor3 = if layer == 1 then color else WHITE,
				ZIndex = zIndex + layer,
				Parent = holder,
			})
			UIKit.round(ray)
			make("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, color),
					ColorSequenceKeypoint.new(0.5, WHITE),
					ColorSequenceKeypoint.new(1, color),
				}),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.35, 0.55),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(0.65, 0.55),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Parent = ray,
			})
			table.insert(rays, ray)
		end
	end

	local core = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.14, 0.14),
		BackgroundColor3 = WHITE,
		ZIndex = zIndex + 3,
		Parent = holder,
	})
	UIKit.round(core)
	UIKit.stroke(core, color, 6, 0.25)

	return { Holder = holder, Scale = scale, Rays = rays, Glows = glows, Core = core }
end

-- Bursts the star into spinning shards plus expanding shockwave rings.
local function shatter(color: Color3, shardCount: number, power: number)
	local viewport = workspace.CurrentCamera.ViewportSize
	local reach = math.max(viewport.X, viewport.Y) * 0.6 * power
	for _ = 1, shardCount do
		local angle = math.random() * math.pi * 2
		local distance = rand(0.35, 1) * reach
		local w, h = rand(6, 26), rand(3, 10)
		local shard = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(w, h),
			Rotation = math.deg(angle),
			BackgroundColor3 = if math.random() < 0.35 then WHITE else UIKit.lighten(color, math.random() * 0.4),
			ZIndex = 9,
			Parent = fx,
		})
		local time = rand(0.55, 1.15)
		tween(shard, time, {
			Position = UDim2.new(0.5, math.cos(angle) * distance, 0.5, math.sin(angle) * distance),
			Rotation = shard.Rotation + rand(-540, 540),
			Size = UDim2.fromOffset(w * 0.3, h * 0.3),
			BackgroundTransparency = 1,
		}, Enum.EasingStyle.Quint)
		Debris:AddItem(shard, time + 0.05)
	end
	for i = 1, 2 do
		local ring = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(20, 20),
			BackgroundTransparency = 1,
			ZIndex = 9,
			Parent = fx,
		})
		UIKit.round(ring)
		local stroke = UIKit.stroke(ring, if i == 1 then WHITE else color, 10 - i * 3, 0)
		local size = reach * (1.1 + i * 0.5)
		local time = 0.6 + i * 0.25
		tween(ring, time, { Size = UDim2.fromOffset(size, size) }, Enum.EasingStyle.Quart)
		tween(stroke, time, { Transparency = 1, Thickness = 1 }, Enum.EasingStyle.Quad)
		Debris:AddItem(ring, time + 0.05)
	end
end

local function doFlash(from: number, time: number)
	flash.BackgroundTransparency = from
	tween(flash, time, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
end

-- Screen-space ambient particles themed by the Brainrot's native biome.
local function spawnScreenParticle(item: Brainrot)
	local biome = item.NativeBiome
	local color = item.StarColor
	local size = rand(4, 12)
	local startX = math.random()
	local startY = rand(0.75, 1.1)
	local endX = startX + rand(-0.1, 0.1)
	local endY = startY - rand(0.5, 1.0)
	local square = false
	if biome == "Rave" then
		color = Color3.fromHSV(math.random(), 0.9, 1)
	elseif biome == "Glitch" then
		square = true
		color = if math.random() < 0.5 then Color3.fromHex("00FFB2") else WHITE
		endX = startX
	elseif biome == "OhioFog" then
		size = rand(30, 70)
		color = UIKit.lighten(color, 0.5)
	elseif biome == "GrimaceStorm" then
		-- falling diagonal streaks
		startY = rand(-0.2, 0.2)
		endY = startY + rand(0.8, 1.2)
		endX = startX - 0.25
	elseif biome == "SigmaEclipse" then
		color = if math.random() < 0.5 then Color3.fromHex("FFD36B") else Color3.fromHex("1A1A2E")
	end
	local dot = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(startX, startY),
		Size = if biome == "GrimaceStorm" then UDim2.fromOffset(3, size * 4) else UDim2.fromOffset(size, size),
		Rotation = if biome == "GrimaceStorm" then 15 else 0,
		BackgroundColor3 = color,
		BackgroundTransparency = if biome == "OhioFog" then 0.8 else 0.15,
		ZIndex = 4,
		Parent = fx,
	})
	if not square then
		UIKit.round(dot)
	end
	local time = rand(1.2, 2.4)
	tween(dot, time, { Position = UDim2.fromScale(endX, endY), BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
	Debris:AddItem(dot, time + 0.05)
end

-- A 3D particle burst at the local character (seen by the roller only).
local function burst3D(item: Brainrot, count: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local attachment = make("Attachment", { Parent = root })
	local emitter = make("ParticleEmitter", {
		Texture = SPARKLE_TEXTURE,
		Color = ColorSequence.new(WHITE, item.StarColor),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.3, 1.4),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new(0, 1),
		LightEmission = 1,
		Lifetime = NumberRange.new(0.8, 1.6),
		Speed = NumberRange.new(12, 30),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
		RotSpeed = NumberRange.new(-180, 180),
		Rate = 0,
		Parent = attachment,
	})
	emitter:Emit(count)
	Debris:AddItem(attachment, 2.5)
end

---------------------------------------------------------------------------
-- Reveal
---------------------------------------------------------------------------

local function showReveal(item: Brainrot)
	local tier = tierInfo(item)
	revealTier.Text = string.upper(tier.Name)
	revealTierGradient.Color = ColorSequence.new(tier.Color, tier.GradientTo)
	revealName.Text = item.Name
	revealNameGradient.Color = nameGradientFor(item)
	revealOdds.Text = BrainrotData.formatOdds(item.Rarity)
	revealOdds.TextColor3 = UIKit.lighten(item.StarColor, 0.6)
	reveal.Visible = true
	revealScale.Scale = 1.6
	revealName.TextTransparency = 1
	revealTier.TextTransparency = 1
	revealOdds.TextTransparency = 1
	revealPortrait:set(item)
	local room = math.clamp(gui.AbsoluteSize.Y / 2 - 116 - 8, 0, 200)
	revealPortrait.Viewport.Size = UDim2.fromOffset(room, room)
	revealPortrait.Viewport.Visible = room >= 48
	revealPortrait.Viewport.ImageTransparency = 1
	tween(revealPortrait.Viewport, 0.35, { ImageTransparency = 0 })
	tween(revealScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(revealName, 0.25, { TextTransparency = 0 })
	task.delay(0.15, function()
		tween(revealTier, 0.3, { TextTransparency = 0 })
	end)
	task.delay(0.3, function()
		tween(revealOdds, 0.3, { TextTransparency = 0 })
	end)
end

local function hideReveal(time: number)
	tween(revealName, time, { TextTransparency = 1 })
	tween(revealTier, time, { TextTransparency = 1 })
	tween(revealOdds, time, { TextTransparency = 1 })
	tween(revealPortrait.Viewport, time, { ImageTransparency = 1 })
	tween(revealScale, time, { Scale = 0.9 })
	task.delay(time, function()
		reveal.Visible = false
		revealPortrait.Viewport.Visible = false
	end)
end

---------------------------------------------------------------------------
-- Star sequences
---------------------------------------------------------------------------

type StarOptions = Presentation.StarOptions

local function playStar(item: Brainrot, opts: StarOptions)
	local color = item.StarColor
	local connections: { RBXScriptConnection } = {}

	tween(blackout, Presentation.FADE_IN, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
	tween(cardGroup, 0.25, { GroupTransparency = 1 })
	task.wait(Presentation.FADE_IN)

	-- Glitch tier: chromatic-aberration copies behind the main star.
	local ghosts: { Star } = {}
	if opts.Glitch then
		table.insert(ghosts, buildStar(stage, Color3.fromRGB(255, 30, 60), opts.Points, opts.Size, 5))
		table.insert(ghosts, buildStar(stage, Color3.fromRGB(0, 240, 255), opts.Points, opts.Size, 5))
	end
	-- 8-point tiers get a larger, dim counter-rotating star behind.
	local backStar: Star? = nil
	if opts.Points >= 8 then
		backStar = buildStar(stage, UIKit.darken(color, 0.2), 4, opts.Size * 1.5, 4)
	end
	local star = buildStar(stage, color, opts.Points, opts.Size, 6)

	tween(star.Scale, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)
	for _, ghost in ghosts do
		tween(ghost.Scale, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	if backStar then
		tween(backStar.Scale, 0.8, { Scale = 1 }, Enum.EasingStyle.Quint)
		for _, glow in backStar.Glows do
			glow.BackgroundTransparency = math.min(1, glow.BackgroundTransparency + 0.25)
		end
	end
	playSound(SOUNDS.Riser, 0.5)

	-- Spin + pulse loop. progress goes 0 -> 1 across SpinTime.
	local progress = make("NumberValue", { Value = 0 })
	tween(progress, opts.SpinTime, { Value = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local t = 0
	local particleClock = 0
	local scanlines: { any } = {}
	if opts.Glitch then
		for _ = 1, 7 do
			table.insert(scanlines, make("Frame", {
				Size = UDim2.new(1, 0, 0, 4),
				BackgroundColor3 = WHITE,
				BackgroundTransparency = 1,
				ZIndex = 7,
				Parent = fx,
			}))
		end
	end

	table.insert(connections, RunService.RenderStepped:Connect(function(dt)
		t += dt
		local p = progress.Value
		local speed = lerp(50, 900, p) -- degrees per second
		star.Holder.Rotation += speed * dt
		local pulse = 1 + math.sin(t * lerp(6, 22, p)) * lerp(0.04, 0.12, p)
		star.Holder.Size = UDim2.fromOffset(opts.Size * pulse, opts.Size * pulse)
		for i, glow in star.Glows do
			glow.BackgroundTransparency = math.clamp(0.45 + i * 0.12 - math.sin(t * 10 + i) * 0.08 * (1 + p), 0, 1)
		end
		if backStar then
			backStar.Holder.Rotation -= speed * 0.35 * dt
		end

		-- UI shake grows with progress
		if opts.Shake then
			local amount = p * p * 14
			stage.Position = UDim2.fromOffset(rand(-amount, amount), rand(-amount, amount))
		end

		if opts.Particles then
			particleClock += dt
			local every = lerp(0.08, 0.02, p)
			while particleClock >= every do
				particleClock -= every
				spawnScreenParticle(item)
			end
		end

		if opts.Glitch then
			for i, ghost in ghosts do
				ghost.Holder.Rotation = star.Holder.Rotation
				ghost.Holder.Size = star.Holder.Size
				local jump = if math.random() < 0.15 + p * 0.3 then rand(6, 26) * (1 + p) else 3
				local dir = if i == 1 then -1 else 1
				ghost.Holder.Position = UDim2.new(0.5, dir * jump, 0.5, rand(-jump, jump) * 0.4)
			end
			if math.random() < 0.05 + p * 0.15 then
				star.Holder.Position = UDim2.new(0.5, rand(-40, 40) * p, 0.5, rand(-25, 25) * p)
			else
				star.Holder.Position = UDim2.fromScale(0.5, 0.5)
			end
			for _, line in scanlines do
				if math.random() < 0.25 then
					line.Position = UDim2.fromScale(0, math.random())
					line.Size = UDim2.new(1, 0, 0, rand(2, 14))
					line.BackgroundColor3 = if math.random() < 0.5 then color else WHITE
					line.BackgroundTransparency = rand(0.3, 0.9)
				else
					line.BackgroundTransparency = 1
				end
			end
		end
	end))

	if opts.Shake then
		UIKit.setAmbientShake("StarCutscene", 0.02)
		task.delay(opts.SpinTime * 0.5, function()
			UIKit.setAmbientShake("StarCutscene", 0.06)
		end)
	end
	if opts.Glitch then
		playSound(SOUNDS.Glitch, 0.5)
	end

	task.wait(opts.SpinTime)

	-- Inhale: the star shrinks and brightens for a beat before the drop.
	tween(star.Scale, Presentation.INHALE, { Scale = 0.72 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(star.Core, Presentation.INHALE, { Size = UDim2.fromScale(0.3, 0.3) })
	task.wait(Presentation.INHALE)

	-- Bass drop + shatter
	for _, connection in connections do
		connection:Disconnect()
	end
	UIKit.setAmbientShake("StarCutscene", 0)
	stage.Position = UDim2.fromOffset(0, 0)
	playSound(SOUNDS.BassDrop, 0.9)
	playSound(SOUNDS.Shatter, 0.7)
	doFlash(0, if opts.Glitch then 0.9 else 0.55)
	UIKit.shake(if opts.Shake then 0.9 else 0.35, 0.7)
	shatter(color, opts.Shards, 1)
	if opts.Glitch then
		task.delay(0.22, function()
			shatter(WHITE, opts.Shards // 2, 1.4)
			doFlash(0.3, 0.4)
		end)
	end
	if opts.Points >= 8 then
		burst3D(item, 120)
	end

	star.Holder:Destroy()
	for _, ghost in ghosts do
		ghost.Holder:Destroy()
	end
	if backStar then
		backStar.Holder:Destroy()
	end
	for _, line in scanlines do
		line:Destroy()
	end
	progress:Destroy()

	showReveal(item)
	playSound(SOUNDS.RareReveal, 0.8)
	task.wait(opts.RevealHold)

	hideReveal(Presentation.FADE_OUT)
	tween(blackout, Presentation.FADE_OUT, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	task.wait(Presentation.FADE_OUT)
end

---------------------------------------------------------------------------
-- Global-tier cinematic camera (stage 1)
---------------------------------------------------------------------------

local function cinematicCamera(item: Brainrot, duration: number): () -> ()
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?

	-- Letterbox in
	tween(letterTop, 0.6, { Position = UDim2.fromScale(0, 0) })
	tween(letterBottom, 0.6, { Position = UDim2.fromScale(0, 0.88) })

	-- World grade: desaturate and tint toward the Brainrot's colour.
	local grade = make("ColorCorrectionEffect", { Name = "GlobalCutsceneGrade", Parent = Lighting })
	tween(grade, 1.2, {
		Saturation = -0.65,
		Contrast = 0.25,
		TintColor = WHITE:Lerp(item.StarColor, 0.35),
	})

	local function restore()
		camera.CameraType = Enum.CameraType.Custom
		tween(letterTop, 0.6, { Position = UDim2.fromScale(0, -0.12) })
		tween(letterBottom, 0.6, { Position = UDim2.fromScale(0, 1) })
		tween(grade, 0.8, { Saturation = 0, Contrast = 0, TintColor = WHITE })
		Debris:AddItem(grade, 0.9)
	end

	if not root or not head then
		task.wait(duration)
		return restore
	end

	camera.CameraType = Enum.CameraType.Scriptable
	local base = root.CFrame
	local focus = head.Position

	local function shot(fromOffset: Vector3, toOffset: Vector3, time: number, style: Enum.EasingStyle)
		camera.CFrame = CFrame.lookAt(base:PointToWorldSpace(fromOffset), focus)
		tween(camera, time, { CFrame = CFrame.lookAt(base:PointToWorldSpace(toOffset), focus) }, style, Enum.EasingDirection.InOut)
		task.wait(time)
	end

	local third = duration / 3
	-- 1: low hero angle from the front, slowly rising
	shot(Vector3.new(1.5, -1.8, -9), Vector3.new(0.5, -0.8, -6.5), third, Enum.EasingStyle.Sine)
	burst3D(item, 60)
	UIKit.shake(0.25, 0.4)
	-- 2: sweeping side orbit
	shot(Vector3.new(8, 2, -2), Vector3.new(-2, 2.5, -8), third, Enum.EasingStyle.Quad)
	burst3D(item, 80)
	UIKit.shake(0.35, 0.4)
	-- 3: slam push-in to the face
	shot(Vector3.new(0, 1.6, -9), Vector3.new(0, 1.6, -2.4), third, Enum.EasingStyle.Quint)
	return restore
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------

-- Set by the client bootstrap: true while a window covers the middle of the screen.
Cutscenes.panelOpen = function(): boolean
	return false
end

-- Plays the full presentation for one roll result. Yields until finished.
function Cutscenes.play(result: any, forceQuick: boolean?)
	local item = BrainrotData.ById[result.Id]
	if not item then
		return
	end
	local quick = result.Quick or forceQuick == true
	local kind = item.Cutscene

	-- A window is open (e.g. changing settings while Auto Roll runs): just a
	-- small card up top. Only the rarest pulls still get their full cutscene.
	local compact = Cutscenes.panelOpen() and kind ~= "Global"
	placeCard(compact)
	if compact then
		finalizeCard(item, result, 1.2)
		return
	end

	if kind == "None" then
		if quick then
			finalizeCard(item, result, 1.0)
			return
		end
		spin(item, Presentation.spinTime(result.Fast == true), false)
		playSound(SOUNDS.Reveal, 0.6)
		finalizeCard(item, result, 1.4)
		return
	end

	-- Star tiers: optional spin teaser, then the cutscene.
	if not quick then
		spin(item, Presentation.spinTime(result.Fast == true), true)
	end
	hud:setVisible(false)

	local options = Presentation.Stars[kind]
	if kind == "Global" then
		local music = playSound(SOUNDS.GlobalTheme, 0.8)
		local restore = cinematicCamera(item, options.CameraTime)
		restore()
		playStar(item, options)
		if music then
			tween(music, 1.5, { Volume = 0 })
			Debris:AddItem(music, 1.6)
		end
	else
		playStar(item, options)
	end

	hud:setVisible(true)
	finalizeCard(item, result, 2.0)
end

-- Exposed for the Studio visual checks (src/client/Dev).
Cutscenes._test = {
	SOUNDS = SOUNDS,
	buildStar = buildStar,
	getCardName = function()
		return cardName
	end,
	getBlackout = function()
		return blackout
	end,
	isRevealVisible = function(): boolean
		return reveal.Visible
	end,
	nameGradientFor = nameGradientFor,
	getResultCard = function()
		return cardGroup
	end,
	getRevealName = function()
		return revealName
	end,
	getCardPortrait = function(): Portrait.Portrait
		return cardPortrait
	end,
	getRevealPortrait = function(): Portrait.Portrait
		return revealPortrait
	end,
}

return Cutscenes
