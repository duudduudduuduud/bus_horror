--!strict
-- Unit tests for authoritative Server RunService: per-player RunState, isolation, intent gate, and cleanup.

local RunServiceModule = require("../../src/server/Services/RunService")
local GameConfig = require("../../src/shared/Config/GameConfig")
local RoundPhase = require("../../src/shared/FSM/RoundPhase")
local VehiclePhase = require("../../src/shared/FSM/VehiclePhase")
local RemoteRegistry = require("../../src/shared/Network/RemoteRegistry")
local RateLimiter = require("../../src/shared/Util/RateLimiter")
local Validate = require("../../src/shared/Util/Validate")

local function createTestRunService()
	local now = 1000
	local pushedSnapshots: { { player: any, snapshot: any } } = {}
	local service = RunServiceModule.new({
		GameConfig = GameConfig,
		RoundPhase = RoundPhase,
		VehiclePhase = VehiclePhase,
		RemoteRegistry = RemoteRegistry,
		RateLimiter = RateLimiter,
		Validate = Validate,
		clockFn = function()
			return now
		end,
		snapshotSink = function(player, snapshot)
			table.insert(pushedSnapshots, { player = player, snapshot = snapshot })
		end,
	})
	return service, pushedSnapshots, function(dt: number)
		now += dt
	end
end

describe("Server RunService", function()
	it("creates isolated RunState per player and prevents snapshot mutation from affecting server", function()
		local svc, snapshots = createTestRunService()
		local snapA = svc:createRunForPlayer({ UserId = 101, Name = "DriverA" })
		local snapB = svc:createRunForPlayer({ UserId = 202, Name = "DriverB" })

		assertEqual(svc:getActiveSessionCount(), 2)
		assertEqual(snapA.roundPhase, "Lobby")
		assertEqual(snapA.vehiclePhase, "ParkedDepot")
		assertEqual(snapA.overallStars, 3.0)
		assertTrue(snapA.runId ~= snapB.runId)
		assertEqual(#snapshots, 2)

		-- Attempt to mutate client-received snapshot table; server RunState must stay untouched.
		snapA.onboardCash = 99999
		snapA.roundPhase = "Ended"
		snapA.rating.attitude = 5.0
		local freshA = svc:getRunStateSnapshot(101)
		assertEqual(freshA.onboardCash, 0)
		assertEqual(freshA.roundPhase, "Lobby")
		assertEqual(freshA.rating.attitude, 3.0)
	end)

	it("validates intents, enforces shift/vehicle transitions, and blocks duplicate starts", function()
		local svc = createTestRunService()
		svc:createRunForPlayer({ UserId = 1, Name = "SoloPlayer" })

		-- Vehicle action before ActiveShift must fail
		local preDriveOk = svc:handleClientIntent(1, "VehicleActionIntent", { action = "Horn" })
		assertFalse(preDriveOk)

		-- Disabled mode Duo rejected
		local duoOk = svc:handleClientIntent(1, "StartShiftRequest", { mode = "Duo", vehicleId = "Bus" })
		assertFalse(duoOk)

		-- Valid Solo Bus start -> ShiftBriefing
		local startOk = svc:handleClientIntent(1, "StartShiftRequest", { mode = "Solo", vehicleId = "Bus" })
		assertTrue(startOk)
		assertEqual(svc:getRoundPhase(1), "ShiftBriefing")

		-- Second start request while already in ShiftBriefing must be rejected
		local dupStartOk = svc:handleClientIntent(1, "StartShiftRequest", { mode = "Solo", vehicleId = "Bus" })
		assertFalse(dupStartOk)

		-- Server advances shift to ActiveShift and vehicle to DrivingRoute
		assertTrue((svc:transitionRoundPhase(1, "ActiveShift")))
		assertTrue((svc:transitionVehiclePhase(1, "DrivingRoute")))

		-- Now client horn intent succeeds, and exit while driving triggers ExitPenaltyTriggered
		assertTrue((svc:handleClientIntent(1, "VehicleActionIntent", { action = "Horn" })))
		assertTrue((svc:handleClientIntent(1, "VehicleActionIntent", { action = "Exit" })))
		assertEqual(svc:getVehiclePhase(1), "ExitPenaltyTriggered")
	end)

	it("rate-limits spammers and cleans up RunState completely on PlayerRemoving", function()
		local svc, _, advanceClock = createTestRunService()
		svc:createRunForPlayer({ UserId = 77, Name = "Spammer" })

		-- ClientSyncRequest capacity is 3 in 5s
		assertTrue((svc:handleClientIntent(77, "ClientSyncRequest", {})))
		assertTrue((svc:handleClientIntent(77, "ClientSyncRequest", {})))
		assertTrue((svc:handleClientIntent(77, "ClientSyncRequest", {})))
		local fourthOk, fourthErr = svc:handleClientIntent(77, "ClientSyncRequest", {})
		assertFalse(fourthOk)
		assertEqual(fourthErr, "rate limited")

		advanceClock(6)
		assertTrue((svc:handleClientIntent(77, "ClientSyncRequest", {})))

		svc:removePlayer(77)
		assertFalse(svc:hasRunState(77))
		assertEqual(svc:getActiveSessionCount(), 0)
		assertNil(svc:getRunStateSnapshot(77))
	end)
end)
