--!strict
--[[
	DevChecks (server, Studio only)
	When you press Play in Studio, runs:
	  - the shared logic specs (tests/specs: roster, RNG, timings, colours)
	  - the RollService integration checks (tests/studio) against your player
	and prints a pass/fail report to the Output window. Results are also
	sent to your client's dev panel. The client can ask for a re-run.
	Does nothing in live servers.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

if not RunService:IsStudio() then
	return
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DevConfig = require(Shared:WaitForChild("DevConfig"))
local TestKit = require(Shared:WaitForChild("TestKit"))

local Server = script.Parent
local RollService = require(Server:WaitForChild("Services"):WaitForChild("RollService"))
local GamepassService = require(Server:WaitForChild("Services"):WaitForChild("GamepassService"))
local MapService = require(Server:WaitForChild("Services"):WaitForChild("MapService"))
local ForgeService = require(Server:WaitForChild("Services"):WaitForChild("ForgeService"))
local MaterialService = require(Server:WaitForChild("Services"):WaitForChild("MaterialService"))
local RewardsService = require(Server:WaitForChild("Services"):WaitForChild("RewardsService"))
local RateLimit = require(Server:WaitForChild("Util"):WaitForChild("RateLimit"))

local Tests = ServerStorage:WaitForChild("Tests")

-- Studio-only remote so the dev panel can trigger a re-run and see results.
local devRemote = Instance.new("RemoteEvent")
devRemote.Name = "DevChecks"
devRemote.Parent = ReplicatedStorage:WaitForChild("Remotes")

local running = false

local function runAll(player: Player): TestKit.Results
	local results = TestKit.newResults()
	local deps = {
		BrainrotData = require(Shared:WaitForChild("BrainrotData")),
		RNG = require(Shared:WaitForChild("RNG")),
		Presentation = require(Shared:WaitForChild("Presentation")),
		ColorUtil = require(Shared:WaitForChild("ColorUtil")),
		Gamepasses = require(Shared:WaitForChild("Gamepasses")),
		MapLayout = require(Shared:WaitForChild("MapLayout")),
		FigureStyle = require(Shared:WaitForChild("FigureStyle")),
		BrainrotLooks = require(Shared:WaitForChild("BrainrotLooks")),
		Forge = require(Shared:WaitForChild("Forge")),
		Materials = require(Shared:WaitForChild("Materials")),
		Storage = require(Shared:WaitForChild("Storage")),
		SaveData = require(Shared:WaitForChild("SaveData")),
		Rewards = require(Shared:WaitForChild("Rewards")),
		RewardsService = RewardsService,
		RollService = RollService,
		GamepassService = GamepassService,
		MapService = MapService,
		ForgeService = ForgeService,
		MaterialService = MaterialService,
		RateLimit = RateLimit,
		ReplicatedStorage = ReplicatedStorage,
		Player = player,
	}
	for _, folderName in { "specs", "studio" } do
		local folder = Tests:FindFirstChild(folderName)
		if folder then
			for _, module in folder:GetChildren() do
				if module:IsA("ModuleScript") then
					TestKit.run(module.Name, require(module) :: any, deps, results)
				end
			end
		end
	end
	return results
end

local function runFor(player: Player)
	if running then
		return
	end
	running = true
	local ok, results = pcall(runAll, player)
	running = false
	if not ok then
		warn("[DevChecks] server checks crashed:", results)
		return
	end
	local report = TestKit.format("[DevChecks] Server", results)
	if results.Failed > 0 then
		warn(report)
	else
		print(report)
	end
	devRemote:FireClient(player, {
		Passed = results.Passed,
		Failed = results.Failed,
		Failures = results.Failures,
	})
end

devRemote.OnServerEvent:Connect(function(player, action: unknown)
	if action == "Run" then
		runFor(player)
	end
end)

if DevConfig.RunChecksOnPlay then
	local function onPlayer(player: Player)
		-- Let the character spawn so equip/attribute checks have a body.
		if not player.Character then
			player.CharacterAdded:Wait()
		end
		task.wait(1)
		runFor(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end
