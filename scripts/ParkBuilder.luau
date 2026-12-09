--!strict
-- Sample landscape & architectural masterplan builder for the 3 East park districts:
--   1. Khuon_Vien_Cong_Vien_Bac (Triangular NE park: 574.5..814.5 x -284.0..-40.5)
--   2. Khuon_Vien_Cong_Vien_Nam (Triangular SE park: 574.8..814.5 x 0.5..332.5, with Stop_04 notch)
--   3. Cum_Cong_Vien_Cay_Xanh_Dong (Rectangular East green corridor: BacStrip, MidStrip, SouthStrip)
--
-- Design blends the 2 attached reference masterplans:
--   * Image 1: sculpted circular apron/cream/slate ring courts, woven lattice pond pavilion,
--     chessboard terrace bands, overlapping white ring canopies on wood decks, elevated skybridge ribbons.
--   * Image 2: formal 8-pointed star geometric pavilion & star plaza ("Fragment 1"), axial avenues,
--     two-lobe reflecting lagoons spanned by arched timber footbridges ("Budapest Bridge"), observation lookout.
-- Pure exterior park architecture & landscape — zero clutter, zero overlaps, 100% RoofLabel clearance.

local ParkBuilder = {}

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

-- Inscribed axis-aligned Footprints inside each triangle / strip (so _Footprint never overlaps diagonal highways)
ParkBuilder.BAC_FOOTPRINT_RECT = { minX = 575.0, maxX = 682.0, minZ = -214.0, maxZ = -40.5 }
ParkBuilder.NAM_FOOTPRINT_RECT = { minX = 580.0, maxX = 720.0, minZ = 0.5, maxZ = 178.0 }
ParkBuilder.DONG_FOOTPRINT_RECT = { minX = 458.5, maxX = 529.5, minZ = 6.5, maxZ = 365.5 }

ParkBuilder.BAC_ROOF_LABEL_SPEC = {
	cx = 644.0,
	bottomY = 3.45,
	cz = -104.0,
	size = { 76.0, 38.0 },
}

ParkBuilder.NAM_ROOF_LABEL_SPEC = {
	cx = 656.0,
	bottomY = 3.45,
	cz = 115.0,
	size = { 80.0, 42.0 },
}

ParkBuilder.DONG_ROOF_LABEL_SPEC = {
	cx = 496.0,
	bottomY = 3.45,
	cz = 165.0,
	size = { 56.0, 42.0 },
}

-- Curated Palette harmonized from Image 1 & Image 2
local C_BORDER_STONE = { 216, 210, 196 }
local C_LAWN_BRIGHT = { 102, 166, 76 }
local C_LAWN_MEADOW = { 84, 148, 66 }
local C_LAWN_DEEP = { 66, 124, 58 }
local C_WALK_CREAM = { 236, 232, 222 }
local C_WALK_SLATE = { 104, 110, 120 }
local C_APRICOT = { 232, 158, 108 }
local C_TERRA = { 202, 114, 82 }
local C_WATER_POOL = { 104, 182, 216 }
local C_COPING_LIGHT = { 238, 240, 244 }
local C_WOOD_DECK = { 174, 126, 82 }
local C_BRONZE_RIB = { 154, 104, 68 }
local C_CANOPY_WHITE = { 242, 245, 248 }
local C_CANOPY_CYAN = { 78, 186, 226 }
local C_STEEL_POST = { 178, 186, 196 }
local C_BARK = { 112, 82, 54 }
local C_FOLIAGE_A = { 74, 152, 68 }
local C_FOLIAGE_B = { 96, 168, 78 }
local C_FOLIAGE_WARM = { 184, 152, 68 }

local function polyAABB(poly: { Pt2D })
	local minX, maxX = poly[1][1], poly[1][1]
	local minZ, maxZ = poly[1][2], poly[1][2]
	for i = 2, #poly do
		minX = math.min(minX, poly[i][1])
		maxX = math.max(maxX, poly[i][1])
		minZ = math.min(minZ, poly[i][2])
		maxZ = math.max(maxZ, poly[i][2])
	end
	return minX, maxX, minZ, maxZ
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
		canCollide: boolean?,
		transparency: number?,
		tierGroup: string?,
		tags: { string }?,
	}?
)
	local sx, sy, sz = x2 - x1, y2 - y1, z2 - z1
	if sx < 0.04 or sy < 0.04 or sz < 0.04 then
		return
	end
	local cx, cy, cz = (x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5
	local o = opts or {}
	table.insert(specs, {
		name = name,
		folder = folder,
		shapeKind = "Box",
		pos = { cx, cy, cz },
		size = { sx, sy, sz },
		cframeMatrix = { cx, cy, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1 },
		colorRGB = colorRGB,
		material = material,
		canCollide = if o.canCollide ~= nil then o.canCollide else true,
		transparency = o.transparency or 0,
		tags = o.tags or { "BH_District", "BH_ParkExterior" },
		tierGroup = o.tierGroup or "DistrictMass",
		yRange = { y1, y2 },
		zRange = { z1, z2 },
		polyXY = { { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 } },
		polyXZ = { { x1, z1 }, { x2, z1 }, { x2, z2 }, { x1, z2 } },
	})
end

local function makeCylinder(
	specs: { PartSpec },
	folder: string,
	name: string,
	cx: number,
	cz: number,
	radius: number,
	y1: number,
	y2: number,
	colorRGB: { number },
	material: string,
	opts: {
		canCollide: boolean?,
		transparency: number?,
		tierGroup: string?,
		tags: { string }?,
	}?
)
	local sy = y2 - y1
	if radius < 0.05 or sy < 0.04 then
		return
	end
	local cy = (y1 + y2) * 0.5
	local diam = radius * 2
	local o = opts or {}
	-- Regular octagon XZ proxy strictly inscribing the circle envelope for SAT checks
	local polyXZ: { Pt2D } = {}
	for k = 0, 7 do
		local a = k * (math.pi * 0.25)
		table.insert(polyXZ, { cx + math.cos(a) * radius, cz + math.sin(a) * radius })
	end
	table.insert(specs, {
		name = name,
		folder = folder,
		shapeKind = "Box",
		partShape = "Cylinder",
		pos = { cx, cy, cz },
		size = { sy, diam, diam },
		cframeMatrix = { cx, cy, cz, 0, -1, 0, 1, 0, 0, 0, 0, 1 },
		colorRGB = colorRGB,
		material = material,
		canCollide = if o.canCollide ~= nil then o.canCollide else true,
		transparency = o.transparency or 0,
		tags = o.tags or { "BH_District", "BH_ParkExterior" },
		tierGroup = o.tierGroup or "DistrictMass",
		yRange = { y1, y2 },
		zRange = { cz - radius, cz + radius },
		polyXY = { { cx - radius, y1 }, { cx + radius, y1 }, { cx + radius, y2 }, { cx - radius, y2 } },
		polyXZ = polyXZ,
	})
end

local function makeOrientedBox(
	specs: { PartSpec },
	folder: string,
	name: string,
	x1: number,
	z1: number,
	x2: number,
	z2: number,
	width: number,
	y1: number,
	y2: number,
	colorRGB: { number },
	material: string,
	opts: {
		canCollide: boolean?,
		transparency: number?,
		tierGroup: string?,
		tags: { string }?,
	}?
)
	local dx, dz = x2 - x1, z2 - z1
	local len = math.sqrt(dx * dx + dz * dz)
	local sy = y2 - y1
	if len < 0.05 or width < 0.04 or sy < 0.04 then
		return
	end
	local tx, tz = dx / len, dz / len
	local rx, rz = -tz, tx
	local hw = width * 0.5
	local cx, cy, cz = (x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5
	local polyXZ: { Pt2D } = {
		{ x1 - rx * hw, z1 - rz * hw },
		{ x1 + rx * hw, z1 + rz * hw },
		{ x2 + rx * hw, z2 + rz * hw },
		{ x2 - rx * hw, z2 - rz * hw },
	}
	local minX, maxX, minZ, maxZ = polyAABB(polyXZ)
	local o = opts or {}
	table.insert(specs, {
		name = name,
		folder = folder,
		shapeKind = "Box",
		pos = { cx, cy, cz },
		size = { width, sy, len },
		cframeMatrix = { cx, cy, cz, rx, 0, -tx, 0, 1, 0, rz, 0, -tz },
		colorRGB = colorRGB,
		material = material,
		canCollide = if o.canCollide ~= nil then o.canCollide else true,
		transparency = o.transparency or 0,
		tags = o.tags or { "BH_District", "BH_ParkExterior" },
		tierGroup = o.tierGroup or "DistrictMass",
		yRange = { y1, y2 },
		zRange = { minZ, maxZ },
		polyXY = { { minX, y1 }, { maxX, y1 }, { maxX, y2 }, { minX, y2 } },
		polyXZ = polyXZ,
	})
end

local function makeBeam3D(
	specs: { PartSpec },
	folder: string,
	name: string,
	x1: number,
	y1: number,
	z1: number,
	x2: number,
	y2: number,
	z2: number,
	width: number,
	height: number,
	colorRGB: { number },
	material: string,
	opts: {
		canCollide: boolean?,
		transparency: number?,
		tierGroup: string?,
		tags: { string }?,
	}?
)
	local dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	if len < 0.05 then
		return
	end
	local lx, ly, lz = dx / len, dy / len, dz / len
	local upRefX, upRefY, upRefZ = 0, 1, 0
	if math.abs(ly) > 0.96 then
		upRefX, upRefY, upRefZ = 1, 0, 0
	end
	-- R = normalize(L x upRef)
	local rx = ly * upRefZ - lz * upRefY
	local ry = lz * upRefX - lx * upRefZ
	local rz = lx * upRefY - ly * upRefX
	local rLen = math.sqrt(rx * rx + ry * ry + rz * rz)
	rx, ry, rz = rx / rLen, ry / rLen, rz / rLen
	-- U = R x L
	local ux = ry * lz - rz * ly
	local uy = rz * lx - rx * lz
	local uz = rx * ly - ry * lx
	local cx, cy, cz = (x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5
	local hw, hh, hl = width * 0.5, height * 0.5, len * 0.5
	local hx = math.abs(rx) * hw + math.abs(ux) * hh + math.abs(lx) * hl
	local hy = math.abs(ry) * hw + math.abs(uy) * hh + math.abs(ly) * hl
	local hz = math.abs(rz) * hw + math.abs(uz) * hh + math.abs(lz) * hl
	local o = opts or {}
	-- Rigorous tight rotated XZ projection of beam + vertical thickness projection
	local horizProj = math.sqrt(lx * lx + lz * lz)
	local horizHalfLen = hl * horizProj + hh * math.abs(ly)
	local rxXZ, rzXZ = rx, rz
	local txXZ, tzXZ =
		(if horizProj > 1e-4 then lx / horizProj else 1), (if horizProj > 1e-4 then lz / horizProj else 0)
	local polyXZ: { Pt2D } = {
		{ cx - rxXZ * hw - txXZ * horizHalfLen, cz - rzXZ * hw - tzXZ * horizHalfLen },
		{ cx + rxXZ * hw - txXZ * horizHalfLen, cz + rzXZ * hw - tzXZ * horizHalfLen },
		{ cx + rxXZ * hw + txXZ * horizHalfLen, cz + rzXZ * hw + tzXZ * horizHalfLen },
		{ cx - rxXZ * hw + txXZ * horizHalfLen, cz - rzXZ * hw + tzXZ * horizHalfLen },
	}
	table.insert(specs, {
		name = name,
		folder = folder,
		shapeKind = "Box",
		pos = { cx, cy, cz },
		size = { width, height, len },
		cframeMatrix = { cx, cy, cz, rx, ux, -lx, ry, uy, -ly, rz, uz, -lz },
		colorRGB = colorRGB,
		material = material,
		canCollide = if o.canCollide ~= nil then o.canCollide else true,
		transparency = o.transparency or 0,
		tags = o.tags or { "BH_District", "BH_ParkExterior" },
		tierGroup = o.tierGroup or "DistrictMass",
		yRange = { cy - hy, cy + hy },
		zRange = { cz - hz, cz + hz },
		polyXY = { { cx - hx, cy - hy }, { cx + hx, cy - hy }, { cx + hx, cy + hy }, { cx - hx, cy + hy } },
		polyXZ = polyXZ,
	})
end

local function makeRightTriangleXZ(
	specs: { PartSpec },
	folder: string,
	name: string,
	h: Pt2D,
	p1: Pt2D,
	p2: Pt2D,
	y1: number,
	y2: number,
	colorRGB: { number },
	material: string,
	opts: {
		canCollide: boolean?,
		tierGroup: string?,
		tags: { string }?,
	}?
)
	local e1x, e1z = p1[1] - h[1], p1[2] - h[2]
	local e2x, e2z = p2[1] - h[1], p2[2] - h[2]
	local len1 = math.sqrt(e1x * e1x + e1z * e1z)
	local len2 = math.sqrt(e2x * e2x + e2z * e2z)
	local sy = y2 - y1
	if len1 < 0.05 or len2 < 0.05 or sy < 0.04 then
		return
	end
	local ux, uz = e1x / len1, e1z / len1
	local vx, vz = e2x / len2, e2z / len2
	if (vz * ux - vx * uz) < 0 then
		ux, uz, vx, vz = vx, vz, ux, uz
		len1, len2 = len2, len1
	end
	local cx = h[1] + ux * (len1 * 0.5) + vx * (len2 * 0.5)
	local cz = h[2] + uz * (len1 * 0.5) + vz * (len2 * 0.5)
	local cy = (y1 + y2) * 0.5
	local polyXZ = { h, p1, p2 }
	local minX, maxX, minZ, maxZ = polyAABB(polyXZ)
	local o = opts or {}
	table.insert(specs, {
		name = name,
		folder = folder,
		shapeKind = "Wedge",
		pos = { cx, cy, cz },
		size = { sy, len1, len2 },
		cframeMatrix = { cx, cy, cz, 0, ux, -vx, 1, 0, 0, 0, uz, -vz },
		colorRGB = colorRGB,
		material = material,
		canCollide = if o.canCollide ~= nil then o.canCollide else true,
		transparency = 0,
		tags = o.tags or { "BH_District", "BH_ParkExterior" },
		tierGroup = o.tierGroup or "DistrictMass",
		yRange = { y1, y2 },
		zRange = { minZ, maxZ },
		polyXY = { { minX, y1 }, { maxX, y1 }, { maxX, y2 }, { minX, y2 } },
		polyXZ = polyXZ,
	})
end

local function makeTriangleXZ(
	specs: { PartSpec },
	folder: string,
	baseName: string,
	a: Pt2D,
	b: Pt2D,
	c: Pt2D,
	y1: number,
	y2: number,
	colorRGB: { number },
	material: string,
	opts: {
		canCollide: boolean?,
		tierGroup: string?,
		tags: { string }?,
	}?
)
	local dAB2 = (b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2
	local dBC2 = (c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2
	local dCA2 = (a[1] - c[1]) ^ 2 + (a[2] - c[2]) ^ 2
	local p, q, r = a, b, c
	if dBC2 >= dAB2 and dBC2 >= dCA2 then
		p, q, r = b, c, a
	elseif dCA2 >= dAB2 and dCA2 >= dBC2 then
		p, q, r = c, a, b
	end
	local pqx, pqz = q[1] - p[1], q[2] - p[2]
	local len2 = pqx * pqx + pqz * pqz
	if len2 < 1e-4 then
		return
	end
	local area2 = math.abs((q[1] - p[1]) * (r[2] - p[2]) - (q[2] - p[2]) * (r[1] - p[1]))
	if area2 < 0.05 then
		return
	end
	local t = ((r[1] - p[1]) * pqx + (r[2] - p[2]) * pqz) / len2
	local h: Pt2D = { p[1] + pqx * t, p[2] + pqz * t }
	local dHP = math.sqrt((p[1] - h[1]) ^ 2 + (p[2] - h[2]) ^ 2)
	local dHQ = math.sqrt((q[1] - h[1]) ^ 2 + (q[2] - h[2]) ^ 2)
	if dHP < 1e-4 then
		makeRightTriangleXZ(specs, folder, baseName, h, q, r, y1, y2, colorRGB, material, opts)
	elseif dHQ < 1e-4 then
		makeRightTriangleXZ(specs, folder, baseName, h, p, r, y1, y2, colorRGB, material, opts)
	else
		makeRightTriangleXZ(specs, folder, baseName .. "_A", h, p, r, y1, y2, colorRGB, material, opts)
		makeRightTriangleXZ(specs, folder, baseName .. "_B", h, q, r, y1, y2, colorRGB, material, opts)
	end
end

-- Stylized 2-tier park tree placed cleanly inside Landmarks/<Key>_Landmark
local function addParkTree(
	specs: { PartSpec },
	lmFolder: string,
	prefix: string,
	cx: number,
	cz: number,
	baseY: number,
	scale: number,
	foliageRGB: { number }
)
	local trunkH = 5.0 * scale
	local trunkR = 0.85 * scale
	local canopyR1 = 5.4 * scale
	local canopyH1 = 2.8 * scale
	local canopyR2 = 3.8 * scale
	local canopyH2 = 2.4 * scale
	makeCylinder(specs, lmFolder, prefix .. "_Trunk", cx, cz, trunkR, baseY, baseY + trunkH, C_BARK, "Wood", {
		canCollide = true,
		tierGroup = "LandmarkDecor",
		tags = { "BH_Landmark" },
	})
	makeCylinder(
		specs,
		lmFolder,
		prefix .. "_CanopyLower",
		cx,
		cz,
		canopyR1,
		baseY + trunkH,
		baseY + trunkH + canopyH1,
		foliageRGB,
		"Grass",
		{
			canCollide = false,
			tierGroup = "LandmarkDecor",
			tags = { "BH_Landmark" },
		}
	)
	makeCylinder(
		specs,
		lmFolder,
		prefix .. "_CanopyUpper",
		cx,
		cz,
		canopyR2,
		baseY + trunkH + canopyH1,
		baseY + trunkH + canopyH1 + canopyH2,
		C_FOLIAGE_B,
		"Grass",
		{
			canCollide = false,
			tierGroup = "LandmarkDecor",
			tags = { "BH_Landmark" },
		}
	)
end

-- Concentric terrace court from Image 1 Top-Left / Bottom-Left
local function addCircularApricotCourt(
	specs: { PartSpec },
	folder: string,
	name: string,
	cx: number,
	cz: number,
	outerR: number,
	baseY: number,
	includeCanopy: boolean
)
	makeCylinder(specs, folder, name .. "_OuterRing", cx, cz, outerR, baseY, baseY + 0.08, C_APRICOT, "Concrete")
	makeCylinder(
		specs,
		folder,
		name .. "_CreamRing",
		cx,
		cz,
		outerR * 0.76,
		baseY + 0.08,
		baseY + 0.16,
		C_WALK_CREAM,
		"Concrete"
	)
	makeCylinder(
		specs,
		folder,
		name .. "_InnerPoolRim",
		cx,
		cz,
		outerR * 0.50,
		baseY + 0.16,
		baseY + 0.24,
		C_COPING_LIGHT,
		"Concrete"
	)
	makeCylinder(
		specs,
		folder,
		name .. "_Water",
		cx,
		cz,
		outerR * 0.42,
		baseY + 0.24,
		baseY + 0.34,
		C_WATER_POOL,
		"Glass"
	)
	if includeCanopy then
		local postR = outerR * 0.54
		local colY1 = baseY + 0.16
		local colY2 = baseY + 6.20
		for k = 1, 4 do
			local ang = math.rad((k - 1) * 90 + 45)
			local px = cx + math.cos(ang) * postR
			local pz = cz + math.sin(ang) * postR
			makeCylinder(
				specs,
				folder,
				string.format("%s_Col%d", name, k),
				px,
				pz,
				0.55,
				colY1,
				colY2,
				C_STEEL_POST,
				"Metal"
			)
		end
		makeCylinder(
			specs,
			folder,
			name .. "_CloudCanopy",
			cx,
			cz,
			outerR * 0.62,
			colY2,
			colY2 + 0.90,
			C_CANOPY_CYAN,
			"SmoothPlastic"
		)
		makeCylinder(
			specs,
			folder,
			name .. "_CanopyOculus",
			cx,
			cz,
			outerR * 0.26,
			colY2 + 0.90,
			colY2 + 1.35,
			C_CANOPY_WHITE,
			"SmoothPlastic"
		)
	end
end

-- 8-Pointed White Origami Star Pavilion from Image 2 ("Fragment 1" / Zone 3)
local function addStarOrigamiPavilion(
	specs: { PartSpec },
	folder: string,
	name: string,
	cx: number,
	cz: number,
	R: number,
	baseY: number
)
	-- Octagonal plinth + rotated square star deck tiers (stacked cleanly in Y)
	makeCylinder(specs, folder, name .. "_OctPlinth", cx, cz, R * 1.15, baseY, baseY + 0.20, C_WALK_SLATE, "Concrete")
	makeBox(
		specs,
		folder,
		name .. "_StarDeckA",
		cx - R * 0.84,
		cx + R * 0.84,
		baseY + 0.20,
		baseY + 0.38,
		cz - R * 0.84,
		cz + R * 0.84,
		C_WOOD_DECK,
		"Wood"
	)
	-- Rotated 45° diamond deck tier above StarDeckA
	local dHalf = R * 0.82
	makeOrientedBox(
		specs,
		folder,
		name .. "_StarDeckB",
		cx - dHalf * 0.7071,
		cz - dHalf * 0.7071,
		cx + dHalf * 0.7071,
		cz + dHalf * 0.7071,
		dHalf * 1.4142,
		baseY + 0.38,
		baseY + 0.56,
		C_APRICOT,
		"Concrete"
	)
	local colY1 = baseY + 0.56
	local colY2 = baseY + 6.40
	for k = 1, 8 do
		local ang = math.rad((k - 1) * 45)
		local rCol = R * 0.72
		makeCylinder(
			specs,
			folder,
			string.format("%s_Col%d", name, k),
			cx + math.cos(ang) * rCol,
			cz + math.sin(ang) * rCol,
			0.50,
			colY1,
			colY2,
			C_BRONZE_RIB,
			"Metal"
		)
	end
	-- Star Roof Wings A (Axis-aligned square) + B (45-deg diamond)
	makeBox(
		specs,
		folder,
		name .. "_RoofStarA",
		cx - R * 0.88,
		cx + R * 0.88,
		colY2,
		colY2 + 0.55,
		cz - R * 0.88,
		cz + R * 0.88,
		C_CANOPY_WHITE,
		"SmoothPlastic"
	)
	local rDiag = R * 0.86
	makeOrientedBox(
		specs,
		folder,
		name .. "_RoofStarB",
		cx - rDiag * 0.7071,
		cz - rDiag * 0.7071,
		cx + rDiag * 0.7071,
		cz + rDiag * 0.7071,
		rDiag * 1.4142,
		colY2 + 0.55,
		colY2 + 1.10,
		C_CANOPY_WHITE,
		"SmoothPlastic"
	)
	makeCylinder(
		specs,
		folder,
		name .. "_RoofCrown",
		cx,
		cz,
		R * 0.32,
		colY2 + 1.10,
		colY2 + 1.65,
		C_BORDER_STONE,
		"Concrete"
	)
end

-- Sculptural Woven Lattice Pavilion over Lagoon from Image 1 Top-Center (non-crossing sector ribs)
local function addWovenLatticePavilion(
	specs: { PartSpec },
	folder: string,
	name: string,
	cx: number,
	cz: number,
	rx: number,
	rz: number,
	baseY: number
)
	makeCylinder(specs, folder, name .. "_CedarIsland", cx, cz, rx, baseY, baseY + 0.36, C_WOOD_DECK, "Wood")
	makeCylinder(
		specs,
		folder,
		name .. "_StoneCourt",
		cx,
		cz,
		rx * 0.72,
		baseY + 0.36,
		baseY + 0.54,
		C_WALK_CREAM,
		"Concrete"
	)
	local deckTop = baseY + 0.54
	local shoeTop = deckTop + 0.35
	local peakY = deckTop + 10.6
	-- 8 Spiraling diagonal sector ribs around oculus ring (0 center crossings, 0 deck penetration)
	for i = 1, 8 do
		local ang1 = math.rad((i - 1) * 45)
		local ang2 = ang1 + math.rad(36)
		local p1x = cx + math.cos(ang1) * (rx * 0.78)
		local p1z = cz + math.sin(ang1) * (rz * 0.78)
		local topX = cx + math.cos(ang2) * (rx * 0.28)
		local topZ = cz + math.sin(ang2) * (rz * 0.28)
		makeCylinder(
			specs,
			folder,
			string.format("%s_Shoe%d", name, i),
			p1x,
			p1z,
			0.55,
			deckTop,
			shoeTop,
			C_STEEL_POST,
			"Metal"
		)
		makeBeam3D(
			specs,
			folder,
			string.format("%s_Rib%d", name, i),
			p1x,
			shoeTop + 0.45,
			p1z,
			topX,
			peakY - 0.55,
			topZ,
			0.65,
			0.65,
			C_BRONZE_RIB,
			"Wood"
		)
	end
	makeCylinder(specs, folder, name .. "_CrownRing", cx, cz, rx * 0.34, peakY, peakY + 0.65, C_APRICOT, "Metal")
end

-- Overlapping Circular White Ring Canopies on Wood Decks (Image 1 Bottom-Center)
local function addRingCanopyCluster(
	specs: { PartSpec },
	folder: string,
	name: string,
	circles: { { x: number, z: number, r: number, h: number } },
	baseY: number
)
	for idx, c in circles do
		makeCylinder(
			specs,
			folder,
			string.format("%s_Deck%d", name, idx),
			c.x,
			c.z,
			c.r,
			baseY,
			baseY + 0.14,
			C_WOOD_DECK,
			"Wood"
		)
		local postY1 = baseY + 0.14
		local postY2 = baseY + c.h
		for p = 1, 3 do
			local ang = math.rad((p - 1) * 120 + idx * 35)
			makeCylinder(
				specs,
				folder,
				string.format("%s_Post%d_%d", name, idx, p),
				c.x + math.cos(ang) * (c.r * 0.68),
				c.z + math.sin(ang) * (c.r * 0.68),
				0.42,
				postY1,
				postY2,
				C_STEEL_POST,
				"Metal"
			)
		end
		-- Clean translucent white floating disk canopy (staggered heights if adjacent)
		makeCylinder(
			specs,
			folder,
			string.format("%s_Canopy%d", name, idx),
			c.x,
			c.z,
			c.r * 0.92,
			postY2,
			postY2 + 0.45,
			C_CANOPY_WHITE,
			"SmoothPlastic",
			{
				transparency = 0.15,
			}
		)
	end
end

-- Arched Timber Pedestrian Footbridge ("Budapest Bridge" from Image 2)
local function addArchedFootbridge(
	specs: { PartSpec },
	folder: string,
	name: string,
	x1: number,
	z1: number,
	x2: number,
	z2: number,
	width: number,
	baseY: number,
	archRise: number
)
	local dx, dz = x2 - x1, z2 - z1
	local q1x, q1z = x1 + dx * 0.27, z1 + dz * 0.27
	local q2x, q2z = x1 + dx * 0.73, z1 + dz * 0.73
	local s1x, s1z = x1 + dx * 0.30, z1 + dz * 0.30
	local s2x, s2z = x1 + dx * 0.70, z1 + dz * 0.70
	local yDeckLow = baseY + 0.38
	local yQ = baseY + archRise
	makeBeam3D(specs, folder, name .. "_Ramp1", x1, yDeckLow, z1, q1x, yQ - 0.35, q1z, width, 0.44, C_WOOD_DECK, "Wood")
	makeOrientedBox(
		specs,
		folder,
		name .. "_Span",
		s1x,
		s1z,
		s2x,
		s2z,
		width,
		yQ - 0.25,
		yQ + 0.25,
		C_WOOD_DECK,
		"Wood"
	)
	makeBeam3D(specs, folder, name .. "_Ramp2", q2x, yQ - 0.35, q2z, x2, yDeckLow, z2, width, 0.44, C_WOOD_DECK, "Wood")
	local len = math.sqrt(dx * dx + dz * dz)
	local rx, rz = -dz / len, dx / len
	for sIdx, side in { -1, 1 } do
		local ox, oz = rx * (width * 0.44) * side, rz * (width * 0.44) * side
		makeOrientedBox(
			specs,
			folder,
			string.format("%s_Rail%d", name, sIdx),
			s1x + ox,
			s1z + oz,
			s2x + ox,
			s2z + oz,
			0.36,
			yQ + 0.28,
			yQ + 1.10,
			C_BRONZE_RIB,
			"Metal"
		)
	end
end

-- Elevated Skybridge Ribbon Promenade (Image 1 Bottom-Right: piers support trim-separated deck spans)
local function addElevatedSkybridge(
	specs: { PartSpec },
	folder: string,
	name: string,
	pts: { Pt2D },
	width: number,
	baseY: number,
	deckY: number
)
	local capR = width * 0.62
	for idx, pt in pts do
		makeCylinder(
			specs,
			folder,
			string.format("%s_Pier%d", name, idx),
			pt[1],
			pt[2],
			0.85,
			baseY,
			deckY,
			C_STEEL_POST,
			"Metal"
		)
		makeCylinder(
			specs,
			folder,
			string.format("%s_PierCap%d", name, idx),
			pt[1],
			pt[2],
			capR,
			deckY,
			deckY + 0.55,
			C_BORDER_STONE,
			"Concrete"
		)
	end
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dx * dx + dz * dz)
		local trim = capR + 0.15
		if len > trim * 2 + 1.0 then
			local tx, tz = dx / len, dz / len
			makeOrientedBox(
				specs,
				folder,
				string.format("%s_Deck%d", name, i),
				a[1] + tx * trim,
				a[2] + tz * trim,
				b[1] - tx * trim,
				b[2] - tz * trim,
				width,
				deckY,
				deckY + 0.52,
				C_CANOPY_WHITE,
				"Concrete"
			)
		end
	end
end

-- Builds Park 1: Khuon_Vien_Cong_Vien_Bac (Triangular NE park filling 100% up to surrounding road limits)
local function buildBacPark(specs: { PartSpec })
	local distFolder = "Districts/Khuon_Vien_Cong_Vien_Bac"
	local lmFolder = "Landmarks/Khuon_Vien_Cong_Vien_Bac_Landmark"

	-- Exact road-hugging clipped right-triangle bounds:
	-- West edge X=574.5 (tabbed to X=575.5 north of Z=-279.5 to clear CornerFlare_Park_W_MidN_ES),
	-- North short edge Z=-283.5 (575.5..606.0), NW chamfer -> (635.0, -260.0),
	-- Main NE Hypotenuse (635.0, -260.0) -> (814.5, -84.6),
	-- East short edge X=814.5 (-84.6..-40.5), South edge Z=-40.5 (574.5..814.5).

	-- Layer 0 (Y = 2.50..2.90): Fill ONLY the regions OUTSIDE BAC_FOOTPRINT_RECT [575..682, -214..-40.5]
	makeBox(
		specs,
		distFolder,
		"Bac_OuterBase_WStrip",
		574.5,
		575.0,
		2.50,
		2.90,
		-279.5,
		-40.5,
		C_BORDER_STONE,
		"Concrete"
	)
	makeBox(specs, distFolder, "Bac_OuterBase_NW", 575.5, 606.0, 2.50, 2.90, -283.5, -214.0, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "Bac_OuterBase_NM", 606.0, 635.0, 2.50, 2.90, -260.0, -214.0, C_BORDER_STONE, "Concrete")
	makeTriangleXZ(
		specs,
		distFolder,
		"Bac_OuterBase_NTopTri",
		{ 606.0, -283.5 },
		{ 606.0, -260.0 },
		{ 635.0, -260.0 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Bac_OuterBase_NEArm",
		{ 635.0, -260.0 },
		{ 635.0, -214.0 },
		{ 682.0, -214.0 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)
	makeBox(
		specs,
		distFolder,
		"Bac_OuterBase_ERect",
		682.0,
		814.5,
		2.50,
		2.90,
		-84.6,
		-40.5,
		C_BORDER_STONE,
		"Concrete"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Bac_OuterBase_ETri",
		{ 682.0, -214.0 },
		{ 682.0, -84.6 },
		{ 814.5, -84.6 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)

	-- Layer 1 (Y = 2.90..3.10): Full manicured triangle lawn + crisp stone edge border
	makeBox(specs, distFolder, "Bac_Lawn_WStrip", 574.5, 575.5, 2.90, 3.10, -279.5, -40.5, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "Bac_Lawn_NW", 575.5, 606.0, 2.90, 3.10, -283.5, -40.5, C_LAWN_BRIGHT, "Grass")
	makeBox(specs, distFolder, "Bac_Lawn_Mid", 606.0, 635.0, 2.90, 3.10, -260.0, -40.5, C_LAWN_BRIGHT, "Grass")
	makeTriangleXZ(
		specs,
		distFolder,
		"Bac_Lawn_NTopTri",
		{ 606.0, -283.5 },
		{ 606.0, -260.0 },
		{ 635.0, -260.0 },
		2.90,
		3.10,
		C_LAWN_MEADOW,
		"Grass"
	)
	makeBox(specs, distFolder, "Bac_Lawn_SE", 635.0, 814.5, 2.90, 3.10, -84.6, -40.5, C_LAWN_BRIGHT, "Grass")
	makeTriangleXZ(
		specs,
		distFolder,
		"Bac_Lawn_MainTri",
		{ 635.0, -260.0 },
		{ 635.0, -84.6 },
		{ 814.5, -84.6 },
		2.90,
		3.10,
		C_LAWN_MEADOW,
		"Grass"
	)

	-- Perimeter Architectural Border Trim (Y = 3.10..3.18) tracing all 5 outer edges cleanly without corner overlap
	makeBox(specs, distFolder, "Bac_Curb_West", 574.6, 578.2, 3.10, 3.18, -279.0, -44.6, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "Bac_Curb_South", 578.5, 810.2, 3.10, 3.18, -44.2, -40.5, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "Bac_Curb_East", 810.5, 814.5, 3.10, 3.18, -83.5, -44.2, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "Bac_Curb_North", 575.5, 604.5, 3.10, 3.18, -283.5, -280.0, C_BORDER_STONE, "Concrete")
	makeOrientedBox(
		specs,
		distFolder,
		"Bac_Curb_NW",
		607.5,
		-279.5,
		633.5,
		-258.5,
		3.2,
		3.10,
		3.18,
		C_BORDER_STONE,
		"Concrete"
	)
	makeOrientedBox(
		specs,
		distFolder,
		"Bac_Curb_Hypotenuse",
		637.5,
		-254.5,
		809.0,
		-86.5,
		3.4,
		3.10,
		3.18,
		C_TERRA,
		"Concrete"
	)

	-- Sculpted Green Meadow Islands & Terraced Courts (Y = 3.10..3.18)
	makeBox(specs, distFolder, "Bac_MeadowBand_W", 580.0, 591.0, 3.10, 3.18, -94.0, -52.0, C_LAWN_DEEP, "Grass")
	makeBox(specs, distFolder, "Bac_ChessPlaza_NW", 581.0, 604.5, 3.10, 3.20, -272.0, -240.0, C_WALK_SLATE, "Concrete")
	makeBox(specs, distFolder, "Bac_ChessStripe_1", 584.0, 601.5, 3.20, 3.28, -267.0, -260.0, C_WALK_CREAM, "Concrete")
	makeBox(specs, distFolder, "Bac_ChessStripe_2", 584.0, 601.5, 3.20, 3.28, -252.0, -245.0, C_WALK_CREAM, "Concrete")

	-- Central Star Plaza (holds Khuon_Vien_Cong_Vien_Bac_RoofLabel centered at (644, 3.45, -104), 76 x 38 -> [606..682, -123..-85])
	makeCylinder(specs, distFolder, "Bac_CentralPlaza_Base", 644.0, -104.0, 50.0, 3.10, 3.22, C_APRICOT, "Concrete")
	makeBox(specs, distFolder, "Bac_StarWing_EW", 596.0, 692.0, 3.22, 3.34, -128.0, -80.0, C_WALK_CREAM, "Concrete")
	makeBox(specs, distFolder, "Bac_StarWing_NS_N", 620.0, 668.0, 3.22, 3.34, -150.0, -128.5, C_WALK_SLATE, "Concrete")
	makeBox(specs, distFolder, "Bac_StarWing_NS_S", 620.0, 668.0, 3.22, 3.34, -79.5, -58.0, C_WALK_SLATE, "Concrete")
	-- Flat open central terrace slab directly supporting RoofLabel (3.34..3.45, 0 occlusion)
	makeBox(specs, distFolder, "Bac_RoofLabelPad", 603.0, 685.0, 3.34, 3.45, -126.0, -82.0, C_WALK_CREAM, "Concrete")

	-- Axial Promenade Ribbons connecting West Gate, South Blvd & East Apex (strictly outside CentralPlaza radius 50)
	makeBox(specs, distFolder, "Bac_WestGateWalk", 578.5, 593.5, 3.10, 3.22, -112.0, -96.0, C_WALK_CREAM, "Concrete")
	makeBox(specs, distFolder, "Bac_SouthGateWalk", 636.0, 652.0, 3.10, 3.22, -53.5, -44.5, C_WALK_CREAM, "Concrete")
	makeOrientedBox(
		specs,
		distFolder,
		"Bac_DiagPromenade",
		698.0,
		-114.0,
		730.0,
		-85.0,
		7.6,
		3.10,
		3.20,
		C_WALK_CREAM,
		"Concrete"
	)

	-- North Reflecting Lagoon & Woven Lattice Pavilion (Image 1 Top-Center, centered at (624, -196))
	makeCylinder(specs, distFolder, "Bac_Lagoon_Coping", 624.0, -196.0, 34.0, 3.10, 3.22, C_COPING_LIGHT, "Concrete")
	makeCylinder(specs, distFolder, "Bac_Lagoon_Water", 624.0, -196.0, 30.5, 3.22, 3.34, C_WATER_POOL, "Glass")
	makeCylinder(specs, distFolder, "Bac_Lagoon_EastLobeWater", 679.0, -172.0, 14.0, 3.10, 3.24, C_WATER_POOL, "Glass")
	addWovenLatticePavilion(specs, distFolder, "Bac_WovenPavilion", 622.0, -198.0, 14.5, 14.5, 3.34)
	-- Pedestrian arched Budapest footbridge crossing cleanly above East lobe water
	addArchedFootbridge(specs, distFolder, "Bac_PondBridge", 662.0, -184.0, 696.0, -160.0, 4.6, 3.35, 2.2)

	-- East Acute Apex Focal Garden: Apricot Circular Court + Cyan Cloud Canopy (Image 1 Top-Left + Bottom-Left)
	addCircularApricotCourt(specs, distFolder, "Bac_EastCourt", 752.0, -68.0, 22.0, 3.10, true)

	-- Elevated White Skybridge Ribbon along NE diagonal meadow (Image 1 Bottom-Right)
	addElevatedSkybridge(specs, distFolder, "Bac_Skybridge", {
		{ 670.0, -214.0 },
		{ 700.0, -184.0 },
		{ 726.0, -156.0 },
		{ 748.0, -124.0 },
	}, 4.8, 3.10, 6.20)

	-- Sample Park Trees inside Landmarks/Khuon_Vien_Cong_Vien_Bac_Landmark (strictly clear of RoofLabel & roads)
	local bacTrees = {
		{ x = 589, z = -224, s = 0.95, c = C_FOLIAGE_A },
		{ x = 590, z = -168, s = 0.90, c = C_FOLIAGE_B },
		{ x = 590, z = -70, s = 1.00, c = C_FOLIAGE_A },
		{ x = 616, z = -54, s = 0.92, c = C_FOLIAGE_WARM },
		{ x = 678, z = -56, s = 0.96, c = C_FOLIAGE_B },
		{ x = 716, z = -66, s = 0.94, c = C_FOLIAGE_A },
		{ x = 790, z = -58, s = 0.86, c = C_FOLIAGE_B },
		{ x = 706, z = -114, s = 0.95, c = C_FOLIAGE_A },
		{ x = 674, z = -148, s = 0.88, c = C_FOLIAGE_WARM },
		{ x = 596, z = -256, s = 0.85, c = C_FOLIAGE_B },
		{ x = 640, z = -244, s = 0.82, c = C_FOLIAGE_A },
		{ x = 758, z = -102, s = 0.82, c = C_FOLIAGE_B },
	}
	for i, t in bacTrees do
		addParkTree(specs, lmFolder, string.format("ParkBac_Tree%02d", i), t.x, t.z, 3.20, t.s, t.c)
	end
end

-- Builds Park 2: Khuon_Vien_Cong_Vien_Nam (Triangular SE park with Stop_04 notch, filling 100% of plot)
local function buildNamPark(specs: { PartSpec })
	local distFolder = "Districts/Khuon_Vien_Cong_Vien_Nam"
	local lmFolder = "Landmarks/Khuon_Vien_Cong_Vien_Nam_Landmark"

	-- West edge follows Highway_Segment_093 East footway: Xw(z) = 574.8 + 0.03616 * z
	-- East straight edge Z=0.5..69.5 at X=814.5
	-- Stop_04_Bay.Platform notch: (814.5,69.5)->(801.5,69.5)->(761.0,114.5)->(772.0,127.5)
	-- SE long hypotenuse parallel to Highway_Segment_013 Footway: (772.0,127.5) -> (586.8,332.5)
	local function xW(z: number): number
		return 574.8 + 0.03616 * z
	end

	-- Layer 0 (Y = 2.50..2.90): Fill outer wings strictly OUTSIDE NAM_FOOTPRINT_RECT [580..720, 0.5..178]
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_OuterBase_WTap",
		{ xW(0.5), 0.5 },
		{ 580.0, 0.5 },
		{ 580.0, 143.8 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)
	makeBox(specs, distFolder, "Nam_OuterBase_EBox", 720.0, 814.5, 2.50, 2.90, 0.5, 69.5, C_BORDER_STONE, "Concrete")
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_OuterBase_StopA",
		{ 720.0, 69.5 },
		{ 801.5, 69.5 },
		{ 761.0, 114.5 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_OuterBase_StopB",
		{ 720.0, 69.5 },
		{ 761.0, 114.5 },
		{ 720.0, 127.5 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_OuterBase_StopC",
		{ 720.0, 127.5 },
		{ 761.0, 114.5 },
		{ 772.0, 127.5 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_OuterBase_SEWing",
		{ 720.0, 127.5 },
		{ 772.0, 127.5 },
		{ 720.0, 178.0 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)
	-- South triangle from Z=178 down to South apex (586.8, 332.5)
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_OuterBase_SWedgeA",
		{ xW(178.0), 178.0 },
		{ 720.0, 178.0 },
		{ xW(332.5), 332.5 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_OuterBase_SWedgeB",
		{ 720.0, 178.0 },
		{ 726.3, 178.0 },
		{ xW(332.5), 332.5 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)

	-- Layer 1 (Y = 2.90..3.10): Complete full-polygon lawn base covering 100% of Nam plot (NWSliver stops cleanly at Z=178)
	makeBox(specs, distFolder, "Nam_Lawn_NCore", 582.0, 814.5, 2.90, 3.10, 0.5, 69.5, C_LAWN_BRIGHT, "Grass")
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_Lawn_NWSliverA",
		{ xW(0.5), 0.5 },
		{ 582.0, 0.5 },
		{ 582.0, 178.0 },
		2.90,
		3.10,
		C_LAWN_BRIGHT,
		"Grass"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_Lawn_NWSliverB",
		{ xW(0.5), 0.5 },
		{ 582.0, 178.0 },
		{ xW(178.0), 178.0 },
		2.90,
		3.10,
		C_LAWN_BRIGHT,
		"Grass"
	)
	makeBox(specs, distFolder, "Nam_Lawn_MidCore", 582.0, 761.0, 2.90, 3.10, 69.5, 114.5, C_LAWN_MEADOW, "Grass")
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_Lawn_StopSlope",
		{ 761.0, 69.5 },
		{ 801.5, 69.5 },
		{ 761.0, 114.5 },
		2.90,
		3.10,
		C_LAWN_MEADOW,
		"Grass"
	)
	makeBox(specs, distFolder, "Nam_Lawn_MidBand", 582.0, 720.0, 2.90, 3.10, 114.5, 178.0, C_LAWN_BRIGHT, "Grass")
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_Lawn_StopJoinA",
		{ 720.0, 114.5 },
		{ 761.0, 114.5 },
		{ 720.0, 127.5 },
		2.90,
		3.10,
		C_LAWN_BRIGHT,
		"Grass"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_Lawn_StopJoinB",
		{ 720.0, 127.5 },
		{ 761.0, 114.5 },
		{ 772.0, 127.5 },
		2.90,
		3.10,
		C_LAWN_BRIGHT,
		"Grass"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_Lawn_SERibbon",
		{ 720.0, 127.5 },
		{ 772.0, 127.5 },
		{ 720.0, 178.0 },
		2.90,
		3.10,
		C_LAWN_BRIGHT,
		"Grass"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_Lawn_SouthTriA",
		{ 582.0, 178.0 },
		{ 726.3, 178.0 },
		{ xW(332.5), 332.5 },
		2.90,
		3.10,
		C_LAWN_MEADOW,
		"Grass"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"Nam_Lawn_SouthTriB",
		{ xW(178.0), 178.0 },
		{ 582.0, 178.0 },
		{ xW(332.5), 332.5 },
		2.90,
		3.10,
		C_LAWN_MEADOW,
		"Grass"
	)

	-- Perimeter Stone & Terracotta Promenade Border (Y = 3.10..3.18) inset strictly inside borders with clean corners
	makeBox(specs, distFolder, "Nam_Curb_North", 579.2, 810.2, 3.10, 3.18, 0.5, 4.2, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "Nam_Curb_East", 810.5, 814.5, 3.10, 3.18, 4.5, 68.8, C_BORDER_STONE, "Concrete")
	makeOrientedBox(
		specs,
		distFolder,
		"Nam_Curb_West",
		xW(5.0) + 2.2,
		5.0,
		xW(322.0) + 2.2,
		322.0,
		3.4,
		3.10,
		3.18,
		C_BORDER_STONE,
		"Concrete"
	)
	makeOrientedBox(
		specs,
		distFolder,
		"Nam_Curb_Stop04",
		796.5,
		71.8,
		762.0,
		110.2,
		2.8,
		3.10,
		3.18,
		C_TERRA,
		"Concrete"
	)
	makeOrientedBox(
		specs,
		distFolder,
		"Nam_Curb_SEDiag",
		766.8,
		129.8,
		594.0,
		321.5,
		3.0,
		3.10,
		3.18,
		C_TERRA,
		"Concrete"
	)

	-- Central Octagonal Star Plaza & Formal Arrival Blvd (Khuon_Vien_Cong_Vien_Nam_RoofLabel at (656, 3.45, 115), 80 x 42 -> [616..696, 94..136])
	makeCylinder(specs, distFolder, "Nam_CentralPlaza_Apricot", 656.0, 115.0, 46.5, 3.10, 3.22, C_APRICOT, "Concrete")
	makeBox(specs, distFolder, "Nam_StarWing_EW", 611.0, 701.0, 3.22, 3.34, 91.0, 139.0, C_WALK_CREAM, "Concrete")
	makeBox(specs, distFolder, "Nam_StarWing_NS_N", 632.0, 680.0, 3.22, 3.34, 70.0, 90.5, C_WALK_SLATE, "Concrete")
	makeBox(specs, distFolder, "Nam_StarWing_NS_S", 632.0, 680.0, 3.22, 3.34, 139.5, 160.0, C_WALK_SLATE, "Concrete")
	makeBox(specs, distFolder, "Nam_RoofLabelPad", 613.0, 699.0, 3.34, 3.45, 92.0, 138.0, C_WALK_CREAM, "Concrete")

	-- West Entrance Apron aligned to SignPost (570, 115) & Stop_04 Welcome Axis (strictly clear of Curb_West & CentralPlaza r=46.5)
	makeBox(specs, distFolder, "Nam_WestEntryProm", 584.2, 608.5, 3.10, 3.22, 105.0, 125.0, C_WALK_CREAM, "Concrete")
	makeOrientedBox(
		specs,
		distFolder,
		"Nam_Stop04AxisWalk",
		706.0,
		96.0,
		756.0,
		76.0,
		8.0,
		3.10,
		3.20,
		C_WALK_CREAM,
		"Concrete"
	)

	-- NE Hub (Image 2 Fragment 1): 8-Point White Star Origami Pavilion near Stop_04 arrival (756, 38)
	addStarOrigamiPavilion(specs, distFolder, "Nam_StarPavilion", 756.0, 38.0, 22.0, 3.10)
	-- Modernist Chessboard Terrace Strip along North-East border (674..718)
	makeBox(specs, distFolder, "Nam_NorthChessDeck", 674.0, 718.0, 3.10, 3.20, 10.0, 52.0, C_WALK_SLATE, "Concrete")
	makeBox(specs, distFolder, "Nam_NorthChessInlay1", 678.0, 714.0, 3.20, 3.28, 14.0, 24.0, C_WALK_CREAM, "Concrete")
	makeBox(specs, distFolder, "Nam_NorthChessInlay2", 678.0, 714.0, 3.20, 3.28, 34.0, 46.0, C_WALK_CREAM, "Concrete")

	-- NW Quadrant: Twin-Lobe Reflecting Lagoon + Arched Budapest Footbridge (Image 2 Zones 2 & 8, separated cleanly)
	makeCylinder(specs, distFolder, "Nam_LakeW_Coping", 614.0, 32.0, 21.0, 3.10, 3.20, C_COPING_LIGHT, "Concrete")
	makeCylinder(specs, distFolder, "Nam_LakeW_Water", 614.0, 32.0, 18.0, 3.20, 3.32, C_WATER_POOL, "Glass")
	makeCylinder(specs, distFolder, "Nam_LakeE_Coping", 650.0, 44.0, 13.0, 3.10, 3.20, C_COPING_LIGHT, "Concrete")
	makeCylinder(specs, distFolder, "Nam_LakeE_Water", 650.0, 44.0, 10.2, 3.20, 3.32, C_WATER_POOL, "Glass")
	addArchedFootbridge(specs, distFolder, "Nam_LakeBridge", 612.0, 16.0, 646.0, 62.0, 4.4, 3.34, 2.3)

	-- South Taper Architecture (Z = 168..328, clear of CentralPlaza):
	-- 1. Overlapping Translucent Ring Canopies over Wood Decks (Image 1 Bottom-Center)
	addRingCanopyCluster(specs, distFolder, "Nam_RingPavilion", {
		{ x = 622.0, z = 198.0, r = 17.0, h = 5.4 },
		{ x = 658.0, z = 186.0, r = 14.0, h = 6.2 },
		{ x = 606.0, z = 228.0, r = 13.0, h = 4.9 },
	}, 3.10)

	-- 2. Elevated White Skybridge Ribbon along SE diagonal meadow (Image 1 Bottom-Right)
	addElevatedSkybridge(specs, distFolder, "Nam_Skybridge", {
		{ 726.0, 142.0 },
		{ 702.0, 174.0 },
		{ 676.0, 206.0 },
		{ 650.0, 236.0 },
	}, 4.8, 3.10, 6.20)

	-- 3. Active Terraced Court + Southern Faceted Observation Tower (Image 2 Zone 7 & 11)
	makeBox(specs, distFolder, "Nam_SouthCourt_Pad", 592.0, 631.0, 3.10, 3.22, 246.0, 272.0, C_APRICOT, "Concrete")
	makeBox(specs, distFolder, "Nam_SouthCourt_Inlay", 596.0, 627.0, 3.22, 3.30, 249.0, 269.0, C_WALK_CREAM, "Concrete")
	-- Observation Lookout Beacon at Southern Triangle Tip (604, 286)
	makeCylinder(specs, distFolder, "Nam_Lookout_Base", 603.0, 288.0, 9.0, 3.10, 3.50, C_WALK_SLATE, "Concrete")
	makeCylinder(specs, distFolder, "Nam_Lookout_Shaft", 603.0, 288.0, 4.2, 3.50, 13.50, C_BRONZE_RIB, "Wood")
	makeCylinder(specs, distFolder, "Nam_Lookout_Deck", 603.0, 288.0, 6.5, 13.50, 14.30, C_CANOPY_WHITE, "Concrete")
	makeCylinder(specs, distFolder, "Nam_Lookout_Crown", 603.0, 288.0, 2.2, 14.30, 17.50, C_CANOPY_CYAN, "Glass")

	-- Structured Park Trees strictly clear of RoofLabel [616..696, 94..136] and boundaries
	local namTrees = {
		{ x = 588, z = 16, s = 0.92, c = C_FOLIAGE_A },
		{ x = 588, z = 68, s = 0.90, c = C_FOLIAGE_B },
		{ x = 590, z = 148, s = 0.95, c = C_FOLIAGE_A },
		{ x = 674, z = 14, s = 0.88, c = C_FOLIAGE_WARM },
		{ x = 798, z = 18, s = 0.88, c = C_FOLIAGE_B },
		{ x = 798, z = 58, s = 0.90, c = C_FOLIAGE_A },
		{ x = 720, z = 72, s = 0.85, c = C_FOLIAGE_B },
		{ x = 686, z = 160, s = 0.92, c = C_FOLIAGE_WARM },
		{ x = 636, z = 232, s = 0.88, c = C_FOLIAGE_A },
		{ x = 594, z = 204, s = 0.84, c = C_FOLIAGE_B },
		{ x = 602, z = 308, s = 0.78, c = C_FOLIAGE_A },
		{ x = 590, z = 40, s = 1.55, c = C_FOLIAGE_B },
		{ x = 610, z = 62, s = 1.65, c = C_FOLIAGE_A },
		{ x = 649, z = 22, s = 1.50, c = C_FOLIAGE_B },
		{ x = 671, z = 52, s = 1.60, c = C_FOLIAGE_A },
	}
	for i, t in namTrees do
		addParkTree(specs, lmFolder, string.format("ParkNam_Tree%02d", i), t.x, t.z, 3.20, t.s, t.c)
	end
end

-- Builds Park 3: Cum_Cong_Vien_Cay_Xanh_Dong (3 rectangular linear corridor strips: BacStrip, MidStrip, SouthStrip)
local function buildEastGreenCorridor(specs: { PartSpec })
	local distFolder = "Districts/Cum_Cong_Vien_Cay_Xanh_Dong"
	local lmFolder = "Landmarks/Cum_Cong_Vien_Cay_Xanh_Dong_Landmark"

	-- =========================================================================
	-- 3A. BAC STRIP: X=[458.5..529.5], Z=[-280.0..-129.5] + N/S flush center tabs
	-- =========================================================================
	makeBox(specs, distFolder, "EG_Bac_Base", 458.5, 529.5, 2.50, 2.90, -280.0, -129.5, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "EG_Bac_Base_NTab", 463.0, 524.5, 2.50, 2.90, -284.5, -280.0, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "EG_Bac_Base_STab", 463.0, 524.5, 2.50, 2.90, -129.5, -125.5, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "EG_Bac_Lawn", 458.5, 529.5, 2.90, 3.10, -280.0, -129.5, C_LAWN_BRIGHT, "Grass")
	makeBox(specs, distFolder, "EG_Bac_Lawn_NTab", 463.0, 524.5, 2.90, 3.10, -284.5, -280.0, C_LAWN_MEADOW, "Grass")
	makeBox(specs, distFolder, "EG_Bac_Lawn_STab", 463.0, 524.5, 2.90, 3.10, -129.5, -125.5, C_LAWN_MEADOW, "Grass")
	-- Linear chessboard terraces & modern pergola colonnade over shallow mirror pond (Image 1 Top-Right)
	makeBox(specs, distFolder, "EG_Bac_Band1", 460.0, 528.0, 3.10, 3.22, -264.0, -244.0, C_WALK_CREAM, "Concrete")
	makeBox(specs, distFolder, "EG_Bac_Band2", 460.0, 528.0, 3.10, 3.22, -166.0, -146.0, C_WALK_CREAM, "Concrete")
	makeBox(specs, distFolder, "EG_Bac_WalkE", 514.0, 525.0, 3.10, 3.20, -244.0, -166.0, C_TERRA, "Concrete")
	makeBox(
		specs,
		distFolder,
		"EG_Bac_PondCoping",
		474.0,
		508.0,
		3.10,
		3.22,
		-234.0,
		-176.0,
		C_COPING_LIGHT,
		"Concrete"
	)
	makeBox(specs, distFolder, "EG_Bac_PondWater", 477.0, 505.0, 3.22, 3.34, -231.0, -179.0, C_WATER_POOL, "Glass")
	-- Modern white pergola frames spanning pond N/S edges
	for i, pz in { -226.0, -205.0, -184.0 } do
		makeBox(
			specs,
			distFolder,
			string.format("EG_Bac_PergPostW%d", i),
			474.2,
			475.6,
			3.22,
			8.20,
			pz - 0.7,
			pz + 0.7,
			C_STEEL_POST,
			"Metal"
		)
		makeBox(
			specs,
			distFolder,
			string.format("EG_Bac_PergPostE%d", i),
			506.4,
			507.8,
			3.22,
			8.20,
			pz - 0.7,
			pz + 0.7,
			C_STEEL_POST,
			"Metal"
		)
		makeBox(
			specs,
			distFolder,
			string.format("EG_Bac_PergBeam%d", i),
			473.5,
			508.5,
			8.20,
			9.00,
			pz - 1.2,
			pz + 1.2,
			C_CANOPY_WHITE,
			"SmoothPlastic"
		)
	end

	-- =========================================================================
	-- 3B. MID POCKET STRIP: X=[458.5..529.5], Z=[-84.5..-40.5] (notched X<=524.5 for Z<-80 to clear CornerFlare)
	-- =========================================================================
	makeBox(specs, distFolder, "EG_Mid_BaseS", 458.5, 529.5, 2.50, 2.90, -80.0, -40.5, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "EG_Mid_BaseN", 463.0, 524.5, 2.50, 2.90, -84.5, -80.0, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "EG_Mid_LawnS", 458.5, 529.5, 2.90, 3.10, -80.0, -40.5, C_LAWN_MEADOW, "Grass")
	makeBox(specs, distFolder, "EG_Mid_LawnN", 463.0, 524.5, 2.90, 3.10, -84.5, -80.0, C_LAWN_MEADOW, "Grass")
	makeBox(specs, distFolder, "EG_Mid_BandW", 464.0, 478.0, 3.10, 3.22, -78.0, -44.0, C_WALK_CREAM, "Concrete")
	makeBox(specs, distFolder, "EG_Mid_BandE", 510.0, 524.0, 3.10, 3.22, -78.0, -44.0, C_WALK_CREAM, "Concrete")
	addCircularApricotCourt(specs, distFolder, "EG_Mid_Court", 494.0, -62.0, 14.0, 3.10, false)

	-- =========================================================================
	-- 3C. SOUTH MAIN STRIP: West X=458.5, East tilted along Seg_093 -> min(538.5, 530 + 0.03616*Z), Z=0.5..371.5
	-- Clears: SignBoard [488.5..499.5, 3.6..4.4] (Z<6.5 notched X<486 & X>502.5) and Metro_SE_Taper_N [463..485, 367..378]
	-- =========================================================================
	local function xEastS(z: number): number
		return math.min(538.5, 530.0 + 0.03616 * z)
	end
	-- Layer 0 (Y = 2.50..2.90) STRICTLY outside DONG_FOOTPRINT_RECT [458.5..529.5, 6.5..365.5]
	makeBox(specs, distFolder, "EG_South_BaseNW", 458.5, 486.0, 2.50, 2.90, 0.5, 6.5, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "EG_South_BaseNE", 502.5, 530.0, 2.50, 2.90, 0.5, 6.5, C_BORDER_STONE, "Concrete")
	makeTriangleXZ(
		specs,
		distFolder,
		"EG_South_BaseEWedge",
		{ 529.5, 6.5 },
		{ xEastS(6.5), 6.5 },
		{ xEastS(235.0), 235.0 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)
	makeBox(
		specs,
		distFolder,
		"EG_South_BaseERectS",
		529.5,
		538.5,
		2.50,
		2.90,
		235.0,
		365.5,
		C_BORDER_STONE,
		"Concrete"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"EG_South_BaseETriS",
		{ 529.5, 6.5 },
		{ xEastS(235.0), 235.0 },
		{ 529.5, 235.0 },
		2.50,
		2.90,
		C_BORDER_STONE,
		"Concrete"
	)
	makeBox(specs, distFolder, "EG_South_BaseSTab", 486.5, 538.5, 2.50, 2.90, 365.5, 371.5, C_BORDER_STONE, "Concrete")

	-- Layer 1 (Y = 2.90..3.10): Full manicured corridor lawn
	makeBox(specs, distFolder, "EG_South_LawnNW", 458.5, 486.0, 2.90, 3.10, 0.5, 6.5, C_LAWN_BRIGHT, "Grass")
	makeBox(specs, distFolder, "EG_South_LawnNE", 502.5, 530.0, 2.90, 3.10, 0.5, 6.5, C_LAWN_BRIGHT, "Grass")
	makeBox(specs, distFolder, "EG_South_LawnMain", 458.5, 529.5, 2.90, 3.10, 6.5, 365.5, C_LAWN_BRIGHT, "Grass")
	makeTriangleXZ(
		specs,
		distFolder,
		"EG_South_LawnEWedgeA",
		{ 529.5, 6.5 },
		{ xEastS(6.5), 6.5 },
		{ xEastS(235.0), 235.0 },
		2.90,
		3.10,
		C_LAWN_BRIGHT,
		"Grass"
	)
	makeTriangleXZ(
		specs,
		distFolder,
		"EG_South_LawnEWedgeB",
		{ 529.5, 6.5 },
		{ xEastS(235.0), 235.0 },
		{ 529.5, 235.0 },
		2.90,
		3.10,
		C_LAWN_BRIGHT,
		"Grass"
	)
	makeBox(specs, distFolder, "EG_South_LawnERectS", 529.5, 538.5, 2.90, 3.10, 235.0, 365.5, C_LAWN_BRIGHT, "Grass")
	makeBox(specs, distFolder, "EG_South_LawnSTab", 486.5, 538.5, 2.90, 3.10, 365.5, 371.5, C_LAWN_MEADOW, "Grass")

	-- Architectural Curbs & Linear Chessboard Promenade Grid (Y = 3.10..3.22)
	makeBox(specs, distFolder, "EG_South_CurbW", 458.6, 461.8, 3.10, 3.18, 6.5, 365.0, C_BORDER_STONE, "Concrete")
	makeOrientedBox(
		specs,
		distFolder,
		"EG_South_CurbE",
		528.2,
		6.5,
		536.4,
		232.0,
		3.2,
		3.10,
		3.18,
		C_BORDER_STONE,
		"Concrete"
	)
	makeBox(specs, distFolder, "EG_South_CurbES", 535.2, 538.4, 3.10, 3.18, 235.5, 371.0, C_BORDER_STONE, "Concrete")
	makeBox(specs, distFolder, "EG_South_ApronEntry", 464.0, 526.0, 3.10, 3.22, 10.0, 26.0, C_WALK_CREAM, "Concrete")

	-- Upper Zone (Z = 34..120): Sculptural Apricot Court + White Cloud Canopy (Image 1 Top-Left)
	addCircularApricotCourt(specs, distFolder, "EG_South_ApricotCourt", 495.0, 74.0, 28.0, 3.10, true)
	makeBox(specs, distFolder, "EG_South_PathBand1", 464.0, 528.0, 3.10, 3.22, 114.0, 128.0, C_WALK_SLATE, "Concrete")

	-- Central Open Terrace supporting RoofLabel at (496, 3.45, 165), 56 x 42 -> [468..524, 144..186]
	makeBox(specs, distFolder, "EG_South_PlazaBase", 463.0, 531.0, 3.10, 3.24, 134.0, 196.0, C_WALK_SLATE, "Concrete")
	makeBox(
		specs,
		distFolder,
		"EG_South_RoofLabelPad",
		466.0,
		526.0,
		3.24,
		3.45,
		142.0,
		188.0,
		C_WALK_CREAM,
		"Concrete"
	)

	-- Lower Linear Zone (Z = 204..364): Minimalist Canal + Chessboard Pixel Bands + Overlapping Ring Canopies + Arched Bridge
	makeBox(
		specs,
		distFolder,
		"EG_South_CanalCoping",
		482.0,
		512.0,
		3.10,
		3.22,
		206.0,
		286.0,
		C_COPING_LIGHT,
		"Concrete"
	)
	makeBox(specs, distFolder, "EG_South_CanalWater", 485.0, 509.0, 3.22, 3.34, 209.0, 283.0, C_WATER_POOL, "Glass")
	makeBox(specs, distFolder, "EG_South_ChessW1", 464.0, 480.0, 3.10, 3.22, 206.0, 234.0, C_WALK_CREAM, "Concrete")
	makeBox(specs, distFolder, "EG_South_ChessE1", 514.0, 532.0, 3.10, 3.22, 224.0, 254.0, C_WALK_CREAM, "Concrete")
	makeBox(specs, distFolder, "EG_South_ChessW2", 464.0, 480.0, 3.10, 3.22, 254.0, 286.0, C_APRICOT, "Concrete")
	addArchedFootbridge(specs, distFolder, "EG_South_CanalBridge", 480.5, 246.0, 513.5, 246.0, 5.2, 3.40, 1.9)

	-- Twin Overlapping Ring Canopies at South Promenade (Z = 298..356)
	addRingCanopyCluster(specs, distFolder, "EG_South_RingCluster", {
		{ x = 486.0, z = 314.0, r = 16.0, h = 5.4 },
		{ x = 514.0, z = 336.0, r = 14.5, h = 6.2 },
	}, 3.10)
	makeBox(specs, distFolder, "EG_South_EndWalk", 492.0, 532.0, 3.10, 3.22, 354.0, 368.0, C_WALK_CREAM, "Concrete")

	-- Structured Linear Trees along all 3 strips (strictly outside RoofLabel [468..524, 144..186] & SignBoard)
	local dongTrees = {
		{ x = 492, z = -268, s = 0.88, c = C_FOLIAGE_A },
		{ x = 518, z = -205, s = 0.82, c = C_FOLIAGE_B },
		{ x = 468, z = -205, s = 0.80, c = C_FOLIAGE_WARM },
		{ x = 492, z = -142, s = 0.88, c = C_FOLIAGE_A },
		{ x = 472, z = -60, s = 0.80, c = C_FOLIAGE_B },
		{ x = 518, z = -60, s = 0.80, c = C_FOLIAGE_A },
		{ x = 470, z = 38, s = 0.86, c = C_FOLIAGE_A },
		{ x = 522, z = 38, s = 0.84, c = C_FOLIAGE_B },
		{ x = 470, z = 104, s = 0.84, c = C_FOLIAGE_WARM },
		{ x = 524, z = 104, s = 0.84, c = C_FOLIAGE_A },
		{ x = 524, z = 212, s = 0.86, c = C_FOLIAGE_B },
		{ x = 472, z = 244, s = 0.80, c = C_FOLIAGE_A },
		{ x = 524, z = 276, s = 0.86, c = C_FOLIAGE_A },
		{ x = 474, z = 346, s = 0.84, c = C_FOLIAGE_B },
	}
	for i, t in dongTrees do
		addParkTree(specs, lmFolder, string.format("GreenStrip_Tree%02d", i), t.x, t.z, 3.22, t.s, t.c)
	end
end

function ParkBuilder.build(): { PartSpec }
	local specs: { PartSpec } = {}
	buildBacPark(specs)
	buildNamPark(specs)
	buildEastGreenCorridor(specs)
	return specs
end

return ParkBuilder
