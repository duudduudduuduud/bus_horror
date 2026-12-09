--!strict
-- Static data-driven configuration contracts for Bus Horror skeleton.
-- Producer-pending balancing constants are tagged with TODO(DEC-XX) per GDD v1.0.

local RunTypes = require("../Types/RunTypes")

type GameMode = RunTypes.GameMode
type VehicleId = RunTypes.VehicleId
type VehicleSpec = RunTypes.VehicleSpec
type ModeSpec = RunTypes.ModeSpec
type RateLimitSpec = RunTypes.RateLimitSpec
type ClientRemoteName = RunTypes.ClientRemoteName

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

local VEHICLES: { [VehicleId]: VehicleSpec } = {
	Bus = {
		id = "Bus",
		displayName = "Bus",
		assetContract = "BH_Vehicle_Bus",
		puzzleRate = 0.15, -- Canon game5.md: 15%
		maxSpeed = 50, -- TODO(DEC-03): baseline arcade-sim tuning
		reverseSpeed = 18,
		accelRate = 28,
		reverseAccelRate = 16,
		brakeDecel = 70, -- Stops 50 -> 0 in ~17.86 studs (~18 studs per GDD)
		coastDecel = 12,
		maxSteerAngleDeg = 32, -- GDD Section 04: 32 deg turn radius assist
		steerResponseRate = 140, -- deg/s steering smoothing
		reverseEngageMaxForwardSpeed = 2.0, -- Must slow to <= 2.0 studs/s before reverse gear engages
		capacity = 8,
		unlockedByDefault = true,
		priority = "P0",
	},
	Metro = {
		id = "Metro",
		displayName = "Metro Train",
		assetContract = "BH_Vehicle_Metro",
		puzzleRate = 0.30, -- Canon game5.md: 30%
		maxSpeed = 68, -- TODO(DEC-02): Metro track speed
		reverseSpeed = 20,
		accelRate = 24,
		reverseAccelRate = 14,
		brakeDecel = 55,
		coastDecel = 8,
		maxSteerAngleDeg = 12, -- Track-guided minimal lateral variance
		steerResponseRate = 90,
		reverseEngageMaxForwardSpeed = 1.5,
		capacity = 12,
		unlockedByDefault = true,
		priority = "P1",
	},
	Tram = {
		id = "Tram",
		displayName = "Electric Tram",
		assetContract = "BH_Vehicle_Tram",
		puzzleRate = 0.45, -- Canon game5.md: 45%
		maxSpeed = 55, -- TODO(DEC-02)
		reverseSpeed = 18,
		accelRate = 26,
		reverseAccelRate = 15,
		brakeDecel = 60,
		coastDecel = 10,
		maxSteerAngleDeg = 18,
		steerResponseRate = 110,
		reverseEngageMaxForwardSpeed = 1.5,
		capacity = 10,
		unlockedByDefault = true,
		priority = "P1",
	},
}

local MODES: { [GameMode]: ModeSpec } = {
	Solo = {
		id = "Solo",
		maxPlayers = 1,
		enabled = true,
	},
	Duo = {
		id = "Duo",
		maxPlayers = 2,
		-- TODO(DEC-05): Duo disabled until 2-client sync passes Day 13 QA gate.
		enabled = false,
	},
}

local DEFAULTS = {
	Mode = "Solo" :: GameMode,
	VehicleId = "Bus" :: VehicleId,
	MaxHp = 100, -- TODO(DEC-05)
	MaxShield = 50, -- TODO(DEC-05)
	InitialHp = 100,
	InitialShield = 50,
	InitialRating = 3.0, -- 0..5 star baseline
	MinRating = 0.0,
	MaxRating = 5.0,
	LowHealthThresholdRatio = 0.20, -- Canon game5.md: <= 20% HP dizziness/red effect
	AfterHoursStartSeconds = 450, -- TODO(DEC-07): 07:30 into shift
	ShiftDurationSeconds = 660, -- TODO(DEC-07): 11:00 total target shift
	MaxStopCount = 6, -- Matches Stop_01..06 in Workspace.Map.Route.Stops (includes Stop_06 Cang - KCN)
	CollisionCashPenaltyRatio = 0.10, -- Canon game5.md: -10%
	MaxReprimands = 3, -- Canon game5.md: 3x reprimands = fired
}

local PHYSICS = {
	StopAlignMaxSpeed = 2.0, -- Studs/s threshold for StopAligned transition guard
	ReverseEngageMaxForwardSpeed = 2.0, -- Reverse guard threshold (studs/s)
	ServerSpeedSanityMultiplier = 1.25, -- GDD 04: MaxSpeed * dt * 1.25 anti-teleport cap
	ServerReverseSanityMultiplier = 1.15,
	SanityCheckIntervalSeconds = 0.25, -- GDD 04: verify displacement every 0.25s
	SpeedSanityMinAllowanceStuds = 1.5, -- Latency jitter margin (studs)
	MaxPhysicsStepSeconds = 0.25, -- Clamp delta-time spikes cleanly
}

local PENALTY = {
	ExitCashPenaltyRatio = 0.20, -- Brief + GDD MVP formula: -20% cash on active-driving exit
	ExitLootDropMin = 1, -- Drops 1-2 items across materials / accessories / items
	ExitLootDropMax = 2,
	ExitPenaltyCooldownSeconds = 1.5, -- Prevent duplicate penalty charge within same frame/incident
	LootCategories = { "materials", "accessories", "items" },
}

local RATE_LIMITS: { [ClientRemoteName]: RateLimitSpec } = {
	ClientSyncRequest = {
		capacity = 3,
		windowSeconds = 5,
	},
	StartShiftRequest = {
		capacity = 3,
		windowSeconds = 5,
	},
	VehicleActionIntent = {
		capacity = 6,
		windowSeconds = 2,
	},
	VehicleDriveInput = {
		capacity = 30,
		windowSeconds = 1,
	},
	CockpitRespondIntent = {
		capacity = 4,
		windowSeconds = 2,
	},
	PuzzleSubmitIntent = {
		capacity = 5,
		windowSeconds = 2,
	},
}

local UI = {
	HoldInspectDurationSeconds = 0.35, -- PC + Mobile hold bar spec
	HealthFadeOutSeconds = 3.0,
	RemoteWaitTimeoutSeconds = 5.0,
}

local GameConfig = deepFreeze({
	VEHICLES = VEHICLES,
	MODES = MODES,
	DEFAULTS = DEFAULTS,
	PHYSICS = PHYSICS,
	PENALTY = PENALTY,
	RATE_LIMITS = RATE_LIMITS,
	UI = UI,
})

return GameConfig
