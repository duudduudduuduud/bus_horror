--!strict
-- Pure modular exterior architecture builder for Ngoai_Giao_Doan ("Đại Sứ Quán / Trung Tâm Văn Hóa Pháp–Việt").
-- Blends French colonial Beaux-Arts architecture (ivory stucco, engaged cream limestone pilasters,
-- double-height colonnade porte-cochere with triangular pediment, tall dark-green louvered French windows,
-- wrought-iron balcony railings, and symmetrical courtyard wing massing) with traditional Vietnamese architecture
-- (stepped granite tam cap staircases with lotus-bud cheek walls, deep shaded veranda corridors,
-- carved teakwood eave console brackets, two-tier "mai chong diem" terracotta roofs with upturned corner
-- eaves "dau dao", clerestory lattice neck windows, ceramic ridge cresting, and corner belvedere pavilions).
-- Exterior architecture only — zero trees, hedges, streetlamps, fences, vehicles, or extra clutter.

export type Pt2D = { number }

export type PartSpec = {
	name: string,
	folder: string,
	shapeKind: "Box" | "Wedge",
	partShape: ("Block" | "Ball" | "Cylinder")?,
	pos: { number },
	size: { number },
	rotDeg: { number }?,
	cframeMatrix: { number }?,
	colorRGB: { number },
	material: string,
	canCollide: boolean,
	canTouch: boolean?,
	canQuery: boolean?,
	castShadow: boolean?,
	transparency: number?,
	tags: { string }?,
	attributes: { [string]: any }?,
	tierGroup: string,
	yRange: { number },
	zRange: { number },
	polyXY: { Pt2D },
	polyXZ: { Pt2D },
}

export type BoxOpts = {
	partShape: ("Block" | "Ball" | "Cylinder")?,
	canCollide: boolean?,
	canQuery: boolean?,
	canTouch: boolean?,
	castShadow: boolean?,
	transparency: number?,
	tags: { string }?,
	attributes: { [string]: any }?,
	tierGroup: string?,
}

local EmbassyBuilder = {}

-- District frame: origin at center of Ngoai_Giao_Doan footprint TopY = 2.90,
-- rotated +90 deg around Y so local +Z faces East (+X world, Highway_Segment_061 & SignBoard)
-- and local +X faces North (-Z world).
local ORIGIN_X = -428.0
local ORIGIN_Y = 2.9
local ORIGIN_Z = 13.0

local EXT_FOLDER = "Districts/Ngoai_Giao_Doan/EmbassyExterior"
local BASE_TAGS = { "BH_District", "BH_EmbassyExterior" }

-- Exposed RoofLabel anchor: sits flush at World Y = 23.00 on the flat West Reception Hall terrace deck,
-- bounded strictly in World X = [-462.0 .. -428.0], Z = [-14.0 .. +40.0] with >= 1.5 studs clear margin
-- around East Main Hall crown (X >= -426.5), N/S Cultural Wings (Z <= -16.0 or Z >= +42.0), and West coping.
EmbassyBuilder.ROOF_LABEL_SPEC = {
	cx = -445.0,
	bottomY = 23.0,
	cz = 13.0,
	size = { 34.0, 54.0 },
}

-- Blended French Colonial + Vietnamese Traditional Indochine Palette
local PALETTE = {
	IVORY_WALL = { 242, 234, 218 },
	CREAM_TRIM = { 248, 242, 228 },
	SANDSTONE = { 222, 198, 156 },
	PLINTH_GRANITE = { 154, 148, 138 },
	STEP_STONE = { 188, 182, 170 },
	SHUTTER_GREEN = { 34, 78, 64 },
	TEAK_WOOD = { 96, 54, 34 },
	BRONZE_IRON = { 44, 48, 54 },
	TILE_TERRACOTTA = { 172, 66, 46 },
	TILE_EAVE = { 134, 48, 34 },
	RIDGE_CREAM = { 236, 220, 192 },
	TERRACE_SLATE = { 104, 88, 78 },
	GOLD_ACCENT = { 232, 186, 56 },
	CREST_CRIMSON = { 184, 36, 36 },
}

-- Proper right-handed rotation (+90 deg Y):
-- worldX = ORIGIN_X + lz, worldZ = ORIGIN_Z - lx
local function toWorldXZ(lx: number, lz: number): (number, number)
	return ORIGIN_X + lz, ORIGIN_Z - lx
end

local function aabbWorldPoly(minX: number, maxX: number, minZ: number, maxZ: number): { Pt2D }
	return {
		{ minX, minZ },
		{ maxX, minZ },
		{ maxX, maxZ },
		{ minX, maxZ },
	}
end

local function circleWorldPoly(cx: number, cz: number, r: number, sides: number?): { Pt2D }
	local n = sides or 16
	local pts: { Pt2D } = {}
	for i = 1, n do
		local a = (i - 1) * (2 * math.pi / n)
		table.insert(pts, { cx + math.cos(a) * r, cz + math.sin(a) * r })
	end
	return pts
end

-- Adds an axis-aligned local box mapped cleanly to an unrotated world AABB.
-- World X spans [ORIGIN_X + minLZ .. ORIGIN_X + maxLZ]; World Z spans [ORIGIN_Z - maxLX .. ORIGIN_Z - minLX].
local function addLocalBox(
	parts: { PartSpec },
	name: string,
	lx1: number,
	lx2: number,
	ly1: number,
	ly2: number,
	lz1: number,
	lz2: number,
	colorRGB: { number },
	material: string,
	opts: BoxOpts?
)
	local minLX, maxLX = math.min(lx1, lx2), math.max(lx1, lx2)
	local minLY, maxLY = math.min(ly1, ly2), math.max(ly1, ly2)
	local minLZ, maxLZ = math.min(lz1, lz2), math.max(lz1, lz2)
	local sxL = maxLX - minLX
	local syL = maxLY - minLY
	local szL = maxLZ - minLZ
	if sxL < 0.04 or syL < 0.04 or szL < 0.04 then
		return
	end

	local minWX, maxWX = ORIGIN_X + minLZ, ORIGIN_X + maxLZ
	local minWZ, maxWZ = ORIGIN_Z - maxLX, ORIGIN_Z - minLX
	local minWY, maxWY = ORIGIN_Y + minLY, ORIGIN_Y + maxLY
	local wx, wy, wz = (minWX + maxWX) * 0.5, (minWY + maxWY) * 0.5, (minWZ + maxWZ) * 0.5
	local shape = if opts and opts.partShape ~= nil then opts.partShape else nil
	local rotDeg: { number }? = nil
	local sizeVec: { number } = { szL, syL, sxL }
	if shape == "Cylinder" then
		rotDeg = { 0, 0, 90 }
		sizeVec = { syL, math.min(szL, sxL), math.min(szL, sxL) }
	end

	table.insert(parts, {
		name = name,
		folder = EXT_FOLDER,
		shapeKind = "Box",
		partShape = shape,
		pos = { wx, wy, wz },
		size = sizeVec,
		rotDeg = rotDeg,
		colorRGB = colorRGB,
		material = material,
		canCollide = if opts and opts.canCollide ~= nil then opts.canCollide else true,
		canTouch = if opts and opts.canTouch ~= nil then opts.canTouch else true,
		canQuery = if opts and opts.canQuery ~= nil then opts.canQuery else true,
		castShadow = if opts and opts.castShadow ~= nil then opts.castShadow else true,
		transparency = if opts and opts.transparency ~= nil then opts.transparency else 0,
		tags = (opts and opts.tags) or BASE_TAGS,
		attributes = opts and opts.attributes or nil,
		tierGroup = (opts and opts.tierGroup) or "DistrictMass",
		yRange = { minWY, maxWY },
		zRange = { minWZ, maxWZ },
		polyXY = {
			{ minWX, minWY },
			{ maxWX, minWY },
			{ maxWX, maxWY },
			{ minWX, maxWY },
		},
		polyXZ = if shape == "Cylinder" or shape == "Ball"
			then circleWorldPoly(wx, wz, math.min(szL, sxL) * 0.5, 16)
			else aabbWorldPoly(minWX, maxWX, minWZ, maxWZ),
	})
end

-- Adds a Y-yawed local Box or WedgePart around local (lcx, lcz).
-- localYawRad = 0 puts part +X toward local +X (-Z world) and part +Z toward local +Z (+X world).
local function addLocalOriented(
	parts: { PartSpec },
	name: string,
	shapeKind: "Box" | "Wedge",
	lcx: number,
	lcz: number,
	wLocal: number,
	dLocal: number,
	ly1: number,
	ly2: number,
	localYawRad: number,
	colorRGB: { number },
	material: string,
	opts: BoxOpts?
)
	local minLY, maxLY = math.min(ly1, ly2), math.max(ly1, ly2)
	local sy = maxLY - minLY
	if wLocal < 0.04 or dLocal < 0.04 or sy < 0.04 then
		return
	end

	local ca, sa = math.cos(localYawRad), math.sin(localYawRad)
	local rwx, rwz = -sa, -ca
	local bwx, bwz = ca, -sa
	local wx, wz = toWorldXZ(lcx, lcz)
	local minWY, maxWY = ORIGIN_Y + minLY, ORIGIN_Y + maxLY
	local wy = (minWY + maxWY) * 0.5

	local matrix12 = {
		wx,
		wy,
		wz,
		rwx,
		0,
		bwx,
		0,
		1,
		0,
		rwz,
		0,
		bwz,
	}

	local hw, hd = wLocal * 0.5, dLocal * 0.5
	local polyXZ: { Pt2D } = {
		{ wx - hw * rwx - hd * bwx, wz - hw * rwz - hd * bwz },
		{ wx + hw * rwx - hd * bwx, wz + hw * rwz - hd * bwz },
		{ wx + hw * rwx + hd * bwx, wz + hw * rwz + hd * bwz },
		{ wx - hw * rwx + hd * bwx, wz - hw * rwz + hd * bwz },
	}
	local minWX, maxWX = polyXZ[1][1], polyXZ[1][1]
	local minWZ, maxWZ = polyXZ[1][2], polyXZ[1][2]
	for k = 2, 4 do
		minWX = math.min(minWX, polyXZ[k][1])
		maxWX = math.max(maxWX, polyXZ[k][1])
		minWZ = math.min(minWZ, polyXZ[k][2])
		maxWZ = math.max(maxWZ, polyXZ[k][2])
	end

	table.insert(parts, {
		name = name,
		folder = EXT_FOLDER,
		shapeKind = shapeKind,
		partShape = if shapeKind == "Box" and opts then opts.partShape else nil,
		pos = { wx, wy, wz },
		size = { wLocal, sy, dLocal },
		cframeMatrix = matrix12,
		colorRGB = colorRGB,
		material = material,
		canCollide = if opts and opts.canCollide ~= nil then opts.canCollide else true,
		canTouch = if opts and opts.canTouch ~= nil then opts.canTouch else true,
		canQuery = if opts and opts.canQuery ~= nil then opts.canQuery else true,
		castShadow = if opts and opts.castShadow ~= nil then opts.castShadow else true,
		transparency = if opts and opts.transparency ~= nil then opts.transparency else 0,
		tags = (opts and opts.tags) or BASE_TAGS,
		attributes = opts and opts.attributes or nil,
		tierGroup = (opts and opts.tierGroup) or "DistrictMass",
		yRange = { minWY, maxWY },
		zRange = { minWZ, maxWZ },
		polyXY = {
			{ minWX, minWY },
			{ maxWX, minWY },
			{ maxWX, maxWY },
			{ minWX, maxWY },
		},
		polyXZ = polyXZ,
	})
end

-- Adds a non-overlapping WedgePart in local (lx, lz) oriented to cardinal high sides:
-- "LE" (+Z_local = East front), "LW" (-Z_local = West), "LN" (+X_local = North), "LS" (-X_local = South).
local function addLocalWedge(
	parts: { PartSpec },
	name: string,
	lx1: number,
	lx2: number,
	ly1: number,
	ly2: number,
	lz1: number,
	lz2: number,
	highSide: "LN" | "LS" | "LW" | "LE",
	colorRGB: { number },
	material: string,
	opts: BoxOpts?
)
	local minLX, maxLX = math.min(lx1, lx2), math.max(lx1, lx2)
	local minLZ, maxLZ = math.min(lz1, lz2), math.max(lz1, lz2)
	local sxL = maxLX - minLX
	local szL = maxLZ - minLZ
	local lcx = (minLX + maxLX) * 0.5
	local lcz = (minLZ + maxLZ) * 0.5
	local yaw = 0.0
	local w, d = sxL, szL
	if highSide == "LE" then
		yaw = 0.0
		w, d = sxL, szL
	elseif highSide == "LW" then
		yaw = math.pi
		w, d = sxL, szL
	elseif highSide == "LN" then
		yaw = math.pi * 0.5
		w, d = szL, sxL
	else -- "LS"
		yaw = -math.pi * 0.5
		w, d = szL, sxL
	end
	addLocalOriented(parts, name, "Wedge", lcx, lcz, w, d, ly1, ly2, yaw, colorRGB, material, opts)
end

-- French-Vietnamese window assembly: dark-green shuttered glass + cream keystone/lintel + sandstone sill + teak frame trim.
local function addIndochineWindow(
	parts: { PartSpec },
	name: string,
	face: "LE" | "LW" | "LN" | "LS",
	centerAlong: number,
	faceCoord: number,
	bottomY: number,
	width: number,
	height: number,
	hasBalconyRail: boolean
)
	local depth = 0.30
	local out = 0.06
	local insetTop = bottomY + height
	local hw = width * 0.5
	if face == "LE" or face == "LW" then
		local dir = if face == "LE" then 1 else -1
		local z1 = faceCoord + dir * out
		local z2 = z1 + dir * depth
		addLocalBox(
			parts,
			name .. "_Glass",
			centerAlong - hw,
			centerAlong + hw,
			bottomY + 0.28,
			insetTop - 0.30,
			z1,
			z2,
			PALETTE.SHUTTER_GREEN,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Sill",
			centerAlong - hw - 0.25,
			centerAlong + hw + 0.25,
			bottomY,
			bottomY + 0.26,
			faceCoord + dir * 0.04,
			z2 + dir * 0.16,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Pediment",
			centerAlong - hw - 0.22,
			centerAlong + hw + 0.22,
			insetTop - 0.28,
			insetTop + 0.20,
			faceCoord + dir * 0.04,
			z2 + dir * 0.14,
			PALETTE.SANDSTONE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Mullion",
			centerAlong - 0.12,
			centerAlong + 0.12,
			bottomY + 0.28,
			insetTop - 0.30,
			z2,
			z2 + dir * 0.12,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		if hasBalconyRail then
			addLocalBox(
				parts,
				name .. "_JulietteRail",
				centerAlong - hw - 0.15,
				centerAlong + hw + 0.15,
				bottomY + 0.28,
				bottomY + 1.35,
				z2 + dir * 0.14,
				z2 + dir * 0.34,
				PALETTE.BRONZE_IRON,
				"Metal"
			)
		end
	else
		local dir = if face == "LN" then 1 else -1
		local x1 = faceCoord + dir * out
		local x2 = x1 + dir * depth
		addLocalBox(
			parts,
			name .. "_Glass",
			x1,
			x2,
			bottomY + 0.28,
			insetTop - 0.30,
			centerAlong - hw,
			centerAlong + hw,
			PALETTE.SHUTTER_GREEN,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Sill",
			faceCoord + dir * 0.04,
			x2 + dir * 0.16,
			bottomY,
			bottomY + 0.26,
			centerAlong - hw - 0.25,
			centerAlong + hw + 0.25,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Pediment",
			faceCoord + dir * 0.04,
			x2 + dir * 0.14,
			insetTop - 0.28,
			insetTop + 0.20,
			centerAlong - hw - 0.22,
			centerAlong + hw + 0.22,
			PALETTE.SANDSTONE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Mullion",
			x2,
			x2 + dir * 0.12,
			bottomY + 0.28,
			insetTop - 0.30,
			centerAlong - 0.12,
			centerAlong + 0.12,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		if hasBalconyRail then
			addLocalBox(
				parts,
				name .. "_JulietteRail",
				x2 + dir * 0.14,
				x2 + dir * 0.34,
				bottomY + 0.28,
				bottomY + 1.35,
				centerAlong - hw - 0.15,
				centerAlong + hw + 0.15,
				PALETTE.BRONZE_IRON,
				"Metal"
			)
		end
	end
end

-- Traditional Vietnamese roof with swept flared overhang, corner "dau dao" finials,
-- teakwood eave console brackets ("con son"), and ceramic ridge cresting.
-- Builds strictly inside [lx1..lx2] x [lz1..lz2] with zero SAT overlaps.
local function addVietnameseHipRoof(
	parts: { PartSpec },
	prefix: string,
	lx1: number,
	lx2: number,
	lz1: number,
	lz2: number,
	eaveY: number,
	peakY: number,
	inset: number,
	bracketStep: number?,
	notches: {
		eCenter: number?,
		wCenter: number?,
		nCenter: number?,
		sCenter: number?,
		halfW: number?,
	}?,
	skipRidge: boolean?
)
	local minLX, maxLX = math.min(lx1, lx2), math.max(lx1, lx2)
	local minLZ, maxLZ = math.min(lz1, lz2), math.max(lz1, lz2)
	local midX1, midX2 = minLX + inset, maxLX - inset
	local midZ1, midZ2 = minLZ + inset, maxLZ - inset

	-- Eave dark-teak fascia collar + under-eave console brackets ("ke hien / con son")
	addLocalBox(
		parts,
		prefix .. "_EaveFascia",
		minLX + 0.4,
		maxLX - 0.4,
		eaveY - 0.55,
		eaveY - 0.02,
		minLZ + 0.4,
		maxLZ - 0.4,
		PALETTE.TEAK_WOOD,
		"Wood"
	)
	local step = bracketStep or 5.5
	local spanX = maxLX - minLX
	local spanZ = maxLZ - minLZ
	local countX = math.max(2, math.floor((spanX - 4.0) / step))
	for i = 0, countX do
		local bx = minLX + 2.0 + (spanX - 4.0) * (i / countX)
		addLocalBox(
			parts,
			string.format("%s_BrkE_%d", prefix, i + 1),
			bx - 0.24,
			bx + 0.24,
			eaveY - 1.15,
			eaveY - 0.57,
			maxLZ - 1.4,
			maxLZ - 0.45,
			PALETTE.TEAK_WOOD,
			"Wood"
		)
		addLocalBox(
			parts,
			string.format("%s_BrkW_%d", prefix, i + 1),
			bx - 0.24,
			bx + 0.24,
			eaveY - 1.15,
			eaveY - 0.57,
			minLZ + 0.45,
			minLZ + 1.4,
			PALETTE.TEAK_WOOD,
			"Wood"
		)
	end
	local countZ = math.max(2, math.floor((spanZ - 4.0) / step))
	for j = 0, countZ do
		local bz = minLZ + 2.0 + (spanZ - 4.0) * (j / countZ)
		addLocalBox(
			parts,
			string.format("%s_BrkN_%d", prefix, j + 1),
			maxLX - 1.4,
			maxLX - 0.45,
			eaveY - 1.15,
			eaveY - 0.57,
			bz - 0.24,
			bz + 0.24,
			PALETTE.TEAK_WOOD,
			"Wood"
		)
		addLocalBox(
			parts,
			string.format("%s_BrkS_%d", prefix, j + 1),
			minLX + 0.45,
			minLX + 1.4,
			eaveY - 1.15,
			eaveY - 0.57,
			bz - 0.24,
			bz + 0.24,
			PALETTE.TEAK_WOOD,
			"Wood"
		)
	end

	-- Core upper roof deck & sculpted cream-terracotta ridge beam ("bo noc")
	addLocalBox(parts, prefix .. "_Deck", midX1, midX2, eaveY, peakY, midZ1, midZ2, PALETTE.TILE_EAVE, "Slate")
	if not skipRidge then
		if (midX2 - midX1) >= (midZ2 - midZ1) then
			local rMidZ = (midZ1 + midZ2) * 0.5
			addLocalBox(
				parts,
				prefix .. "_Ridge",
				midX1 + 0.3,
				midX2 - 0.3,
				peakY + 0.02,
				peakY + 0.85,
				rMidZ - 0.42,
				rMidZ + 0.42,
				PALETTE.RIDGE_CREAM,
				"SmoothPlastic"
			)
			addLocalBox(
				parts,
				prefix .. "_FinialN",
				midX2 - 1.1,
				midX2 - 0.3,
				peakY + 0.87,
				peakY + 1.75,
				rMidZ - 0.40,
				rMidZ + 0.40,
				PALETTE.GOLD_ACCENT,
				"Metal"
			)
			addLocalBox(
				parts,
				prefix .. "_FinialS",
				midX1 + 0.3,
				midX1 + 1.1,
				peakY + 0.87,
				peakY + 1.75,
				rMidZ - 0.40,
				rMidZ + 0.40,
				PALETTE.GOLD_ACCENT,
				"Metal"
			)
		else
			local rMidX = (midX1 + midX2) * 0.5
			addLocalBox(
				parts,
				prefix .. "_Ridge",
				rMidX - 0.42,
				rMidX + 0.42,
				peakY + 0.02,
				peakY + 0.85,
				midZ1 + 0.3,
				midZ2 - 0.3,
				PALETTE.RIDGE_CREAM,
				"SmoothPlastic"
			)
			addLocalBox(
				parts,
				prefix .. "_FinialE",
				rMidX - 0.40,
				rMidX + 0.40,
				peakY + 0.87,
				peakY + 1.75,
				midZ2 - 1.1,
				midZ2 - 0.3,
				PALETTE.GOLD_ACCENT,
				"Metal"
			)
			addLocalBox(
				parts,
				prefix .. "_FinialW",
				rMidX - 0.40,
				rMidX + 0.40,
				peakY + 0.87,
				peakY + 1.75,
				midZ1 + 0.3,
				midZ1 + 1.1,
				PALETTE.GOLD_ACCENT,
				"Metal"
			)
		end
	end

	-- 4 sloped Vietnamese terracotta planes cleanly notched for French-Indochine dormers if present
	local hwN = (notches and notches.halfW) or 2.35
	local function addNotchedSlope(
		slopeName: string,
		spanA: number,
		spanB: number,
		center: number?,
		isXSpan: boolean,
		perpA: number,
		perpB: number,
		highSide: "LN" | "LS" | "LW" | "LE"
	)
		local spans = if center ~= nil
			then { { spanA, center - hwN }, { center + hwN, spanB } }
			else { { spanA, spanB } }
		for idx, seg in spans do
			if seg[2] - seg[1] > 0.1 then
				local sfx = if #spans > 1 then "_" .. tostring(idx) else ""
				if isXSpan then
					addLocalWedge(
						parts,
						prefix .. "_" .. slopeName .. sfx,
						seg[1],
						seg[2],
						eaveY,
						peakY,
						perpA,
						perpB,
						highSide,
						PALETTE.TILE_TERRACOTTA,
						"Slate"
					)
				else
					addLocalWedge(
						parts,
						prefix .. "_" .. slopeName .. sfx,
						perpA,
						perpB,
						eaveY,
						peakY,
						seg[1],
						seg[2],
						highSide,
						PALETTE.TILE_TERRACOTTA,
						"Slate"
					)
				end
			end
		end
	end

	addNotchedSlope("SlopeE", midX1, midX2, notches and notches.eCenter or nil, true, midZ2, maxLZ, "LW")
	addNotchedSlope("SlopeW", midX1, midX2, notches and notches.wCenter or nil, true, minLZ, midZ1, "LE")
	addNotchedSlope("SlopeN", midZ1, midZ2, notches and notches.nCenter or nil, false, midX2, maxLX, "LS")
	addNotchedSlope("SlopeS", midZ1, midZ2, notches and notches.sCenter or nil, false, minLX, midX1, "LN")

	-- 4 Corner stepped hip tiles + upturned Vietnamese "dau dao" curved corner eave horns!
	local corners = {
		{ tag = "NE", cx = maxLX - inset * 0.5, cz = maxLZ - inset * 0.5, sx = 1, sz = 1 },
		{ tag = "NW", cx = maxLX - inset * 0.5, cz = minLZ + inset * 0.5, sx = 1, sz = -1 },
		{ tag = "SE", cx = minLX + inset * 0.5, cz = maxLZ - inset * 0.5, sx = -1, sz = 1 },
		{ tag = "SW", cx = minLX + inset * 0.5, cz = minLZ + inset * 0.5, sx = -1, sz = -1 },
	}
	local stepH = (peakY - eaveY) / 4
	local scales = { 1.0, 0.76, 0.52, 0.28 }
	for _, c in corners do
		for sIdx = 1, 4 do
			local hs = inset * 0.5 * scales[sIdx]
			local yA = eaveY + (sIdx - 1) * stepH
			local yB = eaveY + sIdx * stepH
			addLocalBox(
				parts,
				string.format("%s_Corner_%s_%d", prefix, c.tag, sIdx),
				c.cx - hs,
				c.cx + hs,
				yA,
				yB,
				c.cz - hs,
				c.cz + hs,
				PALETTE.TILE_EAVE,
				"Slate"
			)
		end
		-- Upturned "dau dao" ceramic horn crest at extreme outer eave corner (strictly outside Corner_2!)
		local tipX = if c.sx > 0 then maxLX - 0.22 else minLX + 0.22
		local tipZ = if c.sz > 0 then maxLZ - 0.22 else minLZ + 0.22
		addLocalBox(
			parts,
			string.format("%s_DauDao_%s", prefix, c.tag),
			tipX - 0.20,
			tipX + 0.20,
			eaveY + stepH + 0.02,
			eaveY + stepH + 0.90,
			tipZ - 0.20,
			tipZ + 0.20,
			PALETTE.RIDGE_CREAM,
			"SmoothPlastic"
		)
	end
end

-- Classical French-Indochine Gable Dormer seated in a notched Vietnamese terracotta slope.
local function addFrenchDormer(
	parts: { PartSpec },
	name: string,
	face: "LN" | "LS",
	centerAlong: number,
	anchorPerp: number,
	baseY: number,
	width: number,
	height: number
)
	local hw = width * 0.5
	local dir = if face == "LN" then 1 else -1
	local xBack = anchorPerp - dir * 1.3
	local xFront = anchorPerp + dir * 1.7
	local midY = baseY + height - 1.05
	addLocalBox(
		parts,
		name .. "_Body",
		xBack,
		xFront,
		baseY,
		midY,
		centerAlong - hw,
		centerAlong + hw,
		PALETTE.IVORY_WALL,
		"SmoothPlastic"
	)
	addLocalBox(
		parts,
		name .. "_Glass",
		xFront,
		xFront + dir * 0.22,
		baseY + 0.30,
		midY - 0.22,
		centerAlong - hw + 0.55,
		centerAlong + hw - 0.55,
		PALETTE.SHUTTER_GREEN,
		"SmoothPlastic"
	)
	addLocalBox(
		parts,
		name .. "_Lintel",
		xBack,
		xFront + dir * 0.26,
		midY,
		midY + 0.30,
		centerAlong - hw - 0.22,
		centerAlong + hw + 0.22,
		PALETTE.CREAM_TRIM,
		"SmoothPlastic"
	)
	addLocalWedge(
		parts,
		name .. "_GableE",
		xBack,
		xFront + dir * 0.20,
		midY + 0.30,
		baseY + height,
		centerAlong,
		centerAlong + hw + 0.18,
		"LW",
		PALETTE.TILE_TERRACOTTA,
		"Slate"
	)
	addLocalWedge(
		parts,
		name .. "_GableW",
		xBack,
		xFront + dir * 0.20,
		midY + 0.30,
		baseY + height,
		centerAlong - hw - 0.18,
		centerAlong,
		"LE",
		PALETTE.TILE_TERRACOTTA,
		"Slate"
	)
end

-- 1. Builds the East Grand Diplomatic Porte-Cochere, Tam Cap Steps, Main Hall & Two-Tier "Mai Chong Diem" Crown.
local function buildCentralEmbassyHall(parts: { PartSpec })
	-- Base granite plinth under Main Hall (|lx| <= 28.8, lz = +1.5 .. +28.6)
	addLocalBox(parts, "MainHallPlinth", -28.8, 28.8, 0.0, 2.4, 1.5, 28.6, PALETTE.PLINTH_GRANITE, "Slate")
	-- East Porte-Cochere stone terrace (|lx| <= 12.6, lz = +28.62 .. +35.0)
	addLocalBox(parts, "PorteCochereDeck", -12.6, 12.6, 0.0, 2.4, 28.62, 35.0, PALETTE.PLINTH_GRANITE, "Slate")

	-- Vietnamese Ceremonial Granite "Tam Cap" Steps facing East Main Avenue (|lx| <= 9.8, lz = +35.02 .. +38.8)
	for s = 1, 5 do
		local yTop = s * 0.48
		local zFront = 38.8 - (s - 1) * 0.75
		addLocalBox(
			parts,
			string.format("EastTamCapStep_%d", s),
			-9.6,
			9.6,
			yTop - 0.48,
			yTop,
			zFront - 0.75,
			zFront,
			PALETTE.STEP_STONE,
			"Slate"
		)
	end
	-- Stepped lotus-bud cheek walls flanking the ceremonial East stairs (|lx| = 9.7 .. 11.4)
	for _, side in { -1, 1 } do
		local tag = if side > 0 then "N" else "S"
		addLocalBox(
			parts,
			"StairCheekWall_" .. tag,
			side * 9.7,
			side * 11.4,
			0.0,
			2.8,
			35.02,
			38.7,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"StairLotusNewel_" .. tag,
			side * 9.6,
			side * 11.5,
			2.82,
			3.75,
			37.1,
			38.8,
			PALETTE.SANDSTONE,
			"SmoothPlastic"
		)
	end

	-- Main Embassy Hall 2-story recessed body (creates shaded Indochine colonnade gallery along East face!)
	addLocalBox(parts, "MainHallBody", -28.6, 28.6, 2.42, 18.8, 1.5, 25.8, PALETTE.IVORY_WALL, "SmoothPlastic")
	-- Sandstone ground-to-upper belt course strictly behind Porte-Cochere (|lx| <= 12.68)
	addLocalBox(parts, "MainHallBelt", -12.68, 12.68, 10.2, 10.75, 25.81, 26.25, PALETTE.SANDSTONE, "SmoothPlastic")
	-- Second-floor shaded gallery balcony slab + wrought-iron railing along East front (|lx| = 12.8 .. 28.6)
	for _, side in { -1, 1 } do
		local tag = if side > 0 then "N" else "S"
		addLocalBox(
			parts,
			"EastGalleryBalconySlab_" .. tag,
			side * 12.7,
			side * 28.6,
			10.0,
			10.65,
			25.81,
			28.5,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"EastGalleryIronRail_" .. tag,
			side * 12.7,
			side * 28.6,
			10.67,
			11.95,
			27.95,
			28.45,
			PALETTE.BRONZE_IRON,
			"Metal"
		)
	end

	-- East Shaded Gallery Veranda Piers (ground) + Round Upper Columns (|lx| = 16.5 .. 27.6, lz = +27.3)
	for _, side in { -1, 1 } do
		local tag = if side > 0 then "N" else "S"
		for cIdx, lxOff in { 16.8, 22.0, 27.2 } do
			local cx = side * lxOff
			addLocalBox(
				parts,
				string.format("EastVerandaPier_%s_%d", tag, cIdx),
				cx - 0.65,
				cx + 0.65,
				2.42,
				9.98,
				26.6,
				27.9,
				PALETTE.CREAM_TRIM,
				"SmoothPlastic"
			)
			addLocalBox(
				parts,
				string.format("EastVerandaCol_%s_%d", tag, cIdx),
				cx - 0.55,
				cx + 0.55,
				11.97,
				18.78,
				26.6,
				27.7,
				PALETTE.CREAM_TRIM,
				"SmoothPlastic",
				{ partShape = "Cylinder" }
			)
		end
		-- Flanking dark-green French shuttered windows along recessed Main Hall facade
		for wIdx, lxOff in { 19.4, 24.6 } do
			local wx = side * lxOff
			addIndochineWindow(
				parts,
				string.format("MainHallWin1_%s_%d", tag, wIdx),
				"LE",
				wx,
				25.8,
				3.8,
				2.3,
				4.9,
				false
			)
			addIndochineWindow(
				parts,
				string.format("MainHallWin2_%s_%d", tag, wIdx),
				"LE",
				wx,
				25.8,
				12.0,
				2.3,
				5.1,
				false
			)
		end
	end

	-- Grand Triple Ceremonial Teakwood Doors & Transoms behind Porte-Cochere (lz = +25.81 .. +26.4)
	addLocalBox(parts, "CenterPortalSurround", -9.2, 9.2, 2.42, 9.8, 25.81, 26.25, PALETTE.CREAM_TRIM, "SmoothPlastic")
	for dIdx, dx in { -5.8, 0.0, 5.8 } do
		local dw = if dIdx == 2 then 3.8 else 2.6
		addLocalBox(
			parts,
			string.format("DiplomaticTeakDoor_%d", dIdx),
			dx - dw * 0.5,
			dx + dw * 0.5,
			2.42,
			8.1,
			26.26,
			26.55,
			PALETTE.TEAK_WOOD,
			"WoodPlanks"
		)
		-- Circular/framed Vietnamese gold-lattice transom above doors
		addLocalBox(
			parts,
			string.format("PortalTransom_%d", dIdx),
			dx - dw * 0.45,
			dx + dw * 0.45,
			8.25,
			9.45,
			26.26,
			26.52,
			PALETTE.SHUTTER_GREEN,
			"SmoothPlastic"
		)
	end
	-- Second-floor Grand Diplomatic Ballroom French doors behind Porte-Cochere (strictly below PorticoSoffit 16.27!)
	for dIdx, dx in { -5.8, 0.0, 5.8 } do
		addIndochineWindow(parts, string.format("GrandGalleryDoor2_%d", dIdx), "LE", dx, 25.8, 10.8, 2.8, 5.1, true)
	end

	-- Monumental Double-Height French Porte-Cochere Colonnade (6 Columns at lz = +33.6, ly = 2.42 .. 16.4)
	local porticoCols = { -11.4, -9.2, -4.4, 4.4, 9.2, 11.4 }
	for idx, cx in porticoCols do
		addLocalBox(
			parts,
			string.format("PorticoColBase_%d", idx),
			cx - 0.9,
			cx + 0.9,
			2.42,
			3.25,
			32.7,
			34.5,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			string.format("PorticoColShaft_%d", idx),
			cx - 0.72,
			cx + 0.72,
			3.27,
			15.25,
			32.88,
			34.32,
			PALETTE.IVORY_WALL,
			"SmoothPlastic",
			{ partShape = "Cylinder" }
		)
		addLocalBox(
			parts,
			string.format("PorticoColCap_%d", idx),
			cx - 0.95,
			cx + 0.95,
			15.27,
			16.25,
			32.65,
			34.55,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
	end
	-- Porte-Cochere Entablature, Soffit Ceiling & Projecting French Triangular Pediment with Diplomatic Emblem
	addLocalBox(parts, "PorticoSoffit", -12.6, 12.6, 16.27, 17.4, 28.62, 34.7, PALETTE.CREAM_TRIM, "SmoothPlastic")
	addLocalBox(parts, "PorticoFrieze", -12.6, 12.6, 17.42, 18.75, 28.62, 34.6, PALETTE.SANDSTONE, "SmoothPlastic")
	addLocalBox(parts, "PorticoCornice", -13.0, 13.0, 18.77, 19.65, 28.62, 35.1, PALETTE.CREAM_TRIM, "SmoothPlastic")
	-- French classical triangular pediment crowning East Porte-Cochere (`ly = 19.67 .. 22.8`)
	addLocalWedge(
		parts,
		"PorticoPedimentN",
		0.02,
		12.6,
		19.67,
		22.6,
		31.6,
		34.9,
		"LS",
		PALETTE.TILE_TERRACOTTA,
		"Slate"
	)
	addLocalWedge(
		parts,
		"PorticoPedimentS",
		-12.6,
		-0.02,
		19.67,
		22.6,
		31.6,
		34.9,
		"LN",
		PALETTE.TILE_TERRACOTTA,
		"Slate"
	)
	addLocalBox(parts, "PorticoPedimentCrest", -0.6, 0.6, 22.62, 23.4, 31.6, 35.0, PALETTE.GOLD_ACCENT, "Metal")
	-- Diplomatic Crest Shield on center frieze front (strictly lz >= 35.12 clear of PorticoCornice!)
	addLocalBox(parts, "EmbassyCrestRing", -1.4, 1.4, 17.0, 19.5, 35.12, 35.38, PALETTE.GOLD_ACCENT, "Metal")
	addLocalBox(
		parts,
		"EmbassyCrestField",
		-1.0,
		1.0,
		17.35,
		19.15,
		35.40,
		35.62,
		PALETTE.CREST_CRIMSON,
		"SmoothPlastic"
	)

	-- Main Hall Crown Cornice (`ly = 18.82 .. 19.75`)
	addLocalBox(parts, "MainHallCornice", -28.9, 28.9, 18.82, 19.75, 1.4, 28.6, PALETTE.CREAM_TRIM, "SmoothPlastic")

	-- TWO-TIER VIETNAMESE "MAI CHONG DIEM" TERRACOTTA CROWN (`ly = 19.77 .. 34.6`)
	-- Lower Tier flared roof (|lx| <= 28.8, lz = +1.5 .. +30.5 -> brackets 19.77..20.35 cleanly above Cornice!)
	addVietnameseHipRoof(parts, "MainLowerRoof", -28.8, 28.8, 1.5, 30.5, 20.92, 24.4, 5.2, 5.8, nil, true)
	-- Clerestory Neck ("Tang Co Diem", |lx| <= 21.5, lz = +6.5 .. +23.8, ly = 24.42 .. 27.6)
	addLocalBox(parts, "MainClerestoryBody", -21.5, 21.5, 24.42, 27.6, 6.5, 23.8, PALETTE.IVORY_WALL, "SmoothPlastic")
	for _, wx in { -15.5, -8.0, 0.0, 8.0, 15.5 } do
		addLocalBox(
			parts,
			string.format("ClerestoryLatticeE_%.0f", wx + 20),
			wx - 2.4,
			wx + 2.4,
			25.0,
			27.0,
			23.81,
			24.1,
			PALETTE.TEAK_WOOD,
			"Wood"
		)
		addLocalBox(
			parts,
			string.format("ClerestoryLatticeW_%.0f", wx + 20),
			wx - 2.4,
			wx + 2.4,
			25.0,
			27.0,
			6.2,
			6.49,
			PALETTE.TEAK_WOOD,
			"Wood"
		)
	end
	-- Upper Main Swept Vietnamese Roof ("Mai Thuong Diem", |lx| <= 23.6, lz = +4.4 .. +25.9, ly = 27.62 .. 34.0)
	addVietnameseHipRoof(parts, "MainUpperRoof", -23.6, 23.6, 4.4, 25.9, 28.78, 34.0, 5.0, 4.8, nil, false)
end

-- 2. Builds Symmetrical North & South Cultural Wings + Twin Front Corner Belvedere Towers (|lx| = 29.0 .. 51.5).
local function buildCulturalWingsAndBelvederes(parts: { PartSpec })
	for _, side in { -1, 1 } do
		local tag = if side > 0 then "N" else "S"
		local outerFace: "LN" | "LS" = if side > 0 then "LN" else "LS"

		-- A) Front Corner Two-Tier Belvedere Pavilion ("Lau Vong Canh", |lx| = 30.0 .. 50.8, lz = +14.6 .. +32.4)
		addLocalBox(
			parts,
			"BelvederePlinth_" .. tag,
			side * 30.0,
			side * 50.8,
			0.0,
			2.4,
			14.6,
			32.4,
			PALETTE.PLINTH_GRANITE,
			"Slate"
		)
		addLocalBox(
			parts,
			"BelvedereBody_" .. tag,
			side * 30.2,
			side * 50.6,
			2.42,
			22.4,
			14.8,
			32.2,
			PALETTE.IVORY_WALL,
			"SmoothPlastic"
		)
		for bNum, rng in { { 10.0, 10.65 }, { 17.2, 17.85 } } do
			addLocalBox(
				parts,
				string.format("BelvedereBeltE%d_%s", bNum, tag),
				side * 30.2,
				side * 50.6,
				rng[1],
				rng[2],
				32.21,
				32.55,
				PALETTE.SANDSTONE,
				"SmoothPlastic"
			)
			addLocalBox(
				parts,
				string.format("BelvedereBeltOut%d_%s", bNum, tag),
				side * 50.61,
				side * 50.95,
				rng[1],
				rng[2],
				14.8,
				32.2,
				PALETTE.SANDSTONE,
				"SmoothPlastic"
			)
		end
		addLocalBox(
			parts,
			"BelvedereCornice_" .. tag,
			side * 29.8,
			side * 51.2,
			22.42,
			23.3,
			14.4,
			32.8,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		-- Corner pilasters on East & Outer Belvedere faces (3 tiers cleanly split around belts)
		for pIdx, lxOff in { 31.5, 40.4, 49.3 } do
			local px = side * lxOff
			for tIdx, rng in { { 2.45, 9.98 }, { 10.67, 17.18 }, { 17.87, 22.38 } } do
				addLocalBox(
					parts,
					string.format("BelvPilasterE_%s_%d_%d", tag, pIdx, tIdx),
					px - 0.6,
					px + 0.6,
					rng[1],
					rng[2],
					32.21,
					32.62,
					PALETTE.CREAM_TRIM,
					"SmoothPlastic"
				)
			end
		end
		-- 3 tiers of French green-shuttered windows on East avenue front + Outer flank
		for bIdx, lxOff in { 35.8, 44.8 } do
			local wx = side * lxOff
			for tIdx, fy in { 3.8, 11.4, 18.4 } do
				local wh = if tIdx == 3 then 3.5 else 4.9
				addIndochineWindow(
					parts,
					string.format("BelvWinE_%s_%d_%d", tag, bIdx, tIdx),
					"LE",
					wx,
					32.2,
					fy,
					2.4,
					wh,
					tIdx == 2
				)
			end
		end
		for bIdx, wz in { 19.6, 27.4 } do
			for tIdx, fy in { 3.8, 11.4, 18.4 } do
				local wh = if tIdx == 3 then 3.5 else 4.9
				addIndochineWindow(
					parts,
					string.format("BelvWinOut_%s_%d_%d", tag, bIdx, tIdx),
					outerFace,
					wz,
					side * 50.6,
					fy,
					2.4,
					wh,
					tIdx == 2
				)
			end
		end
		-- Two-tier Vietnamese Terracotta Pavilion Roof atop Belvedere (`ly = 23.32 .. 33.0`)
		addVietnameseHipRoof(
			parts,
			"BelvRoofLow_" .. tag,
			side * 29.6,
			side * 51.4,
			14.0,
			33.2,
			24.48,
			26.8,
			4.0,
			4.6,
			nil,
			true
		)
		addLocalBox(
			parts,
			"BelvClerestory_" .. tag,
			side * 33.8,
			side * 47.0,
			26.82,
			28.8,
			17.8,
			29.2,
			PALETTE.IVORY_WALL,
			"SmoothPlastic"
		)
		addVietnameseHipRoof(
			parts,
			"BelvRoofTop_" .. tag,
			side * 32.6,
			side * 48.2,
			16.6,
			30.4,
			29.98,
			33.0,
			3.8,
			4.2,
			nil,
			false
		)

		-- B) Long Cultural Gallery Wing (|lx| = 29.0 .. 50.6, lz = -35.5 .. +13.9, ly = 0.0 .. 19.4 + Terracotta Roof 19.4 .. 26.2)
		-- Note: lz <= +13.9 leaves 0.1..0.5 stud clean expansion gap from Belvedere at lz >= 14.0!
		addLocalBox(
			parts,
			"WingPlinth_" .. tag,
			side * 29.0,
			side * 50.8,
			0.0,
			2.4,
			-35.5,
			13.9,
			PALETTE.PLINTH_GRANITE,
			"Slate"
		)
		addLocalBox(
			parts,
			"WingBody_" .. tag,
			side * 29.0,
			side * 50.4,
			2.42,
			18.4,
			-35.5,
			13.9,
			PALETTE.IVORY_WALL,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"WingBeltOut_" .. tag,
			side * 50.41,
			side * 50.75,
			10.0,
			10.65,
			-35.5,
			13.9,
			PALETTE.SANDSTONE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"WingBeltW_" .. tag,
			side * 29.0,
			side * 50.4,
			10.0,
			10.65,
			-35.85,
			-35.51,
			PALETTE.SANDSTONE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"WingCornice_" .. tag,
			side * 29.0,
			side * 51.0,
			18.42,
			19.4,
			-36.0,
			13.9,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)

		-- Outer North/South French Colonial Arcade Windows & Pilasters along Cultural Wing (6 bays)
		local wingPilastersZ = { -34.2, -26.2, -18.2, -10.2, -2.2, 5.8, 12.8 }
		for pIdx, pz in wingPilastersZ do
			for tIdx, rng in { { 2.45, 9.98 }, { 10.67, 18.38 } } do
				addLocalBox(
					parts,
					string.format("WingOutPilaster_%s_%d_%d", tag, pIdx, tIdx),
					side * 50.41,
					side * 50.82,
					rng[1],
					rng[2],
					pz - 0.55,
					pz + 0.55,
					PALETTE.CREAM_TRIM,
					"SmoothPlastic"
				)
			end
		end
		local wingWinZ = { -30.2, -22.2, -14.2, -6.2, 1.8, 9.3 }
		for wIdx, wz in wingWinZ do
			-- Omit South ground bay 3 (wz = -14.2) if South cultural door sits there!
			if not (side < 0 and wIdx == 3) then
				addIndochineWindow(
					parts,
					string.format("WingOutWin1_%s_%d", tag, wIdx),
					outerFace,
					wz,
					side * 50.4,
					3.8,
					2.5,
					4.9,
					false
				)
			end
			addIndochineWindow(
				parts,
				string.format("WingOutWin2_%s_%d", tag, wIdx),
				outerFace,
				wz,
				side * 50.4,
				11.8,
				2.5,
				5.0,
				true
			)
		end

		-- South Cultural Side Entry Portico & Steps facing Highway_Segment_063 (side = -1, wz = -14.2)
		if side < 0 then
			addLocalBox(
				parts,
				"SouthDoorFrame",
				-50.85,
				-50.41,
				2.42,
				8.6,
				-16.8,
				-11.6,
				PALETTE.CREAM_TRIM,
				"SmoothPlastic"
			)
			addLocalBox(
				parts,
				"SouthTeakDoors",
				-51.1,
				-50.86,
				2.42,
				7.8,
				-16.2,
				-12.2,
				PALETTE.TEAK_WOOD,
				"WoodPlanks"
			)
			for s = 1, 4 do
				local yTop = s * 0.60
				local xStep = -54.0 + (s - 1) * 0.78
				addLocalBox(
					parts,
					string.format("SouthSideStep_%d", s),
					xStep - 0.78,
					xStep,
					yTop - 0.60,
					yTop,
					-18.0,
					-10.4,
					PALETTE.STEP_STONE,
					"Slate"
				)
			end
		end

		-- Swept Vietnamese Terracotta Hip Roof atop Cultural Wing notched cleanly for 2 French-Indochine Dormers
		local roofNotch: any = { halfW = 2.35 }
		if side > 0 then
			roofNotch.nCenter = -10.2
		else
			roofNotch.sCenter = -10.2
		end
		addVietnameseHipRoof(
			parts,
			"WingRoof_" .. tag,
			side * 29.0,
			side * 51.0,
			-35.8,
			13.8,
			20.58,
			26.2,
			4.4,
			5.6,
			roofNotch,
			false
		)
		addFrenchDormer(parts, "WingDormer_" .. tag, outerFace, -10.2, side * 48.1, 20.58, 4.0, 4.2)

		-- West rear gable facade windows of each Cultural Wing (lz = -35.5)
		for bIdx, lxOff in { 35.0, 44.5 } do
			local wx = side * lxOff
			addIndochineWindow(
				parts,
				string.format("WingRearWin1_%s_%d", tag, bIdx),
				"LW",
				wx,
				-35.5,
				3.8,
				2.3,
				4.9,
				false
			)
			addIndochineWindow(
				parts,
				string.format("WingRearWin2_%s_%d", tag, bIdx),
				"LW",
				wx,
				-35.5,
				11.8,
				2.3,
				5.0,
				false
			)
		end
	end
end

-- 3. Builds the West Formal Reception Terrace Hall (lz = -35.5 .. +1.3, |lx| <= 28.8) cradling RoofLabel at World Y = 23.00.
local function buildWestTerraceHall(parts: { PartSpec })
	addLocalBox(parts, "WestTerracePlinth", -28.8, 28.8, 0.0, 2.4, -35.5, 1.3, PALETTE.PLINTH_GRANITE, "Slate")
	addLocalBox(parts, "WestTerraceBody", -28.8, 28.8, 2.42, 19.3, -35.5, 1.3, PALETTE.IVORY_WALL, "SmoothPlastic")
	-- Flat Terracotta-Slate Roof Terrace Deck cleanly finishing at ly = 20.10 (World TopY = 23.00!)
	addLocalBox(parts, "WestTerraceRoofDeck", -28.8, 28.8, 19.32, 20.1, -35.5, 1.3, PALETTE.TERRACE_SLATE, "Slate")

	-- West facade cornice, belt course (flush <= -35.78 clear of WestCanopyCol!) & coping
	addLocalBox(parts, "WestTerraceBelt", -28.8, 28.8, 10.0, 10.65, -35.78, -35.51, PALETTE.SANDSTONE, "SmoothPlastic")
	addLocalBox(
		parts,
		"WestTerraceCornice",
		-28.8,
		28.8,
		18.4,
		19.3,
		-36.2,
		-35.51,
		PALETTE.CREAM_TRIM,
		"SmoothPlastic"
	)
	addLocalBox(
		parts,
		"WestTerraceCoping",
		-28.8,
		28.8,
		20.12,
		21.35,
		-35.5,
		-34.55,
		PALETTE.CREAM_TRIM,
		"SmoothPlastic"
	)

	-- Symmetrical West Formal Entry Steps & Portico Doors facing West Courtyard
	for s = 1, 4 do
		local yTop = s * 0.60
		local zStep = -38.6 + (s - 1) * 0.76
		addLocalBox(
			parts,
			string.format("WestRearStep_%d", s),
			-8.0,
			8.0,
			yTop - 0.60,
			yTop,
			zStep - 0.76,
			zStep,
			PALETTE.STEP_STONE,
			"Slate"
		)
	end
	addLocalBox(parts, "WestPorticoFloor", -9.4, 9.4, 0.0, 2.4, -36.3, -35.51, PALETTE.PLINTH_GRANITE, "Slate")
	addLocalBox(parts, "WestRearDoor", -2.8, 2.8, 2.42, 8.2, -35.82, -35.51, PALETTE.TEAK_WOOD, "WoodPlanks")
	addLocalBox(parts, "WestCanopy", -9.6, 9.6, 15.8, 17.0, -37.2, -35.51, PALETTE.CREAM_TRIM, "SmoothPlastic")
	for _, px in { -8.2, -3.5, 3.5, 8.2 } do
		addLocalBox(
			parts,
			string.format("WestCanopyCol_%.0f", px + 15),
			px - 0.55,
			px + 0.55,
			2.42,
			15.78,
			-36.9,
			-35.8,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic",
			{ partShape = "Cylinder" }
		)
	end

	-- Flanking French windows across West facade
	for bIdx, wx in { -23.5, -17.0, -11.5, 11.5, 17.0, 23.5 } do
		addIndochineWindow(parts, string.format("WestWin1_%d", bIdx), "LW", wx, -35.5, 3.8, 2.3, 4.9, false)
		addIndochineWindow(parts, string.format("WestWin2_%d", bIdx), "LW", wx, -35.5, 11.8, 2.3, 5.0, false)
	end
end

function EmbassyBuilder.build(): { PartSpec }
	local parts: { PartSpec } = {}
	buildCentralEmbassyHall(parts)
	buildCulturalWingsAndBelvederes(parts)
	buildWestTerraceHall(parts)
	return parts
end

return EmbassyBuilder
