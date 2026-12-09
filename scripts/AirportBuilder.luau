--!strict
-- Pure exterior + airfield architecture builder for San_Bay (South Airport Island).
-- Inspired by Kansai International Airport (KIX):
--   1) Dual artificial sea islands linked by a central multi-lane taxiway bridge over a 60-stud sea channel.
--   2) Island 1 (X=[-720..560], Z=[570..835], width=1280 <= 1780 main island width):
--        - Long sleek curved-wing Terminal 1 concourse (central vaulted wave-wing hall + symmetrical wings + jetbridges)
--        - Landside Airport Railway Station & Transit Plaza inside the existing Air_Loop road loop + elevated skybridge
--        - Modern flared Control Tower + Fire Station + West Cargo/Maintenance hangars + cylindrical Fuel Farm
--        - Full-length Runway 1 with parallel taxiway, angled rapid-exit taxiways & concrete apron + East Support/Helipad
--   3) Island 2 (X=[-780..660], Z=[895..1135], width=1440 <= 1780 main island width):
--        - Stepped Terminal 2 peninsula + Fire Station + East Expansion apron + Runway 2 + parallel & rapid-exit taxiways
-- Strictly exterior/airfield architecture ONLY: zero trees, fences, lamps, benches, vehicles, or clutter.

local AirportBuilder = {}

export type Pt2D = { number }

export type PartSpec = {
	name: string,
	folder: string,
	shapeKind: "Box" | "Wedge",
	partShape: ("Block" | "Ball" | "Cylinder")?,
	pos: { number },
	size: { number },
	cframeMatrix: { number }?,
	colorRGB: { number },
	material: string,
	canCollide: boolean,
	transparency: number?,
	tags: { string }?,
	attributes: { [string]: any }?,
	tierGroup: string,
	yRange: { number },
	zRange: { number },
	polyXY: { Pt2D },
	polyXZ: { Pt2D },
}

AirportBuilder.FOOTPRINT_RECT = {
	minX = -240.0,
	maxX = 152.0,
	minZ = 594.0,
	maxZ = 652.0,
}

AirportBuilder.ROOF_LABEL_SPEC = {
	cx = -44.0,
	bottomY = 31.8,
	cz = 623.0,
	size = { 150.0, 54.0 }, -- World X = 150, World Z = 54 (Part Size 54 x 0.2 x 150 rotated -90 Y)
}

local TOP_GROUND = 2.50
local APRON_TOP = 2.85
local PLINTH_TOP = 3.30
local MARKING_BOT = 2.855
local MARKING_TOP = 2.885

-- Palette (modern KIX metallic silver, tinted aviation glass, clean concrete, airfield asphalt)
local C_CONCRETE = { 178, 182, 188 }
local C_CONCRETE_DARK = { 156, 162, 170 }
local C_PLINTH = { 142, 148, 156 }
local C_WALL_WHITE = { 232, 236, 242 }
local C_ROOF_SILVER = { 196, 204, 214 }
local C_ROOF_STEEL = { 154, 164, 178 }
local C_ROOF_RIB = { 218, 224, 232 }
local C_GLASS = { 46, 92, 128 }
local C_GLASS_CAB = { 70, 148, 184 }
local C_FRAME_DARK = { 54, 62, 74 }
local C_ASPHALT_RWY = { 50, 52, 58 }
local C_ASPHALT_TWY = { 76, 80, 88 }
local C_BLAST_PAD = { 66, 70, 76 }
local C_MARK_WHITE = { 242, 244, 248 }
local C_MARK_YELLOW = { 238, 194, 52 }
local C_FIRE_RED = { 188, 56, 52 }
local C_CARGO_SLATE = { 104, 114, 128 }
local C_TANK_WHITE = { 238, 240, 244 }
local C_HELIPAD_BLUE = { 62, 86, 120 }

local function boxPolyXZ(
	cx: number,
	cz: number,
	sx: number,
	sz: number,
	r00: number,
	r20: number,
	r02: number,
	r22: number
): { Pt2D }
	local hx, hz = sx * 0.5, sz * 0.5
	local corners = {
		{ -hx, -hz },
		{ hx, -hz },
		{ hx, hz },
		{ -hx, hz },
	}
	local poly: { Pt2D } = {}
	for _, c in corners do
		table.insert(poly, {
			cx + r00 * c[1] + r02 * c[2],
			cz + r20 * c[1] + r22 * c[2],
		})
	end
	return poly
end

local function makeMatrixYaw(yawRad: number): (number, number, number, number)
	local c, s = math.cos(yawRad), math.sin(yawRad)
	return c, -s, s, c -- r00, r20, r02, r22 for CFrame.Angles(0, yaw, 0) (LookVector = (-s,0,-c))
end

local function makeBox(
	specs: { PartSpec },
	folder: string,
	name: string,
	x1: number,
	x2: number,
	y1: number,
	y2: number,
	z1: number,
	z2: number,
	colorRGB: { number },
	material: string,
	opts: {
		tierGroup: string?,
		canCollide: boolean?,
		transparency: number?,
		partShape: ("Block" | "Ball" | "Cylinder")?,
		yawRad: number?,
		tags: { string }?,
		attributes: { [string]: any }?,
	}?
)
	local sx, sy, sz = x2 - x1, y2 - y1, z2 - z1
	local cx, cy, cz = (x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5
	local o = opts or {}
	local tg = o.tierGroup or "DistrictMass"
	local attrs = o.attributes
	if tg == "RoadMarking" and attrs == nil then
		attrs = { MarkingLayer = "Airport" }
	end
	local polyXY: { Pt2D } = { { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 } }
	local r00, r20, r02, r22 = 1, 0, 0, 1
	local cf: { number }
	if o.partShape == "Cylinder" and (o.yawRad == nil) then
		-- Upright vertical cylinder: local X axis maps to World +Y -> R01=-1, R10=1 -> Z+90deg
		cf = { cx, cy, cz, 0, -1, 0, 1, 0, 0, 0, 0, 1 }
		local uprightSize = { sy, sx, sz }
		table.insert(specs, {
			name = name,
			folder = folder,
			shapeKind = "Box",
			partShape = "Cylinder",
			pos = { cx, cy, cz },
			size = uprightSize,
			cframeMatrix = cf,
			colorRGB = colorRGB,
			material = material,
			canCollide = if o.canCollide ~= nil then o.canCollide else true,
			transparency = o.transparency or 0,
			tags = o.tags or { "BH_District", "BH_AirportExterior" },
			attributes = attrs,
			tierGroup = tg,
			polyXZ = boxPolyXZ(cx, cz, sx, sz, 1, 0, 0, 1),
			polyXY = polyXY,
			yRange = { y1, y2 },
			zRange = { z1, z2 },
		})
		return
	end

	if o.yawRad then
		local c, s = math.cos(o.yawRad), math.sin(o.yawRad)
		r00, r20, r02, r22 = c, -s, s, c
		cf = { cx, cy, cz, c, 0, s, 0, 1, 0, -s, 0, c }
	else
		cf = { cx, cy, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
	end

	table.insert(specs, {
		name = name,
		folder = folder,
		shapeKind = "Box",
		partShape = o.partShape,
		pos = { cx, cy, cz },
		size = { sx, sy, sz },
		cframeMatrix = cf,
		colorRGB = colorRGB,
		material = material,
		canCollide = if o.canCollide ~= nil then o.canCollide else true,
		transparency = o.transparency or 0,
		tags = o.tags or { "BH_District", "BH_AirportExterior" },
		attributes = attrs,
		tierGroup = tg,
		polyXZ = boxPolyXZ(cx, cz, sx, sz, r00, r20, r02, r22),
		polyXY = polyXY,
		yRange = { y1, y2 },
		zRange = { z1, z2 },
	})
end

-- Adds a right-triangle wedge extrusion in XZ (flat vertical prism from bottomY to topY), identical to Junction geometry.
local function makeFlatRightTriangleXZ(
	specs: { PartSpec },
	folder: string,
	name: string,
	rightAnglePt: Pt2D,
	legA: Pt2D,
	legB: Pt2D,
	y1: number,
	y2: number,
	colorRGB: { number },
	material: string,
	tierGroup: string,
	canCollide: boolean
)
	local ax, az = legA[1] - rightAnglePt[1], legA[2] - rightAnglePt[2]
	local bx, bz = legB[1] - rightAnglePt[1], legB[2] - rightAnglePt[2]
	local lenA = math.sqrt(ax * ax + az * az)
	local lenB = math.sqrt(bx * bx + bz * bz)
	if lenA < 1e-4 or lenB < 1e-4 then
		return
	end
	local uax, uaz = ax / lenA, az / lenA
	local ubx, ubz = bx / lenB, bz / lenB
	-- Wedge local right angle at (+Y,-Z), slopes down from +Y,+Z? In Roblox WedgePart, ramp rises from -Z (bottom -Y) to +Z (top +Y).
	-- Rotating local +X along normal (y1..y2 vertical thickness = Size.X), +Z along uB, +Y along uA:
	-- Actually build via clean axis basis matching addRightTriangleXY:
	-- RightVector (+X) = uY (up? No, height = y2 - y1 along local X):
	-- Cross check determinant = +1:
	-- Let Right = (0, 1, 0) [width along Y = height], Up = (uax, 0, uaz) [leg A], Back = (ubx, 0, ubz) [leg B]
	local crossY = uax * ubz - uaz * ubx -- Right=(0,1,0), Up=(uax,0,uaz), Back=(-ubx,0,-ubz) => det = uax*ubz - uaz*ubx
	if math.abs(crossY) < 0.5 then
		return
	end
	if crossY < 0 then
		uax, uaz, ubx, ubz = ubx, ubz, uax, uaz
		lenA, lenB = lenB, lenA
	end
	local mx = rightAnglePt[1] + 0.5 * (uax * lenA + ubx * lenB)
	local mz = rightAnglePt[2] + 0.5 * (uaz * lenA + ubz * lenB)
	local cy = (y1 + y2) * 0.5
	local height = y2 - y1
	-- Roblox WedgePart: right angle is at (-lenA/2)*Up + (+lenB/2)*Back, so Back = -uB.
	local cf = {
		mx,
		cy,
		mz,
		0,
		uax,
		-ubx,
		1,
		0,
		0,
		0,
		uaz,
		-ubz,
	}
	local p1x, p1z = rightAnglePt[1] + uax * lenA, rightAnglePt[2] + uaz * lenA
	local p2x, p2z = rightAnglePt[1] + ubx * lenB, rightAnglePt[2] + ubz * lenB
	local minX = math.min(rightAnglePt[1], p1x, p2x)
	local maxX = math.max(rightAnglePt[1], p1x, p2x)
	local minZ = math.min(rightAnglePt[2], p1z, p2z)
	local maxZ = math.max(rightAnglePt[2], p1z, p2z)
	table.insert(specs, {
		name = name,
		folder = folder,
		shapeKind = "Wedge",
		partShape = nil,
		pos = { mx, cy, mz },
		size = { height, lenA, lenB },
		cframeMatrix = cf,
		colorRGB = colorRGB,
		material = material,
		canCollide = canCollide,
		transparency = 0,
		tags = { "BH_District", "BH_AirportExterior" },
		tierGroup = tierGroup,
		polyXZ = {
			{ rightAnglePt[1], rightAnglePt[2] },
			{ p1x, p1z },
			{ p2x, p2z },
		},
		polyXY = { { minX, y1 }, { maxX, y1 }, { maxX, y2 }, { minX, y2 } },
		yRange = { y1, y2 },
		zRange = { minZ, maxZ },
	})
end

-- Adds a vertical WedgePart roof slope rising from eaveZ/eaveX inward.
-- dir = "N" (rises +Z), "S" (rises -Z), "W" (rises +X), "E" (rises -X)
local function makeRoofSlope(
	specs: { PartSpec },
	folder: string,
	name: string,
	x1: number,
	x2: number,
	y1: number,
	y2: number,
	z1: number,
	z2: number,
	dir: "N" | "S" | "E" | "W",
	colorRGB: { number },
	material: string
)
	local sx, sy, sz = x2 - x1, y2 - y1, z2 - z1
	local cx, cy, cz = (x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5
	local yaw = 0
	local size: { number } = { sx, sy, sz }
	if dir == "N" then
		yaw = 0 -- low at -Z, high at +Z
	elseif dir == "S" then
		yaw = math.pi -- low at +Z, high at -Z
	elseif dir == "W" then
		yaw = -math.pi * 0.5 -- Look (-Z) -> +X, Back (+Z) -> -X? Check: yaw = -90: R00=0,R02=-1 -> +Z goes to -X, so -Z goes to +X! Wait: we want low at -X, high at +X -> +Z along +X -> yaw = +pi/2!
		yaw = math.pi * 0.5
		size = { sz, sy, sx }
	else -- "E": low at +X, high at -X -> +Z along -X -> yaw = -pi/2
		yaw = -math.pi * 0.5
		size = { sz, sy, sx }
	end
	local c, s = math.cos(yaw), math.sin(yaw)
	local cf = { cx, cy, cz, c, 0, s, 0, 1, 0, -s, 0, c }
	local r00, r20, r02, r22 = makeMatrixYaw(yaw)
	table.insert(specs, {
		name = name,
		folder = folder,
		shapeKind = "Wedge",
		partShape = nil,
		pos = { cx, cy, cz },
		size = size,
		cframeMatrix = cf,
		colorRGB = colorRGB,
		material = material,
		canCollide = true,
		transparency = 0,
		tags = { "BH_District", "BH_AirportExterior" },
		tierGroup = "DistrictMass",
		polyXZ = boxPolyXZ(cx, cz, size[1], size[3], r00, r20, r02, r22),
		polyXY = { { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 } },
		yRange = { y1, y2 },
		zRange = { z1, z2 },
	})
end

-- Adds a non-overlapping rapid-exit taxiway parallelogram spanning Z=[zN..zS] between parallel taxiway and runway.
-- Slope runs from (xTopLeft..xTopRight, zN) down to (xTopLeft+dx..xTopRight+dx, zS) as two right-angle triangles.
local function makeParallelogramConnector(
	specs: { PartSpec },
	folder: string,
	baseName: string,
	xTopL: number,
	xTopR: number,
	dx: number,
	zN: number,
	zS: number,
	y1: number,
	y2: number,
	colorRGB: { number },
	material: string,
	tierGroup: string,
	canCollide: boolean
)
	local pTL: Pt2D = { xTopL, zN }
	local pTR: Pt2D = { xTopR, zN }
	local pBL: Pt2D = { xTopL + dx, zS }
	local pBR: Pt2D = { xTopR + dx, zS }
	local signDx = if dx >= 0 then 1 else -1
	-- Split parallelogram into 2 axis-aligned right triangles + center slanted strip? Wait:
	-- Actually only when |dx| > 0: split into Triangle West (pTL, {xTopL, zS}, pBL) + central box? Wait:
	-- Better: a right triangle is NOT needed inside the center if we project vertically:
	-- Let xMidL = xTopL + dx (if dx > 0) -> pTL=(x1,zN), pTR=(x2,zN), pBL=(x1+dx,zS), pBR=(x2+dx,zS).
	-- Drop perpendiculars from pBL onto zN -> {xTopL+dx, zN}, and from pTR onto zS -> {xTopR, zS}!
	-- If xTopL + dx < xTopR (when overlap exists in X), middle is a pure rectangle [xTopL+dx .. xTopR] x [zN .. zS],
	-- flanked by 2 exact right triangles! If xTopL + dx >= xTopR, split diagonal across [zN..zS] without rectangle.
	if signDx > 0 then
		if xTopL + dx < xTopR - 0.1 then
			makeFlatRightTriangleXZ(
				specs,
				folder,
				baseName .. "_TriW",
				{ xTopL + dx, zN },
				pTL,
				pBL,
				y1,
				y2,
				colorRGB,
				material,
				tierGroup,
				canCollide
			)
			makeBox(specs, folder, baseName .. "_Mid", xTopL + dx, xTopR, y1, y2, zN, zS, colorRGB, material, {
				tierGroup = tierGroup,
				canCollide = canCollide,
			})
			makeFlatRightTriangleXZ(
				specs,
				folder,
				baseName .. "_TriE",
				{ xTopR, zS },
				pTR,
				pBR,
				y1,
				y2,
				colorRGB,
				material,
				tierGroup,
				canCollide
			)
		else
			-- Wide shift: split parallelogram along diagonal pTL->pBR into 2 triangles? Only right triangles work cleanly with WedgePart!
			-- Instead use small vertical steps or ensure dx <= (xTopR - xTopL - 2)! (18-stud taxiway across 28.96-stud gap -> dx = 16 -> ~29 deg angle, leaves 2-stud Mid rect!)
			makeFlatRightTriangleXZ(
				specs,
				folder,
				baseName .. "_TriW",
				{ xTopL + dx, zN },
				pTL,
				pBL,
				y1,
				y2,
				colorRGB,
				material,
				tierGroup,
				canCollide
			)
			makeFlatRightTriangleXZ(
				specs,
				folder,
				baseName .. "_TriE",
				{ xTopR, zS },
				pTR,
				pBR,
				y1,
				y2,
				colorRGB,
				material,
				tierGroup,
				canCollide
			)
		end
	else
		local absDx = -dx
		if xTopL < xTopR - absDx - 0.1 then
			makeFlatRightTriangleXZ(
				specs,
				folder,
				baseName .. "_TriW",
				{ xTopL, zS },
				pTL,
				pBL,
				y1,
				y2,
				colorRGB,
				material,
				tierGroup,
				canCollide
			)
			makeBox(specs, folder, baseName .. "_Mid", xTopL, xTopR - absDx, y1, y2, zN, zS, colorRGB, material, {
				tierGroup = tierGroup,
				canCollide = canCollide,
			})
			makeFlatRightTriangleXZ(
				specs,
				folder,
				baseName .. "_TriE",
				{ xTopR - absDx, zN },
				pTR,
				pBR,
				y1,
				y2,
				colorRGB,
				material,
				tierGroup,
				canCollide
			)
		end
	end
end

-- Builds a full marked East-West Runway with blast pads, thresholds, centerline dashes & edge stripes.
local function buildRunway(
	specs: { PartSpec },
	folder: string,
	prefix: string,
	x1: number,
	x2: number,
	z1: number,
	z2: number
)
	local zMid = (z1 + z2) * 0.5
	-- Blast pads outside threshold ends
	makeBox(
		specs,
		folder,
		prefix .. "_BlastPadW",
		x1 - 24,
		x1 - 0.05,
		TOP_GROUND,
		APRON_TOP,
		z1,
		z2,
		C_BLAST_PAD,
		"Asphalt",
		{ tierGroup = "DistrictMass" }
	)
	makeBox(
		specs,
		folder,
		prefix .. "_BlastPadE",
		x2 + 0.05,
		x2 + 24,
		TOP_GROUND,
		APRON_TOP,
		z1,
		z2,
		C_BLAST_PAD,
		"Asphalt",
		{ tierGroup = "DistrictMass" }
	)

	-- Main asphalt runway surface
	makeBox(
		specs,
		folder,
		prefix .. "_Surface",
		x1,
		x2,
		TOP_GROUND,
		APRON_TOP,
		z1,
		z2,
		C_ASPHALT_RWY,
		"Asphalt",
		{ tierGroup = "DistrictMass" }
	)

	-- Edge white stripes
	makeBox(
		specs,
		folder,
		prefix .. "_EdgeN",
		x1 + 4,
		x2 - 4,
		MARKING_BOT,
		MARKING_TOP,
		z1 + 1.2,
		z1 + 2.2,
		C_MARK_WHITE,
		"SmoothPlastic",
		{ tierGroup = "RoadMarking", canCollide = false }
	)
	makeBox(
		specs,
		folder,
		prefix .. "_EdgeS",
		x1 + 4,
		x2 - 4,
		MARKING_BOT,
		MARKING_TOP,
		z2 - 2.2,
		z2 - 1.2,
		C_MARK_WHITE,
		"SmoothPlastic",
		{ tierGroup = "RoadMarking", canCollide = false }
	)

	-- Threshold piano-key bars (6 stripes each end)
	for i = 0, 5 do
		local bz1 = z1 + 3.8 + i * 5.4
		local bz2 = bz1 + 2.6
		makeBox(
			specs,
			folder,
			string.format("%s_ThreshW_%d", prefix, i + 1),
			x1 + 8,
			x1 + 36,
			MARKING_BOT,
			MARKING_TOP,
			bz1,
			bz2,
			C_MARK_WHITE,
			"SmoothPlastic",
			{ tierGroup = "RoadMarking", canCollide = false }
		)
		makeBox(
			specs,
			folder,
			string.format("%s_ThreshE_%d", prefix, i + 1),
			x2 - 36,
			x2 - 8,
			MARKING_BOT,
			MARKING_TOP,
			bz1,
			bz2,
			C_MARK_WHITE,
			"SmoothPlastic",
			{ tierGroup = "RoadMarking", canCollide = false }
		)
	end

	-- Aiming point blocks
	for _, xAim in ipairs({ { x1 + 92, x1 + 124 }, { x2 - 124, x2 - 92 } }) do
		makeBox(
			specs,
			folder,
			string.format("%s_AimN_%d", prefix, math.floor(xAim[1])),
			xAim[1],
			xAim[2],
			MARKING_BOT,
			MARKING_TOP,
			z1 + 6.5,
			z1 + 11.5,
			C_MARK_WHITE,
			"SmoothPlastic",
			{ tierGroup = "RoadMarking", canCollide = false }
		)
		makeBox(
			specs,
			folder,
			string.format("%s_AimS_%d", prefix, math.floor(xAim[1])),
			xAim[1],
			xAim[2],
			MARKING_BOT,
			MARKING_TOP,
			z2 - 11.5,
			z2 - 6.5,
			C_MARK_WHITE,
			"SmoothPlastic",
			{ tierGroup = "RoadMarking", canCollide = false }
		)
	end

	-- Centerline dashes
	local cx = x1 + 62
	local dashIdx = 0
	while cx + 24 < x2 - 62 do
		dashIdx += 1
		makeBox(
			specs,
			folder,
			string.format("%s_Center_%02d", prefix, dashIdx),
			cx,
			cx + 22,
			MARKING_BOT,
			MARKING_TOP,
			zMid - 0.7,
			zMid + 0.7,
			C_MARK_WHITE,
			"SmoothPlastic",
			{ tierGroup = "RoadMarking", canCollide = false }
		)
		cx += 44
	end
end

function AirportBuilder.build(): { PartSpec }
	local specs: { PartSpec } = {}
	local distFolder = "Districts/San_Bay"
	local lmFolder = "Landmarks/San_Bay_Landmark"

	-- =========================================================================
	-- 1. ISLAND 1 APRONS, TAXIWAYS & RUNWAY 1 (RUNWAY SOUTH)
	--    Strictly outside San_Bay_Footprint ([-240..152, 594..652]) & Air_Loop ([168..337, 573..717])
	-- =========================================================================
	-- Main South Concrete Apron (West + Center under T1 gates, stops at X=148 to leave SignBoard clear)
	makeBox(
		specs,
		distFolder,
		"I1_Apron_South",
		-680,
		148,
		TOP_GROUND,
		APRON_TOP,
		652.05,
		724.0,
		C_CONCRETE,
		"Concrete"
	)
	-- West Cargo Apron (North-West side of Island 1, X < -240.05)
	makeBox(
		specs,
		distFolder,
		"I1_Apron_CargoW",
		-680,
		-240.05,
		TOP_GROUND,
		APRON_TOP,
		586.0,
		652.00,
		C_CONCRETE_DARK,
		"Concrete"
	)
	-- East Support / Ferry / Helipad Apron (East of Air_Loop X=337)
	makeBox(specs, distFolder, "I1_Apron_East", 355, 520, TOP_GROUND, APRON_TOP, 586.0, 724.0, C_CONCRETE, "Concrete")

	-- Parallel Taxiway A (Full length of Island 1 South of Air_Loop)
	makeBox(specs, distFolder, "I1_Taxiway_A", -680, 520, TOP_GROUND, APRON_TOP, 738.0, 756.0, C_ASPHALT_TWY, "Asphalt")
	makeBox(
		specs,
		distFolder,
		"I1_Taxiway_A_Line",
		-678,
		518,
		MARKING_BOT,
		MARKING_TOP,
		746.6,
		747.4,
		C_MARK_YELLOW,
		"SmoothPlastic",
		{ tierGroup = "RoadMarking", canCollide = false }
	)

	-- Connectors between Aprons (Z<=724) and Taxiway A (Z>=738)
	local i1ApronLinks = {
		{ -672, -652, "W1" },
		{ -460, -442, "W2" },
		{ -295, -230, "BridgeSpine" },
		{ -95, -77, "Mid" },
		{ 100, 118, "E1" },
		{ 470, 490, "EastApron" },
	}
	for _, lk in ipairs(i1ApronLinks) do
		makeBox(
			specs,
			distFolder,
			"I1_TwyLink_" .. lk[3],
			lk[1],
			lk[2],
			TOP_GROUND,
			APRON_TOP,
			724.02,
			737.98,
			C_ASPHALT_TWY,
			"Asphalt"
		)
	end

	-- Island 1 Runway (Runway South equivalent, X=[-680..520], Z=[778..816])
	buildRunway(specs, distFolder, "San_Bay_Runway", -680, 520, 778, 816)

	-- Perpendicular End Connectors & KIX Diagonal Rapid-Exit Taxiways in Z=[756.02 .. 777.98]
	makeBox(
		specs,
		distFolder,
		"I1_RwyEnd_W",
		-674,
		-654,
		TOP_GROUND,
		APRON_TOP,
		756.02,
		777.98,
		C_ASPHALT_TWY,
		"Asphalt"
	)
	makeBox(specs, distFolder, "I1_RwyEnd_E", 494, 514, TOP_GROUND, APRON_TOP, 756.02, 777.98, C_ASPHALT_TWY, "Asphalt")
	-- Central bridge alignment cross-link North of Runway 1
	makeBox(
		specs,
		distFolder,
		"I1_BridgeLink_N",
		-295,
		-230,
		TOP_GROUND,
		APRON_TOP,
		756.02,
		777.98,
		C_ASPHALT_TWY,
		"Asphalt"
	)
	-- South throat South of Runway 1 leading into Channel Bridge
	makeBox(
		specs,
		distFolder,
		"I1_BridgeLink_S",
		-295,
		-230,
		TOP_GROUND,
		APRON_TOP,
		816.02,
		834.98,
		C_ASPHALT_TWY,
		"Asphalt"
	)

	-- Rapid-exit angled taxiways (clean non-overlapping WedgePart parallelograms)
	makeParallelogramConnector(
		specs,
		distFolder,
		"I1_RapidExit_1",
		-540,
		-522,
		15,
		756.02,
		777.98,
		TOP_GROUND,
		APRON_TOP,
		C_ASPHALT_TWY,
		"Asphalt",
		"DistrictMass",
		true
	)
	makeParallelogramConnector(
		specs,
		distFolder,
		"I1_RapidExit_2",
		-155,
		-137,
		15,
		756.02,
		777.98,
		TOP_GROUND,
		APRON_TOP,
		C_ASPHALT_TWY,
		"Asphalt",
		"DistrictMass",
		true
	)
	makeParallelogramConnector(
		specs,
		distFolder,
		"I1_RapidExit_3",
		70,
		88,
		-15,
		756.02,
		777.98,
		TOP_GROUND,
		APRON_TOP,
		C_ASPHALT_TWY,
		"Asphalt",
		"DistrictMass",
		true
	)
	makeParallelogramConnector(
		specs,
		distFolder,
		"I1_RapidExit_4",
		310,
		328,
		-15,
		756.02,
		777.98,
		TOP_GROUND,
		APRON_TOP,
		C_ASPHALT_TWY,
		"Asphalt",
		"DistrictMass",
		true
	)

	-- =========================================================================
	-- 2. TERMINAL 1 (ICONIC KIX WINGED CONCOURSE ON FOOTPRINT X=[-240..152], Z=[594..652])
	--    All ground parts inside Footprint sit at Y >= 2.90; RoofLabel sits at (-44, 31.8, 623)
	-- =========================================================================
	-- Plinth & Sidewalk Apron Shelf inside Footprint
	makeBox(specs, distFolder, "T1_Plinth", -240.0, 152.0, 2.90, PLINTH_TOP, 594.0, 652.0, C_PLINTH, "Concrete")

	-- Central Terminal Hall (Renzo Piano stepped curved airfoil profile; crown flat at Y=31.80 under RoofLabel)
	makeBox(specs, distFolder, "T1_Center_GndGlass", -120, 32, PLINTH_TOP, 10.5, 596, 650, C_GLASS, "SmoothPlastic")
	makeBox(specs, distFolder, "T1_Center_MidBand", -120.8, 32.8, 10.5, 12.2, 595.5, 650.5, C_ROOF_SILVER, "Metal")
	makeBox(specs, distFolder, "T1_Center_UpGlass", -120, 32, 12.2, 20.5, 596, 650, C_GLASS, "SmoothPlastic")
	makeBox(specs, distFolder, "T1_Center_UpperDeck", -121, 33, 20.5, 25.2, 595.5, 650.5, C_WALL_WHITE, "SmoothPlastic")

	-- Stepped metallic wave roof crown (Y <= 31.80 so San_Bay_RoofLabel at Y=31.80..32.00 has 0 occlusion)
	makeBox(specs, distFolder, "T1_Center_RoofLower", -124, 36, 25.2, 27.6, 594.5, 651.5, C_ROOF_STEEL, "Metal")
	makeBox(specs, distFolder, "T1_Center_RoofMid", -122, 34, 27.6, 29.8, 595.2, 650.8, C_ROOF_SILVER, "Metal")
	makeBox(specs, distFolder, "T1_Center_RoofCrown", -120, 32, 29.8, 31.80, 595.8, 650.2, C_ROOF_RIB, "Metal")

	-- External structural ribs along Central Hall North & South facades (strictly outside RoofLabel Z=[596..650] & MidBand)
	for i = 0, 8 do
		local rx = -116 + i * 18
		makeBox(
			specs,
			distFolder,
			string.format("T1_Center_RibN_%d", i + 1),
			rx - 0.8,
			rx + 0.8,
			PLINTH_TOP,
			25.0,
			594.1,
			595.4,
			C_ROOF_RIB,
			"Metal"
		)
		makeBox(
			specs,
			distFolder,
			string.format("T1_Center_RibS_%d", i + 1),
			rx - 0.8,
			rx + 0.8,
			PLINTH_TOP,
			25.0,
			650.6,
			651.9,
			C_ROOF_RIB,
			"Metal"
		)
	end

	-- Symmetrical Wing Concourses (West X=[-239.5..-121.2], East X=[33.2..151.5])
	local wings = {
		{ tag = "W", x1 = -239.5, x2 = -121.2 },
		{ tag = "E", x1 = 33.2, x2 = 151.5 },
	}
	for _, w in ipairs(wings) do
		makeBox(
			specs,
			distFolder,
			"T1_Wing_" .. w.tag .. "_Glass",
			w.x1,
			w.x2,
			PLINTH_TOP,
			14.0,
			609.0,
			637.0,
			C_GLASS,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			distFolder,
			"T1_Wing_" .. w.tag .. "_Fascia",
			w.x1 - 0.2,
			w.x2 + 0.2,
			14.0,
			15.4,
			607.5,
			638.5,
			C_ROOF_SILVER,
			"Metal"
		)
		-- Wave gull-wing roof deck + North/South Wedge slopes
		makeBox(
			specs,
			distFolder,
			"T1_Wing_" .. w.tag .. "_RoofCenter",
			w.x1,
			w.x2,
			15.4,
			18.4,
			616.0,
			630.0,
			C_ROOF_RIB,
			"Metal"
		)
		makeRoofSlope(
			specs,
			distFolder,
			"T1_Wing_" .. w.tag .. "_SlopeN",
			w.x1,
			w.x2,
			15.4,
			18.4,
			607.8,
			615.98,
			"N",
			C_ROOF_SILVER,
			"Metal"
		)
		makeRoofSlope(
			specs,
			distFolder,
			"T1_Wing_" .. w.tag .. "_SlopeS",
			w.x1,
			w.x2,
			15.4,
			18.4,
			630.02,
			638.2,
			"S",
			C_ROOF_SILVER,
			"Metal"
		)
		-- Structural wing ribs on North & South faces every 16 studs (strictly clear of Glass & Fascia)
		local rx = w.x1 + 8
		local ribN = 0
		while rx <= w.x2 - 4 do
			ribN += 1
			makeBox(
				specs,
				distFolder,
				string.format("T1_Wing_%s_RibN_%d", w.tag, ribN),
				rx - 0.6,
				rx + 0.6,
				PLINTH_TOP,
				13.98,
				607.8,
				608.95,
				C_WALL_WHITE,
				"SmoothPlastic"
			)
			makeBox(
				specs,
				distFolder,
				string.format("T1_Wing_%s_RibS_%d", w.tag, ribN),
				rx - 0.6,
				rx + 0.6,
				PLINTH_TOP,
				13.98,
				637.05,
				638.2,
				C_WALL_WHITE,
				"SmoothPlastic"
			)
			rx += 16
		end
	end

	-- Landside Departure Canopy (North side of Central Hall, strictly outside Footprint Z < 594)
	makeBox(specs, distFolder, "T1_NorthCanopy_Deck", -105, 17, 11.5, 13.8, 584.0, 593.9, C_ROOF_RIB, "Metal")
	for i = 0, 5 do
		local px = -95 + i * 21
		makeBox(
			specs,
			distFolder,
			string.format("T1_NorthCanopy_Col_%d", i + 1),
			px - 0.7,
			px + 0.7,
			TOP_GROUND,
			11.5,
			584.5,
			586.5,
			C_ROOF_STEEL,
			"Metal"
		)
	end

	-- 10 Airside Passenger Boarding Bridges / Jetbridge Piers (extending South onto Apron Z=638..668)
	local gateXs = { -222, -190, -158, -126, -86, -44, -2, 46, 82, 118 }
	for idx, gx in ipairs(gateXs) do
		local isCenterHall = (gx >= -121 and gx <= 33)
		if not isCenterHall then
			-- Wing gate connector from Wing glass (Z=637) to South Footprint edge (Z=651.95)
			makeBox(
				specs,
				distFolder,
				string.format("T1_GateNode_%02d", idx),
				gx - 2.2,
				gx + 2.2,
				6.8,
				10.6,
				638.55,
				651.95,
				C_ROOF_SILVER,
				"Metal"
			)
		end
		-- Outer elevated jetbridge finger over Apron (Z=652.05..668.0, Y=6.8..10.2) + end support leg to APRON_TOP
		makeBox(
			specs,
			distFolder,
			string.format("T1_Jetbridge_%02d", idx),
			gx - 1.8,
			gx + 1.8,
			6.8,
			10.2,
			652.05,
			668.0,
			C_WALL_WHITE,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			distFolder,
			string.format("T1_JetbridgeLeg_%02d", idx),
			gx - 0.8,
			gx + 0.8,
			APRON_TOP,
			6.8,
			665.2,
			667.4,
			C_ROOF_STEEL,
			"Metal"
		)
	end

	-- =========================================================================
	-- 3. AIRPORT RAILWAY STATION & TRANSIT PLAZA (Inside Air_Loop X=[217..288], Z=[622..668])
	--    Connected to Terminal 1 East Wing via high-clearance Glass Skybridge (Y=10.6..14.8)
	-- =========================================================================
	makeBox(specs, distFolder, "RailStation_Plinth", 217, 288, TOP_GROUND, PLINTH_TOP, 622, 668, C_PLINTH, "Concrete")
	makeBox(specs, distFolder, "RailStation_Body", 220, 285, PLINTH_TOP, 13.5, 625, 665, C_GLASS, "SmoothPlastic")
	makeBox(specs, distFolder, "RailStation_RoofLow", 218, 287, 13.5, 15.6, 623, 667, C_ROOF_SILVER, "Metal")
	makeBox(specs, distFolder, "RailStation_RoofTop", 224, 281, 15.6, 18.0, 628, 662, C_ROOF_RIB, "Metal")
	-- Rib pillars on station facade
	for i = 0, 4 do
		local sz = 626 + i * 9.5
		makeBox(
			specs,
			distFolder,
			string.format("RailStation_RibW_%d", i + 1),
			219.2,
			219.95,
			PLINTH_TOP,
			13.48,
			sz - 0.6,
			sz + 0.6,
			C_WALL_WHITE,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			distFolder,
			string.format("RailStation_RibE_%d", i + 1),
			285.05,
			285.8,
			PLINTH_TOP,
			13.48,
			sz - 0.6,
			sz + 0.6,
			C_WALL_WHITE,
			"SmoothPlastic"
		)
	end
	-- Elevated Glass Skybridge linking Terminal 1 East Wing (X=151.9) to Railway Station (X=217.9) over Road X=168..212
	makeBox(
		specs,
		distFolder,
		"T1_Rail_Skybridge",
		151.9,
		217.9,
		10.6,
		14.0,
		621.0,
		629.0,
		C_GLASS_CAB,
		"SmoothPlastic"
	)
	makeBox(specs, distFolder, "T1_Rail_SkybridgeRoof", 151.9, 217.9, 14.0, 14.8, 620.6, 629.4, C_ROOF_RIB, "Metal")

	-- =========================================================================
	-- 4. CONTROL TOWER (Landmarks/San_Bay_Landmark) & WEST FIRE STATION
	-- =========================================================================
	-- Modern flared Control Tower at X=-265, Z=595.5 (resting on I1_Apron_CargoW between Terminal 1 and Cargo/Bridge)
	makeBox(specs, lmFolder, "San_Bay_TowerPlinth", -278, -252, APRON_TOP, 6.2, 586.5, 604.5, C_PLINTH, "Concrete", {
		tierGroup = "LandmarkDecor",
	})
	makeBox(
		specs,
		lmFolder,
		"San_Bay_ControlTower",
		-273,
		-257,
		6.2,
		44.5,
		589.0,
		602.0,
		C_WALL_WHITE,
		"SmoothPlastic",
		{ tierGroup = "LandmarkDecor" }
	)
	makeBox(specs, lmFolder, "San_Bay_TowerCollar", -276, -254, 44.5, 47.0, 586.5, 604.5, C_ROOF_STEEL, "Metal", {
		tierGroup = "LandmarkDecor",
	})
	makeBox(specs, lmFolder, "San_Bay_TowerCab", -280, -250, 47.0, 52.8, 582.5, 608.5, C_GLASS_CAB, "Glass", {
		tierGroup = "LandmarkDecor",
		transparency = 0.15,
	})
	makeBox(specs, lmFolder, "San_Bay_TowerRoof", -281, -249, 52.8, 54.4, 581.5, 609.5, C_ROOF_RIB, "Metal", {
		tierGroup = "LandmarkDecor",
	})
	makeBox(
		specs,
		lmFolder,
		"San_Bay_TowerRadome",
		-268,
		-262,
		54.4,
		58.2,
		592.5,
		598.5,
		C_WALL_WHITE,
		"SmoothPlastic",
		{
			tierGroup = "LandmarkDecor",
			partShape = "Ball",
		}
	)

	-- West Fire Station (next to Tower / Bridge Axis)
	makeBox(
		specs,
		distFolder,
		"I1_FireStation_Body",
		-286,
		-246,
		APRON_TOP,
		11.0,
		618,
		646,
		C_WALL_WHITE,
		"SmoothPlastic"
	)
	makeBox(specs, distFolder, "I1_FireStation_Roof", -287, -245, 11.0, 12.2, 617, 647, C_FIRE_RED, "Metal")

	-- =========================================================================
	-- 5. CARGO, MAINTENANCE HANGARS & AVIATION FUEL FARM (West Half X=[-670..-295])
	-- =========================================================================
	local hangars = {
		{ name = "I1_CargoHangar_1", x1 = -370, x2 = -302, z1 = 590, z2 = 642, h = 15.5 },
		{ name = "I1_CargoHangar_2", x1 = -454, x2 = -384, z1 = 590, z2 = 642, h = 15.5 },
		{ name = "I1_MaintenanceHangar", x1 = -542, x2 = -468, z1 = 588, z2 = 646, h = 18.0 },
	}
	for _, hg in ipairs(hangars) do
		makeBox(
			specs,
			distFolder,
			hg.name .. "_Wall",
			hg.x1,
			hg.x2,
			APRON_TOP,
			hg.h,
			hg.z1,
			hg.z2,
			C_WALL_WHITE,
			"Metal"
		)
		makeBox(
			specs,
			distFolder,
			hg.name .. "_Roof",
			hg.x1 - 1,
			hg.x2 + 1,
			hg.h,
			hg.h + 2.2,
			hg.z1 - 1,
			hg.z2 + 1,
			C_CARGO_SLATE,
			"Metal"
		)
		makeBox(
			specs,
			distFolder,
			hg.name .. "_DoorS",
			hg.x1 + 6,
			hg.x2 - 6,
			APRON_TOP,
			hg.h - 2.5,
			hg.z2 + 0.05,
			hg.z2 + 0.45,
			C_FRAME_DARK,
			"Metal"
		)
	end

	-- Aviation Fuel Farm (2 x 4 grid of cylindrical storage tanks at NW corner)
	makeBox(specs, distFolder, "I1_FuelFarm_Pad", -674, -556, APRON_TOP, 3.3, 588, 648, C_PLINTH, "Concrete")
	for row = 0, 1 do
		local fz = 602 + row * 28
		for col = 0, 3 do
			local fx = -658 + col * 28
			makeBox(
				specs,
				distFolder,
				string.format("I1_FuelTank_%d_%d", row + 1, col + 1),
				fx - 7.5,
				fx + 7.5,
				3.3,
				14.2,
				fz - 7.5,
				fz + 7.5,
				C_TANK_WHITE,
				"Metal",
				{ partShape = "Cylinder" }
			)
		end
	end

	-- =========================================================================
	-- 6. EAST SUPPORT ZONE (Cargo, Fire Station & Helipad East of Air_Loop)
	-- =========================================================================
	makeBox(specs, distFolder, "I1_EastCargo_Hall", 442, 510, APRON_TOP, 12.0, 592, 624, C_CARGO_SLATE, "Metal")
	makeBox(specs, distFolder, "I1_EastFire_Body", 446, 510, APRON_TOP, 10.5, 632, 656, C_WALL_WHITE, "SmoothPlastic")
	makeBox(specs, distFolder, "I1_EastFire_Roof", 445, 511, 10.5, 11.6, 631, 657, C_FIRE_RED, "Metal")

	-- Helipad Marking Pad
	makeBox(specs, distFolder, "I1_Helipad_Base", 442, 494, APRON_TOP, 3.1, 666, 712, C_HELIPAD_BLUE, "Concrete")
	makeBox(
		specs,
		distFolder,
		"I1_Helipad_H_L",
		458,
		462,
		3.11,
		3.15,
		677,
		701,
		C_MARK_WHITE,
		"SmoothPlastic",
		{ tierGroup = "RoadMarking", canCollide = false }
	)
	makeBox(
		specs,
		distFolder,
		"I1_Helipad_H_R",
		474,
		478,
		3.11,
		3.15,
		677,
		701,
		C_MARK_WHITE,
		"SmoothPlastic",
		{ tierGroup = "RoadMarking", canCollide = false }
	)
	makeBox(
		specs,
		distFolder,
		"I1_Helipad_H_Bar",
		462.1,
		473.9,
		3.11,
		3.15,
		687,
		691,
		C_MARK_WHITE,
		"SmoothPlastic",
		{ tierGroup = "RoadMarking", canCollide = false }
	)

	-- =========================================================================
	-- 7. CROSS-CHANNEL TAXIWAY BRIDGE (Z=[835.02 .. 894.98] over Ocean Channel)
	-- =========================================================================
	makeBox(
		specs,
		distFolder,
		"San_Bay_ChannelBridge_Deck",
		-298,
		-222,
		TOP_GROUND,
		APRON_TOP,
		835.02,
		894.98,
		C_ASPHALT_TWY,
		"Asphalt"
	)
	makeBox(
		specs,
		distFolder,
		"San_Bay_ChannelBridge_RailW",
		-299,
		-297,
		APRON_TOP,
		4.3,
		835.02,
		894.98,
		C_ROOF_SILVER,
		"Concrete"
	)
	makeBox(
		specs,
		distFolder,
		"San_Bay_ChannelBridge_RailE",
		-223,
		-221,
		APRON_TOP,
		4.3,
		835.02,
		894.98,
		C_ROOF_SILVER,
		"Concrete"
	)
	makeBox(
		specs,
		distFolder,
		"San_Bay_ChannelBridge_LineW",
		-280,
		-279.2,
		MARKING_BOT,
		MARKING_TOP,
		835.5,
		894.5,
		C_MARK_YELLOW,
		"SmoothPlastic",
		{ tierGroup = "RoadMarking", canCollide = false }
	)
	makeBox(
		specs,
		distFolder,
		"San_Bay_ChannelBridge_LineE",
		-240.8,
		-240,
		MARKING_BOT,
		MARKING_TOP,
		835.5,
		894.5,
		C_MARK_YELLOW,
		"SmoothPlastic",
		{ tierGroup = "RoadMarking", canCollide = false }
	)

	-- =========================================================================
	-- 8. ISLAND 2 (TERMINAL 2 PENINSULA, EXPANSION PAD & RUNWAY NORTH EQUIVALENT)
	--    X=[-780..660], Z=[895..1135] (Width = 1440 <= 1780 Main Island Width)
	-- =========================================================================
	-- Terminal 2 & Fire Station Peninsula Apron
	makeBox(specs, distFolder, "I2_Apron_Neck", -312, 92, TOP_GROUND, APRON_TOP, 895.0, 965.0, C_CONCRETE, "Concrete")
	makeBox(specs, distFolder, "I2_Apron_Main", -312, 92, TOP_GROUND, APRON_TOP, 965.05, 1024.0, C_CONCRETE, "Concrete")
	-- Expansion Area Pad (East side of Island 2 matching KIX diagram) + connector to Taxiway C
	makeBox(
		specs,
		distFolder,
		"I2_ExpansionPad",
		160,
		580,
		TOP_GROUND,
		APRON_TOP,
		974.0,
		1018.0,
		C_CONCRETE_DARK,
		"Concrete"
	)
	makeBox(
		specs,
		distFolder,
		"I2_ExpansionLink",
		350,
		380,
		TOP_GROUND,
		APRON_TOP,
		1018.02,
		1024.0,
		C_ASPHALT_TWY,
		"Asphalt"
	)

	-- Terminal 2 Building (low modern L-shaped satellite terminal + canopies)
	makeBox(specs, distFolder, "T2_MainBody", -196, -40, APRON_TOP, 11.5, 912, 946, C_WALL_WHITE, "SmoothPlastic")
	makeBox(
		specs,
		distFolder,
		"T2_MainGlass",
		-192,
		-44,
		APRON_TOP + 0.6,
		10.2,
		946.05,
		946.45,
		C_GLASS,
		"SmoothPlastic"
	)
	makeBox(specs, distFolder, "T2_MainRoof", -198, -38, 11.5, 13.4, 910, 948, C_CARGO_SLATE, "Metal")
	makeBox(specs, distFolder, "T2_EastWing", -68, -40, APRON_TOP, 10.5, 948.1, 982, C_WALL_WHITE, "SmoothPlastic")
	makeBox(specs, distFolder, "T2_EastWingRoof", -69, -39, 10.5, 12.0, 948.1, 983, C_CARGO_SLATE, "Metal")

	-- Island 2 Fire Station (beside Bridge Head)
	makeBox(
		specs,
		distFolder,
		"I2_FireStation_Body",
		-306,
		-246,
		APRON_TOP,
		10.2,
		912,
		942,
		C_WALL_WHITE,
		"SmoothPlastic"
	)
	makeBox(specs, distFolder, "I2_FireStation_Roof", -307, -245, 10.2, 11.4, 911, 943, C_FIRE_RED, "Metal")

	-- Island 2 Parallel Taxiway C + Connectors
	makeBox(
		specs,
		distFolder,
		"I2_Taxiway_C",
		-740,
		620,
		TOP_GROUND,
		APRON_TOP,
		1024.02,
		1042.0,
		C_ASPHALT_TWY,
		"Asphalt"
	)
	makeBox(
		specs,
		distFolder,
		"I2_Taxiway_C_Line",
		-738,
		618,
		MARKING_BOT,
		MARKING_TOP,
		1032.6,
		1033.4,
		C_MARK_YELLOW,
		"SmoothPlastic",
		{ tierGroup = "RoadMarking", canCollide = false }
	)

	-- Island 2 Runway (Outer Ocean Runway, 1360 studs long x 38 studs wide)
	buildRunway(specs, distFolder, "I2_Runway", -740, 620, 1072, 1110)

	-- Island 2 End & Angled Rapid-Exit Taxiways in Z=[1042.02 .. 1071.98]
	makeBox(
		specs,
		distFolder,
		"I2_RwyEnd_W",
		-734,
		-714,
		TOP_GROUND,
		APRON_TOP,
		1042.02,
		1071.98,
		C_ASPHALT_TWY,
		"Asphalt"
	)
	makeBox(
		specs,
		distFolder,
		"I2_RwyEnd_E",
		594,
		614,
		TOP_GROUND,
		APRON_TOP,
		1042.02,
		1071.98,
		C_ASPHALT_TWY,
		"Asphalt"
	)
	makeParallelogramConnector(
		specs,
		distFolder,
		"I2_RapidExit_1",
		-560,
		-540,
		17,
		1042.02,
		1071.98,
		TOP_GROUND,
		APRON_TOP,
		C_ASPHALT_TWY,
		"Asphalt",
		"DistrictMass",
		true
	)
	makeParallelogramConnector(
		specs,
		distFolder,
		"I2_RapidExit_2",
		-280,
		-260,
		17,
		1042.02,
		1071.98,
		TOP_GROUND,
		APRON_TOP,
		C_ASPHALT_TWY,
		"Asphalt",
		"DistrictMass",
		true
	)
	makeParallelogramConnector(
		specs,
		distFolder,
		"I2_RapidExit_3",
		40,
		60,
		-17,
		1042.02,
		1071.98,
		TOP_GROUND,
		APRON_TOP,
		C_ASPHALT_TWY,
		"Asphalt",
		"DistrictMass",
		true
	)
	makeParallelogramConnector(
		specs,
		distFolder,
		"I2_RapidExit_4",
		360,
		380,
		-17,
		1042.02,
		1071.98,
		TOP_GROUND,
		APRON_TOP,
		C_ASPHALT_TWY,
		"Asphalt",
		"DistrictMass",
		true
	)

	return specs
end

return AirportBuilder
