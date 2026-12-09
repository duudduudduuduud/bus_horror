--!strict
-- Unit tests for VehicleKinematics: acceleration, brake curve, steering cap, speed cap, reverse guard, displacement sanity.

local GameConfig = require("../../src/shared/Config/GameConfig")
local VehicleKinematics = require("../../src/shared/Util/VehicleKinematics")

describe("VehicleKinematics", function()
	it("accelerates smoothly, clamps steering to +/-maxSteerAngleDeg, and enforces forward speed cap", function()
		local spec = GameConfig.VEHICLES.Bus
		local state = VehicleKinematics.createInitialState()

		-- Step 3 seconds at full throttle & full steer right -> capped at maxSpeed (50) & maxSteerAngleDeg (32)
		for _ = 1, 30 do
			state = VehicleKinematics.step(state, { throttle = 1, brake = 0, steer = 1 }, spec, 0.1)
		end

		assertEqual(state.forwardSpeed, spec.maxSpeed)
		assertEqual(state.steerAngleDeg, spec.maxSteerAngleDeg)
		assertFalse(state.reverseEngaged)
		assertFalse(state.isBraking)

		-- Input sanitization clamps out-of-range and NaN/inf inputs cleanly
		local sanitized = VehicleKinematics.sanitizeInput(999, -5, 0 / 0)
		assertEqual(sanitized.throttle, 1)
		assertEqual(sanitized.brake, 0)
		assertEqual(sanitized.steer, 0)
	end)

	it("enforces brake deceleration and reverse guard before engaging reverse up to -reverseSpeed", function()
		local spec = GameConfig.VEHICLES.Bus
		local state = VehicleKinematics.createInitialState()
		state.forwardSpeed = 40

		-- Pressing reverse while moving forward > 2.0 studs/s triggers reverse guard & brakes instead of reversing
		local guarded = VehicleKinematics.step(state, { throttle = -1, brake = 0, steer = 0 }, spec, 0.1)
		assertTrue(guarded.reverseBlockedByGuard)
		assertTrue(guarded.isBraking)
		assertFalse(guarded.reverseEngaged)
		assertTrue(guarded.forwardSpeed < 40 and guarded.forwardSpeed > 0)

		-- Apply braking until below reverseEngageMaxForwardSpeed threshold
		state = guarded
		for _ = 1, 10 do
			state = VehicleKinematics.step(state, { throttle = -1, brake = 0, steer = 0 }, spec, 0.1)
		end
		assertTrue(state.forwardSpeed <= spec.reverseEngageMaxForwardSpeed)

		-- Continue holding negative throttle -> reverse engages and is capped at -reverseSpeed (-18)
		for _ = 1, 30 do
			state = VehicleKinematics.step(state, { throttle = -1, brake = 0, steer = 0 }, spec, 0.1)
		end
		assertTrue(state.reverseEngaged)
		assertEqual(state.forwardSpeed, -spec.reverseSpeed)
	end)

	it("validates displacement against server speed sanity multiplier and rejects teleports / NaN", function()
		local spec = GameConfig.VEHICLES.Bus
		local p0 = { X = 0, Y = 4, Z = 0 }

		-- Normal step at 50 studs/s for 0.25s = 12.5 studs (max allowed = 50 * 0.25 * 1.25 + 1.5 = 17.125)
		local pOk = { X = 0, Y = 4, Z = -12.5 }
		local ok, err = VehicleKinematics.validateDisplacement(p0, pOk, spec, 0.25, { X = 0, Y = 0, Z = -1 })
		assertTrue(ok)
		assertNil(err)

		-- Teleport / speedhack step (40 studs in 0.25s) -> rejected
		local pTp = { X = 0, Y = 4, Z = -40 }
		local tpOk, tpErr = VehicleKinematics.validateDisplacement(p0, pTp, spec, 0.25, { X = 0, Y = 0, Z = -1 })
		assertFalse(tpOk)
		assertNotNil(tpErr)

		-- Fast backward speedhack exceeding reverse cap (12 studs reverse in 0.25s; max = 18 * 0.25 * 1.15 + 1.5 = 6.675)
		local pRevHack = { X = 0, Y = 4, Z = 12 }
		local revOk = VehicleKinematics.validateDisplacement(p0, pRevHack, spec, 0.25, { X = 0, Y = 0, Z = -1 })
		assertFalse(revOk)

		-- NaN coordinate -> rejected
		local nanOk = VehicleKinematics.validateDisplacement(p0, { X = 0 / 0, Y = 4, Z = 0 }, spec, 0.25)
		assertFalse(nanOk)
	end)

	it("computes clockwise/counter-clockwise yaw deltas proportionally to speed and steer angle", function()
		-- Stationary vehicle must not rotate on the spot
		assertEqual(VehicleKinematics.computeYawDelta(0, 32, 0.1), 0)
		-- Moving forward while steering right (+32 deg) turns clockwise (negative yaw delta)
		local rightYaw = VehicleKinematics.computeYawDelta(50, 32, 0.1, 13)
		assertTrue(rightYaw < -0.2 and rightYaw > -0.3)
		-- Moving forward while steering left (-32 deg) turns counter-clockwise (positive yaw delta)
		local leftYaw = VehicleKinematics.computeYawDelta(50, -32, 0.1, 13)
		assertTrue(leftYaw > 0.2 and leftYaw < 0.3)
	end)
end)
