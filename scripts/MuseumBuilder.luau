--!strict
-- Pure exterior architecture builder for Bao_Tang_Lich_Su ("Bảo Tàng Lịch Sử").
-- Blends French Classical (limestone colonnade portico, pilasters, entablature cornice,
-- symmetrical proportions) with Functionalism & Minimalism (4-tier stacked composition:
-- recessed glass Open Plinth, cantilevered monolithic History Container with rhythmic slit
-- windows & relief mural panel, flat Rooftop Square, and cylindrical glass-fin Kaleidoscope
-- pavilion with cantilevered canopy).
-- Fills the full Bao_Tang_Lich_Su_Footprint (X=[62..408], Z=[-428..-328], 346 x 100 studs).
-- Exterior architecture ONLY — zero trees, benches, lamps, fences, vehicles, or clutter.

local MuseumBuilder = {}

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

MuseumBuilder.FOOTPRINT_RECT = {
	minX = 62.0,
	maxX = 408.0,
	minZ = -428.0,
	maxZ = -328.0,
}

MuseumBuilder.ROOF_LABEL_SPEC = {
	cx = 235.0,
	bottomY = 24.5,
	cz = -378.0,
	size = { 176.0, 54.0 },
}

local C_PLINTH_DARK = { 74, 78, 86 }
local C_GLASS = { 48, 88, 118 }
local C_GLASS_LIGHT = { 132, 178, 206 }
local C_LIMESTONE = { 226, 212, 182 }
local C_LIMESTONE_TRIM = { 242, 232, 208 }
local C_MURAL_GOLD = { 196, 146, 74 }
local C_MURAL_TERRA = { 164, 78, 56 }
local C_MURAL_OCHRE = { 214, 178, 108 }
local C_ROOF_DECK = { 194, 196, 200 }
local C_CANOPY_WHITE = { 236, 240, 244 }
local C_FIN_STEEL = { 168, 176, 188 }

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
		canCollide: boolean?,
		transparency: number?,
		tierGroup: string?,
	}?
)
	local sx, sy, sz = x2 - x1, y2 - y1, z2 - z1
	local cx, cy, cz = (x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5
	local o = opts or {}
	local cf: { number }
	local outSize: { number } = { sx, sy, sz }
	if o.partShape == "Cylinder" then
		cf = { cx, cy, cz, 0, -1, 0, 1, 0, 0, 0, 0, 1 }
		outSize = { sy, sx, sz }
	else
		cf = { cx, cy, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
	end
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
		tags = { "BH_District", "BH_MuseumExterior" },
		tierGroup = o.tierGroup or "DistrictMass",
		yRange = { y1, y2 },
		zRange = { z1, z2 },
		polyXY = { { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 } },
		polyXZ = { { x1, z1 }, { x2, z1 }, { x2, z2 }, { x1, z2 } },
	})
end

function MuseumBuilder.build(): { PartSpec }
	local specs: { PartSpec } = {}
	local distFolder = "Districts/Bao_Tang_Lich_Su"

	-- =========================================================================
	-- TIER 4: OPEN PLINTH (Y = 2.90 .. 9.40, recessed minimalist glass & stone base)
	-- =========================================================================
	makeBox(specs, distFolder, "Plinth_BaseSlab", 62.5, 407.5, 2.90, 3.50, -427.5, -328.5, C_PLINTH_DARK, "Concrete")
	-- North entrance steps (facing Stop_03 / SignBoard)
	makeBox(specs, distFolder, "Plinth_NorthStep1", 184, 286, 3.50, 4.00, -427.4, -424.2, C_LIMESTONE_TRIM, "Concrete")
	makeBox(specs, distFolder, "Plinth_NorthStep2", 184, 286, 4.00, 4.50, -424.1, -421.0, C_LIMESTONE_TRIM, "Concrete")
	-- Recessed minimalist ground-floor glass & dark frame core
	makeBox(specs, distFolder, "Plinth_CoreGlass", 68.0, 402.0, 3.50, 9.40, -420.5, -333.5, C_GLASS, "SmoothPlastic")
	-- Minimalist vertical mullions along North & South plinth
	for i = 0, 16 do
		local mx = 74 + i * 20
		makeBox(
			specs,
			distFolder,
			string.format("Plinth_MullionN_%02d", i + 1),
			mx - 0.35,
			mx + 0.35,
			3.50,
			9.38,
			-421.0,
			-420.55,
			C_PLINTH_DARK,
			"Metal"
		)
		makeBox(
			specs,
			distFolder,
			string.format("Plinth_MullionS_%02d", i + 1),
			mx - 0.35,
			mx + 0.35,
			3.50,
			9.38,
			-333.45,
			-333.0,
			C_PLINTH_DARK,
			"Metal"
		)
	end

	-- =========================================================================
	-- TIER 3: HISTORY CONTAINER (Y = 9.40 .. 22.80)
	--   Cantilevered French-Classical limestone ring block filling 346 x 100 footprint
	--   4 perimeter wings framing the central courtyard deck (X=[145..325], Z=[-401..-355])
	-- =========================================================================
	-- West Wing (X=[63..145], Z=[-427..-329])
	makeBox(specs, distFolder, "Container_WingW", 63.0, 145.0, 9.40, 22.80, -427.0, -329.0, C_LIMESTONE, "Concrete")
	-- East Wing (X=[325..407], Z=[-427..-329])
	makeBox(specs, distFolder, "Container_WingE", 325.0, 407.0, 9.40, 22.80, -427.0, -329.0, C_LIMESTONE, "Concrete")
	-- North Wing (X=[145.05..324.95], Z=[-427..-401])
	makeBox(specs, distFolder, "Container_WingN", 145.05, 324.95, 9.40, 22.80, -427.0, -401.0, C_LIMESTONE, "Concrete")
	-- South Wing (X=[145.05..324.95], Z=[-355..-329])
	makeBox(specs, distFolder, "Container_WingS", 145.05, 324.95, 9.40, 22.80, -355.0, -329.0, C_LIMESTONE, "Concrete")

	-- Central Courtyard RoofLabel Support Deck (Y = 9.40 .. 24.50, supports 176x54 RoofLabel at Y=24.50)
	makeBox(
		specs,
		distFolder,
		"Courtyard_LabelDeck",
		145.05,
		324.95,
		9.40,
		24.50,
		-400.95,
		-355.05,
		C_ROOF_DECK,
		"Concrete"
	)

	-- Classical Stringcourse Belt & Upper Entablature Cornice around outer perimeter (split around North Mural Frame)
	makeBox(specs, distFolder, "Cornice_N_W", 62.4, 181.95, 22.0, 22.80, -427.6, -427.05, C_LIMESTONE_TRIM, "Concrete")
	makeBox(specs, distFolder, "Cornice_N_E", 288.05, 407.6, 22.0, 22.80, -427.6, -427.05, C_LIMESTONE_TRIM, "Concrete")
	makeBox(specs, distFolder, "Cornice_S", 62.4, 407.6, 22.0, 22.80, -328.95, -328.4, C_LIMESTONE_TRIM, "Concrete")
	makeBox(specs, distFolder, "Cornice_W", 62.4, 62.95, 22.0, 22.80, -427.0, -329.0, C_LIMESTONE_TRIM, "Concrete")
	makeBox(specs, distFolder, "Cornice_E", 407.05, 407.6, 22.0, 22.80, -427.0, -329.0, C_LIMESTONE_TRIM, "Concrete")

	-- Functionalist vertical slit windows + French classical pilasters on West & East facades
	for i = 0, 5 do
		local wz = -418 + i * 16
		makeBox(
			specs,
			distFolder,
			string.format("Win_W_%d", i + 1),
			62.6,
			62.95,
			11.5,
			20.2,
			wz - 1.8,
			wz + 1.8,
			C_GLASS,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			distFolder,
			string.format("Win_E_%d", i + 1),
			407.05,
			407.4,
			11.5,
			20.2,
			wz - 1.8,
			wz + 1.8,
			C_GLASS,
			"SmoothPlastic"
		)
	end
	-- Vertical slit windows on North & South wings (outside central portico X=[176..294])
	for _, bx in ipairs({ 78, 96, 114, 132, 154, 316, 338, 356, 374, 392 }) do
		makeBox(
			specs,
			distFolder,
			string.format("Win_N_%d", bx),
			bx - 1.6,
			bx + 1.6,
			11.5,
			20.2,
			-427.4,
			-427.05,
			C_GLASS,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			distFolder,
			string.format("Win_S_%d", bx),
			bx - 1.6,
			bx + 1.6,
			11.5,
			20.2,
			-328.95,
			-328.6,
			C_GLASS,
			"SmoothPlastic"
		)
	end

	-- =========================================================================
	-- FRENCH CLASSICAL PORTICO + MVRDV PROJECTING RELIEF MURAL BOX (North Entrance)
	-- =========================================================================
	-- 6 Classical Cylindrical Columns supporting the cantilevered History Container & Portico (X=[188..282])
	for i = 0, 5 do
		local cx = 190 + i * 18
		makeBox(
			specs,
			distFolder,
			string.format("Portico_Col_%d", i + 1),
			cx - 1.3,
			cx + 1.3,
			4.00,
			9.38,
			-427.95,
			-425.35,
			C_LIMESTONE_TRIM,
			"Concrete",
			{ partShape = "Cylinder" }
		)
	end
	-- Projecting Minimalist Mural Box overhanging the colonnade (Y=13.50..22.80, Z=[-427.95..-427.05])
	makeBox(
		specs,
		distFolder,
		"Portico_MuralFrame",
		182,
		288,
		13.50,
		22.80,
		-427.95,
		-427.05,
		C_LIMESTONE_TRIM,
		"Concrete"
	)
	-- Geometric Historical Relief Mural Panels (warm ochre/terracotta/gold mosaic)
	local muralColors = { C_MURAL_TERRA, C_MURAL_GOLD, C_MURAL_OCHRE, C_MURAL_TERRA, C_MURAL_GOLD }
	for i = 1, 5 do
		local mx1 = 186 + (i - 1) * 19.6
		makeBox(
			specs,
			distFolder,
			string.format("Portico_MuralPanel_%d", i),
			mx1,
			mx1 + 17.6,
			14.5,
			21.6,
			-428.0,
			-427.96,
			muralColors[i],
			"SmoothPlastic"
		)
	end

	-- =========================================================================
	-- TIER 2: ROOFTOP SQUARE (Y = 22.80 .. 24.40, flat minimalist perimeter roof)
	-- =========================================================================
	makeBox(specs, distFolder, "RoofDeck_W", 63.0, 145.0, 22.80, 24.40, -427.0, -329.0, C_ROOF_DECK, "Concrete")
	makeBox(specs, distFolder, "RoofDeck_E", 325.0, 407.0, 22.80, 24.40, -427.0, -329.0, C_ROOF_DECK, "Concrete")
	makeBox(specs, distFolder, "RoofDeck_N", 145.05, 324.95, 22.80, 24.40, -427.0, -401.0, C_ROOF_DECK, "Concrete")
	makeBox(specs, distFolder, "RoofDeck_S", 145.05, 324.95, 22.80, 24.40, -355.0, -329.0, C_ROOF_DECK, "Concrete")
	-- Minimalist low roof parapets
	makeBox(specs, distFolder, "Parapet_N", 63.0, 407.0, 24.40, 25.40, -427.0, -426.2, C_LIMESTONE_TRIM, "Concrete")
	makeBox(specs, distFolder, "Parapet_S", 63.0, 407.0, 24.40, 25.40, -329.8, -329.0, C_LIMESTONE_TRIM, "Concrete")
	makeBox(specs, distFolder, "Parapet_W", 63.0, 63.8, 24.40, 25.40, -426.15, -329.85, C_LIMESTONE_TRIM, "Concrete")
	makeBox(specs, distFolder, "Parapet_E", 406.2, 407.0, 24.40, 25.40, -426.15, -329.85, C_LIMESTONE_TRIM, "Concrete")

	-- =========================================================================
	-- TIER 1: KALEIDOSCOPE PAVILION (on East Rooftop Square X=[334..398], Z=[-410..-346])
	--   Strictly outside RoofLabel (maxX=323) so 0 top-down occlusion
	-- =========================================================================
	makeBox(specs, distFolder, "Kaleido_Base", 336, 396, 24.40, 25.40, -408, -348, C_PLINTH_DARK, "Concrete")
	-- Cylindrical glass rotunda core + vertical minimalist fin ribs
	makeBox(
		specs,
		distFolder,
		"Kaleido_GlassDrum",
		346,
		386,
		25.40,
		33.80,
		-398,
		-358,
		C_GLASS_LIGHT,
		"Glass",
		{ partShape = "Cylinder", transparency = 0.25 }
	)
	for i = 0, 7 do
		local ang = (i / 8) * math.pi * 2
		local fx = 366 + math.cos(ang) * 29.8
		local fz = -378 + math.sin(ang) * 29.8
		makeBox(
			specs,
			distFolder,
			string.format("Kaleido_Fin_%d", i + 1),
			fx - 0.5,
			fx + 0.5,
			25.40,
			33.80,
			fz - 0.5,
			fz + 0.5,
			C_FIN_STEEL,
			"Metal"
		)
	end
	-- Cantilevered minimalist floating square canopy
	makeBox(specs, distFolder, "Kaleido_Canopy", 332, 400, 33.80, 34.90, -412, -344, C_CANOPY_WHITE, "Metal")

	return specs
end

return MuseumBuilder
