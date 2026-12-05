--!strict
-- Server bootstrap. Each service is a ModuleScript under Services/.

local Services = script:WaitForChild("Services")

local BiomeService = require(Services:WaitForChild("BiomeService"))
local DataService = require(Services:WaitForChild("DataService"))
local ForgeService = require(Services:WaitForChild("ForgeService"))
local GamepassService = require(Services:WaitForChild("GamepassService"))
local MapService = require(Services:WaitForChild("MapService"))
local MaterialService = require(Services:WaitForChild("MaterialService"))
local RewardsService = require(Services:WaitForChild("RewardsService"))
local RollService = require(Services:WaitForChild("RollService"))

DataService.start()
BiomeService.start()
GamepassService.start()
RollService.start()
MapService.start()
MaterialService.start()
ForgeService.start()
RewardsService.start()
