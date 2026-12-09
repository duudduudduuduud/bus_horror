--!strict
-- Read-only client HUD stub rendering server-replicated StateSnapshot via Vide.
-- Contains no gameplay authority or client state prediction.

export type HudStubDeps = {
	controllers: { RunController: any }?,
	vide: any?,
}

local HudStub = {}

local wiredController: any = nil
local videModule: any = nil
local unmountFn: (() -> ())? = nil
local disconnectSnapshot: (() -> ())? = nil

function HudStub.formatSnapshot(snapshot: any?): string
	if typeof(snapshot) ~= "table" then
		return "Shift: Connecting..."
	end
	local stars = if typeof(snapshot.overallStars) == "number"
		then string.format("%.1f", snapshot.overallStars)
		else "0.0"
	local hp = if typeof(snapshot.hp) == "number" then math.floor(snapshot.hp) else 0
	return string.format(
		"%s | %s | %s (%s) | HP:%d | ★%s",
		tostring(snapshot.roundPhase or "?"),
		tostring(snapshot.vehiclePhase or "?"),
		tostring(snapshot.vehicleId or "?"),
		tostring(snapshot.mode or "?"),
		hp,
		stars
	)
end

function HudStub:init(deps: HudStubDeps?)
	if deps ~= nil then
		if deps.controllers ~= nil then
			wiredController = deps.controllers.RunController
		end
		videModule = deps.vide
	end
end

function HudStub:start()
	if wiredController == nil or videModule == nil or typeof(game) ~= "Instance" then
		return
	end

	local Players = game:GetService("Players")
	local localPlayer = Players.LocalPlayer
	if localPlayer == nil then
		return
	end

	local playerGui = localPlayer:WaitForChild("PlayerGui", 5)
	if playerGui == nil then
		return
	end

	local controllerCore = if typeof(wiredController.getCore) == "function"
		then wiredController:getCore()
		else wiredController
	if controllerCore == nil then
		return
	end

	local statusText = videModule.source(HudStub.formatSnapshot(controllerCore:getSnapshot()))
	local showStartButton = videModule.source(true)
	local controlsHint = videModule.source("")

	local function updateFromSnapshot(snapshot: any?)
		statusText(HudStub.formatSnapshot(snapshot))
		local rPhase = if typeof(snapshot) == "table" then snapshot.roundPhase else nil
		showStartButton(rPhase == nil or rPhase == "Lobby" or rPhase == "Ended")
		if rPhase == "ActiveShift" then
			local spd = if typeof(snapshot.vehicleSpeed) == "number" then math.round(snapshot.vehicleSpeed) else 0
			controlsHint(`Speed: {spd} studs/s | W/S Drive • A/D Steer • Shift Brake • H Horn`)
		elseif rPhase == "ShiftBriefing" then
			controlsHint("Spawning Bus at Depot...")
		else
			controlsHint("")
		end
	end

	updateFromSnapshot(controllerCore:getSnapshot())
	disconnectSnapshot = controllerCore:onSnapshot(function(snapshot: any)
		updateFromSnapshot(snapshot)
	end)

	unmountFn = videModule.mount(function()
		local gui = videModule.create("ScreenGui")({
			Name = "BH_HudStub",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
		})
		videModule.create("TextLabel")({
			Name = "StatusBanner",
			Parent = gui,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 12),
			Size = UDim2.fromOffset(460, 28),
			BackgroundColor3 = Color3.fromRGB(20, 22, 28),
			BackgroundTransparency = 0.25,
			TextColor3 = Color3.fromRGB(235, 240, 245),
			TextSize = 14,
			Font = Enum.Font.RobotoMono,
			Text = statusText,
		})
		videModule.create("TextLabel")({
			Name = "ControlsHint",
			Parent = gui,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 44),
			Size = UDim2.fromOffset(460, 22),
			BackgroundColor3 = Color3.fromRGB(20, 22, 28),
			BackgroundTransparency = 0.45,
			TextColor3 = Color3.fromRGB(210, 225, 235),
			TextSize = 12,
			Font = Enum.Font.RobotoMono,
			Text = controlsHint,
			Visible = function()
				return controlsHint() ~= ""
			end,
		})
		videModule.create("TextButton")({
			Name = "StartShiftButton",
			Parent = gui,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -24),
			Size = UDim2.fromOffset(220, 40),
			BackgroundColor3 = Color3.fromRGB(45, 135, 85),
			TextColor3 = Color3.fromRGB(255, 255, 255),
			TextSize = 15,
			Font = Enum.Font.GothamBold,
			Text = "Start Shift (Solo Bus)",
			Visible = showStartButton,
			Activated = function()
				controllerCore:submitStartShift("Solo", "Bus")
			end,
		})
		return gui
	end, playerGui)
end

function HudStub:teardown()
	if disconnectSnapshot ~= nil then
		disconnectSnapshot()
		disconnectSnapshot = nil
	end
	if unmountFn ~= nil then
		unmountFn()
		unmountFn = nil
	end
end

return HudStub
