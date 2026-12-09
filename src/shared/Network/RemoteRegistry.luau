--!strict
-- Centralized remote contracts, strict payload schema validation, and Roblox RemoteEvent registry.
-- Never accesses Roblox services at top level so Lune unit tests can require and test contracts directly.

local GameConfig = require("../Config/GameConfig")
local RunTypes = require("../Types/RunTypes")
local Validate = require("../Util/Validate")

type ClientRemoteName = RunTypes.ClientRemoteName
type RemoteDirection = RunTypes.RemoteDirection
type RemoteName = RunTypes.RemoteName
type GameMode = RunTypes.GameMode
type VehicleId = RunTypes.VehicleId
type VehicleAction = RunTypes.VehicleAction

export type RemoteSpec = {
	name: RemoteName,
	direction: RemoteDirection,
	className: "RemoteEvent",
}

local FOLDER_NAME = "BH_Remotes"
local MAX_STRING_ID_LENGTH = 64
local MAX_PUZZLE_SUBMISSION_ENTRIES = 64
local MAX_PUZZLE_SUBMISSION_DEPTH = 2

local ALLOWED_MODES: { [GameMode]: boolean } = {
	Solo = true,
	Duo = true,
}

local ALLOWED_VEHICLES: { [VehicleId]: boolean } = {
	Bus = true,
	Metro = true,
	Tram = true,
}

local ALLOWED_VEHICLE_ACTIONS: { [VehicleAction]: boolean } = {
	Horn = true,
	Door = true,
	Barrier = true,
	Exit = true,
}

local SPECS: { [RemoteName]: RemoteSpec } = {
	ClientSyncRequest = {
		name = "ClientSyncRequest",
		direction = "ClientToServer",
		className = "RemoteEvent",
	},
	StartShiftRequest = {
		name = "StartShiftRequest",
		direction = "ClientToServer",
		className = "RemoteEvent",
	},
	VehicleActionIntent = {
		name = "VehicleActionIntent",
		direction = "ClientToServer",
		className = "RemoteEvent",
	},
	VehicleDriveInput = {
		name = "VehicleDriveInput",
		direction = "ClientToServer",
		className = "RemoteEvent",
	},
	CockpitRespondIntent = {
		name = "CockpitRespondIntent",
		direction = "ClientToServer",
		className = "RemoteEvent",
	},
	PuzzleSubmitIntent = {
		name = "PuzzleSubmitIntent",
		direction = "ClientToServer",
		className = "RemoteEvent",
	},
	StateSnapshotSync = {
		name = "StateSnapshotSync",
		direction = "ServerToClient",
		className = "RemoteEvent",
	},
}

local ALLOWED_KEYS_BY_REMOTE: { [ClientRemoteName]: { [string]: boolean } } = {
	ClientSyncRequest = {},
	StartShiftRequest = { mode = true, vehicleId = true },
	VehicleActionIntent = { action = true },
	VehicleDriveInput = { throttle = true, brake = true, steer = true },
	CockpitRespondIntent = { npcId = true, answerIndex = true },
	PuzzleSubmitIntent = { puzzleId = true, submission = true },
}

local function rejectUnexpectedKeys(tbl: { [unknown]: unknown }, allowedKeys: { [string]: boolean }): (boolean, string?)
	for key in tbl do
		if typeof(key) ~= "string" or not allowedKeys[key] then
			return false, `unexpected field '{tostring(key)}'`
		end
	end
	return true, nil
end

local function validateClientSync(tbl: { [unknown]: unknown }): (boolean, any?, string?)
	local keysOk, keyErr = rejectUnexpectedKeys(tbl, ALLOWED_KEYS_BY_REMOTE.ClientSyncRequest)
	if not keysOk then
		return false, nil, keyErr
	end
	return true, {}, nil
end

local function validateStartShift(tbl: { [unknown]: unknown }): (boolean, any?, string?)
	local keysOk, keyErr = rejectUnexpectedKeys(tbl, ALLOWED_KEYS_BY_REMOTE.StartShiftRequest)
	if not keysOk then
		return false, nil, keyErr
	end
	local mode = Validate.enum(tbl.mode, ALLOWED_MODES)
	if mode == nil then
		return false, nil, "invalid mode"
	end
	local vehicleId = Validate.enum(tbl.vehicleId, ALLOWED_VEHICLES)
	if vehicleId == nil then
		return false, nil, "invalid vehicleId"
	end
	return true, {
		mode = mode,
		vehicleId = vehicleId,
	}, nil
end

local function validateVehicleAction(tbl: { [unknown]: unknown }): (boolean, any?, string?)
	local keysOk, keyErr = rejectUnexpectedKeys(tbl, ALLOWED_KEYS_BY_REMOTE.VehicleActionIntent)
	if not keysOk then
		return false, nil, keyErr
	end
	local action = Validate.enum(tbl.action, ALLOWED_VEHICLE_ACTIONS)
	if action == nil then
		return false, nil, "invalid vehicle action"
	end
	return true, {
		action = action,
	}, nil
end

local function validateVehicleDriveInput(tbl: { [unknown]: unknown }): (boolean, any?, string?)
	local keysOk, keyErr = rejectUnexpectedKeys(tbl, ALLOWED_KEYS_BY_REMOTE.VehicleDriveInput)
	if not keysOk then
		return false, nil, keyErr
	end
	local throttle = Validate.number(tbl.throttle, -1, 1)
	if throttle == nil then
		return false, nil, "invalid throttle"
	end
	local brake = Validate.number(tbl.brake, 0, 1)
	if brake == nil then
		return false, nil, "invalid brake"
	end
	local steer = Validate.number(tbl.steer, -1, 1)
	if steer == nil then
		return false, nil, "invalid steer"
	end
	return true, {
		throttle = throttle,
		brake = brake,
		steer = steer,
	}, nil
end

local function validateCockpitRespond(tbl: { [unknown]: unknown }): (boolean, any?, string?)
	local keysOk, keyErr = rejectUnexpectedKeys(tbl, ALLOWED_KEYS_BY_REMOTE.CockpitRespondIntent)
	if not keysOk then
		return false, nil, keyErr
	end
	local npcId = Validate.string(tbl.npcId, 1, MAX_STRING_ID_LENGTH)
	if npcId == nil then
		return false, nil, "invalid npcId"
	end
	local answerIndex = Validate.integer(tbl.answerIndex, 1, 8)
	if answerIndex == nil then
		return false, nil, "invalid answerIndex"
	end
	return true, {
		npcId = npcId,
		answerIndex = answerIndex,
	}, nil
end

local function validatePuzzleSubmit(tbl: { [unknown]: unknown }): (boolean, any?, string?)
	local keysOk, keyErr = rejectUnexpectedKeys(tbl, ALLOWED_KEYS_BY_REMOTE.PuzzleSubmitIntent)
	if not keysOk then
		return false, nil, keyErr
	end
	local puzzleId = Validate.string(tbl.puzzleId, 1, MAX_STRING_ID_LENGTH)
	if puzzleId == nil then
		return false, nil, "invalid puzzleId"
	end
	local subOk, cleanSubmission = Validate.boundedPayloadTable(
		tbl.submission,
		MAX_PUZZLE_SUBMISSION_ENTRIES,
		MAX_PUZZLE_SUBMISSION_DEPTH,
		MAX_STRING_ID_LENGTH
	)
	if not subOk or cleanSubmission == nil then
		return false, nil, "invalid submission payload"
	end
	return true, {
		puzzleId = puzzleId,
		submission = cleanSubmission,
	}, nil
end

local VALIDATORS: { [ClientRemoteName]: ({ [unknown]: unknown }) -> (boolean, any?, string?) } = {
	ClientSyncRequest = validateClientSync,
	StartShiftRequest = validateStartShift,
	VehicleActionIntent = validateVehicleAction,
	VehicleDriveInput = validateVehicleDriveInput,
	CockpitRespondIntent = validateCockpitRespond,
	PuzzleSubmitIntent = validatePuzzleSubmit,
}

local RemoteRegistry = {}
RemoteRegistry.FolderName = FOLDER_NAME
RemoteRegistry.Specs = table.freeze(SPECS)

function RemoteRegistry.isClientToServer(remoteName: unknown): boolean
	if typeof(remoteName) ~= "string" then
		return false
	end
	local spec = (SPECS :: any)[remoteName] :: RemoteSpec?
	return spec ~= nil and spec.direction == "ClientToServer"
end

function RemoteRegistry.validatePayload(remoteName: unknown, rawPayload: unknown): (boolean, any?, string?)
	if typeof(remoteName) ~= "string" then
		return false, nil, "invalid remote name"
	end
	local spec = (SPECS :: any)[remoteName] :: RemoteSpec?
	if spec == nil or spec.direction ~= "ClientToServer" then
		return false, nil, `remote '{remoteName}' is not an inbound client intent`
	end

	local tbl = Validate.table(rawPayload)
	if tbl == nil then
		return false, nil, "payload must be a table"
	end

	local validator = (VALIDATORS :: any)[remoteName]
	if validator == nil then
		return false, nil, `no validator registered for '{remoteName}'`
	end
	return validator(tbl)
end

function RemoteRegistry.ensureServerRemotes(parentContainer: Instance?): { [RemoteName]: RemoteEvent }
	local root: Instance = parentContainer or game:GetService("ReplicatedStorage")
	local existingFolder = root:FindFirstChild(FOLDER_NAME)
	local folder: Folder
	if existingFolder and existingFolder:IsA("Folder") then
		folder = existingFolder
	else
		local created = Instance.new("Folder")
		created.Name = FOLDER_NAME
		created.Parent = root
		folder = created
	end

	local remotes: { [RemoteName]: RemoteEvent } = {} :: any
	for remoteName, spec in SPECS do
		local existing = folder:FindFirstChild(spec.name)
		if existing and existing:IsA("RemoteEvent") then
			remotes[remoteName] = existing
		else
			local remote = Instance.new("RemoteEvent")
			remote.Name = spec.name
			remote.Parent = folder
			remotes[remoteName] = remote
		end
	end

	return remotes
end

function RemoteRegistry.getClientRemote(
	remoteName: RemoteName,
	timeoutSeconds: number?,
	parentContainer: Instance?
): RemoteEvent?
	local spec = (SPECS :: any)[remoteName] :: RemoteSpec?
	if spec == nil then
		return nil
	end

	local waitTime = timeoutSeconds or GameConfig.UI.RemoteWaitTimeoutSeconds
	local root: Instance = parentContainer or game:GetService("ReplicatedStorage")
	local folder = root:WaitForChild(FOLDER_NAME, waitTime)
	if not folder then
		return nil
	end

	local remote = folder:WaitForChild(spec.name, waitTime)
	if remote and remote:IsA("RemoteEvent") then
		return remote
	end
	return nil
end

function RemoteRegistry.waitForClientRemotes(
	timeoutSeconds: number?,
	parentContainer: Instance?
): { [RemoteName]: RemoteEvent }?
	local waitTime = timeoutSeconds or GameConfig.UI.RemoteWaitTimeoutSeconds
	local deadline = os.clock() + waitTime
	local root: Instance = parentContainer or game:GetService("ReplicatedStorage")
	local folder = root:WaitForChild(FOLDER_NAME, waitTime)
	if not folder then
		return nil
	end

	local remotes: { [RemoteName]: RemoteEvent } = {} :: any
	for remoteName, spec in SPECS do
		local remaining = math.max(0.05, deadline - os.clock())
		local remote = folder:WaitForChild(spec.name, remaining)
		if remote and remote:IsA("RemoteEvent") then
			remotes[remoteName] = remote
		end
	end
	return remotes
end

return RemoteRegistry
