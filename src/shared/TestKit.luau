--!strict
--[[
	TestKit
	A tiny, dependency-free test runner that works in three places:
	  - Lune on GitHub Actions / your machine (scripts/run-tests.luau)
	  - Roblox Studio server (DevChecks)
	  - Roblox Studio client (visual checks)

	A spec is a function(t: Context, deps: any). Inside:
	  t.describe("group", function() ... end)
	  t.it("does a thing", function() t.eq(actual, expected) end)
	  t.note("message")   -- informational line, never fails
]]

export type Failure = { Name: string, Message: string }
export type Results = { Passed: number, Failed: number, Failures: { Failure }, Notes: { string } }

export type Context = {
	describe: (name: string, body: () -> ()) -> (),
	it: (name: string, body: () -> ()) -> (),
	check: (condition: any, message: string?) -> (),
	eq: (actual: any, expected: any, message: string?) -> (),
	near: (actual: number, expected: number, tolerance: number, message: string?) -> (),
	note: (message: string) -> (),
}

local TestKit = {}

local FAIL_TAG = "__TestKitFailure__"

local function describeValue(value: any): string
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

local function fail(message: string)
	error({ [FAIL_TAG] = true, Message = message }, 0)
end

function TestKit.newResults(): Results
	return { Passed = 0, Failed = 0, Failures = {}, Notes = {} }
end

function TestKit.run(specName: string, spec: (Context, any) -> (), deps: any, results: Results?): Results
	local out = results or TestKit.newResults()
	local prefix: { string } = { specName }

	local ctx: Context
	ctx = {
		describe = function(name, body)
			table.insert(prefix, name)
			body()
			table.remove(prefix)
		end,
		it = function(name, body)
			local fullName = table.concat(prefix, " > ") .. " > " .. name
			local ok, err = pcall(function(): any
				body()
				return nil
			end)
			if ok then
				out.Passed += 1
			else
				out.Failed += 1
				local message = if type(err) == "table" and err[FAIL_TAG] then err.Message else tostring(err)
				table.insert(out.Failures, { Name = fullName, Message = message })
			end
		end,
		check = function(condition, message)
			if not condition then
				fail(message or "expected condition to be true")
			end
		end,
		eq = function(actual, expected, message)
			if actual ~= expected then
				fail(string.format(
					"%sexpected %s, got %s",
					if message then message .. ": " else "",
					describeValue(expected),
					describeValue(actual)
				))
			end
		end,
		near = function(actual, expected, tolerance, message)
			if actual ~= actual or math.abs(actual - expected) > tolerance then
				fail(string.format(
					"%sexpected %s ± %s, got %s",
					if message then message .. ": " else "",
					tostring(expected),
					tostring(tolerance),
					tostring(actual)
				))
			end
		end,
		note = function(message)
			table.insert(out.Notes, specName .. ": " .. message)
		end,
	}

	local ok, err = pcall(function(): any
		spec(ctx, deps)
		return nil
	end)
	if not ok then
		out.Failed += 1
		table.insert(out.Failures, { Name = specName .. " (spec crashed)", Message = tostring(err) })
	end
	return out
end

-- Multi-line human-readable report.
function TestKit.format(title: string, results: Results): string
	local lines = {
		string.format("%s: %d passed, %d failed", title, results.Passed, results.Failed),
	}
	for _, failure in results.Failures do
		table.insert(lines, "  FAIL " .. failure.Name)
		table.insert(lines, "       " .. failure.Message)
	end
	for _, note in results.Notes do
		table.insert(lines, "  note " .. note)
	end
	return table.concat(lines, "\n")
end

return TestKit
