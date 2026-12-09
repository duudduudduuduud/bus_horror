--!strict
-- Unit tests for GameConfig, Validate, and RateLimiter contracts.

local GameConfig = require("../../src/shared/Config/GameConfig")
local MapConfig = require("../../src/shared/Config/MapConfig")
local RateLimiter = require("../../src/shared/Util/RateLimiter")
local Validate = require("../../src/shared/Util/Validate")

describe("GameConfig", function()
	it("defines canon puzzle probabilities and core defaults", function()
		assertEqual(GameConfig.VEHICLES.Bus.puzzleRate, 0.15)
		assertEqual(GameConfig.VEHICLES.Metro.puzzleRate, 0.30)
		assertEqual(GameConfig.VEHICLES.Tram.puzzleRate, 0.45)
		assertEqual(GameConfig.DEFAULTS.LowHealthThresholdRatio, 0.20)
		assertEqual(GameConfig.DEFAULTS.CollisionCashPenaltyRatio, 0.10)
		assertEqual(GameConfig.DEFAULTS.MaxReprimands, 3)
		assertEqual(GameConfig.DEFAULTS.MaxStopCount, 6)
	end)

	it("deep-freezes configuration tables", function()
		assertTrue(table.isfrozen(GameConfig))
		assertTrue(table.isfrozen(GameConfig.VEHICLES))
		assertTrue(table.isfrozen(GameConfig.VEHICLES.Bus))
		assertTrue(table.isfrozen(GameConfig.RATE_LIMITS))
	end)
end)

describe("MapConfig", function()
	it("defines provisional greybox road widths and curve clearances for Bus MVP", function()
		assertTrue(table.isfrozen(MapConfig))
		assertTrue(table.isfrozen(MapConfig.HIGHWAY_MAIN))
		assertTrue(table.isfrozen(MapConfig.HIGHWAY_BOULEVARD_4L))
		assertTrue(table.isfrozen(MapConfig.STADIUM_FRONTAGE_STREET))
		assertEqual(MapConfig.APPROVAL.decisionId, "MAP-10")
		assertTrue(MapConfig.HIGHWAY_MAIN.totalPavedWidth >= MapConfig.BUS_MVP.width * 2 + 8)
		assertEqual(
			MapConfig.HIGHWAY_MAIN.laneCount * MapConfig.HIGHWAY_MAIN.laneWidth
				+ MapConfig.HIGHWAY_MAIN.shoulderWidthPerSide * 2,
			MapConfig.HIGHWAY_MAIN.totalPavedWidth
		)
		assertEqual(MapConfig.HIGHWAY_BOULEVARD_4L.laneCount * MapConfig.HIGHWAY_BOULEVARD_4L.laneWidth, 52)
		assertEqual(
			MapConfig.HIGHWAY_BOULEVARD_4L.carriagewayWidth + MapConfig.HIGHWAY_BOULEVARD_4L.shoulderWidthPerSide * 2,
			MapConfig.HIGHWAY_BOULEVARD_4L.totalPavedWidth
		)
		assertEqual(
			MapConfig.HIGHWAY_BOULEVARD_4L.totalPavedWidth + MapConfig.HIGHWAY_BOULEVARD_4L.sidewalkWidthPerSide * 2,
			MapConfig.HIGHWAY_BOULEVARD_4L.totalRowWidth
		)
		assertTrue(MapConfig.STADIUM_FRONTAGE_STREET.busTurnoutWidth >= MapConfig.BUS_MVP.width + 4)
		assertTrue(MapConfig.STADIUM_FRONTAGE_STREET.doorSwingClearance >= 4.0)
		assertTrue(MapConfig.SECONDARY_ROAD.cornerFlareLeg >= 8)
		assertTrue(MapConfig.CURVE_MODULES.minCenterlineRadiusPrimary > MapConfig.BUS_MVP.minTurnRadiusApprox)
	end)
end)

describe("Validate", function()
	it("rejects NaN, infinity, and out-of-range numbers", function()
		local nan = 0 / 0
		assertNil(Validate.number(nan, 0, 100))
		assertNil(Validate.number(math.huge, 0, 100))
		assertNil(Validate.number(-math.huge, -100, 100))
		assertNil(Validate.number(101, 0, 100))
		assertEqual(Validate.number(42.5, 0, 100), 42.5)
	end)

	it("validates integers, bounded UTF-8 strings, and half-star rounding", function()
		assertNil(Validate.integer(2.5, 1, 8))
		assertEqual(Validate.integer(3, 1, 8), 3)
		assertNil(Validate.string("", 1, 64))
		assertNil(Validate.string(string.rep("a", 65), 1, 64))
		assertEqual(Validate.string("stop_01", 1, 64), "stop_01")
		assertEqual(Validate.roundToHalfStar(3.74), 3.5)
		assertEqual(Validate.roundToHalfStar(99), 5)
		assertEqual(Validate.roundToHalfStar(0 / 0), 0)
	end)
end)

describe("RateLimiter", function()
	it("enforces burst limit, refills over time, and cleans up keys", function()
		local now = 100
		local limiter = RateLimiter.new(2, 4, function()
			return now
		end)

		assertTrue(limiter:allow(10))
		assertTrue(limiter:allow(10))
		assertFalse(limiter:allow(10))
		assertEqual(limiter:getKeyCount(), 1)

		-- Refill 1 token after 2 seconds (rate = 2 / 4 = 0.5 tokens/sec)
		now += 2
		assertTrue(limiter:allow(10))
		assertFalse(limiter:allow(10))

		limiter:clear(10)
		assertEqual(limiter:getKeyCount(), 0)
	end)
end)
