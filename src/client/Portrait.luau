--!strict
--[[
	Portrait
	A spinning 3D picture of a Brainrot in the UI: a ViewportFrame with the
	Brainrot's figure and a camera framed on it. Used on the roll result card
	and in the big reveal.
]]

local RunService = game:GetService("RunService")

local BrainrotFigure = require(script.Parent.BrainrotFigure)
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make

export type Portrait = {
	Viewport: ViewportFrame,
	Camera: Camera,
	Model: Model?,
	ItemId: string?,
	set: (self: Portrait, item: any?) -> (),
	destroy: (self: Portrait) -> (),
}

local Portrait = {}

local SPIN_SPEED = 1.4 -- radians per second
local FOV = 30

function Portrait.new(props: { [string]: any }): Portrait
	local viewport = make("ViewportFrame", {
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 160, 200),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
	})
	for key, value in props do
		(viewport :: any)[key] = value
	end
	local camera = make("Camera", { FieldOfView = FOV, Parent = viewport })
	viewport.CurrentCamera = camera

	local self = {
		Viewport = viewport,
		Camera = camera,
		Model = nil,
		ItemId = nil,
	} :: any

	local angle = 0
	local connection = RunService.RenderStepped:Connect(function(dt: number)
		local model = self.Model
		if model and viewport.Visible then
			angle = (angle + dt * SPIN_SPEED) % (math.pi * 2)
			model:PivotTo(CFrame.Angles(0, math.sin(angle) * 0.6, 0))
		end
	end)

	function self.set(_self: any, item: any?)
		if item and item.Id == self.ItemId then
			return
		end
		if self.Model then
			self.Model:Destroy()
			self.Model = nil
		end
		self.ItemId = nil
		if not item then
			return
		end
		local model = BrainrotFigure.build(item)
		model:PivotTo(CFrame.new())
		model.Parent = viewport
		self.Model = model
		self.ItemId = item.Id
		-- Frame the whole figure, wings and halo included.
		local cframe, size = model:GetBoundingBox()
		local radius = size.Magnitude / 2
		local distance = radius / math.tan(math.rad(FOV / 2)) * 1.05
		local center = cframe.Position
		camera.CFrame = CFrame.lookAt(center + Vector3.new(0, radius * 0.15, -distance), center)
	end

	function self.destroy(_self: any)
		connection:Disconnect()
		viewport:Destroy()
	end

	return self :: Portrait
end

return Portrait
