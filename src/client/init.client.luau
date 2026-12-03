--!strict
-- Client bootstrap: HUD, cutscenes, auras, announcements.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Announcer = require(script:WaitForChild("Announcer"))
local AuraRenderer = require(script:WaitForChild("AuraRenderer"))
local Cutscenes = require(script:WaitForChild("Cutscenes"))
local RollHUD = require(script:WaitForChild("RollHUD"))

local remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder

local hud = RollHUD.new(remotes)
Cutscenes.init(hud)
Announcer.init(remotes)
AuraRenderer.start()

;(remotes:WaitForChild("StateSync") :: RemoteEvent).OnClientEvent:Connect(function(state)
	hud:applyState(state)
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
