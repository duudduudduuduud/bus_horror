--!strict
-- Reusable deterministic Finite State Machine (FSM) with transition whitelist, guards, and listeners.

export type GuardFn<S, C> = (fromState: S, toState: S, context: C?) -> (boolean, string?)
export type TransitionListener<S, C> = (prevState: S, nextState: S, context: C?) -> ()

export type StateMachineConfig<S, C> = {
	initialState: S,
	transitions: { [S]: { [S]: boolean } },
	guards: { [string]: GuardFn<S, C> }?,
}

export type StateMachine<S, C> = {
	getState: (self: StateMachine<S, C>) -> S,
	canTransition: (self: StateMachine<S, C>, nextState: S, context: C?) -> (boolean, string?),
	transition: (self: StateMachine<S, C>, nextState: S, context: C?) -> (boolean, string?),
	onChange: (self: StateMachine<S, C>, listener: TransitionListener<S, C>) -> () -> (),
	destroy: (self: StateMachine<S, C>) -> (),
}

local StateMachine = {}

function StateMachine.new<S, C>(config: StateMachineConfig<S, C>): StateMachine<S, C>
	local currentState: S = config.initialState
	local transitions = config.transitions
	local guards = config.guards or {}
	local listeners: { [number]: TransitionListener<S, C> } = {}
	local nextListenerId = 0
	local destroyed = false

	assert(transitions[currentState] ~= nil, `Initial state '{tostring(currentState)}' is not in transition table`)

	local self = {}

	function self.getState(_self: StateMachine<S, C>): S
		return currentState
	end

	function self.canTransition(_self: StateMachine<S, C>, nextState: S, context: C?): (boolean, string?)
		if destroyed then
			return false, "state machine destroyed"
		end
		if transitions[nextState] == nil then
			return false, `unknown target state '{tostring(nextState)}'`
		end
		if currentState == nextState then
			return false, `already in state '{tostring(nextState)}'`
		end

		local allowedTargets = transitions[currentState]
		if not allowedTargets or not allowedTargets[nextState] then
			return false, `illegal transition '{tostring(currentState)}' -> '{tostring(nextState)}'`
		end

		local exactKey = `{tostring(currentState)}->{tostring(nextState)}`
		local exactGuard = guards[exactKey]
		if exactGuard ~= nil then
			local ok, reason = exactGuard(currentState, nextState, context)
			if not ok then
				return false, reason or `guard rejected '{exactKey}'`
			end
		end

		local wildcardKey = `*->{tostring(nextState)}`
		local wildcardGuard = guards[wildcardKey]
		if wildcardGuard ~= nil then
			local ok, reason = wildcardGuard(currentState, nextState, context)
			if not ok then
				return false, reason or `guard rejected '{wildcardKey}'`
			end
		end

		return true, nil
	end

	function self.transition(fsmSelf: StateMachine<S, C>, nextState: S, context: C?): (boolean, string?)
		local allowed, reason = fsmSelf:canTransition(nextState, context)
		if not allowed then
			return false, reason
		end

		local prevState = currentState
		currentState = nextState

		-- Snapshot listeners so callbacks can safely unsubscribe during notification.
		local snapshot: { TransitionListener<S, C> } = {}
		for _, listener in listeners do
			table.insert(snapshot, listener)
		end
		for _, listener in snapshot do
			listener(prevState, nextState, context)
		end

		return true, nil
	end

	function self.onChange(_self: StateMachine<S, C>, listener: TransitionListener<S, C>): () -> ()
		if destroyed then
			return function() end
		end
		nextListenerId += 1
		local id = nextListenerId
		listeners[id] = listener
		return function()
			listeners[id] = nil
		end
	end

	function self.destroy(_self: StateMachine<S, C>)
		destroyed = true
		table.clear(listeners)
	end

	return self :: any
end

return StateMachine
