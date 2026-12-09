--!strict
-- Proposed greybox road network, clearance, curve radius, and naming specifications (MapConfig).
-- Width and clearance constants are provisional greybox defaults pending Producer approval in DECISIONS.md (MAP-10).

local function deepFreeze<T>(tbl: T): T
	if typeof(tbl) ~= "table" then
		return tbl
	end
	for _, value in pairs(tbl :: any) do
		if typeof(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	if not table.isfrozen(tbl :: any) then
		table.freeze(tbl :: any)
	end
	return tbl
end

local MapConfig = deepFreeze({
	APPROVAL = {
		status = "PROPOSED_GREYBOX_PENDING_PRODUCER",
		decisionId = "MAP-10",
		approved = false,
	},
	GRID_SCALE_STUDS = 60,
	BUS_MVP = {
		width = 10,
		length = 22,
		wheelbase = 14,
		maxSteerAngleDeg = 32,
		minTurnRadiusApprox = 22.4, -- 14 / tan(32 deg)
		minHeightClearance = 8,
	},
	HIGHWAY_MAIN = {
		totalPavedWidth = 34, -- 2 x 13-stud lanes + 2 x 4-stud paved shoulders
		laneCount = 2,
		laneWidth = 13,
		shoulderWidthPerSide = 4,
		sideClearanceMin = 6, -- Obstacle-free corridor margin outside pavement edge (total 46 studs ROW)
		topY = 3.0,
		thickness = 0.5,
		material = "Asphalt",
		surfaceColorRGB = { 66, 68, 74 },
		junctionColorRGB = { 56, 58, 64 },
		shoulderMarkerColorRGB = { 104, 108, 116 },
		guideColorRGB = { 220, 58, 64 },
		guideWidth = 3.8,
		guideBottomY = 3.07,
		guideTopY = 3.62, -- Upper staggered Y band (anti-Z-fighting edge tiers + RoadMarking 3.005..3.058 clearance)
	},
	HIGHWAY_BOULEVARD_4L = {
		totalPavedWidth = 56, -- 4 x 13-stud lanes (52 carriageway) + 2 x 2-stud paved gutter shoulders
		laneCount = 4,
		lanesPerDirection = 2,
		laneWidth = 13,
		carriagewayWidth = 52,
		shoulderWidthPerSide = 2,
		sidewalkWidthPerSide = 6, -- Raised continuous sidewalks flanking both edges
		totalRowWidth = 68, -- Exceeds legacy 46-stud ROW; only applied where >= 68 studs land exists for junctions + sidewalks
		topY = 3.0,
		sidewalkTopY = 3.45,
		appliedSegment = "Metro_SW_South <-> Airport_Jct <-> Metro_SE_South (Z=395, X=65..435)",
	},
	STADIUM_FRONTAGE_STREET = {
		laneCount = 2,
		lanesPerDirection = 1,
		throughPavedWidth = 34,
		busTurnoutWidth = 14, -- Dedicated Stop_02 bay outside main lanes so through traffic stays unobstructed
		busTurnoutBerthLength = 80,
		busTurnoutTotalLength = 132, -- Includes entry/exit taper ramps for 22-stud bus sweep
		frontPlatformWidth = 14,
		farSidewalkWidth = 8,
		doorSwingClearance = 4.5, -- Clear boarding zone along Z=-424 curb; shelter columns & pole placed behind this margin
		sidewalkTopY = 3.5,
	},
	SECONDARY_ROAD = {
		totalPavedWidth = 28, -- 2 x 11-stud lanes + 2 x 3-stud paved shoulders
		laneCount = 2,
		laneWidth = 11,
		shoulderWidthPerSide = 3,
		sideClearanceMin = 5,
		cornerFlareLeg = 10, -- Turn apron bevel for 22-stud bus tail-sweep clearance
		crosswalkWidth = 8,
		sidewalkTopY = 3.45,
		curbCutSlopeLength = 3.5,
		topY = 3.0,
		thickness = 0.5,
		material = "Asphalt",
		surfaceColorRGB = { 74, 76, 82 },
	},
	CURVE_MODULES = {
		minCenterlineRadiusPrimary = 36,
		minCenterlineRadiusSecondary = 28,
		arcSlicesPer90Deg = 6,
	},
	BRIDGE_DECK = {
		topY = 3.0,
		thickness = 0.5,
		waterTopY = 0.6,
		waterClearance = 1.9, -- BottomY = 2.5 flush with Island/Road bottom above 0.6 water surface
		surfaceColorRGB = { 80, 84, 92 },
	},
	OVERPASS_2TIER = {
		deckTopY = 20.0,
		deckBottomY = 18.5,
		width = 28,
		rampSlopeDeg = 13.7,
		verticalClearanceAboveSurfaceRoad = 15.5,
	},
	NAMING = {
		roadsContainer = "Roads",
		highwayFolder = "Highway_Main",
		segmentPrefix = "Highway_Segment_",
		junctionPrefix = "Junction_",
		guideFolder = "Guides",
		guidePrefix = "RoadGuide_",
	},
})

return MapConfig
