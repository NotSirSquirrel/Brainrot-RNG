--!strict
--[[
	UIKit
	Small helpers that every client module uses so the whole game shares one
	look: tweens, rounded corners, strokes, gradients, soft drop shadows,
	springy buttons, animated gradients and a single camera-shake mixer.
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local UIKit = {}

UIKit.FONT_DISPLAY = Enum.Font.FredokaOne
UIKit.FONT_BODY = Enum.Font.GothamBold
UIKit.FONT_HEAVY = Enum.Font.GothamBlack

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------

-- make("Frame", { Size = ..., Parent = ... }) -> the new instance (typed any for ergonomics)
function UIKit.make(className: string, props: { [string]: any }?): any
	local instance: any = Instance.new(className)
	local parent = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				instance[key] = value
			end
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

function UIKit.tween(
	instance: Instance,
	time: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?,
	repeatCount: number?,
	reverses: boolean?
): Tween
	local info = TweenInfo.new(
		time,
		style or Enum.EasingStyle.Quint,
		direction or Enum.EasingDirection.Out,
		repeatCount or 0,
		reverses or false
	)
	local tween = TweenService:Create(instance, info, props)
	tween:Play()
	return tween
end

function UIKit.corner(parent: Instance, radius: UDim?): UICorner
	return UIKit.make("UICorner", { CornerRadius = radius or UDim.new(0, 14), Parent = parent })
end

function UIKit.round(parent: Instance): UICorner
	return UIKit.corner(parent, UDim.new(1, 0))
end

function UIKit.stroke(parent: Instance, color: Color3, thickness: number?, transparency: number?): UIStroke
	return UIKit.make("UIStroke", {
		Color = color,
		Thickness = thickness or 2,
		Transparency = transparency or 0,
		ApplyStrokeMode = if parent:IsA("TextLabel") or parent:IsA("TextButton")
			then Enum.ApplyStrokeMode.Contextual
			else Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = parent,
	})
end

-- Text outline (stroke around glyphs rather than the box).
function UIKit.textStroke(label: Instance, color: Color3, thickness: number?, transparency: number?): UIStroke
	return UIKit.make("UIStroke", {
		Color = color,
		Thickness = thickness or 2,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = label,
	})
end

function UIKit.gradient(parent: Instance, from: Color3, to: Color3, rotation: number?): UIGradient
	return UIKit.make("UIGradient", {
		Color = ColorSequence.new(from, to),
		Rotation = rotation or 90,
		Parent = parent,
	})
end

function UIKit.lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

function UIKit.darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

--[[
	card(parent, size, position, anchor)
	Returns holder, surface. The holder carries a three-layer soft drop shadow
	behind the surface. Move/scale the holder; style and fill the surface.
	(Children always draw above their parent, so the shadow has to be a sibling
	of the surface rather than a child.)
]]
function UIKit.card(parent: Instance, size: UDim2, position: UDim2, anchor: Vector2?): (any, any)
	local holder = UIKit.make("Frame", {
		Name = "Card",
		Size = size,
		Position = position,
		AnchorPoint = anchor or Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	UIKit.make("UIScale", { Name = "Scale", Scale = 1, Parent = holder })
	for i = 3, 1, -1 do
		local shadow = UIKit.make("Frame", {
			Name = "Shadow" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 3 + i * 2),
			Size = UDim2.new(1, i * 6, 1, i * 6),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.72 + i * 0.07,
			ZIndex = 0,
			Parent = holder,
		})
		UIKit.corner(shadow, UDim.new(0, 16 + i * 3))
	end
	local surface = UIKit.make("Frame", {
		Name = "Surface",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(24, 22, 36),
		ZIndex = 1,
		Parent = holder,
	})
	UIKit.corner(surface, UDim.new(0, 16))
	return holder, surface
end

-- A soft white sheen across the top half of a surface (glassy look).
function UIKit.sheen(surface: Instance)
	local sheen = UIKit.make("Frame", {
		Name = "Sheen",
		Size = UDim2.fromScale(1, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.82,
		ZIndex = (surface :: any).ZIndex + 1,
		Parent = surface,
	})
	UIKit.corner(sheen, UDim.new(0, 16))
	UIKit.make("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = sheen,
	})
	return sheen
end

---------------------------------------------------------------------------
-- Motion
---------------------------------------------------------------------------

-- Springy hover / press feedback driven by a UIScale.
function UIKit.pressable(button: GuiButton, scale: UIScale)
	button.MouseEnter:Connect(function()
		UIKit.tween(scale, 0.18, { Scale = 1.06 }, Enum.EasingStyle.Back)
	end)
	button.MouseLeave:Connect(function()
		UIKit.tween(scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	button.MouseButton1Down:Connect(function()
		UIKit.tween(scale, 0.08, { Scale = 0.93 }, Enum.EasingStyle.Quad)
	end)
	button.MouseButton1Up:Connect(function()
		UIKit.tween(scale, 0.35, { Scale = 1.04 }, Enum.EasingStyle.Elastic)
	end)
end

-- Quick "pop" punch on a UIScale (e.g. when text changes).
function UIKit.punch(scale: UIScale, amount: number?, time: number?)
	scale.Scale = 1 + (amount or 0.12)
	UIKit.tween(scale, time or 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Slides a UIGradient's Offset back and forth forever; returns a stop function.
function UIKit.flowGradient(gradient: UIGradient, speed: number?): () -> ()
	local t = 0
	local rate = speed or 0.6
	local connection = RunService.RenderStepped:Connect(function(dt: number)
		t += dt * rate
		gradient.Offset = Vector2.new(math.sin(t) * 0.5, 0)
	end)
	return function()
		connection:Disconnect()
	end
end

---------------------------------------------------------------------------
-- Camera shake mixer
-- One RenderStep binding sums every active shake (cutscenes, nearby god
-- auras) and applies it after the default camera has updated.
---------------------------------------------------------------------------

type Shake = { Intensity: number, Duration: number, Elapsed: number }

local shakes: { Shake } = {}
local ambient: { [string]: number } = {}
local shakeBound = false

local function ensureShakeLoop()
	if shakeBound then
		return
	end
	shakeBound = true
	local t = 0
	local lastOffset: CFrame? = nil
	local lastResult: CFrame? = nil
	RunService:BindToRenderStep("BrainrotShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		t += dt
		local camera = workspace.CurrentCamera
		-- If nothing rewrote the camera since last frame (Scriptable camera that
		-- is not tweening), remove last frame's offset so shakes never drift.
		if lastOffset and lastResult and camera.CFrame == lastResult then
			camera.CFrame = lastResult * lastOffset:Inverse()
		end
		lastOffset = nil
		lastResult = nil
		local total = 0
		for i = #shakes, 1, -1 do
			local shake = shakes[i]
			shake.Elapsed += dt
			if shake.Elapsed >= shake.Duration then
				table.remove(shakes, i)
			else
				local fade = 1 - shake.Elapsed / shake.Duration
				total += shake.Intensity * fade * fade
			end
		end
		for _, value in ambient do
			total += value
		end
		if total <= 0.0005 then
			return
		end
		-- Layered sines read as organic rumble; pure noise reads as jitter.
		local x = (math.noise(t * 18, 0.3) + math.sin(t * 47) * 0.25) * total
		local y = (math.noise(0.7, t * 18) + math.sin(t * 53) * 0.25) * total
		local roll = math.noise(t * 9, 4.2) * total * 0.04
		local offset = CFrame.new(x, y, 0) * CFrame.Angles(0, 0, roll)
		camera.CFrame *= offset
		lastOffset = offset
		lastResult = camera.CFrame
	end)
end

-- One-shot shake that decays over `duration`. Intensity is in studs (0.3 = strong).
function UIKit.shake(intensity: number, duration: number)
	ensureShakeLoop()
	table.insert(shakes, { Intensity = intensity, Duration = duration, Elapsed = 0 })
end

-- Continuous shake under a key (0 removes it). Used for god-aura proximity.
function UIKit.setAmbientShake(key: string, intensity: number)
	ensureShakeLoop()
	if intensity > 0 then
		ambient[key] = intensity
	else
		ambient[key] = nil
	end
end

return UIKit
