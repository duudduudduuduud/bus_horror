--!strict
-- Smoke, negative, and regression tests for VehicleService & EconomyService:
-- Server-authoritative vehicle state, reverse guard, speed sanity rollback, no-exit lock & penalty formula.

local EconomyServiceModule = require("../../src/server/Services/EconomyService")
local RunServiceModule = require("../../src/server/Services/RunService")
local VehicleServiceModule = require("../../src/server/Systems/VehicleService")
local GameConfig = require("../../src/shared/Config/GameConfig")
local RoundPhase = require("../../src/shared/FSM/RoundPhase")
local VehiclePhase = require("../../src/shared/FSM/VehiclePhase")
local RemoteRegistry = require("../../src/shared/Network/RemoteRegistry")
local RateLimiter = require("../../src/shared/Util/RateLimiter")
local Validate = require("../../src/shared/Util/Validate")
local VehicleKinematics = require("../../src/shared/Util/VehicleKinematics")

local function createTestStack()
	local now = 500
	local snapshots: { { player: any, snapshot: any } } = {}
	local clockFn = function()
		return now
	end

	local runSvc = RunServiceModule.new({
		GameConfig = GameConfig,
		RoundPhase = RoundPhase,
		VehiclePhase = VehiclePhase,
		RemoteRegistry = RemoteRegistry,
		RateLimiter = RateLimiter,
		Validate = Validate,
		clockFn = clockFn,
		snapshotSink = function(player, snapshot)
			table.insert(snapshots, { player = player, snapshot = snapshot })
		end,
	})

	local econSvc = EconomyServiceModule.new({
		RunService = runSvc,
		GameConfig = GameConfig,
		Validate = Validate,
		clockFn = clockFn,
	})

	local vehSvc = VehicleServiceModule.new({
		RunService = runSvc,
		EconomyService = econSvc,
		GameConfig = GameConfig,
		VehiclePhase = VehiclePhase,
		RoundPhase = RoundPhase,
		VehicleKinematics = VehicleKinematics,
		clockFn = clockFn,
	})

	runSvc:setPenaltyHandler(econSvc)
	runSvc:setVehicleHandler(vehSvc)

	return runSvc, econSvc, vehSvc, snapshots, function(dt: number)
		now += dt
	end
end

local function startActiveShiftForPlayer(runSvc: any, vehSvc: any, userId: number)
	runSvc:createRunForPlayer({ UserId = userId, Name = `Player_{userId}` })
	assertTrue((runSvc:handleClientIntent(userId, "StartShiftRequest", { mode = "Solo", vehicleId = "Bus" })))
	assertTrue((runSvc:transitionRoundPhase(userId, "ActiveShift")))
	vehSvc:registerVehicle(userId, "Bus", { X = -141, Y = 4, Z = 118 })
end

describe("Server VehicleService & EconomyService", function()
	it(
		"[Smoke] drives forward, steers within +/-32 deg, enforces reverse guard and speed cap via remote intent",
		function()
			local runSvc, _, vehSvc = createTestStack()
			startActiveShiftForPlayer(runSvc, vehSvc, 10)

			-- Drive via VehicleDriveInput remote intent -> transitions ParkedDepot -> DrivingRoute
			for _ = 1, 25 do
				local ok = runSvc:handleClientIntent(10, "VehicleDriveInput", {
					throttle = 1,
					brake = 0,
					steer = 1,
				})
				assertTrue(ok)
			end

			assertEqual(runSvc:getVehiclePhase(10), "DrivingRoute")
			local vState = vehSvc:getVehicleState(10)
			assertNotNil(vState)
			assertTrue(vState.driverLocked)
			assertTrue(vState.kinematics.forwardSpeed > 0 and vState.kinematics.forwardSpeed <= 50)
			assertTrue(vState.kinematics.steerAngleDeg > 0 and vState.kinematics.steerAngleDeg <= 32)

			-- Bring up to high forward speed directly on server steps and test reverse guard
			for _ = 1, 30 do
				vehSvc:stepInput(10, { throttle = 1, brake = 0, steer = 0 }, 0.1)
			end
			local atCap = vehSvc:getVehicleState(10)
			assertEqual(atCap.kinematics.forwardSpeed, 50)

			local _, revGuarded = vehSvc:stepInput(10, { throttle = -1, brake = 0, steer = 0 }, 0.1)
			assertTrue(revGuarded.reverseBlockedByGuard)
			assertFalse(revGuarded.reverseEngaged)
			assertTrue(revGuarded.forwardSpeed < 50)
		end
	)

	it(
		"[Negative] blocks active-driving exit, transitions to ExitPenaltyTriggered, deducts cash and drops 1-2 loot items",
		function()
			local runSvc, econSvc, vehSvc, snapshots, advanceClock = createTestStack()
			startActiveShiftForPlayer(runSvc, vehSvc, 20)

			-- Grant cash + loot in all 3 brief categories (materials, accessories, items)
			assertTrue((econSvc:grantReward(20, "shift_loot_seed", 100, {
				{ category = "materials", id = "mat_bolt" },
				{ category = "accessories", id = "acc_freshener" },
				{ category = "items", id = "item_medkit" },
			})))
			-- Idempotent duplicate claim check (Regression)
			local dupOk = econSvc:grantReward(20, "shift_loot_seed", 999)
			assertFalse(dupOk)

			-- Start driving
			assertTrue((vehSvc:stepInput(20, { throttle = 1, brake = 0, steer = 0 }, 0.2)))
			assertEqual(runSvc:getVehiclePhase(20), "DrivingRoute")
			assertFalse(vehSvc:canExitSafely(20))

			-- Attempt to leave vehicle while driving (deterministically pick max drops = 2, item 1 each time)
			local allowed, penalty, msg = vehSvc:attemptExitDriver(20, function(minV, _maxV)
				return if minV == 1 and _maxV == 2 then 2 else 1
			end)
			assertFalse(allowed)
			assertNotNil(msg)
			assertTrue(penalty.applied)
			assertEqual(penalty.cashDeducted, 20) -- 20% of 100
			assertEqual(penalty.remainingCash, 80)
			assertEqual(#penalty.droppedLoot, 2)
			assertEqual(runSvc:getVehiclePhase(20), "ExitPenaltyTriggered")

			local snap = runSvc:getRunStateSnapshot(20)
			assertEqual(snap.onboardCash, 80)
			assertEqual(snap.lootCounts.materials + snap.lootCounts.accessories + snap.lootCounts.items, 1)
			assertEqual(snap.vehicleSpeed, 0)
			assertNotNil(snap.lastPenaltySummary)
			assertTrue(#snapshots > 0)

			-- Spamming exit immediately inside 1.5s cooldown must NOT double-charge penalty
			local _, secondPenalty = vehSvc:attemptExitDriver(20)
			assertFalse(secondPenalty.applied)
			assertEqual(runSvc:getRunStateSnapshot(20).onboardCash, 80)

			-- Clear incident and safely park in BuffRoomParked -> exit allowed with 0 penalty
			advanceClock(2.0)
			assertTrue((vehSvc:clearExitIncident(20, false)))
			assertTrue((runSvc:transitionVehiclePhase(20, "BuffRoomParked", { inBuffRoomZone = true })))
			assertTrue(vehSvc:canExitSafely(20))
			local safeAllowed, safePenalty = vehSvc:attemptExitDriver(20)
			assertTrue(safeAllowed)
			assertFalse(safePenalty.applied)
			assertEqual(runSvc:getRunStateSnapshot(20).onboardCash, 80)
		end
	)

	it(
		"[Negative] rejects teleport displacement exploits, rolls back position, and cleans up on PlayerRemoving",
		function()
			local runSvc, econSvc, vehSvc, _, advanceClock = createTestStack()
			startActiveShiftForPlayer(runSvc, vehSvc, 30)

			-- Valid step (10 studs in 0.25s <= 50*0.25*1.25 + 1.5 = 17.125)
			local ok1, pos1 = vehSvc:validatePositionStep(30, { X = -141, Y = 4, Z = 108 }, 0.25)
			assertTrue(ok1)
			assertEqual(pos1.Z, 108)

			-- Exploit teleport (200 studs in 0.25s) -> rejected and rolled back to Z = 108
			local ok2, rollbackPos, err2 = vehSvc:validatePositionStep(30, { X = -141, Y = 4, Z = -92 }, 0.25)
			assertFalse(ok2)
			assertNotNil(err2)
			assertEqual(rollbackPos.Z, 108)
			assertEqual(vehSvc:getVehicleState(30).rollbackCount, 1)

			-- Empty-bag exit penalty edge case (0 cash, 0 loot) must not go negative or error
			assertTrue((vehSvc:stepInput(30, { throttle = 1, brake = 0, steer = 0 }, 0.1)))
			local emptyAllowed, emptyPenalty = vehSvc:attemptExitDriver(30)
			assertFalse(emptyAllowed)
			assertTrue(emptyPenalty.applied)
			assertEqual(emptyPenalty.cashDeducted, 0)
			assertEqual(#emptyPenalty.droppedLoot, 0)

			-- Driver cannot accelerate when role == Conductor or RoundPhase ~= ActiveShift
			runSvc:getServerState(30).role = "Conductor"
			local roleOk, _, roleErr = vehSvc:stepInput(30, { throttle = 1, brake = 0, steer = 0 }, 0.1)
			assertFalse(roleOk)
			assertNotNil(roleErr)
			runSvc:getServerState(30).role = "Driver"

			-- Clear incident, enter StopAligned, verify door-open blocks departure until closed
			advanceClock(2.0)
			assertTrue((vehSvc:clearExitIncident(30, false)))
			assertTrue((runSvc:transitionVehiclePhase(30, "StopAligned", { inAlignmentZone = true, speed = 1.0 })))
			assertTrue((vehSvc:setDoorClosed(30, false)))
			local departOk, _, departErr = vehSvc:stepInput(30, { throttle = 1, brake = 0, steer = 0 }, 0.1)
			assertFalse(departOk)
			assertNotNil(departErr)
			assertTrue((vehSvc:setDoorClosed(30, true)))
			assertTrue((vehSvc:stepInput(30, { throttle = 1, brake = 0, steer = 0 }, 0.1)))

			-- Routing VehicleActionIntent Exit through RunService triggers EconomyService penalty
			econSvc:grantReward(30, "route_leg_1", 50, {
				{ category = "materials", id = "mat_wire" },
			})
			assertTrue((runSvc:handleClientIntent(30, "VehicleActionIntent", { action = "Exit" })))
			assertEqual(runSvc:getVehiclePhase(30), "ExitPenaltyTriggered")
			assertEqual(runSvc:getRunStateSnapshot(30).onboardCash, 40)
			assertEqual(runSvc:getRunStateSnapshot(30).lootCounts.materials, 0)

			-- PlayerRemoving cleanup leaves zero dangling vehicle or penalty state
			vehSvc:removePlayer(30)
			econSvc:clearPlayer(30)
			runSvc:removePlayer(30)
			assertNil(vehSvc:getVehicleState(30))
			assertFalse(runSvc:hasRunState(30))
		end
	)

	it(
		"[Smoke] drives attached runtime constraint bundle (VectorVelocity & AlignOrientation) and halts on exit incident",
		function()
			local runSvc, _, vehSvc = createTestStack()
			startActiveShiftForPlayer(runSvc, vehSvc, 40)

			local fakeVel = { VectorVelocity = { X = 0, Y = 0, Z = 0 } }
			local fakeAlign = { CFrame = { yawRad = 0 } }
			vehSvc:attachRuntimeVehicle(40, {
				linearVelocity = fakeVel,
				alignOrientation = fakeAlign,
				yawRad = 0,
			})

			assertTrue((vehSvc:stepInput(40, { throttle = 1, brake = 0, steer = 1 }, 0.5)))
			assertTrue((vehSvc:stepRuntimeFrame(40, 0.5)))
			assertTrue(fakeVel.VectorVelocity.Z < -5)
			assertTrue(vehSvc:getRuntimeVehicle(40) ~= nil)

			-- Exit penalty must immediately zero runtime LinearVelocity
			vehSvc:attemptExitDriver(40)
			assertTrue((vehSvc:stepRuntimeFrame(40, 0.1)))
			assertEqual(fakeVel.VectorVelocity.X, 0)
			assertEqual(fakeVel.VectorVelocity.Z, 0)
		end
	)
end)
