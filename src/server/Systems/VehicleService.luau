--!strict
-- Authoritative server vehicle controller/service (VehicleService).
-- Separates client input from server-owned vehicle state: enforces accelerate, brake, steering,
-- speed cap, reverse guard, displacement sanity checks, and active-driving no-exit penalty.

export type VehicleServiceDeps = {
	RunService: any,
	EconomyService: any,
	GameConfig: any,
	VehiclePhase: any,
	RoundPhase: any,
	VehicleKinematics: any,
	clockFn: (() -> number)?,
}

local function makeVectorVelocity(forwardSpeed: number, yawRad: number): any
	local vx = -math.sin(yawRad) * forwardSpeed
	local vz = -math.cos(yawRad) * forwardSpeed
	if Vector3 ~= nil then
		return Vector3.new(vx, 0, vz)
	end
	return { X = vx, Y = 0, Z = vz }
end

local function makeYawCFrame(yawRad: number): any
	if CFrame ~= nil then
		return CFrame.Angles(0, yawRad, 0)
	end
	return { yawRad = yawRad }
end

local function resolveCore(svc: any): any
	if svc ~= nil and typeof(svc.getCore) == "function" then
		local core = svc:getCore()
		if core ~= nil then
			return core
		end
	end
	return svc
end

local VehicleService = {}

function VehicleService.new(deps: VehicleServiceDeps)
	local GameConfig = deps.GameConfig
	local VehiclePhase = deps.VehiclePhase
	local RoundPhase = deps.RoundPhase
	local VehicleKinematics = deps.VehicleKinematics
	local nowFn = deps.clockFn or os.clock
	local runSvcRef = deps.RunService
	local econSvcRef = deps.EconomyService

	local records: { [number]: any } = {}
	local destroyed = false

	local instance = {}

	local function getRunCore(): any
		return resolveCore(runSvcRef)
	end

	local function getEconCore(): any
		return resolveCore(econSvcRef)
	end

	local function ensureRecord(userId: number)
		local rec = records[userId]
		if rec ~= nil then
			return rec
		end
		local runCore = getRunCore()
		local state = if runCore ~= nil then runCore:getServerState(userId) else nil
		local vehicleId = if state ~= nil and state.vehicleId ~= nil
			then state.vehicleId
			else GameConfig.DEFAULTS.VehicleId
		rec = {
			userId = userId,
			vehicleId = vehicleId,
			kinematics = VehicleKinematics.createInitialState(),
			lastValidPosition = { X = -495, Y = 4.65, Z = 210 }, -- Depot_Main default
			lastStepTime = nowFn(),
			lastTelemetryPush = 0,
			yawRad = 0,
			runtimeVehicle = nil,
			doorClosed = true,
			hasPendingMedicalRescue = false,
			driverLocked = false,
			violationCount = 0,
			rollbackCount = 0,
			exitBlockedCount = 0,
			lastInput = { throttle = 0, brake = 0, steer = 0 },
			seatBinding = nil,
			cleanups = {},
		}
		records[userId] = rec
		return rec
	end

	local function applyHumanoidLock(rec: any, locked: boolean)
		rec.driverLocked = locked
		local binding = rec.seatBinding
		if binding == nil then
			return
		end
		local hum = binding.humanoid
		if hum ~= nil and typeof(hum) == "Instance" and hum:IsA("Humanoid") then
			if locked then
				if binding.savedJumpPower == nil then
					binding.savedJumpPower = hum.JumpPower
					binding.savedUseJumpPower = hum.UseJumpPower
				end
				hum.UseJumpPower = true
				hum.JumpPower = 0
			elseif binding.savedJumpPower ~= nil then
				hum.UseJumpPower = binding.savedUseJumpPower
				hum.JumpPower = binding.savedJumpPower
				binding.savedJumpPower = nil
				binding.savedUseJumpPower = nil
			end
		end
	end

	local function syncLockStateForPlayer(userId: number)
		local runCore = getRunCore()
		local rec = records[userId]
		if runCore == nil or rec == nil then
			return
		end
		local state = runCore:getServerState(userId)
		if state == nil then
			return
		end
		local shouldLock = state.roundPhase == RoundPhase.Phases.ActiveShift
			and not VehiclePhase.canExitVehicleSafely(state.vehiclePhase)
		applyHumanoidLock(rec, shouldLock)
	end

	function instance.registerVehicle(_self: any, userId: number, vehicleId: string?, initialPos: any?)
		local rec = ensureRecord(userId)
		if vehicleId ~= nil and GameConfig.VEHICLES[vehicleId] ~= nil then
			rec.vehicleId = vehicleId
		end
		if initialPos ~= nil then
			rec.lastValidPosition = initialPos
		end
		rec.kinematics = VehicleKinematics.createInitialState()
		rec.lastStepTime = nowFn()
		syncLockStateForPlayer(userId)
		return rec
	end

	function instance.getVehicleState(_self: any, userId: number)
		local rec = records[userId]
		if rec == nil then
			return nil
		end
		return {
			userId = rec.userId,
			vehicleId = rec.vehicleId,
			kinematics = table.clone(rec.kinematics),
			lastValidPosition = rec.lastValidPosition,
			doorClosed = rec.doorClosed,
			driverLocked = rec.driverLocked,
			violationCount = rec.violationCount,
			rollbackCount = rec.rollbackCount,
			exitBlockedCount = rec.exitBlockedCount,
		}
	end

	function instance.setDoorClosed(_self: any, userId: number, closed: boolean): (boolean, string?)
		local rec = ensureRecord(userId)
		local runCore = getRunCore()
		if runCore == nil then
			return false, "RunService unavailable"
		end
		local vPhase = runCore:getVehiclePhase(userId)
		-- Opening doors while moving fast is unsafe unless StopAligned / ParkedDepot / BuffRoomParked
		if
			not closed
			and vPhase == VehiclePhase.Phases.DrivingRoute
			and math.abs(rec.kinematics.forwardSpeed) > GameConfig.PHYSICS.StopAlignMaxSpeed
		then
			return false, "cannot open doors while driving above stop speed"
		end
		rec.doorClosed = closed
		return true, nil
	end

	function instance.stepInput(
		_self: any,
		userId: number,
		rawInput: { throttle: unknown, brake: unknown, steer: unknown },
		dt: number?
	): (boolean, any?, string?)
		if destroyed then
			return false, nil, "service destroyed"
		end
		local runCore = getRunCore()
		if runCore == nil then
			return false, nil, "RunService unavailable"
		end
		local state = runCore:getServerState(userId)
		if state == nil then
			return false, nil, "run state not found"
		end
		if state.roundPhase ~= RoundPhase.Phases.ActiveShift then
			return false, nil, "driving requires ActiveShift"
		end
		if state.role ~= "Driver" then
			return false, nil, "only Driver role can control vehicle"
		end

		local rec = ensureRecord(userId)
		rec.vehicleId = state.vehicleId
		local spec = GameConfig.VEHICLES[rec.vehicleId]
		if spec == nil then
			return false, nil, "unknown vehicle spec"
		end

		if state.vehiclePhase == VehiclePhase.Phases.ExitPenaltyTriggered then
			-- Freeze driving inputs while exit violation incident is active
			rec.kinematics.forwardSpeed = 0
			rec.kinematics.isBraking = true
			syncLockStateForPlayer(userId)
			runCore:updateVehicleTelemetry(userId, 0, rec.kinematics.steerAngleDeg, false, false)
			return false, rec.kinematics, "driving paused: exit penalty incident active"
		end

		local cleanInput = VehicleKinematics.sanitizeInput(rawInput.throttle, rawInput.brake, rawInput.steer)
		rec.lastInput = cleanInput

		local now = nowFn()
		local elapsed = if dt ~= nil then dt else math.max(0.016, now - rec.lastStepTime)
		rec.lastStepTime = now

		-- Transition parked -> DrivingRoute cleanly when accelerating forward/reverse
		if
			(math.abs(cleanInput.throttle) > 0.01)
			and (
				state.vehiclePhase == VehiclePhase.Phases.ParkedDepot
				or state.vehiclePhase == VehiclePhase.Phases.BuffRoomParked
				or state.vehiclePhase == VehiclePhase.Phases.StopAligned
			)
		then
			local ok, transitionErr = runCore:transitionVehiclePhase(userId, VehiclePhase.Phases.DrivingRoute, {
				doorClosed = rec.doorClosed,
				hasPendingMedicalRescue = rec.hasPendingMedicalRescue,
			})
			if not ok then
				return false, rec.kinematics, transitionErr
			end
		end

		local nextKinematics = VehicleKinematics.step(rec.kinematics, cleanInput, spec, elapsed)
		rec.kinematics = nextKinematics
		if rec.runtimeVehicle ~= nil and elapsed > 0 then
			local yawDelta =
				VehicleKinematics.computeYawDelta(nextKinematics.forwardSpeed, nextKinematics.steerAngleDeg, elapsed)
			rec.yawRad += yawDelta
			if rec.runtimeVehicle.linearVelocity ~= nil then
				rec.runtimeVehicle.linearVelocity.VectorVelocity =
					makeVectorVelocity(nextKinematics.forwardSpeed, rec.yawRad)
			end
			if rec.runtimeVehicle.alignOrientation ~= nil then
				rec.runtimeVehicle.alignOrientation.CFrame = makeYawCFrame(rec.yawRad)
			end
		end
		syncLockStateForPlayer(userId)

		runCore:updateVehicleTelemetry(
			userId,
			nextKinematics.forwardSpeed,
			nextKinematics.steerAngleDeg,
			nextKinematics.reverseEngaged,
			false
		)

		return true, nextKinematics, nil
	end

	function instance.attachRuntimeVehicle(_self: any, userId: number, bundle: any)
		local rec = ensureRecord(userId)
		if rec.runtimeVehicle ~= nil and rec.runtimeVehicle.model ~= nil then
			local oldModel = rec.runtimeVehicle.model
			if typeof(oldModel) == "Instance" then
				oldModel:Destroy()
			end
		end
		rec.runtimeVehicle = bundle
		if bundle ~= nil and typeof(bundle.yawRad) == "number" then
			rec.yawRad = bundle.yawRad
		end
		return rec
	end

	function instance.getRuntimeVehicle(_self: any, userId: number)
		local rec = records[userId]
		return if rec ~= nil then rec.runtimeVehicle else nil
	end

	function instance.stepRuntimeFrame(_self: any, userId: number, dtOverride: number?): boolean
		if destroyed then
			return false
		end
		local rec = records[userId]
		if rec == nil or rec.runtimeVehicle == nil then
			return false
		end
		local runCore = getRunCore()
		if runCore == nil then
			return false
		end
		local state = runCore:getServerState(userId)
		if state == nil then
			return false
		end

		local now = nowFn()
		local elapsed = if dtOverride ~= nil then dtOverride else (now - rec.lastStepTime)
		if elapsed <= 0.0005 then
			return false
		end
		rec.lastStepTime = now

		local spec = GameConfig.VEHICLES[rec.vehicleId]
		if spec == nil then
			return false
		end

		if
			state.roundPhase ~= RoundPhase.Phases.ActiveShift
			or state.vehiclePhase == VehiclePhase.Phases.ExitPenaltyTriggered
		then
			rec.kinematics.forwardSpeed = 0
			rec.kinematics.isBraking = true
		elseif
			state.vehiclePhase == VehiclePhase.Phases.DrivingRoute or math.abs(rec.kinematics.forwardSpeed) > 0.01
		then
			rec.kinematics = VehicleKinematics.step(rec.kinematics, rec.lastInput, spec, elapsed)
			rec.yawRad += VehicleKinematics.computeYawDelta(
				rec.kinematics.forwardSpeed,
				rec.kinematics.steerAngleDeg,
				elapsed
			)
		end

		local rv = rec.runtimeVehicle
		if rv.linearVelocity ~= nil then
			rv.linearVelocity.VectorVelocity = makeVectorVelocity(rec.kinematics.forwardSpeed, rec.yawRad)
		end
		if rv.alignOrientation ~= nil then
			rv.alignOrientation.CFrame = makeYawCFrame(rec.yawRad)
		end
		if rv.chassis ~= nil and typeof(rv.chassis) == "Instance" and rv.chassis:IsA("BasePart") then
			local pos = rv.chassis.Position
			rec.lastValidPosition = { X = pos.X, Y = pos.Y, Z = pos.Z }
		end

		if (now - rec.lastTelemetryPush) >= 0.1 then
			rec.lastTelemetryPush = now
			runCore:updateVehicleTelemetry(
				userId,
				rec.kinematics.forwardSpeed,
				rec.kinematics.steerAngleDeg,
				rec.kinematics.reverseEngaged,
				true
			)
		end
		return true
	end

	function instance.stepAllRuntimeVehicles(selfRef: any, dtOverride: number?)
		for userId, rec in records do
			if rec.runtimeVehicle ~= nil then
				selfRef:stepRuntimeFrame(userId, dtOverride)
			end
		end
	end

	function instance.validatePositionStep(
		_self: any,
		userId: number,
		reportedPos: any,
		dt: number,
		facingUnit: any?
	): (boolean, any?, string?)
		local runCore = getRunCore()
		local rec = records[userId]
		if runCore == nil or rec == nil then
			return false, nil, "vehicle record not found"
		end
		local spec = GameConfig.VEHICLES[rec.vehicleId]
		if spec == nil then
			return false, rec.lastValidPosition, "unknown vehicle spec"
		end

		local ok, err = VehicleKinematics.validateDisplacement(rec.lastValidPosition, reportedPos, spec, dt, facingUnit)
		if not ok then
			rec.violationCount += 1
			rec.rollbackCount += 1
			return false, rec.lastValidPosition, err
		end

		rec.lastValidPosition = reportedPos
		return true, reportedPos, nil
	end

	function instance.canExitSafely(_self: any, userId: number): boolean
		local runCore = getRunCore()
		if runCore == nil then
			return true
		end
		local state = runCore:getServerState(userId)
		if state == nil then
			return true
		end
		if state.roundPhase ~= RoundPhase.Phases.ActiveShift and state.roundPhase ~= RoundPhase.Phases.IncidentLock then
			return true
		end
		if state.role ~= "Driver" then
			return true
		end
		return VehiclePhase.canExitVehicleSafely(state.vehiclePhase)
	end

	function instance.attemptExitDriver(
		selfRef: any,
		userId: number,
		rngFn: ((min: number, max: number) -> number)?
	): (boolean, any?, string?)
		local runCore = getRunCore()
		if runCore == nil then
			return true,
				{ applied = false, cashDeducted = 0, remainingCash = 0, droppedLoot = {} },
				"no active RunService"
		end
		local state = runCore:getServerState(userId)
		if state == nil then
			return true, { applied = false, cashDeducted = 0, remainingCash = 0, droppedLoot = {} }, "no player state"
		end

		if selfRef:canExitSafely(userId) then
			local rec = records[userId]
			if rec ~= nil then
				applyHumanoidLock(rec, false)
			end
			return true,
				{
					applied = false,
					cashDeducted = 0,
					remainingCash = state.onboardCash,
					droppedLoot = {},
					reason = "safe parked exit",
				},
				"safe exit permitted"
		end

		-- Active driving exit violation: keep driver locked, halt vehicle, transition FSM, and charge penalty via EconomyService
		local rec = ensureRecord(userId)
		rec.exitBlockedCount += 1
		rec.kinematics.forwardSpeed = 0
		rec.kinematics.isBraking = true
		rec.lastInput = { throttle = 0, brake = 1, steer = 0 }
		applyHumanoidLock(rec, true)

		if state.vehiclePhase ~= VehiclePhase.Phases.ExitPenaltyTriggered then
			runCore:transitionVehiclePhase(userId, VehiclePhase.Phases.ExitPenaltyTriggered, {
				exitedSeatWhileMoving = true,
			})
		end

		local econCore = getEconCore()
		local penaltyResult
		if econCore ~= nil and typeof(econCore.applyExitPenalty) == "function" then
			penaltyResult = econCore:applyExitPenalty(userId, "Driver cannot leave bus during active driving", rngFn)
		else
			penaltyResult = {
				applied = false,
				cashDeducted = 0,
				remainingCash = state.onboardCash,
				droppedLoot = {},
				reason = "EconomyService unavailable",
			}
		end

		runCore:updateVehicleTelemetry(userId, 0, rec.kinematics.steerAngleDeg, false, true)

		-- Re-seat Humanoid if bound in live Studio runtime
		if rec.seatBinding ~= nil and not rec.seatBinding.reseating then
			local seat = rec.seatBinding.seat
			local hum = rec.seatBinding.humanoid
			if
				seat ~= nil
				and hum ~= nil
				and typeof(seat) == "Instance"
				and typeof(hum) == "Instance"
				and seat:IsA("VehicleSeat")
				and hum:IsA("Humanoid")
				and seat.Occupant ~= hum
			then
				rec.seatBinding.reseating = true
				pcall(function()
					seat:Sit(hum)
				end)
				rec.seatBinding.reseating = false
			end
		end

		return false, penaltyResult, "exit blocked while active driving; penalty applied"
	end

	function instance.clearExitIncident(_self: any, userId: number, parkInDepot: boolean?): (boolean, string?)
		local runCore = getRunCore()
		if runCore == nil then
			return false, "RunService unavailable"
		end
		local targetPhase = if parkInDepot == true
			then VehiclePhase.Phases.ParkedDepot
			else VehiclePhase.Phases.DrivingRoute
		local ok, err = runCore:transitionVehiclePhase(userId, targetPhase, {
			incidentCleared = true,
		})
		if ok then
			syncLockStateForPlayer(userId)
		end
		return ok, err
	end

	function instance.bindSeat(selfRef: any, userId: number, seat: VehicleSeat, humanoid: Humanoid)
		local rec = ensureRecord(userId)
		for _, conn in rec.cleanups do
			if typeof(conn) == "RBXScriptConnection" then
				conn:Disconnect()
			end
		end
		table.clear(rec.cleanups)

		rec.seatBinding = {
			seat = seat,
			humanoid = humanoid,
			savedJumpPower = nil,
			savedUseJumpPower = nil,
			reseating = false,
		}
		syncLockStateForPlayer(userId)

		table.insert(
			rec.cleanups,
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				if destroyed or rec.seatBinding == nil or rec.seatBinding.reseating then
					return
				end
				if seat.Occupant ~= nil and rec.runtimeVehicle ~= nil and rec.runtimeVehicle.chassis ~= nil then
					pcall(function()
						rec.runtimeVehicle.chassis:SetNetworkOwner(nil)
					end)
				end
				if seat.Occupant == nil and not selfRef:canExitSafely(userId) then
					selfRef:attemptExitDriver(userId)
				end
			end)
		)
	end

	function instance.syncRuntimeLock(_self: any, userId: number)
		syncLockStateForPlayer(userId)
	end

	-- Handler table wired into RunService so client remote intents go through VehicleService authority
	function instance.onDriveInput(
		selfRef: any,
		userId: number,
		payload: { throttle: number, brake: number, steer: number }
	): (boolean, string?)
		local ok, _, err = selfRef:stepInput(userId, payload)
		return ok, err
	end

	function instance.onExitIntent(selfRef: any, userId: number): (boolean, string?)
		local _allowed, _penalty, msg = selfRef:attemptExitDriver(userId)
		return true, msg
	end

	function instance.onVehicleAction(selfRef: any, userId: number, action: string): (boolean, string?)
		if action == "Door" then
			local rec = ensureRecord(userId)
			return selfRef:setDoorClosed(userId, not rec.doorClosed)
		end
		return true, nil
	end

	function instance.removePlayer(_self: any, userId: number)
		local rec = records[userId]
		if rec ~= nil then
			applyHumanoidLock(rec, false)
			if rec.runtimeVehicle ~= nil and rec.runtimeVehicle.model ~= nil then
				local model = rec.runtimeVehicle.model
				if typeof(model) == "Instance" then
					model:Destroy()
				end
				rec.runtimeVehicle = nil
			end
			for _, conn in rec.cleanups do
				if typeof(conn) == "RBXScriptConnection" then
					conn:Disconnect()
				elseif typeof(conn) == "function" then
					conn()
				end
			end
			table.clear(rec.cleanups)
			records[userId] = nil
		end
	end

	function instance.destroy(selfRef: any)
		destroyed = true
		local userIds: { number } = {}
		for userId in records do
			table.insert(userIds, userId)
		end
		for _, userId in userIds do
			selfRef:removePlayer(userId)
		end
	end

	return instance
end

-- Roblox Server singleton wrapper for Bootstrap discovery (`init` -> `start`).
local singletonDeps: VehicleServiceDeps? = nil
local coreInstance: any = nil
local connections: { RBXScriptConnection } = {}

function VehicleService:init(deps: any?)
	local resolved: VehicleServiceDeps
	if deps ~= nil and deps.GameConfig ~= nil and deps.VehicleKinematics ~= nil then
		local runSvc = if deps.services ~= nil and deps.services.RunService ~= nil
			then deps.services.RunService
			else deps.RunService
		local econSvc = if deps.services ~= nil and deps.services.EconomyService ~= nil
			then deps.services.EconomyService
			else deps.EconomyService
		resolved = {
			RunService = runSvc,
			EconomyService = econSvc,
			GameConfig = deps.GameConfig,
			VehiclePhase = deps.VehiclePhase,
			RoundPhase = deps.RoundPhase,
			VehicleKinematics = deps.VehicleKinematics,
		}
	else
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
		local serverRoot = script.Parent.Parent
		local servicesFolder = serverRoot:WaitForChild("Services")
		resolved = {
			RunService = (require :: any)(servicesFolder:WaitForChild("RunService")),
			EconomyService = (require :: any)(servicesFolder:WaitForChild("EconomyService")),
			GameConfig = (require :: any)(sharedFolder:WaitForChild("Config"):WaitForChild("GameConfig")),
			VehiclePhase = (require :: any)(sharedFolder:WaitForChild("FSM"):WaitForChild("VehiclePhase")),
			RoundPhase = (require :: any)(sharedFolder:WaitForChild("FSM"):WaitForChild("RoundPhase")),
			VehicleKinematics = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("VehicleKinematics")),
		}
	end
	singletonDeps = resolved
	coreInstance = VehicleService.new(resolved)
end

local function resolveDepotSpawnCFrame(): CFrame
	local Workspace = game:GetService("Workspace")
	local mapModel = Workspace:FindFirstChild("Map")
	local routeModel = if mapModel then mapModel:FindFirstChild("Route") else nil
	local depotModel = if routeModel then routeModel:FindFirstChild("Depot_Main") else nil
	local spawnZone = if depotModel then depotModel:FindFirstChild("BH_Depot_SpawnZone") else nil

	if spawnZone == nil then
		local legacyRoute = Workspace:FindFirstChild("BH_Route")
		local legacyDepot = if legacyRoute then legacyRoute:FindFirstChild("BH_Depot") else nil
		spawnZone = if legacyDepot then legacyDepot:FindFirstChild("BH_Depot_SpawnZone") else nil
	end

	if spawnZone ~= nil and spawnZone:IsA("BasePart") then
		return spawnZone.CFrame
	end

	local spawnLoc = Workspace:FindFirstChild("SpawnLocation")
	if spawnLoc ~= nil and spawnLoc:IsA("BasePart") then
		return spawnLoc.CFrame
	end

	return CFrame.new(-495, 3, 210)
end

local function createWheelCollider(chassis: BasePart, name: string, localOffset: Vector3): Part
	local wheel = Instance.new("Part")
	wheel.Name = name
	wheel.Shape = Enum.PartType.Ball
	wheel.Size = Vector3.new(2.2, 2.2, 2.2)
	wheel.Color = Color3.fromRGB(28, 30, 34)
	wheel.Material = Enum.Material.SmoothPlastic
	wheel.Anchored = false
	wheel.CanCollide = true
	wheel.Massless = true
	wheel.CustomPhysicalProperties = PhysicalProperties.new(1, 0.01, 0, 1, 0)
	wheel.CFrame = chassis.CFrame * CFrame.new(localOffset)
	wheel.Parent = chassis.Parent

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = wheel
	weld.Parent = wheel

	return wheel
end

local function spawnRuntimeBusForPlayer(player: Player, vehicleId: string)
	if coreInstance == nil or singletonDeps == nil then
		return
	end
	local Workspace = game:GetService("Workspace")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local GameConfig = singletonDeps.GameConfig
	local vehicleSpec = GameConfig.VEHICLES[vehicleId] or GameConfig.VEHICLES.Bus

	local placeholders = ReplicatedStorage:FindFirstChild("BH_Placeholders")
	local vehiclesFolder = if placeholders then placeholders:FindFirstChild("Vehicles") else nil
	local template = if vehiclesFolder then vehiclesFolder:FindFirstChild(vehicleSpec.assetContract) else nil
	if template == nil or not template:IsA("Model") then
		return
	end

	local activeFolder = Workspace:FindFirstChild("BH_ActiveVehicles")
	if activeFolder == nil then
		local folder = Instance.new("Folder")
		folder.Name = "BH_ActiveVehicles"
		folder.Parent = Workspace
		activeFolder = folder
	end

	local spawnCFrame = resolveDepotSpawnCFrame()
	local flatLook = Vector3.new(spawnCFrame.LookVector.X, 0, spawnCFrame.LookVector.Z)
	if flatLook.Magnitude < 0.01 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end

	pcall(function()
		player:RequestStreamAroundAsync(spawnCFrame.Position)
	end)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { activeFolder :: Instance }
	local groundTopY = 3.0
	local origin = Vector3.new(spawnCFrame.Position.X, spawnCFrame.Position.Y + 6, spawnCFrame.Position.Z)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -20, 0), rayParams)
	if hit ~= nil and hit.Instance.CanCollide then
		groundTopY = hit.Position.Y
	end

	-- Wheels hang 1.65 studs below Chassis center so Chassis sits 0.9 studs above groundTopY.
	local chassisPos = Vector3.new(spawnCFrame.Position.X, groundTopY + 1.65, spawnCFrame.Position.Z)
	local orientedCFrame = CFrame.lookAt(chassisPos, chassisPos + flatLook, Vector3.yAxis)
	local initialYawRad = math.atan2(-flatLook.X, -flatLook.Z)

	local model = template:Clone()
	model.Name = `BH_Vehicle_{vehicleId}_{player.UserId}`

	local chassis = model:FindFirstChild("Chassis")
	local seat = model:FindFirstChild("DriverSeat")
	local lamp = model:FindFirstChild("Headlight_FrontMinusZ")
	if chassis == nil or not chassis:IsA("BasePart") or seat == nil or not seat:IsA("VehicleSeat") then
		model:Destroy()
		return
	end

	chassis.Anchored = true
	chassis.CanCollide = true
	chassis.Massless = false
	chassis.CustomPhysicalProperties = PhysicalProperties.new(1, 0.01, 0, 1, 0)
	chassis.CFrame = orientedCFrame

	seat.Anchored = false
	seat.CanCollide = true
	seat.Massless = true
	seat.HeadsUpDisplay = false
	seat.CFrame = orientedCFrame * CFrame.new(-2, 1.25, -7)
	local seatWeld = Instance.new("WeldConstraint")
	seatWeld.Part0 = chassis
	seatWeld.Part1 = seat
	seatWeld.Parent = seat

	if lamp ~= nil and lamp:IsA("BasePart") then
		lamp.Anchored = false
		lamp.CanCollide = false
		lamp.Massless = true
		lamp.CFrame = orientedCFrame * CFrame.new(0, 1.25, -11.25)
		local lampWeld = Instance.new("WeldConstraint")
		lampWeld.Part0 = chassis
		lampWeld.Part1 = lamp
		lampWeld.Parent = lamp
	end

	model.PrimaryPart = chassis
	model.Parent = activeFolder

	createWheelCollider(chassis, "Wheel_FL", Vector3.new(-4.2, -0.55, -7.0))
	createWheelCollider(chassis, "Wheel_FR", Vector3.new(4.2, -0.55, -7.0))
	createWheelCollider(chassis, "Wheel_RL", Vector3.new(-4.2, -0.55, 7.0))
	createWheelCollider(chassis, "Wheel_RR", Vector3.new(4.2, -0.55, 7.0))

	local driveAtt = Instance.new("Attachment")
	driveAtt.Name = "DriveAttachment"
	driveAtt.Parent = chassis

	-- Unanchor assembly BEFORE reading AssemblyMass so MaxForce is finite (never inf/NaN)
	chassis.Anchored = false
	local totalMass = math.clamp(chassis.AssemblyMass, 50, 2000)

	local linearVel = Instance.new("LinearVelocity")
	linearVel.Name = "DriveVelocity"
	linearVel.Attachment0 = driveAtt
	linearVel.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linearVel.RelativeTo = Enum.ActuatorRelativeTo.World
	linearVel.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	local axisForce = math.max(180000, totalMass * 550)
	linearVel.MaxAxesForce = Vector3.new(axisForce, 0, axisForce)
	linearVel.VectorVelocity = Vector3.zero
	linearVel.Parent = chassis

	local alignOrient = Instance.new("AlignOrientation")
	alignOrient.Name = "DriveOrientation"
	alignOrient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOrient.AlignType = Enum.AlignType.PrimaryAxisParallel
	alignOrient.Attachment0 = driveAtt
	alignOrient.CFrame = CFrame.Angles(0, initialYawRad, 0)
	alignOrient.MaxTorque = 5000000
	alignOrient.Responsiveness = 30
	alignOrient.Parent = chassis

	coreInstance:registerVehicle(player.UserId, vehicleId, {
		X = chassisPos.X,
		Y = chassisPos.Y,
		Z = chassisPos.Z,
	})
	coreInstance:attachRuntimeVehicle(player.UserId, {
		model = model,
		chassis = chassis,
		seat = seat,
		linearVelocity = linearVel,
		alignOrientation = alignOrient,
		yawRad = initialYawRad,
	})

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil then
		task.wait(0.05)
		pcall(function()
			seat:Sit(humanoid)
		end)
		coreInstance:bindSeat(player.UserId, seat, humanoid)
	end

	-- Assign server network ownership AFTER seat:Sit() so seated client does not reclaim assembly ownership
	pcall(function()
		chassis:SetNetworkOwner(nil)
	end)
end

function VehicleService:start()
	assert(coreInstance ~= nil and singletonDeps ~= nil, "VehicleService:init() must run before :start()")
	local runCore = resolveCore(singletonDeps.RunService)
	if runCore ~= nil and typeof(runCore.setVehicleHandler) == "function" then
		runCore:setVehicleHandler(coreInstance)
	end

	if typeof(game) == "Instance" then
		local Players = game:GetService("Players")
		local RunServiceRoblox = game:GetService("RunService")

		coreInstance.onShiftBriefing = function(_self: any, userId: number, _mode: string, vehicleId: string)
			task.defer(function()
				local player = Players:GetPlayerByUserId(userId)
				if player == nil or coreInstance == nil then
					return
				end
				spawnRuntimeBusForPlayer(player, vehicleId)
				if
					runCore ~= nil
					and runCore:getRoundPhase(userId) == singletonDeps.RoundPhase.Phases.ShiftBriefing
				then
					runCore:transitionRoundPhase(userId, singletonDeps.RoundPhase.Phases.ActiveShift, {
						reason = "Bus spawned at Depot",
					})
					if coreInstance ~= nil then
						coreInstance:syncRuntimeLock(userId)
					end
				end
			end)
		end

		table.insert(
			connections,
			RunServiceRoblox.Heartbeat:Connect(function()
				if coreInstance ~= nil then
					coreInstance:stepAllRuntimeVehicles()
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
	end
end

function VehicleService:getCore(): any
	return coreInstance
end

function VehicleService:teardown()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if coreInstance ~= nil then
		coreInstance:destroy()
		coreInstance = nil
	end
	if typeof(game) == "Instance" then
		local activeFolder = game:GetService("Workspace"):FindFirstChild("BH_ActiveVehicles")
		if activeFolder ~= nil then
			activeFolder:Destroy()
		end
	end
end

return VehicleService
