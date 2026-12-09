--!strict
-- Pure deterministic vehicle kinematics solver shared between client input shaping (BusController)
-- and authoritative server verification (VehicleService). Never mutates game state.

local GameConfig = require("../Config/GameConfig")
local RunTypes = require("../Types/RunTypes")
local Validate = require("./Validate")

type VehicleSpec = RunTypes.VehicleSpec
type VehicleDriveInputPayload = RunTypes.VehicleDriveInputPayload
type VehicleKinematicState = RunTypes.VehicleKinematicState

export type Vec3Like = {
	X: number,
	Y: number,
	Z: number,
}

local VehicleKinematics = {}

local function finiteOrZero(value: unknown): number
	if typeof(value) ~= "number" or not Validate.isFinite(value) then
		return 0
	end
	return value
end

local function moveTowards(current: number, target: number, maxDelta: number): number
	local diff = target - current
	if math.abs(diff) <= maxDelta then
		return target
	end
	return current + math.sign(diff) * maxDelta
end

function VehicleKinematics.createInitialState(): VehicleKinematicState
	return {
		forwardSpeed = 0,
		steerAngleDeg = 0,
		reverseEngaged = false,
		isBraking = false,
		reverseBlockedByGuard = false,
	}
end

function VehicleKinematics.sanitizeInput(
	rawThrottle: unknown,
	rawBrake: unknown,
	rawSteer: unknown
): VehicleDriveInputPayload
	local throttle = math.clamp(finiteOrZero(rawThrottle), -1, 1)
	local brake = math.clamp(finiteOrZero(rawBrake), 0, 1)
	local steer = math.clamp(finiteOrZero(rawSteer), -1, 1)
	return {
		throttle = throttle,
		brake = brake,
		steer = steer,
	}
end

function VehicleKinematics.step(
	state: VehicleKinematicState,
	rawInput: VehicleDriveInputPayload,
	spec: VehicleSpec,
	dt: number
): VehicleKinematicState
	local clampedDt = math.clamp(finiteOrZero(dt), 0, GameConfig.PHYSICS.MaxPhysicsStepSeconds)
	local clean = VehicleKinematics.sanitizeInput(rawInput.throttle, rawInput.brake, rawInput.steer)
	local speed = math.clamp(finiteOrZero(state.forwardSpeed), -spec.reverseSpeed, spec.maxSpeed)
	local steerAngle = math.clamp(finiteOrZero(state.steerAngleDeg), -spec.maxSteerAngleDeg, spec.maxSteerAngleDeg)

	-- Smoothing steer angle toward target within maxSteerAngleDeg (e.g. +/- 32 deg for Bus)
	local targetSteer = clean.steer * spec.maxSteerAngleDeg
	steerAngle = moveTowards(steerAngle, targetSteer, spec.steerResponseRate * clampedDt)
	steerAngle = math.clamp(steerAngle, -spec.maxSteerAngleDeg, spec.maxSteerAngleDeg)

	local reverseThreshold = spec.reverseEngageMaxForwardSpeed
	local reverseBlocked = false
	local reverseEngaged = false
	local isBraking = clean.brake > 0.01

	if clampedDt > 0 then
		if isBraking then
			-- Explicit brake overrides throttle and decelerates toward 0
			speed = moveTowards(speed, 0, spec.brakeDecel * clean.brake * clampedDt)
		elseif clean.throttle > 0.01 then
			-- Accelerate forward (if currently reversing, brake down quickly first)
			if speed < 0 then
				speed = moveTowards(speed, 0, spec.brakeDecel * clean.throttle * clampedDt)
			else
				speed = math.min(spec.maxSpeed, speed + spec.accelRate * clean.throttle * clampedDt)
			end
		elseif clean.throttle < -0.01 then
			-- Reverse guard: if still moving forward faster than threshold, brake first instead of snapping into reverse
			if speed > reverseThreshold then
				reverseBlocked = true
				isBraking = true
				speed = math.max(0, speed - spec.brakeDecel * math.abs(clean.throttle) * clampedDt)
			else
				reverseEngaged = true
				speed = math.max(-spec.reverseSpeed, speed + spec.reverseAccelRate * clean.throttle * clampedDt)
			end
		else
			-- Natural coasting friction toward 0
			speed = moveTowards(speed, 0, spec.coastDecel * clampedDt)
		end
	elseif clean.throttle < -0.01 and speed > reverseThreshold then
		reverseBlocked = true
		isBraking = true
	end

	speed = math.clamp(speed, -spec.reverseSpeed, spec.maxSpeed)

	return {
		forwardSpeed = speed,
		steerAngleDeg = steerAngle,
		reverseEngaged = reverseEngaged or (speed < -0.05),
		isBraking = isBraking,
		reverseBlockedByGuard = reverseBlocked,
	}
end

function VehicleKinematics.computeYawDelta(
	forwardSpeed: number,
	steerAngleDeg: number,
	dt: number,
	wheelbaseStuds: number?
): number
	local speed = finiteOrZero(forwardSpeed)
	local steerDeg = finiteOrZero(steerAngleDeg)
	local clampedDt = math.clamp(finiteOrZero(dt), 0, GameConfig.PHYSICS.MaxPhysicsStepSeconds)
	local wheelbase = math.max(4, finiteOrZero(wheelbaseStuds or 13))
	if clampedDt <= 0 or math.abs(speed) < 0.05 or math.abs(steerDeg) < 0.05 then
		return 0
	end
	return -(speed / wheelbase) * math.tan(math.rad(steerDeg)) * clampedDt
end

function VehicleKinematics.validateDisplacement(
	prevPos: Vec3Like,
	nextPos: Vec3Like,
	spec: VehicleSpec,
	dt: number,
	facingUnit: Vec3Like?
): (boolean, string?, number)
	if typeof(prevPos) ~= "table" or typeof(nextPos) ~= "table" then
		-- Roblox Vector3 has typeof == "Vector3" while mock tables in Lune have "table"
		if typeof(prevPos :: any) ~= "Vector3" or typeof(nextPos :: any) ~= "Vector3" then
			return false, "invalid position vector type", 0
		end
	end

	local px, py, pz = prevPos.X, prevPos.Y, prevPos.Z
	local nx, ny, nz = nextPos.X, nextPos.Y, nextPos.Z
	if
		not Validate.isFinite(px)
		or not Validate.isFinite(py)
		or not Validate.isFinite(pz)
		or not Validate.isFinite(nx)
		or not Validate.isFinite(ny)
		or not Validate.isFinite(nz)
	then
		return false, "non-finite position coordinate", 0
	end

	local safeDt = finiteOrZero(dt)
	if safeDt <= 0 then
		return false, "non-positive dt for sanity check", 0
	end

	local dx = nx - px
	local dy = ny - py
	local dz = nz - pz
	local dist = math.sqrt(dx * dx + dy * dy + dz * dz)

	local maxAllowedDist = (spec.maxSpeed * safeDt * GameConfig.PHYSICS.ServerSpeedSanityMultiplier)
		+ GameConfig.PHYSICS.SpeedSanityMinAllowanceStuds
	if dist > maxAllowedDist then
		return false,
			`displacement sanity exceeded ({string.format("%.2f", dist)} > {string.format("%.2f", maxAllowedDist)})`,
			dist
	end

	if facingUnit ~= nil then
		local fx, fy, fz = facingUnit.X, facingUnit.Y, facingUnit.Z
		if Validate.isFinite(fx) and Validate.isFinite(fy) and Validate.isFinite(fz) then
			local fLen = math.sqrt(fx * fx + fy * fy + fz * fz)
			if fLen > 0.001 then
				local forwardProj = (dx * fx + dy * fy + dz * fz) / fLen
				if forwardProj < 0 then
					local maxReverseDist = (
						spec.reverseSpeed
						* safeDt
						* GameConfig.PHYSICS.ServerReverseSanityMultiplier
					) + GameConfig.PHYSICS.SpeedSanityMinAllowanceStuds
					if -forwardProj > maxReverseDist then
						return false,
							`reverse speed sanity exceeded ({string.format("%.2f", -forwardProj)} > {string.format(
								"%.2f",
								maxReverseDist
							)})`,
							dist
					end
				end
			end
		end
	end

	return true, nil, dist
end

return VehicleKinematics
