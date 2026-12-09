--!strict
-- Deterministic module lifecycle orchestrator (Init synchronously before Start).
-- Works cleanly in both Roblox (via ModuleScript Folder discovery) and Lune tests.

local RunTypes = require("../Types/RunTypes")

type LifecycleModule = RunTypes.LifecycleModule

export type LifecycleEntry = {
	name: string,
	module: LifecycleModule,
}

export type BootstrapReport = {
	initialized: { string },
	started: { string },
	modules: { [string]: any },
}

local function setMemoryCategory(name: string)
	local dbg: any = debug
	if dbg and typeof(dbg.setmemorycategory) == "function" then
		dbg.setmemorycategory(name)
	end
end

local function resetMemoryCategory()
	local dbg: any = debug
	if dbg and typeof(dbg.resetmemorycategory) == "function" then
		dbg.resetmemorycategory()
	end
end

local Bootstrap = {}

function Bootstrap.collectFromFolder(folder: Instance): { LifecycleEntry }
	local children = folder:GetChildren()
	local modules: { ModuleScript } = {}
	for _, child in children do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end

	table.sort(modules, function(a, b)
		return a.Name < b.Name
	end)

	local entries: { LifecycleEntry } = table.create(#modules)
	for _, modScript in modules do
		local loaded = (require :: any)(modScript)
		if typeof(loaded) ~= "table" then
			error(`[Bootstrap] Module '{modScript.Name}' must return a table, got {typeof(loaded)}`)
		end
		table.insert(entries, {
			name = modScript.Name,
			module = loaded :: LifecycleModule,
		})
	end

	return entries
end

function Bootstrap.run(entries: { LifecycleEntry }, deps: any?, spawnFn: ((() -> ()) -> ())?): BootstrapReport
	local seen: { [string]: boolean } = {}
	local moduleMap: { [string]: any } = {}
	local initialized: { string } = {}
	local started: { string } = {}

	-- Validate unique entry names upfront before initializing anything.
	for _, entry in entries do
		if entry.name == "" then
			error("[Bootstrap] Lifecycle entry name cannot be empty")
		end
		if seen[entry.name] then
			error(`[Bootstrap] Duplicate module entry '{entry.name}'`)
		end
		seen[entry.name] = true
		moduleMap[entry.name] = entry.module
	end

	-- Phase 1: Synchronous init (must complete without yielding).
	for _, entry in entries do
		local initFn = entry.module.init
		if initFn ~= nil then
			setMemoryCategory(entry.name)
			local co = coroutine.create(function()
				initFn(entry.module, deps)
			end)
			local ok, err = coroutine.resume(co)
			resetMemoryCategory()
			if not ok then
				error(`[Bootstrap] init() failed for '{entry.name}': {tostring(err)}`)
			end
			if coroutine.status(co) ~= "dead" then
				error(`[Bootstrap] init() for '{entry.name}' yielded; init() must be synchronous`)
			end
			table.insert(initialized, entry.name)
		end
	end

	-- Phase 2: Async start (runs only after all modules initialized).
	local launcher = spawnFn or task.spawn
	for _, entry in entries do
		local startFn = entry.module.start
		if startFn ~= nil then
			table.insert(started, entry.name)
			launcher(function()
				setMemoryCategory(entry.name)
				startFn(entry.module)
				resetMemoryCategory()
			end)
		end
	end

	return {
		initialized = initialized,
		started = started,
		modules = moduleMap,
	}
end

function Bootstrap.runFolder(folder: Instance, deps: any?, spawnFn: ((() -> ()) -> ())?): BootstrapReport
	local entries = Bootstrap.collectFromFolder(folder)
	return Bootstrap.run(entries, deps, spawnFn)
end

return Bootstrap
