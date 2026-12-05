--!strict
-- Client bootstrap: HUD, cutscenes, auras + companions, map, announcements (+ Studio checks).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Announcer = require(script:WaitForChild("Announcer"))
local AuraRenderer = require(script:WaitForChild("AuraRenderer"))
local Cutscenes = require(script:WaitForChild("Cutscenes"))
local ForgeUI = require(script:WaitForChild("ForgeUI"))
local MaterialClient = require(script:WaitForChild("MaterialClient"))
local InventoryUI = require(script:WaitForChild("InventoryUI"))
local MapClient = require(script:WaitForChild("MapClient"))
local RewardsUI = require(script:WaitForChild("RewardsUI"))
local RollHUD = require(script:WaitForChild("RollHUD"))
local AmbientLife = require(script:WaitForChild("AmbientLife"))
local BiomeVisuals = require(script:WaitForChild("BiomeVisuals"))
local Store = require(script:WaitForChild("Store"))
local Tags = require(script:WaitForChild("Tags"))

local remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder

local hud = RollHUD.new(remotes)
Cutscenes.init(hud)
Announcer.init(remotes)
AuraRenderer.start()
Store.init()
Tags.start()
MapClient.start(remotes)
MaterialClient.start(remotes)
ForgeUI.start(remotes)
MaterialClient.onChanged(ForgeUI.applyMaterials)
InventoryUI.start(remotes)
RewardsUI.start(remotes)
BiomeVisuals.start()
AmbientLife.start()
hud.OpenInventory = function()
	InventoryUI.open(nil)
end
hud.OpenStore = function(passKey: string?)
	Store.open(passKey)
end
Cutscenes.panelOpen = function(): boolean
	return InventoryUI.isOpen() or Store.isOpen() or ForgeUI.isOpen() or RewardsUI.isOpen()
end

;(remotes:WaitForChild("StateSync") :: RemoteEvent).OnClientEvent:Connect(function(state)
	hud:applyState(state)
	Store.applyState(state)
	ForgeUI.applyState(state)
	InventoryUI.applyState(state)
end)

-- Roll results play one at a time. The server already spaces rolls by their
-- presentation time, so the queue only grows on lag spikes; if it does,
-- plain spins are fast-forwarded so the player catches up.
local queue: { any } = {}
local playing = false

local function pump()
	if playing then
		return
	end
	playing = true
	task.spawn(function()
		while #queue > 0 do
			local result = table.remove(queue, 1)
			hud:onRollResult(result)
			Cutscenes.play(result, #queue >= 2)
		end
		playing = false
	end)
end

;(remotes:WaitForChild("RollResult") :: RemoteEvent).OnClientEvent:Connect(function(result)
	table.insert(queue, result)
	pump()
end)

---------------------------------------------------------------------------
-- Studio only: visual checks + dev panel
---------------------------------------------------------------------------

if RunService:IsStudio() then
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local DevConfig = require(Shared:WaitForChild("DevConfig"))
	local TestKit = require(Shared:WaitForChild("TestKit"))
	local UIKit = require(script:WaitForChild("UIKit"))
	local Dev = script:WaitForChild("Dev")
	local VisualChecks = require(Dev:WaitForChild("VisualChecks"))
	local DevPanel = require(Dev:WaitForChild("DevPanel"))

	local function runClientChecks(full: boolean): TestKit.Results
		return TestKit.run("Visual", VisualChecks :: any, {
			Hud = hud,
			Cutscenes = Cutscenes,
			AuraRenderer = AuraRenderer,
			RollHUD = RollHUD,
			Store = Store,
			MapClient = MapClient,
			ForgeUI = ForgeUI,
			RewardsUI = RewardsUI,
			BiomeVisuals = BiomeVisuals,
			Rewards = require(Shared:WaitForChild("Rewards")),
			Materials = require(Shared:WaitForChild("Materials")),
			InventoryUI = InventoryUI,
			Storage = require(Shared:WaitForChild("Storage")),
			BrainrotLooks = require(Shared:WaitForChild("BrainrotLooks")),
			BrainrotFigure = require(script:WaitForChild("BrainrotFigure")),
			FigureStyle = require(Shared:WaitForChild("FigureStyle")),
			UIKit = UIKit,
			BrainrotData = require(Shared:WaitForChild("BrainrotData")),
			ColorUtil = require(Shared:WaitForChild("ColorUtil")),
			Presentation = require(Shared:WaitForChild("Presentation")),
			Full = full,
		})
	end

	if DevConfig.ShowDevPanel then
		DevPanel.start({ UIKit = UIKit, Cutscenes = Cutscenes, RunClientChecks = runClientChecks })
	end

	if DevConfig.RunChecksOnPlay then
		task.spawn(function()
			task.wait(3) -- let the character and HUD settle
			local results = runClientChecks(false)
			local report = TestKit.format("[DevChecks] Client", results)
			if results.Failed > 0 then
				warn(report)
			else
				print(report)
			end
			local show = DevPanel.showResults
			if DevConfig.ShowDevPanel and show then
				show("Client", results)
			end
		end)
	end
end
