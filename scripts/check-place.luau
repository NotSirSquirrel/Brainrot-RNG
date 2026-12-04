--[[
	Checks the built place file: there must be ground to stand on and a spawn
	above it, or players fall into the void and die on join.

	    rojo build default.project.json --output BrainrotRNG.rbxlx
	    lune run scripts/check-place.luau BrainrotRNG.rbxlx
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local path = process.args[1] or "BrainrotRNG.rbxlx"
local game = roblox.deserializePlace(fs.readFile(path))
local workspace = game:GetService("Workspace")

local failures = {}
local function check(ok: boolean, message: string)
	if not ok then
		table.insert(failures, message)
	end
end

local baseplate = workspace:FindFirstChild("Baseplate")
local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
check(baseplate ~= nil, "Workspace has no Baseplate: players fall into the void")
check(spawn ~= nil, "Workspace has no SpawnLocation")
if baseplate and spawn then
	check(baseplate.Anchored == true, "Baseplate isn't anchored: it falls away")
	check(spawn.Anchored == true, "SpawnLocation isn't anchored")
	local groundTop = baseplate.Position.Y + baseplate.Size.Y / 2
	local spawnBottom = spawn.Position.Y - spawn.Size.Y / 2
	check(math.abs(spawnBottom - groundTop) < 0.01, "SpawnLocation isn't sitting on the Baseplate")
	check(groundTop > workspace.FallenPartsDestroyHeight + 50, "ground is too close to the kill height")
end
for _, service in { "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterPlayer" } do
	check(#game:GetService(service):GetChildren() > 0, service .. " is empty: scripts didn't build in")
end

if #failures > 0 then
	for _, message in failures do
		print("FAIL: " .. message)
	end
	process.exit(1)
end
print("Place check passed: ground, spawn and scripts are in place.")
