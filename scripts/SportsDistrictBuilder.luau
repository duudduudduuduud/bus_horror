--!strict
-- Procedural architectural & functional builder for Phân khu Đô Thị Thể Thao.
-- Design theme: Contemporary Modern Architecture fused with Nguyễn Dynasty Citadel Heritage
-- (Kinh Thành Huế battered brick-stone plinths, Ngọ Môn-inspired arched portals, bronze & lacquer
-- accents, upturned jade-slate eaves paired with sleek steel & panoramic glass curtain walls).
--
-- Exact Studio Coordinate Master Plan (Island TopY = 2.50, Road TopY = 3.00):
--   * Zone 1 (Khu_Do_Thi_The_Thao_Bac): X=[-174..+17], Z=[-578..-490]
--       4 distinct side-by-side training courts (Tennis, Badminton, Volleyball, Basketball)
--       + Citadel stone-brick plinth, perimeter walkways, and Cầu Thành Nguyễn canal footbridge
--         spanning Z=[-490.5..-461.0] over the water canal at Z=[-488.68..-462.68].
--   * Zone 2A (Arena_NhaThiDau in Khu_Do_Thi_The_Thao_Nam): X=[-173..-67], Z=[-461..-380]
--       Bowed curved arcades, open front (South) + rear (North) triple-arch portals,
--       multi-sport indoor hardwood court + 4-tier seating, and curved faceted Turtle-Shell
--       ("Mai Rùa") canopy with vertebral ridge scutes, costal plates, and skylights.
--   * Zone 2B (Parking_NhaDeXe in Khu_Do_Thi_The_Thao_Nam): X=[-57..+17], Z=[-461..-380] (+ driveway [-57..-44]x[-380..-373.8])
--       Twin modern-Nguyễn winged canopies housing 5 Ô tô, 4 Xe điện + 2 EV chargers,
--       10 Xe máy, and 10 Xe đạp in steel racks.
--   * Zone 3A (Gym_2Tang in Khu_Do_Thi_The_Thao_Nam): X=[-173..-85], Z=[-332..-276]
--       2-story transparent-glazed Citadel-modern gym with interior staircase:
--       Floor 1 (Reception + Treadmills, Squat/Bench Racks, Cable Towers, Dumbbell Rack),
--       Floor 2 (Massage & Spa Room + Mirrored Aerobics Studio).
--   * Zone 3B (Dưới Nhà để xe in Khu_Do_Thi_The_Thao_Nam): X=[-36..+17], Z=[-380..-275]
--       Restrooms_NhaVeSinh (1-story full-facility Men/Women toilets, stalls, sinks, mirrors, urinals),
--       Kiosk_DoAnNhanh (panoramic display glass revealing fast food trays/burgers/drinks from outside),
--       Walkway_LoiDi (airy stone-paved shaded corridors linking Parking -> Restrooms -> Kiosk -> Crosswalks),
--       Landscaping_CayCoHoaLa (ornamental trees, hedges & tropical flowers lining East path under Parking).
--   * 4 Grounded Zebra Crosswalks + CurbCuts in Roads.Highway_Main.Secondary_Access.

local SportsDistrictBuilder = {}

export type Pt2D = { number }

export type PartSpec = {
	name: string,
	folder: string,
	shapeKind: "Box" | "Wedge",
	partShape: ("Block" | "Ball" | "Cylinder")?,
	pos: { number },
	size: { number },
	cframeMatrix: { number },
	colorRGB: { number },
	material: string,
	canCollide: boolean,
	transparency: number?,
	tags: { string }?,
	attributes: { [string]: any }?,
	surfaceSign: {
		face: "Front" | "Top" | "Back",
		text: string,
		bgRGB: { number },
		textRGB: { number },
		canvasSize: { number },
	}?,
	tierGroup: string,
	yRange: { number },
	zRange: { number },
	polyXY: { Pt2D },
	polyXZ: { Pt2D },
}

export type CrosswalkSpec = {
	name: string,
	segmentName: string,
	axis: "EW" | "NS",
	cx: number,
	cz: number,
	spanLength: number,
	barCount: number,
	rampA: {
		pos: { number },
		size: { number },
		ryDeg: number,
		tactilePos: { number },
		tactileSize: { number },
	},
	rampB: {
		pos: { number },
		size: { number },
		ryDeg: number,
		tactilePos: { number },
		tactileSize: { number },
	},
}

SportsDistrictBuilder.ZONE_BOUNDS = {
	Zone1_Bac = { minX = -174.0, maxX = 17.0, minZ = -578.0, maxZ = -490.0 },
	Zone2_ArenaParking = { minX = -173.0, maxX = 17.0, minZ = -461.0, maxZ = -380.0 },
	Zone3A_Gym = { minX = -173.0, maxX = -89.5, minZ = -329.0, maxZ = -279.0 },
	Zone3B_ServiceGarden = { minX = -32.5, maxX = 17.0, minZ = -380.0, maxZ = -275.0 },
}

-- Shared Palette: Modern + Nguyễn Dynasty Citadel
local C_CITADEL_BRICK = { 164, 80, 62 }
local C_BASALT = { 84, 88, 94 }
local C_PLINTH_STONE = { 216, 210, 194 }
local C_WALKWAY = { 226, 220, 206 }
local C_WALKWAY_EDGE = { 172, 164, 148 }
local C_IVORY = { 236, 230, 214 }
local C_TIMBER_WARM = { 156, 108, 66 }
local C_MAPLE_FLOOR = { 206, 162, 108 }
local C_VERMILION = { 156, 48, 42 }
local C_BRONZE = { 184, 146, 74 }
local C_JADE_TILE = { 62, 104, 90 }
local C_JADE_LIGHT = { 84, 130, 110 }
local C_JADE_DARK = { 46, 80, 70 }
local C_STEEL_DARK = { 48, 54, 64 }
local C_CHROME = { 198, 206, 216 }
local C_GLASS_CLEAR = { 176, 218, 238 }
local C_GLASS_ARENA = { 140, 192, 216 }
local C_ASPHALT = { 68, 72, 80 }
local C_WHITE = { 244, 246, 248 }
local C_YELLOW_LINE = { 228, 184, 72 }
local C_EV_GREEN = { 56, 168, 112 }

local function eulerMatrixYXZ(
	cx: number,
	cy: number,
	cz: number,
	rxDeg: number,
	ryDeg: number,
	rzDeg: number
): { number }
	local rx, ry, rz = math.rad(rxDeg), math.rad(ryDeg), math.rad(rzDeg)
	local cxr, sxr = math.cos(rx), math.sin(rx)
	local cyr, syr = math.cos(ry), math.sin(ry)
	local czr, szr = math.cos(rz), math.sin(rz)
	-- Roblox CFrame.Angles(rx, ry, rz) builds CFrame.fromEulerAnglesYXZ(rx, ry, rz): Ry * Rx * Rz
	local r00 = cyr * czr + syr * sxr * szr
	local r01 = -cyr * szr + syr * sxr * czr
	local r02 = syr * cxr
	local r10 = cxr * szr
	local r11 = cxr * czr
	local r12 = -sxr
	local r20 = -syr * czr + cyr * sxr * szr
	local r21 = syr * szr + cyr * sxr * czr
	local r22 = cyr * cxr
	return { cx, cy, cz, r00, r01, r02, r10, r11, r12, r20, r21, r22 }
end

local function convexHull2D(pts: { Pt2D }): { Pt2D }
	if #pts <= 3 then
		return pts
	end
	table.sort(pts, function(a, b)
		if a[1] == b[1] then
			return a[2] < b[2]
		end
		return a[1] < b[1]
	end)
	local function cross(o: Pt2D, a: Pt2D, b: Pt2D): number
		return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1])
	end
	local lower: { Pt2D } = {}
	for _, p in ipairs(pts) do
		while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], p) <= 0 do
			table.remove(lower)
		end
		table.insert(lower, p)
	end
	local upper: { Pt2D } = {}
	for i = #pts, 1, -1 do
		local p = pts[i]
		while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], p) <= 0 do
			table.remove(upper)
		end
		table.insert(upper, p)
	end
	table.remove(lower)
	table.remove(upper)
	for _, p in ipairs(upper) do
		table.insert(lower, p)
	end
	return lower
end

local function computeProjections(cf: { number }, size: { number })
	local hx, hy, hz = size[1] * 0.5, size[2] * 0.5, size[3] * 0.5
	local cx, cy, cz = cf[1], cf[2], cf[3]
	local ptsXY: { Pt2D } = {}
	local ptsXZ: { Pt2D } = {}
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for _, sx in ipairs({ -hx, hx }) do
		for _, sy in ipairs({ -hy, hy }) do
			for _, sz in ipairs({ -hz, hz }) do
				local wx = cx + cf[4] * sx + cf[5] * sy + cf[6] * sz
				local wy = cy + cf[7] * sx + cf[8] * sy + cf[9] * sz
				local wz = cz + cf[10] * sx + cf[11] * sy + cf[12] * sz
				minY = math.min(minY, wy)
				maxY = math.max(maxY, wy)
				minZ = math.min(minZ, wz)
				maxZ = math.max(maxZ, wz)
				table.insert(ptsXY, { wx, wy })
				table.insert(ptsXZ, { wx, wz })
			end
		end
	end
	return { minY, maxY }, { minZ, maxZ }, convexHull2D(ptsXY), convexHull2D(ptsXZ)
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
		partShape: ("Block" | "Ball" | "Cylinder")?,
		cylAxis: ("X" | "Y" | "Z")?,
		canCollide: boolean?,
		transparency: number?,
		tierGroup: string?,
		surfaceSign: any?,
	}?
)
	local o = opts or {}
	local sx, sy, sz = math.max(0.05, x2 - x1), math.max(0.05, y2 - y1), math.max(0.05, z2 - z1)
	local cx, cy, cz = (x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5
	local cf: { number }
	local outSize: { number } = { sx, sy, sz }
	if o.partShape == "Cylinder" then
		local axis = o.cylAxis or "Y"
		if axis == "Y" then
			cf = { cx, cy, cz, 0, -1, 0, 1, 0, 0, 0, 0, 1 }
			outSize = { sy, sx, sz }
		elseif axis == "Z" then
			cf = { cx, cy, cz, 0, 0, 1, 0, 1, 0, -1, 0, 0 }
			outSize = { sz, sy, sx }
		else
			cf = { cx, cy, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
			outSize = { sx, sy, sz }
		end
	else
		cf = { cx, cy, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
	end
	local tg = o.tierGroup or "DistrictMass"
	table.insert(specs, {
		name = name,
		folder = folder,
		shapeKind = "Box",
		partShape = o.partShape,
		pos = { cx, cy, cz },
		size = outSize,
		cframeMatrix = cf,
		colorRGB = colorRGB,
		material = material,
		canCollide = if o.canCollide ~= nil then o.canCollide else true,
		transparency = o.transparency or 0,
		tags = { "BH_District", "BH_SportsDistrict" },
		surfaceSign = o.surfaceSign,
		tierGroup = tg,
		yRange = { y1, y2 },
		zRange = { z1, z2 },
		polyXY = { { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 } },
		polyXZ = { { x1, z1 }, { x2, z1 }, { x2, z2 }, { x1, z2 } },
	})
end

local function makeOrientedPart(
	specs: { PartSpec },
	folder: string,
	name: string,
	shapeKind: "Box" | "Wedge",
	cx: number,
	cy: number,
	cz: number,
	sx: number,
	sy: number,
	sz: number,
	rxDeg: number,
	ryDeg: number,
	rzDeg: number,
	colorRGB: { number },
	material: string,
	opts: {
		canCollide: boolean?,
		transparency: number?,
		tierGroup: string?,
		partShape: ("Block" | "Ball" | "Cylinder")?,
	}?
)
	local o = opts or {}
	local cf = eulerMatrixYXZ(cx, cy, cz, rxDeg, ryDeg, rzDeg)
	local size = { sx, sy, sz }
	local yr, zr, pxy, pxz = computeProjections(cf, size)
	table.insert(specs, {
		name = name,
		folder = folder,
		shapeKind = shapeKind,
		partShape = o.partShape,
		pos = { cx, cy, cz },
		size = size,
		cframeMatrix = cf,
		colorRGB = colorRGB,
		material = material,
		canCollide = if o.canCollide ~= nil then o.canCollide else true,
		transparency = o.transparency or 0,
		tags = { "BH_District", "BH_SportsDistrict" },
		tierGroup = o.tierGroup or "DistrictMass",
		yRange = yr,
		zRange = zr,
		polyXY = pxy,
		polyXZ = pxz,
	})
end

-- Battered Nguyễn Citadel brick-stone retaining skirt along exterior perimeter
local function addCitadelWall(
	specs: { PartSpec },
	folder: string,
	prefix: string,
	x1: number,
	x2: number,
	z1: number,
	z2: number,
	yBase: number,
	yTop: number,
	wallThick: number,
	flareRun: number,
	opts: {
		skipN: boolean?,
		skipS: boolean?,
		skipW: boolean?,
		skipE: boolean?,
		gateCenterX: number?,
		gateHalfW: number?,
	}?
)
	local o = opts or {}
	local cx = (x1 + x2) * 0.5
	local cz = (z1 + z2) * 0.5
	local gx = o.gateCenterX or cx
	local gh = o.gateHalfW or 0

	local function buildSegmentedH(tag: string, zWall: number, zSlopeCenter: number, ryDeg: number)
		if gh > 0 then
			local lMax = gx - gh
			local rMin = gx + gh
			if lMax - x1 > 1.5 then
				makeBox(
					specs,
					folder,
					prefix .. "_" .. tag .. "WallL",
					x1,
					lMax,
					yBase,
					yTop,
					zWall - wallThick * 0.5,
					zWall + wallThick * 0.5,
					C_CITADEL_BRICK,
					"Brick"
				)
				makeOrientedPart(
					specs,
					folder,
					prefix .. "_" .. tag .. "BatterL",
					"Wedge",
					(x1 + lMax) * 0.5,
					(yBase + yTop) * 0.5,
					zSlopeCenter,
					lMax - x1,
					yTop - yBase,
					flareRun,
					0,
					ryDeg,
					0,
					C_BASALT,
					"Concrete"
				)
			end
			if x2 - rMin > 1.5 then
				makeBox(
					specs,
					folder,
					prefix .. "_" .. tag .. "WallR",
					rMin,
					x2,
					yBase,
					yTop,
					zWall - wallThick * 0.5,
					zWall + wallThick * 0.5,
					C_CITADEL_BRICK,
					"Brick"
				)
				makeOrientedPart(
					specs,
					folder,
					prefix .. "_" .. tag .. "BatterR",
					"Wedge",
					(rMin + x2) * 0.5,
					(yBase + yTop) * 0.5,
					zSlopeCenter,
					x2 - rMin,
					yTop - yBase,
					flareRun,
					0,
					ryDeg,
					0,
					C_BASALT,
					"Concrete"
				)
			end
		else
			makeBox(
				specs,
				folder,
				prefix .. "_" .. tag .. "Wall",
				x1,
				x2,
				yBase,
				yTop,
				zWall - wallThick * 0.5,
				zWall + wallThick * 0.5,
				C_CITADEL_BRICK,
				"Brick"
			)
			makeOrientedPart(
				specs,
				folder,
				prefix .. "_" .. tag .. "Batter",
				"Wedge",
				cx,
				(yBase + yTop) * 0.5,
				zSlopeCenter,
				x2 - x1,
				yTop - yBase,
				flareRun,
				0,
				ryDeg,
				0,
				C_BASALT,
				"Concrete"
			)
		end
	end

	if not o.skipN then
		buildSegmentedH("N", z1 + wallThick * 0.5 + flareRun, z1 + flareRun * 0.5, 0)
	end
	if not o.skipS then
		buildSegmentedH("S", z2 - wallThick * 0.5 - flareRun, z2 - flareRun * 0.5, 180)
	end
	if not o.skipW then
		makeBox(
			specs,
			folder,
			prefix .. "_WWall",
			x1 + flareRun,
			x1 + flareRun + wallThick,
			yBase,
			yTop,
			z1 + flareRun,
			z2 - flareRun,
			C_CITADEL_BRICK,
			"Brick"
		)
		makeOrientedPart(
			specs,
			folder,
			prefix .. "_WBatter",
			"Wedge",
			x1 + flareRun * 0.5,
			(yBase + yTop) * 0.5,
			cz,
			z2 - z1 - flareRun * 2,
			yTop - yBase,
			flareRun,
			0,
			90,
			0,
			C_BASALT,
			"Concrete"
		)
	end
	if not o.skipE then
		makeBox(
			specs,
			folder,
			prefix .. "_EWall",
			x2 - flareRun - wallThick,
			x2 - flareRun,
			yBase,
			yTop,
			z1 + flareRun,
			z2 - flareRun,
			C_CITADEL_BRICK,
			"Brick"
		)
		makeOrientedPart(
			specs,
			folder,
			prefix .. "_EBatter",
			"Wedge",
			x2 - flareRun * 0.5,
			(yBase + yTop) * 0.5,
			cz,
			z2 - z1 - flareRun * 2,
			yTop - yBase,
			flareRun,
			0,
			-90,
			0,
			C_BASALT,
			"Concrete"
		)
	end
end

-- Nguyễn Citadel + Modern Upturned Eave Roof Assembly
local function addNguyenModernRoof(
	specs: { PartSpec },
	folder: string,
	prefix: string,
	x1: number,
	x2: number,
	z1: number,
	z2: number,
	yDeck: number,
	roofHeight: number
)
	local cx, cz = (x1 + x2) * 0.5, (z1 + z2) * 0.5
	local sx, sz = x2 - x1, z2 - z1
	local eaveY = yDeck + 0.45
	-- Sleek modern steel cornice band
	makeBox(specs, folder, prefix .. "_CorniceBand", x1, x2, yDeck, eaveY, z1, z2, C_STEEL_DARK, "Metal")
	-- Upturned perimeter wing eaves (W/E/N/S angled jade-slate wings)
	local over = 1.6
	local eaveRise = 1.05
	local tilt = 16
	makeOrientedPart(
		specs,
		folder,
		prefix .. "_EaveN",
		"Box",
		cx,
		yDeck + 0.55,
		z1 - over * 0.35,
		sx + over * 2,
		0.35,
		over + 0.9,
		tilt,
		0,
		0,
		C_JADE_TILE,
		"Slate"
	)
	makeOrientedPart(
		specs,
		folder,
		prefix .. "_EaveS",
		"Box",
		cx,
		yDeck + 0.55,
		z2 + over * 0.35,
		sx + over * 2,
		0.35,
		over + 0.9,
		-tilt,
		0,
		0,
		C_JADE_TILE,
		"Slate"
	)
	makeOrientedPart(
		specs,
		folder,
		prefix .. "_EaveW",
		"Box",
		x1 - over * 0.35,
		yDeck + 0.55,
		cz,
		over + 0.9,
		0.35,
		sz + over * 0.6,
		0,
		0,
		-tilt,
		C_JADE_TILE,
		"Slate"
	)
	makeOrientedPart(
		specs,
		folder,
		prefix .. "_EaveE",
		"Box",
		x2 + over * 0.35,
		yDeck + 0.55,
		cz,
		over + 0.9,
		0.35,
		sz + over * 0.6,
		0,
		0,
		tilt,
		C_JADE_TILE,
		"Slate"
	)
	-- Stepped pitched upper crown
	local midPad = 1.8
	makeBox(
		specs,
		folder,
		prefix .. "_UpperTierPlinth",
		x1 + midPad,
		x2 - midPad,
		eaveY,
		eaveY + eaveRise,
		z1 + midPad,
		z2 - midPad,
		C_IVORY,
		"SmoothPlastic"
	)
	local slopeY = eaveY + eaveRise
	local topDeckY = slopeY + roofHeight
	makeBox(
		specs,
		folder,
		prefix .. "_SlopeDeckBase",
		x1 + midPad * 1.4,
		x2 - midPad * 1.4,
		slopeY,
		slopeY + roofHeight * 0.55,
		z1 + midPad * 1.4,
		z2 - midPad * 1.4,
		C_JADE_DARK,
		"Slate"
	)
	makeBox(
		specs,
		folder,
		prefix .. "_RidgeCap",
		x1 + midPad * 2.2,
		x2 - midPad * 2.2,
		slopeY + roofHeight * 0.55,
		topDeckY,
		z1 + midPad * 2.2,
		z2 - midPad * 2.2,
		C_JADE_TILE,
		"Slate"
	)
	makeBox(
		specs,
		folder,
		prefix .. "_BronzeFinialTrim",
		cx - sx * 0.28,
		cx + sx * 0.28,
		topDeckY,
		topDeckY + 0.35,
		cz - 0.6,
		cz + 0.6,
		C_BRONZE,
		"Metal"
	)
end

-- Helper: Tree + Shrub + Flowering foliage group
local function addOrnamentalTree(
	specs: { PartSpec },
	folder: string,
	name: string,
	x: number,
	z: number,
	yGround: number,
	scale: number,
	seed: number
)
	local hTrunk = 4.6 * scale
	local rTrunk = 0.42 * scale
	makeBox(
		specs,
		folder,
		name .. "_PlanterCurb",
		x - 1.7 * scale,
		x + 1.7 * scale,
		yGround,
		yGround + 0.45,
		z - 1.7 * scale,
		z + 1.7 * scale,
		C_CITADEL_BRICK,
		"Brick"
	)
	makeBox(
		specs,
		folder,
		name .. "_Trunk",
		x - rTrunk,
		x + rTrunk,
		yGround + 0.45,
		yGround + 0.45 + hTrunk,
		z - rTrunk,
		z + rTrunk,
		C_TIMBER_WARM,
		"Wood",
		{ partShape = "Cylinder", cylAxis = "Y" }
	)
	local greenA = if seed % 2 == 0 then { 58, 134, 68 } else { 72, 148, 76 }
	local greenB = if seed % 2 == 0 then { 84, 158, 86 } else { 52, 122, 62 }
	local r1 = 2.45 * scale
	local cy1 = yGround + 0.45 + hTrunk + 1.2 * scale
	makeBox(
		specs,
		folder,
		name .. "_CanopyLow",
		x - r1,
		x + r1,
		cy1 - r1 * 0.72,
		cy1 + r1 * 0.72,
		z - r1,
		z + r1,
		greenA,
		"Grass",
		{ partShape = "Ball" }
	)
	local r2 = 1.75 * scale
	local cy2 = cy1 + 1.65 * scale
	makeBox(
		specs,
		folder,
		name .. "_CanopyHigh",
		x - r2,
		x + r2,
		cy2 - r2 * 0.72,
		cy2 + r2 * 0.72,
		z - r2,
		z + r2,
		greenB,
		"Grass",
		{ partShape = "Ball" }
	)
end

local function addFlowerBushCluster(
	specs: { PartSpec },
	folder: string,
	name: string,
	cx: number,
	cz: number,
	yGround: number,
	lenZ: number,
	idx: number
)
	local bw = 2.4
	makeBox(
		specs,
		folder,
		name .. "_Edging",
		cx - bw * 0.5 - 0.25,
		cx + bw * 0.5 + 0.25,
		yGround,
		yGround + 0.42,
		cz - lenZ * 0.5,
		cz + lenZ * 0.5,
		C_CITADEL_BRICK,
		"Brick"
	)
	makeBox(
		specs,
		folder,
		name .. "_MulchSoil",
		cx - bw * 0.5,
		cx + bw * 0.5,
		yGround + 0.42,
		yGround + 0.60,
		cz - lenZ * 0.5 + 0.25,
		cz + lenZ * 0.5 - 0.25,
		{ 76, 58, 44 },
		"Ground"
	)
	local hedgeCols = { { 68, 146, 70 }, { 88, 162, 80 }, { 54, 128, 62 } }
	local flowerCols = { { 226, 72, 88 }, { 244, 198, 56 }, { 232, 118, 168 }, { 246, 240, 224 } }
	local stepCount = math.max(2, math.floor(lenZ / 3.2))
	for i = 1, stepCount do
		local zOff = -lenZ * 0.5 + 1.6 + (i - 1) * ((lenZ - 3.2) / math.max(1, stepCount - 1))
		local fz = cz + zOff
		local gCol = hedgeCols[((i + idx) % #hedgeCols) + 1]
		local fCol = flowerCols[((i + idx) % #flowerCols) + 1]
		makeBox(
			specs,
			folder,
			string.format("%s_Leaf_%02d", name, i),
			cx - 0.95,
			cx + 0.95,
			yGround + 0.60,
			yGround + 1.55,
			fz - 1.05,
			fz + 1.05,
			gCol,
			"Grass",
			{ partShape = "Ball" }
		)
		makeBox(
			specs,
			folder,
			string.format("%s_BloomA_%02d", name, i),
			cx - 0.45,
			cx - 0.05,
			yGround + 1.40,
			yGround + 1.75,
			fz - 0.50,
			fz - 0.10,
			fCol,
			"SmoothPlastic",
			{ partShape = "Ball", canCollide = false }
		)
		makeBox(
			specs,
			folder,
			string.format("%s_BloomB_%02d", name, i),
			cx + 0.15,
			cx + 0.55,
			yGround + 1.35,
			yGround + 1.70,
			fz + 0.10,
			fz + 0.50,
			flowerCols[((i + idx + 1) % #flowerCols) + 1],
			"SmoothPlastic",
			{ partShape = "Ball", canCollide = false }
		)
	end
end

-- =========================================================================
-- ZONE 1: Cụm Bắc — 4 Sân Tập (Tennis, Cầu lông, Bóng chuyền, Bóng rổ) + Cầu qua kênh
-- Bounds: X=[-174..17], Z=[-578..-490], Canal Bridge Z=[-490.5..-461.0]
-- =========================================================================
local function buildZone1Courts(specs: { PartSpec })
	local folder = "Districts/Khu_Do_Thi_The_Thao_Bac"
	local yPlinth = 3.05
	local yCourt = 3.20

	-- 1. Full stone terrace base plinth inside [-174..17] x [-578..-490]
	makeBox(
		specs,
		folder,
		"Bac_CitadelBasePlinth",
		-174.0,
		17.0,
		2.50,
		yPlinth,
		-578.0,
		-490.0,
		C_PLINTH_STONE,
		"Concrete"
	)

	-- Walkways ("Lối đi thoáng mát") along North, South waterfront promenade & 3 court alleys
	makeBox(specs, folder, "Bac_SouthPromenade", -173.5, 16.5, yPlinth, 3.16, -499.0, -491.5, C_WALKWAY, "Concrete")
	makeBox(specs, folder, "Bac_NorthAccessStrip", -173.5, 16.5, yPlinth, 3.16, -576.0, -571.2, C_WALKWAY, "Concrete")
	makeBox(specs, folder, "Bac_WestAccessStrip", -173.5, -170.5, yPlinth, 3.16, -571.2, -499.0, C_WALKWAY, "Concrete")
	makeBox(specs, folder, "Bac_EastAccessStrip", 13.5, 16.5, yPlinth, 3.16, -571.2, -499.0, C_WALKWAY, "Concrete")
	for idx, alleyX in ipairs({ -126.5, -79.5, -31.5 }) do
		makeBox(
			specs,
			folder,
			"Bac_CourtAlley_" .. idx,
			alleyX - 2.2,
			alleyX + 2.2,
			yPlinth,
			3.16,
			-571.2,
			-499.0,
			C_WALKWAY,
			"Concrete"
		)
		-- Subtle modern-Nguyễn shade trellis arches at South & North alley mouths
		for _, az in ipairs({ -573.5, -495.5 }) do
			makeBox(
				specs,
				folder,
				string.format("Bac_AlleyPostW_%d_%d", idx, az),
				alleyX - 2.1,
				alleyX - 1.6,
				3.16,
				10.6,
				az - 0.3,
				az + 0.3,
				C_STEEL_DARK,
				"Metal"
			)
			makeBox(
				specs,
				folder,
				string.format("Bac_AlleyPostE_%d_%d", idx, az),
				alleyX + 1.6,
				alleyX + 2.1,
				3.16,
				10.6,
				az - 0.3,
				az + 0.3,
				C_STEEL_DARK,
				"Metal"
			)
			makeBox(
				specs,
				folder,
				string.format("Bac_AlleyCanopy_%d_%d", idx, az),
				alleyX - 2.7,
				alleyX + 2.7,
				10.6,
				11.2,
				az - 1.6,
				az + 1.6,
				C_JADE_TILE,
				"Slate"
			)
			makeBox(
				specs,
				folder,
				string.format("Bac_AlleyBronze_%d_%d", idx, az),
				alleyX - 2.9,
				alleyX + 2.9,
				11.2,
				11.45,
				az - 0.5,
				az + 0.5,
				C_BRONZE,
				"Metal"
			)
		end
	end

	-- Low Citadel perimeter curbs & 4 corner Nguyễn stone-brick bastions + NW/South gates
	addCitadelWall(
		specs,
		folder,
		"Bac_NorthCurb",
		-171.0,
		14.0,
		-578.0,
		-576.2,
		yPlinth,
		3.85,
		0.8,
		0.45,
		{ skipS = true, skipW = true, skipE = true, gateCenterX = -75.0, gateHalfW = 7.0 }
	)
	addCitadelWall(
		specs,
		folder,
		"Bac_SouthCanalWall",
		-171.0,
		14.0,
		-491.8,
		-490.0,
		yPlinth,
		3.95,
		0.8,
		0.45,
		{ skipN = true, skipW = true, skipE = true, gateCenterX = -75.0, gateHalfW = 7.5 }
	)
	for cornerIdx, c in ipairs({ { -173.8, -577.8 }, { 14.2, -577.8 }, { -173.8, -492.4 }, { 14.2, -492.4 } }) do
		makeBox(
			specs,
			folder,
			"Bac_Bastion_" .. cornerIdx,
			c[1],
			c[1] + 2.6,
			yPlinth,
			6.1,
			c[2],
			c[2] + 2.6,
			C_CITADEL_BRICK,
			"Brick"
		)
		makeBox(
			specs,
			folder,
			"Bac_BastionCap_" .. cornerIdx,
			c[1] - 0.25,
			c[1] + 2.85,
			6.1,
			6.7,
			c[2] - 0.25,
			c[2] + 2.85,
			C_JADE_TILE,
			"Slate"
		)
	end
	-- NW Gate (X=-174, Z=[-568..-559] facing Crosswalk 1 to Stadium)
	makeBox(
		specs,
		folder,
		"Bac_NWGatePillarN",
		-173.8,
		-171.8,
		yPlinth,
		10.2,
		-569.6,
		-568.0,
		C_VERMILION,
		"SmoothPlastic"
	)
	makeBox(
		specs,
		folder,
		"Bac_NWGatePillarS",
		-173.8,
		-171.8,
		yPlinth,
		10.2,
		-559.4,
		-557.8,
		C_VERMILION,
		"SmoothPlastic"
	)
	makeBox(specs, folder, "Bac_NWGateLintel", -174.2, -171.4, 10.2, 11.6, -570.6, -556.8, C_JADE_TILE, "Slate")
	makeBox(specs, folder, "Bac_NWGateTrim", -174.4, -171.2, 11.6, 11.95, -570.8, -556.6, C_BRONZE, "Metal")

	-- Helper for crisp white court markings
	local function addCourtRectLines(
		cFolder: string,
		prefix: string,
		x1: number,
		x2: number,
		z1: number,
		z2: number,
		yLine: number,
		t: number
	)
		makeBox(
			specs,
			cFolder,
			prefix .. "_N",
			x1,
			x2,
			yCourt,
			yLine,
			z1,
			z1 + t,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		makeBox(
			specs,
			cFolder,
			prefix .. "_S",
			x1,
			x2,
			yCourt,
			yLine,
			z2 - t,
			z2,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		makeBox(
			specs,
			cFolder,
			prefix .. "_W",
			x1,
			x1 + t,
			yCourt,
			yLine,
			z1,
			z2,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		makeBox(
			specs,
			cFolder,
			prefix .. "_E",
			x2 - t,
			x2,
			yCourt,
			yLine,
			z1,
			z2,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
	end

	-- 2A. SÂN 1: TENNIS (X=[-170..-129], Z=[-570..-502])
	do
		local cF = folder
		makeBox(
			specs,
			cF,
			"Tennis_Apron",
			-170.0,
			-129.0,
			yPlinth,
			yCourt,
			-570.0,
			-502.0,
			{ 58, 122, 86 },
			"SmoothPlastic"
		)
		makeBox(
			specs,
			cF,
			"Tennis_InnerCourt",
			-164.0,
			-135.0,
			yCourt,
			yCourt + 0.04,
			-562.0,
			-510.0,
			{ 44, 108, 152 },
			"SmoothPlastic"
		)
		addCourtRectLines(cF, "Tennis_Bound", -164.0, -135.0, -562.0, -510.0, yCourt + 0.08, 0.25)
		makeBox(
			specs,
			cF,
			"Tennis_SinglesW",
			-160.5,
			-160.25,
			yCourt + 0.04,
			yCourt + 0.08,
			-562.0,
			-510.0,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		makeBox(
			specs,
			cF,
			"Tennis_SinglesE",
			-138.75,
			-138.5,
			yCourt + 0.04,
			yCourt + 0.08,
			-562.0,
			-510.0,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		makeBox(
			specs,
			cF,
			"Tennis_SrvN",
			-160.5,
			-138.5,
			yCourt + 0.04,
			yCourt + 0.08,
			-549.0,
			-548.75,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		makeBox(
			specs,
			cF,
			"Tennis_SrvS",
			-160.5,
			-138.5,
			yCourt + 0.04,
			yCourt + 0.08,
			-523.25,
			-523.0,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		makeBox(
			specs,
			cF,
			"Tennis_SrvMid",
			-149.62,
			-149.38,
			yCourt + 0.04,
			yCourt + 0.08,
			-549.0,
			-523.0,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		-- Tennis Net
		makeBox(
			specs,
			cF,
			"Tennis_PostW",
			-165.4,
			-164.8,
			yCourt,
			6.75,
			-536.3,
			-535.7,
			C_STEEL_DARK,
			"Metal",
			{ partShape = "Cylinder", cylAxis = "Y" }
		)
		makeBox(
			specs,
			cF,
			"Tennis_PostE",
			-134.2,
			-133.6,
			yCourt,
			6.75,
			-536.3,
			-535.7,
			C_STEEL_DARK,
			"Metal",
			{ partShape = "Cylinder", cylAxis = "Y" }
		)
		makeBox(
			specs,
			cF,
			"Tennis_NetMesh",
			-164.8,
			-134.2,
			3.60,
			6.45,
			-536.12,
			-535.88,
			{ 216, 224, 232 },
			"Fabric",
			{ transparency = 0.35 }
		)
		makeBox(specs, cF, "Tennis_NetBand", -164.8, -134.2, 6.45, 6.70, -536.16, -535.84, C_WHITE, "SmoothPlastic")
		-- Players' Benches
		for bi, bz in ipairs({ -552.0, -520.0 }) do
			makeBox(
				specs,
				cF,
				"Tennis_Bench_" .. bi,
				-169.2,
				-167.2,
				yCourt,
				4.75,
				bz - 3.5,
				bz + 3.5,
				C_TIMBER_WARM,
				"Wood"
			)
		end
	end

	-- 2B. SÂN 2: CẦU LÔNG / BADMINTON (X=[-124..-83], Z=[-570..-502]) — 2 Parallel Courts
	do
		local cF = folder
		makeBox(
			specs,
			cF,
			"Badminton_Apron",
			-124.0,
			-83.0,
			yPlinth,
			yCourt,
			-570.0,
			-502.0,
			{ 168, 92, 68 },
			"SmoothPlastic"
		)
		for ci, cxMid in ipairs({ -113.5, -93.5 }) do
			local cw = 8.4
			makeBox(
				specs,
				cF,
				"Badminton_Mat_" .. ci,
				cxMid - cw,
				cxMid + cw,
				yCourt,
				yCourt + 0.04,
				-562.0,
				-510.0,
				{ 42, 134, 132 },
				"SmoothPlastic"
			)
			addCourtRectLines(cF, "Badminton_Bound_" .. ci, cxMid - cw, cxMid + cw, -562.0, -510.0, yCourt + 0.08, 0.22)
			makeBox(
				specs,
				cF,
				"Badminton_ShortN_" .. ci,
				cxMid - cw,
				cxMid + cw,
				yCourt + 0.04,
				yCourt + 0.08,
				-543.5,
				-543.3,
				C_WHITE,
				"SmoothPlastic",
				{ canCollide = false }
			)
			makeBox(
				specs,
				cF,
				"Badminton_ShortS_" .. ci,
				cxMid - cw,
				cxMid + cw,
				yCourt + 0.04,
				yCourt + 0.08,
				-528.7,
				-528.5,
				C_WHITE,
				"SmoothPlastic",
				{ canCollide = false }
			)
			makeBox(
				specs,
				cF,
				"Badminton_CenterN_" .. ci,
				cxMid - 0.11,
				cxMid + 0.11,
				yCourt + 0.04,
				yCourt + 0.08,
				-562.0,
				-543.5,
				C_WHITE,
				"SmoothPlastic",
				{ canCollide = false }
			)
			makeBox(
				specs,
				cF,
				"Badminton_CenterS_" .. ci,
				cxMid - 0.11,
				cxMid + 0.11,
				yCourt + 0.04,
				yCourt + 0.08,
				-528.5,
				-510.0,
				C_WHITE,
				"SmoothPlastic",
				{ canCollide = false }
			)
			-- High Badminton Net (Post height = 5.2 studs above court)
			makeBox(
				specs,
				cF,
				"Badminton_PostW_" .. ci,
				cxMid - cw - 0.4,
				cxMid - cw,
				yCourt,
				8.35,
				-536.2,
				-535.8,
				C_STEEL_DARK,
				"Metal",
				{ partShape = "Cylinder", cylAxis = "Y" }
			)
			makeBox(
				specs,
				cF,
				"Badminton_PostE_" .. ci,
				cxMid + cw,
				cxMid + cw + 0.4,
				yCourt,
				8.35,
				-536.2,
				-535.8,
				C_STEEL_DARK,
				"Metal",
				{ partShape = "Cylinder", cylAxis = "Y" }
			)
			makeBox(
				specs,
				cF,
				"Badminton_NetMesh_" .. ci,
				cxMid - cw,
				cxMid + cw,
				5.85,
				8.15,
				-536.08,
				-535.92,
				C_WHITE,
				"Fabric",
				{ transparency = 0.45 }
			)
			makeBox(
				specs,
				cF,
				"Badminton_NetBand_" .. ci,
				cxMid - cw,
				cxMid + cw,
				8.15,
				8.35,
				-536.12,
				-535.88,
				C_WHITE,
				"SmoothPlastic"
			)
		end
	end

	-- 2C. SÂN 3: BÓNG CHUYỀN / VOLLEYBALL (X=[-76..-35], Z=[-570..-502])
	do
		local cF = folder
		makeBox(
			specs,
			cF,
			"Volleyball_Apron",
			-76.0,
			-35.0,
			yPlinth,
			yCourt,
			-570.0,
			-502.0,
			{ 222, 212, 190 },
			"SmoothPlastic"
		)
		makeBox(
			specs,
			cF,
			"Volleyball_CourtMat",
			-70.0,
			-41.0,
			yCourt,
			yCourt + 0.04,
			-562.0,
			-510.0,
			{ 198, 106, 58 },
			"SmoothPlastic"
		)
		addCourtRectLines(cF, "Volleyball_Bound", -70.0, -41.0, -562.0, -510.0, yCourt + 0.08, 0.25)
		makeBox(
			specs,
			cF,
			"Volleyball_AttackN",
			-70.0,
			-41.0,
			yCourt + 0.04,
			yCourt + 0.08,
			-545.5,
			-545.25,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		makeBox(
			specs,
			cF,
			"Volleyball_AttackS",
			-70.0,
			-41.0,
			yCourt + 0.04,
			yCourt + 0.08,
			-526.75,
			-526.5,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		-- High Volleyball Net & Referee Stand
		makeBox(
			specs,
			cF,
			"Volleyball_PostW",
			-71.4,
			-70.7,
			yCourt,
			11.2,
			-536.35,
			-535.65,
			C_STEEL_DARK,
			"Metal",
			{ partShape = "Cylinder", cylAxis = "Y" }
		)
		makeBox(
			specs,
			cF,
			"Volleyball_PostE",
			-40.3,
			-39.6,
			yCourt,
			11.2,
			-536.35,
			-535.65,
			C_STEEL_DARK,
			"Metal",
			{ partShape = "Cylinder", cylAxis = "Y" }
		)
		makeBox(
			specs,
			cF,
			"Volleyball_NetMesh",
			-70.7,
			-40.3,
			7.7,
			10.6,
			-536.12,
			-535.88,
			{ 216, 224, 232 },
			"Fabric",
			{ transparency = 0.35 }
		)
		makeBox(
			specs,
			cF,
			"Volleyball_NetTopBand",
			-70.7,
			-40.3,
			10.6,
			10.9,
			-536.16,
			-535.84,
			C_WHITE,
			"SmoothPlastic"
		)
		makeBox(specs, cF, "Volleyball_RefStand", -39.2, -37.2, yCourt, 7.6, -537.5, -534.5, C_STEEL_DARK, "Metal")
	end

	-- 2D. SÂN 4: BÓNG RỔ / BASKETBALL (X=[-28..+13], Z=[-570..-502]) — 100% INSIDE PARCEL
	do
		local cF = folder
		makeBox(
			specs,
			cF,
			"Basketball_Apron",
			-28.0,
			13.0,
			yPlinth,
			yCourt,
			-570.0,
			-502.0,
			{ 126, 152, 174 },
			"SmoothPlastic"
		)
		makeBox(
			specs,
			cF,
			"Basketball_Deck",
			-24.5,
			9.5,
			yCourt,
			yCourt + 0.04,
			-564.0,
			-508.0,
			{ 50, 112, 166 },
			"SmoothPlastic"
		)
		addCourtRectLines(cF, "Basketball_Bound", -24.5, 9.5, -564.0, -508.0, yCourt + 0.08, 0.28)
		makeBox(
			specs,
			cF,
			"Basketball_MidLine",
			-24.5,
			9.5,
			yCourt + 0.04,
			yCourt + 0.08,
			-536.14,
			-535.86,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		-- Jump circle & key areas
		makeBox(
			specs,
			cF,
			"Basketball_CenterCircle",
			-11.5,
			-3.5,
			yCourt + 0.04,
			yCourt + 0.07,
			-540.0,
			-532.0,
			{ 184, 88, 56 },
			"SmoothPlastic",
			{ partShape = "Cylinder", cylAxis = "Y", canCollide = false }
		)
		for _, kDir in ipairs({ { "N", -564.0, -549.5, -564.5, -561.0 }, { "S", -522.5, -508.0, -507.5, -511.0 } }) do
			local tag = kDir[1] :: string
			local zA, zB, zBase, zRim = kDir[2] :: number, kDir[3] :: number, kDir[4] :: number, kDir[5] :: number
			makeBox(
				specs,
				cF,
				"Basketball_Key_" .. tag,
				-13.0,
				-2.0,
				yCourt + 0.04,
				yCourt + 0.06,
				zA,
				zB,
				{ 184, 88, 56 },
				"SmoothPlastic",
				{ canCollide = false }
			)
			addCourtRectLines(cF, "Basketball_KeyL_" .. tag, -13.0, -2.0, zA, zB, yCourt + 0.08, 0.22)
			-- Stanchion Pole cleanly inside court apron (never hits road or canal)
			makeBox(
				specs,
				cF,
				"Basketball_Pole_" .. tag,
				-8.1,
				-6.9,
				yCourt,
				13.4,
				zBase - 0.6,
				zBase + 0.6,
				C_STEEL_DARK,
				"Metal"
			)
			local zArmMid = (zBase + zRim) * 0.5
			makeBox(
				specs,
				cF,
				"Basketball_Arm_" .. tag,
				-7.9,
				-7.1,
				12.6,
				13.4,
				math.min(zBase, zRim),
				math.max(zBase, zRim),
				C_STEEL_DARK,
				"Metal"
			)
			local zBoard = if tag == "N" then zRim + 0.35 else zRim - 0.35
			makeBox(
				specs,
				cF,
				"Basketball_Backboard_" .. tag,
				-11.2,
				-3.8,
				11.4,
				15.6,
				zBoard - 0.16,
				zBoard + 0.16,
				C_GLASS_CLEAR,
				"Glass",
				{ transparency = 0.45 }
			)
			local zHoop = if tag == "N" then zBoard + 1.4 else zBoard - 1.4
			makeBox(
				specs,
				cF,
				"Basketball_Rim_" .. tag,
				-8.7,
				-6.3,
				11.6,
				12.0,
				zHoop - 1.2,
				zHoop + 1.2,
				{ 226, 98, 42 },
				"Metal",
				{ partShape = "Cylinder", cylAxis = "Y" }
			)
			makeBox(
				specs,
				cF,
				"Basketball_Net_" .. tag,
				-8.4,
				-6.6,
				10.1,
				11.6,
				zHoop - 0.9,
				zHoop + 0.9,
				C_WHITE,
				"Fabric",
				{ partShape = "Cylinder", cylAxis = "Y", transparency = 0.35, canCollide = false }
			)
			local _ = zArmMid
		end
	end

	-- CanalBridge threshold slab (flush between Promenade and Bridge Deck)
	makeBox(specs, folder, "Bac_BridgeThreshold", -81.0, -69.0, yPlinth, 3.22, -491.5, -490.0, C_WALKWAY, "Concrete")
	-- 3. CẦU BỘ HÀNH THÀNH NGUYỄN QUA KÊNH (X=[-83..-67], Z=[-490.0..-461.0], spans canal -488.68..-462.68)
	do
		local bF = folder
		makeBox(specs, bF, "CanalBridge_Deck", -81.0, -69.0, 2.70, 3.25, -490.0, -461.0, C_WALKWAY, "Concrete")
		for _, zp in ipairs({ -484.0, -475.5, -467.0 }) do
			makeBox(
				specs,
				bF,
				"CanalBridge_PierW_" .. tostring(zp),
				-81.2,
				-78.8,
				0.0,
				2.70,
				zp - 1.2,
				zp + 1.2,
				C_BASALT,
				"Concrete"
			)
			makeBox(
				specs,
				bF,
				"CanalBridge_PierE_" .. tostring(zp),
				-71.2,
				-68.8,
				0.0,
				2.70,
				zp - 1.2,
				zp + 1.2,
				C_BASALT,
				"Concrete"
			)
		end
		-- Parapets + railings
		makeBox(specs, bF, "CanalBridge_CurbW", -82.0, -81.0, 2.70, 4.45, -490.0, -461.0, C_CITADEL_BRICK, "Brick")
		makeBox(specs, bF, "CanalBridge_CurbE", -69.0, -68.0, 2.70, 4.45, -490.0, -461.0, C_CITADEL_BRICK, "Brick")
		makeBox(specs, bF, "CanalBridge_RailW", -81.7, -81.3, 5.75, 6.10, -490.0, -461.0, C_BRONZE, "Metal")
		makeBox(specs, bF, "CanalBridge_RailE", -68.7, -68.3, 5.75, 6.10, -490.0, -461.0, C_BRONZE, "Metal")
		for _, pz in ipairs({ -489.5, -482.5, -475.5, -468.5, -461.5 }) do
			makeBox(
				specs,
				bF,
				"CanalBridge_BalW_" .. tostring(pz),
				-81.8,
				-81.2,
				4.45,
				5.75,
				pz - 0.3,
				pz + 0.3,
				C_VERMILION,
				"SmoothPlastic"
			)
			makeBox(
				specs,
				bF,
				"CanalBridge_BalE_" .. tostring(pz),
				-68.8,
				-68.2,
				4.45,
				5.75,
				pz - 0.3,
				pz + 0.3,
				C_VERMILION,
				"SmoothPlastic"
			)
		end
		-- North & South Huế-Modern Portal Arches at bridgeheads
		for bi, bz in ipairs({ -488.8, -462.2 }) do
			makeBox(
				specs,
				bF,
				"CanalBridge_ArchPostW_" .. bi,
				-82.6,
				-80.4,
				4.45,
				10.6,
				bz - 0.9,
				bz + 0.9,
				C_CITADEL_BRICK,
				"Brick"
			)
			makeBox(
				specs,
				bF,
				"CanalBridge_ArchPostE_" .. bi,
				-69.6,
				-67.4,
				4.45,
				10.6,
				bz - 0.9,
				bz + 0.9,
				C_CITADEL_BRICK,
				"Brick"
			)
			makeBox(
				specs,
				bF,
				"CanalBridge_ArchBeam_" .. bi,
				-83.4,
				-66.6,
				10.6,
				11.7,
				bz - 1.3,
				bz + 1.3,
				C_JADE_TILE,
				"Slate"
			)
			makeBox(
				specs,
				bF,
				"CanalBridge_ArchCrest_" .. bi,
				-84.0,
				-66.0,
				11.7,
				12.1,
				bz - 1.5,
				bz + 1.5,
				C_BRONZE,
				"Metal"
			)
		end
	end
end

-- =========================================================================
-- ZONE 2A: Nhà Thi Đấu (Multi-Sport, Curved Arcs, Front & Rear Portals, Turtle-Shell Roof)
-- Bounds: X=[-173..-67], Z=[-461..-380]
-- =========================================================================
local function buildZone2Arena(specs: { PartSpec })
	local folder = "Districts/Khu_Do_Thi_The_Thao_Nam/Arena_NhaThiDau"
	local cx, cz = -120.0, -420.5
	local yBase = 2.50
	local yFloor = 4.60

	-- 1. Nguyễn Citadel plinth & front/rear entry terraces (facing Canal Bridge N & Crosswalk 2 S)
	makeBox(specs, folder, "Arena_MainPlinth", -171.0, -69.0, yBase, yFloor, -456.0, -385.0, C_PLINTH_STONE, "Concrete")
	-- Battered Citadel masonry flanks W/E
	addCitadelWall(
		specs,
		folder,
		"Arena_SideSkirt",
		-172.5,
		-67.5,
		-456.0,
		-385.0,
		yBase,
		yFloor,
		1.0,
		1.35,
		{ skipN = true, skipS = true }
	)

	-- 2 Lối đi vào từ trước (South Z=-380..-386) và sau (North Z=-461..-455)
	for _, endSpec in ipairs({ { "North", -461.0, -455.0, -455.0, 180 }, { "South", -386.0, -380.0, -386.0, 0 } }) do
		local tag = endSpec[1] :: string
		local zOut1, zOut2 = endSpec[2] :: number, endSpec[3] :: number
		local zMid = (zOut1 + zOut2) * 0.5
		local dir = if tag == "North" then 1 else -1
		-- Broad accessible Citadel entrance steps (leaves X=[-132..-108] wide open)
		makeBox(
			specs,
			folder,
			"Arena_" .. tag .. "Apron",
			-136.0,
			-104.0,
			yBase,
			3.30,
			zOut1,
			zOut2,
			C_WALKWAY,
			"Concrete"
		)
		makeBox(
			specs,
			folder,
			"Arena_" .. tag .. "StepMid",
			-134.0,
			-106.0,
			3.30,
			3.95,
			zMid - 2.0 + dir * 0.7,
			zMid + 2.0 + dir * 0.7,
			C_PLINTH_STONE,
			"Concrete"
		)
		-- Ngọ Môn-inspired 3-Bay Arched Portal Gateways
		for pi, px in ipairs({ -134.0, -128.0, -112.0, -106.0 }) do
			local hTop = if pi == 2 or pi == 3 then 13.8 else 12.2
			makeBox(
				specs,
				folder,
				string.format("Arena_%sPortalPillar_%d", tag, pi),
				px - 1.4,
				px + 1.4,
				3.95,
				hTop,
				zMid - 1.5,
				zMid + 1.5,
				C_CITADEL_BRICK,
				"Brick"
			)
			makeBox(
				specs,
				folder,
				string.format("Arena_%sPortalColumn_%d", tag, pi),
				px - 0.8,
				px + 0.8,
				3.95,
				hTop + 0.3,
				zMid - 1.7,
				zMid + 1.7,
				C_VERMILION,
				"SmoothPlastic"
			)
		end
		-- Lintel arch spanning wide central portal & curved bronze crest
		makeBox(
			specs,
			folder,
			"Arena_" .. tag .. "MainLintel",
			-136.5,
			-103.5,
			13.5,
			15.2,
			zMid - 2.0,
			zMid + 2.0,
			C_JADE_TILE,
			"Slate"
		)
		makeBox(
			specs,
			folder,
			"Arena_" .. tag .. "BronzeCrest",
			-137.0,
			-103.0,
			15.2,
			15.65,
			zMid - 2.2,
			zMid + 2.2,
			C_BRONZE,
			"Metal"
		)
		-- Glazed side curtain wings flanking N/S entrances (open view into multi-sport court)
		makeBox(
			specs,
			folder,
			"Arena_" .. tag .. "GlassWallW",
			-159.0,
			-135.4,
			yFloor,
			12.8,
			zMid - 0.3,
			zMid + 0.3,
			C_GLASS_ARENA,
			"Glass",
			{ transparency = 0.65 }
		)
		makeBox(
			specs,
			folder,
			"Arena_" .. tag .. "GlassWallE",
			-104.6,
			-81.0,
			yFloor,
			12.8,
			zMid - 0.3,
			zMid + 0.3,
			C_GLASS_ARENA,
			"Glass",
			{ transparency = 0.65 }
		)
		makeBox(
			specs,
			folder,
			"Arena_" .. tag .. "DadoW",
			-159.0,
			-135.4,
			yFloor,
			6.2,
			zMid - 0.6,
			zMid + 0.6,
			C_CITADEL_BRICK,
			"Brick"
		)
		makeBox(
			specs,
			folder,
			"Arena_" .. tag .. "DadoE",
			-104.6,
			-81.0,
			yFloor,
			6.2,
			zMid - 0.6,
			zMid + 0.6,
			C_CITADEL_BRICK,
			"Brick"
		)
	end

	-- 2. Hình vòng cung: Curved Faceted Bow Walls (West & East arcades within [-170..-70], Z=-455..-386)
	local arcSegs = 6
	local zStart, zEnd = -454.5, -386.5
	local dz = (zEnd - zStart) / arcSegs
	for i = 1, arcSegs do
		local za = zStart + (i - 1) * dz
		local zb = za + dz
		local zm = (za + zb) * 0.5
		local t1 = ((za - cz) / 34.0)
		local t2 = ((zb - cz) / 34.0)
		local bulge1 = 40.0 + 9.5 * math.max(0, 1 - t1 * t1)
		local bulge2 = 40.0 + 9.5 * math.max(0, 1 - t2 * t2)
		local xMidW = cx - (bulge1 + bulge2) * 0.5
		local xMidE = cx + (bulge1 + bulge2) * 0.5
		local dx = bulge2 - bulge1
		local segLen = math.sqrt(dz * dz + dx * dx) + 0.4
		local yawW = math.deg(math.atan2(-dx, dz))
		local yawE = -yawW
		-- Bowed lower brick arcade & glazed curtain upper bay
		makeOrientedPart(
			specs,
			folder,
			"Arena_ArcWallW_" .. i,
			"Box",
			xMidW,
			yFloor + 1.2,
			zm,
			1.3,
			2.4,
			segLen,
			0,
			yawW,
			0,
			C_CITADEL_BRICK,
			"Brick"
		)
		makeOrientedPart(
			specs,
			folder,
			"Arena_ArcGlassW_" .. i,
			"Box",
			xMidW,
			yFloor + 5.7,
			zm,
			0.55,
			6.6,
			segLen - 1.0,
			0,
			yawW,
			0,
			C_GLASS_ARENA,
			"Glass",
			{ transparency = 0.65 }
		)
		makeOrientedPart(
			specs,
			folder,
			"Arena_ArcPierW_" .. i,
			"Box",
			cx - bulge1,
			yFloor + 4.8,
			za,
			2.0,
			9.6,
			2.0,
			0,
			0,
			0,
			C_BASALT,
			"Concrete"
		)

		makeOrientedPart(
			specs,
			folder,
			"Arena_ArcWallE_" .. i,
			"Box",
			xMidE,
			yFloor + 1.2,
			zm,
			1.3,
			2.4,
			segLen,
			0,
			yawE,
			0,
			C_CITADEL_BRICK,
			"Brick"
		)
		makeOrientedPart(
			specs,
			folder,
			"Arena_ArcGlassE_" .. i,
			"Box",
			xMidE,
			yFloor + 5.7,
			zm,
			0.55,
			6.6,
			segLen - 1.0,
			0,
			yawE,
			0,
			C_GLASS_ARENA,
			"Glass",
			{ transparency = 0.65 }
		)
		makeOrientedPart(
			specs,
			folder,
			"Arena_ArcPierE_" .. i,
			"Box",
			cx + bulge1,
			yFloor + 4.8,
			za,
			2.0,
			9.6,
			2.0,
			0,
			0,
			0,
			C_BASALT,
			"Concrete"
		)
	end

	-- 3. Multi-Sport Interior Hardwood Floor & Stepped Spectator Stands (visible from outside & entrances)
	makeBox(
		specs,
		folder,
		"Arena_MultiSportCourt",
		-144.0,
		-96.0,
		yFloor,
		yFloor + 0.25,
		-451.0,
		-390.0,
		C_MAPLE_FLOOR,
		"Wood"
	)
	makeBox(
		specs,
		folder,
		"Arena_CourtBorderN",
		-144.0,
		-96.0,
		yFloor + 0.25,
		yFloor + 0.29,
		-451.0,
		-450.7,
		C_WHITE,
		"SmoothPlastic",
		{ canCollide = false }
	)
	makeBox(
		specs,
		folder,
		"Arena_CourtBorderS",
		-144.0,
		-96.0,
		yFloor + 0.25,
		yFloor + 0.29,
		-390.3,
		-390.0,
		C_WHITE,
		"SmoothPlastic",
		{ canCollide = false }
	)
	makeBox(
		specs,
		folder,
		"Arena_CourtBorderW",
		-144.0,
		-143.7,
		yFloor + 0.25,
		yFloor + 0.29,
		-451.0,
		-390.0,
		C_WHITE,
		"SmoothPlastic",
		{ canCollide = false }
	)
	makeBox(
		specs,
		folder,
		"Arena_CourtBorderE",
		-96.3,
		-96.0,
		yFloor + 0.25,
		yFloor + 0.29,
		-451.0,
		-390.0,
		C_WHITE,
		"SmoothPlastic",
		{ canCollide = false }
	)
	makeBox(
		specs,
		folder,
		"Arena_CenterCircle",
		-125.0,
		-115.0,
		yFloor + 0.25,
		yFloor + 0.28,
		-425.5,
		-415.5,
		C_JADE_TILE,
		"SmoothPlastic",
		{ partShape = "Cylinder", cylAxis = "Y", canCollide = false }
	)
	-- Combined Volleyball/Badminton multi-sport center net inside Arena
	makeBox(
		specs,
		folder,
		"Arena_InnerPostW",
		-136.0,
		-135.4,
		yFloor + 0.25,
		12.2,
		-420.8,
		-420.2,
		C_STEEL_DARK,
		"Metal",
		{ partShape = "Cylinder", cylAxis = "Y" }
	)
	makeBox(
		specs,
		folder,
		"Arena_InnerPostE",
		-104.6,
		-104.0,
		yFloor + 0.25,
		12.2,
		-420.8,
		-420.2,
		C_STEEL_DARK,
		"Metal",
		{ partShape = "Cylinder", cylAxis = "Y" }
	)
	makeBox(
		specs,
		folder,
		"Arena_InnerNet",
		-135.4,
		-104.6,
		9.0,
		11.8,
		-420.6,
		-420.4,
		C_WHITE,
		"Fabric",
		{ transparency = 0.38 }
	)
	-- Indoor Basketball Hoops at N/S key zones (offset safely outside central entry paths)
	-- 4-Tier Stepped Spectator Bleachers (West & East Wings)
	for tier = 1, 4 do
		local ty1 = yFloor + (tier - 1) * 1.45
		local ty2 = ty1 + 1.45
		local bxW1 = -148.0 - tier * 3.4
		local bxE1 = -92.0 + (tier - 1) * 3.4
		makeBox(
			specs,
			folder,
			"Arena_BleacherW_" .. tier,
			bxW1,
			bxW1 + 3.4,
			yFloor,
			ty2,
			-448.0,
			-393.0,
			if tier % 2 == 0 then C_JADE_TILE else C_BASALT,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			folder,
			"Arena_BleacherE_" .. tier,
			bxE1,
			bxE1 + 3.4,
			yFloor,
			ty2,
			-448.0,
			-393.0,
			if tier % 2 == 0 then C_JADE_TILE else C_BASALT,
			"SmoothPlastic"
		)
	end

	-- 4. MÁI CHE LẤY CẢM HỨNG TỪ MAI RÙA (Segmented Domed Turtle-Shell Carapace Canopy)
	-- 5 longitudinal vertebral scute bays along Z, curved across 2 costal tiers West & East
	local baysZ = { -447.0, -433.8, -420.5, -407.2, -394.0 }
	local bayLen = 13.4
	for bi, bz in ipairs(baysZ) do
		local taper = 1.0 - 0.14 * math.abs(bi - 3)
		local crownY = 24.4 - 0.85 * math.abs(bi - 3)
		local scuteColor = if bi % 2 == 1 then C_JADE_TILE else C_JADE_LIGHT
		-- Dorsal vertebral scute (center spine dome)
		makeBox(
			specs,
			folder,
			"Arena_TurtleSpine_" .. bi,
			cx - 10.5 * taper,
			cx + 10.5 * taper,
			crownY - 0.9,
			crownY + 0.55,
			bz - bayLen * 0.46,
			bz + bayLen * 0.46,
			scuteColor,
			"Slate"
		)
		makeBox(
			specs,
			folder,
			"Arena_TurtleSpineTrim_" .. bi,
			cx - 10.8 * taper,
			cx + 10.8 * taper,
			crownY + 0.55,
			crownY + 0.85,
			bz - 0.45,
			bz + 0.45,
			C_BRONZE,
			"Metal"
		)

		-- Upper Costal Sloped Shell Scutes (W & E)
		local upSpan = 19.5 * taper
		local upMidOffset = 10.5 * taper + upSpan * 0.45
		local upY = crownY - 2.65
		makeOrientedPart(
			specs,
			folder,
			"Arena_TurtleCostalUpW_" .. bi,
			"Box",
			cx - upMidOffset,
			upY,
			bz,
			upSpan,
			0.75,
			bayLen * 0.92,
			0,
			0,
			18,
			scuteColor,
			"Slate"
		)
		makeOrientedPart(
			specs,
			folder,
			"Arena_TurtleCostalUpE_" .. bi,
			"Box",
			cx + upMidOffset,
			upY,
			bz,
			upSpan,
			0.75,
			bayLen * 0.92,
			0,
			0,
			-18,
			scuteColor,
			"Slate"
		)

		-- Lower Marginal Rim Scutes (Curved outer shell overhang)
		local lowSpan = 21.5 * taper
		local lowMidOffset = upMidOffset + upSpan * 0.45 + lowSpan * 0.42
		local lowY = upY - 5.25
		local rimColor = if bi % 2 == 1 then C_JADE_DARK else C_JADE_TILE
		makeOrientedPart(
			specs,
			folder,
			"Arena_TurtleMarginW_" .. bi,
			"Box",
			cx - lowMidOffset,
			lowY,
			bz,
			lowSpan,
			0.70,
			bayLen * 0.94,
			0,
			0,
			32,
			rimColor,
			"Slate"
		)
		makeOrientedPart(
			specs,
			folder,
			"Arena_TurtleMarginE_" .. bi,
			"Box",
			cx + lowMidOffset,
			lowY,
			bz,
			lowSpan,
			0.70,
			bayLen * 0.94,
			0,
			0,
			-32,
			rimColor,
			"Slate"
		)
		-- Translucent skylight strip separating costal bays
		if bi < #baysZ then
			local gapZ = (bz + baysZ[bi + 1]) * 0.5
			makeBox(
				specs,
				folder,
				"Arena_TurtleSkylight_" .. bi,
				cx - 22.0 * taper,
				cx + 22.0 * taper,
				crownY - 2.2,
				crownY - 1.5,
				gapZ - 0.55,
				gapZ + 0.55,
				C_GLASS_ARENA,
				"Glass",
				{ transparency = 0.35 }
			)
		end
	end
	-- Stepped Arched Gable Clerestory Glazing + Bronze Arch Fascia sealing N/S ends under Turtle-Shell dome
	for _, gzSpec in ipairs({ { "N", -455.2 }, { "S", -385.8 } }) do
		local gTag, gz = gzSpec[1] :: string, gzSpec[2] :: number
		makeBox(
			specs,
			folder,
			"Arena_GableGlass_" .. gTag,
			cx - 32.0,
			cx + 32.0,
			12.8,
			18.4,
			gz - 0.25,
			gz + 0.25,
			C_GLASS_ARENA,
			"Glass",
			{ transparency = 0.55 }
		)
		makeBox(
			specs,
			folder,
			"Arena_GableArchRim_" .. gTag,
			cx - 24.0,
			cx + 24.0,
			18.4,
			21.6,
			gz - 0.4,
			gz + 0.4,
			C_BRONZE,
			"Metal"
		)
	end
end

-- =========================================================================
-- VEHICULAR DETAIL HELPERS FOR NHÀ ĐỂ XE (Ô tô, Xe điện, Xe máy, Xe đạp)
-- =========================================================================
local function addCarOrEV(
	specs: { PartSpec },
	folder: string,
	name: string,
	cx: number,
	cz: number,
	yFloor: number,
	bodyCol: { number },
	isEV: boolean
)
	-- Oriented along X axis (front/rear along X, width along Z ~5.8, length along X ~11.2)
	makeBox(
		specs,
		folder,
		name .. "_Chassis",
		cx - 5.4,
		cx + 5.4,
		yFloor + 0.55,
		yFloor + 2.05,
		cz - 2.6,
		cz + 2.6,
		bodyCol,
		"SmoothPlastic"
	)
	makeBox(
		specs,
		folder,
		name .. "_CabinGlass",
		cx - 2.7,
		cx + 2.4,
		yFloor + 2.05,
		yFloor + 3.45,
		cz - 2.25,
		cz + 2.25,
		{ 42, 66, 86 },
		"Glass",
		{ transparency = 0.32 }
	)
	makeBox(
		specs,
		folder,
		name .. "_RoofCap",
		cx - 2.4,
		cx + 2.1,
		yFloor + 3.45,
		yFloor + 3.65,
		cz - 2.20,
		cz + 2.20,
		if isEV then C_EV_GREEN else bodyCol,
		"SmoothPlastic"
	)
	for wi, wx in ipairs({ cx - 3.3, cx + 3.3 }) do
		for si, wz in ipairs({ cz - 2.7, cz + 2.7 }) do
			makeBox(
				specs,
				folder,
				string.format("%s_Wheel_%d_%d", name, wi, si),
				wx - 1.0,
				wx + 1.0,
				yFloor,
				yFloor + 2.0,
				wz - 0.35,
				wz + 0.35,
				{ 34, 36, 40 },
				"SmoothPlastic",
				{ partShape = "Cylinder", cylAxis = "Z" }
			)
		end
	end
	makeBox(
		specs,
		folder,
		name .. "_Headlights",
		cx - 5.48,
		cx - 5.36,
		yFloor + 1.25,
		yFloor + 1.70,
		cz - 2.1,
		cz + 2.1,
		if isEV then { 120, 235, 255 } else { 255, 244, 196 },
		"Neon",
		{ canCollide = false }
	)
end

local function addMotorbike(
	specs: { PartSpec },
	folder: string,
	name: string,
	cx: number,
	cz: number,
	yFloor: number,
	bodyCol: { number }
)
	-- Oriented along Z axis (length ~5.0, width ~1.6)
	makeBox(
		specs,
		folder,
		name .. "_WheelF",
		cx - 0.25,
		cx + 0.25,
		yFloor,
		yFloor + 1.5,
		cz - 2.25,
		cz - 0.75,
		{ 34, 36, 40 },
		"SmoothPlastic",
		{ partShape = "Cylinder", cylAxis = "X" }
	)
	makeBox(
		specs,
		folder,
		name .. "_WheelR",
		cx - 0.25,
		cx + 0.25,
		yFloor,
		yFloor + 1.5,
		cz + 0.75,
		cz + 2.25,
		{ 34, 36, 40 },
		"SmoothPlastic",
		{ partShape = "Cylinder", cylAxis = "X" }
	)
	makeBox(
		specs,
		folder,
		name .. "_Fairing",
		cx - 0.55,
		cx + 0.55,
		yFloor + 0.85,
		yFloor + 2.15,
		cz - 1.65,
		cz + 1.45,
		bodyCol,
		"SmoothPlastic"
	)
	makeBox(
		specs,
		folder,
		name .. "_Saddle",
		cx - 0.45,
		cx + 0.45,
		yFloor + 2.15,
		yFloor + 2.55,
		cz - 0.35,
		cz + 1.35,
		{ 40, 40, 44 },
		"SmoothPlastic"
	)
	makeBox(
		specs,
		folder,
		name .. "_Handlebar",
		cx - 1.05,
		cx + 1.05,
		yFloor + 2.55,
		yFloor + 2.90,
		cz - 1.50,
		cz - 1.15,
		C_CHROME,
		"Metal"
	)
end

local function addBicycle(
	specs: { PartSpec },
	folder: string,
	name: string,
	cx: number,
	cz: number,
	yFloor: number,
	frameCol: { number }
)
	-- Slim bicycle oriented along Z (~4.6 long) in steel bike rack
	makeBox(
		specs,
		folder,
		name .. "_WheelF",
		cx - 0.14,
		cx + 0.14,
		yFloor,
		yFloor + 1.45,
		cz - 2.15,
		cz - 0.70,
		{ 38, 40, 46 },
		"SmoothPlastic",
		{ partShape = "Cylinder", cylAxis = "X" }
	)
	makeBox(
		specs,
		folder,
		name .. "_WheelR",
		cx - 0.14,
		cx + 0.14,
		yFloor,
		yFloor + 1.45,
		cz + 0.70,
		cz + 2.15,
		{ 38, 40, 46 },
		"SmoothPlastic",
		{ partShape = "Cylinder", cylAxis = "X" }
	)
	makeBox(
		specs,
		folder,
		name .. "_TopBar",
		cx - 0.10,
		cx + 0.10,
		yFloor + 1.55,
		yFloor + 1.85,
		cz - 1.05,
		cz + 0.95,
		frameCol,
		"Metal"
	)
	makeBox(
		specs,
		folder,
		name .. "_Seat",
		cx - 0.28,
		cx + 0.28,
		yFloor + 1.95,
		yFloor + 2.20,
		cz + 0.30,
		cz + 0.85,
		{ 42, 42, 46 },
		"SmoothPlastic"
	)
	makeBox(
		specs,
		folder,
		name .. "_Bars",
		cx - 0.85,
		cx + 0.85,
		yFloor + 2.05,
		yFloor + 2.28,
		cz - 1.25,
		cz - 0.95,
		C_CHROME,
		"Metal"
	)
end

-- =========================================================================
-- ZONE 2B: Nhà Để Xe (Parking_NhaDeXe) — X=[-57..17], Z=[-461..-380] + Junction_037 Driveway
-- =========================================================================
local function buildZone2Parking(specs: { PartSpec })
	local folder = "Districts/Khu_Do_Thi_The_Thao_Nam/Parking_NhaDeXe"
	local yFloor = 3.00

	-- Paved asphalt court + stone perimeter walkway margin
	makeBox(specs, folder, "Parking_AsphaltPad", -57.0, 17.0, 2.50, yFloor, -461.0, -380.0, C_ASPHALT, "Asphalt")
	-- Direct vehicle driveway apron bridging cleanly down to Junction_037 North mouth (X=[-57..-43], Z=[-380..-373.8])
	makeBox(specs, folder, "Parking_DrivewayApron", -57.0, -43.0, 2.50, yFloor, -380.0, -373.8, C_ASPHALT, "Asphalt")
	-- East pedestrian gate threshold stepping straight onto Walkway_LoiDi below Parking
	makeBox(specs, folder, "Parking_SouthEastExitPad", -2.0, 11.0, 2.50, 3.16, -381.0, -379.0, C_WALKWAY, "Concrete")

	-- Low Nguyễn Citadel masonry boundary walls along North (canal) & East (road), leaving S & W accessible
	addCitadelWall(
		specs,
		folder,
		"Parking_Wall",
		-57.0,
		17.0,
		-461.0,
		-380.0,
		2.50,
		4.35,
		0.75,
		0.45,
		{ skipW = true, skipS = true }
	)

	-- Central Pedestrian Divider Spine (connects West & South paths cleanly inside garage)
	makeBox(specs, folder, "Parking_CenterAisleWalk", -22.5, -18.5, yFloor, 3.12, -456.0, -380.0, C_WALKWAY, "Concrete")

	-- Two Nguyễn-Modern Winged Parking Canopies (West Zone = Cars + EVs, East Zone = Motorbikes + Bicycles)
	for ci, span in ipairs({ { "CanopyW", -55.0, -24.0 }, { "CanopyE", -16.5, 14.5 } }) do
		local cName, xA, xB = span[1] :: string, span[2] :: number, span[3] :: number
		local cMidX = (xA + xB) * 0.5
		for _, pz in ipairs({ -452.0, -430.0, -408.0, -386.0 }) do
			makeBox(
				specs,
				folder,
				string.format("%s_ColW_%d", cName, pz),
				xA + 1.2,
				xA + 2.0,
				yFloor,
				10.6,
				pz - 0.4,
				pz + 0.4,
				C_STEEL_DARK,
				"Metal"
			)
			makeBox(
				specs,
				folder,
				string.format("%s_ColE_%d", cName, pz),
				xB - 2.0,
				xB - 1.2,
				yFloor,
				10.6,
				pz - 0.4,
				pz + 0.4,
				C_STEEL_DARK,
				"Metal"
			)
			makeBox(
				specs,
				folder,
				string.format("%s_PlinthW_%d", cName, pz),
				xA + 0.9,
				xA + 2.3,
				yFloor,
				4.2,
				pz - 0.7,
				pz + 0.7,
				C_CITADEL_BRICK,
				"Brick"
			)
			makeBox(
				specs,
				folder,
				string.format("%s_PlinthE_%d", cName, pz),
				xB - 2.3,
				xB - 0.9,
				yFloor,
				4.2,
				pz - 0.7,
				pz + 0.7,
				C_CITADEL_BRICK,
				"Brick"
			)
		end
		makeBox(specs, folder, cName .. "_Beam", xA - 1.0, xB + 1.0, 10.4, 11.1, -455.5, -383.5, C_STEEL_DARK, "Metal")
		makeOrientedPart(
			specs,
			folder,
			cName .. "_RoofWingW",
			"Box",
			cMidX - (xB - xA) * 0.27,
			11.55,
			-419.5,
			(xB - xA) * 0.56 + 1.6,
			0.38,
			74.0,
			0,
			0,
			-10,
			C_JADE_TILE,
			"Slate"
		)
		makeOrientedPart(
			specs,
			folder,
			cName .. "_RoofWingE",
			"Box",
			cMidX + (xB - xA) * 0.27,
			11.55,
			-419.5,
			(xB - xA) * 0.56 + 1.6,
			0.38,
			74.0,
			0,
			0,
			10,
			C_JADE_TILE,
			"Slate"
		)
		makeBox(
			specs,
			folder,
			cName .. "_SkylightRidge",
			cMidX - 1.5,
			cMidX + 1.5,
			11.8,
			12.25,
			-456.0,
			-383.0,
			C_GLASS_CLEAR,
			"Glass",
			{ transparency = 0.35 }
		)
		makeBox(
			specs,
			folder,
			cName .. "_BronzeFascia",
			cMidX - 0.3,
			cMidX + 0.3,
			12.25,
			12.48,
			-456.2,
			-382.8,
			C_BRONZE,
			"Metal"
		)
		local _ = ci
	end

	-- 1) Ô TÔ x5 (West-North stalls, facing East toward center aisle)
	local carColors = { { 196, 202, 210 }, { 42, 74, 126 }, { 164, 46, 46 }, { 232, 232, 228 }, { 82, 92, 104 } }
	for i = 1, 5 do
		local bz = -450.5 + (i - 1) * 9.5
		makeBox(
			specs,
			folder,
			"Parking_CarLine_" .. i,
			-53.0,
			-38.0,
			yFloor,
			yFloor + 0.04,
			bz - 4.7,
			bz - 4.45,
			C_WHITE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		addCarOrEV(specs, folder, "Parking_Car_" .. i, -46.0, bz, yFloor, carColors[i], false)
	end

	-- 2) XE ĐIỆN x4 + TRẠM SẠC EV (West-South stalls: 2 EV Sedans + 2 Compact EV Carts + charging pedestals)
	makeBox(
		specs,
		folder,
		"Parking_EVBayPad",
		-54.0,
		-38.0,
		yFloor,
		yFloor + 0.03,
		-404.0,
		-382.0,
		{ 46, 94, 78 },
		"SmoothPlastic",
		{ canCollide = false }
	)
	for i = 1, 2 do
		local bz = -401.2 + (i - 1) * 6.5
		addCarOrEV(specs, folder, "Parking_EV_" .. i, -46.0, bz, yFloor, { 236, 246, 244 }, true)
	end
	for ci = 1, 2 do
		local cz = -389.0 + (ci - 1) * 4.8
		local name = "Parking_EVCart_" .. ci
		makeBox(
			specs,
			folder,
			name .. "_Body",
			-49.5,
			-42.5,
			yFloor + 0.45,
			yFloor + 1.75,
			cz - 1.7,
			cz + 1.7,
			{ 236, 246, 244 },
			"SmoothPlastic"
		)
		makeBox(
			specs,
			folder,
			name .. "_Canopy",
			-49.2,
			-43.0,
			yFloor + 3.25,
			yFloor + 3.55,
			cz - 1.6,
			cz + 1.6,
			C_EV_GREEN,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			folder,
			name .. "_PostF",
			-48.9,
			-48.6,
			yFloor + 1.75,
			yFloor + 3.25,
			cz - 1.5,
			cz - 1.2,
			C_STEEL_DARK,
			"Metal"
		)
		makeBox(
			specs,
			folder,
			name .. "_PostR",
			-43.6,
			-43.3,
			yFloor + 1.75,
			yFloor + 3.25,
			cz + 1.2,
			cz + 1.5,
			C_STEEL_DARK,
			"Metal"
		)
		makeBox(
			specs,
			folder,
			name .. "_WheelFL",
			-48.8,
			-47.2,
			yFloor,
			yFloor + 1.6,
			cz - 1.8,
			cz - 1.4,
			{ 34, 36, 40 },
			"SmoothPlastic",
			{ partShape = "Cylinder", cylAxis = "Z" }
		)
		makeBox(
			specs,
			folder,
			name .. "_WheelFR",
			-48.8,
			-47.2,
			yFloor,
			yFloor + 1.6,
			cz + 1.4,
			cz + 1.8,
			{ 34, 36, 40 },
			"SmoothPlastic",
			{ partShape = "Cylinder", cylAxis = "Z" }
		)
		makeBox(
			specs,
			folder,
			name .. "_WheelRL",
			-44.8,
			-43.2,
			yFloor,
			yFloor + 1.6,
			cz - 1.8,
			cz - 1.4,
			{ 34, 36, 40 },
			"SmoothPlastic",
			{ partShape = "Cylinder", cylAxis = "Z" }
		)
		makeBox(
			specs,
			folder,
			name .. "_WheelRR",
			-44.8,
			-43.2,
			yFloor,
			yFloor + 1.6,
			cz + 1.4,
			cz + 1.8,
			{ 34, 36, 40 },
			"SmoothPlastic",
			{ partShape = "Cylinder", cylAxis = "Z" }
		)
	end
	for ei, ez in ipairs({ -399.0, -388.0 }) do
		makeBox(
			specs,
			folder,
			"Parking_EVCharger_" .. ei,
			-53.8,
			-52.6,
			yFloor,
			6.2,
			ez - 0.6,
			ez + 0.6,
			C_STEEL_DARK,
			"Metal"
		)
		makeBox(
			specs,
			folder,
			"Parking_EVChargerLED_" .. ei,
			-52.6,
			-52.45,
			4.6,
			5.8,
			ez - 0.35,
			ez + 0.35,
			{ 64, 242, 168 },
			"Neon",
			{ canCollide = false }
		)
	end

	-- 3) XE MÁY x10 (East-North bays, two rows of 5 facing North/South)
	local motoColors = { { 184, 48, 48 }, { 42, 84, 148 }, { 48, 52, 60 }, { 216, 218, 222 }, { 64, 128, 96 } }
	for row = 1, 2 do
		local rz = -451.0 + (row - 1) * 10.5
		makeBox(
			specs,
			folder,
			"Parking_MotoLaneLine_" .. row,
			-14.0,
			12.0,
			yFloor,
			yFloor + 0.04,
			rz + 4.8,
			rz + 5.05,
			C_YELLOW_LINE,
			"SmoothPlastic",
			{ canCollide = false }
		)
		for j = 1, 5 do
			local mx = -11.5 + (j - 1) * 5.2
			addMotorbike(
				specs,
				folder,
				string.format("Parking_Moto_%d_%d", row, j),
				mx,
				rz,
				yFloor,
				motoColors[((row + j) % #motoColors) + 1]
			)
		end
	end

	-- 4) XE ĐẠP x10 + GIÁ ĐỂ XE ĐẠP (East-South bays next to SE walkway exit)
	local bikeColors = { { 226, 98, 48 }, { 52, 134, 196 }, { 64, 164, 98 }, { 236, 194, 58 }, { 196, 68, 96 } }
	for row = 1, 2 do
		local rz = -410.0 + (row - 1) * 14.0
		-- Steel bike rack anchor bar
		makeBox(
			specs,
			folder,
			"Parking_BikeRackRail_" .. row,
			-13.0,
			11.5,
			yFloor,
			yFloor + 0.45,
			rz + 1.8,
			rz + 2.2,
			C_CHROME,
			"Metal"
		)
		for j = 1, 5 do
			local bx = -11.0 + (j - 1) * 5.0
			makeBox(
				specs,
				folder,
				string.format("Parking_BikeRackLoop_%d_%d", row, j),
				bx - 0.45,
				bx + 0.45,
				yFloor,
				yFloor + 1.35,
				rz + 1.6,
				rz + 2.4,
				C_CHROME,
				"Metal"
			)
			addBicycle(
				specs,
				folder,
				string.format("Parking_Bike_%d_%d", row, j),
				bx,
				rz,
				yFloor,
				bikeColors[((row + j) % #bikeColors) + 1]
			)
		end
	end
end

-- =========================================================================
-- ZONE 3A: Phòng Gym 2 Tầng (Gym_2Tang) — X=[-173..-85], Z=[-332..-276]
-- Tầng 1: Sảnh lễ tân + Cầu thang + Máy tập tạ & Cardio (chạy bộ, giàn tạ, kéo cáp, kệ tạ tay)
-- Tầng 2: Phòng Massage + Phòng Aerobics (gương, bục aerobics, thảm, thanh xà)
-- =========================================================================
local function addFitnessTreadmill(
	specs: { PartSpec },
	folder: string,
	name: string,
	cx: number,
	cz: number,
	yFloor: number
)
	makeBox(
		specs,
		folder,
		name .. "_Deck",
		cx - 1.5,
		cx + 1.5,
		yFloor,
		yFloor + 0.45,
		cz - 3.2,
		cz + 3.2,
		C_STEEL_DARK,
		"Metal"
	)
	makeBox(
		specs,
		folder,
		name .. "_Belt",
		cx - 1.15,
		cx + 1.15,
		yFloor + 0.45,
		yFloor + 0.55,
		cz - 2.9,
		cz + 2.9,
		{ 34, 36, 40 },
		"SmoothPlastic"
	)
	makeBox(
		specs,
		folder,
		name .. "_Upright",
		cx - 1.3,
		cx + 1.3,
		yFloor + 0.45,
		yFloor + 3.6,
		cz - 3.0,
		cz - 2.4,
		C_STEEL_DARK,
		"Metal"
	)
	makeBox(
		specs,
		folder,
		name .. "_Console",
		cx - 1.35,
		cx + 1.35,
		yFloor + 3.4,
		yFloor + 4.1,
		cz - 3.2,
		cz - 1.8,
		{ 68, 174, 212 },
		"SmoothPlastic"
	)
end

local function addSquatBenchRack(
	specs: { PartSpec },
	folder: string,
	name: string,
	cx: number,
	cz: number,
	yFloor: number
)
	makeBox(
		specs,
		folder,
		name .. "_Mat",
		cx - 3.2,
		cx + 3.2,
		yFloor,
		yFloor + 0.14,
		cz - 2.8,
		cz + 2.8,
		{ 42, 46, 54 },
		"SmoothPlastic"
	)
	makeBox(
		specs,
		folder,
		name .. "_PostW",
		cx - 2.5,
		cx - 2.1,
		yFloor + 0.14,
		yFloor + 6.4,
		cz - 1.8,
		cz - 1.4,
		C_STEEL_DARK,
		"Metal"
	)
	makeBox(
		specs,
		folder,
		name .. "_PostE",
		cx + 2.1,
		cx + 2.5,
		yFloor + 0.14,
		yFloor + 6.4,
		cz - 1.8,
		cz - 1.4,
		C_STEEL_DARK,
		"Metal"
	)
	makeBox(
		specs,
		folder,
		name .. "_TopBar",
		cx - 2.5,
		cx + 2.5,
		yFloor + 6.1,
		yFloor + 6.45,
		cz - 1.8,
		cz - 1.4,
		C_VERMILION,
		"Metal"
	)
	makeBox(
		specs,
		folder,
		name .. "_Bench",
		cx - 0.85,
		cx + 0.85,
		yFloor + 0.14,
		yFloor + 1.55,
		cz - 1.2,
		cz + 2.4,
		C_CITADEL_BRICK,
		"SmoothPlastic"
	)
	-- Barbell + Weight Plates
	makeBox(
		specs,
		folder,
		name .. "_Barbell",
		cx - 3.1,
		cx + 3.1,
		yFloor + 3.2,
		yFloor + 3.4,
		cz - 1.65,
		cz - 1.45,
		C_CHROME,
		"Metal",
		{ partShape = "Cylinder", cylAxis = "X" }
	)
	makeBox(
		specs,
		folder,
		name .. "_PlatesW",
		cx - 2.95,
		cx - 2.55,
		yFloor + 2.4,
		yFloor + 4.2,
		cz - 2.45,
		cz - 0.65,
		C_STEEL_DARK,
		"Metal",
		{ partShape = "Cylinder", cylAxis = "X" }
	)
	makeBox(
		specs,
		folder,
		name .. "_PlatesE",
		cx + 2.55,
		cx + 2.95,
		yFloor + 2.4,
		yFloor + 4.2,
		cz - 2.45,
		cz - 0.65,
		C_STEEL_DARK,
		"Metal",
		{ partShape = "Cylinder", cylAxis = "X" }
	)
end

local function buildZone3Gym(specs: { PartSpec })
	local folder = "Districts/Khu_Do_Thi_The_Thao_Nam/Gym_2Tang"
	local x1, x2 = -173.0, -89.5
	local z1, z2 = -329.0, -279.0
	local yBase = 2.50
	local yF1 = 3.60
	local yF2 = 13.80
	local yRoof = 23.80

	-- 1. Nguyễn Citadel stone-brick plinth base + corner bastion piers + wide walk-in porches (North & East)
	makeBox(specs, folder, "Gym_BasePlinth", x1, x2, yBase, yF1, z1, z2, C_PLINTH_STONE, "Concrete")
	addCitadelWall(
		specs,
		folder,
		"Gym_Skirt",
		x1,
		x2,
		z1,
		z2,
		yBase,
		yF1,
		0.8,
		0.9,
		{ gateCenterX = -120.5, gateHalfW = 7.0 }
	)
	-- 4 Corner Brick-Basalt Masonry Bastions spanning 2 full stories
	for ci, pt in ipairs({
		{ x1 + 1.0, z1 + 1.0 },
		{ x2 - 6.0, z1 + 1.0 },
		{ x1 + 1.0, z2 - 6.0 },
		{ x2 - 6.0, z2 - 6.0 },
	}) do
		makeBox(
			specs,
			folder,
			"Gym_BastionBase_" .. ci,
			pt[1],
			pt[1] + 5.0,
			yF1,
			8.2,
			pt[2],
			pt[2] + 5.0,
			C_CITADEL_BRICK,
			"Brick"
		)
		makeBox(
			specs,
			folder,
			"Gym_BastionUpper_" .. ci,
			pt[1] + 0.3,
			pt[1] + 4.7,
			8.2,
			yRoof,
			pt[2] + 0.3,
			pt[2] + 4.7,
			C_IVORY,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			folder,
			"Gym_BastionBand_" .. ci,
			pt[1],
			pt[1] + 5.0,
			yF2 - 0.5,
			yF2 + 0.5,
			pt[2],
			pt[2] + 5.0,
			C_BRONZE,
			"Metal"
		)
	end

	-- 2. Modern Panoramic Glazing Curtain Walls on ALL 4 Sides (visible interior across 2 floors!)
	local mFloor = { 216, 212, 202 }
	makeBox(specs, folder, "Gym_F1_DadoN", -166.5, -128.0, yF1, yF1 + 1.4, z1 + 1.0, z1 + 1.8, C_CITADEL_BRICK, "Brick")
	makeBox(
		specs,
		folder,
		"Gym_F1_GlassNW",
		-166.5,
		-128.0,
		yF1 + 1.4,
		yF2 - 0.5,
		z1 + 1.15,
		z1 + 1.55,
		C_GLASS_CLEAR,
		"Glass",
		{ transparency = 0.72 }
	)
	makeBox(
		specs,
		folder,
		"Gym_F1_DadoNE",
		-113.0,
		x2 - 6.5,
		yF1,
		yF1 + 1.4,
		z1 + 1.0,
		z1 + 1.8,
		C_CITADEL_BRICK,
		"Brick"
	)
	makeBox(
		specs,
		folder,
		"Gym_F1_GlassNE",
		-113.0,
		x2 - 6.5,
		yF1 + 1.4,
		yF2 - 0.5,
		z1 + 1.15,
		z1 + 1.55,
		C_GLASS_CLEAR,
		"Glass",
		{ transparency = 0.72 }
	)
	-- Open North Door Portal (X=[-128..-113], facing Crosswalk 2)
	makeBox(
		specs,
		folder,
		"Gym_NorthPortalTrimL",
		-128.0,
		-126.6,
		yF1,
		yF2,
		z1 + 0.8,
		z1 + 2.0,
		C_VERMILION,
		"SmoothPlastic"
	)
	makeBox(
		specs,
		folder,
		"Gym_NorthPortalTrimR",
		-114.4,
		-113.0,
		yF1,
		yF2,
		z1 + 0.8,
		z1 + 2.0,
		C_VERMILION,
		"SmoothPlastic"
	)

	-- South, West, and East Facade Glazing (with wide open East Door Portal at Z=[-300..-286] facing Crosswalk 3!)
	makeBox(
		specs,
		folder,
		"Gym_F1_DadoS",
		-166.5,
		x2 - 6.5,
		yF1,
		yF1 + 1.4,
		z2 - 1.8,
		z2 - 1.0,
		C_CITADEL_BRICK,
		"Brick"
	)
	makeBox(
		specs,
		folder,
		"Gym_F1_GlassS",
		-166.5,
		x2 - 6.5,
		yF1 + 1.4,
		yF2 - 0.5,
		z2 - 1.55,
		z2 - 1.15,
		C_GLASS_CLEAR,
		"Glass",
		{ transparency = 0.72 }
	)
	makeBox(
		specs,
		folder,
		"Gym_F1_DadoW",
		x1 + 1.0,
		x1 + 1.8,
		yF1,
		yF1 + 1.4,
		z1 + 6.5,
		z2 - 6.5,
		C_CITADEL_BRICK,
		"Brick"
	)
	makeBox(
		specs,
		folder,
		"Gym_F1_GlassW",
		x1 + 1.15,
		x1 + 1.55,
		yF1 + 1.4,
		yF2 - 0.5,
		z1 + 6.5,
		z2 - 6.5,
		C_GLASS_CLEAR,
		"Glass",
		{ transparency = 0.72 }
	)
	-- East Wall + Main Entrance Portal at Z=[-300..-286]
	makeBox(
		specs,
		folder,
		"Gym_F1_DadoEN",
		x2 - 1.8,
		x2 - 1.0,
		yF1,
		yF1 + 1.4,
		z1 + 6.5,
		-300.0,
		C_CITADEL_BRICK,
		"Brick"
	)
	makeBox(
		specs,
		folder,
		"Gym_F1_GlassEN",
		x2 - 1.55,
		x2 - 1.15,
		yF1 + 1.4,
		yF2 - 0.5,
		z1 + 6.5,
		-300.0,
		C_GLASS_CLEAR,
		"Glass",
		{ transparency = 0.72 }
	)
	makeBox(
		specs,
		folder,
		"Gym_F1_GlassES",
		x2 - 1.55,
		x2 - 1.15,
		yF1 + 1.4,
		yF2 - 0.5,
		-286.0,
		z2 - 6.5,
		C_GLASS_CLEAR,
		"Glass",
		{ transparency = 0.72 }
	)
	makeBox(
		specs,
		folder,
		"Gym_EastPortalTrimN",
		x2 - 2.0,
		x2 - 0.8,
		yF1,
		yF2,
		-300.0,
		-298.8,
		C_VERMILION,
		"SmoothPlastic"
	)
	makeBox(
		specs,
		folder,
		"Gym_EastPortalTrimS",
		x2 - 2.0,
		x2 - 0.8,
		yF1,
		yF2,
		-287.2,
		-286.0,
		C_VERMILION,
		"SmoothPlastic"
	)

	-- Floor 2 Continuous Steel Slab + 2nd Floor Panoramic Curtain Glass (leaving stairwell cutout X=[-107..-92], Z=[-326..-306])
	makeBox(
		specs,
		folder,
		"Gym_F2_SlabMain",
		x1 + 1.5,
		-107.2,
		yF2 - 0.5,
		yF2 + 0.1,
		z1 + 1.5,
		z2 - 1.5,
		mFloor,
		"Concrete"
	)
	makeBox(
		specs,
		folder,
		"Gym_F2_SlabEastS",
		-107.2,
		x2 - 1.5,
		yF2 - 0.5,
		yF2 + 0.1,
		-305.5,
		z2 - 1.5,
		mFloor,
		"Concrete"
	)
	makeBox(
		specs,
		folder,
		"Gym_F2_SpandrelN",
		-166.5,
		x2 - 6.5,
		yF2 - 0.5,
		yF2 + 0.6,
		z1 + 0.9,
		z1 + 1.8,
		C_BRONZE,
		"Metal"
	)
	makeBox(
		specs,
		folder,
		"Gym_F2_SpandrelS",
		-166.5,
		x2 - 6.5,
		yF2 - 0.5,
		yF2 + 0.6,
		z2 - 1.8,
		z2 - 0.9,
		C_BRONZE,
		"Metal"
	)
	makeBox(
		specs,
		folder,
		"Gym_F2_GlassN",
		-166.5,
		x2 - 6.5,
		yF2 + 0.6,
		yRoof,
		z1 + 1.15,
		z1 + 1.55,
		C_GLASS_CLEAR,
		"Glass",
		{ transparency = 0.72 }
	)
	makeBox(
		specs,
		folder,
		"Gym_F2_GlassS",
		-166.5,
		x2 - 6.5,
		yF2 + 0.6,
		yRoof,
		z2 - 1.55,
		z2 - 1.15,
		C_GLASS_CLEAR,
		"Glass",
		{ transparency = 0.72 }
	)
	makeBox(
		specs,
		folder,
		"Gym_F2_GlassW",
		x1 + 1.15,
		x1 + 1.55,
		yF2 + 0.6,
		yRoof,
		z1 + 6.5,
		z2 - 6.5,
		C_GLASS_CLEAR,
		"Glass",
		{ transparency = 0.72 }
	)
	makeBox(
		specs,
		folder,
		"Gym_F2_GlassE",
		x2 - 1.55,
		x2 - 1.15,
		yF2 + 0.6,
		yRoof,
		z1 + 6.5,
		z2 - 6.5,
		C_GLASS_CLEAR,
		"Glass",
		{ transparency = 0.72 }
	)
	-- Steel vertical mullions across windows
	for mx = -156.0, -100.0, 14.0 do
		makeBox(
			specs,
			folder,
			"Gym_MullionN_" .. tostring(mx),
			mx - 0.2,
			mx + 0.2,
			yF1,
			yRoof,
			z1 + 1.0,
			z1 + 1.7,
			C_STEEL_DARK,
			"Metal"
		)
		makeBox(
			specs,
			folder,
			"Gym_MullionS_" .. tostring(mx),
			mx - 0.2,
			mx + 0.2,
			yF1,
			yRoof,
			z2 - 1.7,
			z2 - 1.0,
			C_STEEL_DARK,
			"Metal"
		)
	end

	-- Roof Deck + Upturned Nguyễn Citadel Eaves
	makeBox(
		specs,
		folder,
		"Gym_RoofSlab",
		x1 + 0.8,
		x2 - 0.8,
		yRoof,
		yRoof + 0.5,
		z1 + 0.8,
		z2 - 0.8,
		C_PLINTH_STONE,
		"Concrete"
	)
	addNguyenModernRoof(specs, folder, "Gym_RoofCrown", x1 + 0.8, x2 - 0.8, z1 + 0.8, z2 - 0.8, yRoof + 0.5, 3.0)

	-- 3. INTERIOR TẦNG 1: Sảnh lễ tân + Cầu thang + Máy tập tạ & Cardio (yF1 = 3.60)
	makeBox(specs, folder, "Gym_ReceptionDesk", -104.0, -96.0, yF1, yF1 + 3.4, -296.0, -288.0, C_CITADEL_BRICK, "Wood")
	makeBox(
		specs,
		folder,
		"Gym_ReceptionTop",
		-104.3,
		-95.7,
		yF1 + 3.4,
		yF1 + 3.7,
		-296.3,
		-287.7,
		C_IVORY,
		"SmoothPlastic"
	)
	-- Walkable Staircase rising up along Z=[-306..-324] from yF1 to yF2
	local steps = 11
	for s = 1, steps do
		local sy2 = yF1 + s * ((yF2 - yF1) / steps)
		local sz2 = -305.5 - (s - 1) * 1.65
		makeBox(specs, folder, "Gym_Stair_" .. s, -106.6, -93.0, yF1, sy2, sz2 - 1.65, sz2, C_TIMBER_WARM, "Wood")
	end
	makeBox(
		specs,
		folder,
		"Gym_StairLanding",
		-107.0,
		-92.5,
		yF2 - 0.5,
		yF2 + 0.1,
		z1 + 1.6,
		-323.65,
		C_TIMBER_WARM,
		"Wood"
	)

	-- Máy chạy bộ x4 (South-West F1 zone)
	for ti = 1, 4 do
		addFitnessTreadmill(specs, folder, "Gym_Treadmill_" .. ti, -162.0 + (ti - 1) * 9.0, -287.0, yF1)
	end
	-- Giàn tạ / Ghế tập tạ x3 (North-West F1 zone)
	for si = 1, 3 do
		addSquatBenchRack(specs, folder, "Gym_PowerRack_" .. si, -161.0 + (si - 1) * 14.5, -317.5, yF1)
	end
	-- Máy kéo cáp & kệ tạ tay (Center-West F1 zone)
	makeBox(specs, folder, "Gym_CableMachine", -124.0, -118.0, yF1, yF1 + 7.2, -319.5, -315.5, C_STEEL_DARK, "Metal")
	makeBox(specs, folder, "Gym_WeightStack", -122.0, -120.0, yF1 + 1.0, yF1 + 5.6, -318.5, -316.5, C_BRONZE, "Metal")
	makeBox(specs, folder, "Gym_DumbbellRack", -166.5, -163.5, yF1, yF1 + 2.8, -311.0, -296.0, C_STEEL_DARK, "Metal")
	for di = 1, 5 do
		makeBox(
			specs,
			folder,
			"Gym_Dumbbell_" .. di,
			-166.0,
			-164.0,
			yF1 + 2.8,
			yF1 + 3.45,
			-309.5 + (di - 1) * 2.8,
			-308.1 + (di - 1) * 2.8,
			C_CHROME,
			"Metal",
			{ partShape = "Cylinder", cylAxis = "X" }
		)
	end

	-- 4. INTERIOR TẦNG 2: Phòng Aerobics (West X=[-171..-127]) & Phòng Massage (East X=[-125..-90])
	-- Glass & slatted timber partition separating Aerobics & Massage (with open central doorway Z=[-308..-298])
	makeBox(
		specs,
		folder,
		"Gym_F2_DividerWallN",
		-127.0,
		-125.8,
		yF2 + 0.1,
		yRoof,
		z1 + 1.8,
		-308.0,
		C_IVORY,
		"SmoothPlastic"
	)
	makeBox(
		specs,
		folder,
		"Gym_F2_DividerWallS",
		-127.0,
		-125.8,
		yF2 + 0.1,
		yRoof,
		-298.0,
		z2 - 1.8,
		C_IVORY,
		"SmoothPlastic"
	)

	-- A) PHÒNG AEROBICS (Tầng 2 Tây): sàn gỗ nhảy, gương soi lớn, thanh xà ngang, thảm & bục bước aerobics
	makeBox(
		specs,
		folder,
		"Gym_Aerobics_MapleFloor",
		-170.5,
		-127.2,
		yF2 + 0.1,
		yF2 + 0.25,
		z1 + 1.8,
		z2 - 1.8,
		C_MAPLE_FLOOR,
		"Wood"
	)
	makeBox(
		specs,
		folder,
		"Gym_Aerobics_Mirror",
		-127.3,
		-127.0,
		yF2 + 1.2,
		yF2 + 8.6,
		z1 + 3.0,
		z2 - 3.0,
		{ 188, 224, 240 },
		"Glass",
		{ transparency = 0.25 }
	)
	makeBox(
		specs,
		folder,
		"Gym_Aerobics_Barre",
		-128.4,
		-128.1,
		yF2 + 3.6,
		yF2 + 3.85,
		z1 + 3.2,
		z2 - 3.2,
		C_TIMBER_WARM,
		"Wood"
	)
	local matColors = { { 76, 168, 186 }, { 226, 114, 72 }, { 96, 178, 112 }, { 196, 108, 168 } }
	for r = 1, 2 do
		for c = 1, 3 do
			local mx = -163.0 + (r - 1) * 14.0
			local mz = -320.0 + (c - 1) * 15.0
			makeBox(
				specs,
				folder,
				string.format("Gym_AeroMat_%d_%d", r, c),
				mx - 3.6,
				mx + 3.6,
				yF2 + 0.25,
				yF2 + 0.45,
				mz - 2.2,
				mz + 2.2,
				matColors[((r + c) % #matColors) + 1],
				"SmoothPlastic"
			)
			makeBox(
				specs,
				folder,
				string.format("Gym_AeroStep_%d_%d", r, c),
				mx + 4.4,
				mx + 6.4,
				yF2 + 0.25,
				yF2 + 0.85,
				mz - 1.5,
				mz + 1.5,
				C_STEEL_DARK,
				"SmoothPlastic"
			)
		end
	end

	-- B) PHÒNG MASSAGE (Tầng 2 Đông): 4 giường massage, bàn khăn ấm, vách ngăn gỗ Huế & ánh sáng dịu
	makeBox(
		specs,
		folder,
		"Gym_Massage_WarmFloor",
		-125.6,
		x2 - 1.8,
		yF2 + 0.1,
		yF2 + 0.22,
		-304.8,
		z2 - 1.8,
		{ 172, 134, 96 },
		"Wood"
	)
	makeBox(
		specs,
		folder,
		"Gym_Massage_GlowLamp",
		-118.0,
		-98.0,
		yRoof - 0.45,
		yRoof - 0.15,
		-296.5,
		-287.5,
		{ 255, 224, 166 },
		"Neon",
		{ canCollide = false }
	)
	for bi = 1, 4 do
		local bx = -121.0 + ((bi - 1) % 2) * 16.0
		local bz = if bi <= 2 then -299.5 else -286.5
		-- Massage Bed with wooden frame, cushioned mat & pillow bolster
		makeBox(
			specs,
			folder,
			"Gym_MassageFrame_" .. bi,
			bx - 3.8,
			bx + 3.8,
			yF2 + 0.22,
			yF2 + 2.2,
			bz - 1.9,
			bz + 1.9,
			C_TIMBER_WARM,
			"Wood"
		)
		makeBox(
			specs,
			folder,
			"Gym_MassagePad_" .. bi,
			bx - 3.9,
			bx + 3.9,
			yF2 + 2.2,
			yF2 + 2.65,
			bz - 1.95,
			bz + 1.95,
			C_IVORY,
			"Fabric"
		)
		makeBox(
			specs,
			folder,
			"Gym_MassagePillow_" .. bi,
			bx - 3.5,
			bx - 2.3,
			yF2 + 2.65,
			yF2 + 3.05,
			bz - 1.4,
			bz + 1.4,
			C_WHITE,
			"Fabric"
		)
		makeBox(
			specs,
			folder,
			"Gym_MassageScreen_" .. bi,
			bx - 4.8,
			bx - 4.5,
			yF2 + 0.22,
			yF2 + 5.6,
			bz - 2.3,
			bz + 2.3,
			{ 142, 92, 58 },
			"Wood"
		)
	end
end

-- =========================================================================
-- ZONE 3B: Dưới Nhà Để Xe (Nhà vệ sinh 1 tầng, Ki-ốt đồ ăn nhanh, Lối đi & Cây cỏ hoa lá)
-- Parcel: X=[-36..+17], Z=[-380..-275]
-- =========================================================================
local function buildZone3ServiceAndGarden(specs: { PartSpec })
	-- 1. NHÀ VỆ SINH 1 TẦNG ĐẦY ĐỦ TIỆN NGHI (X=[-32.0..-4.5], Z=[-367..-326])
	do
		local rF = "Districts/Khu_Do_Thi_The_Thao_Nam/Restrooms_NhaVeSinh"
		local rx1, rx2, rz1, rz2 = -32.0, -4.5, -367.0, -326.0
		local yFloor = 3.25
		makeBox(specs, rF, "Restroom_Plinth", rx1, rx2, 2.50, yFloor, rz1, rz2, C_PLINTH_STONE, "Concrete")
		-- Citadel Brick Lower Walls & Ivory Upper Walls + Ventilated Louver Clerestory + Open East/West Doorways
		makeBox(specs, rF, "Restroom_WallN", rx1, rx2, yFloor, 9.8, rz1, rz1 + 0.9, C_CITADEL_BRICK, "Brick")
		makeBox(specs, rF, "Restroom_WallS", rx1, rx2, yFloor, 9.8, rz2 - 0.9, rz2, C_CITADEL_BRICK, "Brick")
		-- East wall open in center (Z=[-353..-340] dual Men/Women entry vestibules toward Walkway_LoiDi!)
		makeBox(specs, rF, "Restroom_WallEN", rx2 - 0.9, rx2, yFloor, 9.8, rz1 + 0.9, -353.0, C_IVORY, "SmoothPlastic")
		makeBox(specs, rF, "Restroom_WallEMid", rx2 - 0.9, rx2, yFloor, 9.8, -348.0, -345.0, C_CITADEL_BRICK, "Brick")
		makeBox(specs, rF, "Restroom_WallES", rx2 - 0.9, rx2, yFloor, 9.8, -340.0, rz2 - 0.9, C_IVORY, "SmoothPlastic")
		-- West wall glazed clerestory above brick dado
		makeBox(
			specs,
			rF,
			"Restroom_WallWDado",
			rx1,
			rx1 + 0.9,
			yFloor,
			6.8,
			rz1 + 0.9,
			rz2 - 0.9,
			C_CITADEL_BRICK,
			"Brick"
		)
		makeBox(
			specs,
			rF,
			"Restroom_WallWVent",
			rx1 + 0.15,
			rx1 + 0.75,
			6.8,
			9.8,
			rz1 + 0.9,
			rz2 - 0.9,
			C_GLASS_CLEAR,
			"Glass",
			{ transparency = 0.55 }
		)
		-- Roof (1-story Nguyễn-Modern Slate Canopy)
		makeBox(specs, rF, "Restroom_CeilingDeck", rx1, rx2, 9.8, 10.3, rz1, rz2, C_IVORY, "Concrete")
		addNguyenModernRoof(specs, rF, "Restroom_Roof", rx1, rx2, rz1, rz2, 10.3, 2.1)
		-- Interior Men/Women Partition & Full Amenities (Stalls + Toilets + Sinks + Mirrors + Urinals)
		makeBox(
			specs,
			rF,
			"Restroom_CenterSplit",
			rx1 + 0.9,
			rx2 - 0.9,
			yFloor,
			9.2,
			-346.8,
			-346.2,
			C_IVORY,
			"SmoothPlastic"
		)
		-- 4 Partitioned Toilet Stalls along West Wall (2 N, 2 S)
		for si, sz in ipairs({ -361.5, -355.0, -338.0, -331.5 }) do
			makeBox(
				specs,
				rF,
				"Restroom_StallWall_" .. si,
				rx1 + 0.9,
				rx1 + 7.2,
				yFloor,
				8.0,
				sz - 2.9,
				sz - 2.65,
				C_TIMBER_WARM,
				"Wood"
			)
			makeBox(
				specs,
				rF,
				"Restroom_StallDoor_" .. si,
				rx1 + 6.95,
				rx1 + 7.2,
				yFloor + 0.35,
				7.6,
				sz - 2.4,
				sz + 1.8,
				C_STEEL_DARK,
				"Wood"
			)
			-- Toilet Bowl & Tank
			makeBox(
				specs,
				rF,
				"Restroom_ToiletTank_" .. si,
				rx1 + 1.0,
				rx1 + 2.2,
				yFloor + 1.5,
				yFloor + 3.4,
				sz - 1.1,
				sz + 1.1,
				C_WHITE,
				"SmoothPlastic"
			)
			makeBox(
				specs,
				rF,
				"Restroom_ToiletBowl_" .. si,
				rx1 + 2.2,
				rx1 + 4.1,
				yFloor,
				yFloor + 1.75,
				sz - 0.95,
				sz + 0.95,
				C_WHITE,
				"SmoothPlastic"
			)
		end
		-- Vanity Sink Counters + Mirrors on North & South Walls
		for vi, vz in ipairs({ -365.2, -327.8 }) do
			makeBox(
				specs,
				rF,
				"Restroom_Vanity_" .. vi,
				-21.5,
				-9.5,
				yFloor,
				yFloor + 2.75,
				vz - 1.1,
				vz + 1.1,
				C_BASALT,
				"Concrete"
			)
			for ki = 1, 3 do
				local sx = -19.8 + (ki - 1) * 4.2
				makeBox(
					specs,
					rF,
					string.format("Restroom_Sink_%d_%d", vi, ki),
					sx - 1.0,
					sx + 1.0,
					yFloor + 2.75,
					yFloor + 2.95,
					vz - 0.7,
					vz + 0.7,
					C_WHITE,
					"SmoothPlastic"
				)
				makeBox(
					specs,
					rF,
					string.format("Restroom_Faucet_%d_%d", vi, ki),
					sx - 0.18,
					sx + 0.18,
					yFloor + 2.95,
					yFloor + 3.65,
					vz - 0.18,
					vz + 0.18,
					C_CHROME,
					"Metal"
				)
			end
			local mz = if vi == 1 then rz1 + 0.98 else rz2 - 0.98
			makeBox(
				specs,
				rF,
				"Restroom_Mirror_" .. vi,
				-21.0,
				-10.0,
				yFloor + 4.0,
				yFloor + 7.0,
				mz - 0.08,
				mz + 0.08,
				{ 186, 224, 240 },
				"Glass",
				{ transparency = 0.2 }
			)
		end
		-- Wall Urinals & Privacy Dividers on North Men's Room East flank
		for ui = 1, 2 do
			local ux = -20.5 + (ui - 1) * 4.6
			makeBox(
				specs,
				rF,
				"Restroom_Urinal_" .. ui,
				ux - 0.85,
				ux + 0.85,
				yFloor + 1.4,
				yFloor + 3.8,
				-348.7,
				-346.9,
				C_WHITE,
				"SmoothPlastic"
			)
			makeBox(
				specs,
				rF,
				"Restroom_UrinalDiv_" .. ui,
				ux + 2.1,
				ux + 2.35,
				yFloor + 1.0,
				yFloor + 5.2,
				-349.6,
				-346.9,
				C_TIMBER_WARM,
				"Wood"
			)
		end
	end

	-- 2. KI-ỐT ĐỒ ĂN NHANH NHÌN XUYÊN TỪ NGOÀI VÀO (X=[-30.5..-4.5], Z=[-314..-281.5], overhang clear of CornerFlare!)
	do
		local kF = "Districts/Khu_Do_Thi_The_Thao_Nam/Kiosk_DoAnNhanh"
		local kx1, kx2, kz1, kz2 = -30.5, -4.5, -314.0, -281.5
		local yFloor = 3.25
		local yCounter = 5.45
		local yGlassTop = 9.45
		makeBox(specs, kF, "Kiosk_Plinth", kx1, kx2, 2.50, yFloor, kz1, kz2, C_PLINTH_STONE, "Concrete")
		-- Imperial brick-stone low perimeter base (below clear display glass!)
		makeBox(specs, kF, "Kiosk_BaseBrickW", kx1, kx1 + 0.85, yFloor, yCounter, kz1, kz2, C_CITADEL_BRICK, "Brick")
		makeBox(specs, kF, "Kiosk_BaseBrickE", kx2 - 0.85, kx2, yFloor, yCounter, kz1, kz2, C_CITADEL_BRICK, "Brick")
		makeBox(
			specs,
			kF,
			"Kiosk_BaseBrickS",
			kx1 + 0.85,
			kx2 - 0.85,
			yFloor,
			yCounter,
			kz2 - 0.85,
			kz2,
			C_CITADEL_BRICK,
			"Brick"
		)
		makeBox(specs, kF, "Kiosk_RearWallN", kx1, kx2, yFloor, yGlassTop, kz1, kz1 + 0.9, C_CITADEL_BRICK, "Brick")
		-- Corner Steel Mullions & Overhanging Pavilion Roof
		for ci, pt in ipairs({
			{ kx1 + 0.4, kz1 + 0.4 },
			{ kx2 - 0.4, kz1 + 0.4 },
			{ kx1 + 0.4, kz2 - 0.4 },
			{ kx2 - 0.4, kz2 - 0.4 },
		}) do
			makeBox(
				specs,
				kF,
				"Kiosk_CornerCol_" .. ci,
				pt[1] - 0.45,
				pt[1] + 0.45,
				yFloor,
				yGlassTop,
				pt[2] - 0.45,
				pt[2] + 0.45,
				C_STEEL_DARK,
				"Metal"
			)
		end
		-- Clear 3-sided Display Glazing (W, S, E) so fast food inside is clearly visible from outside!
		makeBox(
			specs,
			kF,
			"Kiosk_DisplayGlassW",
			kx1 + 0.2,
			kx1 + 0.45,
			yCounter,
			yGlassTop,
			kz1 + 0.9,
			kz2 - 0.9,
			C_GLASS_CLEAR,
			"Glass",
			{ transparency = 0.80 }
		)
		makeBox(
			specs,
			kF,
			"Kiosk_DisplayGlassE",
			kx2 - 0.45,
			kx2 - 0.2,
			yCounter,
			yGlassTop,
			kz1 + 0.9,
			kz2 - 0.9,
			C_GLASS_CLEAR,
			"Glass",
			{ transparency = 0.80 }
		)
		makeBox(
			specs,
			kF,
			"Kiosk_DisplayGlassS",
			kx1 + 0.9,
			kx2 - 0.9,
			yCounter,
			yGlassTop,
			kz2 - 0.45,
			kz2 - 0.2,
			C_GLASS_CLEAR,
			"Glass",
			{ transparency = 0.80 }
		)
		makeBox(
			specs,
			kF,
			"Kiosk_CanopyRoofBase",
			kx1 - 0.6,
			kx2 + 0.8,
			yGlassTop,
			yGlassTop + 0.5,
			kz1 - 0.6,
			kz2 + 0.6,
			C_STEEL_DARK,
			"Metal"
		)
		addNguyenModernRoof(specs, kF, "Kiosk_Roof", kx1 - 0.5, kx2 + 0.7, kz1 - 0.5, kz2 + 0.5, yGlassTop + 0.5, 2.2)

		-- Visible Interior Food Showcase Counter (U-shaped display trays on W/S/E + Illuminated Kitchen Backboard)
		makeBox(
			specs,
			kF,
			"Kiosk_InteriorGlow",
			-24.5,
			-10.5,
			yGlassTop - 0.35,
			yGlassTop - 0.05,
			-306.0,
			-287.5,
			{ 255, 232, 186 },
			"Neon",
			{ canCollide = false }
		)
		makeBox(
			specs,
			kF,
			"Kiosk_ShowCounterS",
			-27.5,
			-7.5,
			yFloor,
			yCounter + 0.25,
			-286.5,
			-283.0,
			C_IVORY,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			kF,
			"Kiosk_ShowCounterE",
			-9.5,
			-6.5,
			yFloor,
			yCounter + 0.25,
			-308.0,
			-286.5,
			C_IVORY,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			kF,
			"Kiosk_ShowCounterW",
			-28.5,
			-25.5,
			yFloor,
			yCounter + 0.25,
			-308.0,
			-286.5,
			C_IVORY,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			kF,
			"Kiosk_KitchenRangeN",
			-24.0,
			-10.5,
			yFloor,
			yCounter + 0.3,
			-312.2,
			-309.0,
			C_CHROME,
			"Metal"
		)
		-- Menu Board clearly readable facing South
		makeBox(
			specs,
			kF,
			"Kiosk_MenuBoard",
			-24.0,
			-10.5,
			yCounter + 1.6,
			yGlassTop - 0.6,
			-312.6,
			-312.2,
			{ 34, 38, 46 },
			"SmoothPlastic",
			{
				surfaceSign = {
					face = "Back",
					text = "KI-ỐT ĐỒ ĂN NHANH\nBurger • Pizza • Gà Rán • Nước",
					bgRGB = { 34, 38, 46 },
					textRGB = { 248, 224, 128 },
					canvasSize = { 512, 192 },
				},
			}
		)
		-- Fast-food showcase items inside clear vitrine (Burgers, Hotdogs/Bánh mì, Pizza Boxes, Drinks)
		for fi = 1, 5 do
			local fx = -26.0 + (fi - 1) * 4.2
			-- Burger Stack (South showcase)
			makeBox(
				specs,
				kF,
				"Kiosk_BurgerBunB_" .. fi,
				fx - 0.85,
				fx + 0.85,
				yCounter + 0.25,
				yCounter + 0.55,
				-285.6,
				-283.8,
				{ 214, 152, 74 },
				"SmoothPlastic",
				{ partShape = "Cylinder", cylAxis = "Y", canCollide = false }
			)
			makeBox(
				specs,
				kF,
				"Kiosk_BurgerPatty_" .. fi,
				fx - 0.90,
				fx + 0.90,
				yCounter + 0.55,
				yCounter + 0.80,
				-285.65,
				-283.75,
				{ 116, 62, 42 },
				"SmoothPlastic",
				{ partShape = "Cylinder", cylAxis = "Y", canCollide = false }
			)
			makeBox(
				specs,
				kF,
				"Kiosk_BurgerBunT_" .. fi,
				fx - 0.85,
				fx + 0.85,
				yCounter + 0.80,
				yCounter + 1.15,
				-285.6,
				-283.8,
				{ 226, 166, 86 },
				"SmoothPlastic",
				{ partShape = "Cylinder", cylAxis = "Y", canCollide = false }
			)
		end
		for ei = 1, 4 do
			local fz = -304.5 + (ei - 1) * 4.2
			-- Golden Pizza/Pastry Trays (East showcase facing walkway)
			makeBox(
				specs,
				kF,
				"Kiosk_PastryTray_" .. ei,
				-9.2,
				-7.0,
				yCounter + 0.25,
				yCounter + 0.45,
				fz - 1.2,
				fz + 1.2,
				C_CHROME,
				"Metal",
				{ canCollide = false }
			)
			makeBox(
				specs,
				kF,
				"Kiosk_PastryFood_" .. ei,
				-8.9,
				-7.3,
				yCounter + 0.45,
				yCounter + 1.05,
				fz - 0.9,
				fz + 0.9,
				if ei % 2 == 0 then { 224, 164, 58 } else { 196, 88, 52 },
				"SmoothPlastic",
				{ canCollide = false }
			)
			-- Drink Cups / Bottles (West showcase facing Gym)
			local dCol = if ei % 2 == 0 then { 216, 62, 68 } else { 72, 184, 224 }
			makeBox(
				specs,
				kF,
				"Kiosk_DrinkCup_" .. ei,
				-27.9,
				-26.3,
				yCounter + 0.25,
				yCounter + 1.55,
				fz - 0.75,
				fz + 0.75,
				dCol,
				"SmoothPlastic",
				{ partShape = "Cylinder", cylAxis = "Y", canCollide = false }
			)
		end
	end

	-- 3. LỐI ĐI THOÁNG MÁT & CÂY CỎ HOA LÁ DƯỚI NHÀ ĐỂ XE (Walkway_LoiDi & Landscaping_CayCoHoaLa)
	do
		local wF = "Districts/Khu_Do_Thi_The_Thao_Nam/Walkway_LoiDi"
		local gF = "Districts/Khu_Do_Thi_The_Thao_Nam/Landscaping_CayCoHoaLa"

		-- Shaded East Promenade below Nhà để xe (X=[-2..+8], Z=[-380..-275]) + spur to Crosswalk 4 & Courtyard
		makeBox(specs, wF, "Walk_EastMainPromenade", -2.0, 8.0, 2.50, 3.16, -380.0, -275.0, C_WALKWAY, "Concrete")
		makeBox(specs, wF, "Walk_EastPromCurbW", -2.35, -2.0, 2.50, 3.22, -380.0, -275.0, C_WALKWAY_EDGE, "Concrete")
		makeBox(specs, wF, "Walk_EastPromCurbE", 8.0, 8.35, 2.50, 3.22, -380.0, -275.0, C_WALKWAY_EDGE, "Concrete")

		-- Courtyard linking Nhà vệ sinh & Ki-ốt (Z=[-323..-317]) and South connecting strip
		makeBox(specs, wF, "Walk_ServiceMidCourtyard", -37.5, -2.0, 2.50, 3.16, -323.0, -317.0, C_WALKWAY, "Concrete")
		makeBox(specs, wF, "Walk_ServiceNorthLink", -38.0, -2.0, 2.50, 3.16, -378.0, -369.0, C_WALKWAY, "Concrete")
		-- Spur connecting East Main Promenade out East to Highway_075 Crosswalk 4 (Z=[-292..-284], X=[8..18.9])
		makeBox(specs, wF, "Walk_Crosswalk4Spur", 8.0, 18.9, 2.50, 3.16, -292.0, -284.0, C_WALKWAY, "Concrete")
		-- Spur linking Ki-ốt & Courtyard West cleanly onto Crosswalk 3 (Z=[-296..-288], X=[-38..-30.5])
		makeBox(specs, wF, "Walk_Crosswalk3Spur", -38.0, -30.5, 2.50, 3.16, -296.0, -288.0, C_WALKWAY, "Concrete")
		-- Walkway spine between Arena & Parking up through Zone 2 to Canal Bridge (X=[-66..-58], Z=[-461..-379])
		makeBox(specs, wF, "Walk_Zone2CenterSpine", -66.5, -57.5, 2.50, 3.16, -461.0, -378.5, C_WALKWAY, "Concrete")
		-- Gym perimeter accessible walkways (North <-> Arena crosswalk + West <-> Hospital crosswalk + East <-> Kiosk crosswalk)
		makeBox(specs, wF, "Walk_GymNorthLink", -125.5, -115.5, 2.50, 3.16, -334.6, -329.0, C_WALKWAY, "Concrete")
		makeBox(specs, wF, "Walk_GymWestLink", -176.0, -173.0, 2.50, 3.16, -312.0, -303.5, C_WALKWAY, "Concrete")
		makeBox(specs, wF, "Walk_GymEastLink", -89.5, -82.0, 2.50, 3.16, -296.0, -288.0, C_WALKWAY, "Concrete")

		-- Minimal airy modern-Nguyễn trellis shade arches along East Main Promenade (clear of Kiosk/Restroom roof eaves)
		for ti, tz in ipairs({ -364.0, -336.0, -306.0, -278.0 }) do
			makeBox(
				specs,
				wF,
				"Walk_TrellisPostW_" .. ti,
				-1.5,
				-0.9,
				3.16,
				10.2,
				tz - 0.35,
				tz + 0.35,
				C_STEEL_DARK,
				"Metal"
			)
			makeBox(
				specs,
				wF,
				"Walk_TrellisPostE_" .. ti,
				7.0,
				7.6,
				3.16,
				10.2,
				tz - 0.35,
				tz + 0.35,
				C_STEEL_DARK,
				"Metal"
			)
			makeBox(
				specs,
				wF,
				"Walk_TrellisBeam_" .. ti,
				-1.75,
				7.85,
				10.2,
				10.75,
				tz - 1.1,
				tz + 1.1,
				C_JADE_TILE,
				"Slate"
			)
			makeBox(
				specs,
				wF,
				"Walk_TrellisBronze_" .. ti,
				-1.85,
				7.95,
				10.75,
				11.0,
				tz - 0.3,
				tz + 0.3,
				C_BRONZE,
				"Metal"
			)
		end

		-- CÂY CỎ HOA LÁ BÊN CẠNH ĐƯỜNG ĐI DƯỚI NHÀ ĐỂ XE (X=[9.5..17.0], Z=[-378..-276] avoiding Z=[-292..-284] spur!)
		-- Ornamental Trees + Lush Green Shrubs + Flower Planters lining the East garden ribbon
		for gi, gz in ipairs({ -373.0, -352.0, -331.0, -304.0, -278.5 }) do
			addOrnamentalTree(specs, gF, "EastGarden_Tree_" .. gi, 13.4, gz, 2.50, 1.05, gi)
		end
		addFlowerBushCluster(specs, gF, "EastGarden_Flowers_1", 13.0, -362.5, 2.50, 12.0, 1)
		addFlowerBushCluster(specs, gF, "EastGarden_Flowers_2", 13.0, -341.5, 2.50, 12.0, 2)
		addFlowerBushCluster(specs, gF, "EastGarden_Flowers_3", 13.0, -317.5, 2.50, 18.0, 3)
		-- Accent flower strips framing the West edge of the East Promenade & service courtyard
		addFlowerBushCluster(specs, gF, "Courtyard_Flowers_N", -18.0, -324.4, 2.50, 2.2, 4)
		addFlowerBushCluster(specs, gF, "Courtyard_Flowers_S", -18.0, -315.6, 2.50, 2.2, 5)
		-- Two subtle shade trees framing specifically the Restroom/Kiosk North & South parking-side buffer
		addOrnamentalTree(specs, gF, "ServiceEntry_TreeN", -32.0, -374.5, 2.50, 0.90, 6)
		addOrnamentalTree(specs, gF, "ArenaWalk_TreeMid", -62.0, -420.0, 2.50, 0.95, 7)
	end
end

-- =========================================================================
-- 4 GROUNDED ZEBRA CROSSWALKS (Vạch qua đường đi bộ) matching sketch
-- =========================================================================
local function buildCrosswalks(): { CrosswalkSpec }
	return {
		{
			name = "Sec_CW_Sport_NW",
			segmentName = "Highway_Segment_055",
			axis = "EW",
			cx = -195.0,
			cz = -563.68,
			spanLength = 26.0,
			barCount = 6,
			rampA = {
				pos = { -211.53, 3.22, -563.68 },
				size = { 8.0, 0.45, 5.0 },
				ryDeg = -90, -- West footway slopes East toward road
				tactilePos = { -209.4, 3.03, -563.68 },
				tactileSize = { 0.65, 0.05, 7.7 },
			},
			rampB = {
				pos = { -178.47, 3.22, -563.68 },
				size = { 8.0, 0.45, 5.0 },
				ryDeg = 90, -- East footway slopes West toward road
				tactilePos = { -180.6, 3.03, -563.68 },
				tactileSize = { 0.65, 0.05, 7.7 },
			},
		},
		{
			name = "Sec_CW_Sport_ArenaGym",
			segmentName = "Highway_Segment_054",
			axis = "NS",
			cx = -120.5,
			cz = -356.68,
			spanLength = 32.0,
			barCount = 7,
			rampA = {
				pos = { -120.5, 3.22, -376.21 },
				size = { 10.0, 0.45, 5.0 },
				ryDeg = 180, -- North footway slopes South (+Z) toward road
				tactilePos = { -120.5, 3.03, -374.1 },
				tactileSize = { 9.7, 0.05, 0.65 },
			},
			rampB = {
				pos = { -120.5, 3.22, -337.15 },
				size = { 10.0, 0.45, 5.0 },
				ryDeg = 0, -- South footway slopes North (-Z) toward road
				tactilePos = { -120.5, 3.03, -339.2 },
				tactileSize = { 9.7, 0.05, 0.65 },
			},
		},
		{
			name = "Sec_CW_Sport_GymKiosk",
			segmentName = "Highway_Segment_066",
			axis = "EW",
			cx = -60.0,
			cz = -292.0,
			spanLength = 32.0,
			barCount = 7,
			rampA = {
				pos = { -79.53, 3.22, -292.0 },
				size = { 8.0, 0.45, 5.0 },
				ryDeg = -90,
				tactilePos = { -77.4, 3.03, -292.0 },
				tactileSize = { 0.65, 0.05, 7.7 },
			},
			rampB = {
				pos = { -40.47, 3.22, -292.0 },
				size = { 8.0, 0.45, 5.0 },
				ryDeg = 90,
				tactilePos = { -42.6, 3.03, -292.0 },
				tactileSize = { 0.65, 0.05, 7.7 },
			},
		},
		{
			name = "Sec_CW_Sport_EastDaiHoc",
			segmentName = "Highway_Segment_075",
			axis = "EW",
			cx = 38.0,
			cz = -288.0,
			spanLength = 26.0,
			barCount = 6,
			rampA = {
				pos = { 21.47, 3.22, -288.0 },
				size = { 8.0, 0.45, 5.0 },
				ryDeg = -90,
				tactilePos = { 23.6, 3.03, -288.0 },
				tactileSize = { 0.65, 0.05, 7.7 },
			},
			rampB = {
				pos = { 54.53, 3.22, -288.0 },
				size = { 8.0, 0.45, 5.0 },
				ryDeg = 90,
				tactilePos = { 52.4, 3.03, -288.0 },
				tactileSize = { 0.65, 0.05, 7.7 },
			},
		},
	}
end

function SportsDistrictBuilder.buildAll()
	local specs: { PartSpec } = {}
	buildZone1Courts(specs)
	buildZone2Arena(specs)
	buildZone2Parking(specs)
	buildZone3Gym(specs)
	buildZone3ServiceAndGarden(specs)
	local crosswalks = buildCrosswalks()
	return {
		specs = specs,
		crosswalks = crosswalks,
	}
end

return SportsDistrictBuilder
