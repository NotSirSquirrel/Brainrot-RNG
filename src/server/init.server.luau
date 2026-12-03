--!strict
-- Server bootstrap. Each service is a ModuleScript under Services/.

local Services = script:WaitForChild("Services")

local BiomeService = require(Services:WaitForChild("BiomeService"))
local RollService = require(Services:WaitForChild("RollService"))

BiomeService.start()
RollService.start()
