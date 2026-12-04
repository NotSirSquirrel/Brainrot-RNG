--!strict
-- Server bootstrap. Each service is a ModuleScript under Services/.

local Services = script:WaitForChild("Services")

local BiomeService = require(Services:WaitForChild("BiomeService"))
local ForgeService = require(Services:WaitForChild("ForgeService"))
local GamepassService = require(Services:WaitForChild("GamepassService"))
local MapService = require(Services:WaitForChild("MapService"))
local RollService = require(Services:WaitForChild("RollService"))

BiomeService.start()
GamepassService.start()
RollService.start()
MapService.start()
ForgeService.start()
