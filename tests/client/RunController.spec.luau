--!strict
-- Unit tests for Client RunController & HudStub: read-only snapshot rendering and intent-only submission.

local RunController = require("../../src/client/Controllers/RunController")
local HudStub = require("../../src/client/UI/HudStub")
local RemoteRegistry = require("../../src/shared/Network/RemoteRegistry")

describe("Client RunController & HudStub", function()
	it("renders server snapshots as read-only display without holding local state authority", function()
		local controller = RunController.new({
			RemoteRegistry = RemoteRegistry,
			remotes = {},
		})

		assertNil(controller:getSnapshot())
		assertEqual(HudStub.formatSnapshot(controller:getSnapshot()), "Shift: Connecting...")

		local renderedText = ""
		local disconnect = controller:onSnapshot(function(snapshot)
			renderedText = HudStub.formatSnapshot(snapshot)
		end)

		controller:applySnapshot({
			roundPhase = "ActiveShift",
			vehiclePhase = "DrivingRoute",
			vehicleId = "Bus",
			mode = "Solo",
			hp = 85,
			overallStars = 4.5,
		})

		assertEqual(renderedText, "ActiveShift | DrivingRoute | Bus (Solo) | HP:85 | ★4.5")
		disconnect()
	end)

	it("submits validated intents only and drops invalid client payloads before FireServer", function()
		local sentPackets: { { remote: string, payload: any } } = {}
		local function makeFakeRemote(name: string)
			return {
				FireServer = function(_self, payload)
					table.insert(sentPackets, { remote = name, payload = payload })
				end,
			}
		end

		local controller = RunController.new({
			RemoteRegistry = RemoteRegistry,
			remotes = {
				StartShiftRequest = makeFakeRemote("StartShiftRequest"),
				VehicleActionIntent = makeFakeRemote("VehicleActionIntent"),
				CockpitRespondIntent = makeFakeRemote("CockpitRespondIntent"),
				PuzzleSubmitIntent = makeFakeRemote("PuzzleSubmitIntent"),
				ClientSyncRequest = makeFakeRemote("ClientSyncRequest"),
			},
		})

		assertTrue((controller:submitStartShift("Solo", "Bus")))
		assertTrue((controller:submitVehicleAction("Horn")))
		assertTrue((controller:submitCockpitRespond("npc_01", 2)))
		assertTrue((controller:submitPuzzleSubmit("p_1", { answer = "ROUTE" })))
		assertTrue((controller:requestSync()))
		assertEqual(#sentPackets, 5)
		assertEqual(sentPackets[1].remote, "StartShiftRequest")
		assertEqual(sentPackets[1].payload.mode, "Solo")

		-- Invalid action must never invoke FireServer
		local badOk = controller:submitVehicleAction("HackMoney")
		assertFalse(badOk)
		assertEqual(#sentPackets, 5)
	end)
end)
