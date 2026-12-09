--!strict
-- VehiclePhase FSM enforcing vehicle alignment, stop/buff parking, and no-exit guards.

local GameConfig = require("../Config/GameConfig")
local RunTypes = require("../Types/RunTypes")
local Validate = require("../Util/Validate")
local StateMachine = require("./StateMachine")

type VehiclePhase = RunTypes.VehiclePhase
type VehicleTransitionContext = RunTypes.VehicleTransitionContext
type VehiclePhaseMachine = StateMachine.StateMachine<VehiclePhase, VehicleTransitionContext>

local Phases = table.freeze({
	ParkedDepot = "ParkedDepot" :: VehiclePhase,
	DrivingRoute = "DrivingRoute" :: VehiclePhase,
	StopAligned = "StopAligned" :: VehiclePhase,
	BuffRoomParked = "BuffRoomParked" :: VehiclePhase,
	EmergencyBraked = "EmergencyBraked" :: VehiclePhase,
	ExitPenaltyTriggered = "ExitPenaltyTriggered" :: VehiclePhase,
})

local TRANSITIONS: { [VehiclePhase]: { [VehiclePhase]: boolean } } = {
	ParkedDepot = {
		DrivingRoute = true,
	},
	DrivingRoute = {
		StopAligned = true,
		BuffRoomParked = true,
		EmergencyBraked = true,
		ExitPenaltyTriggered = true,
		ParkedDepot = true,
	},
	StopAligned = {
		DrivingRoute = true,
		EmergencyBraked = true,
		ExitPenaltyTriggered = true,
	},
	BuffRoomParked = {
		DrivingRoute = true,
	},
	EmergencyBraked = {
		DrivingRoute = true,
		ParkedDepot = true,
		ExitPenaltyTriggered = true,
	},
	ExitPenaltyTriggered = {
		DrivingRoute = true,
		ParkedDepot = true,
	},
}

local function guardStopAligned(
	_from: VehiclePhase,
	_to: VehiclePhase,
	context: VehicleTransitionContext?
): (boolean, string?)
	if context == nil or context.inAlignmentZone ~= true then
		return false, "vehicle must be inside Alignment Zone"
	end
	if typeof(context.speed) ~= "number" or not Validate.isFinite(context.speed) or context.speed < 0 then
		return false, "invalid vehicle speed"
	end
	if context.speed > GameConfig.PHYSICS.StopAlignMaxSpeed then
		return false, `vehicle speed exceeds stop threshold ({GameConfig.PHYSICS.StopAlignMaxSpeed} studs/s)`
	end
	return true, nil
end

local function guardResumeFromStop(
	_from: VehiclePhase,
	_to: VehiclePhase,
	context: VehicleTransitionContext?
): (boolean, string?)
	if context == nil or context.doorClosed ~= true then
		return false, "doors must be closed before driving"
	end
	if context.hasPendingMedicalRescue == true then
		return false, "pending medical rescue blocks departure"
	end
	return true, nil
end

local function guardBuffRoomParked(
	_from: VehiclePhase,
	_to: VehiclePhase,
	context: VehicleTransitionContext?
): (boolean, string?)
	if context == nil or context.inBuffRoomZone ~= true then
		return false, "vehicle must be parked inside designated Buff Room zone"
	end
	return true, nil
end

local function guardIncidentCleared(
	_from: VehiclePhase,
	_to: VehiclePhase,
	context: VehicleTransitionContext?
): (boolean, string?)
	if context == nil or context.incidentCleared ~= true then
		return false, "incident not cleared"
	end
	return true, nil
end

local function guardExitPenalty(
	_from: VehiclePhase,
	_to: VehiclePhase,
	context: VehicleTransitionContext?
): (boolean, string?)
	if context == nil or context.exitedSeatWhileMoving ~= true then
		return false, "exit violation not triggered"
	end
	return true, nil
end

local GUARDS: { [string]: StateMachine.GuardFn<VehiclePhase, VehicleTransitionContext> } = {
	["DrivingRoute->StopAligned"] = guardStopAligned,
	["StopAligned->DrivingRoute"] = guardResumeFromStop,
	["DrivingRoute->BuffRoomParked"] = guardBuffRoomParked,
	["EmergencyBraked->DrivingRoute"] = guardIncidentCleared,
	["ExitPenaltyTriggered->DrivingRoute"] = guardIncidentCleared,
	["*->ExitPenaltyTriggered"] = guardExitPenalty,
}

local VehiclePhaseFSM = {}
VehiclePhaseFSM.Phases = Phases
VehiclePhaseFSM.Transitions = TRANSITIONS

function VehiclePhaseFSM.new(initialPhase: VehiclePhase?): VehiclePhaseMachine
	return StateMachine.new({
		initialState = initialPhase or Phases.ParkedDepot,
		transitions = TRANSITIONS,
		guards = GUARDS,
	})
end

function VehiclePhaseFSM.canExitVehicleSafely(phase: VehiclePhase): boolean
	return phase == Phases.ParkedDepot or phase == Phases.BuffRoomParked
end

return VehiclePhaseFSM
