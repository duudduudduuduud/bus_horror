--!strict
-- Lune test runner providing AGENTS.md global test helpers:
-- describe, it, assertEqual, assertTrue, assertFalse, assertNil, assertNotNil

local fs = require("@lune/fs")
local process = require("@lune/process")

local totalTests = 0
local passedTests = 0
local failedTests = 0

local env: { [string]: any } = (getfenv and getfenv()) or _G

env.describe = function(suiteName: string, fn: () -> ())
	print(`\n--- Suite: {suiteName} ---`)
	fn()
end

env.it = function(testName: string, fn: () -> ())
	totalTests += 1
	local ok, err = pcall(fn)
	if ok then
		passedTests += 1
		print(`  [PASS] {testName}`)
	else
		failedTests += 1
		print(`  [FAIL] {testName}: {tostring(err)}`)
	end
end

env.assertEqual = function(actual: any, expected: any, msg: string?)
	if actual ~= expected then
		error(`{msg or "Assertion failed"} (Expected {tostring(expected)}, got {tostring(actual)})`, 2)
	end
end

env.assertTrue = function(val: any, msg: string?)
	if not val then
		error(msg or `Expected truthy value, got {tostring(val)}`, 2)
	end
end

env.assertFalse = function(val: any, msg: string?)
	if val then
		error(msg or `Expected falsy value, got {tostring(val)}`, 2)
	end
end

env.assertNil = function(val: any, msg: string?)
	if val ~= nil then
		error(msg or `Expected nil, got {tostring(val)}`, 2)
	end
end

env.assertNotNil = function(val: any, msg: string?)
	if val == nil then
		error(msg or "Expected non-nil value", 2)
	end
end

local function collectSpecs(dir: string, out: { string })
	if not fs.isDir(dir) then
		return
	end
	local entries = fs.readDir(dir)
	table.sort(entries)
	for _, entry in entries do
		local fullPath = `{dir}/{entry}`
		if fs.isDir(fullPath) then
			collectSpecs(fullPath, out)
		elseif string.match(entry, "%.spec%.luau$") then
			table.insert(out, fullPath)
		end
	end
end

local specFiles: { string } = {}
collectSpecs("tests", specFiles)

for _, specPath in specFiles do
	local requirePath = "../" .. string.gsub(specPath, "%.luau$", "")
	local req: any = require
	req(requirePath)
end

print(
	string.format(
		"\n==================================\nTOTAL: %d | PASSED: %d | FAILED: %d\n==================================",
		totalTests,
		passedTests,
		failedTests
	)
)

if failedTests > 0 then
	process.exit(1)
end
