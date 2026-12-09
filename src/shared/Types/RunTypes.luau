--!strict
-- Shared --!strict contracts for Bus Horror skeleton (RoundPhase, VehiclePhase, RunState, Remotes).

export type GameMode = "Solo" | "Duo"
export type SessionRole = "Driver" | "Conductor"
export type VehicleId = "Bus" | "Metro" | "Tram"

export type AudioGroupId = "AG_Ambience" | "AG_Vehicle" | "AG_NPC_Voice" | "AG_Puzzle_UI" | "AG_Horror_Sting"

export type AudioContractId =
	"BH_SFX_Horn"
	| "BH_SFX_DoorOpen"
	| "BH_SFX_DoorClose"
	| "BH_SFX_Engine_Idle"
	| "BH_SFX_Engine_Drive"
	| "BH_SFX_Brake"
	| "BH_SFX_Collision"
	| "BH_SFX_NPC_Board"
	| "BH_BGM_Day_Driving"
	| "BH_BGM_Night_Horror"
	| "BH_BGM_Depot"

export type AnimationContractId =
	"BH_Anim_Driving"
	| "BH_Anim_NPC_Idle"
	| "BH_Anim_NPC_Boarding"
	| "BH_Anim_NPC_Seated"
	| "BH_Anim_NPC_Vomiting"
	| "BH_Anim_NPC_Talking"

export type VehicleAssetId = "BH_Vehicle_Bus" | "BH_Vehicle_Metro" | "BH_Vehicle_Tram"
export type TrafficAssetId = "BH_Traffic_Car" | "BH_Traffic_Motorbike" | "BH_Traffic_Scooter" | "BH_Traffic_EV"
export type AnimationPriorityName = "Idle" | "Movement" | "Action" | "Action2"
export type PlaceholderKind = "Geometry" | "Audio" | "Animation" | "Vehicle" | "Traffic"

export type RoundPhase = "Lobby" | "ShiftBriefing" | "ActiveShift" | "IncidentLock" | "DepotSettlement" | "Ended"

export type VehiclePhase =
	"ParkedDepot"
	| "DrivingRoute"
	| "StopAligned"
	| "BuffRoomParked"
	| "EmergencyBraked"
	| "ExitPenaltyTriggered"

export type RatingCriteria = "attitude" | "speed" | "cleanliness" | "facilities"

export type RatingState = {
	attitude: number,
	speed: number,
	cleanliness: number,
	facilities: number,
}

export type BuffEntry = {
	id: string,
	stacks: number,
	expiresAt: number?,
}

export type LootCategory = "materials" | "accessories" | "items"

export type LootInventory = {
	materials: { string },
	accessories: { string },
	items: { string },
}

export type LootDropEntry = {
	category: LootCategory,
	id: string,
}

export type ExitPenaltyResult = {
	applied: boolean,
	cashDeducted: number,
	remainingCash: number,
	droppedLoot: { LootDropEntry },
	reason: string?,
}

-- Server-owned transient state for one active shift / player session.
-- Never serialized directly by clients or persisted mid-run.
export type RunState = {
	runId: string,
	ownerUserId: number,
	mode: GameMode,
	role: SessionRole,
	vehicleId: VehicleId,
	roundPhase: RoundPhase,
	vehiclePhase: VehiclePhase,
	shiftClockSeconds: number,
	isAfterHours: boolean,
	hp: number,
	shield: number,
	onboardCash: number,
	lootBag: LootInventory,
	reprimands: number,
	lastPenaltySummary: string?,
	rating: RatingState,
	activeStopIndex: number,
	passengersDelivered: number,
	activeBuffs: { BuffEntry },
	rewardLedger: { [string]: boolean },
	createdAt: number,
	updatedAt: number,
}

-- Read-only snapshot replicated from Server -> Client for UI rendering.
export type StateSnapshot = {
	runId: string?,
	mode: GameMode?,
	role: SessionRole?,
	vehicleId: VehicleId?,
	roundPhase: RoundPhase,
	vehiclePhase: VehiclePhase,
	shiftClockSeconds: number,
	isAfterHours: boolean,
	hp: number,
	maxHp: number,
	shield: number,
	maxShield: number,
	onboardCash: number,
	lootCounts: {
		materials: number,
		accessories: number,
		items: number,
	},
	reprimands: number,
	lastPenaltySummary: string?,
	vehicleSpeed: number,
	steerAngleDeg: number,
	reverseEngaged: boolean,
	exitLocked: boolean,
	rating: RatingState,
	overallStars: number,
	activeStopIndex: number,
	passengersDelivered: number,
	statusMessage: string?,
}

export type RoundTransitionContext = {
	mode: GameMode?,
	vehicleId: VehicleId?,
	vehicleUnlocked: boolean?,
	hasActiveRun: boolean?,
	reason: string?,
}

export type VehicleTransitionContext = {
	inAlignmentZone: boolean?,
	speed: number?,
	doorClosed: boolean?,
	hasPendingMedicalRescue: boolean?,
	inBuffRoomZone: boolean?,
	exitedSeatWhileMoving: boolean?,
	incidentCleared: boolean?,
}

export type RemoteDirection = "ClientToServer" | "ServerToClient"
export type ClientRemoteName =
	"ClientSyncRequest"
	| "StartShiftRequest"
	| "VehicleActionIntent"
	| "VehicleDriveInput"
	| "CockpitRespondIntent"
	| "PuzzleSubmitIntent"
export type RemoteName = ClientRemoteName | "StateSnapshotSync"

export type VehicleAction = "Horn" | "Door" | "Barrier" | "Exit"

export type VehicleDriveInputPayload = {
	throttle: number,
	brake: number,
	steer: number,
}

export type VehicleKinematicState = {
	forwardSpeed: number,
	steerAngleDeg: number,
	reverseEngaged: boolean,
	isBraking: boolean,
	reverseBlockedByGuard: boolean,
}

export type StartShiftPayload = {
	mode: GameMode,
	vehicleId: VehicleId,
}

export type VehicleActionPayload = {
	action: VehicleAction,
}

export type CockpitRespondPayload = {
	npcId: string,
	answerIndex: number,
}

export type PuzzleSubmitPayload = {
	puzzleId: string,
	submission: { [string]: any },
}

export type VehicleSpec = {
	id: VehicleId,
	displayName: string,
	assetContract: VehicleAssetId,
	puzzleRate: number,
	maxSpeed: number,
	reverseSpeed: number,
	accelRate: number,
	reverseAccelRate: number,
	brakeDecel: number,
	coastDecel: number,
	maxSteerAngleDeg: number,
	steerResponseRate: number,
	reverseEngageMaxForwardSpeed: number,
	capacity: number,
	unlockedByDefault: boolean,
	priority: "P0" | "P1",
}

export type AssetStateRule = {
	allowedRoundPhases: { [RoundPhase]: boolean }?,
	allowedVehiclePhases: { [VehiclePhase]: boolean }?,
	requireAfterHours: boolean?,
	forbidAfterHours: boolean?,
}

export type AudioContractSpec = {
	id: AudioContractId,
	className: "Sound",
	soundGroup: AudioGroupId,
	assetId: string,
	looped: boolean,
	defaultVolume: number,
	isPlaceholder: boolean,
	stateRule: AssetStateRule,
}

export type AnimationContractSpec = {
	id: AnimationContractId,
	className: "Animation",
	assetId: string,
	priority: AnimationPriorityName,
	fallbackPose: string,
	isPlaceholder: boolean,
	stateRule: AssetStateRule,
}

export type VehicleAssetSpec = {
	id: VehicleAssetId,
	vehicleId: VehicleId,
	className: "Model",
	forwardAxis: "-Z",
	isPlaceholder: boolean,
	stateRule: AssetStateRule,
}

export type TrafficAssetSpec = {
	id: TrafficAssetId,
	className: "Model",
	forwardAxis: "-Z",
	isPlaceholder: boolean,
	stateRule: AssetStateRule,
}

export type ModeSpec = {
	id: GameMode,
	maxPlayers: number,
	enabled: boolean,
}

export type RateLimitSpec = {
	capacity: number,
	windowSeconds: number,
}

export type PlayerLike = {
	UserId: number,
	Name: string,
}

export type LifecycleModule = {
	init: ((self: any, deps: any) -> ())?,
	start: ((self: any) -> ())?,
}

local RunTypes = table.freeze({
	Version = 1,
})

return RunTypes
