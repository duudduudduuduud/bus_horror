--!strict
-- Unit & negative tests for Client BusController: input separation, reverse guard, speed cap, exit blocking UI.

local BusController = require("../../src/client/Controllers/BusController")
local RunController = require("../../src/client/Controllers/RunController")
local AssetContracts = require("../../src/shared/Config/AssetContracts")
local GameConfig = require("../../src/shared/Config/GameConfig")
local VehiclePhase = require("../../src/shared/FSM/VehiclePhase")
local RemoteRegistry = require("../../src/shared/Network/RemoteRegistry")
local VehicleKinematics = require("../../src/shared/Util/VehicleKinematics")

local function makeTestBusController()
	local sent: { { remote: string, payload: any } } = {}
	local sounds: { string } = {}
	local warnings: { string } = {}
	local now = 100

	local function makeFakeRemote(name: string)
		return {
			FireServer = function(_self, payload)
				table.insert(sent, { remote = name, payload = payload })
			end,
		}
	end

	local rc = RunController.new({
		RemoteRegistry = RemoteRegistry,
		remotes = {
			VehicleDriveInput = makeFakeRemote("VehicleDriveInput"),
			VehicleActionIntent = makeFakeRemote("VehicleActionIntent"),
		},
	})

	local bus = BusController.new({
		RunController = rc,
		GameConfig = GameConfig,
		VehicleKinematics = VehicleKinematics,
		VehiclePhase = VehiclePhase,
		AssetContracts = AssetContracts,
		clockFn = function()
			return now
		end,
		soundSink = function(contractId)
			table.insert(sounds, contractId)
		end,
		warningSink = function(msg)
			table.insert(warnings, msg)
		end,
	})

	return bus, rc, sent, sounds, warnings, function(dt: number)
		now += dt
	end
end

describe("Client BusController", function()
	it("separates client driving input from server state and clamps speed/steer/reverse guard", function()
		local bus, rc, sent, _, _, advanceClock = makeTestBusController()

		-- Before ActiveShift, driving input must NOT transmit VehicleDriveInput or accelerate
		bus:setRawInput(1, 0, 1)
		local preStep = bus:step(0.1)
		assertFalse(preStep.canDrive)
		assertEqual(#sent, 0)
		assertEqual(preStep.forwardSpeed, 0)

		-- Server enters ActiveShift + DrivingRoute
		rc:applySnapshot({
			roundPhase = "ActiveShift",
			vehiclePhase = "DrivingRoute",
			vehicleId = "Bus",
			mode = "Solo",
			exitLocked = true,
			isAfterHours = false,
		})

		bus:setRawInput(5.0, 0, -2.0) -- Oversized client inputs clamped cleanly
		local out = nil
		for _ = 1, 25 do
			advanceClock(0.1)
			out = bus:step(0.1)
		end

		assertTrue(out.canDrive)
		assertEqual(out.forwardSpeed, 50) -- Capped at Bus maxSpeed
		assertEqual(out.steerAngleDeg, -32) -- Capped at -32 deg
		assertTrue(#sent >= 1)
		assertEqual(sent[#sent].remote, "VehicleDriveInput")
		assertEqual(sent[#sent].payload.throttle, 1)
		assertEqual(sent[#sent].payload.steer, -1)

		-- Holding reverse at 50 studs/s triggers reverse guard instead of jumping backward
		bus:setRawInput(-1, 0, 0)
		local guarded = bus:step(0.1)
		assertTrue(guarded.reverseBlockedByGuard)
		assertTrue(guarded.isBraking)
		assertFalse(guarded.reverseEngaged)
	end)

	it("blocks local exit while active driving and plays only state-valid sound cues", function()
		local bus, rc, sent, sounds, warnings = makeTestBusController()

		-- Lobby -> ParkedDepot -> horn sound is invalid in Lobby, exit allowed
		bus:requestHorn()
		assertEqual(#sounds, 0)
		assertTrue(bus:isExitAllowed())

		-- ActiveShift + DrivingRoute -> exit blocked locally, warning emitted, horn valid
		rc:applySnapshot({
			roundPhase = "ActiveShift",
			vehiclePhase = "DrivingRoute",
			vehicleId = "Bus",
			mode = "Solo",
			exitLocked = true,
			isAfterHours = false,
		})
		assertFalse(bus:isExitAllowed())
		local exitOk, exitErr = bus:requestExit(false)
		assertFalse(exitOk)
		assertNotNil(exitErr)
		assertEqual(#warnings, 1)

		bus:requestHorn()
		assertEqual(#sounds, 1)
		assertEqual(sounds[1], "BH_SFX_Horn")
		assertEqual(sent[1].remote, "VehicleActionIntent")

		-- Safe park at BuffRoomParked unlocks exit cleanly
		rc:applySnapshot({
			roundPhase = "ActiveShift",
			vehiclePhase = "BuffRoomParked",
			vehicleId = "Bus",
			mode = "Solo",
			exitLocked = false,
			isAfterHours = false,
		})
		assertTrue(bus:isExitAllowed())
	end)
end)
