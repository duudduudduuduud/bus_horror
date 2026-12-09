--!strict
-- Client-side RunController: read-only snapshot subscriber and intent dispatcher.
-- Zero gameplay authority; never mutates RunState locally.

export type RunControllerDeps = {
	RemoteRegistry: any,
	remotes: { [string]: any }?,
}

local RunController = {}

function RunController.new(deps: RunControllerDeps)
	local RemoteRegistry = deps.RemoteRegistry
	local remotes = deps.remotes or {}

	local latestSnapshot: any = nil
	local listeners: { [number]: (snapshot: any) -> () } = {}
	local nextListenerId = 0

	local instance = {}

	local function notifyListeners(snapshot: any)
		local copy: { (snapshot: any) -> () } = {}
		for _, fn in listeners do
			table.insert(copy, fn)
		end
		for _, fn in copy do
			fn(snapshot)
		end
	end

	function instance.setRemotes(_self: any, newRemotes: { [string]: any })
		remotes = newRemotes
	end

	function instance.applySnapshot(_self: any, snapshot: any)
		if typeof(snapshot) ~= "table" then
			return
		end
		latestSnapshot = snapshot
		notifyListeners(snapshot)
	end

	function instance.getSnapshot(_self: any): any?
		return latestSnapshot
	end

	function instance.onSnapshot(_self: any, listener: (snapshot: any) -> ()): () -> ()
		nextListenerId += 1
		local id = nextListenerId
		listeners[id] = listener
		if latestSnapshot ~= nil then
			listener(latestSnapshot)
		end
		return function()
			listeners[id] = nil
		end
	end

	function instance.submitIntent(_self: any, remoteName: string, rawPayload: unknown): (boolean, string?)
		local valid, cleanPayload, err = RemoteRegistry.validatePayload(remoteName, rawPayload)
		if not valid or cleanPayload == nil then
			return false, err or "invalid intent payload"
		end

		local remote = remotes[remoteName]
		if remote == nil or typeof(remote.FireServer) ~= "function" then
			return false, `remote '{remoteName}' not connected`
		end

		remote:FireServer(cleanPayload)
		return true, nil
	end

	function instance.submitStartShift(selfRef: any, mode: string, vehicleId: string): (boolean, string?)
		return selfRef:submitIntent("StartShiftRequest", {
			mode = mode,
			vehicleId = vehicleId,
		})
	end

	function instance.requestSync(selfRef: any): (boolean, string?)
		return selfRef:submitIntent("ClientSyncRequest", {})
	end

	function instance.submitVehicleAction(selfRef: any, action: string): (boolean, string?)
		return selfRef:submitIntent("VehicleActionIntent", {
			action = action,
		})
	end

	function instance.submitDriveInput(selfRef: any, throttle: number, brake: number, steer: number): (boolean, string?)
		return selfRef:submitIntent("VehicleDriveInput", {
			throttle = throttle,
			brake = brake,
			steer = steer,
		})
	end

	function instance.submitCockpitRespond(selfRef: any, npcId: string, answerIndex: number): (boolean, string?)
		return selfRef:submitIntent("CockpitRespondIntent", {
			npcId = npcId,
			answerIndex = answerIndex,
		})
	end

	function instance.submitPuzzleSubmit(
		selfRef: any,
		puzzleId: string,
		submission: { [string]: any }
	): (boolean, string?)
		return selfRef:submitIntent("PuzzleSubmitIntent", {
			puzzleId = puzzleId,
			submission = submission,
		})
	end

	function instance.destroy(_self: any)
		table.clear(listeners)
		latestSnapshot = nil
	end

	return instance
end

local singletonDeps: RunControllerDeps? = nil
local coreInstance: any = nil
local connections: { RBXScriptConnection } = {}

local function resolveClientRemotes(RemoteRegistry: any): { [string]: any }
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	return RemoteRegistry.waitForClientRemotes(nil, ReplicatedStorage) or {}
end

function RunController:init(deps: RunControllerDeps?)
	local resolved: RunControllerDeps
	if deps ~= nil then
		resolved = deps
	else
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
		local RemoteRegistry = (require :: any)(sharedFolder:WaitForChild("Network"):WaitForChild("RemoteRegistry"))
		resolved = {
			RemoteRegistry = RemoteRegistry,
			remotes = nil,
		}
	end
	singletonDeps = resolved
	coreInstance = RunController.new(resolved)
end

function RunController:start()
	assert(coreInstance ~= nil and singletonDeps ~= nil, "RunController:init() must run before :start()")

	if singletonDeps.remotes == nil and typeof(game) == "Instance" then
		local resolvedRemotes = resolveClientRemotes(singletonDeps.RemoteRegistry)
		singletonDeps.remotes = resolvedRemotes
		coreInstance:setRemotes(resolvedRemotes)
	end

	local remotes = singletonDeps.remotes or {}
	local syncRemote = remotes.StateSnapshotSync
	if syncRemote ~= nil and typeof(syncRemote) == "Instance" and syncRemote:IsA("RemoteEvent") then
		table.insert(
			connections,
			syncRemote.OnClientEvent:Connect(function(snapshot: unknown)
				if coreInstance ~= nil then
					coreInstance:applySnapshot(snapshot)
				end
			end)
		)
	end

	coreInstance:requestSync()
end

function RunController:getCore(): any
	return coreInstance
end

function RunController:teardown()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if coreInstance ~= nil then
		coreInstance:destroy()
		coreInstance = nil
	end
end

return RunController
