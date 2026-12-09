--!strict
-- Pure architectural builder for the two circular lotus-dome bus waiting pavilions flanking
-- MetropolisBusStation (LotusPavilion27 at X=27 and LotusPavilion474 at X=473.5), plus the
-- connecting sidewalk, curb-ramp, and crosswalk network integrating both pavilions into the
-- main bus station concourse and surrounding highway axes.

local BusStationPavilionBuilder = {}

export type PartSpec = {
	name: string,
	model: "LotusPavilion27" | "LotusPavilion474" | "SidewalkNetwork",
	instanceClass: "Part" | "WedgePart" | "Seat",
	partShape: ("Block" | "Ball" | "Cylinder")?,
	pos: { number },
	size: { number },
	cframeMatrix: { number }?,
	colorRGB: { number },
	material: string,
	canCollide: boolean,
	transparency: number?,
	disabled: boolean?,
	tierGroup: string,
	aabb: { minX: number, maxX: number, minY: number, maxY: number, minZ: number, maxZ: number },
}

-- Ground and street elevations matching live GuideRealm Experience 2 Studio geometry
local Y_GROUND_BASE = 2.50
local Y_COURT_TOP = 3.45
local Y_FOOTWAY14_TOP = 3.33
local Y_ROAD_TOP = 3.00

-- Pavilion plot boundaries matching MetropolisPlot_1 & MetropolisPlot_4 + North forecourt Z=290..303
BusStationPavilionBuilder.PAVILION_CONFIGS = {
	west = {
		modelName = "LotusPavilion27" :: "LotusPavilion27",
		tag = "West",
		cx = 27.0,
		cz = 326.0,
		plotMinX = 5.0,
		plotMaxX = 45.0,
		plotMinZ = 290.0,
		plotMaxZ = 349.0,
	},
	east = {
		modelName = "LotusPavilion474" :: "LotusPavilion474",
		tag = "East",
		cx = 473.5,
		cz = 326.0,
		plotMinX = 455.0,
		plotMaxX = 495.0,
		plotMinZ = 290.0,
		plotMaxZ = 349.0,
	},
}

-- Cohesive palette harmonizing with MetropolisBusStation & blooming lotus blossom aesthetic
local C_PLAZA_CONCRETE = { 196, 198, 190 }
local C_SIDEWALK = { 202, 205, 209 }
local C_SIDEWALK_FOOTWAY = { 184, 178, 168 }
local C_STEP_GRANITE = { 210, 208, 198 }
local C_SLATE_TRIM = { 66, 78, 84 }
local C_TERRAZZO_FLOOR = { 236, 234, 226 }
local C_MEDALLION_ROSE = { 216, 180, 172 }
local C_MEDALLION_IVORY = { 246, 232, 236 }
local C_PLANTER_TURF = { 96, 134, 76 }

local C_COL_STEEL = { 74, 96, 104 }
local C_STEEL_BEAM = { 60, 74, 80 }
local C_CHAMPAGNE_METAL = { 218, 194, 164 }
local C_SOFFIT_WHITE = { 240, 242, 238 }
local C_CANOPY_SILVER = { 224, 228, 222 }
local C_FASCIA_ROSE = { 228, 196, 188 }
local C_OCULUS_GLASS = { 198, 230, 236 }

local C_LOTUS_CORE_GLOW = { 255, 244, 224 }
local C_LOTUS_CALYX_PINK = { 240, 174, 196 }
local C_LOTUS_DOME_PEARL = { 248, 220, 230 }
local C_LOTUS_CROWN_ROSE = { 236, 152, 182 }
local C_LOTUS_VEIN_GOLD = { 236, 210, 168 }
local C_GOLD_STAMEN = { 226, 188, 118 }

local C_BENCH_TEAK = { 166, 116, 74 }
local C_BENCH_CUSHION = { 72, 114, 124 }

local C_RAMP_KHAKI = { 222, 214, 172 }
local C_RAMP_BASE = { 174, 178, 184 }
local C_TACTILE_GOLD = { 238, 196, 48 }
local C_CROSSWALK_WHITE = { 244, 244, 244 }

local function computeWorldAABB(cx: number, cy: number, cz: number, mat: { number }?, sz: { number })
	local hx, hy, hz = sz[1] * 0.5, sz[2] * 0.5, sz[3] * 0.5
	if not mat then
		return {
			minX = cx - hx,
			maxX = cx + hx,
			minY = cy - hy,
			maxY = cy + hy,
			minZ = cz - hz,
			maxZ = cz + hz,
		}
	end
	local rx, ry, rz = mat[4], mat[5], mat[6]
	local ux, uy, uz = mat[7], mat[8], mat[9]
	local bx, by, bz = mat[10], mat[11], mat[12]
	local ex = math.abs(rx) * hx + math.abs(ux) * hy + math.abs(bx) * hz
	local ey = math.abs(ry) * hx + math.abs(uy) * hy + math.abs(by) * hz
	local ez = math.abs(rz) * hx + math.abs(uz) * hy + math.abs(bz) * hz
	return {
		minX = cx - ex,
		maxX = cx + ex,
		minY = cy - ey,
		maxY = cy + ey,
		minZ = cz - ez,
		maxZ = cz + ez,
	}
end

local function makeVec(x: number, y: number, z: number): { number }
	return { x, y, z }
end

local function cross(a: { number }, b: { number }): { number }
	return {
		a[2] * b[3] - a[3] * b[2],
		a[3] * b[1] - a[1] * b[3],
		a[1] * b[2] - a[2] * b[1],
	}
end

local function normalize(v: { number }): { number }
	local m = math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3])
	if m < 1e-8 then
		return { 0, 1, 0 }
	end
	return { v[1] / m, v[2] / m, v[3] / m }
end

local function buildMatrix(pos: { number }, rightV: { number }, upV: { number }, backV: { number }): { number }
	return {
		pos[1],
		pos[2],
		pos[3],
		rightV[1],
		rightV[2],
		rightV[3],
		upV[1],
		upV[2],
		upV[3],
		backV[1],
		backV[2],
		backV[3],
	}
end

local function addAxisBox(
	specs: { PartSpec },
	model: "LotusPavilion27" | "LotusPavilion474" | "SidewalkNetwork",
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
		partShape: ("Block" | "Ball" | "Cylinder")?,
		canCollide: boolean?,
		transparency: number?,
		tierGroup: string?,
	}?
)
	local o = opts or {}
	local sx, sy, sz = x2 - x1, y2 - y1, z2 - z1
	local cx, cy, cz = (x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5
	local mat: { number }? = nil
	local outSize = { sx, sy, sz }
	if o.partShape == "Cylinder" then
		-- Rotate local +X cylinder length axis to world +Y
		mat = { cx, cy, cz, 0, -1, 0, 1, 0, 0, 0, 0, 1 }
		outSize = { sy, math.max(sx, sz), math.max(sx, sz) }
	end
	table.insert(specs, {
		name = name,
		model = model,
		instanceClass = "Part",
		partShape = o.partShape or "Block",
		pos = { cx, cy, cz },
		size = outSize,
		cframeMatrix = mat,
		colorRGB = colorRGB,
		material = material,
		canCollide = if o.canCollide ~= nil then o.canCollide else true,
		transparency = o.transparency or 0,
		tierGroup = o.tierGroup or "Pavilion",
		aabb = computeWorldAABB(cx, cy, cz, mat, outSize),
	})
end

local function addOrientedPart(
	specs: { PartSpec },
	model: "LotusPavilion27" | "LotusPavilion474" | "SidewalkNetwork",
	name: string,
	instanceClass: "Part" | "WedgePart" | "Seat",
	pos: { number },
	size: { number },
	rightV: { number },
	upV: { number },
	backV: { number },
	colorRGB: { number },
	material: string,
	opts: {
		partShape: ("Block" | "Ball" | "Cylinder")?,
		canCollide: boolean?,
		transparency: number?,
		disabled: boolean?,
		tierGroup: string?,
	}?
)
	local o = opts or {}
	local r = normalize(rightV)
	local u = normalize(upV)
	local b = normalize(backV)
	local mat = buildMatrix(pos, r, u, b)
	table.insert(specs, {
		name = name,
		model = model,
		instanceClass = instanceClass,
		partShape = if instanceClass == "Part" then (o.partShape or "Block") else nil,
		pos = pos,
		size = size,
		cframeMatrix = mat,
		colorRGB = colorRGB,
		material = material,
		canCollide = if o.canCollide ~= nil then o.canCollide else true,
		transparency = o.transparency or 0,
		disabled = o.disabled,
		tierGroup = o.tierGroup or "Pavilion",
		aabb = computeWorldAABB(pos[1], pos[2], pos[3], mat, size),
	})
end

-- Helper to add a Cylinder upright around vertical Y axis centered at (cx, yBottom..yTop, cz)
local function addVerticalCylinder(
	specs: { PartSpec },
	model: "LotusPavilion27" | "LotusPavilion474" | "SidewalkNetwork",
	name: string,
	cx: number,
	y1: number,
	y2: number,
	cz: number,
	radius: number,
	colorRGB: { number },
	material: string,
	opts: {
		canCollide: boolean?,
		transparency: number?,
		tierGroup: string?,
	}?
)
	addAxisBox(specs, model, name, cx - radius, cx + radius, y1, y2, cz - radius, cz + radius, colorRGB, material, {
		partShape = "Cylinder",
		canCollide = if opts and opts.canCollide ~= nil then opts.canCollide else true,
		transparency = if opts then opts.transparency else nil,
		tierGroup = if opts then opts.tierGroup else "PavilionBase",
	})
end

-- Adds a CurbCut wedge sloping down toward direction dir ("W" | "E" | "N" | "S")
-- High edge = yHigh (flush with sidewalk), low edge = Y_ROAD_TOP, plus base slab & yellow tactile pad
local function addCurbCut(
	specs: { PartSpec },
	name: string,
	x1: number,
	x2: number,
	z1: number,
	z2: number,
	dir: "W" | "E" | "N" | "S",
	yHigh: number?,
	omitBase: boolean?
)
	local topY = yHigh or Y_COURT_TOP
	local cx, cz = (x1 + x2) * 0.5, (z1 + z2) * 0.5
	local sx, sz = x2 - x1, z2 - z1
	local rampH = topY - Y_ROAD_TOP

	-- Sub-base supporting road level under the ramp (omitted when resting on an existing continuous road bed)
	if not omitBase then
		addAxisBox(
			specs,
			"SidewalkNetwork",
			name .. "_Base",
			x1,
			x2,
			Y_GROUND_BASE,
			Y_ROAD_TOP,
			z1,
			z2,
			C_RAMP_BASE,
			"Concrete",
			{
				tierGroup = "Sidewalk",
			}
		)
	end

	-- Roblox WedgePart: slope drops from high back (+Z_local) toward sharp low front (-Z_local)
	local lookV: { number }
	local wedgeSize: { number }
	local tacX1, tacX2, tacZ1, tacZ2 = x1 + 0.15, x2 - 0.15, z1 + 0.15, z2 - 0.15
	if dir == "W" then
		lookV = { -1, 0, 0 } -- High side at East (+X), slopes down to West (-X)
		wedgeSize = { sz, rampH, sx }
		tacX1, tacX2 = x1 + 0.15, x1 + 0.75
	elseif dir == "E" then
		lookV = { 1, 0, 0 } -- High side at West (-X), slopes down to East (+X)
		wedgeSize = { sz, rampH, sx }
		tacX1, tacX2 = x2 - 0.75, x2 - 0.15
	elseif dir == "N" then
		lookV = { 0, 0, -1 } -- High side at South (+Z), slopes down to North (-Z)
		wedgeSize = { sx, rampH, sz }
		tacZ1, tacZ2 = z1 + 0.15, z1 + 0.75
	else
		lookV = { 0, 0, 1 } -- High side at North (-Z), slopes down to South (+Z)
		wedgeSize = { sx, rampH, sz }
		tacZ1, tacZ2 = z2 - 0.75, z2 - 0.15
	end

	local upV = { 0, 1, 0 }
	local backV = { -lookV[1], -lookV[2], -lookV[3] }
	local rightV = cross(upV, backV)
	addOrientedPart(
		specs,
		"SidewalkNetwork",
		name .. "_Ramp",
		"WedgePart",
		{ cx, Y_ROAD_TOP + rampH * 0.5, cz },
		wedgeSize,
		rightV,
		upV,
		backV,
		C_RAMP_KHAKI,
		"Concrete",
		{ tierGroup = "Sidewalk" }
	)

	-- Yellow Tactile Warning Pad at the road threshold
	addAxisBox(
		specs,
		"SidewalkNetwork",
		name .. "_TactilePad",
		tacX1,
		tacX2,
		Y_ROAD_TOP + 0.01,
		Y_ROAD_TOP + 0.06,
		tacZ1,
		tacZ2,
		C_TACTILE_GOLD,
		"SmoothPlastic",
		{ canCollide = false, tierGroup = "RoadMarking" }
	)
end

-- Adds a painted white zebra crosswalk across a road rectangle [x1..x2, z1..z2]
-- trafficAxis = "NS" means traffic drives North-South so white bars run along Z spaced along X
-- trafficAxis = "EW" means traffic drives East-West so white bars run along X spaced along Z
local function addZebraCrosswalk(
	specs: { PartSpec },
	name: string,
	x1: number,
	x2: number,
	z1: number,
	z2: number,
	trafficAxis: "NS" | "EW",
	barCount: number
)
	local barWidth = 1.65
	if trafficAxis == "NS" then
		local usableW = (x2 - x1) - 1.6
		local step = usableW / barCount
		local startX = x1 + 0.8 + step * 0.5
		for i = 0, barCount - 1 do
			local bx = startX + i * step
			addAxisBox(
				specs,
				"SidewalkNetwork",
				string.format("%s_Bar%02d", name, i + 1),
				bx - barWidth * 0.5,
				bx + barWidth * 0.5,
				Y_ROAD_TOP + 0.01,
				Y_ROAD_TOP + 0.06,
				z1,
				z2,
				C_CROSSWALK_WHITE,
				"SmoothPlastic",
				{ canCollide = false, tierGroup = "RoadMarking" }
			)
		end
	else
		local usableD = (z2 - z1) - 1.6
		local step = usableD / barCount
		local startZ = z1 + 0.8 + step * 0.5
		for i = 0, barCount - 1 do
			local bz = startZ + i * step
			addAxisBox(
				specs,
				"SidewalkNetwork",
				string.format("%s_Bar%02d", name, i + 1),
				x1,
				x2,
				Y_ROAD_TOP + 0.01,
				Y_ROAD_TOP + 0.06,
				bz - barWidth * 0.5,
				bz + barWidth * 0.5,
				C_CROSSWALK_WHITE,
				"SmoothPlastic",
				{ canCollide = false, tierGroup = "RoadMarking" }
			)
		end
	end
end

-- Adds a 3D cupped, pointed-crest sculpted lotus petal anchored directly at (rRoot, yRoot)
-- Lower cupped blade pitches at pitch1Deg, upper pointed tapered twin-wedge crown pitches at pitch2Deg
local function addSculptedLotusPetal(
	specs: { PartSpec },
	model: "LotusPavilion27" | "LotusPavilion474",
	namePrefix: string,
	cx: number,
	cz: number,
	theta: number,
	rRoot: number,
	yRoot: number,
	pitch1Deg: number,
	len1: number,
	pitch2Deg: number,
	len2: number,
	width: number,
	thickness: number,
	petalRGB: { number },
	ribRGB: { number }
)
	local u = makeVec(math.cos(theta), 0, math.sin(theta))
	local t = makeVec(-math.sin(theta), 0, math.cos(theta))
	local p1 = math.rad(pitch1Deg)
	local p2 = math.rad(pitch2Deg)

	-- Segment 1 direction (forward along petal arc) & surface normal
	local l1 = makeVec(u[1] * math.cos(p1), math.sin(p1), u[3] * math.cos(p1))
	local n1 = makeVec(-u[1] * math.sin(p1), math.cos(p1), -u[3] * math.sin(p1))
	-- Ensure right x up = back (-l1): right = t, up = n1, back = -l1 => t x n1 = (-l1)?
	-- Check at theta=0, p=0: t=(0,0,1), n1=(0,1,0), t x n1 = (-1,0,0) = -u = -l1. Exact!
	local end1R = rRoot + len1 * math.cos(p1)
	local end1Y = yRoot + len1 * math.sin(p1)
	local mid1R = rRoot + len1 * 0.5 * math.cos(p1)
	local mid1Y = yRoot + len1 * 0.5 * math.sin(p1)

	-- Cupped dihedral wings (Left & Right halves tilted +-9 deg to give concave petal belly)
	local cupTilt = math.rad(9.0)
	for _, sideSign in ipairs({ -1, 1 }) do
		local sideTag = if sideSign < 0 then "L" else "R"
		local wingWidth = width * 0.48
		-- Rotate t and n1 slightly around l1 for V-cup
		local cTilt, sTilt = math.cos(cupTilt * sideSign), math.sin(cupTilt * sideSign)
		local wingT = makeVec(t[1] * cTilt + n1[1] * sTilt, t[2] * cTilt + n1[2] * sTilt, t[3] * cTilt + n1[3] * sTilt)
		local wingN = makeVec(n1[1] * cTilt - t[1] * sTilt, n1[2] * cTilt - t[2] * sTilt, n1[3] * cTilt - t[3] * sTilt)
		local off = sideSign * (wingWidth * 0.48)
		local wingPos =
			makeVec(cx + mid1R * u[1] + wingT[1] * off, mid1Y + wingT[2] * off, cz + mid1R * u[3] + wingT[3] * off)
		addOrientedPart(
			specs,
			model,
			namePrefix .. "_Belly_" .. sideTag,
			"Part",
			wingPos,
			{ wingWidth, thickness, len1 },
			wingT,
			wingN,
			makeVec(-l1[1], -l1[2], -l1[3]),
			petalRGB,
			"SmoothPlastic",
			{ canCollide = false, tierGroup = "LotusDome" }
		)
	end

	-- Central champagne vein spine bridging belly and upper tip
	local spine1Pos = makeVec(cx + mid1R * u[1] + n1[1] * 0.08, mid1Y + n1[2] * 0.08, cz + mid1R * u[3] + n1[3] * 0.08)
	addOrientedPart(
		specs,
		model,
		namePrefix .. "_Rib1",
		"Part",
		spine1Pos,
		{ 0.36, thickness + 0.14, len1 + 0.1 },
		t,
		n1,
		makeVec(-l1[1], -l1[2], -l1[3]),
		ribRGB,
		"Metal",
		{ canCollide = false, tierGroup = "LotusDome" }
	)

	-- Segment 2: Upper pointed lotus crown tip formed by mirrored WedgePart blades converging cleanly at center tip
	local l2 = makeVec(u[1] * math.cos(p2), math.sin(p2), u[3] * math.cos(p2))
	local n2 = makeVec(-u[1] * math.sin(p2), math.cos(p2), -u[3] * math.sin(p2))
	local mid2R = end1R + len2 * 0.5 * math.cos(p2)
	local mid2Y = end1Y + len2 * 0.5 * math.sin(p2)
	local halfW2 = width * 0.47

	for _, sideSign in ipairs({ -1, 1 }) do
		local sideTag = if sideSign < 0 then "L" else "R"
		local cTilt, sTilt = math.cos(cupTilt * sideSign), math.sin(cupTilt * sideSign)
		local wingT = makeVec(t[1] * cTilt + n2[1] * sTilt, t[2] * cTilt + n2[2] * sTilt, t[3] * cTilt + n2[3] * sTilt)
		local wingN = makeVec(n2[1] * cTilt - t[1] * sTilt, n2[2] * cTilt - t[2] * sTilt, n2[3] * cTilt - t[3] * sTilt)

		-- WedgePart pointed tip in -Z_local (= +l2):
		-- Right half (+sideSign): local +Y_up = +wingT, local -Z = +l2 => back = -l2, right = wingT x (-l2) = -wingN
		-- Left half (-sideSign): local +Y_up = -wingT, local -Z = +l2 => back = -l2, right = (-wingT) x (-l2) = +wingN
		local upW = makeVec(wingT[1] * sideSign, wingT[2] * sideSign, wingT[3] * sideSign)
		local rightW = makeVec(-wingN[1] * sideSign, -wingN[2] * sideSign, -wingN[3] * sideSign)
		local backW = makeVec(-l2[1], -l2[2], -l2[3])

		local off = sideSign * (halfW2 * 0.5)
		local wPos =
			makeVec(cx + mid2R * u[1] + wingT[1] * off, mid2Y + wingT[2] * off, cz + mid2R * u[3] + wingT[3] * off)
		addOrientedPart(
			specs,
			model,
			namePrefix .. "_Tip_" .. sideTag,
			"WedgePart",
			wPos,
			{ thickness, halfW2, len2 },
			rightW,
			upW,
			backW,
			petalRGB,
			"SmoothPlastic",
			{ canCollide = false, tierGroup = "LotusDome" }
		)
	end

	local spine2Pos = makeVec(cx + mid2R * u[1] + n2[1] * 0.08, mid2Y + n2[2] * 0.08, cz + mid2R * u[3] + n2[3] * 0.08)
	addOrientedPart(
		specs,
		model,
		namePrefix .. "_Rib2",
		"Part",
		spine2Pos,
		{ 0.30, thickness + 0.12, len2 * 0.92 },
		t,
		n2,
		makeVec(-l2[1], -l2[2], -l2[3]),
		ribRGB,
		"Metal",
		{ canCollide = false, tierGroup = "LotusDome" }
	)
end

-- Builds one complete circular lotus-dome waiting pavilion with plaza, colonnade, canopy ring,
-- 3-tier sculpted lotus dome, and 12 ergonomic Roblox Seat waiting benches inside.
local function buildOnePavilion(
	specs: { PartSpec },
	cfg: {
		modelName: "LotusPavilion27" | "LotusPavilion474",
		tag: string,
		cx: number,
		cz: number,
		plotMinX: number,
		plotMaxX: number,
		plotMinZ: number,
		plotMaxZ: number,
	}
)
	local model = cfg.modelName
	local cx, cz = cfg.cx, cfg.cz
	local px1, px2, pz1, pz2 = cfg.plotMinX, cfg.plotMaxX, cfg.plotMinZ, cfg.plotMaxZ

	-- 1. Plaza Concrete Floor Slab covering the plot [minX..maxX, Z=290..349] flush with sidewalks (TopY = 3.45)
	addAxisBox(
		specs,
		model,
		"PlazaBaseSlab",
		px1,
		px2,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		pz1,
		pz2,
		C_PLAZA_CONCRETE,
		"Concrete",
		{
			tierGroup = "PavilionCourt",
		}
	)

	-- Subtle symmetrical North arrival garden beds flanking the 10-stud North entry axis (zero Z-fighting)
	local northWalkHalf = 5.0
	for _, side in ipairs({
		{ "NW", px1 + 1.5, cx - northWalkHalf - 1.5 },
		{ "NE", cx + northWalkHalf + 1.5, px2 - 1.5 },
	}) do
		local gx1, gx2 = side[2] :: number, side[3] :: number
		local gz1, gz2 = pz1 + 1.8, pz1 + 13.8
		local cw = 0.55
		local tagName = side[1] :: string
		if gx2 - gx1 >= 4.0 then
			addAxisBox(
				specs,
				model,
				"NorthPlanterCurbN_" .. tagName,
				gx1,
				gx2,
				Y_COURT_TOP,
				Y_COURT_TOP + 0.24,
				gz1,
				gz1 + cw,
				C_SLATE_TRIM,
				"Slate",
				{
					tierGroup = "PavilionCourt",
				}
			)
			addAxisBox(
				specs,
				model,
				"NorthPlanterCurbS_" .. tagName,
				gx1,
				gx2,
				Y_COURT_TOP,
				Y_COURT_TOP + 0.24,
				gz2 - cw,
				gz2,
				C_SLATE_TRIM,
				"Slate",
				{
					tierGroup = "PavilionCourt",
				}
			)
			addAxisBox(
				specs,
				model,
				"NorthPlanterCurbW_" .. tagName,
				gx1,
				gx1 + cw,
				Y_COURT_TOP,
				Y_COURT_TOP + 0.24,
				gz1 + cw,
				gz2 - cw,
				C_SLATE_TRIM,
				"Slate",
				{
					tierGroup = "PavilionCourt",
				}
			)
			addAxisBox(
				specs,
				model,
				"NorthPlanterCurbE_" .. tagName,
				gx2 - cw,
				gx2,
				Y_COURT_TOP,
				Y_COURT_TOP + 0.24,
				gz1 + cw,
				gz2 - cw,
				C_SLATE_TRIM,
				"Slate",
				{
					tierGroup = "PavilionCourt",
				}
			)
			addAxisBox(
				specs,
				model,
				"NorthPlanterTurf_" .. tagName,
				gx1 + cw,
				gx2 - cw,
				Y_COURT_TOP,
				Y_COURT_TOP + 0.16,
				gz1 + cw,
				gz2 - cw,
				C_PLANTER_TURF,
				"Grass",
				{
					tierGroup = "PavilionCourt",
				}
			)
		end
	end

	-- 2. Stepped Circular Podium Sanctuary centered at (cx, cz)
	addVerticalCylinder(specs, model, "PodiumOuterStep", cx, 3.45, 3.52, cz, 16.0, C_STEP_GRANITE, "Concrete", {
		tierGroup = "PavilionBase",
	})
	addVerticalCylinder(specs, model, "PodiumSlateBand", cx, 3.52, 3.57, cz, 14.3, C_SLATE_TRIM, "Slate", {
		tierGroup = "PavilionBase",
	})
	addVerticalCylinder(
		specs,
		model,
		"PodiumTerrazzoFloor",
		cx,
		3.57,
		3.62,
		cz,
		13.0,
		C_TERRAZZO_FLOOR,
		"SmoothPlastic",
		{
			tierGroup = "PavilionBase",
		}
	)
	addVerticalCylinder(
		specs,
		model,
		"FloorLotusMedallionRim",
		cx,
		3.62,
		3.65,
		cz,
		3.7,
		C_MEDALLION_ROSE,
		"SmoothPlastic",
		{
			canCollide = false,
			tierGroup = "PavilionBase",
		}
	)
	addVerticalCylinder(
		specs,
		model,
		"FloorLotusMedallionCore",
		cx,
		3.65,
		3.67,
		cz,
		2.6,
		C_MEDALLION_IVORY,
		"SmoothPlastic",
		{
			canCollide = false,
			tierGroup = "PavilionBase",
		}
	)

	-- 3. Waiting Seats Inside the Circular Pavilion (12 real anchored Seats in 4 diagonal quadrants)
	-- Leaving cardinal N, E, S, W walkways (>= 7 studs wide) completely clear!
	local R_SEAT = 8.20
	local R_BACK = 7.22
	local QUAD_CENTERS = { 45, 135, 225, 315 }
	local SEAT_OFFSETS = { -16.5, 0, 16.5 }

	for qIdx, qDeg in ipairs(QUAD_CENTERS) do
		local qRad = math.rad(qDeg)
		local qU = makeVec(math.cos(qRad), 0, math.sin(qRad))
		local qT = makeVec(-math.sin(qRad), 0, math.cos(qRad))

		-- Quadrant Curved/Straight Heavy Mounting Rail + End Armrests + Support Legs
		local benchSpan = 6.8
		local railPos = makeVec(cx + (R_BACK + 0.45) * qU[1], 4.28, cz + (R_BACK + 0.45) * qU[3])
		addOrientedPart(
			specs,
			model,
			string.format("BenchRail_Q%d", qIdx),
			"Part",
			railPos,
			{ benchSpan, 0.24, 0.85 },
			qT,
			{ 0, 1, 0 },
			makeVec(-qU[1], 0, -qU[3]),
			C_STEEL_BEAM,
			"Metal",
			{ tierGroup = "Seating" }
		)
		for _, legOff in ipairs({ -2.7, 0, 2.7 }) do
			local legPos = makeVec(
				cx + (R_BACK + 0.45) * qU[1] + legOff * qT[1],
				3.92,
				cz + (R_BACK + 0.45) * qU[3] + legOff * qT[3]
			)
			addOrientedPart(
				specs,
				model,
				string.format("BenchLeg_Q%d_%d", qIdx, math.floor(math.abs(legOff) * 10)),
				"Part",
				legPos,
				{ 0.36, 0.60, 0.72 },
				qT,
				{ 0, 1, 0 },
				makeVec(-qU[1], 0, -qU[3]),
				C_SLATE_TRIM,
				"Metal",
				{ tierGroup = "Seating" }
			)
		end

		for _, endOff in ipairs({ -3.35, 3.35 }) do
			local armPos = makeVec(
				cx + (R_SEAT - 0.1) * qU[1] + endOff * qT[1],
				5.35,
				cz + (R_SEAT - 0.1) * qU[3] + endOff * qT[3]
			)
			addOrientedPart(
				specs,
				model,
				string.format("BenchArm_Q%d_%s", qIdx, if endOff < 0 then "L" else "R"),
				"Part",
				armPos,
				{ 0.22, 0.68, 1.75 },
				qT,
				{ 0, 1, 0 },
				makeVec(-qU[1], 0, -qU[3]),
				C_STEEL_BEAM,
				"Metal",
				{ tierGroup = "Seating" }
			)
		end

		for sIdx, offDeg in ipairs(SEAT_OFFSETS) do
			local sRad = math.rad(qDeg + offDeg)
			local u = makeVec(math.cos(sRad), 0, math.sin(sRad))
			local t = makeVec(-math.sin(sRad), 0, math.cos(sRad))
			local back = makeVec(-u[1], 0, -u[3]) -- LookVector (+u) faces outward toward passing buses!

			local seatPos = makeVec(cx + R_SEAT * u[1], 4.82, cz + R_SEAT * u[3])
			addOrientedPart(
				specs,
				model,
				string.format("WaitingSeat_Q%d_%d", qIdx, sIdx),
				"Seat",
				seatPos,
				{ 2.05, 0.42, 1.95 },
				t,
				{ 0, 1, 0 },
				back,
				C_BENCH_CUSHION,
				"SmoothPlastic",
				{ disabled = false, tierGroup = "Seating" }
			)

			-- Teak slatted backrest angled slightly back (-10 deg) behind each waiting seat
			local tilt = math.rad(-10.0)
			local bUp = makeVec(u[1] * math.sin(-tilt), math.cos(tilt), u[3] * math.sin(-tilt))
			local bBack = makeVec(-u[1] * math.cos(tilt), math.sin(-tilt), -u[3] * math.cos(tilt))
			local brPos = makeVec(cx + R_BACK * u[1], 5.68, cz + R_BACK * u[3])
			addOrientedPart(
				specs,
				model,
				string.format("SeatBackrest_Q%d_%d", qIdx, sIdx),
				"Part",
				brPos,
				{ 2.02, 1.48, 0.24 },
				t,
				bUp,
				bBack,
				C_BENCH_TEAK,
				"WoodPlanks",
				{ tierGroup = "Seating" }
			)
		end
	end

	-- 4. 8 Composite Architectural Columns on R=13.2 (22.5 deg offsets keep N, E, S, W portals clear)
	local R_COL = 13.2
	for cIdx = 0, 7 do
		local deg = 22.5 + cIdx * 45.0
		local th = math.rad(deg)
		local u = makeVec(math.cos(th), 0, math.sin(th))
		local t = makeVec(-math.sin(th), 0, math.cos(th))
		local colX, colZ = cx + R_COL * u[1], cz + R_COL * u[3]

		addVerticalCylinder(
			specs,
			model,
			string.format("ColPlinth_%d", cIdx + 1),
			colX,
			3.62,
			4.38,
			colZ,
			0.82,
			C_SLATE_TRIM,
			"Slate",
			{
				tierGroup = "CanopyStructure",
			}
		)
		addVerticalCylinder(
			specs,
			model,
			string.format("ColShaft_%d", cIdx + 1),
			colX,
			4.38,
			11.45,
			colZ,
			0.44,
			C_COL_STEEL,
			"Metal",
			{
				tierGroup = "CanopyStructure",
			}
		)
		addVerticalCylinder(
			specs,
			model,
			string.format("ColCapital_%d", cIdx + 1),
			colX,
			11.45,
			11.88,
			colZ,
			0.68,
			C_CHAMPAGNE_METAL,
			"Metal",
			{
				tierGroup = "CanopyStructure",
			}
		)

		-- Cantilevered structural roof outrigger strut under the circular canopy ring (R = 9.5 .. 16.9)
		local armTilt = math.rad(-3.5)
		local armL = makeVec(u[1] * math.cos(armTilt), math.sin(armTilt), u[3] * math.cos(armTilt))
		local armN = makeVec(-u[1] * math.sin(armTilt), math.cos(armTilt), -u[3] * math.sin(armTilt))
		local armR = 13.2
		addOrientedPart(
			specs,
			model,
			string.format("CanopyStrut_%d", cIdx + 1),
			"Part",
			makeVec(cx + armR * u[1], 11.98, cz + armR * u[3]),
			{ 0.36, 0.42, 7.4 },
			t,
			armN,
			makeVec(-armL[1], -armL[2], -armL[3]),
			C_STEEL_BEAM,
			"Metal",
			{ canCollide = false, tierGroup = "CanopyStructure" }
		)
	end

	-- 5. Continuous 24-Sector Circular Canopy Ring (R_inner = 9.5 .. R_outer = 17.5, Y = 11.8..12.8)
	local N_SECTORS = 24
	local sectorStep = (2 * math.pi) / N_SECTORS
	local canopyPitch = math.rad(-4.0)
	for i = 0, N_SECTORS - 1 do
		local th = i * sectorStep
		local u = makeVec(math.cos(th), 0, math.sin(th))
		local t = makeVec(-math.sin(th), 0, math.cos(th))
		local backU = makeVec(-u[1], 0, -u[3])

		-- Structural ring beam chord tying the 8 columns cleanly at R=13.2
		local chordLen = 2 * 13.2 * math.tan(sectorStep * 0.5) + 0.14
		addOrientedPart(
			specs,
			model,
			string.format("RingBeam_%02d", i + 1),
			"Part",
			makeVec(cx + 13.05 * u[1], 11.80, cz + 13.05 * u[3]),
			{ chordLen, 0.44, 0.52 },
			t,
			{ 0, 1, 0 },
			backU,
			C_STEEL_BEAM,
			"Metal",
			{ canCollide = false, tierGroup = "CanopyRoof" }
		)

		-- Circular canopy roof ring plate (R = 9.4 .. 17.3, slight saucer pitch outward)
		local rRoofMid = 13.35
		local roofSegW = 2 * 17.25 * math.tan(sectorStep * 0.5) + 0.16
		local rL = makeVec(u[1] * math.cos(canopyPitch), math.sin(canopyPitch), u[3] * math.cos(canopyPitch))
		local rN = makeVec(-u[1] * math.sin(canopyPitch), math.cos(canopyPitch), -u[3] * math.sin(canopyPitch))
		addOrientedPart(
			specs,
			model,
			string.format("CanopyRoofSeg_%02d", i + 1),
			"Part",
			makeVec(cx + rRoofMid * u[1], 12.40, cz + rRoofMid * u[3]),
			{ roofSegW, 0.34, 7.9 },
			t,
			rN,
			makeVec(-rL[1], -rL[2], -rL[3]),
			C_CANOPY_SILVER,
			"Metal",
			{ canCollide = false, tierGroup = "CanopyRoof" }
		)

		-- Clean white soffit ring beneath roof
		local sofW = 2 * 16.55 * math.tan(sectorStep * 0.5) + 0.12
		addOrientedPart(
			specs,
			model,
			string.format("CanopySoffitSeg_%02d", i + 1),
			"Part",
			makeVec(cx + 13.25 * u[1], 12.14, cz + 13.25 * u[3]),
			{ sofW, 0.16, 7.1 },
			t,
			rN,
			makeVec(-rL[1], -rL[2], -rL[3]),
			C_SOFFIT_WHITE,
			"SmoothPlastic",
			{ canCollide = false, tierGroup = "CanopyRoof" }
		)

		-- Outer Champagne-Rose Circular Fascia Rim at R=17.4
		local rimW = 2 * 17.46 * math.tan(sectorStep * 0.5) + 0.14
		addOrientedPart(
			specs,
			model,
			string.format("CanopyFascia_%02d", i + 1),
			"Part",
			makeVec(cx + 17.32 * u[1], 12.10, cz + 17.32 * u[3]),
			{ rimW, 0.52, 0.38 },
			t,
			{ 0, 1, 0 },
			backU,
			C_FASCIA_ROSE,
			"Metal",
			{ canCollide = false, tierGroup = "CanopyRoof" }
		)
	end

	-- Central Frosted Glass Oculus Skylight Disc over waiting floor
	addVerticalCylinder(specs, model, "CanopyOculusGlass", cx, 12.22, 12.56, cz, 9.5, C_OCULUS_GLASS, "Glass", {
		canCollide = false,
		transparency = 0.25,
		tierGroup = "CanopyRoof",
	})

	-- 6. Lotus Dome Collar Drum & Glowing Fluted Heart
	addVerticalCylinder(specs, model, "LotusCollarSteelRing", cx, 12.50, 12.92, cz, 9.65, C_STEEL_BEAM, "Metal", {
		canCollide = false,
		tierGroup = "LotusDome",
	})
	addVerticalCylinder(specs, model, "LotusCollarGlowDrum", cx, 12.92, 13.56, cz, 9.10, C_LOTUS_CORE_GLOW, "Glass", {
		canCollide = false,
		transparency = 0.20,
		tierGroup = "LotusDome",
	})
	addOrientedPart(
		specs,
		model,
		"LotusInnerVaultCore",
		"Part",
		{ cx, 16.10, cz },
		{ 10.6, 8.6, 10.6 },
		{ 1, 0, 0 },
		{ 0, 1, 0 },
		{ 0, 0, 1 },
		C_LOTUS_CORE_GLOW,
		"Glass",
		{ partShape = "Ball", canCollide = false, transparency = 0.26, tierGroup = "LotusDome" }
	)

	-- 7. 3-Tier Sculpted Blooming Lotus Dome Petals (zero floating balls; all anchored to dome tiers)
	-- Tier 1: 12 Wide Outer Blooming Calyx Petals flaring out above the circular canopy
	for k = 0, 11 do
		local th = math.rad(k * 30.0)
		addSculptedLotusPetal(
			specs,
			model,
			string.format("LotusTier1_Petal%02d", k + 1),
			cx,
			cz,
			th,
			9.15,
			12.75,
			15.0,
			3.75,
			33.0,
			3.25,
			5.35,
			0.34,
			C_LOTUS_CALYX_PINK,
			C_LOTUS_VEIN_GOLD
		)
	end

	-- Tier 2: 12 Vaulted Dome Lotus Petals staggered +15 deg curving inward into the dome arch
	for k = 0, 11 do
		local th = math.rad(15.0 + k * 30.0)
		addSculptedLotusPetal(
			specs,
			model,
			string.format("LotusTier2_Petal%02d", k + 1),
			cx,
			cz,
			th,
			8.35,
			13.48,
			46.0,
			4.25,
			68.0,
			3.65,
			4.65,
			0.34,
			C_LOTUS_DOME_PEARL,
			C_LOTUS_VEIN_GOLD
		)
	end

	-- Tier 3: 8 Upright Inner Blooming Crown Petals framing the glowing lotus bud heart
	for k = 0, 7 do
		local th = math.rad(k * 45.0)
		addSculptedLotusPetal(
			specs,
			model,
			string.format("LotusTier3_Petal%02d", k + 1),
			cx,
			cz,
			th,
			5.10,
			17.35,
			64.0,
			2.75,
			79.0,
			2.45,
			3.35,
			0.30,
			C_LOTUS_CROWN_ROSE,
			C_CHAMPAGNE_METAL
		)
	end

	-- Golden Lotus Stamen Crown Collar & Pointed Bud Finial (peaks at Y = 23.0 matching WaveRoof skyline)
	addVerticalCylinder(specs, model, "LotusCrownCollar", cx, 20.45, 20.95, cz, 2.25, C_GOLD_STAMEN, "Metal", {
		canCollide = false,
		tierGroup = "LotusDome",
	})
	addOrientedPart(
		specs,
		model,
		"LotusCrownBudBase",
		"Part",
		{ cx, 21.35, cz },
		{ 2.55, 2.25, 2.55 },
		{ 1, 0, 0 },
		{ 0, 1, 0 },
		{ 0, 0, 1 },
		C_LOTUS_CORE_GLOW,
		"Neon",
		{ partShape = "Ball", canCollide = false, transparency = 0.15, tierGroup = "LotusDome" }
	)
	addVerticalCylinder(specs, model, "LotusFinialSpire", cx, 22.15, 23.10, cz, 0.24, C_GOLD_STAMEN, "Metal", {
		canCollide = false,
		tierGroup = "LotusDome",
	})
	addOrientedPart(
		specs,
		model,
		"LotusFinialTip",
		"Part",
		{ cx, 23.22, cz },
		{ 0.72, 0.92, 0.72 },
		{ 1, 0, 0 },
		{ 0, 1, 0 },
		{ 0, 0, 1 },
		C_GOLD_STAMEN,
		"Metal",
		{ partShape = "Ball", canCollide = false, tierGroup = "LotusDome" }
	)
end

-- Builds the connecting sidewalks, curb ramps, and crosswalks linking both pavilions
-- seamlessly into MetropolisBusStation, Stop_05, Metro_Boulevard_4L, Connectors, Highway_Segment_017/014,
-- and Cum_Cong_Vien_Cay_Xanh_Dong.
local function buildSidewalkNetwork(specs: { PartSpec })
	-- === A. WEST PAVILION SIDEWALK & ROAD INTEGRATION (X = 5..169.2, Z = 226.3..366.8) ===

	-- 1. South Boulevard Promenade along Plot 1 (X = 5..45, Z = 349..366.8)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Plot1_SouthPromenade",
		5.0,
		45.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		349.0,
		366.8,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)

	-- 2. Sidewalk along West curb of WestConnector (X = 45..51, Z = 276.5..366.8) with flush openings at 2 CurbCuts
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_WestConn_W_North",
		45.0,
		51.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		276.5,
		322.0,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_WestConn_W_BehindMidRamp",
		45.0,
		47.5,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		322.0,
		330.0,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_WestConn_W_Mid",
		45.0,
		51.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		330.0,
		358.0,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_WestConn_W_BehindSouthRamp",
		45.0,
		47.5,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		358.0,
		366.0,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_WestConn_W_SouthTip",
		45.0,
		51.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		366.0,
		366.8,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)

	-- CurbCuts & Zebra Crosswalks crossing WestConnector (X = 51..79) at Mid (Z=322..330) & South (Z=358..366)
	addCurbCut(specs, "Ramp_WestConn_Mid_W", 47.5, 51.0, 322.0, 330.0, "E")
	addZebraCrosswalk(specs, "CW_WestConn_Mid", 51.0, 79.0, 322.0, 330.0, "NS", 7)
	addCurbCut(specs, "Ramp_WestConn_Mid_E", 79.0, 82.5, 322.0, 330.0, "W")

	addCurbCut(specs, "Ramp_WestConn_South_W", 47.5, 51.0, 358.0, 366.0, "E")
	addZebraCrosswalk(specs, "CW_WestConn_South", 51.0, 79.0, 358.0, 366.0, "NS", 7)
	addCurbCut(specs, "Ramp_WestConn_South_E", 79.0, 82.5, 358.0, 366.0, "W")

	-- 3. Sidewalk along East curb of WestConnector & South edge of Layover Yard joining Metro4L_SW_N_West_Ramp (X=95)
	-- Preserves Layover Yard bus driveway entrance cleanly at Z = 290..306.5
	addCurbCut(specs, "Ramp_WestConn_E_LayoverEntry", 79.0, 83.0, 306.5, 310.0, "N")
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_WestConn_E_North",
		79.0,
		83.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		310.0,
		322.0,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_WestConn_E_BehindMidRamp",
		82.5,
		83.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		322.0,
		330.0,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_WestConn_E_Mid",
		79.0,
		83.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		330.0,
		358.0,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_WestConn_E_BehindSouthRamp",
		82.5,
		83.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		358.0,
		366.8,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	-- Connects East of WestConnector South ramp seamlessly into Metro4L_SW_N_West_Ramp (X=95) & East along Plot 2
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Layover_SouthBand",
		83.0,
		95.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		360.8,
		366.8,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	-- Promenade linking Layover South side behind Metro4L West_Mid (Z=349.5..360.8) straight to StationAccessRoad
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Layover_InnerPromenade",
		83.0,
		169.2,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		349.5,
		360.8,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)

	-- 4. Plot 1 North Forecourt Link to Highway_Segment_017 Footway & Cross-Highway Zebra (strictly clearing Junction_035 X>=36.7)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Plot1_NorthApron",
		20.0,
		45.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		276.5,
		290.0,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Plot1_NorthStem",
		16.5,
		31.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		270.4,
		276.5,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	-- Crosswalk across Highway_Segment_017 (X = 16.5..24.5, Z = 231.3..265.3), positioned cleanly between Centre yellow dashes
	-- Ramps rest directly on Highway_Segment_017_Surface (TopY = 3.00) so omitBase prevents solid road overlap
	addCurbCut(specs, "Ramp_Hwy17_West_S", 16.5, 24.5, 261.8, 265.3, "N", Y_FOOTWAY14_TOP, true)
	addZebraCrosswalk(specs, "CW_Hwy17_West", 16.5, 24.5, 235.6, 261.0, "EW", 8)
	addCurbCut(specs, "Ramp_Hwy17_West_N", 16.5, 24.5, 231.3, 234.8, "S", Y_FOOTWAY14_TOP, true)

	-- === B. EAST PAVILION SIDEWALK & ROAD INTEGRATION (X = 410.0..495.0, Z = 224.8..366.8) ===

	-- 1. Direct East Concourse Walkway & Crosswalk over EastConnector (X = 410..455, Z = 325.5..333.5)
	-- Connects Main Bus Concourse open East end (X=410, Z=325..345) straight into LotusPavilion474 West portal!
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Concourse_EastLink",
		410.0,
		417.5,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		325.5,
		333.5,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addCurbCut(specs, "Ramp_EastConn_Mid_W", 417.5, 421.0, 325.5, 333.5, "E")
	addZebraCrosswalk(specs, "CW_EastConn_Mid", 421.0, 449.0, 325.5, 333.5, "NS", 7)
	addCurbCut(specs, "Ramp_EastConn_Mid_E", 449.0, 452.5, 325.5, 333.5, "W")

	-- 2. Sidewalk along East curb of EastConnector (X = 449..455, Z = 270.4..357.9)
	-- Keeps Z >= 358 clear where Metro4L_SW_N_SE_RampE sits at X=452.2..455.7, Z=358..366
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_EastConn_E_North",
		449.0,
		455.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		270.4,
		325.5,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_EastConn_E_BehindMidRamp",
		452.5,
		455.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		325.5,
		333.5,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_EastConn_E_South",
		449.0,
		455.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		333.5,
		357.9,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)

	-- 3. South Boulevard Promenade along Plot 4 connecting flush to Metro4L_SW_N_SE_RampE (X >= 455.8, Z < 367)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Plot4_SouthCornerJoin",
		455.0,
		455.8,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		349.0,
		357.9,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Plot4_SouthPromenade",
		455.8,
		495.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		349.0,
		366.8,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)

	-- 4. Plot 4 North Plaza Walk & Closing the Footway Gap along Highway_Segment_014 + Link to Cum_Cong_Vien_Cay_Xanh_Dong
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Plot4_NorthWalk",
		468.0,
		484.0,
		Y_GROUND_BASE,
		Y_COURT_TOP,
		270.4,
		290.0,
		C_SIDEWALK,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)

	-- South Footway extension of Highway_Segment_014 (closes X = 449.0..486.1 gap, splits around CW Ramp)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Hwy14_FootwayS_W",
		449.0,
		476.0,
		Y_GROUND_BASE,
		Y_FOOTWAY14_TOP,
		265.4,
		270.4,
		C_SIDEWALK_FOOTWAY,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addCurbCut(specs, "Ramp_Hwy14_East_S", 476.0, 484.0, 265.4, 270.4, "N", Y_FOOTWAY14_TOP)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Hwy14_FootwayS_E",
		484.0,
		486.1,
		Y_GROUND_BASE,
		Y_FOOTWAY14_TOP,
		265.4,
		270.4,
		C_SIDEWALK_FOOTWAY,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)

	-- Zebra Crosswalk across Highway_Segment_014 (X = 476..484, Z = 233..263.6), strictly between yellow Centre dashes
	addZebraCrosswalk(specs, "CW_Hwy14_East", 476.0, 484.0, 233.0, 263.6, "EW", 10)

	-- North Footway extension of Highway_Segment_014 & seamless walkways into Highway_Segment_081 + Cum_Cong_Vien_Cay_Xanh_Dong
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Hwy14_FootwayN_W",
		449.0,
		476.0,
		Y_GROUND_BASE,
		Y_FOOTWAY14_TOP,
		226.3,
		231.3,
		C_SIDEWALK_FOOTWAY,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addCurbCut(specs, "Ramp_Hwy14_East_N", 476.0, 484.0, 226.3, 231.3, "S", Y_FOOTWAY14_TOP)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Hwy14_FootwayN_E",
		484.0,
		486.1,
		Y_GROUND_BASE,
		Y_FOOTWAY14_TOP,
		226.3,
		231.3,
		C_SIDEWALK_FOOTWAY,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_Hwy81_FootwayLink",
		452.05,
		457.03,
		Y_GROUND_BASE,
		Y_FOOTWAY14_TOP,
		204.73,
		226.3,
		C_SIDEWALK_FOOTWAY,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_EastPark_SouthThreshold",
		475.0,
		486.4,
		Y_GROUND_BASE,
		Y_FOOTWAY14_TOP,
		218.9,
		226.3,
		C_SIDEWALK_FOOTWAY,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_EastPark_ParkEntryWest",
		475.0,
		491.95,
		3.105,
		3.22,
		212.0,
		218.85,
		C_SIDEWALK_FOOTWAY,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
	addAxisBox(
		specs,
		"SidewalkNetwork",
		"SW_EastPark_ParkEntryEast",
		486.5,
		491.95,
		3.105,
		3.22,
		218.85,
		221.32,
		C_SIDEWALK_FOOTWAY,
		"Concrete",
		{
			tierGroup = "Sidewalk",
		}
	)
end

function BusStationPavilionBuilder.buildAll(): { PartSpec }
	local specs: { PartSpec } = {}
	buildOnePavilion(specs, BusStationPavilionBuilder.PAVILION_CONFIGS.west)
	buildOnePavilion(specs, BusStationPavilionBuilder.PAVILION_CONFIGS.east)
	buildSidewalkNetwork(specs)
	return specs
end

-- Audits internal consistency: verifies every Seat count, collidable overlap between Sidewalk pieces,
-- and bounds clearance relative to adjacent roadways.
function BusStationPavilionBuilder.audit(
	specs: { PartSpec }
): { ok: boolean, seats: number, overlaps: { string }, summary: string }
	local seats = 0
	local overlaps: { string } = {}
	local walkways: { PartSpec } = {}

	for _, sp in ipairs(specs) do
		if sp.instanceClass == "Seat" then
			seats += 1
		end
		if sp.tierGroup == "Sidewalk" or sp.tierGroup == "PavilionCourt" then
			table.insert(walkways, sp)
		end
	end

	-- Verify walkable SidewalkNetwork + PavilionCourt slabs do not overlap each other (prevent Z-fighting)
	for i = 1, #walkways - 1 do
		local a = walkways[i]
		for j = i + 1, #walkways do
			local b = walkways[j]
			-- Ignore Ramp _Base vs Ramp _Ramp intentionally sharing footprint
			local sameRamp = a.name:match("^(.+)_Base$")
				and b.name:match("^(.+)_Ramp$")
				and a.name:gsub("_Base$", "") == b.name:gsub("_Ramp$", "")
			if not sameRamp then
				local eps = 0.04
				local ox = math.min(a.aabb.maxX, b.aabb.maxX) - math.max(a.aabb.minX, b.aabb.minX)
				local oy = math.min(a.aabb.maxY, b.aabb.maxY) - math.max(a.aabb.minY, b.aabb.minY)
				local oz = math.min(a.aabb.maxZ, b.aabb.maxZ) - math.max(a.aabb.minZ, b.aabb.minZ)
				if ox > eps and oy > eps and oz > eps then
					table.insert(
						overlaps,
						string.format("%s <-> %s (ox=%.2f oy=%.2f oz=%.2f)", a.name, b.name, ox, oy, oz)
					)
				end
			end
		end
	end

	-- Verify raised sidewalks do not enter Connector or Boulevard or Junction_035 driving corridors
	for _, w in ipairs(walkways) do
		if not w.name:find("_Base$") and not w.name:find("_Ramp$") then
			local b = w.aabb
			-- WestConnector driving lanes [51..79, 276.5..395]
			if
				math.min(b.maxX, 79.0) - math.max(b.minX, 51.0) > 0.05
				and math.min(b.maxZ, 395.0) - math.max(b.minZ, 276.5) > 0.05
			then
				table.insert(overlaps, "ROAD_INTRUSION_WEST_CONN: " .. w.name)
			end
			-- EastConnector driving lanes [421..449, 248.3..395]
			if
				math.min(b.maxX, 449.0) - math.max(b.minX, 421.0) > 0.05
				and math.min(b.maxZ, 395.0) - math.max(b.minZ, 248.3) > 0.05
			then
				table.insert(overlaps, "ROAD_INTRUSION_EAST_CONN: " .. w.name)
			end
			-- Highway_Segment_017 & 014 lanes [231.3..265.3]
			if math.min(b.maxZ, 265.3) - math.max(b.minZ, 231.3) > 0.05 then
				table.insert(overlaps, "ROAD_INTRUSION_HWY14_17: " .. w.name)
			end
			-- Metro_Boulevard_4L & Metro_SE_Taper_N [Z >= 367.0]
			if b.maxZ > 366.95 then
				table.insert(overlaps, "ROAD_INTRUSION_BOULEVARD: " .. w.name)
			end
		end
	end

	local ok = (#overlaps == 0) and (seats == 24)
	return {
		ok = ok,
		seats = seats,
		overlaps = overlaps,
		summary = string.format(
			"BusStationPavilions: %d parts | %d working Seats | %d walkway/road overlaps",
			#specs,
			seats,
			#overlaps
		),
	}
end

return BusStationPavilionBuilder
