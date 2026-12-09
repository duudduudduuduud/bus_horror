--!strict
-- Unit tests for RoundPhase FSM and VehiclePhase FSM transitions and guards.

local RoundPhase = require("../../src/shared/FSM/RoundPhase")
local VehiclePhase = require("../../src/shared/FSM/VehiclePhase")

describe("RoundPhase FSM", function()
	it("walks full legal shift lifecycle and supports replay from Ended", function()
		local fsm = RoundPhase.new()
		assertEqual(fsm:getState(), "Lobby")

		local ok1 = fsm:transition("ShiftBriefing", {
			mode = "Solo",
			vehicleId = "Bus",
			vehicleUnlocked = true,
			hasActiveRun = false,
		})
		assertTrue(ok1)
		assertEqual(fsm:getState(), "ShiftBriefing")

		assertTrue(fsm:transition("ActiveShift"))
		assertTrue(RoundPhase.isGameplayActive(fsm:getState()))

		assertTrue(fsm:transition("IncidentLock"))
		assertTrue(RoundPhase.isGameplayActive(fsm:getState()))

		assertTrue(fsm:transition("ActiveShift"))
		assertTrue(fsm:transition("DepotSettlement"))
		assertTrue(RoundPhase.isTerminal(fsm:getState()))

		assertTrue(fsm:transition("Ended"))
		assertTrue(fsm:transition("Lobby"))
		assertEqual(fsm:getState(), "Lobby")
	end)

	it("rejects illegal transitions such as DepotSettlement -> ActiveShift or Lobby -> ActiveShift", function()
		local fsm = RoundPhase.new("Lobby")
		local directOk, directErr = fsm:transition("ActiveShift")
		assertFalse(directOk)
		assertNotNil(directErr)

		local settlementFsm = RoundPhase.new("DepotSettlement")
		local backOk = settlementFsm:transition("ActiveShift")
		assertFalse(backOk)
		assertEqual(settlementFsm:getState(), "DepotSettlement")
	end)

	it("enforces briefing guards for disabled mode, locked vehicle, and active run", function()
		local fsm = RoundPhase.new()
		local disabledOk = fsm:transition("ShiftBriefing", {
			mode = "Duo",
			vehicleId = "Bus",
			vehicleUnlocked = true,
			hasActiveRun = false,
		})
		assertFalse(disabledOk)

		local lockedOk = fsm:transition("ShiftBriefing", {
			mode = "Solo",
			vehicleId = "Bus",
			vehicleUnlocked = false,
			hasActiveRun = false,
		})
		assertFalse(lockedOk)

		local dupOk = fsm:transition("ShiftBriefing", {
			mode = "Solo",
			vehicleId = "Bus",
			vehicleUnlocked = true,
			hasActiveRun = true,
		})
		assertFalse(dupOk)
	end)
end)

describe("VehiclePhase FSM", function()
	it("enforces alignment zone speed limit and door close guards", function()
		local fsm = VehiclePhase.new()
		assertEqual(fsm:getState(), "ParkedDepot")
		assertTrue(VehiclePhase.canExitVehicleSafely(fsm:getState()))

		-- Cannot skip DrivingRoute straight to StopAligned
		assertFalse(fsm:transition("StopAligned", { inAlignmentZone = true, speed = 0 }))

		assertTrue(fsm:transition("DrivingRoute"))
		assertFalse(VehiclePhase.canExitVehicleSafely(fsm:getState()))

		-- Too fast or outside zone -> rejected
		assertFalse(fsm:transition("StopAligned", { inAlignmentZone = false, speed = 0 }))
		assertFalse(fsm:transition("StopAligned", { inAlignmentZone = true, speed = 5 }))
		assertFalse(fsm:transition("StopAligned", { inAlignmentZone = true, speed = 0 / 0 }))

		-- Within alignment zone and <= 2.0 studs/s -> accepted
		assertTrue(fsm:transition("StopAligned", { inAlignmentZone = true, speed = 2.0 }))

		-- Cannot drive off while doors open or pending medical rescue
		assertFalse(fsm:transition("DrivingRoute", { doorClosed = false, hasPendingMedicalRescue = false }))
		assertFalse(fsm:transition("DrivingRoute", { doorClosed = true, hasPendingMedicalRescue = true }))
		assertTrue(fsm:transition("DrivingRoute", { doorClosed = true, hasPendingMedicalRescue = false }))
	end)

	it("handles ExitPenaltyTriggered and safe BuffRoomParked exit policy", function()
		local fsm = VehiclePhase.new("DrivingRoute")

		assertFalse(fsm:transition("ExitPenaltyTriggered", { exitedSeatWhileMoving = false }))
		assertTrue(fsm:transition("ExitPenaltyTriggered", { exitedSeatWhileMoving = true }))
		assertTrue(fsm:transition("DrivingRoute", { incidentCleared = true }))

		assertTrue(fsm:transition("BuffRoomParked", { inBuffRoomZone = true }))
		assertTrue(VehiclePhase.canExitVehicleSafely(fsm:getState()))
	end)
end)
