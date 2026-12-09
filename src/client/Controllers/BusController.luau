--!strict
-- Client-side BusController: handles driving inputs (accelerate, brake, steering, speed cap, reverse guard)
-- and submits sanitized intents to the Server. Holds ZERO authority over VehiclePhase, cash, loot, or exit rules.

export type BusControllerDeps = {
	RunController: any,
	GameConfig: any,
	VehicleKinematics: any,
	VehiclePhase: any,
	AssetContracts: any?,
	clockFn: (() -> number)?,
	soundSink: ((contractId: string) -> ())?,
	warningSink: ((message: string) -> ())?,
}

local function resolveCore(ctrl: any): any
	if ctrl ~= nil and typeof(ctrl.getCore) == "function" then
		local core = ctrl:getCore()
		if core ~= nil then
			return core
		end
	end
	return ctrl
end

local BusController = {}

function BusController.new(deps: BusControllerDeps)
	local GameConfig = deps.GameConfig
	local VehicleKinematics = deps.VehicleKinematics
	local VehiclePhase = deps.VehiclePhase
	local AssetContracts = deps.AssetContracts
	local nowFn = deps.clockFn or os.clock
	local runCtrlRef = deps.RunController
	local soundSink = deps.soundSink
	local warningSink = deps.warningSink

	local rawInput = { throttle = 0, brake = 0, steer = 0 }
	local axes = {
		accelerate = 0,
		reverse = 0,
		brake = 0,
		steerLeft = 0,
		steerRight = 0,
	}
	local kinematics = VehicleKinematics.createInitialState()
	local lastSentAt = -math.huge
	local lastSentSignature = ""
	local sendIntervalSeconds = 0.05 -- 20 Hz capped remote input stream

	local instance = {}

	local function getRunCore(): any
		return resolveCore(runCtrlRef)
	end

	local function getSnapshotSafe(): any?
		local rc = getRunCore()
		if rc ~= nil and typeof(rc.getSnapshot) == "function" then
			return rc:getSnapshot()
		end
		return nil
	end

	local function recomputeAxesInput()
		rawInput = VehicleKinematics.sanitizeInput(
			axes.accelerate - axes.reverse,
			axes.brake,
			axes.steerRight - axes.steerLeft
		)
	end

	local function emitValidSound(contractId: string, snap: any?)
		if soundSink == nil then
			return
		end
		if AssetContracts ~= nil then
			local rPhase = if snap ~= nil and snap.roundPhase ~= nil then snap.roundPhase else "Lobby"
			local vPhase = if snap ~= nil and snap.vehiclePhase ~= nil then snap.vehiclePhase else "ParkedDepot"
			local afterHours = if snap ~= nil then snap.isAfterHours == true else false
			local ok = AssetContracts.isValidForState(contractId, rPhase, vPhase, afterHours)
			if not ok then
				return
			end
		elseif snap == nil then
			return
		end
		soundSink(contractId)
	end

	function instance.setRawInput(_self: any, throttle: unknown, brake: unknown, steer: unknown)
		rawInput = VehicleKinematics.sanitizeInput(throttle, brake, steer)
		axes.accelerate = math.max(0, rawInput.throttle)
		axes.reverse = math.max(0, -rawInput.throttle)
		axes.brake = rawInput.brake
		axes.steerRight = math.max(0, rawInput.steer)
		axes.steerLeft = math.max(0, -rawInput.steer)
		return table.clone(rawInput)
	end

	function instance.setAxisInput(
		_self: any,
		axis: "accelerate" | "reverse" | "brake" | "steerLeft" | "steerRight",
		value: boolean | number
	)
		local numeric = if typeof(value) == "boolean"
			then (if value then 1 else 0)
			elseif
				typeof(value) == "number"
				and value == value
				and value ~= math.huge
				and value ~= -math.huge
			then math.clamp(value, 0, 1)
			else 0
		if (axes :: any)[axis] ~= nil then
			(axes :: any)[axis] = numeric
			recomputeAxesInput()
		end
		return table.clone(rawInput)
	end

	function instance.getInput(_self: any)
		return table.clone(rawInput)
	end

	function instance.getKinematicState(_self: any)
		return table.clone(kinematics)
	end

	function instance.reconcileServerSpeed(_self: any, serverSpeed: number)
		if typeof(serverSpeed) == "number" and serverSpeed == serverSpeed then
			local snap = getSnapshotSafe()
			local vehicleId = if snap and snap.vehicleId then snap.vehicleId else GameConfig.DEFAULTS.VehicleId
			local spec = GameConfig.VEHICLES[vehicleId] or GameConfig.VEHICLES.Bus
			kinematics.forwardSpeed = math.clamp(serverSpeed, -spec.reverseSpeed, spec.maxSpeed)
		end
	end

	function instance.isExitAllowed(_self: any): boolean
		local snap = getSnapshotSafe()
		if snap == nil then
			return true
		end
		if snap.exitLocked == true then
			return false
		end
		if snap.roundPhase ~= "ActiveShift" and snap.roundPhase ~= "IncidentLock" then
			return true
		end
		return VehiclePhase.canExitVehicleSafely(snap.vehiclePhase)
	end

	function instance.requestExit(selfRef: any, forceSendIntent: boolean?): (boolean, string?)
		if not selfRef:isExitAllowed() then
			local msg = "Cannot exit vehicle during active driving"
			if warningSink ~= nil then
				warningSink(msg)
			end
			if forceSendIntent ~= true then
				return false, msg
			end
		end
		local rc = getRunCore()
		if rc ~= nil and typeof(rc.submitVehicleAction) == "function" then
			return rc:submitVehicleAction("Exit")
		end
		return false, "RunController unavailable"
	end

	function instance.requestHorn(_self: any): (boolean, string?)
		local snap = getSnapshotSafe()
		emitValidSound("BH_SFX_Horn", snap)
		local rc = getRunCore()
		if rc ~= nil and typeof(rc.submitVehicleAction) == "function" then
			return rc:submitVehicleAction("Horn")
		end
		return false, "RunController unavailable"
	end

	function instance.requestDoorToggle(_self: any): (boolean, string?)
		local rc = getRunCore()
		if rc ~= nil and typeof(rc.submitVehicleAction) == "function" then
			return rc:submitVehicleAction("Door")
		end
		return false, "RunController unavailable"
	end

	function instance.step(_self: any, dt: number, forceSend: boolean?)
		local snap = getSnapshotSafe()
		local vehicleId = if snap and snap.vehicleId then snap.vehicleId else GameConfig.DEFAULTS.VehicleId
		local spec = GameConfig.VEHICLES[vehicleId] or GameConfig.VEHICLES.Bus

		local canDrive = snap ~= nil
			and snap.roundPhase == "ActiveShift"
			and snap.vehiclePhase ~= "ExitPenaltyTriggered"

		local effectiveInput = if canDrive then rawInput else { throttle = 0, brake = 1, steer = 0 }
		local prevBraking = kinematics.isBraking
		kinematics = VehicleKinematics.step(kinematics, effectiveInput, spec, dt)

		if not prevBraking and kinematics.isBraking and math.abs(kinematics.forwardSpeed) > 4 then
			emitValidSound("BH_SFX_Brake", snap)
		end

		if canDrive then
			local rc = getRunCore()
			if rc ~= nil and typeof(rc.submitDriveInput) == "function" then
				local now = nowFn()
				local signature =
					string.format("%.2f|%.2f|%.2f", effectiveInput.throttle, effectiveInput.brake, effectiveInput.steer)
				if forceSend == true or signature ~= lastSentSignature or (now - lastSentAt) >= sendIntervalSeconds then
					lastSentSignature = signature
					lastSentAt = now
					rc:submitDriveInput(effectiveInput.throttle, effectiveInput.brake, effectiveInput.steer)
				end
			end
		end

		return {
			input = table.clone(effectiveInput),
			forwardSpeed = kinematics.forwardSpeed,
			steerAngleDeg = kinematics.steerAngleDeg,
			reverseEngaged = kinematics.reverseEngaged,
			isBraking = kinematics.isBraking,
			reverseBlockedByGuard = kinematics.reverseBlockedByGuard,
			exitLocked = if snap ~= nil then not instance:isExitAllowed() else false,
			canDrive = canDrive,
		}
	end

	function instance.destroy(_self: any)
		rawInput = { throttle = 0, brake = 0, steer = 0 }
		kinematics = VehicleKinematics.createInitialState()
	end

	return instance
end

-- Roblox Client singleton wrapper for Bootstrap discovery (`init` -> `start`).
local singletonDeps: BusControllerDeps? = nil
local coreInstance: any = nil
local connections: { RBXScriptConnection } = {}
local boundActions: { string } = {}
local disconnectSnapshot: (() -> ())? = nil

function BusController:init(deps: any?)
	local resolved: BusControllerDeps
	if deps ~= nil and deps.GameConfig ~= nil and deps.VehicleKinematics ~= nil then
		local runCtrl = if deps.controllers ~= nil and deps.controllers.RunController ~= nil
			then deps.controllers.RunController
			else deps.RunController
		resolved = {
			RunController = runCtrl,
			GameConfig = deps.GameConfig,
			VehicleKinematics = deps.VehicleKinematics,
			VehiclePhase = deps.VehiclePhase,
			AssetContracts = deps.AssetContracts,
		}
	else
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
		local controllersFolder = script.Parent
		resolved = {
			RunController = (require :: any)(controllersFolder:WaitForChild("RunController")),
			GameConfig = (require :: any)(sharedFolder:WaitForChild("Config"):WaitForChild("GameConfig")),
			VehicleKinematics = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("VehicleKinematics")),
			VehiclePhase = (require :: any)(sharedFolder:WaitForChild("FSM"):WaitForChild("VehiclePhase")),
			AssetContracts = (require :: any)(sharedFolder:WaitForChild("Config"):WaitForChild("AssetContracts")),
		}
	end
	singletonDeps = resolved
	coreInstance = BusController.new(resolved)
end

function BusController:start()
	assert(coreInstance ~= nil and singletonDeps ~= nil, "BusController:init() must run before :start()")
	if typeof(game) ~= "Instance" then
		return
	end

	local ContextActionService = game:GetService("ContextActionService")
	local RunServiceRoblox = game:GetService("RunService")
	local Players = game:GetService("Players")

	local runCore = resolveCore(singletonDeps.RunController)
	if runCore ~= nil and typeof(runCore.onSnapshot) == "function" then
		disconnectSnapshot = runCore:onSnapshot(function(snap: any)
			if coreInstance ~= nil and typeof(snap.vehicleSpeed) == "number" then
				coreInstance:reconcileServerSpeed(snap.vehicleSpeed)
			end
			-- Sync client Jump disable presentation when server reports exitLocked (authoritative check stays on server)
			local player = Players.LocalPlayer
			local char = if player then player.Character else nil
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if hum ~= nil then
				hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, snap.exitLocked ~= true)
			end
		end)
	end

	local function bindAxisAction(
		actionName: string,
		axis: "accelerate" | "reverse" | "brake" | "steerLeft" | "steerRight",
		keyCode: Enum.KeyCode
	)
		table.insert(boundActions, actionName)
		ContextActionService:BindAction(actionName, function(_name: string, state: Enum.UserInputState)
			if coreInstance ~= nil then
				local active = state == Enum.UserInputState.Begin or state == Enum.UserInputState.Change
				coreInstance:setAxisInput(axis, active)
			end
			return Enum.ContextActionResult.Pass
		end, false, keyCode)
	end

	bindAxisAction("BH_Accelerate", "accelerate", Enum.KeyCode.W)
	bindAxisAction("BH_Reverse", "reverse", Enum.KeyCode.S)
	bindAxisAction("BH_SteerLeft", "steerLeft", Enum.KeyCode.A)
	bindAxisAction("BH_SteerRight", "steerRight", Enum.KeyCode.D)
	bindAxisAction("BH_Brake", "brake", Enum.KeyCode.LeftShift)

	table.insert(boundActions, "BH_Horn")
	ContextActionService:BindAction("BH_Horn", function(_name: string, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin and coreInstance ~= nil then
			coreInstance:requestHorn()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.H)

	table.insert(boundActions, "BH_ExitBlock")
	ContextActionService:BindAction("BH_ExitBlock", function(_name: string, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin and coreInstance ~= nil and not coreInstance:isExitAllowed() then
			coreInstance:requestExit(false)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Space)

	table.insert(
		connections,
		RunServiceRoblox.Heartbeat:Connect(function(dt: number)
			if coreInstance ~= nil then
				coreInstance:step(dt)
			end
		end)
	)
end

function BusController:getCore(): any
	return coreInstance
end

function BusController:teardown()
	if typeof(game) == "Instance" then
		local ContextActionService = game:GetService("ContextActionService")
		for _, name in boundActions do
			pcall(function()
				ContextActionService:UnbindAction(name)
			end)
		end
	end
	table.clear(boundActions)

	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	if disconnectSnapshot ~= nil then
		disconnectSnapshot()
		disconnectSnapshot = nil
	end

	if coreInstance ~= nil then
		coreInstance:destroy()
		coreInstance = nil
	end
end

return BusController
