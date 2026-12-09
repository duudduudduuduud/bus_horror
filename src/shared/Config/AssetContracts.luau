--!strict
-- Authoritative placeholder, asset, animation, and audio contract registry.
-- Binds docs/ASSET_MANIFEST.md contracts to valid RoundPhase / VehiclePhase / after-hours states.
-- Never accesses Roblox services at top level so Lune unit tests can require and verify contracts directly.

local GameConfig = require("./GameConfig")
local RoundPhaseFSM = require("../FSM/RoundPhase")
local RunTypes = require("../Types/RunTypes")
local VehiclePhaseFSM = require("../FSM/VehiclePhase")

type RoundPhase = RunTypes.RoundPhase
type VehiclePhase = RunTypes.VehiclePhase
type VehicleId = RunTypes.VehicleId
type AudioGroupId = RunTypes.AudioGroupId
type AudioContractId = RunTypes.AudioContractId
type AnimationContractId = RunTypes.AnimationContractId
type VehicleAssetId = RunTypes.VehicleAssetId
type TrafficAssetId = RunTypes.TrafficAssetId
type AssetStateRule = RunTypes.AssetStateRule
type AudioContractSpec = RunTypes.AudioContractSpec
type AnimationContractSpec = RunTypes.AnimationContractSpec
type VehicleAssetSpec = RunTypes.VehicleAssetSpec
type TrafficAssetSpec = RunTypes.TrafficAssetSpec

export type InstanceFactory = (className: string) -> any

local function deepFreeze<T>(tbl: T): T
	if typeof(tbl) ~= "table" then
		return tbl
	end
	for _, value in pairs(tbl :: any) do
		if typeof(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	if not table.isfrozen(tbl :: any) then
		table.freeze(tbl :: any)
	end
	return tbl
end

local RP = RoundPhaseFSM.Phases
local VP = VehiclePhaseFSM.Phases

local VALID_ROUND_PHASES: { [RoundPhase]: boolean } = {
	[RP.Lobby] = true,
	[RP.ShiftBriefing] = true,
	[RP.ActiveShift] = true,
	[RP.IncidentLock] = true,
	[RP.DepotSettlement] = true,
	[RP.Ended] = true,
}

local VALID_VEHICLE_PHASES: { [VehiclePhase]: boolean } = {
	[VP.ParkedDepot] = true,
	[VP.DrivingRoute] = true,
	[VP.StopAligned] = true,
	[VP.BuffRoomParked] = true,
	[VP.EmergencyBraked] = true,
	[VP.ExitPenaltyTriggered] = true,
}

local AUDIO_GROUPS: { [AudioGroupId]: { id: AudioGroupId, defaultVolume: number } } = {
	AG_Ambience = { id = "AG_Ambience", defaultVolume = 0.45 },
	AG_Vehicle = { id = "AG_Vehicle", defaultVolume = 0.65 },
	AG_NPC_Voice = { id = "AG_NPC_Voice", defaultVolume = 0.80 },
	AG_Puzzle_UI = { id = "AG_Puzzle_UI", defaultVolume = 0.70 },
	AG_Horror_Sting = { id = "AG_Horror_Sting", defaultVolume = 0.85 },
}

local AUDIO: { [AudioContractId]: AudioContractSpec } = {
	BH_SFX_Horn = {
		id = "BH_SFX_Horn",
		className = "Sound",
		soundGroup = "AG_Vehicle",
		assetId = "",
		looped = false,
		defaultVolume = 0.75,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
			allowedVehiclePhases = {
				[VP.ParkedDepot] = true,
				[VP.DrivingRoute] = true,
				[VP.StopAligned] = true,
				[VP.EmergencyBraked] = true,
			},
		},
	},
	BH_SFX_DoorOpen = {
		id = "BH_SFX_DoorOpen",
		className = "Sound",
		soundGroup = "AG_Vehicle",
		assetId = "",
		looped = false,
		defaultVolume = 0.70,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.DepotSettlement] = true },
			allowedVehiclePhases = {
				[VP.ParkedDepot] = true,
				[VP.StopAligned] = true,
				[VP.BuffRoomParked] = true,
			},
		},
	},
	BH_SFX_DoorClose = {
		id = "BH_SFX_DoorClose",
		className = "Sound",
		soundGroup = "AG_Vehicle",
		assetId = "",
		looped = false,
		defaultVolume = 0.70,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.DepotSettlement] = true },
			allowedVehiclePhases = {
				[VP.ParkedDepot] = true,
				[VP.StopAligned] = true,
				[VP.BuffRoomParked] = true,
			},
		},
	},
	BH_SFX_Engine_Idle = {
		id = "BH_SFX_Engine_Idle",
		className = "Sound",
		soundGroup = "AG_Vehicle",
		assetId = "",
		looped = true,
		defaultVolume = 0.45,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ShiftBriefing] = true, [RP.ActiveShift] = true, [RP.IncidentLock] = true },
			allowedVehiclePhases = {
				[VP.ParkedDepot] = true,
				[VP.StopAligned] = true,
				[VP.BuffRoomParked] = true,
				[VP.EmergencyBraked] = true,
			},
		},
	},
	BH_SFX_Engine_Drive = {
		id = "BH_SFX_Engine_Drive",
		className = "Sound",
		soundGroup = "AG_Vehicle",
		assetId = "",
		looped = true,
		defaultVolume = 0.65,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true },
			allowedVehiclePhases = { [VP.DrivingRoute] = true },
		},
	},
	BH_SFX_Brake = {
		id = "BH_SFX_Brake",
		className = "Sound",
		soundGroup = "AG_Vehicle",
		assetId = "",
		looped = false,
		defaultVolume = 0.75,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
			allowedVehiclePhases = {
				[VP.DrivingRoute] = true,
				[VP.StopAligned] = true,
				[VP.EmergencyBraked] = true,
			},
		},
	},
	BH_SFX_Collision = {
		id = "BH_SFX_Collision",
		className = "Sound",
		soundGroup = "AG_Vehicle",
		assetId = "",
		looped = false,
		defaultVolume = 0.85,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
			allowedVehiclePhases = {
				[VP.DrivingRoute] = true,
				[VP.EmergencyBraked] = true,
				[VP.ExitPenaltyTriggered] = true,
			},
		},
	},
	BH_SFX_NPC_Board = {
		id = "BH_SFX_NPC_Board",
		className = "Sound",
		soundGroup = "AG_NPC_Voice",
		assetId = "",
		looped = false,
		defaultVolume = 0.75,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true },
			allowedVehiclePhases = { [VP.StopAligned] = true },
		},
	},
	BH_BGM_Day_Driving = {
		id = "BH_BGM_Day_Driving",
		className = "Sound",
		soundGroup = "AG_Ambience",
		assetId = "",
		looped = true,
		defaultVolume = 0.45,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true },
			forbidAfterHours = true,
		},
	},
	BH_BGM_Night_Horror = {
		id = "BH_BGM_Night_Horror",
		className = "Sound",
		soundGroup = "AG_Ambience",
		assetId = "",
		looped = true,
		defaultVolume = 0.70,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
			requireAfterHours = true,
		},
	},
	BH_BGM_Depot = {
		id = "BH_BGM_Depot",
		className = "Sound",
		soundGroup = "AG_Ambience",
		assetId = "",
		looped = true,
		defaultVolume = 0.45,
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.Lobby] = true, [RP.ShiftBriefing] = true, [RP.DepotSettlement] = true },
		},
	},
}

local ANIMATIONS: { [AnimationContractId]: AnimationContractSpec } = {
	BH_Anim_Driving = {
		id = "BH_Anim_Driving",
		className = "Animation",
		assetId = "",
		priority = "Action",
		fallbackPose = "SeatedDrivingFallback",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
			allowedVehiclePhases = {
				[VP.DrivingRoute] = true,
				[VP.StopAligned] = true,
				[VP.EmergencyBraked] = true,
			},
		},
	},
	BH_Anim_NPC_Idle = {
		id = "BH_Anim_NPC_Idle",
		className = "Animation",
		assetId = "",
		priority = "Idle",
		fallbackPose = "StandIdleFallback",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
		},
	},
	BH_Anim_NPC_Boarding = {
		id = "BH_Anim_NPC_Boarding",
		className = "Animation",
		assetId = "",
		priority = "Movement",
		fallbackPose = "WalkStepFallback",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true },
			allowedVehiclePhases = { [VP.StopAligned] = true },
		},
	},
	BH_Anim_NPC_Seated = {
		id = "BH_Anim_NPC_Seated",
		className = "Animation",
		assetId = "",
		priority = "Action",
		fallbackPose = "SeatedPassengerFallback",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
		},
	},
	BH_Anim_NPC_Vomiting = {
		id = "BH_Anim_NPC_Vomiting",
		className = "Animation",
		assetId = "",
		priority = "Action2",
		fallbackPose = "SickHunchFallback",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
		},
	},
	BH_Anim_NPC_Talking = {
		id = "BH_Anim_NPC_Talking",
		className = "Animation",
		assetId = "",
		priority = "Action2",
		fallbackPose = "CockpitGestureFallback",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
		},
	},
}

local VEHICLES: { [VehicleAssetId]: VehicleAssetSpec } = {
	BH_Vehicle_Bus = {
		id = "BH_Vehicle_Bus",
		vehicleId = "Bus",
		className = "Model",
		forwardAxis = "-Z",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = {
				[RP.ShiftBriefing] = true,
				[RP.ActiveShift] = true,
				[RP.IncidentLock] = true,
				[RP.DepotSettlement] = true,
			},
		},
	},
	BH_Vehicle_Metro = {
		id = "BH_Vehicle_Metro",
		vehicleId = "Metro",
		className = "Model",
		forwardAxis = "-Z",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = {
				[RP.ShiftBriefing] = true,
				[RP.ActiveShift] = true,
				[RP.IncidentLock] = true,
				[RP.DepotSettlement] = true,
			},
		},
	},
	BH_Vehicle_Tram = {
		id = "BH_Vehicle_Tram",
		vehicleId = "Tram",
		className = "Model",
		forwardAxis = "-Z",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = {
				[RP.ShiftBriefing] = true,
				[RP.ActiveShift] = true,
				[RP.IncidentLock] = true,
				[RP.DepotSettlement] = true,
			},
		},
	},
}

local TRAFFIC: { [TrafficAssetId]: TrafficAssetSpec } = {
	BH_Traffic_Car = {
		id = "BH_Traffic_Car",
		className = "Model",
		forwardAxis = "-Z",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
		},
	},
	BH_Traffic_Motorbike = {
		id = "BH_Traffic_Motorbike",
		className = "Model",
		forwardAxis = "-Z",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
		},
	},
	BH_Traffic_Scooter = {
		id = "BH_Traffic_Scooter",
		className = "Model",
		forwardAxis = "-Z",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
		},
	},
	BH_Traffic_EV = {
		id = "BH_Traffic_EV",
		className = "Model",
		forwardAxis = "-Z",
		isPlaceholder = true,
		stateRule = {
			allowedRoundPhases = { [RP.ActiveShift] = true, [RP.IncidentLock] = true },
		},
	},
}

local AssetContracts: any = {
	AUDIO_GROUPS = AUDIO_GROUPS,
	AUDIO = AUDIO,
	ANIMATIONS = ANIMATIONS,
	VEHICLES = VEHICLES,
	TRAFFIC = TRAFFIC,
}

local function defaultInstanceFactory(className: string): any
	return Instance.new(className :: any)
end

local function findSpecById(contractId: string): { stateRule: AssetStateRule }?
	return (AUDIO :: any)[contractId]
		or (ANIMATIONS :: any)[contractId]
		or (VEHICLES :: any)[contractId]
		or (TRAFFIC :: any)[contractId]
end

local function getOrCreateFolder(parent: any, name: string, make: InstanceFactory): any
	if typeof(parent) == "Instance" or (typeof(parent) == "table" and typeof(parent.FindFirstChild) == "function") then
		local existing = parent:FindFirstChild(name)
		if existing ~= nil then
			return existing
		end
	end
	local folder = make("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function setAttributeSafe(obj: any, key: string, value: any)
	if typeof(obj) == "Instance" or (typeof(obj) == "table" and typeof(obj.SetAttribute) == "function") then
		obj:SetAttribute(key, value)
	end
end

local function addTagSafe(obj: any, tag: string)
	if typeof(obj) == "Instance" and typeof(game) == "Instance" then
		game:GetService("CollectionService"):AddTag(obj, tag)
	elseif typeof(obj) == "table" and typeof(obj.AddTag) == "function" then
		obj:AddTag(tag)
	end
end

function AssetContracts.getAudio(id: AudioContractId): AudioContractSpec?
	return (AUDIO :: any)[id]
end

function AssetContracts.getAnimation(id: AnimationContractId): AnimationContractSpec?
	return (ANIMATIONS :: any)[id]
end

function AssetContracts.getVehicleAsset(vehicleId: VehicleId): VehicleAssetSpec?
	local vehicleSpec = GameConfig.VEHICLES[vehicleId]
	if vehicleSpec == nil then
		return nil
	end
	return (VEHICLES :: any)[vehicleSpec.assetContract]
end

function AssetContracts.isValidForState(
	contractId: string,
	roundPhase: RoundPhase,
	vehiclePhase: VehiclePhase,
	isAfterHours: boolean?
): (boolean, string?)
	if not VALID_ROUND_PHASES[roundPhase] then
		return false, `invalid roundPhase '{tostring(roundPhase)}'`
	end
	if not VALID_VEHICLE_PHASES[vehiclePhase] then
		return false, `invalid vehiclePhase '{tostring(vehiclePhase)}'`
	end

	local spec = findSpecById(contractId)
	if spec == nil then
		return false, `unknown asset contract '{tostring(contractId)}'`
	end

	local rule = spec.stateRule
	if rule.allowedRoundPhases ~= nil and not rule.allowedRoundPhases[roundPhase] then
		return false, `contract '{contractId}' not valid in roundPhase '{roundPhase}'`
	end
	if rule.allowedVehiclePhases ~= nil and not rule.allowedVehiclePhases[vehiclePhase] then
		return false, `contract '{contractId}' not valid in vehiclePhase '{vehiclePhase}'`
	end

	local afterHours = isAfterHours == true
	if rule.requireAfterHours == true and not afterHours then
		return false, `contract '{contractId}' requires after-hours`
	end
	if rule.forbidAfterHours == true and afterHours then
		return false, `contract '{contractId}' forbidden during after-hours`
	end

	return true, nil
end

function AssetContracts.ensureAudioGroups(
	soundServiceParent: any?,
	instanceFactory: InstanceFactory?
): { [AudioGroupId]: any }
	local make = instanceFactory or defaultInstanceFactory
	local parent = soundServiceParent
	if parent == nil and typeof(game) == "Instance" then
		parent = game:GetService("SoundService")
	end

	local groups: { [AudioGroupId]: any } = {} :: any
	for groupId, groupSpec in AUDIO_GROUPS do
		local existing = if parent ~= nil and typeof(parent.FindFirstChild) == "function"
			then parent:FindFirstChild(groupId)
			else nil
		if existing ~= nil then
			groups[groupId] = existing
		else
			local sg = make("SoundGroup")
			sg.Name = groupSpec.id
			sg.Volume = groupSpec.defaultVolume
			sg.Parent = parent
			groups[groupId] = sg
		end
	end
	return groups
end

function AssetContracts.createPlaceholderAudio(
	id: AudioContractId,
	parent: any?,
	soundGroups: { [AudioGroupId]: any }?,
	instanceFactory: InstanceFactory?
): any
	local spec = (AUDIO :: any)[id] :: AudioContractSpec?
	assert(spec ~= nil, `Unknown AudioContractId: {tostring(id)}`)

	local make = instanceFactory or defaultInstanceFactory
	local sound = make("Sound")
	sound.Name = spec.id
	sound.SoundId = spec.assetId
	sound.Looped = spec.looped
	sound.Volume = spec.defaultVolume
	if soundGroups ~= nil and soundGroups[spec.soundGroup] ~= nil then
		sound.SoundGroup = soundGroups[spec.soundGroup]
	end
	setAttributeSafe(sound, "BH_ContractId", spec.id)
	setAttributeSafe(sound, "BH_SoundGroup", spec.soundGroup)
	setAttributeSafe(sound, "BH_IsPlaceholder", spec.isPlaceholder)
	addTagSafe(sound, "BH_Placeholder")
	addTagSafe(sound, "BH_Audio")
	if parent ~= nil then
		sound.Parent = parent
	end
	return sound
end

function AssetContracts.createPlaceholderAnimation(
	id: AnimationContractId,
	parent: any?,
	instanceFactory: InstanceFactory?
): any
	local spec = (ANIMATIONS :: any)[id] :: AnimationContractSpec?
	assert(spec ~= nil, `Unknown AnimationContractId: {tostring(id)}`)

	local make = instanceFactory or defaultInstanceFactory
	local anim = make("Animation")
	anim.Name = spec.id
	anim.AnimationId = spec.assetId
	setAttributeSafe(anim, "BH_ContractId", spec.id)
	setAttributeSafe(anim, "BH_Priority", spec.priority)
	setAttributeSafe(anim, "BH_FallbackPose", spec.fallbackPose)
	setAttributeSafe(anim, "BH_IsPlaceholder", spec.isPlaceholder)
	addTagSafe(anim, "BH_Placeholder")
	addTagSafe(anim, "BH_Animation")
	if parent ~= nil then
		anim.Parent = parent
	end
	return anim
end

function AssetContracts.createPlaceholderVehicle(
	vehicleId: VehicleId,
	parent: any?,
	instanceFactory: InstanceFactory?
): any
	local vehicleSpec = GameConfig.VEHICLES[vehicleId]
	assert(vehicleSpec ~= nil, `Unknown VehicleId: {tostring(vehicleId)}`)
	local assetSpec = (VEHICLES :: any)[vehicleSpec.assetContract] :: VehicleAssetSpec?
	assert(assetSpec ~= nil, `Missing VehicleAssetSpec for: {tostring(vehicleId)}`)

	local make = instanceFactory or defaultInstanceFactory
	local model = make("Model")
	model.Name = assetSpec.id

	local chassis = make("Part")
	chassis.Name = "Chassis"
	if typeof(chassis) == "Instance" and chassis:IsA("BasePart") then
		chassis.Size = Vector3.new(10, 1.5, 22)
		chassis.CFrame = CFrame.new(0, 0.75, 0)
		chassis.Anchored = true
		chassis.CanCollide = true
		chassis.Material = Enum.Material.SmoothPlastic
		chassis.Color = if vehicleId == "Bus"
			then Color3.fromRGB(220, 170, 50)
			elseif vehicleId == "Metro" then Color3.fromRGB(90, 140, 210)
			else Color3.fromRGB(190, 75, 75)
	end
	chassis.Parent = model

	local seat = make("VehicleSeat")
	seat.Name = "DriverSeat"
	if typeof(seat) == "Instance" and seat:IsA("VehicleSeat") then
		seat.Size = Vector3.new(2, 1, 2)
		seat.CFrame = CFrame.new(-2, 2.0, -7)
		seat.Anchored = true
		seat.CanCollide = true
		seat.MaxSpeed = vehicleSpec.maxSpeed
		seat.Torque = 25
		seat.TurnSpeed = math.max(1, math.rad(vehicleSpec.maxSteerAngleDeg))
	end
	seat.Parent = model

	local frontLamp = make("Part")
	frontLamp.Name = "Headlight_FrontMinusZ"
	if typeof(frontLamp) == "Instance" and frontLamp:IsA("BasePart") then
		frontLamp.Size = Vector3.new(8, 0.8, 0.5)
		frontLamp.CFrame = CFrame.new(0, 2.0, -11.25)
		frontLamp.Anchored = true
		frontLamp.CanCollide = false
		frontLamp.Material = Enum.Material.Neon
		frontLamp.Color = Color3.fromRGB(255, 235, 160)
	end
	frontLamp.Parent = model

	if typeof(model) == "Instance" and model:IsA("Model") and typeof(chassis) == "Instance" then
		model.PrimaryPart = chassis :: BasePart
	end

	setAttributeSafe(model, "BH_ContractId", assetSpec.id)
	setAttributeSafe(model, "BH_VehicleId", vehicleId)
	setAttributeSafe(model, "BH_ForwardAxis", assetSpec.forwardAxis)
	setAttributeSafe(model, "BH_IsPlaceholder", assetSpec.isPlaceholder)
	addTagSafe(model, "BH_Placeholder")
	addTagSafe(model, "BH_Vehicle")

	if parent ~= nil then
		model.Parent = parent
	end
	return model
end

local TRAFFIC_SIZES: { [TrafficAssetId]: { x: number, y: number, z: number } } = {
	BH_Traffic_Car = { x = 7, y = 4, z = 14 },
	BH_Traffic_Motorbike = { x = 3, y = 4, z = 7 },
	BH_Traffic_Scooter = { x = 2.5, y = 3.5, z = 5 },
	BH_Traffic_EV = { x = 7, y = 4, z = 14 },
}

function AssetContracts.createPlaceholderTraffic(
	trafficId: TrafficAssetId,
	parent: any?,
	instanceFactory: InstanceFactory?
): any
	local spec = (TRAFFIC :: any)[trafficId] :: TrafficAssetSpec?
	assert(spec ~= nil, `Unknown TrafficAssetId: {tostring(trafficId)}`)

	local make = instanceFactory or defaultInstanceFactory
	local dims = TRAFFIC_SIZES[trafficId] or { x = 6, y = 4, z = 12 }
	local model = make("Model")
	model.Name = spec.id

	local body = make("Part")
	body.Name = "Body"
	if typeof(body) == "Instance" and body:IsA("BasePart") then
		body.Size = Vector3.new(dims.x, dims.y, dims.z)
		body.CFrame = CFrame.new(0, dims.y * 0.5, 0)
		body.Anchored = true
		body.CanCollide = true
		body.Material = Enum.Material.SmoothPlastic
		body.Color = Color3.fromRGB(130, 145, 165)
	end
	body.Parent = model

	if typeof(model) == "Instance" and model:IsA("Model") and typeof(body) == "Instance" then
		model.PrimaryPart = body :: BasePart
	end

	setAttributeSafe(model, "BH_ContractId", spec.id)
	setAttributeSafe(model, "BH_ForwardAxis", spec.forwardAxis)
	setAttributeSafe(model, "BH_IsPlaceholder", spec.isPlaceholder)
	addTagSafe(model, "BH_Placeholder")
	addTagSafe(model, "BH_Traffic")

	if parent ~= nil then
		model.Parent = parent
	end
	return model
end

function AssetContracts.ensurePlaceholderRegistry(
	rootContainer: any?,
	soundServiceParent: any?,
	instanceFactory: InstanceFactory?
)
	local make = instanceFactory or defaultInstanceFactory
	local root = rootContainer
	if root == nil and typeof(game) == "Instance" then
		root = game:GetService("ReplicatedStorage")
	end

	local groups = AssetContracts.ensureAudioGroups(soundServiceParent, make)
	local placeholderRoot = getOrCreateFolder(root, "BH_Placeholders", make)
	local audioFolder = getOrCreateFolder(placeholderRoot, "Audio", make)
	local animFolder = getOrCreateFolder(placeholderRoot, "Animations", make)
	local vehicleFolder = getOrCreateFolder(placeholderRoot, "Vehicles", make)
	local trafficFolder = getOrCreateFolder(placeholderRoot, "Traffic", make)

	for audioId in AUDIO do
		local existing = if typeof(audioFolder.FindFirstChild) == "function"
			then audioFolder:FindFirstChild(audioId)
			else nil
		if existing == nil then
			AssetContracts.createPlaceholderAudio(audioId, audioFolder, groups, make)
		end
	end

	for animId in ANIMATIONS do
		local existing = if typeof(animFolder.FindFirstChild) == "function"
			then animFolder:FindFirstChild(animId)
			else nil
		if existing == nil then
			AssetContracts.createPlaceholderAnimation(animId, animFolder, make)
		end
	end

	for vehicleId in GameConfig.VEHICLES do
		local vehicleSpec = GameConfig.VEHICLES[vehicleId]
		local existing = if typeof(vehicleFolder.FindFirstChild) == "function"
			then vehicleFolder:FindFirstChild(vehicleSpec.assetContract)
			else nil
		if existing == nil then
			AssetContracts.createPlaceholderVehicle(vehicleId, vehicleFolder, make)
		end
	end

	for trafficId in TRAFFIC do
		local existing = if typeof(trafficFolder.FindFirstChild) == "function"
			then trafficFolder:FindFirstChild(trafficId)
			else nil
		if existing == nil then
			AssetContracts.createPlaceholderTraffic(trafficId, trafficFolder, make)
		end
	end

	return {
		root = placeholderRoot,
		audioGroups = groups,
		audio = audioFolder,
		animations = animFolder,
		vehicles = vehicleFolder,
		traffic = trafficFolder,
	}
end

return deepFreeze(AssetContracts)
