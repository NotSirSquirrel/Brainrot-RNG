--[[
	Runs tests/specs/*.spec.luau outside Roblox, with Lune (https://lune-org.github.io).

	    lune run scripts/run-tests.luau

	The shared modules expect Roblox's `script.Parent` and `require(instance)`,
	so this builds a tiny fake tree for src/shared and loads each module with
	Lune's Roblox datatypes (Color3 etc). Exits with code 1 if anything fails.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

type FakeScript = { Name: string, Path: string, Parent: any }

local cache: { [FakeScript]: any } = {}
local fakeRequire: (target: any) -> any

local function environment(script: FakeScript?): { [string]: any }
	return {
		script = script,
		require = function(target)
			return fakeRequire(target)
		end,
		-- Roblox datatypes used by the shared modules and specs
		Color3 = roblox.Color3,
		Vector2 = roblox.Vector2,
		Vector3 = roblox.Vector3,
		-- Luau standard library
		math = math,
		string = string,
		table = table,
		bit32 = bit32,
		utf8 = utf8,
		os = os,
		typeof = typeof,
		type = type,
		pairs = pairs,
		ipairs = ipairs,
		next = next,
		select = select,
		tostring = tostring,
		tonumber = tonumber,
		assert = assert,
		error = error,
		pcall = pcall,
		xpcall = xpcall,
		setmetatable = setmetatable,
		getmetatable = getmetatable,
		rawget = rawget,
		rawset = rawset,
		rawequal = rawequal,
		print = print,
		warn = function(...)
			print("[warn]", ...)
		end,
	}
end

local function load(path: string, script: FakeScript?): any
	local chunk = luau.load(fs.readFile(path), {
		debugName = path,
		environment = environment(script),
	})
	return chunk()
end

fakeRequire = function(target: any): any
	if type(target) ~= "table" or type(target.Path) ~= "string" then
		error("run-tests: unsupported require target " .. tostring(target), 2)
	end
	if cache[target] == nil then
		cache[target] = load(target.Path, target)
	end
	return cache[target]
end

-- Fake ReplicatedStorage.Shared: every src/shared/*.luau becomes a child.
local shared: { [string]: any } = {}
for _, file in fs.readDir("src/shared") do
	local name = string.match(file, "^(.+)%.luau$")
	if name then
		shared[name] = { Name = name, Path = "src/shared/" .. file, Parent = shared }
	end
end

local TestKit = fakeRequire(shared.TestKit)
local deps = {
	BrainrotData = fakeRequire(shared.BrainrotData),
	RNG = fakeRequire(shared.RNG),
	Presentation = fakeRequire(shared.Presentation),
	ColorUtil = fakeRequire(shared.ColorUtil),
	Gamepasses = fakeRequire(shared.Gamepasses),
	MapLayout = fakeRequire(shared.MapLayout),
	FigureStyle = fakeRequire(shared.FigureStyle),
	BrainrotLooks = fakeRequire(shared.BrainrotLooks),
	Forge = fakeRequire(shared.Forge),
	Materials = fakeRequire(shared.Materials),
	Storage = fakeRequire(shared.Storage),
	SaveData = fakeRequire(shared.SaveData),
	Rewards = fakeRequire(shared.Rewards),
}

local results = TestKit.newResults()
local specFiles = fs.readDir("tests/specs")
table.sort(specFiles)
for _, file in specFiles do
	local name = string.match(file, "^(.+)%.spec%.luau$")
	if name then
		local spec = load("tests/specs/" .. file, nil)
		TestKit.run(name, spec, deps, results)
	end
end

print(TestKit.format("Logic checks", results))
if results.Failed > 0 then
	process.exit(1)
end
