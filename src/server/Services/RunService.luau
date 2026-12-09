--!strict
-- Authoritative per-player RunState manager, RoundPhase/VehiclePhase coordination, and intent gate.
-- Skeleton only: validates intents and coordinates FSM transitions without full driving/NPC gameplay.

export type RunServiceDeps = {
	GameConfig: any,
	RoundPhase: any,
	VehiclePhase: any,
	RemoteRegistry: any,
	RateLimiter: any,
	Validate: any,
	remotes: { [string]: any }?,
	clockFn: (() -> number)?,
	snapshotSink: ((player: any, snapshot: any) -> ())?,
}

export type RunRecord = {
	player: any,
	state: any,
	roundFsm: any,
	vehicleFsm: any,
	cleanups: { () -> () },
	lastIntent: { remote: string, timestamp: number }?,
}

local function cloneTableShallow<T>(src: T): T
	if typeof(src) ~= "table" then
		return src
	end
	return table.clone(src :: any) :: any
end

local function computeOverallStars(
	rating: { attitude: number, speed: number, cleanliness: number, facilities: number },
	Validate: any
): number
	local avg = (rating.attitude + rating.speed + rating.cleanliness + rating.facilities) / 4
	return Validate.roundToHalfStar(avg)
end

local RunService = {}

function RunService.new(deps: RunServiceDeps)
	local GameConfig = deps.GameConfig
	local RoundPhase = deps.RoundPhase
	local VehiclePhase = deps.VehiclePhase
	local RemoteRegistry = deps.RemoteRegistry
	local RateLimiter = deps.RateLimiter
	local Validate = deps.Validate
	local nowFn = deps.clockFn or os.clock
	local remotes = deps.remotes or {}
	local snapshotSink = deps.snapshotSink

	local sessions: { [number]: RunRecord } = {}
	local limiters: { [string]: any } = {}
	local runSequence = 0
	local destroyed = false

	local vehicleHandler: any = nil
	local penaltyHandler: any = nil

	for remoteName, limitSpec in GameConfig.RATE_LIMITS do
		limiters[remoteName] = RateLimiter.new(limitSpec.capacity, limitSpec.windowSeconds, nowFn)
	end

	local instance = {}

	local function buildSnapshot(record: RunRecord, statusMessage: string?)
		local s = record.state
		local ratingCopy = cloneTableShallow(s.rating)
		local exitLocked = s.roundPhase == RoundPhase.Phases.ActiveShift
			and not VehiclePhase.canExitVehicleSafely(s.vehiclePhase)
		return {
			runId = s.runId,
			mode = s.mode,
			role = s.role,
			vehicleId = s.vehicleId,
			roundPhase = s.roundPhase,
			vehiclePhase = s.vehiclePhase,
			shiftClockSeconds = s.shiftClockSeconds,
			isAfterHours = s.isAfterHours,
			hp = s.hp,
			maxHp = GameConfig.DEFAULTS.MaxHp,
			shield = s.shield,
			maxShield = GameConfig.DEFAULTS.MaxShield,
			onboardCash = s.onboardCash,
			lootCounts = {
				materials = #s.lootBag.materials,
				accessories = #s.lootBag.accessories,
				items = #s.lootBag.items,
			},
			reprimands = s.reprimands,
			lastPenaltySummary = s.lastPenaltySummary,
			vehicleSpeed = s.vehicleSpeed,
			steerAngleDeg = s.steerAngleDeg,
			reverseEngaged = s.reverseEngaged,
			exitLocked = exitLocked,
			rating = ratingCopy,
			overallStars = computeOverallStars(ratingCopy, Validate),
			activeStopIndex = s.activeStopIndex,
			passengersDelivered = s.passengersDelivered,
			statusMessage = statusMessage,
		}
	end

	local function pushSnapshot(record: RunRecord, statusMessage: string?)
		local snapshot = buildSnapshot(record, statusMessage)
		if snapshotSink ~= nil then
			snapshotSink(record.player, snapshot)
			return
		end
		local syncRemote = remotes.StateSnapshotSync
		if syncRemote ~= nil and typeof(syncRemote.FireClient) == "function" then
			syncRemote:FireClient(record.player, snapshot)
		end
	end

	function instance.createRunForPlayer(selfRef: any, player: { UserId: number, Name: string })
		assert(typeof(player) == "table" or typeof(player) == "Instance", "Invalid player argument")
		local userId = player.UserId
		local existing = sessions[userId]
		if existing ~= nil then
			return existing.state
		end

		runSequence += 1
		local now = nowFn()
		local defaultRating = GameConfig.DEFAULTS.InitialRating
		local roundFsm = RoundPhase.new(RoundPhase.Phases.Lobby)
		local vehicleFsm = VehiclePhase.new(VehiclePhase.Phases.ParkedDepot)

		local state = {
			runId = string.format("run_%d_%d", userId, runSequence),
			ownerUserId = userId,
			mode = GameConfig.DEFAULTS.Mode,
			role = "Driver",
			vehicleId = GameConfig.DEFAULTS.VehicleId,
			roundPhase = roundFsm:getState(),
			vehiclePhase = vehicleFsm:getState(),
			shiftClockSeconds = 0,
			isAfterHours = false,
			hp = GameConfig.DEFAULTS.InitialHp,
			shield = GameConfig.DEFAULTS.InitialShield,
			onboardCash = 0,
			lootBag = {
				materials = {},
				accessories = {},
				items = {},
			},
			reprimands = 0,
			lastPenaltySummary = nil,
			vehicleSpeed = 0,
			steerAngleDeg = 0,
			reverseEngaged = false,
			rating = {
				attitude = defaultRating,
				speed = defaultRating,
				cleanliness = defaultRating,
				facilities = defaultRating,
			},
			activeStopIndex = 0,
			passengersDelivered = 0,
			activeBuffs = {},
			rewardLedger = {},
			createdAt = now,
			updatedAt = now,
		}

		local record: RunRecord = {
			player = player,
			state = state,
			roundFsm = roundFsm,
			vehicleFsm = vehicleFsm,
			cleanups = {},
			lastIntent = nil,
		}

		table.insert(
			record.cleanups,
			roundFsm:onChange(function(_prev: string, nextPhase: string, ctx: any)
				record.state.roundPhase = nextPhase
				record.state.updatedAt = nowFn()
				pushSnapshot(record, if ctx and ctx.reason then ctx.reason else nil)
			end)
		)

		table.insert(
			record.cleanups,
			vehicleFsm:onChange(function(_prev: string, nextPhase: string)
				record.state.vehiclePhase = nextPhase
				record.state.updatedAt = nowFn()
				pushSnapshot(record, nil)
			end)
		)

		sessions[userId] = record
		pushSnapshot(record, "Lobby ready")
		return selfRef:getRunStateSnapshot(userId)
	end

	function instance.hasRunState(_self: any, userId: number): boolean
		return sessions[userId] ~= nil
	end

	function instance.getRunStateSnapshot(_self: any, userId: number)
		local record = sessions[userId]
		if record == nil then
			return nil
		end
		return buildSnapshot(record, nil)
	end

	function instance.getRoundPhase(_self: any, userId: number): string?
		local record = sessions[userId]
		return if record then record.roundFsm:getState() else nil
	end

	function instance.getVehiclePhase(_self: any, userId: number): string?
		local record = sessions[userId]
		return if record then record.vehicleFsm:getState() else nil
	end

	function instance.getActiveSessionCount(_self: any): number
		local count = 0
		for _ in sessions do
			count += 1
		end
		return count
	end

	function instance.startShift(_self: any, userId: number, mode: string, vehicleId: string): (boolean, string?)
		if destroyed then
			return false, "service destroyed"
		end
		local record = sessions[userId]
		if record == nil then
			return false, "run state not found for player"
		end

		local modeSpec = GameConfig.MODES[mode]
		if modeSpec == nil or not modeSpec.enabled then
			return false, `mode '{tostring(mode)}' unavailable`
		end

		local vehicleSpec = GameConfig.VEHICLES[vehicleId]
		if vehicleSpec == nil or not vehicleSpec.unlockedByDefault then
			return false, `vehicle '{tostring(vehicleId)}' unavailable`
		end

		local canStart, err = record.roundFsm:canTransition(RoundPhase.Phases.ShiftBriefing, {
			mode = mode,
			vehicleId = vehicleId,
			vehicleUnlocked = true,
			hasActiveRun = record.roundFsm:getState() ~= RoundPhase.Phases.Lobby,
		})
		if not canStart then
			return false, err
		end

		record.state.mode = mode
		record.state.vehicleId = vehicleId
		record.state.role = "Driver"

		local ok, transitionErr = record.roundFsm:transition(RoundPhase.Phases.ShiftBriefing, {
			mode = mode,
			vehicleId = vehicleId,
			vehicleUnlocked = true,
			hasActiveRun = false,
			reason = `Briefing started ({mode}/{vehicleId})`,
		})
		if ok and vehicleHandler ~= nil and typeof(vehicleHandler.onShiftBriefing) == "function" then
			vehicleHandler:onShiftBriefing(userId, mode, vehicleId)
		end
		return ok, transitionErr
	end

	function instance.setVehicleHandler(_self: any, handler: any)
		vehicleHandler = handler
	end

	function instance.setPenaltyHandler(_self: any, handler: any)
		penaltyHandler = handler
	end

	-- Server-internal accessor for authoritative services (EconomyService, VehicleService).
	function instance.getServerState(_self: any, userId: number): any?
		local record = sessions[userId]
		return if record then record.state else nil
	end

	function instance.notifyStateChanged(_self: any, userId: number, statusMessage: string?)
		local record = sessions[userId]
		if record ~= nil then
			record.state.updatedAt = nowFn()
			pushSnapshot(record, statusMessage)
		end
	end

	function instance.updateVehicleTelemetry(
		_self: any,
		userId: number,
		speed: number,
		steerAngleDeg: number,
		reverseEngaged: boolean,
		pushImmediately: boolean?
	)
		local record = sessions[userId]
		if record == nil then
			return
		end
		record.state.vehicleSpeed = speed
		record.state.steerAngleDeg = steerAngleDeg
		record.state.reverseEngaged = reverseEngaged
		record.state.updatedAt = nowFn()
		if pushImmediately == true then
			pushSnapshot(record, nil)
		end
	end

	function instance.transitionRoundPhase(
		_self: any,
		userId: number,
		nextPhase: string,
		context: any?
	): (boolean, string?)
		local record = sessions[userId]
		if record == nil then
			return false, "run state not found for player"
		end
		return record.roundFsm:transition(nextPhase, context)
	end

	function instance.transitionVehiclePhase(
		_self: any,
		userId: number,
		nextPhase: string,
		context: any?
	): (boolean, string?)
		local record = sessions[userId]
		if record == nil then
			return false, "run state not found for player"
		end
		return record.vehicleFsm:transition(nextPhase, context)
	end

	function instance.handleClientIntent(
		selfRef: any,
		userId: number,
		remoteName: string,
		rawPayload: unknown
	): (boolean, string?)
		if destroyed then
			return false, "service destroyed"
		end
		if not RemoteRegistry.isClientToServer(remoteName) then
			return false, "unknown or non-inbound remote"
		end

		local record = sessions[userId]
		if record == nil then
			return false, "run state not found for player"
		end

		local limiter = limiters[remoteName]
		if limiter ~= nil and not limiter:allow(userId) then
			return false, "rate limited"
		end

		local valid, payload, validationErr = RemoteRegistry.validatePayload(remoteName, rawPayload)
		if not valid or payload == nil then
			return false, validationErr or "invalid payload"
		end

		record.lastIntent = {
			remote = remoteName,
			timestamp = nowFn(),
		}

		if remoteName == "ClientSyncRequest" then
			pushSnapshot(record, nil)
			return true, nil
		elseif remoteName == "StartShiftRequest" then
			return selfRef:startShift(userId, payload.mode, payload.vehicleId)
		elseif remoteName == "VehicleActionIntent" then
			if record.roundFsm:getState() ~= RoundPhase.Phases.ActiveShift then
				return false, "vehicle actions require ActiveShift"
			end
			if payload.action == "Exit" then
				local vPhase = record.vehicleFsm:getState()
				if not VehiclePhase.canExitVehicleSafely(vPhase) then
					if vehicleHandler ~= nil and typeof(vehicleHandler.onExitIntent) == "function" then
						return vehicleHandler:onExitIntent(userId)
					end
					if penaltyHandler ~= nil and typeof(penaltyHandler.applyExitPenalty) == "function" then
						penaltyHandler:applyExitPenalty(userId, "Exited vehicle while active driving")
					end
					if vPhase == VehiclePhase.Phases.ExitPenaltyTriggered then
						return true, nil
					end
					return selfRef:transitionVehiclePhase(userId, VehiclePhase.Phases.ExitPenaltyTriggered, {
						exitedSeatWhileMoving = true,
					})
				end
				return true, nil
			end
			if vehicleHandler ~= nil and typeof(vehicleHandler.onVehicleAction) == "function" then
				return vehicleHandler:onVehicleAction(userId, payload.action)
			end
			return true, nil
		elseif remoteName == "VehicleDriveInput" then
			if record.roundFsm:getState() ~= RoundPhase.Phases.ActiveShift then
				return false, "driving requires ActiveShift"
			end
			if vehicleHandler ~= nil and typeof(vehicleHandler.onDriveInput) == "function" then
				return vehicleHandler:onDriveInput(userId, payload)
			end
			return true, nil
		elseif remoteName == "CockpitRespondIntent" or remoteName == "PuzzleSubmitIntent" then
			if not RoundPhase.isGameplayActive(record.roundFsm:getState()) then
				return false, "intent requires active shift or incident"
			end
			return true, nil
		end

		return false, "unhandled intent"
	end

	function instance.getLastIntent(_self: any, userId: number)
		local record = sessions[userId]
		return if record then record.lastIntent else nil
	end

	function instance.removePlayer(_self: any, userId: number)
		local record = sessions[userId]
		if record ~= nil then
			for _, cleanupFn in record.cleanups do
				cleanupFn()
			end
			table.clear(record.cleanups)
			table.clear(record.state.rewardLedger)
			record.roundFsm:destroy()
			record.vehicleFsm:destroy()
			sessions[userId] = nil
		end

		for _, limiter in limiters do
			limiter:clear(userId)
		end
	end

	function instance.destroy(selfRef: any)
		destroyed = true
		local userIds: { number } = {}
		for userId in sessions do
			table.insert(userIds, userId)
		end
		for _, userId in userIds do
			selfRef:removePlayer(userId)
		end
	end

	return instance
end

-- Roblox Server singleton wrapper for Bootstrap discovery (`init` -> `start`).
local singletonDeps: RunServiceDeps? = nil
local coreInstance: any = nil
local connections: { RBXScriptConnection } = {}

local function resolveDefaultDeps(): RunServiceDeps
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
	local RemoteRegistry = (require :: any)(sharedFolder:WaitForChild("Network"):WaitForChild("RemoteRegistry"))

	return {
		GameConfig = (require :: any)(sharedFolder:WaitForChild("Config"):WaitForChild("GameConfig")),
		RoundPhase = (require :: any)(sharedFolder:WaitForChild("FSM"):WaitForChild("RoundPhase")),
		VehiclePhase = (require :: any)(sharedFolder:WaitForChild("FSM"):WaitForChild("VehiclePhase")),
		RemoteRegistry = RemoteRegistry,
		RateLimiter = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("RateLimiter")),
		Validate = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("Validate")),
		remotes = RemoteRegistry.ensureServerRemotes(ReplicatedStorage),
	}
end

function RunService:init(deps: RunServiceDeps?)
	local resolved = deps or resolveDefaultDeps()
	if resolved.remotes == nil and resolved.RemoteRegistry ~= nil and typeof(game) == "Instance" then
		resolved.remotes = resolved.RemoteRegistry.ensureServerRemotes(game:GetService("ReplicatedStorage"))
	end
	singletonDeps = resolved
	coreInstance = RunService.new(resolved)
end

function RunService:start()
	assert(coreInstance ~= nil and singletonDeps ~= nil, "RunService:init() must run before :start()")

	local Players = game:GetService("Players")
	local remotes = singletonDeps.remotes or {}

	for remoteName, remoteObj in remotes do
		if singletonDeps.RemoteRegistry.isClientToServer(remoteName) and typeof(remoteObj) == "Instance" then
			local remoteEvent = remoteObj :: RemoteEvent
			table.insert(
				connections,
				remoteEvent.OnServerEvent:Connect(function(player: Player, rawPayload: unknown)
					if coreInstance ~= nil then
						coreInstance:handleClientIntent(player.UserId, remoteName, rawPayload)
					end
				end)
			)
		end
	end

	table.insert(
		connections,
		Players.PlayerAdded:Connect(function(player: Player)
			if coreInstance ~= nil then
				coreInstance:createRunForPlayer(player)
			end
		end)
	)

	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			if coreInstance ~= nil then
				coreInstance:removePlayer(player.UserId)
			end
		end)
	)

	for _, player in Players:GetPlayers() do
		coreInstance:createRunForPlayer(player)
	end
end

function RunService:getCore(): any
	return coreInstance
end

function RunService:teardown()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if coreInstance ~= nil then
		coreInstance:destroy()
		coreInstance = nil
	end
end

return RunService
