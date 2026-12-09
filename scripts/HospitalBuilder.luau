--!strict
-- Pure exterior architecture builder for Benh_Vien_1 and Benh_Vien_2.
-- Combines French Classical stone colonnades, pilasters, entablature cornices, and slate
-- parapet accents with modern Functionalism & Minimalism glazed curtain walls, crisp
-- horizontal floor bands, and geometric sun-shading fins.
-- Fills 100% of both registered footprints without trees, fences, vehicles, or extra clutter:
--   * Benh_Vien_1: X=[-345..-218], Z=[-182..-128] (127 x 54 studs)
--   * Benh_Vien_2: X=[-170..-86],  Z=[-80..68]    (84 x 148 studs)

local HospitalBuilder = {}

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

HospitalBuilder.BV1_FOOTPRINT = { minX = -345.0, maxX = -218.0, minZ = -182.0, maxZ = -128.0 }
HospitalBuilder.BV2_FOOTPRINT = { minX = -170.0, maxX = -86.0, minZ = -80.0, maxZ = 68.0 }

HospitalBuilder.BV1_ROOF_LABEL_SPEC = {
	cx = -256.0,
	bottomY = 20.5,
	cz = -155.0,
	size = { 74.0, 42.0 },
}

HospitalBuilder.BV2_ROOF_LABEL_SPEC = {
	cx = -128.0,
	bottomY = 22.5,
	cz = 24.0,
	size = { 76.0, 52.0 },
}

local C_GRANITE = { 108, 114, 122 }
local C_LIMESTONE = { 236, 228, 210 }
local C_LIMESTONE_TRIM = { 246, 242, 230 }
local C_CURTAIN_GLASS = { 54, 112, 152 }
local C_GLASS_DARK = { 38, 76, 108 }
local C_MULLION_ALU = { 198, 206, 216 }
local C_STEEL_DARK = { 58, 66, 78 }
local C_SLATE_MANSARD = { 64, 78, 96 }
local C_ROOF_WHITE = { 230, 234, 240 }
local C_CROSS_RED = { 212, 54, 62 }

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
		tag: string?,
	}?
)
	local sx, sy, sz = x2 - x1, y2 - y1, z2 - z1
	local cx, cy, cz = (x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5
	local o = opts or {}
	local tg = o.tierGroup or "DistrictMass"
	local cf: { number }
	local outSize: { number } = { sx, sy, sz }
	if o.partShape == "Cylinder" then
		cf = { cx, cy, cz, 0, -1, 0, 1, 0, 0, 0, 0, 1 }
		outSize = { sy, sx, sz }
	else
		cf = { cx, cy, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
	end
	local defaultTags = if tg == "LandmarkDecor"
		then { "BH_Landmark", o.tag or "BH_HospitalExterior" }
		else { "BH_District", o.tag or "BH_HospitalExterior" }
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
		tags = defaultTags,
		tierGroup = tg,
		yRange = { y1, y2 },
		zRange = { z1, z2 },
		polyXY = { { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 } },
		polyXZ = { { x1, z1 }, { x2, z1 }, { x2, z2 }, { x1, z2 } },
	})
end

local function makeCrossEmblem(
	specs: { PartSpec },
	lmFolder: string,
	prefix: string,
	cx: number,
	cz: number,
	y1: number,
	y2: number,
	armHalfLen: number,
	armHalfThick: number
)
	makeBox(
		specs,
		lmFolder,
		prefix .. "_CrossH",
		cx - armHalfLen,
		cx + armHalfLen,
		y1,
		y2,
		cz - armHalfThick,
		cz + armHalfThick,
		C_CROSS_RED,
		"SmoothPlastic",
		{ tierGroup = "LandmarkDecor", canCollide = false }
	)
	makeBox(
		specs,
		lmFolder,
		prefix .. "_CrossN",
		cx - armHalfThick,
		cx + armHalfThick,
		y1,
		y2,
		cz - armHalfLen,
		cz - armHalfThick - 0.05,
		C_CROSS_RED,
		"SmoothPlastic",
		{ tierGroup = "LandmarkDecor", canCollide = false }
	)
	makeBox(
		specs,
		lmFolder,
		prefix .. "_CrossS",
		cx - armHalfThick,
		cx + armHalfThick,
		y1,
		y2,
		cz + armHalfThick + 0.05,
		cz + armHalfLen,
		C_CROSS_RED,
		"SmoothPlastic",
		{ tierGroup = "LandmarkDecor", canCollide = false }
	)
end

local function buildHospital1(specs: { PartSpec })
	local distFolder = "Districts/Benh_Vien_1"
	local lmFolder = "Landmarks/Benh_Vien_1_Landmark"
	-- Footprint: X=[-345..-218], Z=[-182..-128] (127 x 54)
	-- RoofLabel: X=[-293..-219], Z=[-176..-134], bottomY=20.5

	-- 1. Full-plot granite plinth (Y = 2.90 .. 3.70)
	makeBox(specs, distFolder, "BV1_GranitePlinth", -344.5, -218.5, 2.90, 3.70, -181.5, -128.5, C_GRANITE, "Concrete")
	-- North classical entry steps facing SignBoard (-282, -187.5)
	makeBox(specs, distFolder, "BV1_NorthStep", -298, -264, 3.70, 4.15, -181.4, -177.8, C_LIMESTONE_TRIM, "Concrete")

	-- 2. Main Minimalist Glass Curtain-Wall Podium + Floor Bands (Y = 3.70 .. 11.20)
	makeBox(
		specs,
		distFolder,
		"BV1_LowerGlass_F1",
		-343.2,
		-219.8,
		3.70,
		7.18,
		-177.2,
		-129.8,
		C_CURTAIN_GLASS,
		"SmoothPlastic"
	)
	makeBox(specs, distFolder, "BV1_Band1", -343.6, -219.4, 7.20, 7.80, -177.6, -129.4, C_LIMESTONE, "Concrete")
	makeBox(
		specs,
		distFolder,
		"BV1_LowerGlass_F2",
		-343.2,
		-219.8,
		7.82,
		11.18,
		-177.2,
		-129.8,
		C_CURTAIN_GLASS,
		"SmoothPlastic"
	)
	makeBox(specs, distFolder, "BV1_Band2", -343.8, -219.2, 11.20, 12.10, -178.0, -129.0, C_LIMESTONE_TRIM, "Concrete")

	-- French classical pilasters & minimalist vertical curtain mullions on South & North podium
	for i = 0, 7 do
		local px = -338 + i * 16.5
		if px < -301 or px > -261 then
			makeBox(
				specs,
				distFolder,
				string.format("BV1_PodiumPilasterN_F1_%d", i + 1),
				px - 0.9,
				px + 0.9,
				3.70,
				7.18,
				-178.0,
				-177.25,
				C_LIMESTONE,
				"Concrete"
			)
			makeBox(
				specs,
				distFolder,
				string.format("BV1_PodiumPilasterN_F2_%d", i + 1),
				px - 0.9,
				px + 0.9,
				7.82,
				11.18,
				-178.0,
				-177.25,
				C_LIMESTONE,
				"Concrete"
			)
		end
		makeBox(
			specs,
			distFolder,
			string.format("BV1_PodiumPilasterS_F1_%d", i + 1),
			px - 0.9,
			px + 0.9,
			3.70,
			7.18,
			-129.75,
			-129.0,
			C_LIMESTONE,
			"Concrete"
		)
		makeBox(
			specs,
			distFolder,
			string.format("BV1_PodiumPilasterS_F2_%d", i + 1),
			px - 0.9,
			px + 0.9,
			7.82,
			11.18,
			-129.75,
			-129.0,
			C_LIMESTONE,
			"Concrete"
		)
	end

	-- North French Classical Colonnade Portico + Overhanging Glass Canopy (X=[-296..-266], Z=[-181.3..-177.3])
	for i = 0, 3 do
		local cx = -293 + i * 10
		makeBox(
			specs,
			distFolder,
			string.format("BV1_NorthCol_%d", i + 1),
			cx - 1.0,
			cx + 1.0,
			4.15,
			11.18,
			-180.6,
			-178.6,
			C_LIMESTONE_TRIM,
			"Concrete",
			{ partShape = "Cylinder" }
		)
	end
	makeBox(
		specs,
		distFolder,
		"BV1_NorthCanopy",
		-299,
		-263,
		11.20,
		12.30,
		-181.6,
		-178.05,
		C_LIMESTONE_TRIM,
		"Concrete"
	)
	makeBox(
		specs,
		distFolder,
		"BV1_NorthEntEmblem",
		-283,
		-279,
		11.55,
		11.95,
		-181.7,
		-181.62,
		C_CROSS_RED,
		"SmoothPlastic"
	)

	-- East Emergency Drop-off Canopy aligned to Sec_CW_Hospital1_Jct (Z=-161)
	makeBox(specs, distFolder, "BV1_EastCanopy", -219.75, -218.2, 8.20, 9.20, -167, -155, C_MULLION_ALU, "Metal")

	-- 3. Upper Clinical East & Center Block (Y = 12.10 .. 20.50, supports RoofLabel at (-256, 20.50, -155))
	makeBox(
		specs,
		distFolder,
		"BV1_EastGlassBlock",
		-294.0,
		-219.8,
		12.10,
		19.70,
		-177.2,
		-129.8,
		C_GLASS_DARK,
		"SmoothPlastic"
	)
	-- Minimalist architectural brise-soleil aluminum louver ribs strictly outside EastMullions
	for _, yLouvre in ipairs({ 14.5, 17.2 }) do
		makeBox(
			specs,
			distFolder,
			string.format("BV1_EastLouvreN_%d", math.floor(yLouvre)),
			-293.8,
			-219.6,
			yLouvre,
			yLouvre + 0.45,
			-178.1,
			-177.65,
			C_MULLION_ALU,
			"Metal"
		)
		makeBox(
			specs,
			distFolder,
			string.format("BV1_EastLouvreS_%d", math.floor(yLouvre)),
			-293.8,
			-219.6,
			yLouvre,
			yLouvre + 0.45,
			-129.35,
			-128.9,
			C_MULLION_ALU,
			"Metal"
		)
	end
	for i = 0, 4 do
		local px = -288 + i * 16.5
		makeBox(
			specs,
			distFolder,
			string.format("BV1_EastMullionN_%d", i + 1),
			px - 0.55,
			px + 0.55,
			12.10,
			19.68,
			-177.6,
			-177.22,
			C_LIMESTONE_TRIM,
			"Concrete"
		)
		makeBox(
			specs,
			distFolder,
			string.format("BV1_EastMullionS_%d", i + 1),
			px - 0.55,
			px + 0.55,
			12.10,
			19.68,
			-129.78,
			-129.4,
			C_LIMESTONE_TRIM,
			"Concrete"
		)
	end
	makeBox(
		specs,
		distFolder,
		"BV1_EastRoofSlab",
		-294.2,
		-219.2,
		19.70,
		20.50,
		-177.8,
		-129.2,
		C_ROOF_WHITE,
		"Concrete"
	)

	-- 4. West French Classical + Modern Wing (X=[-343.5..-295.0], strictly West of RoofLabel minX=-293)
	--    Combines stone pilaster frame, glazed bays & stepped slate-blue Mansard crown
	makeBox(
		specs,
		distFolder,
		"BV1_WestPavilionStone",
		-342.5,
		-295.2,
		12.10,
		21.60,
		-177.2,
		-129.8,
		C_LIMESTONE,
		"Concrete"
	)
	-- West recessed glass facade windows between pilasters
	for i = 0, 2 do
		local wz = -170 + i * 15
		makeBox(
			specs,
			distFolder,
			string.format("BV1_WestWinW_%d", i + 1),
			-342.9,
			-342.52,
			13.20,
			20.20,
			wz - 3.6,
			wz + 3.6,
			C_CURTAIN_GLASS,
			"SmoothPlastic"
		)
	end
	for _, bx in ipairs({ -330, -310 }) do
		makeBox(
			specs,
			distFolder,
			string.format("BV1_WestWinN_%d", math.abs(bx)),
			bx - 4.2,
			bx + 4.2,
			13.20,
			20.20,
			-177.6,
			-177.22,
			C_CURTAIN_GLASS,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			distFolder,
			string.format("BV1_WestWinS_%d", math.abs(bx)),
			bx - 4.2,
			bx + 4.2,
			13.20,
			20.20,
			-129.78,
			-129.4,
			C_CURTAIN_GLASS,
			"SmoothPlastic"
		)
	end
	-- Classical Cornice + French Slate Mansard Crown (X=[-343..-295]) + Medical Cross Emblem
	makeBox(
		specs,
		distFolder,
		"BV1_WestCornice",
		-343.2,
		-294.6,
		21.60,
		22.40,
		-178.0,
		-129.0,
		C_LIMESTONE_TRIM,
		"Concrete"
	)
	makeBox(
		specs,
		distFolder,
		"BV1_WestMansard",
		-340.5,
		-296.5,
		22.40,
		24.40,
		-175.5,
		-131.5,
		C_SLATE_MANSARD,
		"Slate"
	)
	makeBox(
		specs,
		distFolder,
		"BV1_WestRoofCap",
		-338.0,
		-298.5,
		24.40,
		25.00,
		-173.0,
		-134.0,
		C_ROOF_WHITE,
		"Concrete"
	)
	makeCrossEmblem(specs, lmFolder, "BV1", -318.0, -155.0, 25.00, 25.70, 14.0, 4.5)
end

local function buildHospital2(specs: { PartSpec })
	local distFolder = "Districts/Benh_Vien_2"
	local lmFolder = "Landmarks/Benh_Vien_2_Landmark"
	-- Footprint: X=[-170..-86], Z=[-80..68] (84 x 148)
	-- RoofLabel: X=[-166..-90], Z=[-14..62], bottomY=22.5

	-- 1. Full-plot granite plinth (Y = 2.90 .. 3.70)
	makeBox(specs, distFolder, "BV2_GranitePlinth", -169.5, -86.5, 2.90, 3.70, -79.5, 67.5, C_GRANITE, "Concrete")
	-- West main entrance steps (facing SignBoard at X=-175.5, Z=-6) & South steps (aligned to Sec_Hospital2_Ent X=-148)
	makeBox(specs, distFolder, "BV2_WestStep", -169.4, -165.8, 3.70, 4.15, -22.0, 10.0, C_LIMESTONE_TRIM, "Concrete")
	makeBox(specs, distFolder, "BV2_SouthStep", -160.0, -136.0, 3.70, 4.15, 63.8, 67.4, C_LIMESTONE_TRIM, "Concrete")

	-- 2. Glazed Curtain-Wall Podium filling plot (Y = 3.70 .. 11.80)
	makeBox(
		specs,
		distFolder,
		"BV2_LowerGlass_F1",
		-165.6,
		-88.0,
		3.70,
		7.38,
		-78.0,
		63.6,
		C_CURTAIN_GLASS,
		"SmoothPlastic"
	)
	makeBox(specs, distFolder, "BV2_PodiumBand1", -166.0, -87.6, 7.40, 8.00, -78.4, 64.0, C_LIMESTONE, "Concrete")
	makeBox(
		specs,
		distFolder,
		"BV2_LowerGlass_F2",
		-165.6,
		-88.0,
		8.02,
		11.78,
		-78.0,
		63.6,
		C_CURTAIN_GLASS,
		"SmoothPlastic"
	)
	makeBox(
		specs,
		distFolder,
		"BV2_PodiumBand2",
		-166.4,
		-87.2,
		11.80,
		12.70,
		-78.8,
		64.4,
		C_LIMESTONE_TRIM,
		"Concrete"
	)

	-- French classical pilasters along East & West podium elevations
	for i = 0, 8 do
		local pz = -72 + i * 16.5
		if pz < -25 or pz > 13 then
			makeBox(
				specs,
				distFolder,
				string.format("BV2_PodiumPilasterW_F1_%d", i + 1),
				-166.4,
				-165.65,
				3.70,
				7.38,
				pz - 0.9,
				pz + 0.9,
				C_LIMESTONE,
				"Concrete"
			)
			makeBox(
				specs,
				distFolder,
				string.format("BV2_PodiumPilasterW_F2_%d", i + 1),
				-166.4,
				-165.65,
				8.02,
				11.78,
				pz - 0.9,
				pz + 0.9,
				C_LIMESTONE,
				"Concrete"
			)
		end
		makeBox(
			specs,
			distFolder,
			string.format("BV2_PodiumPilasterE_F1_%d", i + 1),
			-87.95,
			-87.2,
			3.70,
			7.38,
			pz - 0.9,
			pz + 0.9,
			C_LIMESTONE,
			"Concrete"
		)
		makeBox(
			specs,
			distFolder,
			string.format("BV2_PodiumPilasterE_F2_%d", i + 1),
			-87.95,
			-87.2,
			8.02,
			11.78,
			pz - 0.9,
			pz + 0.9,
			C_LIMESTONE,
			"Concrete"
		)
	end

	-- West French Classical Colonnade Portico + Canopy (Z=[-21..9], facing West Avenue)
	for i = 0, 3 do
		local cz = -18 + i * 8
		makeBox(
			specs,
			distFolder,
			string.format("BV2_WestCol_%d", i + 1),
			-169.0,
			-167.0,
			4.15,
			11.58,
			cz - 1.0,
			cz + 1.0,
			C_LIMESTONE_TRIM,
			"Concrete",
			{ partShape = "Cylinder" }
		)
	end
	makeBox(
		specs,
		distFolder,
		"BV2_WestCanopy",
		-169.4,
		-166.45,
		11.60,
		12.68,
		-24.0,
		12.0,
		C_LIMESTONE_TRIM,
		"Concrete"
	)
	makeBox(
		specs,
		distFolder,
		"BV2_WestEntEmblem",
		-169.5,
		-169.42,
		11.95,
		12.35,
		-8.0,
		-4.0,
		C_CROSS_RED,
		"SmoothPlastic"
	)

	-- South Entrance Colonnade Portico (X=[-158..-138], facing South Hospital2 crosswalk)
	for i = 0, 2 do
		local cx = -156 + i * 8
		makeBox(
			specs,
			distFolder,
			string.format("BV2_SouthCol_%d", i + 1),
			cx - 0.9,
			cx + 0.9,
			4.15,
			11.58,
			65.0,
			66.8,
			C_LIMESTONE_TRIM,
			"Concrete",
			{ partShape = "Cylinder" }
		)
	end
	makeBox(
		specs,
		distFolder,
		"BV2_SouthCanopy",
		-160.5,
		-135.5,
		11.60,
		12.68,
		64.55,
		67.3,
		C_LIMESTONE_TRIM,
		"Concrete"
	)

	-- 3. South & Central Minimalist Clinical Block (Y = 12.70 .. 22.50, cradles RoofLabel at (-128, 22.50, 24))
	makeBox(
		specs,
		distFolder,
		"BV2_SouthGlassBlock",
		-166.3,
		-87.7,
		12.70,
		21.70,
		-15.0,
		64.4,
		C_GLASS_DARK,
		"SmoothPlastic"
	)
	-- French limestone corner piers outside SouthGlassBlock & strictly outside Louvres
	local quoinX = { { -167.25, -166.35 }, { -87.65, -86.75 } }
	local quoinZ = { { -14.8, -13.2 }, { 62.8, 64.4 } }
	for xi, qx in ipairs(quoinX) do
		for zi, qz in ipairs(quoinZ) do
			makeBox(
				specs,
				distFolder,
				string.format("BV2_SouthQuoin_%d_%d", xi, zi),
				qx[1],
				qx[2],
				12.70,
				21.68,
				qz[1],
				qz[2],
				C_LIMESTONE,
				"Concrete"
			)
		end
	end
	for _, yLouvre in ipairs({ 15.2, 18.2 }) do
		makeBox(
			specs,
			distFolder,
			string.format("BV2_SouthLouvreW_%d", math.floor(yLouvre)),
			-167.2,
			-166.55,
			yLouvre,
			yLouvre + 0.45,
			-12.5,
			62.0,
			C_MULLION_ALU,
			"Metal"
		)
		makeBox(
			specs,
			distFolder,
			string.format("BV2_SouthLouvreE_%d", math.floor(yLouvre)),
			-87.45,
			-86.8,
			yLouvre,
			yLouvre + 0.45,
			-12.5,
			62.0,
			C_MULLION_ALU,
			"Metal"
		)
	end
	makeBox(specs, distFolder, "BV2_SouthRoofSlab", -167.0, -87.0, 21.70, 22.50, -15.5, 65.0, C_ROOF_WHITE, "Concrete")

	-- 4. North Tall Clinical Tower (Z=[-78.5..-16.2], strictly North of RoofLabel minZ=-14)
	--    Mid French Classical limestone colonnade section (Y = 12.70 .. 22.50)
	makeBox(specs, distFolder, "BV2_NorthMidStone", -166.5, -87.5, 12.70, 22.50, -78.0, -16.5, C_LIMESTONE, "Concrete")
	for i = 0, 3 do
		local wz = -71 + i * 16
		makeBox(
			specs,
			distFolder,
			string.format("BV2_NorthWinW_%d", i + 1),
			-166.9,
			-166.52,
			14.00,
			21.00,
			wz - 3.6,
			wz + 3.6,
			C_CURTAIN_GLASS,
			"SmoothPlastic"
		)
		makeBox(
			specs,
			distFolder,
			string.format("BV2_NorthWinE_%d", i + 1),
			-87.48,
			-87.1,
			14.00,
			21.00,
			wz - 3.6,
			wz + 3.6,
			C_CURTAIN_GLASS,
			"SmoothPlastic"
		)
	end
	-- Classical Cornice transition at Y=22.50..23.40
	makeBox(
		specs,
		distFolder,
		"BV2_NorthMidCornice",
		-167.4,
		-86.6,
		22.50,
		23.40,
		-78.8,
		-16.0,
		C_LIMESTONE_TRIM,
		"Concrete"
	)

	-- Upper Minimalist Panoramic Glass Curtain-Wall Tower (Y = 23.40 .. 29.80)
	makeBox(
		specs,
		distFolder,
		"BV2_NorthUpperGlass",
		-163.5,
		-90.5,
		23.40,
		29.40,
		-75.5,
		-18.5,
		C_CURTAIN_GLASS,
		"SmoothPlastic"
	)
	for _, bx in ipairs({ -155, -137, -119, -101 }) do
		makeBox(
			specs,
			distFolder,
			string.format("BV2_UpperFinN_%d", math.abs(bx)),
			bx - 0.5,
			bx + 0.5,
			23.40,
			29.38,
			-76.0,
			-75.55,
			C_MULLION_ALU,
			"Metal"
		)
		makeBox(
			specs,
			distFolder,
			string.format("BV2_UpperFinS_%d", math.abs(bx)),
			bx - 0.5,
			bx + 0.5,
			23.40,
			29.38,
			-18.45,
			-18.0,
			C_MULLION_ALU,
			"Metal"
		)
	end
	-- Stepped Mansard Slate Crown + Roof Helideck-clean slab + Medical Red Cross
	makeBox(
		specs,
		distFolder,
		"BV2_NorthCrownSlate",
		-164.5,
		-89.5,
		29.40,
		31.20,
		-76.5,
		-17.5,
		C_SLATE_MANSARD,
		"Slate"
	)
	makeBox(specs, distFolder, "BV2_NorthRoofCap", -161.5, -92.5, 31.20, 31.80, -73.5, -20.5, C_ROOF_WHITE, "Concrete")
	makeCrossEmblem(specs, lmFolder, "BV2", -128.0, -47.0, 31.80, 32.50, 18.0, 5.5)
end

function HospitalBuilder.build(): { PartSpec }
	local specs: { PartSpec } = {}
	buildHospital1(specs)
	buildHospital2(specs)
	return specs
end

return HospitalBuilder
