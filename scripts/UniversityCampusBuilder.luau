--!strict
-- Shared procedural builder for Khuôn Viên Trường Đại Học (Việt Nam Đương Đại):
-- Preserves the functional site plan (19 zones + Lotus Lake + Dorm Lagoon + Circular Plaza)
-- while replacing 100% of FPT corporate motifs with contemporary Vietnamese architectural heritage:
-- Khuê Văn Tam Quan portal, two-tier pitched slate roofs, Bat Tràng brick & timber louvers,
-- Thủy Đình Lotus Pavilion, Đông Sơn Bronze Drum Plaza, Covered Chùa Footbridge,
-- and a modernized terracotta/timber wave-louver glass PerimeterFence.

export type Rect2D = {
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
}

export type Pt2D = { number }

export type SurfaceSignSpec = {
	face: "Front" | "Top" | "Back",
	text: string,
	bgRGB: { number }?,
	textRGB: { number }?,
	accentRGB: { number }?,
	canvasSize: { number }?,
}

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
	transparency: number?,
	tags: { string }?,
	attributes: { [string]: any }?,
	surfaceSign: SurfaceSignSpec?,
	tierGroup: string?,
	yRange: { number },
	zRange: { number },
	polyXY: { Pt2D },
	polyXZ: { Pt2D },
}

local UniversityCampusBuilder = {}

UniversityCampusBuilder.BOUNDS = {
	minX = 62,
	maxX = 408,
	minZ = -278,
	maxZ = -135,
}

UniversityCampusBuilder.ROOF_LABEL_SPEC = {
	cx = 268,
	bottomY = 19.95,
	cz = -261,
	size = { 74, 22 },
}

local C = {
	-- Contemporary Vietnamese Tropical Heritage Palette
	LIME_STONE = { 241, 236, 224 },
	WARM_STONE = { 228, 222, 208 },
	BAT_TRANG_BRICK = { 166, 78, 52 },
	LACQUER_RED = { 184, 58, 38 },
	LACQUER_DEEP = { 148, 42, 28 },
	DARK_SLATE_TILE = { 44, 50, 62 },
	ANTHRACITE = { 52, 58, 70 },
	DARK_BRONZE = { 76, 58, 42 },
	IMPERIAL_GOLD = { 218, 174, 78 },
	LIM_TIMBER = { 124, 78, 46 },
	BAMBOO_TAN = { 196, 158, 96 },
	GLASS_JADE = { 122, 186, 198 },
	GLASS_DEEP = { 32, 56, 70 },
	PLAZA_BRICK = { 184, 108, 78 },
	STONE_PAVER = { 214, 208, 196 },
	ASPHALT = { 62, 68, 78 },
	GRASS_CAMPUS = { 74, 134, 70 },
	GRASS_TURF_A = { 54, 144, 72 },
	GRASS_TURF_B = { 46, 126, 64 },
	GRASS_ROOF = { 82, 148, 74 },
	LEAF_A = { 62, 128, 64 },
	LEAF_B = { 78, 142, 72 },
	TRUNK = { 110, 80, 56 },
	WATER_LOTUS = { 38, 134, 152 },
	LOTUS_PAD = { 72, 156, 86 },
	LOTUS_BLOOM = { 236, 122, 160 },
	COURT_TEAL = { 34, 120, 128 },
	COURT_CLAY = { 174, 82, 54 },
	SOLAR_NAVY = { 30, 48, 72 },
	LED_AMBER = { 255, 192, 92 },
	LED_JADE = { 112, 232, 210 },
	GOLD_WHITE = { 248, 246, 240 },
}

local CAMPUS_FOLDER = "Districts/Khuon_Vien_Dai_Hoc/UniversityCampus"
local FENCE_FOLDER = "Districts/Khuon_Vien_Dai_Hoc/PerimeterFence"
local BASE_TAGS = { "BH_District" }
local FENCE_TAGS = { "BH_District", "BH_PerimeterFence" }

type BoxOpts = {
	partShape: ("Block" | "Ball" | "Cylinder")?,
	canCollide: boolean?,
	transparency: number?,
	tags: { string }?,
	attributes: { [string]: any }?,
	tierGroup: string?,
	rotDeg: { number }?,
	surfaceSign: SurfaceSignSpec?,
}

local function rectPolyXZ(r: Rect2D): { Pt2D }
	return {
		{ r.minX, r.minZ },
		{ r.maxX, r.minZ },
		{ r.maxX, r.maxZ },
		{ r.minX, r.maxZ },
	}
end

local function addRect(
	parts: { PartSpec },
	name: string,
	folder: string,
	r: Rect2D,
	bottomY: number,
	topY: number,
	colorRGB: { number },
	material: string,
	opts: BoxOpts?
)
	local sx = r.maxX - r.minX
	local sz = r.maxZ - r.minZ
	local sy = topY - bottomY
	if sx < 0.05 or sy < 0.05 or sz < 0.05 then
		return
	end
	local tier = (opts and opts.tierGroup) or "DistrictMass"
	table.insert(parts, {
		name = name,
		folder = folder,
		shapeKind = "Box",
		partShape = opts and opts.partShape or nil,
		pos = { (r.minX + r.maxX) * 0.5, (bottomY + topY) * 0.5, (r.minZ + r.maxZ) * 0.5 },
		size = { sx, sy, sz },
		rotDeg = opts and opts.rotDeg or nil,
		colorRGB = colorRGB,
		material = material,
		canCollide = if opts and opts.canCollide ~= nil then opts.canCollide else true,
		transparency = opts and opts.transparency or 0,
		tags = (opts and opts.tags) or BASE_TAGS,
		attributes = opts and opts.attributes or nil,
		surfaceSign = opts and opts.surfaceSign or nil,
		tierGroup = tier,
		yRange = { bottomY, topY },
		zRange = { r.minZ, r.maxZ },
		polyXY = {
			{ r.minX, bottomY },
			{ r.maxX, bottomY },
			{ r.maxX, topY },
			{ r.minX, topY },
		},
		polyXZ = rectPolyXZ(r),
	})
end

local function addBoxC(
	parts: { PartSpec },
	name: string,
	folder: string,
	cx: number,
	cz: number,
	w: number,
	d: number,
	bottomY: number,
	topY: number,
	colorRGB: { number },
	material: string,
	opts: BoxOpts?
)
	addRect(parts, name, folder, {
		minX = cx - w * 0.5,
		maxX = cx + w * 0.5,
		minZ = cz - d * 0.5,
		maxZ = cz + d * 0.5,
	}, bottomY, topY, colorRGB, material, opts)
end

local function addWedge(
	parts: { PartSpec },
	name: string,
	folder: string,
	r: Rect2D,
	bottomY: number,
	topY: number,
	highSide: "N" | "S" | "W" | "E",
	colorRGB: { number },
	material: string,
	opts: BoxOpts?
)
	local sx = r.maxX - r.minX
	local sz = r.maxZ - r.minZ
	local sy = topY - bottomY
	if sx < 0.05 or sy < 0.05 or sz < 0.05 then
		return
	end
	local cx = (r.minX + r.maxX) * 0.5
	local cz = (r.minZ + r.maxZ) * 0.5
	local cy = (bottomY + topY) * 0.5
	local matrix12: { number }
	local wedgeSize: { number }
	if highSide == "N" then
		matrix12 = { cx, cy, cz, -1, 0, 0, 0, 1, 0, 0, 0, -1 }
		wedgeSize = { sx, sy, sz }
	elseif highSide == "S" then
		matrix12 = { cx, cy, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
		wedgeSize = { sx, sy, sz }
	elseif highSide == "W" then
		matrix12 = { cx, cy, cz, 0, 0, -1, 0, 1, 0, 1, 0, 0 }
		wedgeSize = { sz, sy, sx }
	else
		matrix12 = { cx, cy, cz, 0, 0, 1, 0, 1, 0, -1, 0, 0 }
		wedgeSize = { sz, sy, sx }
	end
	local tier = (opts and opts.tierGroup) or "DistrictMass"
	table.insert(parts, {
		name = name,
		folder = folder,
		shapeKind = "Wedge",
		pos = { cx, cy, cz },
		size = wedgeSize,
		cframeMatrix = matrix12,
		colorRGB = colorRGB,
		material = material,
		canCollide = if opts and opts.canCollide ~= nil then opts.canCollide else true,
		transparency = opts and opts.transparency or 0,
		tags = (opts and opts.tags) or BASE_TAGS,
		attributes = opts and opts.attributes or nil,
		tierGroup = tier,
		yRange = { bottomY, topY },
		zRange = { r.minZ, r.maxZ },
		polyXY = {
			{ r.minX, bottomY },
			{ r.maxX, bottomY },
			{ r.maxX, topY },
			{ r.minX, topY },
		},
		polyXZ = rectPolyXZ(r),
	})
end

local function addGableRoof(
	parts: { PartSpec },
	prefix: string,
	folder: string,
	r: Rect2D,
	bottomY: number,
	apexY: number,
	ridgeAlongX: boolean,
	roofRGB: { number },
	trimRGB: { number },
	opts: BoxOpts?
)
	local midX = (r.minX + r.maxX) * 0.5
	local midZ = (r.minZ + r.maxZ) * 0.5
	if ridgeAlongX then
		addWedge(
			parts,
			prefix .. "_SlopeN",
			folder,
			{ minX = r.minX, maxX = r.maxX, minZ = r.minZ, maxZ = midZ - 0.04 },
			bottomY,
			apexY,
			"S",
			roofRGB,
			"Slate",
			opts
		)
		addWedge(
			parts,
			prefix .. "_SlopeS",
			folder,
			{ minX = r.minX, maxX = r.maxX, minZ = midZ + 0.04, maxZ = r.maxZ },
			bottomY,
			apexY,
			"N",
			roofRGB,
			"Slate",
			opts
		)
		addRect(
			parts,
			prefix .. "_RidgeCap",
			folder,
			{ minX = r.minX - 0.5, maxX = r.maxX + 0.5, minZ = midZ - 0.45, maxZ = midZ + 0.45 },
			apexY + 0.02,
			apexY + 0.42,
			trimRGB,
			"Metal",
			opts
		)
	else
		addWedge(
			parts,
			prefix .. "_SlopeW",
			folder,
			{ minX = r.minX, maxX = midX - 0.04, minZ = r.minZ, maxZ = r.maxZ },
			bottomY,
			apexY,
			"E",
			roofRGB,
			"Slate",
			opts
		)
		addWedge(
			parts,
			prefix .. "_SlopeE",
			folder,
			{ minX = midX + 0.04, maxX = r.maxX, minZ = r.minZ, maxZ = r.maxZ },
			bottomY,
			apexY,
			"W",
			roofRGB,
			"Slate",
			opts
		)
		addRect(
			parts,
			prefix .. "_RidgeCap",
			folder,
			{ minX = midX - 0.45, maxX = midX + 0.45, minZ = r.minZ - 0.5, maxZ = r.maxZ + 0.5 },
			apexY + 0.02,
			apexY + 0.42,
			trimRGB,
			"Metal",
			opts
		)
	end
end

local function addSteppedVietRoof(
	parts: { PartSpec },
	prefix: string,
	folder: string,
	r: Rect2D,
	baseEaveY: number,
	lowerApexY: number,
	upperApexY: number,
	ridgeAlongX: boolean,
	eaveRGB: { number },
	upperRGB: { number },
	trimRGB: { number },
	opts: BoxOpts?
)
	local sx = r.maxX - r.minX
	local sz = r.maxZ - r.minZ
	addGableRoof(parts, prefix .. "_Tier1", folder, r, baseEaveY, lowerApexY, ridgeAlongX, eaveRGB, trimRGB, opts)
	local insetX = math.min(3.5, sx * 0.16)
	local insetZ = math.min(2.6, sz * 0.16)
	local coreRect: Rect2D = {
		minX = r.minX + insetX,
		maxX = r.maxX - insetX,
		minZ = r.minZ + insetZ,
		maxZ = r.maxZ - insetZ,
	}
	local clerestoryBot = lowerApexY + 0.44
	local clerestoryTop = clerestoryBot + 1.15
	addRect(
		parts,
		prefix .. "_LanternBand",
		folder,
		coreRect,
		clerestoryBot,
		clerestoryTop,
		C.GLASS_JADE,
		"Glass",
		{ transparency = 0.35, tags = (opts and opts.tags) or BASE_TAGS }
	)
	local upperRect: Rect2D = {
		minX = coreRect.minX - 1.1,
		maxX = coreRect.maxX + 1.1,
		minZ = coreRect.minZ - 0.9,
		maxZ = coreRect.maxZ + 0.9,
	}
	addGableRoof(
		parts,
		prefix .. "_Tier2",
		folder,
		upperRect,
		clerestoryTop + 0.02,
		upperApexY,
		ridgeAlongX,
		upperRGB,
		trimRGB,
		opts
	)
end

local function addCylinderDisc(
	parts: { PartSpec },
	name: string,
	folder: string,
	cx: number,
	cz: number,
	diameter: number,
	bottomY: number,
	topY: number,
	colorRGB: { number },
	material: string,
	opts: BoxOpts?
)
	local h = topY - bottomY
	if h < 0.05 or diameter < 0.1 then
		return
	end
	local rad = diameter * 0.5
	local mOpts: BoxOpts = if opts then table.clone(opts) else {}
	local tier = mOpts.tierGroup or "DistrictMass"
	-- Roblox Cylinder axis is local X; rotate Z +90 deg so height aligns with world Y.
	table.insert(parts, {
		name = name,
		folder = folder,
		shapeKind = "Box",
		partShape = "Cylinder",
		pos = { cx, (bottomY + topY) * 0.5, cz },
		size = { h, diameter, diameter },
		rotDeg = { 0, 0, 90 },
		colorRGB = colorRGB,
		material = material,
		canCollide = if mOpts.canCollide ~= nil then mOpts.canCollide else true,
		transparency = mOpts.transparency or 0,
		tags = mOpts.tags or BASE_TAGS,
		attributes = mOpts.attributes,
		surfaceSign = mOpts.surfaceSign,
		tierGroup = tier,
		yRange = { bottomY, topY },
		zRange = { cz - rad, cz + rad },
		polyXY = {
			{ cx - rad, bottomY },
			{ cx + rad, bottomY },
			{ cx + rad, topY },
			{ cx - rad, topY },
		},
		polyXZ = {
			{ cx - rad, cz - rad },
			{ cx + rad, cz - rad },
			{ cx + rad, cz + rad },
			{ cx - rad, cz + rad },
		},
	})
end

local function addDiskZ(
	parts: { PartSpec },
	name: string,
	folder: string,
	cx: number,
	cz: number,
	cy: number,
	diam: number,
	thickness: number,
	colorRGB: { number },
	material: string,
	opts: BoxOpts?
)
	local rad = diam * 0.5
	local ht = thickness * 0.5
	local bottomY = cy - rad
	local topY = cy + rad
	local mOpts: BoxOpts = if opts then table.clone(opts) else {}
	local tier = mOpts.tierGroup or "DistrictMass"
	table.insert(parts, {
		name = name,
		folder = folder,
		shapeKind = "Box",
		partShape = "Cylinder",
		pos = { cx, cy, cz },
		size = { thickness, diam, diam },
		rotDeg = { 0, 90, 0 },
		colorRGB = colorRGB,
		material = material,
		canCollide = if mOpts.canCollide ~= nil then mOpts.canCollide else true,
		transparency = mOpts.transparency or 0,
		tags = mOpts.tags or BASE_TAGS,
		attributes = mOpts.attributes,
		surfaceSign = mOpts.surfaceSign,
		tierGroup = tier,
		yRange = { bottomY, topY },
		zRange = { cz - ht, cz + ht },
		polyXY = {
			{ cx - rad, bottomY },
			{ cx + rad, bottomY },
			{ cx + rad, topY },
			{ cx - rad, topY },
		},
		polyXZ = {
			{ cx - rad, cz - ht },
			{ cx + rad, cz - ht },
			{ cx + rad, cz + ht },
			{ cx - rad, cz + ht },
		},
	})
end

local function addOrientedBox(
	parts: { PartSpec },
	name: string,
	folder: string,
	cx: number,
	cz: number,
	yawDeg: number,
	widthX: number,
	lengthZ: number,
	bottomY: number,
	topY: number,
	colorRGB: { number },
	material: string,
	opts: BoxOpts?
)
	local sy = topY - bottomY
	if widthX < 0.05 or lengthZ < 0.05 or sy < 0.05 then
		return
	end
	local th = math.rad(yawDeg)
	local ct, st = math.cos(th), math.sin(th)
	local rx, rz = ct, st
	local bx, bz = -st, ct
	local cy = (bottomY + topY) * 0.5
	local hw, hd = widthX * 0.5, lengthZ * 0.5
	local matrix12 = { cx, cy, cz, rx, 0, bx, 0, 1, 0, rz, 0, bz }
	local minX =
		math.min(cx - rx * hw - bx * hd, cx + rx * hw - bx * hd, cx + rx * hw + bx * hd, cx - rx * hw + bx * hd)
	local maxX =
		math.max(cx - rx * hw - bx * hd, cx + rx * hw - bx * hd, cx + rx * hw + bx * hd, cx - rx * hw + bx * hd)
	local minZ =
		math.min(cz - rz * hw - bz * hd, cz + rz * hw - bz * hd, cz + rz * hw + bz * hd, cz - rz * hw + bz * hd)
	local maxZ =
		math.max(cz - rz * hw - bz * hd, cz + rz * hw - bz * hd, cz + rz * hw + bz * hd, cz - rz * hw + bz * hd)
	local tier = (opts and opts.tierGroup) or "DistrictMass"
	table.insert(parts, {
		name = name,
		folder = folder,
		shapeKind = "Box",
		pos = { cx, cy, cz },
		size = { widthX, sy, lengthZ },
		cframeMatrix = matrix12,
		colorRGB = colorRGB,
		material = material,
		canCollide = if opts and opts.canCollide ~= nil then opts.canCollide else true,
		transparency = opts and opts.transparency or 0,
		tags = (opts and opts.tags) or BASE_TAGS,
		attributes = opts and opts.attributes or nil,
		surfaceSign = opts and opts.surfaceSign or nil,
		tierGroup = tier,
		yRange = { bottomY, topY },
		zRange = { minZ, maxZ },
		polyXY = {
			{ minX, bottomY },
			{ maxX, bottomY },
			{ maxX, topY },
			{ minX, topY },
		},
		polyXZ = {
			{ cx - rx * hw - bx * hd, cz - rz * hw - bz * hd },
			{ cx + rx * hw - bx * hd, cz + rz * hw - bz * hd },
			{ cx + rx * hw + bx * hd, cz + rz * hw + bz * hd },
			{ cx - rx * hw + bx * hd, cz - rz * hw + bz * hd },
		},
	})
end

local function addOrientedGableRoof(
	parts: { PartSpec },
	prefix: string,
	folder: string,
	cx: number,
	cz: number,
	yawDeg: number,
	widthX: number,
	lengthZ: number,
	bottomY: number,
	apexY: number,
	roofRGB: { number },
	trimRGB: { number }
)
	local sy = apexY - bottomY
	if sy < 0.05 or widthX < 0.3 or lengthZ < 0.3 then
		return
	end
	local th = math.rad(yawDeg)
	local ct, st = math.cos(th), math.sin(th)
	local rx, rz = ct, st
	local bx, bz = -st, ct
	local cy = (bottomY + apexY) * 0.5
	local hw, hd = widthX * 0.5, lengthZ * 0.5
	local halfSlope = hw - 0.05

	local function emitHalf(
		sideTag: string,
		sign: number,
		colX_bx: number,
		colX_bz: number,
		colZ_rx: number,
		colZ_rz: number
	)
		local lx = sign * (hw * 0.5 + 0.025)
		local scx = cx + lx * rx
		local scz = cz + lx * rz
		local innerX = if sign < 0 then -0.05 else 0.05
		local outerX = sign * hw
		local p1x, p1z = cx + outerX * rx - bx * hd, cz + outerX * rz - bz * hd
		local p2x, p2z = cx + innerX * rx - bx * hd, cz + innerX * rz - bz * hd
		local p3x, p3z = cx + innerX * rx + bx * hd, cz + innerX * rz + bz * hd
		local p4x, p4z = cx + outerX * rx + bx * hd, cz + outerX * rz + bz * hd
		table.insert(parts, {
			name = prefix .. "_" .. sideTag,
			folder = folder,
			shapeKind = "Wedge",
			pos = { scx, cy, scz },
			size = { lengthZ, sy, halfSlope },
			cframeMatrix = { scx, cy, scz, colX_bx, 0, colZ_rx, 0, 1, 0, colX_bz, 0, colZ_rz },
			colorRGB = roofRGB,
			material = "Slate",
			canCollide = true,
			transparency = 0,
			tags = BASE_TAGS,
			tierGroup = "DistrictMass",
			yRange = { bottomY, apexY },
			zRange = { math.min(p1z, p2z, p3z, p4z), math.max(p1z, p2z, p3z, p4z) },
			polyXY = {
				{ math.min(p1x, p2x, p3x, p4x), bottomY },
				{ math.max(p1x, p2x, p3x, p4x), bottomY },
				{ math.max(p1x, p2x, p3x, p4x), apexY },
				{ math.min(p1x, p2x, p3x, p4x), apexY },
			},
			polyXZ = { { p1x, p1z }, { p2x, p2z }, { p3x, p3z }, { p4x, p4z } },
		})
	end

	-- Left half: high +Z_wedge -> +localX (rx, rz), X_wedge -> -localZ (-bx, -bz)
	emitHalf("SlopeL", -1, -bx, -bz, rx, rz)
	-- Right half: high +Z_wedge -> -localX (-rx, -rz), X_wedge -> +localZ (bx, bz)
	emitHalf("SlopeR", 1, bx, bz, -rx, -rz)
	addOrientedBox(
		parts,
		prefix .. "_RidgeCap",
		folder,
		cx,
		cz,
		yawDeg,
		0.72,
		lengthZ + 0.6,
		apexY + 0.02,
		apexY + 0.40,
		trimRGB,
		"Metal"
	)
end

local function addTree(
	parts: { PartSpec },
	namePrefix: string,
	x: number,
	z: number,
	scale: number,
	alternateLeaf: boolean?,
	baseY: number?
)
	local startY = baseY or 3.14
	local trunkTop = startY + 4.0 * scale
	local canopyBot = trunkTop + 0.05
	local canopyDiam = 5.0 * scale
	addBoxC(
		parts,
		namePrefix .. "_Trunk",
		CAMPUS_FOLDER,
		x,
		z,
		0.8 * scale,
		0.8 * scale,
		startY,
		trunkTop,
		C.TRUNK,
		"Wood"
	)
	addBoxC(
		parts,
		namePrefix .. "_Canopy",
		CAMPUS_FOLDER,
		x,
		z,
		canopyDiam,
		canopyDiam,
		canopyBot,
		canopyBot + canopyDiam * 0.92,
		if alternateLeaf then C.LEAF_B else C.LEAF_A,
		"Grass",
		{ partShape = "Ball" }
	)
end

local function addCopingBasin(
	parts: { PartSpec },
	prefix: string,
	r: Rect2D,
	rimWidth: number,
	bottomY: number,
	waterTopY: number,
	rimTopY: number,
	waterColor: { number }
)
	local inner: Rect2D = {
		minX = r.minX + rimWidth,
		maxX = r.maxX - rimWidth,
		minZ = r.minZ + rimWidth,
		maxZ = r.maxZ - rimWidth,
	}
	addRect(
		parts,
		prefix .. "_Water",
		CAMPUS_FOLDER,
		inner,
		bottomY,
		waterTopY,
		waterColor,
		"Glass",
		{ transparency = 0.14 }
	)
	addRect(
		parts,
		prefix .. "_RimN",
		CAMPUS_FOLDER,
		{ minX = r.minX, maxX = r.maxX, minZ = r.minZ, maxZ = inner.minZ - 0.02 },
		bottomY,
		rimTopY,
		C.STONE_PAVER,
		"Concrete"
	)
	addRect(
		parts,
		prefix .. "_RimS",
		CAMPUS_FOLDER,
		{ minX = r.minX, maxX = r.maxX, minZ = inner.maxZ + 0.02, maxZ = r.maxZ },
		bottomY,
		rimTopY,
		C.STONE_PAVER,
		"Concrete"
	)
	addRect(
		parts,
		prefix .. "_RimW",
		CAMPUS_FOLDER,
		{ minX = r.minX, maxX = inner.minX - 0.02, minZ = inner.minZ, maxZ = inner.maxZ },
		bottomY,
		rimTopY,
		C.STONE_PAVER,
		"Concrete"
	)
	addRect(
		parts,
		prefix .. "_RimE",
		CAMPUS_FOLDER,
		{ minX = inner.maxX + 0.02, maxX = r.maxX, minZ = inner.minZ, maxZ = inner.maxZ },
		bottomY,
		rimTopY,
		C.STONE_PAVER,
		"Concrete"
	)
end

-- =========================================================================
-- MODERN VIETNAMESE-HARMONIZED PERIMETER FENCE & TAM QUAN GATES
-- =========================================================================
local function buildModernPerimeterFence(parts: { PartSpec })
	local idx = 0
	local function nextId(prefix: string): string
		idx += 1
		return string.format("%s_%03d", prefix, idx)
	end

	-- 4 Sculptural Illuminated Corner Beacon Towers (White Lime + Terracotta Lacquer + LED Jade)
	local corners = {
		{ tag = "NW", x = 63.6, z = -276.4, sx = 1, sz = 1 },
		{ tag = "NE", x = 406.4, z = -276.4, sx = -1, sz = 1 },
		{ tag = "SW", x = 63.6, z = -136.6, sx = 1, sz = -1 },
		{ tag = "SE", x = 406.4, z = -136.6, sx = -1, sz = -1 },
	}
	for _, c in corners do
		addBoxC(
			parts,
			"UniFence_CornerBase_" .. c.tag,
			FENCE_FOLDER,
			c.x,
			c.z,
			2.8,
			2.8,
			2.92,
			4.45,
			C.DARK_SLATE_TILE,
			"Metal",
			{ tags = FENCE_TAGS }
		)
		addBoxC(
			parts,
			"UniFence_CornerMonolith_" .. c.tag,
			FENCE_FOLDER,
			c.x,
			c.z,
			1.5,
			1.5,
			4.47,
			11.4,
			C.LIME_STONE,
			"Concrete",
			{ tags = FENCE_TAGS }
		)
		addBoxC(
			parts,
			"UniFence_CornerLacquerFin_" .. c.tag,
			FENCE_FOLDER,
			c.x - c.sx * 1.02,
			c.z - c.sz * 1.02,
			0.42,
			0.42,
			4.47,
			12.6,
			C.LACQUER_RED,
			"Metal",
			{ tags = FENCE_TAGS }
		)
		addBoxC(
			parts,
			"UniFence_CornerLedBlade_" .. c.tag,
			FENCE_FOLDER,
			c.x + c.sx * 1.02,
			c.z + c.sz * 1.02,
			0.28,
			0.28,
			4.8,
			12.2,
			C.LED_JADE,
			"Neon",
			{ canCollide = false, tags = FENCE_TAGS }
		)
	end

	-- Parametric wave-crest glass & timber/slate louver bays
	local function addFenceRun(
		runName: string,
		horiz: boolean,
		fixedCoord: number,
		pStart: number,
		pEnd: number,
		phaseOffset: number,
		includePlanters: boolean,
		skipStartPier: boolean,
		skipEndPier: boolean
	)
		local totalLen = pEnd - pStart
		local bayCount = math.max(1, math.round(totalLen / 16))
		local bayStep = totalLen / bayCount
		for b = 0, bayCount do
			local u = pStart + bayStep * b
			local cx = if horiz then u else fixedCoord
			local cz = if horiz then fixedCoord else u
			local skipThisPier = (b == 0 and skipStartPier) or (b == bayCount and skipEndPier)
			if not skipThisPier then
				local pId = nextId("UniFence_Pier_" .. runName)
				addBoxC(
					parts,
					pId .. "_Core",
					FENCE_FOLDER,
					cx,
					cz,
					1.04,
					1.04,
					2.92,
					9.5,
					C.LIME_STONE,
					"Concrete",
					{ tags = FENCE_TAGS }
				)
				local ox = if horiz then cx else cx + 0.78
				local oz = if horiz then cz + 0.78 else cz
				addBoxC(
					parts,
					pId .. "_LacquerBlade",
					FENCE_FOLDER,
					ox,
					oz,
					0.30,
					0.30,
					3.2,
					10.1,
					C.LACQUER_RED,
					"Metal",
					{ tags = FENCE_TAGS }
				)
				addBoxC(
					parts,
					pId .. "_Led",
					FENCE_FOLDER,
					if horiz then cx else cx - 0.76,
					if horiz then cz - 0.76 else cz,
					0.16,
					0.16,
					4.6,
					9.3,
					C.LED_AMBER,
					"Neon",
					{ canCollide = false, tags = FENCE_TAGS }
				)
			end

			if b > 0 then
				local ua = pStart + bayStep * (b - 1) + (if b == 1 and skipStartPier then 0 else 0.72)
				local ub = pStart + bayStep * b - (if b == bayCount and skipEndPier then 0 else 0.72)
				local segLen = ub - ua
				if segLen >= 3.0 then
					local mid = (ua + ub) * 0.5
					local px = if horiz then mid else fixedCoord
					local pz = if horiz then fixedCoord else mid
					addBoxC(
						parts,
						nextId("UniFence_Plinth_" .. runName),
						FENCE_FOLDER,
						px,
						pz,
						if horiz then segLen else 1.0,
						if horiz then 1.0 else segLen,
						2.92,
						4.10,
						C.LIME_STONE,
						"Concrete",
						{ tags = FENCE_TAGS }
					)
					addBoxC(
						parts,
						nextId("UniFence_Sill_" .. runName),
						FENCE_FOLDER,
						px,
						pz,
						if horiz then segLen else 1.16,
						if horiz then 1.16 else segLen,
						4.12,
						4.38,
						C.DARK_SLATE_TILE,
						"Metal",
						{ tags = FENCE_TAGS }
					)
					addBoxC(
						parts,
						nextId("UniFence_Glass_" .. runName),
						FENCE_FOLDER,
						px,
						pz,
						if horiz then segLen - 0.2 else 0.16,
						if horiz then 0.16 else segLen - 0.2,
						4.40,
						7.65,
						C.GLASS_JADE,
						"Glass",
						{ transparency = 0.56, tags = FENCE_TAGS }
					)
					addBoxC(
						parts,
						nextId("UniFence_TopRibbon_" .. runName),
						FENCE_FOLDER,
						px,
						pz,
						if horiz then segLen else 0.48,
						if horiz then 0.48 else segLen,
						8.95,
						9.25,
						C.DARK_SLATE_TILE,
						"Metal",
						{ tags = FENCE_TAGS }
					)

					local finCount = math.max(3, math.floor(segLen / 3.0))
					for k = 1, finCount do
						local t = k / (finCount + 1)
						local fu = ua + segLen * t
						local wave = 0.75 * math.sin((b * 1.1 + t * math.pi * 2) + phaseOffset)
						local finTop = 7.95 + wave
						local finStyle = (b + k) % 4
						local finColor = if finStyle == 0
							then C.IMPERIAL_GOLD
							elseif finStyle == 2 then C.LIM_TIMBER
							else C.ANTHRACITE
						local finMat = if finStyle == 2 then "Wood" else "Metal"
						local sideShift = if k % 2 == 0 then 0.28 else -0.28
						local fx = if horiz then fu else fixedCoord + sideShift
						local fz = if horiz then fixedCoord + sideShift else fu
						addBoxC(
							parts,
							nextId("UniFence_WaveFin_" .. runName),
							FENCE_FOLDER,
							fx,
							fz,
							0.24,
							0.24,
							4.40,
							finTop,
							finColor,
							finMat,
							{ tags = FENCE_TAGS }
						)
					end

					if includePlanters and (b % 2 == 0) and segLen >= 8.0 then
						addBoxC(
							parts,
							nextId("UniFence_Planter_" .. runName),
							FENCE_FOLDER,
							mid,
							-137.9,
							5.2,
							0.85,
							3.14,
							3.72,
							C.GRASS_ROOF,
							"Grass",
							{ tags = FENCE_TAGS }
						)
					end
				end
			end
		end
	end

	addFenceRun("N", true, -276.4, 65.8, 404.2, 0.2, false, true, true)
	addFenceRun("SW", true, -136.6, 65.8, 111.5, 0.8, true, true, true)
	addFenceRun("SM", true, -136.6, 126.5, 258.9, 1.4, true, true, true)
	addFenceRun("SE", true, -136.6, 297.1, 404.2, 2.0, true, true, true)
	addFenceRun("WN", false, 63.6, -274.2, -193.7, 0.5, false, true, true)
	addFenceRun("WS", false, 63.6, -178.3, -138.8, 1.2, false, true, true)
	addFenceRun("EN", false, 406.4, -274.2, -225.7, 0.9, false, true, true)
	addFenceRun("ES", false, 406.4, -202.3, -138.8, 1.7, false, true, true)

	-- 1) CỔNG TAM QUAN ĐƯƠNG ĐẠI (Main Gate, X = 262..294, Z = -136.6 -> Z = -127.05)
	for _, side in { { tag = "W", gx = 260.4, dir = -1 }, { tag = "E", gx = 295.6, dir = 1 } } do
		addBoxC(
			parts,
			"UniGate_MainPylon_" .. side.tag,
			FENCE_FOLDER,
			side.gx,
			-136.6,
			2.5,
			2.4,
			2.92,
			13.80,
			C.LIME_STONE,
			"Concrete",
			{ tags = FENCE_TAGS }
		)
		addBoxC(
			parts,
			"UniGate_MainAccent_" .. side.tag,
			FENCE_FOLDER,
			side.gx + side.dir * 0.65,
			-134.95,
			0.65,
			0.65,
			3.20,
			13.78,
			C.LACQUER_RED,
			"Metal",
			{ tags = FENCE_TAGS }
		)
		addBoxC(
			parts,
			"UniGate_MainLight_" .. side.tag,
			FENCE_FOLDER,
			side.gx - side.dir * 0.65,
			-134.95,
			0.28,
			0.28,
			4.00,
			13.78,
			C.LED_AMBER,
			"Neon",
			{ canCollide = false, tags = FENCE_TAGS }
		)
	end
	addRect(
		parts,
		"UniGate_MainWingBeam",
		FENCE_FOLDER,
		{ minX = 258.2, maxX = 297.8, minZ = -138.4, maxZ = -134.8 },
		13.85,
		15.20,
		C.LIME_STONE,
		"Concrete",
		{ tags = FENCE_TAGS }
	)
	addRect(
		parts,
		"UniGate_MainGoldBeam",
		FENCE_FOLDER,
		{ minX = 257.2, maxX = 298.8, minZ = -138.1, maxZ = -135.1 },
		15.22,
		15.98,
		C.IMPERIAL_GOLD,
		"Metal",
		{ tags = FENCE_TAGS }
	)
	-- Contemporary Vietnamese Pitched Roof over the Main Gate Beam
	addGableRoof(
		parts,
		"UniGate_MainVietRoof",
		FENCE_FOLDER,
		{ minX = 256.2, maxX = 299.8, minZ = -138.8, maxZ = -134.4 },
		16.02,
		18.60,
		true,
		C.DARK_SLATE_TILE,
		C.LACQUER_RED,
		{ tags = FENCE_TAGS }
	)
	addRect(
		parts,
		"UniGate_MainSignPanel",
		FENCE_FOLDER,
		{ minX = 263.5, maxX = 292.5, minZ = -134.76, maxZ = -134.26 },
		13.88,
		15.88,
		C.DARK_SLATE_TILE,
		"Metal",
		{
			tags = FENCE_TAGS,
			surfaceSign = {
				face = "Back",
				text = "KHUÔN VIÊN ĐẠI HỌC • CỔNG CHÍNH",
				bgRGB = { 176, 56, 36 },
				textRGB = { 255, 255, 255 },
				accentRGB = { 218, 174, 78 },
				canvasSize = { 986, 68 },
			},
		}
	)
	addRect(
		parts,
		"UniGate_MainThreshold_In",
		FENCE_FOLDER,
		{ minX = 262.0, maxX = 294.0, minZ = -138.48, maxZ = -135.02 },
		3.14,
		3.28,
		C.PLAZA_BRICK,
		"Concrete",
		{ tags = FENCE_TAGS }
	)
	addRect(
		parts,
		"UniGate_MainThreshold_Out",
		FENCE_FOLDER,
		{ minX = 262.0, maxX = 294.0, minZ = -134.98, maxZ = -127.05 },
		2.52,
		3.28,
		C.PLAZA_BRICK,
		"Concrete",
		{ tags = FENCE_TAGS }
	)

	-- 2) SPORTS / STUDENT GATE (X = 113..125, aligned onto DaiHoc_South crosswalk X=115..123, Z=-128.0)
	for _, side in { { tag = "W", gx = 112.4 }, { tag = "E", gx = 125.6 } } do
		addBoxC(
			parts,
			"UniGate_SportsPylon_" .. side.tag,
			FENCE_FOLDER,
			side.gx,
			-136.6,
			1.5,
			1.6,
			2.92,
			10.60,
			C.DARK_SLATE_TILE,
			"Metal",
			{ tags = FENCE_TAGS }
		)
		addBoxC(
			parts,
			"UniGate_SportsBlade_" .. side.tag,
			FENCE_FOLDER,
			side.gx,
			-135.4,
			0.55,
			0.55,
			3.30,
			10.58,
			C.LACQUER_RED,
			"Metal",
			{ tags = FENCE_TAGS }
		)
	end
	addRect(
		parts,
		"UniGate_SportsPortalHeader",
		FENCE_FOLDER,
		{ minX = 111.4, maxX = 126.6, minZ = -137.6, maxZ = -135.6 },
		10.65,
		11.35,
		C.LIME_STONE,
		"Concrete",
		{ tags = FENCE_TAGS }
	)
	addGableRoof(
		parts,
		"UniGate_SportsRoof",
		FENCE_FOLDER,
		{ minX = 110.8, maxX = 127.2, minZ = -138.0, maxZ = -135.2 },
		11.38,
		12.75,
		true,
		C.DARK_SLATE_TILE,
		C.IMPERIAL_GOLD,
		{ tags = FENCE_TAGS }
	)
	addRect(
		parts,
		"UniGate_SportsThreshold_In",
		FENCE_FOLDER,
		{ minX = 113.5, maxX = 124.5, minZ = -138.95, maxZ = -135.02 },
		2.92,
		3.26,
		C.STONE_PAVER,
		"Concrete",
		{ tags = FENCE_TAGS }
	)
	addRect(
		parts,
		"UniGate_SportsThreshold_Out",
		FENCE_FOLDER,
		{ minX = 113.5, maxX = 124.5, minZ = -134.98, maxZ = -128.05 },
		2.52,
		3.28,
		C.STONE_PAVER,
		"Concrete",
		{ tags = FENCE_TAGS }
	)

	-- 3) WEST DORM PEDESTRIAN GATE (X = 63.6, Z = -192..-180 — clear of SignBoard at Z=-210.5..-199.5)
	for _, side in { { tag = "N", gz = -192.8 }, { tag = "S", gz = -179.2 } } do
		addBoxC(
			parts,
			"UniGate_WestPylon_" .. side.tag,
			FENCE_FOLDER,
			63.6,
			side.gz,
			1.6,
			1.4,
			2.92,
			10.40,
			C.LIME_STONE,
			"Concrete",
			{ tags = FENCE_TAGS }
		)
		addBoxC(
			parts,
			"UniGate_WestBlade_" .. side.tag,
			FENCE_FOLDER,
			62.45,
			side.gz,
			0.50,
			0.50,
			3.30,
			10.38,
			C.LACQUER_RED,
			"Metal",
			{ tags = FENCE_TAGS }
		)
	end
	addRect(
		parts,
		"UniGate_WestPortalHeader",
		FENCE_FOLDER,
		{ minX = 62.6, maxX = 64.6, minZ = -193.6, maxZ = -178.4 },
		10.45,
		11.15,
		C.DARK_SLATE_TILE,
		"Metal",
		{ tags = FENCE_TAGS }
	)
	addGableRoof(
		parts,
		"UniGate_WestRoof",
		FENCE_FOLDER,
		{ minX = 62.1, maxX = 65.1, minZ = -194.2, maxZ = -177.8 },
		11.18,
		12.50,
		false,
		C.DARK_SLATE_TILE,
		C.IMPERIAL_GOLD,
		{ tags = FENCE_TAGS }
	)
	addRect(
		parts,
		"UniGate_WestThreshold_In",
		FENCE_FOLDER,
		{ minX = 62.02, maxX = 65.05, minZ = -191.8, maxZ = -180.2 },
		2.92,
		3.26,
		C.STONE_PAVER,
		"Concrete",
		{ tags = FENCE_TAGS }
	)
	addRect(
		parts,
		"UniGate_WestThreshold_Out",
		FENCE_FOLDER,
		{ minX = 57.05, maxX = 61.98, minZ = -191.8, maxZ = -180.2 },
		2.52,
		3.28,
		C.STONE_PAVER,
		"Concrete",
		{ tags = FENCE_TAGS }
	)

	-- 4) EAST PARKING & LOTUS GATE (X = 406.4, Z = -224..-204)
	for _, side in { { tag = "N", gz = -224.8 }, { tag = "S", gz = -203.2 } } do
		addBoxC(
			parts,
			"UniGate_EastPylon_" .. side.tag,
			FENCE_FOLDER,
			406.4,
			side.gz,
			1.6,
			1.5,
			2.92,
			10.60,
			C.DARK_SLATE_TILE,
			"Metal",
			{ tags = FENCE_TAGS }
		)
		addBoxC(
			parts,
			"UniGate_EastBlade_" .. side.tag,
			FENCE_FOLDER,
			407.55,
			side.gz,
			0.50,
			0.55,
			3.30,
			10.58,
			C.LACQUER_RED,
			"Metal",
			{ tags = FENCE_TAGS }
		)
	end
	addRect(
		parts,
		"UniGate_EastPortalHeader",
		FENCE_FOLDER,
		{ minX = 405.4, maxX = 407.4, minZ = -225.8, maxZ = -202.2 },
		10.65,
		11.45,
		C.LIME_STONE,
		"Concrete",
		{ tags = FENCE_TAGS }
	)
	addGableRoof(
		parts,
		"UniGate_EastRoof",
		FENCE_FOLDER,
		{ minX = 404.9, maxX = 407.9, minZ = -226.4, maxZ = -201.6 },
		11.48,
		12.80,
		false,
		C.DARK_SLATE_TILE,
		C.IMPERIAL_GOLD,
		{ tags = FENCE_TAGS }
	)
	addRect(
		parts,
		"UniGate_EastThreshold_In",
		FENCE_FOLDER,
		{ minX = 404.95, maxX = 407.98, minZ = -223.8, maxZ = -204.2 },
		2.92,
		3.26,
		C.ASPHALT,
		"Asphalt",
		{ tags = FENCE_TAGS }
	)
	addRect(
		parts,
		"UniGate_EastThreshold_Out",
		FENCE_FOLDER,
		{ minX = 408.02, maxX = 412.95, minZ = -223.8, maxZ = -204.2 },
		2.52,
		3.28,
		C.ASPHALT,
		"Asphalt",
		{ tags = FENCE_TAGS }
	)
end

-- =========================================================================
-- CONTEMPORARY VIETNAMESE UNIVERSITY CAMPUS ARCHITECTURE (19 ZONES + LAKES)
-- =========================================================================
function UniversityCampusBuilder.build(): { PartSpec }
	local parts: { PartSpec } = {}

	-- Layer 1: Continuous Interior Campus Lawn (X=65.2..404.8, Z=-274.8..-139.0)
	addRect(
		parts,
		"Uni_CampusBaseLawn",
		CAMPUS_FOLDER,
		{ minX = 65.2, maxX = 404.8, minZ = -274.8, maxZ = -139.0 },
		2.92,
		3.12,
		C.GRASS_CAMPUS,
		"Grass"
	)

	-- Layer 2: Walkways, Plazas, Sports Courts & Basins (Y = 3.14 .. 3.30)
	addRect(
		parts,
		"Uni_Boulevard_Spine",
		CAMPUS_FOLDER,
		{ minX = 65.2, maxX = 380.4, minZ = -171.6, maxZ = -165.0 },
		3.14,
		3.30,
		C.STONE_PAVER,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_SportsGate_Corridor",
		CAMPUS_FOLDER,
		{ minX = 113.5, maxX = 124.5, minZ = -164.8, maxZ = -164.2 },
		3.14,
		3.30,
		C.STONE_PAVER,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_SW_ParkWalk_W",
		CAMPUS_FOLDER,
		{ minX = 99.6, maxX = 103.6, minZ = -164.8, maxZ = -139.0 },
		3.14,
		3.30,
		C.STONE_PAVER,
		"Concrete"
	)

	-- SW Natural Pond
	addCopingBasin(
		parts,
		"Uni_SW_GreenPond",
		{ minX = 68.0, maxX = 98.5, minZ = -163.5, maxZ = -140.5 },
		1.2,
		3.14,
		3.26,
		3.34,
		C.WATER_LOTUS
	)

	-- (16) Sân Bóng Đá — Twin Synthetic Turf Pitches + Warm Terracotta Dugout Benches
	addRect(
		parts,
		"Uni_16_Soccer_PitchN",
		CAMPUS_FOLDER,
		{ minX = 104.2, maxX = 166.0, minZ = -164.0, maxZ = -152.2 },
		3.14,
		3.30,
		C.GRASS_TURF_B,
		"Grass"
	)
	addRect(
		parts,
		"Uni_16_Soccer_PitchS",
		CAMPUS_FOLDER,
		{ minX = 104.2, maxX = 166.0, minZ = -151.6, maxZ = -139.2 },
		3.14,
		3.30,
		C.GRASS_TURF_A,
		"Grass"
	)
	for _, pz in { { tag = "N", z = -158.1 }, { tag = "S", z = -145.4 } } do
		addBoxC(
			parts,
			"Uni_16_Soccer_MidLine_" .. pz.tag,
			CAMPUS_FOLDER,
			135.1,
			pz.z,
			0.35,
			10.6,
			3.31,
			3.37,
			C.GOLD_WHITE,
			"SmoothPlastic"
		)
		addBoxC(
			parts,
			"Uni_16_Soccer_GoalW_" .. pz.tag,
			CAMPUS_FOLDER,
			105.6,
			pz.z,
			1.2,
			4.4,
			3.31,
			5.2,
			C.LIME_STONE,
			"Metal"
		)
		addBoxC(
			parts,
			"Uni_16_Soccer_GoalE_" .. pz.tag,
			CAMPUS_FOLDER,
			164.6,
			pz.z,
			1.2,
			4.4,
			3.31,
			5.2,
			C.LIME_STONE,
			"Metal"
		)
	end

	-- (17) Sân Võ Ngoài Trời — Timber-Framed Tropical Courtyard Pavilions (Vietnamese Courtyard Feel)
	addRect(
		parts,
		"Uni_17_SanVo2_Apron",
		CAMPUS_FOLDER,
		{ minX = 171.0, maxX = 219.0, minZ = -164.0, maxZ = -139.2 },
		3.14,
		3.30,
		C.STONE_PAVER,
		"Concrete"
	)
	for i, rx in { 183.0, 207.0 } do
		addBoxC(
			parts,
			"Uni_17_SanVo2_Mat_" .. i,
			CAMPUS_FOLDER,
			rx,
			-151.6,
			18.0,
			19.0,
			3.32,
			3.40,
			C.COURT_TEAL,
			"SmoothPlastic"
		)
		for _, pz in { -162.5, -140.7 } do
			addBoxC(
				parts,
				string.format("Uni_17_Post_%d_%d", i, math.abs(pz)),
				CAMPUS_FOLDER,
				rx - 9.5,
				pz,
				0.60,
				0.60,
				3.32,
				8.2,
				C.LIM_TIMBER,
				"Wood"
			)
			addBoxC(
				parts,
				string.format("Uni_17_PostR_%d_%d", i, math.abs(pz)),
				CAMPUS_FOLDER,
				rx + 9.5,
				pz,
				0.60,
				0.60,
				3.32,
				8.2,
				C.LIM_TIMBER,
				"Wood"
			)
		end
		addBoxC(
			parts,
			"Uni_17_TimberEaveFrame_" .. i,
			CAMPUS_FOLDER,
			rx,
			-151.6,
			20.8,
			23.0,
			8.22,
			8.52,
			C.BAMBOO_TAN,
			"Wood"
		)
		addGableRoof(
			parts,
			"Uni_17_PitchRoof_" .. i,
			CAMPUS_FOLDER,
			{ minX = rx - 10.6, maxX = rx + 10.6, minZ = -163.2, maxZ = -140.0 },
			8.54,
			10.65,
			false,
			C.GLASS_JADE,
			C.LACQUER_RED,
			{ transparency = 0.36 }
		)
	end

	-- Grand Front Plaza in front of Tòa Khuê Văn — Terracotta & Stone Đông Sơn Inlay
	addRect(
		parts,
		"Uni_01_FrontPlaza",
		CAMPUS_FOLDER,
		{ minX = 224.0, maxX = 337.0, minZ = -164.2, maxZ = -138.50 },
		3.14,
		3.30,
		C.WARM_STONE,
		"Concrete"
	)
	addBoxC(
		parts,
		"Uni_01_FrontPlaza_BrickCarpet",
		CAMPUS_FOLDER,
		280.5,
		-151.35,
		34.0,
		24.0,
		3.31,
		3.36,
		C.PLAZA_BRICK,
		"Concrete"
	)
	addCylinderDisc(
		parts,
		"Uni_01_FrontPlaza_OuterRing",
		CAMPUS_FOLDER,
		280.5,
		-151.35,
		15.0,
		3.37,
		3.41,
		C.DARK_SLATE_TILE,
		"Metal"
	)
	addCylinderDisc(
		parts,
		"Uni_01_FrontPlaza_DongSonDisc",
		CAMPUS_FOLDER,
		280.5,
		-151.35,
		8.8,
		3.42,
		3.48,
		C.IMPERIAL_GOLD,
		"Metal"
	)

	-- (18) Sân Bóng Rổ Đôi — Jade Teal & Terracotta Clay Courts
	addRect(
		parts,
		"Uni_18_Basketball_Deck",
		CAMPUS_FOLDER,
		{ minX = 342.0, maxX = 399.0, minZ = -164.0, maxZ = -139.2 },
		3.14,
		3.30,
		C.COURT_TEAL,
		"Concrete"
	)
	for ci, cx in { 356.5, 384.5 } do
		addBoxC(
			parts,
			"Uni_18_BBall_ClayKey_" .. ci,
			CAMPUS_FOLDER,
			cx,
			-151.6,
			20.0,
			14.0,
			3.31,
			3.36,
			C.COURT_CLAY,
			"SmoothPlastic"
		)
		addBoxC(
			parts,
			"Uni_18_BBall_CenterLine_" .. ci,
			CAMPUS_FOLDER,
			cx,
			-151.6,
			21.5,
			0.3,
			3.37,
			3.41,
			C.GOLD_WHITE,
			"SmoothPlastic"
		)
		for _, hz in { { tag = "N", z = -162.4, dz = 1 }, { tag = "S", z = -140.8, dz = -1 } } do
			addBoxC(
				parts,
				string.format("Uni_18_HoopPole_%d_%s", ci, hz.tag),
				CAMPUS_FOLDER,
				cx,
				hz.z,
				0.45,
				0.45,
				3.31,
				8.6,
				C.LIME_STONE,
				"Metal"
			)
			addBoxC(
				parts,
				string.format("Uni_18_Backboard_%d_%s", ci, hz.tag),
				CAMPUS_FOLDER,
				cx,
				hz.z + hz.dz * 0.65,
				3.6,
				0.25,
				7.2,
				9.4,
				C.GLASS_JADE,
				"Glass",
				{ transparency = 0.25 }
			)
			addBoxC(
				parts,
				string.format("Uni_18_Rim_%d_%s", ci, hz.tag),
				CAMPUS_FOLDER,
				cx,
				hz.z + hz.dz * 1.25,
				1.3,
				0.9,
				7.6,
				7.85,
				C.LACQUER_RED,
				"Metal"
			)
		end
	end

	-- (19) Khu Gửi Xe Đông — Pitched Timber-Frame Solar Canopies
	addRect(
		parts,
		"Uni_19_Parking_Asphalt",
		CAMPUS_FOLDER,
		{ minX = 381.0, maxX = 404.0, minZ = -272.0, maxZ = -165.0 },
		3.14,
		3.30,
		C.ASPHALT,
		"Asphalt"
	)
	for py = 1, 5 do
		local pz = -260 + (py - 1) * 20
		if math.abs(pz + 214) > 12 then
			addBoxC(
				parts,
				"Uni_19_CanopyColL_" .. py,
				CAMPUS_FOLDER,
				386.5,
				pz,
				0.55,
				0.55,
				3.32,
				7.20,
				C.LIM_TIMBER,
				"Wood"
			)
			addBoxC(
				parts,
				"Uni_19_CanopyColR_" .. py,
				CAMPUS_FOLDER,
				398.5,
				pz,
				0.55,
				0.55,
				3.32,
				7.20,
				C.LIM_TIMBER,
				"Wood"
			)
			addGableRoof(
				parts,
				"Uni_19_SolarCanopy_" .. py,
				CAMPUS_FOLDER,
				{ minX = 384.0, maxX = 401.0, minZ = pz - 4.8, maxZ = pz + 4.8 },
				7.22,
				8.55,
				true,
				C.SOLAR_NAVY,
				C.BAMBOO_TAN
			)
		end
		addBoxC(
			parts,
			"Uni_19_LaneStripe_" .. py,
			CAMPUS_FOLDER,
			392.5,
			pz - 7,
			15.0,
			0.28,
			3.31,
			3.35,
			C.GOLD_WHITE,
			"SmoothPlastic"
		)
	end

	-- =====================================================================
	-- (1) TÒA KHUÊ VĂN ĐƯƠNG ĐẠI — TAM QUAN PORTAL + TWO-TIER VIETNAMESE ROOFS + TIMBER LOUVERS
	-- (Located at South Landmark Showcase X = 224..337, Z = -191..-172.5)
	-- =====================================================================
	-- Open Central Tam Quan Portal Paver connecting Front Plaza straight through to Lotus Lake
	addRect(
		parts,
		"Uni_01_PortalPaver",
		CAMPUS_FOLDER,
		{ minX = 270.0, maxX = 291.0, minZ = -191.8, maxZ = -171.8 },
		3.14,
		3.30,
		C.PLAZA_BRICK,
		"Concrete"
	)

	-- 4 Lim Timber Portal Colonnade Columns raising the Central Khuê Văn Lantern Pavilion
	for _, px in { 271.2, 289.8 } do
		for _, pz in { -189.8, -173.4 } do
			addBoxC(
				parts,
				string.format("Uni_01_PortalCol_%d_%d", math.floor(px), math.abs(pz)),
				CAMPUS_FOLDER,
				px,
				pz,
				1.5,
				1.5,
				4.12,
				10.60,
				C.LIM_TIMBER,
				"Wood"
			)
			addBoxC(
				parts,
				string.format("Uni_01_ColPlinth_%d_%d", math.floor(px), math.abs(pz)),
				CAMPUS_FOLDER,
				px,
				pz,
				1.85,
				1.85,
				3.32,
				4.10,
				C.DARK_SLATE_TILE,
				"Concrete"
			)
		end
	end

	-- Central Floating Khuê Văn Glass Hall above the open Tam Quan breezeway (Y = 10.62 .. 19.20)
	addRect(
		parts,
		"Uni_01_CenterBaseSlab",
		CAMPUS_FOLDER,
		{ minX = 269.8, maxX = 291.2, minZ = -191.0, maxZ = -172.2 },
		10.62,
		11.65,
		C.LIME_STONE,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_01_CenterGlassDrum",
		CAMPUS_FOLDER,
		{ minX = 270.6, maxX = 290.4, minZ = -190.2, maxZ = -173.0 },
		11.67,
		18.20,
		C.GLASS_DEEP,
		"Glass"
	)
	-- Circular Khuê Văn Các Bronze & Amber Glowing Rose Medallion (Front & Back axis!)
	for _, mSide in { { tag = "S", cz = -172.45, dz = 1 }, { tag = "N", cz = -190.75, dz = -1 } } do
		addDiskZ(
			parts,
			"Uni_01_KhueVanRing_" .. mSide.tag,
			CAMPUS_FOLDER,
			280.5,
			mSide.cz,
			14.95,
			5.4,
			0.50,
			C.IMPERIAL_GOLD,
			"Metal"
		)
		addDiskZ(
			parts,
			"Uni_01_KhueVanGlow_" .. mSide.tag,
			CAMPUS_FOLDER,
			280.5,
			mSide.cz + mSide.dz * 0.34,
			14.95,
			3.4,
			0.14,
			C.LED_AMBER,
			"Neon",
			{ canCollide = false }
		)
	end
	addRect(
		parts,
		"Uni_01_CenterCornice",
		CAMPUS_FOLDER,
		{ minX = 268.4, maxX = 292.6, minZ = -192.0, maxZ = -171.2 },
		18.22,
		19.10,
		C.LACQUER_RED,
		"Metal"
	)
	-- Monumental Two-Tier Vietnamese Pavilion Roof crowning the center hall (Y = 19.12 .. 25.4)
	addSteppedVietRoof(
		parts,
		"Uni_01_CenterVietRoof",
		CAMPUS_FOLDER,
		{ minX = 268.0, maxX = 293.0, minZ = -193.0, maxZ = -170.2 },
		19.12,
		21.60,
		25.40,
		true,
		C.DARK_SLATE_TILE,
		C.DARK_SLATE_TILE,
		C.IMPERIAL_GOLD
	)

	-- Symmetrical West & East Bamboo-Louver Veranda Wings (NO alpha black-white checkerboards!)
	local wings = {
		{ tag = "WOuter", minX = 223.8, maxX = 243.4, minZ = -189.2, maxZ = -174.0, l1 = 8.8, l2 = 12.8, rTop = 15.8 },
		{ tag = "WInner", minX = 246.6, maxX = 265.8, minZ = -190.2, maxZ = -173.0, l1 = 9.6, l2 = 15.4, rTop = 18.8 },
		{ tag = "EInner", minX = 295.2, maxX = 314.4, minZ = -190.2, maxZ = -173.0, l1 = 9.6, l2 = 15.4, rTop = 18.8 },
		{ tag = "EOuter", minX = 317.6, maxX = 337.2, minZ = -189.2, maxZ = -174.0, l1 = 8.8, l2 = 12.8, rTop = 15.8 },
	}
	local finIdx = 0
	for _, w in wings do
		-- Ground Veranda Base in Bat Tràng Brick & Recessed Jade Glass
		addRect(
			parts,
			"Uni_01_" .. w.tag .. "_BrickBase",
			CAMPUS_FOLDER,
			{ minX = w.minX, maxX = w.maxX, minZ = w.minZ, maxZ = w.maxZ },
			3.32,
			4.30,
			C.BAT_TRANG_BRICK,
			"Brick"
		)
		addRect(
			parts,
			"Uni_01_" .. w.tag .. "_GlassL1",
			CAMPUS_FOLDER,
			{ minX = w.minX + 0.8, maxX = w.maxX - 0.8, minZ = w.minZ + 0.8, maxZ = w.maxZ - 0.8 },
			4.32,
			w.l1,
			C.GLASS_DEEP,
			"Glass"
		)
		-- Wide White Lime Mid-Slab Balcony + Hanging Green Terrace Box
		addRect(
			parts,
			"Uni_01_" .. w.tag .. "_MidSlab",
			CAMPUS_FOLDER,
			{ minX = w.minX - 0.6, maxX = w.maxX + 0.6, minZ = w.minZ - 0.9, maxZ = w.maxZ + 0.9 },
			w.l1 + 0.02,
			w.l1 + 0.85,
			C.LIME_STONE,
			"Concrete"
		)
		addRect(
			parts,
			"Uni_01_" .. w.tag .. "_PlanterS",
			CAMPUS_FOLDER,
			{ minX = w.minX, maxX = w.maxX, minZ = w.maxZ + 0.05, maxZ = w.maxZ + 0.85 },
			w.l1 + 0.87,
			w.l1 + 1.45,
			C.GRASS_ROOF,
			"Grass"
		)
		-- Second Floor Glazed Studio Volume
		addRect(
			parts,
			"Uni_01_" .. w.tag .. "_GlassL2",
			CAMPUS_FOLDER,
			{ minX = w.minX + 0.4, maxX = w.maxX - 0.4, minZ = w.minZ + 0.4, maxZ = w.maxZ - 0.4 },
			w.l1 + 0.87,
			w.l2,
			C.GLASS_JADE,
			"Glass",
			{ transparency = 0.25 }
		)
		addRect(
			parts,
			"Uni_01_" .. w.tag .. "_EaveBeam",
			CAMPUS_FOLDER,
			{ minX = w.minX - 0.7, maxX = w.maxX + 0.7, minZ = w.minZ - 1.0, maxZ = w.maxZ + 1.0 },
			w.l2 + 0.02,
			w.l2 + 0.65,
			C.LACQUER_RED,
			"Metal"
		)
		-- Crisp Pitched Slate Roof crowning every wing
		addGableRoof(
			parts,
			"Uni_01_" .. w.tag .. "_Roof",
			CAMPUS_FOLDER,
			{ minX = w.minX - 1.0, maxX = w.maxX + 1.0, minZ = w.minZ - 1.2, maxZ = w.maxZ + 1.2 },
			w.l2 + 0.67,
			w.rTop,
			true,
			C.DARK_SLATE_TILE,
			C.IMPERIAL_GOLD
		)

		-- Vertical Bamboo / Lim Timber Brise-Soleil Sun Fins along South & North facades (clean architectural rhythm!)
		local finStep = 3.2
		local spanX = w.maxX - w.minX
		local fCount = math.max(3, math.floor(spanX / finStep))
		for k = 1, fCount do
			local fx = w.minX + (k / (fCount + 1)) * spanX
			finIdx += 1
			addBoxC(
				parts,
				"Uni_01_TimberFinS_" .. finIdx,
				CAMPUS_FOLDER,
				fx,
				w.maxZ + 0.16,
				0.34,
				0.34,
				4.32,
				w.l1,
				C.LIM_TIMBER,
				"Wood"
			)
			addBoxC(
				parts,
				"Uni_01_TimberFinN_" .. finIdx,
				CAMPUS_FOLDER,
				fx,
				w.minZ - 0.16,
				0.34,
				0.34,
				4.32,
				w.l1,
				C.LIM_TIMBER,
				"Wood"
			)
			addBoxC(
				parts,
				"Uni_01_BambooFinS_" .. finIdx,
				CAMPUS_FOLDER,
				fx,
				w.maxZ - 0.12,
				0.28,
				0.30,
				w.l1 + 0.87,
				w.l2,
				C.BAMBOO_TAN,
				"Wood"
			)
			addBoxC(
				parts,
				"Uni_01_BambooFinN_" .. finIdx,
				CAMPUS_FOLDER,
				fx,
				w.minZ + 0.12,
				0.28,
				0.30,
				w.l1 + 0.87,
				w.l2,
				C.BAMBOO_TAN,
				"Wood"
			)
		end
	end

	-- =====================================================================
	-- (15) VÕ ĐƯỜNG ĐA NĂNG TRUYỀN THỐNG (West of Main Pavilion, East of Dorms)
	-- =====================================================================
	addRect(
		parts,
		"Uni_15_SanVo1_Pad",
		CAMPUS_FOLDER,
		{ minX = 186.0, maxX = 219.0, minZ = -208.0, maxZ = -174.0 },
		3.14,
		3.30,
		C.STONE_PAVER,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_15_SanVo1_BrickBase",
		CAMPUS_FOLDER,
		{ minX = 188.0, maxX = 217.0, minZ = -206.0, maxZ = -176.0 },
		3.32,
		5.4,
		C.BAT_TRANG_BRICK,
		"Brick"
	)
	addRect(
		parts,
		"Uni_15_SanVo1_HallWall",
		CAMPUS_FOLDER,
		{ minX = 188.2, maxX = 216.8, minZ = -205.8, maxZ = -176.2 },
		5.42,
		9.2,
		C.LIME_STONE,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_15_SanVo1_WoodTrim",
		CAMPUS_FOLDER,
		{ minX = 187.0, maxX = 218.0, minZ = -206.6, maxZ = -175.4 },
		9.22,
		9.8,
		C.LIM_TIMBER,
		"Wood"
	)
	addSteppedVietRoof(
		parts,
		"Uni_15_SanVo1_VietRoof",
		CAMPUS_FOLDER,
		{ minX = 186.4, maxX = 218.6, minZ = -207.2, maxZ = -174.8 },
		9.82,
		11.90,
		14.80,
		false,
		C.DARK_SLATE_TILE,
		C.DARK_SLATE_TILE,
		C.LACQUER_RED
	)

	-- =====================================================================
	-- HỒ SEN + THỦY ĐÌNH VỌNG NGUYỆT & CẦU GỖ ZIC-ZAC
	-- =====================================================================
	addCopingBasin(
		parts,
		"Uni_LotusLake_CoveSW",
		{ minX = 224.0, maxX = 263.5, minZ = -214.0, maxZ = -194.0 },
		1.2,
		3.14,
		3.26,
		3.36,
		C.WATER_LOTUS
	)
	-- Asymmetric timber lotus viewing pier + stepped deck extending over Lotus Cove
	addRect(
		parts,
		"Uni_Lotus_AlphaPier_Arm1",
		CAMPUS_FOLDER,
		{ minX = 274.0, maxX = 287.0, minZ = -197.5, maxZ = -192.2 },
		3.42,
		3.74,
		C.LIM_TIMBER,
		"Wood"
	)
	addRect(
		parts,
		"Uni_Lotus_AlphaPier_Deck",
		CAMPUS_FOLDER,
		{ minX = 281.0, maxX = 294.0, minZ = -203.0, maxZ = -197.6 },
		3.42,
		3.76,
		C.LIM_TIMBER,
		"Wood"
	)

	addRect(
		parts,
		"Uni_LotusLake_WaterW",
		CAMPUS_FOLDER,
		{ minX = 264.0, maxX = 301.8, minZ = -242.0, maxZ = -195.0 },
		3.14,
		3.28,
		C.WATER_LOTUS,
		"Glass",
		{ transparency = 0.14 }
	)
	addRect(
		parts,
		"Uni_LotusLake_WaterE",
		CAMPUS_FOLDER,
		{ minX = 336.2, maxX = 376.5, minZ = -242.0, maxZ = -195.0 },
		3.14,
		3.28,
		C.WATER_LOTUS,
		"Glass",
		{ transparency = 0.14 }
	)
	addRect(
		parts,
		"Uni_LotusLake_WaterN",
		CAMPUS_FOLDER,
		{ minX = 302.0, maxX = 336.0, minZ = -242.0, maxZ = -226.2 },
		3.14,
		3.28,
		C.WATER_LOTUS,
		"Glass",
		{ transparency = 0.14 }
	)
	addRect(
		parts,
		"Uni_LotusLake_WaterS",
		CAMPUS_FOLDER,
		{ minX = 302.0, maxX = 336.0, minZ = -203.8, maxZ = -195.0 },
		3.14,
		3.28,
		C.WATER_LOTUS,
		"Glass",
		{ transparency = 0.14 }
	)
	addRect(
		parts,
		"Uni_LotusLake_RimN",
		CAMPUS_FOLDER,
		{ minX = 264.0, maxX = 377.5, minZ = -243.4, maxZ = -242.04 },
		3.14,
		3.40,
		C.STONE_PAVER,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_LotusLake_RimS",
		CAMPUS_FOLDER,
		{ minX = 264.0, maxX = 377.5, minZ = -194.96, maxZ = -193.6 },
		3.14,
		3.40,
		C.STONE_PAVER,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_LotusLake_RimE",
		CAMPUS_FOLDER,
		{ minX = 376.54, maxX = 377.8, minZ = -242.0, maxZ = -195.0 },
		3.14,
		3.40,
		C.STONE_PAVER,
		"Concrete"
	)

	-- Emerald Lotus Island with Thủy Đình Vọng Nguyệt Pavilion!
	addRect(
		parts,
		"Uni_LotusIsland_Base",
		CAMPUS_FOLDER,
		{ minX = 302.0, maxX = 336.0, minZ = -226.0, maxZ = -204.0 },
		3.14,
		3.72,
		C.GRASS_CAMPUS,
		"Grass"
	)
	addBoxC(
		parts,
		"Uni_LotusPavilion_Plinth",
		CAMPUS_FOLDER,
		319.0,
		-215.0,
		12.0,
		10.0,
		3.74,
		4.30,
		C.STONE_PAVER,
		"Concrete"
	)
	for _, px in { 314.2, 323.8 } do
		for _, pz in { -218.8, -211.2 } do
			addBoxC(
				parts,
				string.format("Uni_LotusPavilion_Col_%d_%d", math.floor(px), math.abs(pz)),
				CAMPUS_FOLDER,
				px,
				pz,
				0.75,
				0.75,
				4.32,
				8.60,
				C.LIM_TIMBER,
				"Wood"
			)
		end
	end
	addBoxC(
		parts,
		"Uni_LotusPavilion_Lantern",
		CAMPUS_FOLDER,
		319.0,
		-215.0,
		1.4,
		1.4,
		7.1,
		8.5,
		C.LED_AMBER,
		"Neon",
		{ canCollide = false }
	)
	addSteppedVietRoof(
		parts,
		"Uni_LotusPavilion_Roof",
		CAMPUS_FOLDER,
		{ minX = 311.5, maxX = 326.5, minZ = -221.2, maxZ = -208.8 },
		8.62,
		10.45,
		13.10,
		true,
		C.LACQUER_RED,
		C.DARK_SLATE_TILE,
		C.IMPERIAL_GOLD
	)
	for ti, tp in { { 306.5, -222.0 }, { 331.5, -222.0 }, { 306.5, -208.0 }, { 331.5, -208.0 } } do
		addTree(parts, "Uni_LotusIsland_Tree_" .. ti, tp[1], tp[2], 0.92, ti % 2 == 0, 3.74)
	end
	for li, lp in { { 275, -212 }, { 286, -225 }, { 244, -204 }, { 355, -214 }, { 362, -228 }, { 318, -234 } } do
		addCylinderDisc(
			parts,
			"Uni_LotusPad_" .. li,
			CAMPUS_FOLDER,
			lp[1],
			lp[2],
			4.2,
			3.29,
			3.36,
			C.LOTUS_PAD,
			"Grass"
		)
		addBoxC(
			parts,
			"Uni_LotusBloom_" .. li,
			CAMPUS_FOLDER,
			lp[1] + 0.6,
			lp[2] - 0.5,
			0.9,
			0.9,
			3.37,
			3.55,
			C.LOTUS_BLOOM,
			"SmoothPlastic",
			{ partShape = "Ball" }
		)
	end

	-- =====================================================================
	-- (2) GIẢNG ĐƯỜNG ĐÔNG (Beta Zone) — Tropical Split-Pitch Clerestory Hall
	-- =====================================================================
	addRect(
		parts,
		"Uni_02_EastHall_Plaza",
		CAMPUS_FOLDER,
		{ minX = 216.0, maxX = 260.0, minZ = -243.5, maxZ = -216.0 },
		3.14,
		3.30,
		C.STONE_PAVER,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_02_EastHall_BrickBase",
		CAMPUS_FOLDER,
		{ minX = 219.0, maxX = 257.0, minZ = -241.0, maxZ = -219.0 },
		3.32,
		6.2,
		C.BAT_TRANG_BRICK,
		"Brick"
	)
	addRect(
		parts,
		"Uni_02_EastHall_GlassMid",
		CAMPUS_FOLDER,
		{ minX = 219.4, maxX = 256.6, minZ = -240.6, maxZ = -219.4 },
		6.22,
		10.6,
		C.GLASS_JADE,
		"Glass",
		{ transparency = 0.25 }
	)
	addRect(
		parts,
		"Uni_02_EastHall_LimeUpper",
		CAMPUS_FOLDER,
		{ minX = 219.0, maxX = 257.0, minZ = -241.0, maxZ = -219.0 },
		10.62,
		12.6,
		C.LIME_STONE,
		"Concrete"
	)
	-- Timber veranda louver fins on South Lotus-facing elevation
	for fk = 1, 7 do
		local fx = 221.5 + (fk - 1) * 5.5
		addBoxC(
			parts,
			"Uni_02_EastHall_TimberFinS_" .. fk,
			CAMPUS_FOLDER,
			fx,
			-218.75,
			0.42,
			0.45,
			3.32,
			12.6,
			C.LIM_TIMBER,
			"Wood"
		)
	end
	-- Asymmetric butterfly/split clerestory roof
	addWedge(
		parts,
		"Uni_02_EastHall_SplitRoofN",
		CAMPUS_FOLDER,
		{ minX = 217.8, maxX = 258.2, minZ = -242.0, maxZ = -231.2 },
		12.62,
		15.20,
		"N",
		C.DARK_SLATE_TILE,
		"Slate"
	)
	addWedge(
		parts,
		"Uni_02_EastHall_SplitRoofS",
		CAMPUS_FOLDER,
		{ minX = 217.8, maxX = 258.2, minZ = -230.6, maxZ = -218.0 },
		12.62,
		16.40,
		"N",
		C.DARK_SLATE_TILE,
		"Slate"
	)
	addRect(
		parts,
		"Uni_02_EastHall_RidgeTrim",
		CAMPUS_FOLDER,
		{ minX = 217.6, maxX = 258.4, minZ = -230.5, maxZ = -229.8 },
		16.42,
		16.85,
		C.LACQUER_RED,
		"Metal"
	)

	-- =====================================================================
	-- (3) TÒA HỘI TRƯỜNG TRUNG TÂM BẮC (Delta Zone — RoofLabel sits at 268, 19.95, -261, 74x22!)
	-- Keep X=231..305, Z=-272..-250 strictly <= 19.90 so RoofLabel never occludes!
	-- =====================================================================
	addRect(
		parts,
		"Uni_03_NorthHall_Plaza",
		CAMPUS_FOLDER,
		{ minX = 221.0, maxX = 315.0, minZ = -274.2, maxZ = -246.0 },
		3.14,
		3.30,
		C.WARM_STONE,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_03_NorthHall_BrickTier1",
		CAMPUS_FOLDER,
		{ minX = 229.0, maxX = 307.0, minZ = -273.0, maxZ = -249.0 },
		3.32,
		7.2,
		C.BAT_TRANG_BRICK,
		"Brick"
	)
	addRect(
		parts,
		"Uni_03_NorthHall_Glass1",
		CAMPUS_FOLDER,
		{ minX = 229.4, maxX = 306.6, minZ = -272.6, maxZ = -249.4 },
		7.22,
		11.0,
		C.GLASS_JADE,
		"Glass",
		{ transparency = 0.25 }
	)
	addRect(
		parts,
		"Uni_03_NorthHall_LimeTier2",
		CAMPUS_FOLDER,
		{ minX = 229.0, maxX = 307.0, minZ = -273.0, maxZ = -249.0 },
		11.02,
		13.8,
		C.LIME_STONE,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_03_NorthHall_Glass2",
		CAMPUS_FOLDER,
		{ minX = 229.4, maxX = 306.6, minZ = -272.6, maxZ = -249.4 },
		13.82,
		17.6,
		C.GLASS_DEEP,
		"Glass"
	)
	addRect(
		parts,
		"Uni_03_NorthHall_Cornice",
		CAMPUS_FOLDER,
		{ minX = 228.5, maxX = 307.5, minZ = -273.5, maxZ = -248.5 },
		17.62,
		19.15,
		C.LIME_STONE,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_03_NorthHall_RoofDeck",
		CAMPUS_FOLDER,
		{ minX = 228.5, maxX = 307.5, minZ = -273.5, maxZ = -248.5 },
		19.17,
		19.90,
		C.DARK_SLATE_TILE,
		"Slate"
	)
	addRect(
		parts,
		"Uni_03_NorthHall_GoldEaveS",
		CAMPUS_FOLDER,
		{ minX = 228.3, maxX = 307.7, minZ = -248.45, maxZ = -248.0 },
		18.2,
		19.85,
		C.LACQUER_RED,
		"Metal"
	)

	-- Timber louvers across North & South elevations (stay below 19.15)
	for fk = 1, 11 do
		local fx = 232.0 + (fk - 1) * 6.5
		addBoxC(
			parts,
			"Uni_03_NorthHall_FinS_" .. fk,
			CAMPUS_FOLDER,
			fx,
			-248.75,
			0.45,
			0.45,
			3.32,
			17.6,
			C.LIM_TIMBER,
			"Wood"
		)
		addBoxC(
			parts,
			"Uni_03_NorthHall_FinN_" .. fk,
			CAMPUS_FOLDER,
			fx,
			-273.25,
			0.45,
			0.45,
			3.32,
			17.6,
			C.LIM_TIMBER,
			"Wood"
		)
	end
	-- Flanking Vietnamese Gable Wing Pavilions strictly OUTSIDE RoofLabel X=231..305 (X=221.5..228.5 & 307.5..314.5, maxY=19.65 < 19.95!)
	for _, wingX in
		{ { tag = "W", minX = 221.2, maxX = 227.6, hs = "E" }, { tag = "E", minX = 308.4, maxX = 314.8, hs = "W" } }
	do
		addRect(
			parts,
			"Uni_03_NorthWing_" .. wingX.tag,
			CAMPUS_FOLDER,
			{ minX = wingX.minX, maxX = wingX.maxX, minZ = -272.2, maxZ = -249.8 },
			3.32,
			16.0,
			C.BAT_TRANG_BRICK,
			"Brick"
		)
		addWedge(
			parts,
			"Uni_03_NorthWingRoof_" .. wingX.tag,
			CAMPUS_FOLDER,
			{ minX = wingX.minX - 0.6, maxX = wingX.maxX + 0.6, minZ = -273.0, maxZ = -249.0 },
			16.02,
			19.60,
			wingX.hs :: "E" | "W",
			C.DARK_SLATE_TILE,
			"Slate"
		)
	end

	-- Quảng Trường Trống Đồng & Hồ Tròn (Circular Dong Son Drum Monument between Gamma and NorthHall)
	addRect(
		parts,
		"Uni_CircularPlaza_Apron",
		CAMPUS_FOLDER,
		{ minX = 160.0, maxX = 212.0, minZ = -273.0, maxZ = -243.0 },
		3.14,
		3.30,
		C.STONE_PAVER,
		"Concrete"
	)
	addCylinderDisc(
		parts,
		"Uni_CircularPlaza_Rim",
		CAMPUS_FOLDER,
		186.0,
		-258.0,
		26.0,
		3.32,
		3.48,
		C.LIME_STONE,
		"Concrete"
	)
	addCylinderDisc(
		parts,
		"Uni_CircularPlaza_Pond",
		CAMPUS_FOLDER,
		186.0,
		-258.0,
		22.0,
		3.50,
		3.60,
		C.WATER_LOTUS,
		"Glass",
		{ transparency = 0.14 }
	)
	-- 3-Tier Đông Sơn Bronze Drum Sculpture in Center of Pond
	addCylinderDisc(
		parts,
		"Uni_DongSonDrum_Plinth",
		CAMPUS_FOLDER,
		186.0,
		-258.0,
		8.6,
		3.62,
		4.10,
		C.DARK_BRONZE,
		"Metal"
	)
	addCylinderDisc(
		parts,
		"Uni_DongSonDrum_Waist",
		CAMPUS_FOLDER,
		186.0,
		-258.0,
		6.2,
		4.12,
		5.10,
		C.DARK_SLATE_TILE,
		"Metal"
	)
	addCylinderDisc(
		parts,
		"Uni_DongSonDrum_Face",
		CAMPUS_FOLDER,
		186.0,
		-258.0,
		7.6,
		5.12,
		5.65,
		C.IMPERIAL_GOLD,
		"Metal"
	)
	addCylinderDisc(
		parts,
		"Uni_DongSonDrum_SunEmblem",
		CAMPUS_FOLDER,
		186.0,
		-258.0,
		2.8,
		5.67,
		5.85,
		C.LED_AMBER,
		"Neon",
		{ canCollide = false }
	)

	-- =====================================================================
	-- (4) THƯ VIỆN BÁT TRÀNG & MÁI CHỒNG DIÊM (Gamma Zone, Back-Left)
	-- =====================================================================
	addRect(
		parts,
		"Uni_04_Library_Plaza",
		CAMPUS_FOLDER,
		{ minX = 110.0, maxX = 154.0, minZ = -273.5, maxZ = -246.0 },
		3.14,
		3.30,
		C.PLAZA_BRICK,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_04_Library_BrickL1",
		CAMPUS_FOLDER,
		{ minX = 113.0, maxX = 151.0, minZ = -271.5, maxZ = -249.0 },
		3.32,
		7.6,
		C.BAT_TRANG_BRICK,
		"Brick"
	)
	addRect(
		parts,
		"Uni_04_Library_GlassMid",
		CAMPUS_FOLDER,
		{ minX = 113.4, maxX = 150.6, minZ = -271.1, maxZ = -249.4 },
		7.62,
		12.8,
		C.GLASS_JADE,
		"Glass",
		{ transparency = 0.25 }
	)
	addRect(
		parts,
		"Uni_04_Library_Cornice",
		CAMPUS_FOLDER,
		{ minX = 112.4, maxX = 151.6, minZ = -272.1, maxZ = -248.4 },
		12.82,
		13.8,
		C.LIME_STONE,
		"Concrete"
	)
	for fk = 1, 6 do
		local fx = 116.0 + (fk - 1) * 6.4
		addBoxC(
			parts,
			"Uni_04_Library_FinS_" .. fk,
			CAMPUS_FOLDER,
			fx,
			-248.62,
			0.42,
			0.42,
			3.32,
			12.8,
			C.BAMBOO_TAN,
			"Wood"
		)
	end
	addSteppedVietRoof(
		parts,
		"Uni_04_Library_VietRoof",
		CAMPUS_FOLDER,
		{ minX = 111.2, maxX = 152.8, minZ = -272.8, maxZ = -247.7 },
		13.82,
		16.10,
		19.40,
		true,
		C.DARK_SLATE_TILE,
		C.LACQUER_RED,
		C.IMPERIAL_GOLD
	)

	-- =====================================================================
	-- (6) NHÀ ĂN 2 & (5) NHÀ ĂN 1 — Mái Đình Chợ Quê Đương Đại
	-- =====================================================================
	addRect(
		parts,
		"Uni_06_Canteen2_Deck",
		CAMPUS_FOLDER,
		{ minX = 68.0, maxX = 104.0, minZ = -273.5, maxZ = -248.0 },
		3.14,
		3.30,
		C.STONE_PAVER,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_06_Canteen2_BrickLow",
		CAMPUS_FOLDER,
		{ minX = 71.0, maxX = 101.0, minZ = -271.0, maxZ = -251.0 },
		3.32,
		5.2,
		C.BAT_TRANG_BRICK,
		"Brick"
	)
	addRect(
		parts,
		"Uni_06_Canteen2_OpenGlass",
		CAMPUS_FOLDER,
		{ minX = 71.4, maxX = 100.6, minZ = -270.6, maxZ = -251.4 },
		5.22,
		8.6,
		C.GLASS_JADE,
		"Glass",
		{ transparency = 0.35 }
	)
	addSteppedVietRoof(
		parts,
		"Uni_06_Canteen2_VietRoof",
		CAMPUS_FOLDER,
		{ minX = 69.0, maxX = 103.0, minZ = -272.4, maxZ = -249.6 },
		8.62,
		10.50,
		13.20,
		true,
		C.DARK_SLATE_TILE,
		C.DARK_SLATE_TILE,
		C.LACQUER_RED
	)

	addRect(
		parts,
		"Uni_05_Canteen1_Deck",
		CAMPUS_FOLDER,
		{ minX = 134.5, maxX = 159.0, minZ = -241.0, maxZ = -218.0 },
		3.14,
		3.30,
		C.PLAZA_BRICK,
		"Concrete"
	)
	addRect(
		parts,
		"Uni_05_Canteen1_BrickBase",
		CAMPUS_FOLDER,
		{ minX = 136.5, maxX = 157.0, minZ = -238.5, maxZ = -220.5 },
		3.32,
		5.0,
		C.BAT_TRANG_BRICK,
		"Brick"
	)
	addRect(
		parts,
		"Uni_05_Canteen1_GlassDining",
		CAMPUS_FOLDER,
		{ minX = 136.9, maxX = 156.6, minZ = -238.1, maxZ = -220.9 },
		5.02,
		8.3,
		C.LIME_STONE,
		"Concrete"
	)
	addSteppedVietRoof(
		parts,
		"Uni_05_Canteen1_VietRoof",
		CAMPUS_FOLDER,
		{ minX = 135.0, maxX = 158.5, minZ = -239.8, maxZ = -219.2 },
		8.32,
		10.10,
		12.60,
		false,
		C.DARK_SLATE_TILE,
		C.LACQUER_RED,
		C.IMPERIAL_GOLD
	)

	-- =====================================================================
	-- HỒ KÝ TÚC XÁ & CẦU CHÙA MÁI NGÓI
	-- =====================================================================
	addCopingBasin(
		parts,
		"Uni_DormLagoon_N",
		{ minX = 117.5, maxX = 130.5, minZ = -242.0, maxZ = -211.0 },
		1.0,
		3.14,
		3.26,
		3.35,
		C.WATER_LOTUS
	)
	addRect(
		parts,
		"Uni_DormLagoon_BridgeDeck",
		CAMPUS_FOLDER,
		{ minX = 116.2, maxX = 131.8, minZ = -210.8, maxZ = -205.2 },
		3.36,
		3.74,
		C.LIM_TIMBER,
		"Wood"
	)
	for _, bx in { 117.8, 130.2 } do
		for _, bz in { -210.3, -205.7 } do
			addBoxC(
				parts,
				string.format("Uni_LagoonBridge_Post_%d_%d", math.floor(bx), math.abs(bz)),
				CAMPUS_FOLDER,
				bx,
				bz,
				0.55,
				0.55,
				3.76,
				6.20,
				C.LIM_TIMBER,
				"Wood"
			)
		end
	end
	addBoxC(
		parts,
		"Uni_LagoonBridge_Lantern",
		CAMPUS_FOLDER,
		124.0,
		-208.0,
		1.0,
		1.0,
		5.5,
		6.1,
		C.LED_AMBER,
		"Neon",
		{ canCollide = false }
	)
	addGableRoof(
		parts,
		"Uni_LagoonBridge_Roof",
		CAMPUS_FOLDER,
		{ minX = 115.6, maxX = 132.4, minZ = -211.3, maxZ = -204.7 },
		6.22,
		7.85,
		true,
		C.DARK_SLATE_TILE,
		C.LACQUER_RED
	)
	addCopingBasin(
		parts,
		"Uni_DormLagoon_S",
		{ minX = 117.5, maxX = 130.5, minZ = -205.0, maxZ = -174.0 },
		1.0,
		3.14,
		3.26,
		3.35,
		C.WATER_LOTUS
	)

	-- =====================================================================
	-- (7..14) KHU KÝ TÚC XÁ PHỐ HỌC XÁ ĐƯƠNG ĐẠI (8 Tòa chéo -22°, Gạch Bát Tràng + Mái Dốc Ngói Sẫm)
	-- =====================================================================
	local dormSpecs = {
		{ id = "13_DomG", cx = 79.0, cz = -230.0, len = 21.0, w = 7.4, yaw = -22 },
		{ id = "14_DomH", cx = 79.0, cz = -198.0, len = 21.0, w = 7.4, yaw = -22 },
		{ id = "11_DomE", cx = 102.0, cz = -226.0, len = 21.0, w = 7.4, yaw = -22 },
		{ id = "12_DomF", cx = 102.0, cz = -194.0, len = 21.0, w = 7.4, yaw = -22 },
		{ id = "10_DomC", cx = 146.5, cz = -204.5, len = 18.0, w = 7.0, yaw = -22 },
		{ id = "09_DomD", cx = 146.5, cz = -182.5, len = 18.0, w = 7.0, yaw = -22 },
		{ id = "08_DomA", cx = 170.0, cz = -225.5, len = 19.0, w = 7.2, yaw = -22 },
		{ id = "07_DomB", cx = 170.0, cz = -195.5, len = 19.0, w = 7.2, yaw = -22 },
	}
	for _, dm in dormSpecs do
		addOrientedBox(
			parts,
			"Uni_" .. dm.id .. "_BrickBase",
			CAMPUS_FOLDER,
			dm.cx,
			dm.cz,
			dm.yaw,
			dm.w,
			dm.len,
			3.32,
			6.2,
			C.BAT_TRANG_BRICK,
			"Brick"
		)
		addOrientedBox(
			parts,
			"Uni_" .. dm.id .. "_VerandaGlass",
			CAMPUS_FOLDER,
			dm.cx,
			dm.cz,
			dm.yaw,
			dm.w - 0.5,
			dm.len - 1.2,
			6.22,
			8.9,
			C.GLASS_JADE,
			"Glass",
			{ transparency = 0.25 }
		)
		addOrientedBox(
			parts,
			"Uni_" .. dm.id .. "_LimeUpper",
			CAMPUS_FOLDER,
			dm.cx,
			dm.cz,
			dm.yaw,
			dm.w,
			dm.len,
			8.92,
			11.9,
			C.LIME_STONE,
			"Concrete"
		)
		addOrientedBox(
			parts,
			"Uni_" .. dm.id .. "_TimberTrim",
			CAMPUS_FOLDER,
			dm.cx,
			dm.cz,
			dm.yaw,
			dm.w + 0.4,
			dm.len + 0.4,
			11.92,
			12.40,
			C.LIM_TIMBER,
			"Wood"
		)
		addOrientedGableRoof(
			parts,
			"Uni_" .. dm.id .. "_VietRoof",
			CAMPUS_FOLDER,
			dm.cx,
			dm.cz,
			dm.yaw,
			dm.w + 1.0,
			dm.len + 0.8,
			12.42,
			14.40,
			C.DARK_SLATE_TILE,
			C.LACQUER_RED
		)
	end

	-- Campus Promenade Trees (kept cleanly outside all roofs, plazas & RoofLabel)
	local trees = {
		{ 66.8, -148, 0.78 },
		{ 66.8, -158, 0.78 },
		{ 168.5, -146, 0.90 },
		{ 168.5, -158, 0.90 },
		{ 221.5, -146, 0.95 },
		{ 221.5, -158, 0.95 },
		{ 339.5, -146, 0.95 },
		{ 339.5, -158, 0.95 },
		{ 401.8, -146, 0.88 },
		{ 401.8, -158, 0.88 },
		{ 67.0, -214, 0.90 },
		{ 67.0, -180, 0.90 },
		{ 113.8, -242, 0.88 },
		{ 133.2, -244, 0.90 },
		{ 157.0, -245, 0.88 },
		{ 215.5, -258, 0.95 },
		{ 221.5, -202, 0.90 },
		{ 348.0, -184, 1.05 },
		{ 362.0, -179, 1.00 },
		{ 374.0, -187, 1.05 },
		{ 379.2, -234, 0.82 },
		{ 379.2, -216, 0.82 },
	}
	for ti, t in trees do
		addTree(parts, "Uni_Tree_" .. ti, t[1], t[2], t[3], ti % 2 == 1, 3.14)
	end

	buildModernPerimeterFence(parts)
	return parts
end

return UniversityCampusBuilder
