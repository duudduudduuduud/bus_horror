--!strict
-- Unit tests for AssetContracts: manifest parity, state-validity guards, and placeholder creation.

local AssetContracts = require("../../src/shared/Config/AssetContracts")
local GameConfig = require("../../src/shared/Config/GameConfig")

local function createMockNode(className: string)
	local children: { any } = {}
	local attributes: { [string]: any } = {}
	local node: any = {
		ClassName = className,
		Name = className,
		_parent = nil,
		_attributes = attributes,
	}

	function node:FindFirstChild(name: string)
		for _, child in children do
			if child.Name == name then
				return child
			end
		end
		return nil
	end

	function node:GetChildren()
		return children
	end

	function node:SetAttribute(key: string, value: any)
		attributes[key] = value
	end

	function node:GetAttribute(key: string)
		return attributes[key]
	end

	local mt = {
		__newindex = function(t, k, v)
			if k == "Parent" then
				rawset(t, "_parent", v)
				if v ~= nil and typeof(v.GetChildren) == "function" then
					table.insert(v:GetChildren(), t)
				end
				return
			end
			rawset(t, k, v)
		end,
	}
	setmetatable(node, mt)
	return node
end

describe("AssetContracts", function()
	it("covers all audio, animation, vehicle, and traffic contracts from ASSET_MANIFEST", function()
		local expectedAudio = {
			"BH_SFX_Horn",
			"BH_SFX_DoorOpen",
			"BH_SFX_DoorClose",
			"BH_SFX_Engine_Idle",
			"BH_SFX_Engine_Drive",
			"BH_SFX_Brake",
			"BH_SFX_Collision",
			"BH_SFX_NPC_Board",
			"BH_BGM_Day_Driving",
			"BH_BGM_Night_Horror",
			"BH_BGM_Depot",
		}
		for _, id in expectedAudio do
			local spec = AssetContracts.getAudio(id :: any)
			assertNotNil(spec)
			assertNotNil(AssetContracts.AUDIO_GROUPS[spec.soundGroup])
		end

		local expectedAnims = {
			"BH_Anim_Driving",
			"BH_Anim_NPC_Idle",
			"BH_Anim_NPC_Boarding",
			"BH_Anim_NPC_Seated",
			"BH_Anim_NPC_Vomiting",
			"BH_Anim_NPC_Talking",
		}
		for _, id in expectedAnims do
			local spec = AssetContracts.getAnimation(id :: any)
			assertNotNil(spec)
			assertTrue(#spec.fallbackPose > 0)
		end

		for vehicleId, vehicleSpec in GameConfig.VEHICLES do
			local assetSpec = AssetContracts.getVehicleAsset(vehicleId)
			assertNotNil(assetSpec)
			assertEqual(assetSpec.id, vehicleSpec.assetContract)
			assertEqual(assetSpec.forwardAxis, "-Z")
		end

		assertNotNil(AssetContracts.TRAFFIC.BH_Traffic_Car)
		assertNotNil(AssetContracts.TRAFFIC.BH_Traffic_Motorbike)
		assertNotNil(AssetContracts.TRAFFIC.BH_Traffic_Scooter)
		assertNotNil(AssetContracts.TRAFFIC.BH_Traffic_EV)
		assertTrue(table.isfrozen(AssetContracts.AUDIO))
		assertTrue(table.isfrozen(AssetContracts.ANIMATIONS))
	end)

	it("validates audio, animation, and vehicle contracts against RoundPhase, VehiclePhase, and after-hours", function()
		-- Depot BGM valid in Lobby, rejected in ActiveShift
		assertTrue(AssetContracts.isValidForState("BH_BGM_Depot", "Lobby", "ParkedDepot", false))
		assertFalse(AssetContracts.isValidForState("BH_BGM_Depot", "ActiveShift", "DrivingRoute", false))

		-- Day vs Night BGM
		assertTrue(AssetContracts.isValidForState("BH_BGM_Day_Driving", "ActiveShift", "DrivingRoute", false))
		assertFalse(AssetContracts.isValidForState("BH_BGM_Day_Driving", "ActiveShift", "DrivingRoute", true))
		assertTrue(AssetContracts.isValidForState("BH_BGM_Night_Horror", "ActiveShift", "DrivingRoute", true))
		assertFalse(AssetContracts.isValidForState("BH_BGM_Night_Horror", "ActiveShift", "DrivingRoute", false))

		-- Engine Drive vs NPC Board vs Brake
		assertTrue(AssetContracts.isValidForState("BH_SFX_Engine_Drive", "ActiveShift", "DrivingRoute", false))
		assertFalse(AssetContracts.isValidForState("BH_SFX_Engine_Drive", "ActiveShift", "ParkedDepot", false))
		assertTrue(AssetContracts.isValidForState("BH_SFX_NPC_Board", "ActiveShift", "StopAligned", false))
		assertFalse(AssetContracts.isValidForState("BH_SFX_NPC_Board", "ActiveShift", "DrivingRoute", false))
		assertTrue(AssetContracts.isValidForState("BH_SFX_Brake", "ActiveShift", "EmergencyBraked", false))
		assertFalse(AssetContracts.isValidForState("BH_SFX_Brake", "Lobby", "ParkedDepot", false))

		-- Animations
		assertTrue(AssetContracts.isValidForState("BH_Anim_Driving", "ActiveShift", "DrivingRoute", false))
		assertFalse(AssetContracts.isValidForState("BH_Anim_Driving", "Lobby", "ParkedDepot", false))
		assertTrue(AssetContracts.isValidForState("BH_Anim_NPC_Boarding", "ActiveShift", "StopAligned", false))
		assertFalse(AssetContracts.isValidForState("BH_Anim_NPC_Boarding", "ActiveShift", "DrivingRoute", false))

		-- Invalid states or unknown contract IDs
		assertFalse(AssetContracts.isValidForState("BH_Unknown_Asset", "ActiveShift", "DrivingRoute", false))
		assertFalse(AssetContracts.isValidForState("BH_SFX_Horn", "InvalidPhase" :: any, "DrivingRoute", false))
		assertFalse(AssetContracts.isValidForState("BH_SFX_Horn", "ActiveShift", "InvalidVehiclePhase" :: any, false))
	end)

	it("creates placeholder SoundGroups, Audio, Animations, and Vehicles idempotently", function()
		local repStorage = createMockNode("ReplicatedStorage")
		local soundService = createMockNode("SoundService")

		local reg1 = AssetContracts.ensurePlaceholderRegistry(repStorage, soundService, createMockNode)
		assertEqual(#soundService:GetChildren(), 5)
		assertEqual(#reg1.audio:GetChildren(), 11)
		assertEqual(#reg1.animations:GetChildren(), 6)
		assertEqual(#reg1.vehicles:GetChildren(), 3)
		assertEqual(#reg1.traffic:GetChildren(), 4)

		local horn = reg1.audio:FindFirstChild("BH_SFX_Horn")
		assertNotNil(horn)
		assertEqual(horn.SoundGroup, reg1.audioGroups.AG_Vehicle)
		assertEqual(horn:GetAttribute("BH_IsPlaceholder"), true)

		local drivingAnim = reg1.animations:FindFirstChild("BH_Anim_Driving")
		assertNotNil(drivingAnim)
		assertEqual(drivingAnim:GetAttribute("BH_Priority"), "Action")
		assertEqual(drivingAnim:GetAttribute("BH_FallbackPose"), "SeatedDrivingFallback")

		local busModel = reg1.vehicles:FindFirstChild("BH_Vehicle_Bus")
		assertNotNil(busModel)
		assertEqual(busModel:GetAttribute("BH_VehicleId"), "Bus")
		assertEqual(busModel:GetAttribute("BH_ForwardAxis"), "-Z")

		local carModel = reg1.traffic:FindFirstChild("BH_Traffic_Car")
		assertNotNil(carModel)
		assertEqual(carModel:GetAttribute("BH_ForwardAxis"), "-Z")

		-- Second call must be idempotent (no duplicate children)
		local reg2 = AssetContracts.ensurePlaceholderRegistry(repStorage, soundService, createMockNode)
		assertEqual(#soundService:GetChildren(), 5)
		assertEqual(#reg2.audio:GetChildren(), 11)
		assertEqual(#reg2.animations:GetChildren(), 6)
		assertEqual(#reg2.vehicles:GetChildren(), 3)
		assertEqual(#reg2.traffic:GetChildren(), 4)
	end)
end)
