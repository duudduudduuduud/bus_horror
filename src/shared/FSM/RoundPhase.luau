--!strict
-- RoundPhase FSM managing shift lifecycle states and transition guards.
-- Authoritative instances are instantiated on Server (RunService).

local GameConfig = require("../Config/GameConfig")
local RunTypes = require("../Types/RunTypes")
local StateMachine = require("./StateMachine")

type RoundPhase = RunTypes.RoundPhase
type RoundTransitionContext = RunTypes.RoundTransitionContext
type RoundPhaseMachine = StateMachine.StateMachine<RoundPhase, RoundTransitionContext>

local Phases = table.freeze({
	Lobby = "Lobby" :: RoundPhase,
	ShiftBriefing = "ShiftBriefing" :: RoundPhase,
	ActiveShift = "ActiveShift" :: RoundPhase,
	IncidentLock = "IncidentLock" :: RoundPhase,
	DepotSettlement = "DepotSettlement" :: RoundPhase,
	Ended = "Ended" :: RoundPhase,
})

local TRANSITIONS: { [RoundPhase]: { [RoundPhase]: boolean } } = {
	Lobby = {
		ShiftBriefing = true,
		Ended = true,
	},
	ShiftBriefing = {
		ActiveShift = true,
		Lobby = true,
		Ended = true,
	},
	ActiveShift = {
		IncidentLock = true,
		DepotSettlement = true,
		Ended = true,
	},
	IncidentLock = {
		ActiveShift = true,
		DepotSettlement = true,
		Ended = true,
	},
	DepotSettlement = {
		Lobby = true,
		Ended = true,
	},
	Ended = {
		Lobby = true,
	},
}

local function guardEnterBriefing(
	_from: RoundPhase,
	_to: RoundPhase,
	context: RoundTransitionContext?
): (boolean, string?)
	if context == nil then
		return false, "briefing context required"
	end
	if context.hasActiveRun == true then
		return false, "shift already active"
	end
	if context.mode == nil or GameConfig.MODES[context.mode] == nil then
		return false, "invalid game mode"
	end
	if not GameConfig.MODES[context.mode].enabled then
		return false, `mode '{context.mode}' is currently disabled`
	end
	if context.vehicleId == nil or GameConfig.VEHICLES[context.vehicleId] == nil then
		return false, "invalid vehicle id"
	end
	if context.vehicleUnlocked == false then
		return false, "vehicle is locked"
	end
	return true, nil
end

local GUARDS: { [string]: StateMachine.GuardFn<RoundPhase, RoundTransitionContext> } = {
	["Lobby->ShiftBriefing"] = guardEnterBriefing,
}

local RoundPhaseFSM = {}
RoundPhaseFSM.Phases = Phases
RoundPhaseFSM.Transitions = TRANSITIONS

function RoundPhaseFSM.new(initialPhase: RoundPhase?): RoundPhaseMachine
	return StateMachine.new({
		initialState = initialPhase or Phases.Lobby,
		transitions = TRANSITIONS,
		guards = GUARDS,
	})
end

function RoundPhaseFSM.isGameplayActive(phase: RoundPhase): boolean
	return phase == Phases.ActiveShift or phase == Phases.IncidentLock
end

function RoundPhaseFSM.isTerminal(phase: RoundPhase): boolean
	return phase == Phases.DepotSettlement or phase == Phases.Ended
end

return RoundPhaseFSM
