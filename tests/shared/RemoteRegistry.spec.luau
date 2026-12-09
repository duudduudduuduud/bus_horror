--!strict
-- Unit tests for RemoteRegistry contract directions and strict payload validation.

local RemoteRegistry = require("../../src/shared/Network/RemoteRegistry")

describe("RemoteRegistry", function()
	it("distinguishes ClientToServer intents from ServerToClient sync", function()
		assertTrue(RemoteRegistry.isClientToServer("ClientSyncRequest"))
		assertTrue(RemoteRegistry.isClientToServer("StartShiftRequest"))
		assertTrue(RemoteRegistry.isClientToServer("VehicleActionIntent"))
		assertTrue(RemoteRegistry.isClientToServer("VehicleDriveInput"))
		assertTrue(RemoteRegistry.isClientToServer("CockpitRespondIntent"))
		assertTrue(RemoteRegistry.isClientToServer("PuzzleSubmitIntent"))
		assertFalse(RemoteRegistry.isClientToServer("StateSnapshotSync"))
		assertFalse(RemoteRegistry.isClientToServer("InjectCashRemote"))
	end)

	it("accepts well-formed payloads and rejects spoofed extra keys", function()
		local ok, clean = RemoteRegistry.validatePayload("StartShiftRequest", {
			mode = "Solo",
			vehicleId = "Bus",
		})
		assertTrue(ok)
		assertEqual(clean.mode, "Solo")
		assertEqual(clean.vehicleId, "Bus")

		local spoofOk, _, spoofErr = RemoteRegistry.validatePayload("StartShiftRequest", {
			mode = "Solo",
			vehicleId = "Bus",
			onboardCash = 999999,
		})
		assertFalse(spoofOk)
		assertNotNil(spoofErr)
	end)

	it("rejects malformed types, NaN, oversize strings, and deep puzzle payloads", function()
		local nanOk = RemoteRegistry.validatePayload("CockpitRespondIntent", {
			npcId = "npc_1",
			answerIndex = 0 / 0,
		})
		assertFalse(nanOk)

		local longIdOk = RemoteRegistry.validatePayload("CockpitRespondIntent", {
			npcId = string.rep("x", 65),
			answerIndex = 1,
		})
		assertFalse(longIdOk)

		local badActionOk = RemoteRegistry.validatePayload("VehicleActionIntent", {
			action = "TeleportToFinish",
		})
		assertFalse(badActionOk)

		local deepPuzzleOk = RemoteRegistry.validatePayload("PuzzleSubmitIntent", {
			puzzleId = "p1",
			submission = { nested = { tooDeep = { level3 = true } } },
		})
		assertFalse(deepPuzzleOk)

		local validPuzzleOk = RemoteRegistry.validatePayload("PuzzleSubmitIntent", {
			puzzleId = "p_dots_1",
			submission = { pairs = "1-2,3-4", elapsed = 12 },
		})
		assertTrue(validPuzzleOk)

		-- VehicleDriveInput validation: valid, NaN, out-of-range, spoofed keys
		assertTrue((RemoteRegistry.validatePayload("VehicleDriveInput", {
			throttle = 0.8,
			brake = 0,
			steer = -0.5,
		})))
		assertFalse(RemoteRegistry.validatePayload("VehicleDriveInput", {
			throttle = 2.5,
			brake = 0,
			steer = 0,
		}))
		assertFalse(RemoteRegistry.validatePayload("VehicleDriveInput", {
			throttle = 0 / 0,
			brake = 0,
			steer = 0,
		}))
		assertFalse(RemoteRegistry.validatePayload("VehicleDriveInput", {
			throttle = 1,
			brake = 0,
			steer = 0,
			speedCapOverride = 999,
		}))
	end)
end)
