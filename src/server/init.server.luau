--!strict
-- Server bootstrap entry point: synchronously wires dependencies via Init, then spawns Start.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local Bootstrap = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("Bootstrap"))
local RemoteRegistry = (require :: any)(sharedFolder:WaitForChild("Network"):WaitForChild("RemoteRegistry"))
local AssetContracts = (require :: any)(sharedFolder:WaitForChild("Config"):WaitForChild("AssetContracts"))

local servicesFolder = script:WaitForChild("Services")
local systemsFolder = script:WaitForChild("Systems")

local serviceEntries = Bootstrap.collectFromFolder(servicesFolder)
local systemEntries = Bootstrap.collectFromFolder(systemsFolder)

local serviceMap: { [string]: any } = {}
local combinedEntries: { any } = {}
for _, entry in serviceEntries do
	serviceMap[entry.name] = entry.module
	table.insert(combinedEntries, entry)
end
for _, entry in systemEntries do
	serviceMap[entry.name] = entry.module
	table.insert(combinedEntries, entry)
end

AssetContracts.ensurePlaceholderRegistry(ReplicatedStorage, game:GetService("SoundService"))

local sharedDeps = {
	GameConfig = (require :: any)(sharedFolder:WaitForChild("Config"):WaitForChild("GameConfig")),
	AssetContracts = AssetContracts,
	RoundPhase = (require :: any)(sharedFolder:WaitForChild("FSM"):WaitForChild("RoundPhase")),
	VehiclePhase = (require :: any)(sharedFolder:WaitForChild("FSM"):WaitForChild("VehiclePhase")),
	RemoteRegistry = RemoteRegistry,
	RateLimiter = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("RateLimiter")),
	Validate = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("Validate")),
	VehicleKinematics = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("VehicleKinematics")),
	services = serviceMap,
	remotes = RemoteRegistry.ensureServerRemotes(ReplicatedStorage),
}

local report = Bootstrap.run(combinedEntries, sharedDeps)

game:BindToClose(function()
	for _, entry in combinedEntries do
		local mod = entry.module
		if mod and typeof(mod.teardown) == "function" then
			mod:teardown()
		end
	end
end)

print(`[ServerBootstrap] Initialized {#report.initialized} service(s), started {#report.started}`)
