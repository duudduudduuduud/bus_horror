--!strict
-- Pure modular exterior architecture builder for Co_Quan_Tu_Phap.
-- Blends Indochine Palais de Justice (ochre walls, cream trim, dentils, green louvered shutters,
-- sweeping double front staircases, gabled Mansard dormers, Quoc huy emblem, roof apex flagpole)
-- with monumental neoclassical Supreme Court rotunda architecture (pale cream limestone colonnade,
-- projecting semicircular portico, tall cylindrical upper tower drum with pilasters & window bays,
-- stepped classical saucer dome, and projecting Mansard corner end pavilions).
-- Exterior architecture only — zero trees, streetlamps, vehicles, fences, or extra clutter.

export type Pt2D = { number }
export type Rect2D = { minX: number, maxX: number, minZ: number, maxZ: number }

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

local JusticeExteriorBuilder = {}

-- District frame: origin at center of Co_Quan_Tu_Phap footprint TopY = 2.90,
-- rotated -90 deg around Y so local +Z faces West (-X world, main avenue) and local +X faces North (-Z world).
local ORIGIN_X = -460.0
local ORIGIN_Y = 2.9
local ORIGIN_Z = -130.0

local EXT_FOLDER = "Districts/Co_Quan_Tu_Phap/JusticeExterior"
local BASE_TAGS = { "BH_District", "BH_JusticeExterior" }

-- Exposed RoofLabel anchor: sits flush at World Y = 30.00 on the flat East courtyard roof deck,
-- bounded strictly in World X = [-465 .. -419], Z = [-155 .. -105] with >= 1 stud clear margin
-- around the tall West Rotunda Tower (X <= -466.5), N/S Mansard wings (|Z + 130| >= 26), and East coping.
JusticeExteriorBuilder.ROOF_LABEL_SPEC = {
	cx = -442.0,
	bottomY = 30.0,
	cz = -130.0,
	size = { 46.0, 50.0 },
}

-- Blended Indochine + Neoclassical Courthouse Palette
local PALETTE = {
	OCHRE = { 223, 177, 108 },
	OCHRE_DEEP = { 198, 148, 82 },
	LIMESTONE = { 239, 230, 213 },
	CREAM_TRIM = { 246, 240, 224 },
	PLINTH_STONE = { 166, 154, 138 },
	STEP_STONE = { 198, 188, 172 },
	SHUTTER_GREEN = { 30, 77, 69 },
	GLASS_DARK = { 28, 48, 52 },
	DOOR_BRONZE = { 92, 46, 28 },
	SLATE_ROOF = { 62, 72, 88 },
	DECK_SLATE = { 76, 84, 96 },
	COPPER_TRIM = { 94, 106, 120 },
	CREST_RED = { 196, 34, 34 },
	GOLD_EMBLEM = { 238, 192, 54 },
	STEEL_MAST = { 214, 218, 224 },
}

local function toWorldXZ(lx: number, lz: number): (number, number)
	return ORIGIN_X - lz, ORIGIN_Z - lx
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
-- Note: world X spans [ORIGIN_X - lz2 .. ORIGIN_X - lz1], world Z spans [ORIGIN_Z - lx2 .. ORIGIN_Z - lx1].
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

	local minWX, maxWX = ORIGIN_X - maxLZ, ORIGIN_X - minLZ
	local minWZ, maxWZ = ORIGIN_Z - maxLX, ORIGIN_Z - minLX
	local minWY, maxWY = ORIGIN_Y + minLY, ORIGIN_Y + maxLY
	local wx, wy, wz = (minWX + maxWX) * 0.5, (minWY + maxWY) * 0.5, (minWZ + maxWZ) * 0.5
	local shape = if opts and opts.partShape ~= nil then opts.partShape else nil
	local rotDeg: { number }? = nil
	local sizeVec: { number } = { szL, syL, sxL }
	if shape == "Cylinder" then
		-- Upright Roblox Cylinder requires axis along local X, rotated +90 around Z.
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

-- Adds a Y-yawed local box (or horizontal WedgePart when shapeKind="Wedge") around local (lcx, lcz).
-- In local frame: localYawRad rotates part +X by (cos a, -sin a) and +Z by (sin a, cos a) in (lx, lz).
-- For WedgePart, its high edge is +Z of the part (`B`), i.e., `localYawRad = 0` slopes up toward +Z_local (West).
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

	-- Compute local unit axes R (+X_part) and B (+Z_part) in local (lx, lz), then map into world (wx, wz).
	local ca, sa = math.cos(localYawRad), math.sin(localYawRad)
	-- Local (lx, lz) -> World (wx, wz) = (-lz, -lx) up to origin translation.
	local rwx, rwz = sa, -ca
	local bwx, bwz = -ca, -sa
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

-- Adds a non-overlapping WedgePart in local (lx, lz) oriented to one of the 4 cardinal local high sides.
-- +X_local = "LN" (North), -X_local = "LS" (South), +Z_local = "LW" (West front), -Z_local = "LE" (East rear).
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
	if highSide == "LW" then
		yaw = 0.0
		w, d = sxL, szL
	elseif highSide == "LE" then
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

-- Adds a non-overlapping radial arc ring built from n segments between [degStart .. degEnd]
-- around (cxL, czL). Angle 0 points along +Z_local (West front), +angle tilts toward +X_local (North).
-- Chord width is sized conservatively at rInner - 0.04 so adjacent ring segments NEVER overlap in SAT.
local function addArcRing(
	parts: { PartSpec },
	prefix: string,
	cxL: number,
	czL: number,
	rInner: number,
	rOuter: number,
	ly1: number,
	ly2: number,
	degStart: number,
	degEnd: number,
	segments: number,
	colorRGB: { number },
	material: string,
	opts: BoxOpts?,
	skipPredicate: ((number) -> boolean)?
)
	local radialT = rOuter - rInner
	local rMid = (rInner + rOuter) * 0.5
	local totalRad = math.rad(degEnd - degStart)
	local stepRad = totalRad / segments
	local halfTan = math.tan(math.abs(stepRad) * 0.5)
	local chordW = math.max(0.2, 2.0 * rInner * halfTan - 0.05)

	for i = 1, segments do
		if skipPredicate ~= nil and skipPredicate(i) then
			continue
		end
		local theta = math.rad(degStart) + (i - 0.5) * stepRad
		local ux, uz = math.sin(theta), math.cos(theta)
		local scx = cxL + ux * rMid
		local scz = czL + uz * rMid
		addLocalOriented(
			parts,
			string.format("%s_%02d", prefix, i),
			"Box",
			scx,
			scz,
			chordW,
			radialT,
			ly1,
			ly2,
			theta,
			colorRGB,
			material,
			opts
		)
	end
end

-- Emits a clean window assembly (green shuttered glass inset + cream sill & lintel) along a cardinal local wall face.
local function addWallWindow(
	parts: { PartSpec },
	name: string,
	face: "LW" | "LE" | "LN" | "LS",
	centerCoord: number,
	faceCoord: number,
	bottomY: number,
	width: number,
	height: number,
	includeMullion: boolean
)
	local depth = 0.32
	local out = 0.08
	local insetTop = bottomY + height
	if face == "LW" or face == "LE" then
		local dir = if face == "LW" then 1 else -1
		local z1 = faceCoord + dir * out
		local z2 = z1 + dir * depth
		local hw = width * 0.5
		addLocalBox(
			parts,
			name .. "_Glass",
			centerCoord - hw,
			centerCoord + hw,
			bottomY + 0.25,
			insetTop - 0.25,
			z1,
			z2,
			PALETTE.SHUTTER_GREEN,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Sill",
			centerCoord - hw - 0.2,
			centerCoord + hw + 0.2,
			bottomY,
			bottomY + 0.25,
			faceCoord + dir * 0.05,
			z2 + dir * 0.14,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Lintel",
			centerCoord - hw - 0.15,
			centerCoord + hw + 0.15,
			insetTop - 0.25,
			insetTop + 0.15,
			faceCoord + dir * 0.05,
			z2 + dir * 0.10,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		if includeMullion then
			local mZ1 = z2
			local mZ2 = mZ1 + dir * 0.12
			addLocalBox(
				parts,
				name .. "_MullionV",
				centerCoord - 0.14,
				centerCoord + 0.14,
				bottomY + 0.25,
				insetTop - 0.25,
				mZ1,
				mZ2,
				PALETTE.CREAM_TRIM,
				"SmoothPlastic"
			)
		end
	else
		local dir = if face == "LN" then 1 else -1
		local x1 = faceCoord + dir * out
		local x2 = x1 + dir * depth
		local hw = width * 0.5
		addLocalBox(
			parts,
			name .. "_Glass",
			x1,
			x2,
			bottomY + 0.25,
			insetTop - 0.25,
			centerCoord - hw,
			centerCoord + hw,
			PALETTE.SHUTTER_GREEN,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Sill",
			faceCoord + dir * 0.05,
			x2 + dir * 0.14,
			bottomY,
			bottomY + 0.25,
			centerCoord - hw - 0.2,
			centerCoord + hw + 0.2,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Lintel",
			faceCoord + dir * 0.05,
			x2 + dir * 0.10,
			insetTop - 0.25,
			insetTop + 0.15,
			centerCoord - hw - 0.15,
			centerCoord + hw + 0.15,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		if includeMullion then
			local mX1 = x2
			local mX2 = mX1 + dir * 0.12
			addLocalBox(
				parts,
				name .. "_MullionV",
				mX1,
				mX2,
				bottomY + 0.25,
				insetTop - 0.25,
				centerCoord - 0.14,
				centerCoord + 0.14,
				PALETTE.CREAM_TRIM,
				"SmoothPlastic"
			)
		end
	end
end

-- Emits a clean classical pedimented Mansard dormer facing along face ("LW", "LE", "LN", "LS").
local function addPedimentDormer(
	parts: { PartSpec },
	name: string,
	face: "LW" | "LE" | "LN" | "LS",
	centerAlong: number,
	anchorPerp: number,
	baseY: number,
	width: number,
	height: number
)
	local hw = width * 0.5
	local boxDepth = 3.2
	local midY = baseY + height - 1.15
	if face == "LW" or face == "LE" then
		local dir = if face == "LW" then 1 else -1
		local zBack = anchorPerp - dir * 1.4
		local zFront = anchorPerp + dir * (boxDepth - 1.4)
		addLocalBox(
			parts,
			name .. "_Body",
			centerAlong - hw,
			centerAlong + hw,
			baseY,
			midY,
			zBack,
			zFront,
			PALETTE.LIMESTONE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Window",
			centerAlong - hw + 0.55,
			centerAlong + hw - 0.55,
			baseY + 0.35,
			midY - 0.25,
			zFront,
			zFront + dir * 0.22,
			PALETTE.SHUTTER_GREEN,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_PedimentLintel",
			centerAlong - hw - 0.25,
			centerAlong + hw + 0.25,
			midY,
			midY + 0.32,
			zBack,
			zFront + dir * 0.28,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalWedge(
			parts,
			name .. "_GableN",
			centerAlong,
			centerAlong + hw + 0.2,
			midY + 0.32,
			baseY + height,
			zBack,
			zFront + dir * 0.2,
			"LS",
			PALETTE.SLATE_ROOF,
			"Slate"
		)
		addLocalWedge(
			parts,
			name .. "_GableS",
			centerAlong - hw - 0.2,
			centerAlong,
			midY + 0.32,
			baseY + height,
			zBack,
			zFront + dir * 0.2,
			"LN",
			PALETTE.SLATE_ROOF,
			"Slate"
		)
	else
		local dir = if face == "LN" then 1 else -1
		local xBack = anchorPerp - dir * 1.4
		local xFront = anchorPerp + dir * (boxDepth - 1.4)
		addLocalBox(
			parts,
			name .. "_Body",
			xBack,
			xFront,
			baseY,
			midY,
			centerAlong - hw,
			centerAlong + hw,
			PALETTE.LIMESTONE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_Window",
			xFront,
			xFront + dir * 0.22,
			baseY + 0.35,
			midY - 0.25,
			centerAlong - hw + 0.55,
			centerAlong + hw - 0.55,
			PALETTE.SHUTTER_GREEN,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			name .. "_PedimentLintel",
			xBack,
			xFront + dir * 0.28,
			midY,
			midY + 0.32,
			centerAlong - hw - 0.25,
			centerAlong + hw + 0.25,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalWedge(
			parts,
			name .. "_GableW",
			xBack,
			xFront + dir * 0.2,
			midY + 0.32,
			baseY + height,
			centerAlong,
			centerAlong + hw + 0.2,
			"LE",
			PALETTE.SLATE_ROOF,
			"Slate"
		)
		addLocalWedge(
			parts,
			name .. "_GableE",
			xBack,
			xFront + dir * 0.2,
			midY + 0.32,
			baseY + height,
			centerAlong - hw - 0.2,
			centerAlong,
			"LW",
			PALETTE.SLATE_ROOF,
			"Slate"
		)
	end
end

-- Emits a clean non-overlapping 4-sided hip Mansard roof with corner pyramid hips and optional dormer slope notches.
local function addMansardHipRoof(
	parts: { PartSpec },
	prefix: string,
	lx1: number,
	lx2: number,
	lz1: number,
	lz2: number,
	bottomY: number,
	topY: number,
	inset: number,
	notches: {
		wCenter: number?,
		eCenter: number?,
		nCenter: number?,
		sCenter: number?,
		halfW: number?,
	}?
)
	local minLX, maxLX = math.min(lx1, lx2), math.max(lx1, lx2)
	local minLZ, maxLZ = math.min(lz1, lz2), math.max(lz1, lz2)
	local midX1, midX2 = minLX + inset, maxLX - inset
	local midZ1, midZ2 = minLZ + inset, maxLZ - inset

	-- Core Mansard plateau deck
	addLocalBox(parts, prefix .. "_Deck", midX1, midX2, bottomY, topY, midZ1, midZ2, PALETTE.DECK_SLATE, "Slate")
	addLocalBox(
		parts,
		prefix .. "_RidgeTrim",
		midX1 + 0.5,
		midX2 - 0.5,
		topY + 0.02,
		topY + 0.45,
		midZ1 + 0.5,
		midZ2 - 0.5,
		PALETTE.COPPER_TRIM,
		"Metal"
	)

	local hwN = (notches and notches.halfW) or 2.4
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
						bottomY,
						topY,
						perpA,
						perpB,
						highSide,
						PALETTE.SLATE_ROOF,
						"Slate"
					)
				else
					addLocalWedge(
						parts,
						prefix .. "_" .. slopeName .. sfx,
						perpA,
						perpB,
						bottomY,
						topY,
						seg[1],
						seg[2],
						highSide,
						PALETTE.SLATE_ROOF,
						"Slate"
					)
				end
			end
		end
	end

	addNotchedSlope("SlopeW", midX1, midX2, notches and notches.wCenter or nil, true, midZ2, maxLZ, "LE")
	addNotchedSlope("SlopeE", midX1, midX2, notches and notches.eCenter or nil, true, minLZ, midZ1, "LW")
	addNotchedSlope("SlopeN", midZ1, midZ2, notches and notches.nCenter or nil, false, midX2, maxLX, "LS")
	addNotchedSlope("SlopeS", midZ1, midZ2, notches and notches.sCenter or nil, false, minLX, midX1, "LN")

	-- 4 Corner stepped hip tiles strictly occupying the 4 corner inset boxes
	local corners = {
		{ tag = "NW", cx = maxLX - inset * 0.5, cz = maxLZ - inset * 0.5 },
		{ tag = "NE", cx = maxLX - inset * 0.5, cz = minLZ + inset * 0.5 },
		{ tag = "SW", cx = minLX + inset * 0.5, cz = maxLZ - inset * 0.5 },
		{ tag = "SE", cx = minLX + inset * 0.5, cz = minLZ + inset * 0.5 },
	}
	local hTotal = topY - bottomY
	local stepH = hTotal / 4
	local scales = { 1.0, 0.76, 0.52, 0.28 }
	for _, c in corners do
		for sIdx = 1, 4 do
			local hs = inset * 0.5 * scales[sIdx]
			local yA = bottomY + (sIdx - 1) * stepH
			local yB = bottomY + sIdx * stepH
			addLocalBox(
				parts,
				string.format("%s_Corner_%s_%d", prefix, c.tag, sIdx),
				c.cx - hs,
				c.cx + hs,
				yA,
				yB,
				c.cz - hs,
				c.cz + hs,
				PALETTE.SLATE_ROOF,
				"Slate"
			)
		end
	end
end

-- Builds the central forecourt, center ground portal, and Image 1's symmetrical double ceremonial staircases.
local function buildDoubleStairForecourt(parts: { PartSpec })
	-- Front wide center granite steps rising cleanly to ground portal apron
	for s = 1, 4 do
		local yTop = s * 0.40
		local zFront = 57.5 - (s - 1) * 1.4
		addLocalBox(
			parts,
			string.format("CenterForeStep_%d", s),
			-8.5,
			8.5,
			yTop - 0.40,
			yTop,
			zFront - 1.4,
			zFront,
			PALETTE.STEP_STONE,
			"Slate"
		)
	end
	-- Center ground terrace & recessed archway threshold (lx = -8.6 .. +8.6, lz = 43.2 .. 48.2, clear of ColPier_03/06!)
	addLocalBox(parts, "CenterGroundTerrace", -8.6, 8.6, 0.0, 1.6, 48.6, 51.9, PALETTE.PLINTH_STONE, "Slate")
	addLocalBox(parts, "CenterPortalThreshold", -8.6, 8.6, 0.0, 1.8, 43.2, 48.2, PALETTE.PLINTH_STONE, "Slate")

	-- Flanking ochre piers framing the center ground archway under colonnade soffit (ly = 1.82 .. 3.48)
	for _, side in { -1, 1 } do
		local tag = if side > 0 then "N" else "S"
		local xA, xB = side * 4.3, side * 8.6
		addLocalBox(parts, "PortalPier_" .. tag, xA, xB, 1.82, 3.05, 43.2, 47.2, PALETTE.OCHRE, "SmoothPlastic")
		addLocalBox(parts, "PortalPierCap_" .. tag, xA, xB, 3.07, 3.48, 43.2, 47.2, PALETTE.LIMESTONE, "SmoothPlastic")
	end
	-- Center ground lintel + recessed mahogany double door (cleanly below PorticoDeckRing ly >= 3.50)
	addLocalBox(parts, "PortalBackWall", -4.25, 4.25, 1.82, 3.48, 42.8, 45.8, PALETTE.OCHRE, "SmoothPlastic")
	addLocalBox(parts, "PortalDoorFrame", -3.4, 3.4, 1.82, 3.12, 45.82, 46.3, PALETTE.CREAM_TRIM, "SmoothPlastic")
	addLocalBox(parts, "PortalBronzeDoors", -2.9, 2.9, 1.82, 3.10, 46.32, 46.6, PALETTE.DOOR_BRONZE, "WoodPlanks")
	addLocalBox(parts, "PortalArchKeystone", -3.6, 3.6, 3.14, 3.48, 45.82, 47.4, PALETTE.LIMESTONE, "SmoothPlastic")

	-- Symmetrical North (+) and South (-) Sweeping Double Ceremonial Staircases (Image 1 motif!)
	for _, side in { -1, 1 } do
		local tag = if side > 0 then "N" else "S"
		-- Lower balustraded ochre front wing deck & front parapet wall (|lx| = 10.2 .. 24.8, lz = 48.6 .. 56.8)
		local pX1, pX2 = side * 10.2, side * 13.8
		addLocalBox(
			parts,
			"StairInnerBalustradeBase_" .. tag,
			pX1,
			pX2,
			0.0,
			2.2,
			48.6,
			56.6,
			PALETTE.OCHRE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"StairInnerBalusterRail_" .. tag,
			pX1,
			pX2,
			2.2,
			3.2,
			48.6,
			56.6,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"StairCornerNewel_" .. tag,
			side * 10.2,
			side * 12.6,
			3.2,
			3.8,
			54.2,
			56.8,
			PALETTE.LIMESTONE,
			"SmoothPlastic"
		)

		-- Outer lower entry terrace (|lx| = 13.9 .. 24.8, lz = 54.4 .. 56.8)
		addLocalBox(
			parts,
			"StairLowerApron_" .. tag,
			side * 13.9,
			side * 24.8,
			0.0,
			0.35,
			54.4,
			56.8,
			PALETTE.STEP_STONE,
			"Slate"
		)
		-- 6 Lower rising treads stepping outward toward the turn landing (|lx| = 13.9 -> 24.8, lz = 48.6 .. 54.2)
		for st = 1, 6 do
			local segW = (24.8 - 13.9) / 6
			local sxA = side * (13.9 + (st - 1) * segW)
			local sxB = side * (13.9 + st * segW)
			local syTop = st * 0.35
			addLocalBox(
				parts,
				string.format("StairLowerTread_%s_%d", tag, st),
				sxA,
				sxB,
				0.0,
				syTop,
				48.6,
				54.2,
				PALETTE.STEP_STONE,
				"Slate"
			)
		end
		-- Front stepped stringer balustrade wall facing street (|lx| = 13.9 .. 24.8, lz = 54.25 .. 55.6)
		addLocalBox(
			parts,
			"StairLowerStringer_" .. tag,
			side * 13.9,
			side * 24.8,
			0.35,
			2.6,
			54.25,
			55.6,
			PALETTE.OCHRE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"StairLowerCoping_" .. tag,
			side * 13.9,
			side * 24.8,
			2.6,
			3.15,
			54.25,
			55.6,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)

		-- Outer corner turn landing (|lx| = 24.9 .. 32.6, lz = 42.2 .. 55.6, ly = 0 .. 2.1)
		addLocalBox(
			parts,
			"StairMidLanding_" .. tag,
			side * 24.9,
			side * 32.6,
			0.0,
			2.1,
			42.2,
			55.6,
			PALETTE.OCHRE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"StairMidBalustradeW_" .. tag,
			side * 24.9,
			side * 32.6,
			2.1,
			3.4,
			54.2,
			55.6,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"StairMidBalustradeOut_" .. tag,
			side * 31.3,
			side * 32.6,
			2.1,
			3.4,
			42.2,
			54.15,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"StairOuterNewel_" .. tag,
			side * 30.8,
			side * 32.8,
			3.4,
			4.1,
			53.8,
			55.8,
			PALETTE.LIMESTONE,
			"SmoothPlastic"
		)

		-- 6 Upper returning treads stepping INWARD up to colonnade portico deck (|lx| = 24.8 -> 19.8, lz = 36.2 .. 42.1)
		for st = 1, 6 do
			local segW = (24.8 - 19.8) / 6
			local sxA = side * (24.8 - (st - 1) * segW)
			local sxB = side * (24.8 - st * segW)
			local syTop = 2.1 + st * 0.35
			addLocalBox(
				parts,
				string.format("StairUpperTread_%s_%d", tag, st),
				sxA,
				sxB,
				0.0,
				syTop,
				36.2,
				42.1,
				PALETTE.STEP_STONE,
				"Slate"
			)
		end
		-- Front & rear stringer parapet of upper returning flight
		addLocalBox(
			parts,
			"StairUpperStringerW_" .. tag,
			side * 19.8,
			side * 24.8,
			2.1,
			4.3,
			42.2,
			43.4,
			PALETTE.OCHRE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"StairUpperCopingW_" .. tag,
			side * 19.8,
			side * 24.8,
			4.3,
			4.8,
			42.2,
			43.4,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"StairUpperBridgeDeck_" .. tag,
			side * 17.6,
			side * 19.75,
			0.0,
			3.48,
			33.6,
			42.1,
			PALETTE.LIMESTONE,
			"SmoothPlastic"
		)
	end
end

-- Builds the projecting semicircular colonnade portico, tall upper cylindrical rotunda drum tower,
-- stepped classical saucer dome, cupola lantern, Quoc huy emblem, and Vietnamese roof apex flagpole.
local function buildCentralRotundaTower(parts: { PartSpec })
	local cxL, czL = 0.0, 27.5 -- Front semicircle spans lz >= 27.5 .. 48.5; rear chord stops at lz >= 7.5 (clear of RoofLabel <= 5.0!)

	-- 1. Semicircular Portico Podium Deck & Curved Base Wall (ly = 0.0 .. 4.2)
	-- Front ring deck from r = 13.0 .. 20.6, keeping ground archway clear below at center
	addArcRing(
		parts,
		"PorticoDeckRing",
		cxL,
		czL,
		13.0,
		20.6,
		3.5,
		4.2,
		-86,
		86,
		10,
		PALETTE.LIMESTONE,
		"SmoothPlastic"
	)
	-- Podium solid base skirt under ring (omitting central bays 5 & 6 for ground portal opening!)
	addArcRing(
		parts,
		"PorticoBaseWall",
		cxL,
		czL,
		13.0,
		16.4,
		0.0,
		3.5,
		-86,
		86,
		10,
		PALETTE.PLINTH_STONE,
		"Slate",
		nil,
		function(i)
			return i == 5 or i == 6
		end
	)
	-- Rear inner chord podium core (lx = -12.9 .. +12.9, lz = 7.6 .. 27.3, strictly behind semicircle!)
	addLocalBox(parts, "RotundaRearPlinth", -12.9, 12.9, 0.0, 4.2, 7.6, 27.3, PALETTE.PLINTH_STONE, "Slate")
	-- Inner front floor core (fill r <= 12.9 on front semicircle via radial segments so zero overlap)
	addArcRing(
		parts,
		"PorticoInnerFloor",
		cxL,
		czL,
		1.0,
		12.9,
		0.0,
		4.2,
		-84,
		84,
		8,
		PALETTE.LIMESTONE,
		"SmoothPlastic"
	)

	-- 2. Double-Height Semicircular Colonnade (8 Monumental Pale-Cream Columns at r = 18.8, ly = 4.2 .. 19.6)
	local colAnglesDeg = { -78, -55.7, -33.4, -11.1, 11.1, 33.4, 55.7, 78 }
	for idx, angDeg in colAnglesDeg do
		local rad = math.rad(angDeg)
		local colX = cxL + math.sin(rad) * 18.8
		local colZ = czL + math.cos(rad) * 18.8
		-- Stone podium pier under outer columns (skip center entrance columns 4 & 5 to keep ground archway wide open!)
		if idx ~= 4 and idx ~= 5 then
			addLocalOriented(
				parts,
				string.format("ColPier_%02d", idx),
				"Box",
				colX,
				colZ,
				2.35,
				2.35,
				0.0,
				3.48,
				rad,
				PALETTE.PLINTH_STONE,
				"Slate"
			)
		end
		-- Square Attic base
		addLocalOriented(
			parts,
			string.format("ColBase_%02d", idx),
			"Box",
			colX,
			colZ,
			2.35,
			2.35,
			4.22,
			4.95,
			rad,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		-- Cylindrical Limestone Shaft (standing cleanly above base)
		local wx, wz = toWorldXZ(colX, colZ)
		local minWY, maxWY = ORIGIN_Y + 4.95, ORIGIN_Y + 18.35
		table.insert(parts, {
			name = string.format("ColShaft_%02d", idx),
			folder = EXT_FOLDER,
			shapeKind = "Box",
			partShape = "Cylinder",
			pos = { wx, (minWY + maxWY) * 0.5, wz },
			size = { 13.4, 1.85, 1.85 },
			rotDeg = { 0, 0, 90 },
			colorRGB = PALETTE.LIMESTONE,
			material = "SmoothPlastic",
			canCollide = true,
			canTouch = true,
			canQuery = true,
			castShadow = true,
			transparency = 0,
			tags = BASE_TAGS,
			tierGroup = "DistrictMass",
			yRange = { minWY, maxWY },
			zRange = { wz - 0.925, wz + 0.925 },
			polyXY = {
				{ wx - 0.925, minWY },
				{ wx + 0.925, minWY },
				{ wx + 0.925, maxWY },
				{ wx - 0.925, maxWY },
			},
			polyXZ = aabbWorldPoly(wx - 0.925, wx + 0.925, wz - 0.925, wz + 0.925),
		})
		-- Classical Capital
		addLocalOriented(
			parts,
			string.format("ColCap_%02d", idx),
			"Box",
			colX,
			colZ,
			2.45,
			2.45,
			18.35,
			19.58,
			rad,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
	end

	-- 3. Recessed Inner Curved Gallery Wall (Indochine Ochre + Deep Green Doors/Windows behind colonnade, r = 10.6 .. 12.8)
	addArcRing(parts, "InnerGalleryWall", cxL, czL, 10.6, 12.8, 4.22, 19.58, -84, 84, 8, PALETTE.OCHRE, "SmoothPlastic")
	-- Engaged pilasters + recessed dark-green shuttered windows & doors across the 7 inner gallery bays
	for bay = 1, 7 do
		local bayDeg = -66.85 + (bay - 1) * 22.28
		local rad = math.rad(bayDeg)
		local rWin = 13.45
		local wxL, wzL = cxL + math.sin(rad) * rWin, czL + math.cos(rad) * rWin
		local isCenterDoor = (bay >= 3 and bay <= 5)
		addLocalOriented(
			parts,
			string.format("GalleryDoor1_%02d", bay),
			"Box",
			wxL,
			wzL,
			2.4,
			0.26,
			4.6,
			10.8,
			rad,
			if isCenterDoor then PALETTE.DOOR_BRONZE else PALETTE.SHUTTER_GREEN,
			if isCenterDoor then "WoodPlanks" else "SmoothPlastic"
		)
		addLocalOriented(
			parts,
			string.format("GalleryWin2_%02d", bay),
			"Box",
			wxL,
			wzL,
			2.4,
			0.26,
			12.6,
			18.6,
			rad,
			PALETTE.SHUTTER_GREEN,
			"SmoothPlastic"
		)
	end
	-- Mid-gallery curved cream stringcourse at ly = 11.2 .. 12.0
	addArcRing(
		parts,
		"InnerGalleryBelt",
		cxL,
		czL,
		13.25,
		13.75,
		11.2,
		12.0,
		-84,
		84,
		8,
		PALETTE.CREAM_TRIM,
		"SmoothPlastic"
	)

	-- 4. Curved Portico Entablature, Dentils & Quoc Huy Emblem (ly = 19.6 .. 22.8)
	addArcRing(
		parts,
		"PorticoArchitrave",
		cxL,
		czL,
		10.6,
		19.9,
		19.6,
		20.4,
		-86,
		86,
		10,
		PALETTE.LIMESTONE,
		"SmoothPlastic"
	)
	addArcRing(parts, "PorticoFrieze", cxL, czL, 10.6, 19.6, 20.4, 21.8, -86, 86, 10, PALETTE.OCHRE, "SmoothPlastic")
	-- Dentil brackets along curved front frieze rim (outside max chord corner r <= 19.83!)
	for dIdx = 1, 23 do
		local ang = math.rad(-77 + (dIdx - 1) * 7.0)
		local dxL, dzL = cxL + math.sin(ang) * 20.18, czL + math.cos(ang) * 20.18
		addLocalOriented(
			parts,
			string.format("PorticoDentil_%02d", dIdx),
			"Box",
			dxL,
			dzL,
			0.55,
			0.40,
			21.25,
			21.76,
			ang,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
	end
	-- Projecting curved upper cornice
	addArcRing(
		parts,
		"PorticoCornice",
		cxL,
		czL,
		10.6,
		20.8,
		21.8,
		22.8,
		-86,
		86,
		10,
		PALETTE.LIMESTONE,
		"SmoothPlastic"
	)
	-- Centered Quoc Huy Circular Emblem on Front Frieze (Image 1 motif!)
	addLocalBox(parts, "QuocHuyRing", -1.45, 1.45, 19.8, 22.7, 48.35, 48.62, PALETTE.GOLD_EMBLEM, "Metal")
	addLocalBox(parts, "QuocHuyShield", -1.05, 1.05, 20.2, 22.3, 48.63, 48.86, PALETTE.CREST_RED, "SmoothPlastic")
	addLocalBox(parts, "QuocHuyStar", -0.45, 0.45, 20.8, 21.7, 48.87, 49.02, PALETTE.GOLD_EMBLEM, "Metal")

	-- 5. Upper Rotunda Drum Tower ("Toa Thap", ly = 22.8 .. 35.8, r = 14.2 .. 17.5 front semicircle + rear chord)
	addArcRing(parts, "UpperDrumWall", cxL, czL, 14.2, 17.5, 22.82, 34.4, -86, 86, 10, PALETTE.OCHRE, "SmoothPlastic")
	-- Engaged pale-cream limestone pilasters & deep-green shuttered windows on curved upper drum (outside rCorner=17.64!)
	for pIdx, angDeg in colAnglesDeg do
		local rad = math.rad(angDeg)
		local pxL, pzL = cxL + math.sin(rad) * 18.08, czL + math.cos(rad) * 18.08
		addLocalOriented(
			parts,
			string.format("DrumPilaster_%02d", pIdx),
			"Box",
			pxL,
			pzL,
			1.20,
			0.55,
			22.85,
			34.35,
			rad,
			PALETTE.LIMESTONE,
			"SmoothPlastic"
		)
	end
	for bay = 1, 7 do
		local bayDeg = -66.85 + (bay - 1) * 22.28
		local rad = math.rad(bayDeg)
		local wxL, wzL = cxL + math.sin(rad) * 17.92, czL + math.cos(rad) * 17.92
		addLocalOriented(
			parts,
			string.format("DrumWinLower_%02d", bay),
			"Box",
			wxL,
			wzL,
			2.35,
			0.28,
			24.0,
			28.3,
			rad,
			PALETTE.SHUTTER_GREEN,
			"SmoothPlastic"
		)
		addLocalOriented(
			parts,
			string.format("DrumWinUpper_%02d", bay),
			"Box",
			wxL,
			wzL,
			2.35,
			0.28,
			29.3,
			33.1,
			rad,
			PALETTE.SHUTTER_GREEN,
			"SmoothPlastic"
		)
		addLocalOriented(
			parts,
			string.format("DrumWinMullion_%02d", bay),
			"Box",
			wxL,
			wzL,
			2.50,
			0.34,
			28.35,
			29.25,
			rad,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
	end

	-- Rear drum tower block (strictly lz = 7.6 .. 27.35, behind the semicircle chord, >= 2.6 studs clear of RoofLabel!)
	addLocalBox(parts, "RotundaRearDrumTower", -17.3, 17.3, 4.22, 34.4, 7.6, 27.35, PALETTE.OCHRE, "SmoothPlastic")
	for _, rx in { -14.2, -7.2, 0.0, 7.2, 14.2 } do
		addLocalBox(
			parts,
			string.format("RearDrumPilaster_%.0f", rx + 20),
			rx - 0.6,
			rx + 0.6,
			27.2,
			34.3,
			7.2,
			7.58,
			PALETTE.LIMESTONE,
			"SmoothPlastic"
		)
	end
	for _, wx in { -10.7, -3.6, 3.6, 10.7 } do
		addWallWindow(parts, string.format("RearDrumWin_%.0f", wx + 20), "LE", wx, 7.6, 28.4, 2.5, 4.6, true)
	end

	-- Rotunda Upper Crown Cornice & Balustrade Ring (ly = 34.4 .. 37.3)
	addLocalBox(parts, "RotundaRearCornice", -17.9, 17.9, 34.4, 35.5, 7.1, 27.35, PALETTE.LIMESTONE, "SmoothPlastic")
	addArcRing(
		parts,
		"RotundaFrontCornice",
		cxL,
		czL,
		13.5,
		18.4,
		34.4,
		35.5,
		-86,
		86,
		10,
		PALETTE.LIMESTONE,
		"SmoothPlastic"
	)
	-- Curved roof balustrade parapet ring
	addArcRing(
		parts,
		"RotundaBalustradeF",
		cxL,
		czL,
		16.4,
		17.5,
		35.52,
		37.2,
		-86,
		86,
		10,
		PALETTE.CREAM_TRIM,
		"SmoothPlastic"
	)
	addLocalBox(parts, "RotundaBalustradeR", -17.4, 17.4, 35.52, 37.2, 7.2, 8.2, PALETTE.CREAM_TRIM, "SmoothPlastic")

	-- 6. Stepped Classical Saucer Dome Collar + Smooth Nested Saucer Dome + Cupola + Flagpole (ly = 35.5 .. 56.5)
	-- Full 360-degree stepped limestone drum collar around (0, 23.0) keeping center well open for dome base
	local domeCZ = 24.0
	addArcRing(
		parts,
		"DomeLowerCollar",
		0.0,
		domeCZ,
		12.5,
		14.6,
		35.52,
		38.0,
		0,
		360,
		12,
		PALETTE.LIMESTONE,
		"SmoothPlastic"
	)
	addArcRing(
		parts,
		"DomeUpperLip",
		0.0,
		domeCZ,
		11.75,
		13.1,
		38.02,
		40.4,
		0,
		360,
		12,
		PALETTE.CREAM_TRIM,
		"SmoothPlastic"
	)
	-- Smooth Saucer Dome (Ball flattened cleanly inside hollow collar r <= 11.4 < 11.75 => ZERO overlap!)
	do
		local wx, wz = toWorldXZ(0.0, domeCZ)
		local domeMidY = ORIGIN_Y + 40.4
		local halfH = 4.6
		table.insert(parts, {
			name = "RotundaSaucerDome",
			folder = EXT_FOLDER,
			shapeKind = "Box",
			partShape = "Ball",
			pos = { wx, domeMidY, wz },
			size = { 22.8, 9.2, 22.8 },
			colorRGB = PALETTE.SLATE_ROOF,
			material = "Slate",
			canCollide = true,
			canTouch = true,
			canQuery = true,
			castShadow = true,
			transparency = 0,
			tags = BASE_TAGS,
			tierGroup = "DistrictMass",
			yRange = { domeMidY - halfH, domeMidY + halfH },
			zRange = { wz - 11.4, wz + 11.4 },
			polyXY = {
				{ wx - 11.4, domeMidY - halfH },
				{ wx + 11.4, domeMidY - halfH },
				{ wx + 11.4, domeMidY + halfH },
				{ wx - 11.4, domeMidY + halfH },
			},
			polyXZ = circleWorldPoly(wx, wz, 11.4, 20),
		})
	end

	-- Cupola Lantern at Dome Crown (ly = 45.02 .. 48.8)
	addLocalBox(
		parts,
		"CupolaBase",
		-3.1,
		3.1,
		45.02,
		45.7,
		domeCZ - 3.1,
		domeCZ + 3.1,
		PALETTE.LIMESTONE,
		"SmoothPlastic",
		{ partShape = "Cylinder" }
	)
	addLocalBox(
		parts,
		"CupolaLantern",
		-2.3,
		2.3,
		45.72,
		47.4,
		domeCZ - 2.3,
		domeCZ + 2.3,
		PALETTE.SHUTTER_GREEN,
		"SmoothPlastic",
		{ partShape = "Cylinder" }
	)
	addLocalBox(
		parts,
		"CupolaCap",
		-2.7,
		2.7,
		47.42,
		48.4,
		domeCZ - 2.7,
		domeCZ + 2.7,
		PALETTE.SLATE_ROOF,
		"Slate",
		{ partShape = "Cylinder" }
	)
	addLocalBox(
		parts,
		"CupolaFinial",
		-0.7,
		0.7,
		48.42,
		49.0,
		domeCZ - 0.7,
		domeCZ + 0.7,
		PALETTE.GOLD_EMBLEM,
		"Metal",
		{ partShape = "Cylinder" }
	)

	-- Centered Vietnamese Rooftop Flagpole & Crimson-Gold Flag (Image 1 apex focal point! ly = 49.02 .. 56.7)
	addLocalBox(
		parts,
		"RoofFlagpoleMast",
		-0.14,
		0.14,
		49.02,
		56.2,
		domeCZ - 0.14,
		domeCZ + 0.14,
		PALETTE.STEEL_MAST,
		"Metal",
		{ partShape = "Cylinder" }
	)
	addLocalBox(
		parts,
		"RoofFlagpoleFinial",
		-0.25,
		0.25,
		56.22,
		56.7,
		domeCZ - 0.25,
		domeCZ + 0.25,
		PALETTE.GOLD_EMBLEM,
		"Metal",
		{ partShape = "Ball" }
	)
	addLocalBox(
		parts,
		"RoofFlagCrimson",
		-0.08,
		0.08,
		53.3,
		55.9,
		domeCZ - 4.15,
		domeCZ - 0.18,
		PALETTE.CREST_RED,
		"Fabric"
	)
	addLocalBox(
		parts,
		"RoofFlagStarN",
		0.09,
		0.14,
		54.15,
		55.05,
		domeCZ - 2.6,
		domeCZ - 1.7,
		PALETTE.GOLD_EMBLEM,
		"Metal"
	)
	addLocalBox(
		parts,
		"RoofFlagStarS",
		-0.14,
		-0.09,
		54.15,
		55.05,
		domeCZ - 2.6,
		domeCZ - 1.7,
		PALETTE.GOLD_EMBLEM,
		"Metal"
	)
end

-- Builds symmetrical Indochine Ochre inner connecting wings + Pale-Cream projecting end pavilions
-- with 3 levels of dark-green shuttered windows, pilasters, dentils, Mansard hip roofs & dormers.
local function buildSymmetricalWingsAndPavilions(parts: { PartSpec })
	for _, side in { -1, 1 } do
		local tag = if side > 0 then "N" else "S"

		-- A) Inner Recessed Indochine Ochre Gallery Wings (|lx| = 17.6 .. 29.8, lz = 7.6 .. 24.8, ly = 0.0 .. 26.8)
		local inX1, inX2 = side * 17.6, side * 29.8
		addLocalBox(parts, "InnerWingPlinth_" .. tag, inX1, inX2, 0.0, 2.0, 7.6, 24.8, PALETTE.PLINTH_STONE, "Slate")
		addLocalBox(parts, "InnerWingBody_" .. tag, inX1, inX2, 2.02, 25.0, 7.6, 24.8, PALETTE.OCHRE, "SmoothPlastic")
		addLocalBox(
			parts,
			"InnerWingBelt1_" .. tag,
			inX1,
			inX2,
			9.4,
			10.0,
			24.81,
			25.15,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"InnerWingBelt2_" .. tag,
			inX1,
			inX2,
			17.0,
			17.6,
			24.81,
			25.15,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"InnerWingCornice_" .. tag,
			inX1,
			inX2,
			25.02,
			26.1,
			7.6,
			25.4,
			PALETTE.LIMESTONE,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"InnerWingParapetW_" .. tag,
			inX1,
			inX2,
			26.12,
			27.4,
			24.1,
			25.2,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)

		-- Inner wing pilasters + 3 tiers of dark-green shuttered windows facing West street
		for b = 1, 2 do
			local bx = side * (19.6 + (b - 1) * 4.4)
			local tagB = string.format("InWin_%s_%d", tag, b)
			addWallWindow(parts, tagB .. "_F1", "LW", bx, 24.8, 3.6, 2.1, 4.6, true)
			addWallWindow(parts, tagB .. "_F2", "LW", bx, 24.8, 11.2, 2.1, 4.6, true)
			addWallWindow(parts, tagB .. "_F3", "LW", bx, 24.8, 18.8, 2.1, 4.8, true)
		end
		-- Engaged pilasters flanking inner wing bays (split cleanly into 3 tiers around horizontal belts!)
		for pIdx, pxOff in { 21.8, 26.2 } do
			local px = side * pxOff
			for tIdx, rng in { { 2.1, 9.38 }, { 10.02, 16.98 }, { 17.62, 24.98 } } do
				addLocalBox(
					parts,
					string.format("InPilaster_%s_%d_%d", tag, pIdx, tIdx),
					px - 0.5,
					px + 0.5,
					rng[1],
					rng[2],
					24.81,
					25.3,
					PALETTE.CREAM_TRIM,
					"SmoothPlastic"
				)
			end
		end

		-- Stepped Indochine Mansard collar roof notched cleanly for Gabled Dormer facing West
		local inMidA = if side > 0 then 18.2 else -29.6
		local inMidB = if side > 0 then 29.6 else -18.2
		local inDormerX = side * 23.8
		addLocalBox(
			parts,
			"InnerWingRoofBack_" .. tag,
			inMidA,
			inMidB,
			26.12,
			30.2,
			9.5,
			19.0,
			PALETTE.DECK_SLATE,
			"Slate"
		)
		addLocalWedge(
			parts,
			"InnerWingMansardW1_" .. tag,
			inMidA,
			inDormerX - 2.1,
			26.12,
			30.2,
			19.02,
			23.8,
			"LE",
			PALETTE.SLATE_ROOF,
			"Slate"
		)
		addLocalWedge(
			parts,
			"InnerWingMansardW2_" .. tag,
			inDormerX + 2.1,
			inMidB,
			26.12,
			30.2,
			19.02,
			23.8,
			"LE",
			PALETTE.SLATE_ROOF,
			"Slate"
		)
		addPedimentDormer(parts, "InnerWingDormer_" .. tag, "LW", inDormerX, 20.45, 26.2, 3.5, 3.9)

		-- B) Monumental Projecting End Pavilions (|lx| = 30.0 .. 48.5, lz = -46.0 .. +36.0)
		local pX1, pX2 = side * 30.0, side * 48.5
		addLocalBox(parts, "PavilionPlinth_" .. tag, pX1, pX2, 0.0, 2.0, -46.0, 36.0, PALETTE.PLINTH_STONE, "Slate")
		addLocalBox(
			parts,
			"PavilionBody_" .. tag,
			pX1,
			pX2,
			2.02,
			25.6,
			-46.0,
			36.0,
			PALETTE.LIMESTONE,
			"SmoothPlastic"
		)
		-- Pavilion horizontal limestone stringcourses on exterior West, East, and Outer faces (zero interior overlap!)
		for bNum, yRng in { { 9.8, 10.5 }, { 17.4, 18.1 } } do
			addLocalBox(
				parts,
				string.format("PavBeltW%d_%s", bNum, tag),
				pX1,
				pX2,
				yRng[1],
				yRng[2],
				36.01,
				36.45,
				PALETTE.CREAM_TRIM,
				"SmoothPlastic"
			)
			addLocalBox(
				parts,
				string.format("PavBeltE%d_%s", bNum, tag),
				pX1,
				pX2,
				yRng[1],
				yRng[2],
				-46.45,
				-46.01,
				PALETTE.CREAM_TRIM,
				"SmoothPlastic"
			)
			addLocalBox(
				parts,
				string.format("PavBeltOut%d_%s", bNum, tag),
				side * 48.51,
				side * 48.95,
				yRng[1],
				yRng[2],
				-46.0,
				36.0,
				PALETTE.CREAM_TRIM,
				"SmoothPlastic"
			)
		end
		addLocalBox(
			parts,
			"PavilionCornice_" .. tag,
			side * 30.0,
			side * 49.2,
			26.02,
			27.2,
			-46.6,
			36.7,
			PALETTE.LIMESTONE,
			"SmoothPlastic"
		)
		-- Dentil bracket trim around pavilion West front (ly = 25.62 .. 26.0, above pilasters <= 25.55!)
		for d = 1, 6 do
			local dx = side * (31.6 + (d - 1) * 3.0)
			addLocalBox(
				parts,
				string.format("PavDentil_%s_%d", tag, d),
				dx - 0.35,
				dx + 0.35,
				25.62,
				26.0,
				36.02,
				36.5,
				PALETTE.CREAM_TRIM,
				"SmoothPlastic"
			)
		end

		-- Pavilion engaged corner & bay pilasters split cleanly into 3 tiers around horizontal belts
		for pIdx, pxOff in { 31.2, 36.4, 42.1, 47.3 } do
			local px = side * pxOff
			for tIdx, yRng in { { 2.05, 9.78 }, { 10.52, 17.38 }, { 18.12, 25.55 } } do
				addLocalBox(
					parts,
					string.format("PavPilasterW_%s_%d_%d", tag, pIdx, tIdx),
					px - 0.65,
					px + 0.65,
					yRng[1],
					yRng[2],
					36.01,
					36.45,
					PALETTE.CREAM_TRIM,
					"SmoothPlastic"
				)
				addLocalBox(
					parts,
					string.format("PavPilasterE_%s_%d_%d", tag, pIdx, tIdx),
					px - 0.65,
					px + 0.65,
					yRng[1],
					yRng[2],
					-46.45,
					-46.01,
					PALETTE.CREAM_TRIM,
					"SmoothPlastic"
				)
			end
		end

		-- Pavilion 3-story dark-green shuttered windows on West front & East rear (3 bays per face)
		for bIdx, bxOff in { 33.8, 39.25, 44.7 } do
			local bx = side * bxOff
			for tierIdx, fy in { 3.5, 11.2, 18.8 } do
				local wh = if tierIdx == 3 then 4.8 else 4.6
				addWallWindow(
					parts,
					string.format("PavWinW_%s_%d_%d", tag, bIdx, tierIdx),
					"LW",
					bx,
					36.0,
					fy,
					2.3,
					wh,
					true
				)
				addWallWindow(
					parts,
					string.format("PavWinE_%s_%d_%d", tag, bIdx, tierIdx),
					"LE",
					bx,
					-46.0,
					fy,
					2.3,
					wh,
					true
				)
			end
		end

		-- Outer side flank (North/South exterior facade) pilasters + 7 bays of green shuttered windows
		local outerFace: "LN" | "LS" = if side > 0 then "LN" else "LS"
		local outerX = side * 48.5
		local outerZPilasters = { -44.5, -32.0, -19.5, -5.0, 9.5, 22.0, 34.5 }
		for pIdx, pz in outerZPilasters do
			for tIdx, yRng in { { 2.05, 9.78 }, { 10.52, 17.38 }, { 18.12, 25.55 } } do
				addLocalBox(
					parts,
					string.format("PavOuterPilaster_%s_%d_%d", tag, pIdx, tIdx),
					side * 48.51,
					side * 48.95,
					yRng[1],
					yRng[2],
					pz - 0.7,
					pz + 0.7,
					PALETTE.CREAM_TRIM,
					"SmoothPlastic"
				)
			end
		end
		local outerZWin = { -38.2, -25.8, -12.2, 2.2, 15.8, 28.2 }
		for bIdx, wz in outerZWin do
			for tierIdx, fy in { 3.5, 11.2, 18.8 } do
				addWallWindow(
					parts,
					string.format("PavOuterWin_%s_%d_%d", tag, bIdx, tierIdx),
					outerFace,
					wz,
					outerX,
					fy,
					2.8,
					4.7,
					true
				)
			end
		end

		-- Steep 4-sided Dark Slate-Blue Mansard Hip Roofs notched cleanly for Pedimented Dormers!
		local fNotch: any = { wCenter = side * 39.25, halfW = 2.4 }
		local rNotch: any = { eCenter = side * 39.25, halfW = 2.4 }
		if side > 0 then
			fNotch.nCenter = 23.0
			rNotch.nCenter = -33.0
		else
			fNotch.sCenter = 23.0
			rNotch.sCenter = -33.0
		end
		addMansardHipRoof(parts, "PavMansardF_" .. tag, side * 30.0, side * 48.5, 10.0, 36.0, 27.22, 34.0, 4.6, fNotch)
		addMansardHipRoof(parts, "PavMansardC_" .. tag, side * 30.0, side * 48.5, -20.0, 9.95, 27.22, 32.8, 4.2, nil)
		addMansardHipRoof(
			parts,
			"PavMansardR_" .. tag,
			side * 30.0,
			side * 48.5,
			-46.0,
			-20.05,
			27.22,
			34.0,
			4.6,
			rNotch
		)

		-- Pedimented dormers seated cleanly inside each notched Mansard bay
		addPedimentDormer(parts, "PavDormerW_" .. tag, "LW", side * 39.25, 32.85, 27.22, 4.1, 4.5)
		addPedimentDormer(parts, "PavDormerE_" .. tag, "LE", side * 39.25, -42.85, 27.22, 4.1, 4.5)
		addPedimentDormer(parts, "PavDormerSideF_" .. tag, outerFace, 23.0, side * 45.35, 27.22, 4.2, 4.5)
		addPedimentDormer(parts, "PavDormerSideR_" .. tag, outerFace, -33.0, side * 45.35, 27.22, 4.2, 4.5)
	end
end

-- Builds the central East rear courtyard wing with its flat World Y = 30.00 deck cradling RoofLabel.
local function buildEastCourtyardWing(parts: { PartSpec })
	-- Core rear block spans |lx| <= 29.8, lz = -46.0 .. +7.4, ly = 0 .. 27.1 (World TopY = 30.00!)
	addLocalBox(parts, "EastWingPlinth", -29.8, 29.8, 0.0, 2.0, -46.0, 7.4, PALETTE.PLINTH_STONE, "Slate")
	addLocalBox(parts, "EastWingBody", -29.8, 29.8, 2.02, 26.2, -46.0, 7.4, PALETTE.OCHRE, "SmoothPlastic")
	addLocalBox(parts, "EastWingRoofDeck", -29.8, 29.8, 26.22, 27.1, -46.0, 7.4, PALETTE.DECK_SLATE, "Slate")

	-- East rear classical cornice & coping parapet strictly along lz = -46.0 .. -43.0 (>= 2 studs East of RoofLabel!)
	addLocalBox(parts, "EastWingCornice", -29.8, 29.8, 25.0, 26.18, -46.5, -46.01, PALETTE.LIMESTONE, "SmoothPlastic")
	addLocalBox(parts, "EastWingCoping", -29.8, 29.8, 27.12, 28.4, -46.0, -43.2, PALETTE.CREAM_TRIM, "SmoothPlastic")

	-- East rear official entry portico & steps (|lx| <= 11.0, lz = -49.2 .. -46.01)
	for s = 1, 4 do
		local yTop = s * 0.50
		local zStep = -49.4 - (4 - s) * 1.1
		addLocalBox(
			parts,
			string.format("EastRearStep_%d", s),
			-8.5,
			8.5,
			yTop - 0.5,
			yTop,
			zStep - 1.1,
			zStep,
			PALETTE.STEP_STONE,
			"Slate"
		)
	end
	addLocalBox(parts, "EastRearPorchFloor", -10.5, 10.5, 0.0, 2.0, -49.4, -46.01, PALETTE.PLINTH_STONE, "Slate")
	for _, px in { -9.5, -3.5, 3.5, 9.5 } do
		addLocalBox(
			parts,
			string.format("EastPorchCol_%.0f", px + 15),
			px - 0.75,
			px + 0.75,
			2.02,
			16.8,
			-49.1,
			-47.6,
			PALETTE.LIMESTONE,
			"SmoothPlastic",
			{ partShape = "Cylinder" }
		)
	end
	addLocalBox(parts, "EastPorchCanopy", -10.8, 10.8, 16.82, 18.2, -49.5, -46.01, PALETTE.LIMESTONE, "SmoothPlastic")
	addLocalBox(parts, "EastRearDoor", -2.8, 2.8, 2.02, 7.6, -46.3, -46.01, PALETTE.DOOR_BRONZE, "WoodPlanks")

	-- East rear stringcourses (split outside center Rear Porch ±10.85!) & dark-green shuttered windows
	for _, bTag in { { -29.8, -10.85, "S" }, { 10.85, 29.8, "N" } } do
		addLocalBox(
			parts,
			"EastWingBelt1_" .. bTag[3],
			bTag[1],
			bTag[2],
			9.6,
			10.2,
			-46.35,
			-46.01,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
		addLocalBox(
			parts,
			"EastWingBelt2_" .. bTag[3],
			bTag[1],
			bTag[2],
			17.2,
			17.8,
			-46.35,
			-46.01,
			PALETTE.CREAM_TRIM,
			"SmoothPlastic"
		)
	end
	for bIdx, wx in { -24.5, -18.5, -13.0, 13.0, 18.5, 24.5 } do
		for tierIdx, fy in { 3.5, 11.2, 18.8 } do
			addWallWindow(parts, string.format("EastWin_%d_%d", bIdx, tierIdx), "LE", wx, -46.0, fy, 2.3, 4.6, true)
		end
	end
end

function JusticeExteriorBuilder.build(): { PartSpec }
	local parts: { PartSpec } = {}
	buildDoubleStairForecourt(parts)
	buildCentralRotundaTower(parts)
	buildSymmetricalWingsAndPavilions(parts)
	buildEastCourtyardWing(parts)
	return parts
end

return JusticeExteriorBuilder
