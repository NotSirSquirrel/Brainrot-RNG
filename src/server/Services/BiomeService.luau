--!strict
--[[
	BiomeService
	Server-owned weather. Every 10-15 minutes the biome shifts to a different
	one, chosen by BiomeInfo.ChooseWeight. The current biome is replicated as
	ReplicatedStorage attributes so every client can tint lighting / UI:
	  Biome        -> BiomeName
	  BiomeEndsAt  -> workspace:GetServerTimeNow() timestamp of the next shift
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BrainrotData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BrainrotData"))

type BiomeName = BrainrotData.BiomeName

local MIN_DURATION = 10 * 60
local MAX_DURATION = 15 * 60

local BiomeService = {}

local rng = Random.new()
local current: BiomeName = "Normal"
local changedEvent = Instance.new("BindableEvent")
BiomeService.Changed = changedEvent.Event -- (newBiome: BiomeName)

function BiomeService.get(): BiomeName
	return current
end

function BiomeService.set(name: BiomeName, duration: number)
	current = name
	ReplicatedStorage:SetAttribute("Biome", name)
	ReplicatedStorage:SetAttribute("BiomeEndsAt", workspace:GetServerTimeNow() + duration)
	changedEvent:Fire(name)
end

local function pickNext(): BiomeName
	local total = 0
	local order: { BiomeName } = BrainrotData.BiomeOrder
	for _, name in order do
		if name ~= current then
			total += BrainrotData.Biomes[name].ChooseWeight
		end
	end
	local target = rng:NextNumber() * total
	for _, name in order do
		if name ~= current then
			target -= BrainrotData.Biomes[name].ChooseWeight
			if target < 0 then
				return name
			end
		end
	end
	return "Normal"
end

function BiomeService.start()
	BiomeService.set("Normal", rng:NextNumber(MIN_DURATION, MAX_DURATION))
	task.spawn(function()
		while true do
			local endsAt = ReplicatedStorage:GetAttribute("BiomeEndsAt") :: number
			task.wait(math.max(1, endsAt - workspace:GetServerTimeNow()))
			BiomeService.set(pickNext(), rng:NextNumber(MIN_DURATION, MAX_DURATION))
		end
	end)
end

return BiomeService
