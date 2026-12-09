--!strict
-- Procedural builder for the 3 adjacent Metropolis Extension residential/commercial blocks:
--   - Khu_Metropolitan_MoRong_Bac  (X=[458.5..638.5], Z=[-431.2..-280.0])
--   - Khu_Metropolitan_MoRong_Giua (X=[458.5..638.5], Z=[-224.7..-31.7])
--   - Khu_Metropolitan_MoRong_Nam  (X=[458.5..638.5], Z=[21.3..214.3])
--
-- Each tower:
--   1. Covers 100% of its assigned sub-plot footprint (eliminating remaining ground grass).
--   2. Aligns orthogonally (0 deg / 90 deg — strictly straight 180-deg two-sided orientation)
--      facing the bordering roads and pedestrian walkways on front and back sides.
--   3. Features 2-3 glass-clad lower podium floors housing a visible supermarket (Floor 1)
--      and offices (Floors 2-3), with 1 dedicated entrance portal on both front and back.

local MetroHousingBuilder = {}

export type PartSpec = {
	folderPath: string,
	name: string,
	shapeKind: string?,
	size: { number },
	cframe: { number },
	color: { number },
	material: string,
	canCollide: boolean,
	transparency: number?,
}

export type BlockSpec = {
	district: string,
	name: string,
	style: string,
	cx: number,
	cz: number,
	rotDeg: number,
	plotSizeX: number, -- local X width (depth between front/back roads)
	plotSizeZ: number, -- local Z length (span along street)
	podiumFloors: number, -- 2 or 3 glass-clad lower floors
	towerFloors: number, -- upper residential/office tower floors
	twinShafts: boolean?, -- for extra-long EastMid plot
	baseY: number?,
}

local C_PLINTH_STONE = { 176, 180, 186 }
local C_CURB_SLATE = { 74, 82, 94 }
local C_GLASS_CURTAIN = { 122, 162, 186 }
local C_GLASS_DOOR = { 165, 210, 236 }
local C_MULLION_DARK = { 42, 48, 54 }
local C_CANOPY_METAL = { 48, 54, 62 }
local C_PODIUM_BRICK_WARM = { 126, 68, 54 }
local C_PODIUM_BRICK_DEEP = { 98, 54, 46 }
local C_PODIUM_BRICK_TAN = { 154, 102, 78 }
local C_PODIUM_LIMESTONE = { 212, 206, 196 }
local C_PODIUM_BASE_STONE = { 164, 162, 158 }
local C_INTERIOR_FLOOR = { 218, 214, 206 }
local C_CEILING_LIGHT = { 255, 246, 224 }

-- Supermarket interior colors
local C_SHELF_FRAME = { 214, 218, 224 }
local C_SHELF_WARM = { 212, 118, 72 }
local C_SHELF_FRESH = { 86, 166, 98 }
local C_CHILLER_BLUE = { 82, 142, 198 }
local C_CHECKOUT_RED = { 188, 64, 58 }

-- Office interior colors
local C_DESK_WOOD = { 196, 168, 134 }
local C_MONITOR_DARK = { 38, 44, 54 }
local C_CHAIR_BLUE = { 62, 92, 138 }
local C_PARTITION = { 182, 192, 204 }

-- Upper tower facade palettes
local C_PANEL_WHITE = { 226, 228, 232 }
local C_PANEL_LIGHT = { 202, 206, 214 }
local C_PANEL_MID = { 168, 174, 184 }
local C_TAUPE_BEIGE = { 190, 176, 160 }
local C_BROWN_ACCENT = { 128, 90, 78 }
local C_WINDOW_DARK = { 44, 54, 68 }
local C_ROOF_SLAB = { 138, 142, 150 }
local C_PENTHOUSE = { 198, 202, 210 }

local function rotYMatrix(cx: number, y: number, cz: number, rotDeg: number): { number }
	local r = math.rad(rotDeg)
	local c = math.cos(r)
	local s = math.sin(r)
	return { cx, y, cz, c, 0, s, 0, 1, 0, -s, 0, c }
end

local function makeLocalBox(
	specs: { PartSpec },
	folderPath: string,
	name: string,
	ocx: number,
	obaseY: number,
	ocz: number,
	rotDeg: number,
	lx0: number,
	lx1: number,
	ly0: number,
	ly1: number,
	lz0: number,
	lz1: number,
	color: { number },
	material: string,
	canCollide: boolean?,
	transparency: number?
)
	local sx = math.abs(lx1 - lx0)
	local sy = math.abs(ly1 - ly0)
	local sz = math.abs(lz1 - lz0)
	if sx < 0.02 or sy < 0.02 or sz < 0.02 then
		return
	end
	local lmx = (lx0 + lx1) * 0.5
	local lmy = (ly0 + ly1) * 0.5
	local lmz = (lz0 + lz1) * 0.5

	local rad = math.rad(rotDeg)
	local c = math.cos(rad)
	local s = math.sin(rad)
	local wx = ocx + lmx * c + lmz * s
	local wy = obaseY + lmy
	local wz = ocz - lmx * s + lmz * c

	table.insert(specs, {
		folderPath = folderPath,
		name = name,
		shapeKind = "Block",
		size = { sx, sy, sz },
		cframe = rotYMatrix(wx, wy, wz, rotDeg),
		color = color,
		material = material,
		canCollide = if canCollide == nil then true else canCollide,
		transparency = transparency or 0,
	})
end

local function addEntrancePortal(
	specs: { PartSpec },
	folderPath: string,
	prefix: string,
	cx: number,
	baseY: number,
	cz: number,
	rotDeg: number,
	faceSign: number, -- +1 for +localX front, -1 for -localX back
	halfPodX: number,
	doorHalfW: number
)
	local tag = if faceSign > 0 then "FrontGate" else "BackGate"
	local xWall = faceSign * halfPodX
	local xOut = faceSign * (halfPodX + 1.45)
	local xIn = faceSign * (halfPodX - 0.35)
	local x0 = math.min(xWall, xOut)
	local x1 = math.max(xWall, xOut)

	-- Projecting entrance canopy (charcoal metal + limestone trim)
	makeLocalBox(
		specs,
		folderPath,
		prefix .. "_" .. tag .. "_Canopy",
		cx,
		baseY,
		cz,
		rotDeg,
		x0,
		x1,
		4.25,
		4.72,
		-(doorHalfW + 1.5),
		doorHalfW + 1.5,
		C_CANOPY_METAL,
		"Metal"
	)
	makeLocalBox(
		specs,
		folderPath,
		prefix .. "_" .. tag .. "_CanopyTrim",
		cx,
		baseY,
		cz,
		rotDeg,
		x0,
		x1,
		4.72,
		4.95,
		-(doorHalfW + 1.55),
		doorHalfW + 1.55,
		C_PODIUM_LIMESTONE,
		"Limestone"
	)
	-- Left & right brick-and-stone portal piers
	for _, sgn in ipairs({ -1, 1 }) do
		local pName = prefix .. "_" .. tag .. (if sgn < 0 then "_PierL" else "_PierR")
		makeLocalBox(
			specs,
			folderPath,
			pName,
			cx,
			baseY,
			cz,
			rotDeg,
			math.min(xIn, xWall + faceSign * 0.55),
			math.max(xIn, xWall + faceSign * 0.55),
			0.18,
			4.35,
			sgn * doorHalfW - 0.55,
			sgn * doorHalfW + 0.55,
			C_PODIUM_BRICK_DEEP,
			"Brick"
		)
	end
	-- Double glass entry doors (CanCollide=false for walkable entry)
	makeLocalBox(
		specs,
		folderPath,
		prefix .. "_" .. tag .. "_Doors",
		cx,
		baseY,
		cz,
		rotDeg,
		xWall - 0.12,
		xWall + 0.12,
		0.18,
		4.05,
		-(doorHalfW - 0.35),
		doorHalfW - 0.35,
		C_GLASS_DOOR,
		"Glass",
		false,
		0.38
	)
end

local function addSupermarketInterior(
	specs: { PartSpec },
	folderPath: string,
	prefix: string,
	cx: number,
	baseY: number,
	cz: number,
	rotDeg: number,
	halfPodX: number,
	halfPodZ: number
)
	-- Warm supermarket floor
	makeLocalBox(
		specs,
		folderPath,
		prefix .. "_MarketFloor",
		cx,
		baseY,
		cz,
		rotDeg,
		-(halfPodX - 0.3),
		halfPodX - 0.3,
		0.12,
		0.24,
		-(halfPodZ - 0.3),
		halfPodZ - 0.3,
		C_INTERIOR_FLOOR,
		"SmoothPlastic"
	)

	-- Supermarket shelving aisles on both sides of the central front-to-back walkway
	local aisleOffsetsZ = {}
	if halfPodZ >= 26 then
		aisleOffsetsZ = { -halfPodZ * 0.68, -halfPodZ * 0.42, halfPodZ * 0.42, halfPodZ * 0.68 }
	else
		aisleOffsetsZ = { -halfPodZ * 0.56, halfPodZ * 0.56 }
	end

	local shelfHalfX = math.max(3.5, halfPodX - 6.0)
	for idx, az in ipairs(aisleOffsetsZ) do
		local shelfCol = if idx % 3 == 1 then C_SHELF_WARM elseif idx % 3 == 2 then C_SHELF_FRESH else C_CHILLER_BLUE
		makeLocalBox(
			specs,
			folderPath,
			prefix .. "_MarketAisle_" .. idx,
			cx,
			baseY,
			cz,
			rotDeg,
			-shelfHalfX,
			shelfHalfX,
			0.24,
			2.75,
			az - 1.15,
			az + 1.15,
			C_SHELF_FRAME,
			"SmoothPlastic"
		)
		makeLocalBox(
			specs,
			folderPath,
			prefix .. "_MarketGoods_" .. idx,
			cx,
			baseY,
			cz,
			rotDeg,
			-(shelfHalfX - 0.25),
			shelfHalfX - 0.25,
			0.75,
			2.45,
			az - 1.32,
			az + 1.32,
			shelfCol,
			"SmoothPlastic"
		)
	end

	-- Checkout counters near front & back entry zones
	for _, sgn in ipairs({ -1, 1 }) do
		local cxLocal = sgn * math.max(3.5, halfPodX - 4.2)
		makeLocalBox(
			specs,
			folderPath,
			prefix .. "_Checkout_" .. (if sgn > 0 then "F" else "B"),
			cx,
			baseY,
			cz,
			rotDeg,
			cxLocal - 0.9,
			cxLocal + 0.9,
			0.24,
			1.45,
			-7.5,
			-4.2,
			C_CHECKOUT_RED,
			"SmoothPlastic"
		)
	end
end

local function addOfficeFloorInterior(
	specs: { PartSpec },
	folderPath: string,
	prefix: string,
	floorIdx: number,
	cx: number,
	baseY: number,
	cz: number,
	rotDeg: number,
	halfPodX: number,
	halfPodZ: number,
	floorY: number
)
	-- Office partition spine
	makeLocalBox(
		specs,
		folderPath,
		prefix .. "_OfficeCore_F" .. floorIdx,
		cx,
		baseY,
		cz,
		rotDeg,
		-1.6,
		1.6,
		floorY,
		floorY + 3.4,
		-(halfPodZ * 0.35),
		halfPodZ * 0.35,
		C_PARTITION,
		"SmoothPlastic"
	)

	-- Office desk & monitor rows visible near perimeter glass
	local deskZs = { -halfPodZ * 0.58, 0, halfPodZ * 0.58 }
	for zi, dz in ipairs(deskZs) do
		for _, sx in ipairs({ -1, 1 }) do
			local dx = sx * math.max(4.5, halfPodX - 4.6)
			makeLocalBox(
				specs,
				folderPath,
				string.format("%s_Desk_F%d_%d_%s", prefix, floorIdx, zi, if sx > 0 then "E" else "W"),
				cx,
				baseY,
				cz,
				rotDeg,
				dx - 1.2,
				dx + 1.2,
				floorY,
				floorY + 1.05,
				dz - 2.4,
				dz + 2.4,
				C_DESK_WOOD,
				"SmoothPlastic"
			)
			makeLocalBox(
				specs,
				folderPath,
				string.format("%s_Mon_F%d_%d_%s", prefix, floorIdx, zi, if sx > 0 then "E" else "W"),
				cx,
				baseY,
				cz,
				rotDeg,
				dx - 0.25,
				dx + 0.25,
				floorY + 1.05,
				floorY + 1.85,
				dz - 1.4,
				dz + 1.4,
				C_MONITOR_DARK,
				"SmoothPlastic"
			)
			makeLocalBox(
				specs,
				folderPath,
				string.format("%s_Chair_F%d_%d_%s", prefix, floorIdx, zi, if sx > 0 then "E" else "W"),
				cx,
				baseY,
				cz,
				rotDeg,
				dx + sx * 1.4 - 0.5,
				dx + sx * 1.4 + 0.5,
				floorY,
				floorY + 1.35,
				dz - 0.6,
				dz + 0.6,
				C_CHAIR_BLUE,
				"SmoothPlastic"
			)
		end
	end

	-- Warm interior ceiling light strip visible from street
	makeLocalBox(
		specs,
		folderPath,
		prefix .. "_CeilingGlow_F" .. floorIdx,
		cx,
		baseY,
		cz,
		rotDeg,
		-(halfPodX - 2.2),
		halfPodX - 2.2,
		floorY + 3.9,
		floorY + 4.15,
		-(halfPodZ - 2.2),
		halfPodZ - 2.2,
		C_CEILING_LIGHT,
		"SmoothPlastic",
		false
	)
end

local function addUpperTowerShaft(
	specs: { PartSpec },
	folderPath: string,
	prefix: string,
	cx: number,
	baseY: number,
	cz: number,
	rotDeg: number,
	shaftOffsetZ: number,
	shaftHalfX: number,
	shaftHalfZ: number,
	podiumTopY: number,
	towerFloors: number,
	style: string
)
	local floorH = 3.8
	local shaftTopY = podiumTopY + towerFloors * floorH
	local bodyCol = if style == "TaupeGrid" then C_TAUPE_BEIGE else C_PANEL_WHITE
	local gableCol = if style == "TaupeGrid" then C_TAUPE_BEIGE else C_PANEL_LIGHT
	local coreCol = if style == "TaupeGrid" then C_BROWN_ACCENT else C_WINDOW_DARK

	local z0 = shaftOffsetZ - shaftHalfZ
	local z1 = shaftOffsetZ + shaftHalfZ

	-- Glazed window core
	makeLocalBox(
		specs,
		folderPath,
		prefix .. "_WindowCore",
		cx,
		baseY,
		cz,
		rotDeg,
		-(shaftHalfX - 0.65),
		shaftHalfX - 0.65,
		podiumTopY,
		shaftTopY,
		z0 + 0.9,
		z1 - 0.9,
		coreCol,
		"Glass"
	)

	-- Gable end walls with subtle vertical joint
	for _, endSign in ipairs({ -1, 1 }) do
		local gz = shaftOffsetZ + endSign * (shaftHalfZ - 0.6)
		local gTag = if endSign < 0 then "GableN" else "GableS"
		makeLocalBox(
			specs,
			folderPath,
			prefix .. "_" .. gTag,
			cx,
			baseY,
			cz,
			rotDeg,
			-shaftHalfX,
			shaftHalfX,
			podiumTopY,
			shaftTopY,
			gz - 0.6,
			gz + 0.6,
			gableCol,
			"Concrete"
		)
		local seamZ = gz + endSign * 0.66
		makeLocalBox(
			specs,
			folderPath,
			prefix .. "_" .. gTag .. "_Seam",
			cx,
			baseY,
			cz,
			rotDeg,
			-0.25,
			0.25,
			podiumTopY + 0.5,
			shaftTopY - 0.5,
			seamZ - 0.08,
			seamZ + 0.08,
			C_PANEL_MID,
			"Concrete",
			false
		)
	end

	-- Horizontal spandrel / balcony bands per floor
	for fl = 1, towerFloors do
		local ly = podiumTopY + (fl - 1) * floorH + 0.65
		makeLocalBox(
			specs,
			folderPath,
			prefix .. "_Band_" .. fl,
			cx,
			baseY,
			cz,
			rotDeg,
			-(shaftHalfX + 0.32),
			shaftHalfX + 0.32,
			ly - 0.56,
			ly + 0.56,
			z0 + 0.9,
			z1 - 0.9,
			bodyCol,
			"Concrete"
		)
	end

	-- Vertical structural piers / loggia ribs on both long facades
	local pierCount = math.max(5, math.floor((shaftHalfZ * 2) / 9) + 1)
	for pi = 0, pierCount - 1 do
		local t = pi / math.max(1, pierCount - 1)
		local pz = (z0 + 1.0) + t * ((z1 - 1.0) - (z0 + 1.0))
		local isWide = (pi == 2 or pi == pierCount - 3)
		local halfW = if isWide then 0.95 else 0.62
		makeLocalBox(
			specs,
			folderPath,
			prefix .. "_Pier_" .. pi,
			cx,
			baseY,
			cz,
			rotDeg,
			-(shaftHalfX + 0.38),
			shaftHalfX + 0.38,
			podiumTopY,
			shaftTopY,
			pz - halfW,
			pz + halfW,
			gableCol,
			"Concrete"
		)
	end

	-- Roof parapet deck + cap + stepped penthouses
	local roofTopY = shaftTopY + 1.2
	makeLocalBox(
		specs,
		folderPath,
		prefix .. "_RoofDeck",
		cx,
		baseY,
		cz,
		rotDeg,
		-(shaftHalfX + 0.25),
		shaftHalfX + 0.25,
		shaftTopY,
		roofTopY,
		z0 - 0.2,
		z1 + 0.2,
		bodyCol,
		"Concrete"
	)
	makeLocalBox(
		specs,
		folderPath,
		prefix .. "_RoofCap",
		cx,
		baseY,
		cz,
		rotDeg,
		-(shaftHalfX - 0.8),
		shaftHalfX - 0.8,
		roofTopY - 0.08,
		roofTopY + 0.14,
		z0 + 0.8,
		z1 - 0.8,
		C_ROOF_SLAB,
		"Concrete"
	)

	local pentCount = if shaftHalfZ >= 26 then 3 else 2
	local usableL = shaftHalfZ * 1.35
	local step = usableL / pentCount
	for i = 1, pentCount do
		local pz = shaftOffsetZ - usableL * 0.5 + (i - 0.5) * step
		local pw = math.min(4.8, shaftHalfX * 0.5)
		local pl = math.min(6.4, step * 0.5)
		local ph = 2.6 + ((i % 2 == 0) and 1.1 or 0.0)
		makeLocalBox(
			specs,
			folderPath,
			prefix .. "_Penthouse_" .. i,
			cx,
			baseY,
			cz,
			rotDeg,
			-pw,
			pw,
			roofTopY,
			roofTopY + ph,
			pz - pl * 0.5,
			pz + pl * 0.5,
			if style == "TaupeGrid" then C_TAUPE_BEIGE else C_PENTHOUSE,
			"Concrete"
		)
		makeLocalBox(
			specs,
			folderPath,
			prefix .. "_PenthouseCap_" .. i,
			cx,
			baseY,
			cz,
			rotDeg,
			-(pw + 0.2),
			pw + 0.2,
			roofTopY + ph,
			roofTopY + ph + 0.32,
			pz - pl * 0.5 - 0.2,
			pz + pl * 0.5 + 0.2,
			C_ROOF_SLAB,
			"Concrete"
		)
	end
end

local function buildMixedUseTower(specs: { PartSpec }, cfg: BlockSpec)
	local folderPath = string.format("Districts/%s/%s", cfg.district, cfg.name)
	local cx, cz, rot = cfg.cx, cfg.cz, cfg.rotDeg
	local baseY = cfg.baseY or 2.90

	local halfPlotX = cfg.plotSizeX * 0.5
	local halfPlotZ = cfg.plotSizeZ * 0.5
	local halfPodX = halfPlotX - 1.50
	local halfPodZ = halfPlotZ - 0.65

	-- 1. Full-footprint stone/slate plinth covering 100% of plot ground (zero green left)
	makeLocalBox(
		specs,
		folderPath,
		cfg.name .. "_GroundPlinth",
		cx,
		baseY,
		cz,
		rot,
		-halfPlotX,
		halfPlotX,
		0.0,
		0.16,
		-halfPlotZ,
		halfPlotZ,
		C_PLINTH_STONE,
		"Concrete"
	)

	-- 2. Brick, limestone & glazed lower podium (2 or 3 floors, 4.8 studs per floor)
	--    Inspired by classic urban brick-and-limestone podiums with punched commercial glazing
	local podFloorH = 4.8
	local podiumTopY = 0.16 + cfg.podiumFloors * podFloorH
	local brickMain = if cfg.style == "TaupeGrid" then C_PODIUM_BRICK_TAN else C_PODIUM_BRICK_WARM
	local brickBase = if cfg.style == "TaupeGrid" then C_PODIUM_BRICK_WARM else C_PODIUM_BRICK_DEEP

	-- Ground-level limestone water-table curb around podium base
	for _, xSign in ipairs({ -1, 1 }) do
		local wx = xSign * halfPodX
		local fTag = if xSign > 0 then "Front" else "Back"
		makeLocalBox(
			specs,
			folderPath,
			cfg.name .. "_BaseCurb_" .. fTag .. "_L",
			cx,
			baseY,
			cz,
			rot,
			wx - 0.32,
			wx + 0.32,
			0.16,
			0.74,
			-halfPodZ,
			-math.min(4.2, halfPodZ * 0.22),
			C_PODIUM_BASE_STONE,
			"Limestone"
		)
		makeLocalBox(
			specs,
			folderPath,
			cfg.name .. "_BaseCurb_" .. fTag .. "_R",
			cx,
			baseY,
			cz,
			rot,
			wx - 0.32,
			wx + 0.32,
			0.16,
			0.74,
			math.min(4.2, halfPodZ * 0.22),
			halfPodZ,
			C_PODIUM_BASE_STONE,
			"Limestone"
		)
	end
	for _, zSign in ipairs({ -1, 1 }) do
		local wz = zSign * halfPodZ
		local sTag = if zSign < 0 then "SideN" else "SideS"
		makeLocalBox(
			specs,
			folderPath,
			cfg.name .. "_BaseCurb_" .. sTag,
			cx,
			baseY,
			cz,
			rot,
			-halfPodX,
			halfPodX,
			0.16,
			0.74,
			wz - 0.32,
			wz + 0.32,
			C_PODIUM_BASE_STONE,
			"Limestone"
		)
	end

	-- Recessed commercial glass curtain walls (transparent to show Floor 1 supermarket & Floors 2-3 offices)
	local doorHalfW = math.min(4.2, halfPodZ * 0.22)
	for _, xSign in ipairs({ -1, 1 }) do
		local wx = xSign * halfPodX
		local fTag = if xSign > 0 then "FrontGlass" else "BackGlass"
		makeLocalBox(
			specs,
			folderPath,
			cfg.name .. "_" .. fTag .. "_L",
			cx,
			baseY,
			cz,
			rot,
			wx - 0.12,
			wx + 0.12,
			0.74,
			podiumTopY,
			-halfPodZ,
			-doorHalfW,
			C_GLASS_CURTAIN,
			"Glass",
			true,
			0.56
		)
		makeLocalBox(
			specs,
			folderPath,
			cfg.name .. "_" .. fTag .. "_R",
			cx,
			baseY,
			cz,
			rot,
			wx - 0.12,
			wx + 0.12,
			0.74,
			podiumTopY,
			doorHalfW,
			halfPodZ,
			C_GLASS_CURTAIN,
			"Glass",
			true,
			0.56
		)
		-- Upper glass above entrance portal
		makeLocalBox(
			specs,
			folderPath,
			cfg.name .. "_" .. fTag .. "_Top",
			cx,
			baseY,
			cz,
			rot,
			wx - 0.12,
			wx + 0.12,
			4.70,
			podiumTopY,
			-doorHalfW,
			doorHalfW,
			C_GLASS_CURTAIN,
			"Glass",
			true,
			0.56
		)
	end
	for _, zSign in ipairs({ -1, 1 }) do
		local wz = zSign * halfPodZ
		local sTag = if zSign < 0 then "SideGlassN" else "SideGlassS"
		makeLocalBox(
			specs,
			folderPath,
			cfg.name .. "_" .. sTag,
			cx,
			baseY,
			cz,
			rot,
			-halfPodX,
			halfPodX,
			0.74,
			podiumTopY,
			wz - 0.12,
			wz + 0.12,
			C_GLASS_CURTAIN,
			"Glass",
			true,
			0.56
		)
	end

	-- Podium floor slabs, brick spandrels, limestone stringcourses & top cornice cap
	for fl = 1, cfg.podiumFloors do
		local sy = 0.16 + fl * podFloorH
		-- Interior structural slab
		makeLocalBox(
			specs,
			folderPath,
			cfg.name .. "_PodiumSlab_" .. fl,
			cx,
			baseY,
			cz,
			rot,
			-(halfPodX + 0.10),
			halfPodX + 0.10,
			sy - 0.35,
			sy + 0.20,
			-(halfPodZ + 0.10),
			halfPodZ + 0.10,
			C_CURB_SLATE,
			"Concrete"
		)

		-- Exterior brick spandrel band around each floor boundary
		local spandrelCol = if fl == 1 then brickBase else brickMain
		makeLocalBox(
			specs,
			folderPath,
			cfg.name .. "_BrickSpandrel_F" .. fl,
			cx,
			baseY,
			cz,
			rot,
			-(halfPodX + 0.34),
			halfPodX + 0.34,
			sy - 0.55,
			sy + 0.42,
			-(halfPodZ + 0.34),
			halfPodZ + 0.34,
			spandrelCol,
			"Brick"
		)

		-- Limestone stringcourse between Floor 1 retail and Floor 2 offices, plus projecting cornice at podium top
		if fl == 1 then
			makeLocalBox(
				specs,
				folderPath,
				cfg.name .. "_LimestoneBelt_F1",
				cx,
				baseY,
				cz,
				rot,
				-(halfPodX + 0.50),
				halfPodX + 0.50,
				sy - 0.08,
				sy + 0.30,
				-(halfPodZ + 0.50),
				halfPodZ + 0.50,
				C_PODIUM_LIMESTONE,
				"Limestone"
			)
		elseif fl == cfg.podiumFloors then
			makeLocalBox(
				specs,
				folderPath,
				cfg.name .. "_PodiumCornice",
				cx,
				baseY,
				cz,
				rot,
				-(halfPodX + 0.65),
				halfPodX + 0.65,
				sy - 0.05,
				sy + 0.48,
				-(halfPodZ + 0.65),
				halfPodZ + 0.65,
				C_PODIUM_LIMESTONE,
				"Limestone"
			)
		else
			-- Window sill limestone trim on intermediate office floor
			makeLocalBox(
				specs,
				folderPath,
				cfg.name .. "_SillTrim_F" .. fl,
				cx,
				baseY,
				cz,
				rot,
				-(halfPodX + 0.44),
				halfPodX + 0.44,
				sy + 0.32,
				sy + 0.54,
				-(halfPodZ + 0.44),
				halfPodZ + 0.44,
				C_PODIUM_LIMESTONE,
				"Limestone"
			)
		end

		-- Dark charcoal horizontal window transom bar inside each floor's glazing
		local ty = 0.16 + (fl - 1) * podFloorH + 3.25
		for _, xSign in ipairs({ -1, 1 }) do
			local wx = xSign * halfPodX
			local fTag = if xSign > 0 then "F" else "B"
			makeLocalBox(
				specs,
				folderPath,
				string.format("%s_Transom_%s_%dL", cfg.name, fTag, fl),
				cx,
				baseY,
				cz,
				rot,
				wx - 0.18,
				wx + 0.18,
				ty - 0.10,
				ty + 0.10,
				-halfPodZ,
				-doorHalfW,
				C_MULLION_DARK,
				"Metal"
			)
			makeLocalBox(
				specs,
				folderPath,
				string.format("%s_Transom_%s_%dR", cfg.name, fTag, fl),
				cx,
				baseY,
				cz,
				rot,
				wx - 0.18,
				wx + 0.18,
				ty - 0.10,
				ty + 0.10,
				doorHalfW,
				halfPodZ,
				C_MULLION_DARK,
				"Metal"
			)
		end
	end

	-- Corner brick masonry pilasters with limestone base & capital blocks
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local pTag = (if sx > 0 then "E" else "W") .. (if sz > 0 then "S" else "N")
			makeLocalBox(
				specs,
				folderPath,
				cfg.name .. "_BrickCorner_" .. pTag,
				cx,
				baseY,
				cz,
				rot,
				sx * halfPodX - 0.95,
				sx * halfPodX + 0.95,
				0.74,
				podiumTopY,
				sz * halfPodZ - 0.95,
				sz * halfPodZ + 0.95,
				brickMain,
				"Brick"
			)
			makeLocalBox(
				specs,
				folderPath,
				cfg.name .. "_CornerBase_" .. pTag,
				cx,
				baseY,
				cz,
				rot,
				sx * halfPodX - 1.05,
				sx * halfPodX + 1.05,
				0.16,
				0.74,
				sz * halfPodZ - 1.05,
				sz * halfPodZ + 1.05,
				C_PODIUM_BASE_STONE,
				"Limestone"
			)
		end
	end

	-- Rhythmic brick pilasters & dark charcoal mullions along Front (+X) and Back (-X) facades
	local bayCountZ = math.max(2, math.floor((halfPodZ - doorHalfW - 1.5) / 8.5))
	local spanZ = (halfPodZ - 1.0) - (doorHalfW + 0.8)
	local stepZ = spanZ / bayCountZ
	for _, xSign in ipairs({ -1, 1 }) do
		local wx = xSign * halfPodX
		local fTag = if xSign > 0 then "F" else "B"
		for _, zSign in ipairs({ -1, 1 }) do
			for b = 1, bayCountZ - 1 do
				local pz = zSign * (doorHalfW + 0.8 + b * stepZ)
				makeLocalBox(
					specs,
					folderPath,
					string.format("%s_BrickPier_%s_%s_%d", cfg.name, fTag, if zSign < 0 then "N" else "S", b),
					cx,
					baseY,
					cz,
					rot,
					wx - 0.36,
					wx + 0.36,
					0.74,
					podiumTopY,
					pz - 0.85,
					pz + 0.85,
					brickMain,
					"Brick"
				)
			end
			-- Intermediate charcoal vertical mullions in middle of each glazed bay
			for b = 0, bayCountZ - 1 do
				local mz = zSign * (doorHalfW + 0.8 + (b + 0.5) * stepZ)
				makeLocalBox(
					specs,
					folderPath,
					string.format("%s_Mullion_%s_%s_%d", cfg.name, fTag, if zSign < 0 then "N" else "S", b),
					cx,
					baseY,
					cz,
					rot,
					wx - 0.18,
					wx + 0.18,
					0.74,
					podiumTopY,
					mz - 0.16,
					mz + 0.16,
					C_MULLION_DARK,
					"Metal"
				)
			end
		end
	end

	-- Rhythmic brick pilasters along Side (-Z / +Z) facades
	local bayCountX = math.max(2, math.floor((halfPodX - 2.0) / 9.0))
	local spanX = (halfPodX - 1.0) * 2
	local stepX = spanX / bayCountX
	for _, zSign in ipairs({ -1, 1 }) do
		local wz = zSign * halfPodZ
		local sTag = if zSign < 0 then "N" else "S"
		for b = 1, bayCountX - 1 do
			local px = -(halfPodX - 1.0) + b * stepX
			makeLocalBox(
				specs,
				folderPath,
				string.format("%s_SideBrickPier_%s_%d", cfg.name, sTag, b),
				cx,
				baseY,
				cz,
				rot,
				px - 0.85,
				px + 0.85,
				0.74,
				podiumTopY,
				wz - 0.36,
				wz + 0.36,
				brickMain,
				"Brick"
			)
		end
	end

	-- 3. Two opposite entrance portals (1 Front, 1 Back)
	addEntrancePortal(specs, folderPath, cfg.name, cx, baseY, cz, rot, 1, halfPodX, doorHalfW)
	addEntrancePortal(specs, folderPath, cfg.name, cx, baseY, cz, rot, -1, halfPodX, doorHalfW)

	-- 4. Visible interior: Floor 1 Supermarket + Floors 2..podiumFloors Offices
	addSupermarketInterior(specs, folderPath, cfg.name, cx, baseY, cz, rot, halfPodX, halfPodZ)
	for fl = 2, cfg.podiumFloors do
		local floorY = 0.16 + (fl - 1) * podFloorH + 0.20
		addOfficeFloorInterior(specs, folderPath, cfg.name, fl, cx, baseY, cz, rot, halfPodX, halfPodZ, floorY)
	end

	-- 5. Upper tower shaft(s) rising cleanly from podium roof
	local shaftHalfX = math.min(13.0, halfPodX * 0.58)
	if cfg.twinShafts then
		local subHalfZ = halfPodZ * 0.38
		addUpperTowerShaft(
			specs,
			folderPath,
			cfg.name .. "_N",
			cx,
			baseY,
			cz,
			rot,
			-halfPodZ * 0.48,
			shaftHalfX,
			subHalfZ,
			podiumTopY + 0.20,
			cfg.towerFloors,
			cfg.style
		)
		addUpperTowerShaft(
			specs,
			folderPath,
			cfg.name .. "_S",
			cx,
			baseY,
			cz,
			rot,
			halfPodZ * 0.48,
			shaftHalfX,
			subHalfZ,
			podiumTopY + 0.20,
			math.max(9, cfg.towerFloors - 2),
			"TaupeGrid"
		)
	else
		local shaftHalfZ = math.min(34.0, halfPodZ * 0.78)
		addUpperTowerShaft(
			specs,
			folderPath,
			cfg.name,
			cx,
			baseY,
			cz,
			rot,
			0,
			shaftHalfX,
			shaftHalfZ,
			podiumTopY + 0.20,
			cfg.towerFloors,
			cfg.style
		)
	end
end

function MetroHousingBuilder.getBuildingSpecs(): { BlockSpec }
	return {
		-- =======================================================================
		-- KHU_METROPOLITAN_MORONG_NAM (4 full quadrants, rotDeg = 0, E/W facing)
		-- =======================================================================
		{
			district = "Khu_Metropolitan_MoRong_Nam",
			name = "Nam_SE_Tower",
			style = "PanelWhite",
			cx = 596.0,
			cz = 168.55,
			rotDeg = 0,
			plotSizeX = 82.0,
			plotSizeZ = 88.5,
			podiumFloors = 3,
			towerFloors = 14,
		},
		{
			district = "Khu_Metropolitan_MoRong_Nam",
			name = "Nam_SW_Tower",
			style = "TaupeGrid",
			cx = 501.0,
			cz = 168.55,
			rotDeg = 0,
			plotSizeX = 82.0,
			plotSizeZ = 88.5,
			podiumFloors = 3,
			towerFloors = 13,
		},
		{
			district = "Khu_Metropolitan_MoRong_Nam",
			name = "Nam_NW_Tower",
			style = "PanelWhite",
			cx = 501.0,
			cz = 67.05,
			rotDeg = 0,
			plotSizeX = 82.0,
			plotSizeZ = 88.5,
			podiumFloors = 2,
			towerFloors = 11,
		},
		{
			district = "Khu_Metropolitan_MoRong_Nam",
			name = "Nam_NE_Tower",
			style = "PanelWhite",
			cx = 596.0,
			cz = 67.05,
			rotDeg = 0,
			plotSizeX = 82.0,
			plotSizeZ = 88.5,
			podiumFloors = 2,
			towerFloors = 9,
		},

		-- =======================================================================
		-- KHU_METROPOLITAN_MORONG_GIUA (8 full sub-plots, strictly orthogonal 0/90)
		-- =======================================================================
		{
			district = "Khu_Metropolitan_MoRong_Giua",
			name = "Giua_EastMid_Tower",
			style = "PanelWhite",
			cx = 617.5,
			cz = -150.7,
			rotDeg = 0,
			plotSizeX = 39.0,
			plotSizeZ = 145.0,
			podiumFloors = 3,
			towerFloors = 13,
			twinShafts = true,
		},
		{
			district = "Khu_Metropolitan_MoRong_Giua",
			name = "Giua_EastSouth_Tower",
			style = "PanelWhite",
			cx = 617.5,
			cz = -54.2,
			rotDeg = 0,
			plotSizeX = 39.0,
			plotSizeZ = 42.0,
			podiumFloors = 2,
			towerFloors = 8,
		},
		{
			district = "Khu_Metropolitan_MoRong_Giua",
			name = "Giua_CenterS_Tower",
			style = "PanelWhite",
			cx = 548.5,
			cz = -54.2,
			rotDeg = 90,
			plotSizeX = 42.0,
			plotSizeZ = 73.0,
			podiumFloors = 2,
			towerFloors = 9,
		},
		{
			district = "Khu_Metropolitan_MoRong_Giua",
			name = "Giua_CenterM_Tower",
			style = "PanelWhite",
			cx = 548.5,
			cz = -128.2,
			rotDeg = 0,
			plotSizeX = 73.0,
			plotSizeZ = 80.0,
			podiumFloors = 3,
			towerFloors = 12,
		},
		{
			district = "Khu_Metropolitan_MoRong_Giua",
			name = "Giua_CenterN_Tower",
			style = "TaupeGrid",
			cx = 548.5,
			cz = -202.2,
			rotDeg = 90,
			plotSizeX = 42.0,
			plotSizeZ = 73.0,
			podiumFloors = 3,
			towerFloors = 11,
		},
		{
			district = "Khu_Metropolitan_MoRong_Giua",
			name = "Giua_WestN_Tower",
			style = "PanelWhite",
			cx = 479.5,
			cz = -192.7,
			rotDeg = 0,
			plotSizeX = 39.0,
			plotSizeZ = 61.0,
			podiumFloors = 2,
			towerFloors = 11,
		},
		{
			district = "Khu_Metropolitan_MoRong_Giua",
			name = "Giua_WestMid_Tower",
			style = "TaupeGrid",
			cx = 479.5,
			cz = -128.2,
			rotDeg = 0,
			plotSizeX = 39.0,
			plotSizeZ = 62.0,
			podiumFloors = 3,
			towerFloors = 13,
		},
		{
			district = "Khu_Metropolitan_MoRong_Giua",
			name = "Giua_WestS_Tower",
			style = "PanelWhite",
			cx = 479.5,
			cz = -63.7,
			rotDeg = 0,
			plotSizeX = 39.0,
			plotSizeZ = 61.0,
			podiumFloors = 2,
			towerFloors = 9,
		},

		-- =======================================================================
		-- KHU_METROPOLITAN_MORONG_BAC (4 full quadrants, rotDeg = 0, E/W facing)
		-- =======================================================================
		{
			district = "Khu_Metropolitan_MoRong_Bac",
			name = "Bac_SE_Tower",
			style = "PanelWhite",
			cx = 596.0,
			cz = -315.3,
			rotDeg = 0,
			plotSizeX = 82.0,
			plotSizeZ = 67.6,
			podiumFloors = 3,
			towerFloors = 14,
		},
		{
			district = "Khu_Metropolitan_MoRong_Bac",
			name = "Bac_NE_Tower",
			style = "TaupeGrid",
			cx = 596.0,
			cz = -395.9,
			rotDeg = 0,
			plotSizeX = 82.0,
			plotSizeZ = 67.6,
			podiumFloors = 3,
			towerFloors = 16,
		},
		{
			district = "Khu_Metropolitan_MoRong_Bac",
			name = "Bac_SW_Tower",
			style = "PanelWhite",
			cx = 501.0,
			cz = -315.3,
			rotDeg = 0,
			plotSizeX = 82.0,
			plotSizeZ = 67.6,
			podiumFloors = 2,
			towerFloors = 12,
		},
		{
			district = "Khu_Metropolitan_MoRong_Bac",
			name = "Bac_NW_Tower",
			style = "TaupeGrid",
			cx = 501.0,
			cz = -395.9,
			rotDeg = 0,
			plotSizeX = 82.0,
			plotSizeZ = 67.6,
			podiumFloors = 3,
			towerFloors = 13,
		},
	}
end

function MetroHousingBuilder.buildAll()
	local specs: { PartSpec } = {}
	local blocks = MetroHousingBuilder.getBuildingSpecs()
	for _, b in ipairs(blocks) do
		buildMixedUseTower(specs, b)
	end
	return {
		specs = specs,
		blockCount = #blocks,
	}
end

return MetroHousingBuilder
