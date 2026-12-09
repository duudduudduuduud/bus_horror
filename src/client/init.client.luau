--!strict
-- Client bootstrap entry point: synchronously initializes Controllers & UI stubs, then spawns Start.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local packagesFolder = ReplicatedStorage:WaitForChild("Packages")
local Bootstrap = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("Bootstrap"))
local RemoteRegistry = (require :: any)(sharedFolder:WaitForChild("Network"):WaitForChild("RemoteRegistry"))
local vide = (require :: any)(packagesFolder:WaitForChild("vide"))

local controllersFolder = script:WaitForChild("Controllers")
local uiFolder = script:WaitForChild("UI")

local controllerEntries = Bootstrap.collectFromFolder(controllersFolder)
local uiEntries = Bootstrap.collectFromFolder(uiFolder)

local controllerMap: { [string]: any } = {}
for _, entry in controllerEntries do
	controllerMap[entry.name] = entry.module
end

local combinedEntries: { any } = {}
for _, entry in controllerEntries do
	table.insert(combinedEntries, entry)
end
for _, entry in uiEntries do
	table.insert(combinedEntries, entry)
end

local clientDeps = {
	RemoteRegistry = RemoteRegistry,
	GameConfig = (require :: any)(sharedFolder:WaitForChild("Config"):WaitForChild("GameConfig")),
	AssetContracts = (require :: any)(sharedFolder:WaitForChild("Config"):WaitForChild("AssetContracts")),
	VehicleKinematics = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("VehicleKinematics")),
	VehiclePhase = (require :: any)(sharedFolder:WaitForChild("FSM"):WaitForChild("VehiclePhase")),
	controllers = controllerMap,
	vide = vide,
}

local report = Bootstrap.run(combinedEntries, clientDeps)
print(`[ClientBootstrap] Initialized {#report.initialized} client module(s), started {#report.started}`)
