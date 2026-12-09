--!strict
-- Pure geometric builder & verifier for the unified 4-story Bus Station & Administration Hub
-- (`Workspace.Map.Districts.MetropolisBusStation.Administration`).
--
-- Harmonizes the old single-story WaveRoof concourse terminal and the 4-story Driver
-- Administration building into ONE cohesive architectural structure:
--   * Removes ALL front (South, Z >= 348.2) undulating wave overhang (WavePortico / ForkedPorticoColumn)
--     leaving a clean, flat, full-width modernist glass-and-concrete boulevard facade.
--   * Preserves and integrates the iconic undulating wave roof + space-frame truss + V-shaped forked
--     columns exclusively along the REAR (North, Z = 312.6..322.6) boarding bays, anchored cleanly onto
--     a curbed RearBoardingWalk with 3 open Floor-1 Boarding Portals.
--   * Replaces opaque rear/east slabs with matching panoramic glazed curtain bays on ALL 4 floors and
--     connects Floor 1 East directly onto SW_Concourse_EastLink toward LotusPavilion474.
--   * Extends passenger/driver bus-waiting lounges (anchored Roblox Seats facing North & South glass),
--     worktables, ceiling lighting, stair guardrails, and active station kiosks (including completed
--     Floor 4 `Terminal3` / `Appeal`) uniformly across ALL 4 floors.

local BusStationHubBuilder = {}

export type SurfaceGuiSpec = {
	face: "Front" | "Back" | "Left" | "Right" | "Top" | "Bottom",
	text: string,
	bgColor: { number }?,
	textColor: { number }?,
	canvasSize: { number }?,
}

export type PromptSpec = {
	name: string,
	objectText: string,
	actionText: string,
	maxDistance: number,
	holdDuration: number,
}

export type LightSpec = {
	face: "Bottom" | "Top" | "Front" | "Back" | "Left" | "Right",
	brightness: number,
	range: number,
	color: { number },
	pointBrightness: number?,
	pointRange: number?,
}

export type DoorWingPartSpec = {
	name: string,
	cframe: { number },
	size: { number },
	color: { number },
	material: string,
	canCollide: boolean,
	transparency: number?,
	partShape: "Block" | "Cylinder"?,
}

export type DoorWingSpec = {
	name: "LeftWing" | "RightWing",
	side: "Left" | "Right",
	hingeCFrame: { number },
	openAngleDeg: number,
	openCFrame: { number },
	slideOffset: { number },
	parts: { DoorWingPartSpec },
}

export type DoorAssemblySpec = {
	name: string,
	portalSide: "South" | "North" | "East",
	floorIndex: number,
	frameParts: { HubPartSpec },
	wings: { DoorWingSpec },
	swingAABB: {
		minX: number,
		maxX: number,
		minY: number,
		maxY: number,
		minZ: number,
		maxZ: number,
	},
}

export type HubPartSpec = {
	model: "Administration" | "DriverServicesInterior" | "RearWaveCanopy",
	name: string,
	instanceClass: "Part" | "Seat" | "WedgePart",
	partShape: "Block" | "Cylinder"?,
	cframe: { number }, -- 12-number CFrame matrix components: { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }
	size: { number },
	color: { number }, -- RGB 0..255
	material: string,
	canCollide: boolean,
	transparency: number?,
	surfaceGui: SurfaceGuiSpec?,
	prompt: PromptSpec?,
	surfaceLight: LightSpec?,
	role: string, -- "Structure" | "Glass" | "FrontCanopy" | "RearWave" | "RearColumn" | "Seat" | "Furniture" | "Signage" | "Walkway"
	floorIndex: number?, -- 1..4 for floor-specific audit
	aabb: {
		minX: number,
		maxX: number,
		minY: number,
		maxY: number,
		minZ: number,
		maxZ: number,
	},
}

-- Palette harmonizing MetropolisBusStation Administration & LotusPavilion finishes
local C_CONCRETE = { 224, 227, 222 }
local C_SPANDREL = { 216, 220, 216 }
local C_SLATE_STEEL = { 62, 76, 82 }
local C_MULLION = { 96, 108, 114 }
local C_GLASS_FRONT = { 94, 152, 162 }
local C_GLASS_STAIR = { 132, 178, 188 }
local C_ROOF_MONITOR = { 102, 154, 160 }
local C_NAVY_SIGN = { 18, 56, 99 }
local C_WAVE_ROOF = { 220, 222, 207 }
local C_WAVE_TRUSS = { 68, 82, 88 }
local C_PLANTED_STRIP = { 112, 148, 92 }
local C_FORKED_COL = { 212, 216, 210 }
local C_SIDEWALK = { 202, 205, 209 }
local C_RAMP_KHAKI = { 222, 214, 172 }
local C_WOOD_TEAK = { 166, 122, 84 }
local C_CUSHION_TEAL = { 56, 116, 124 }
local C_DESK_BODY = { 104, 122, 125 }
local C_DESK_INSET = { 43, 107, 112 }
local C_WORKTABLE_TOP = { 166, 166, 153 }
local C_KEYBOARD_DARK = { 31, 59, 79 }
local C_CABINET_METAL = { 110, 122, 125 }
local C_DIVIDER_IVORY = { 227, 230, 219 }
local C_WARM_LIGHT = { 255, 240, 209 }
local C_GREEN_LED = { 61, 214, 161 }

local X_MIN = 212.0
local X_MAX = 412.0
local Z_BACK = 322.5
local Z_FRONT = 348.5

local FLOOR_HEIGHTS = {
	{ floor = 1, yFloor = 3.60, yCeil = 23.55, deskX = 259.0 },
	{ floor = 2, yFloor = 24.25, yCeil = 36.55, deskX = 288.0 },
	{ floor = 3, yFloor = 37.25, yCeil = 49.55, deskX = 336.0 },
	{ floor = 4, yFloor = 50.25, yCeil = 62.30, deskX = 384.0 },
}

local function normalize(v: { number }): { number }
	local len = math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3])
	if len < 1e-6 then
		return { 0, 1, 0 }
	end
	return { v[1] / len, v[2] / len, v[3] / len }
end

local function cross(a: { number }, b: { number }): { number }
	return {
		a[2] * b[3] - a[3] * b[2],
		a[3] * b[1] - a[1] * b[3],
		a[1] * b[2] - a[2] * b[1],
	}
end

local function round4(n: number): number
	return math.floor(n * 10000 + 0.5) / 10000
end

local function makeBoxMatrix(pos: { number }, rightV: { number }, upV: { number }, backV: { number }): { number }
	return {
		round4(pos[1]),
		round4(pos[2]),
		round4(pos[3]),
		round4(rightV[1]),
		round4(upV[1]),
		round4(backV[1]),
		round4(rightV[2]),
		round4(upV[2]),
		round4(backV[2]),
		round4(rightV[3]),
		round4(upV[3]),
		round4(backV[3]),
	}
end

local function computeRotatedAABB(pos: { number }, size: { number }, m: { number })
	local hx, hy, hz = size[1] * 0.5, size[2] * 0.5, size[3] * 0.5
	local ex = math.abs(m[4]) * hx + math.abs(m[5]) * hy + math.abs(m[6]) * hz
	local ey = math.abs(m[7]) * hx + math.abs(m[8]) * hy + math.abs(m[9]) * hz
	local ez = math.abs(m[10]) * hx + math.abs(m[11]) * hy + math.abs(m[12]) * hz
	return {
		minX = pos[1] - ex,
		maxX = pos[1] + ex,
		minY = pos[2] - ey,
		maxY = pos[2] + ey,
		minZ = pos[3] - ez,
		maxZ = pos[3] + ez,
	}
end

local function addOriented(
	specs: { HubPartSpec },
	model: "Administration" | "DriverServicesInterior" | "RearWaveCanopy",
	name: string,
	pos: { number },
	size: { number },
	rightV: { number },
	upV: { number },
	backV: { number },
	color: { number },
	material: string,
	role: string,
	opts: {
		cls: "Part" | "Seat" | "WedgePart"?,
		canCollide: boolean?,
		transparency: number?,
		floorIndex: number?,
		surfaceGui: SurfaceGuiSpec?,
		prompt: PromptSpec?,
		surfaceLight: LightSpec?,
	}?
)
	local m = makeBoxMatrix(pos, normalize(rightV), normalize(upV), normalize(backV))
	table.insert(specs, {
		model = model,
		name = name,
		instanceClass = if opts and opts.cls then opts.cls else "Part",
		partShape = if opts and opts.cls and opts.cls ~= "Part" then nil else "Block",
		cframe = m,
		size = { round4(size[1]), round4(size[2]), round4(size[3]) },
		color = color,
		material = material,
		canCollide = if opts and opts.canCollide ~= nil then opts.canCollide else true,
		transparency = if opts then opts.transparency else nil,
		surfaceGui = if opts then opts.surfaceGui else nil,
		prompt = if opts then opts.prompt else nil,
		surfaceLight = if opts then opts.surfaceLight else nil,
		role = role,
		floorIndex = if opts then opts.floorIndex else nil,
		aabb = computeRotatedAABB(pos, size, m),
	})
end

local function addAxisBox(
	specs: { HubPartSpec },
	model: "Administration" | "DriverServicesInterior" | "RearWaveCanopy",
	name: string,
	x1: number,
	x2: number,
	y1: number,
	y2: number,
	z1: number,
	z2: number,
	color: { number },
	material: string,
	role: string,
	opts: {
		cls: "Part" | "Seat" | "WedgePart"?,
		canCollide: boolean?,
		transparency: number?,
		floorIndex: number?,
		surfaceGui: SurfaceGuiSpec?,
		prompt: PromptSpec?,
		surfaceLight: LightSpec?,
	}?
)
	local sx, sy, sz = x2 - x1, y2 - y1, z2 - z1
	assert(sx > 0.005 and sy > 0.005 and sz > 0.005, "Invalid box size for " .. name)
	addOriented(
		specs,
		model,
		name,
		{ (x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5 },
		{ sx, sy, sz },
		{ 1, 0, 0 },
		{ 0, 1, 0 },
		{ 0, 0, 1 },
		color,
		material,
		role,
		opts
	)
end

-- Canonical sine-wave canopy curve preserved from the iconic rear MetropolisBusStation roof
local function waveY(x: number): number
	return 20.00 + 1.65 * math.cos((x - 216.0) / 124.0 * 2.0 * math.pi)
end

local function waveRotZ(x: number): number
	local dy = -1.65 * (2.0 * math.pi / 124.0) * math.sin((x - 216.0) / 124.0 * 2.0 * math.pi)
	return math.atan(dy)
end

-- Adds a harmonized 3-seat passenger/driver bus-waiting bench (real anchored Seats facing North or South)
local function addWaitingBenchRow(
	specs: { HubPartSpec },
	floorIndex: number,
	prefix: string,
	cx: number,
	yFloor: number,
	cz: number,
	faceDir: "North" | "South",
	seatCount: number
)
	local seatSpacing = 3.10
	local totalW = seatCount * seatSpacing + 1.10
	local sign = if faceDir == "South" then 1 else -1 -- look vector along Z: +1 = South, -1 = North
	local backZ = cz - sign * 1.15
	local lookV = { 0, 0, sign }
	local backV = { -lookV[1], -lookV[2], -lookV[3] }
	local upV = { 0, 1, 0 }
	local rightV = cross(upV, backV)

	-- Continuous heavy steel mounting beam & pedestals + end armrests
	addAxisBox(
		specs,
		"Administration",
		prefix .. "_Beam",
		cx - totalW * 0.5,
		cx + totalW * 0.5,
		yFloor + 0.55,
		yFloor + 0.80,
		cz - 0.55,
		cz + 0.55,
		C_SLATE_STEEL,
		"Metal",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)
	for _, endSide in ipairs({ -1, 1 }) do
		local lx = cx + endSide * (totalW * 0.5 - 0.55)
		addAxisBox(
			specs,
			"Administration",
			prefix .. "_Leg",
			lx - 0.25,
			lx + 0.25,
			yFloor,
			yFloor + 0.55,
			cz - 0.70,
			cz + 0.70,
			C_SLATE_STEEL,
			"Metal",
			"Furniture",
			{
				floorIndex = floorIndex,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			prefix .. "_Arm",
			lx - 0.14,
			lx + 0.14,
			yFloor + 1.25,
			yFloor + 2.05,
			cz - 0.95,
			cz + 0.95,
			C_SLATE_STEEL,
			"Metal",
			"Furniture",
			{
				floorIndex = floorIndex,
			}
		)
	end

	-- Individual cushioned Roblox Seats + slanted wood-slat backrests facing the glass/bus view
	local tiltAngle = math.rad(10 * sign)
	local bUp = { 0, math.cos(tiltAngle), -math.sin(tiltAngle) }
	local bBack = { 0, math.sin(tiltAngle), math.cos(tiltAngle) }
	local startX = cx - (seatCount - 1) * seatSpacing * 0.5
	for i = 1, seatCount do
		local sx = startX + (i - 1) * seatSpacing
		addOriented(
			specs,
			"Administration",
			string.format("%s_Seat%d", prefix, i),
			{ sx, yFloor + 1.02, cz + sign * 0.10 },
			{ 2.70, 0.44, 2.05 },
			rightV,
			upV,
			backV,
			C_CUSHION_TEAL,
			"SmoothPlastic",
			"Seat",
			{ cls = "Seat", floorIndex = floorIndex }
		)
		addOriented(
			specs,
			"Administration",
			string.format("%s_Back%d", prefix, i),
			{ sx, yFloor + 1.92, backZ },
			{ 2.66, 1.55, 0.28 },
			{ 1, 0, 0 },
			bUp,
			bBack,
			C_WOOD_TEAK,
			"WoodPlanks",
			"Furniture",
			{ floorIndex = floorIndex }
		)
	end
end

-- Adds a standard office worktable with legs and outward-facing computer/work seat
local function addWorktableUnit(specs: { HubPartSpec }, floorIndex: number, cx: number, yFloor: number, cz: number)
	addAxisBox(
		specs,
		"Administration",
		"Worktable",
		cx - 5.0,
		cx + 5.0,
		yFloor + 2.425,
		yFloor + 2.875,
		cz - 2.0,
		cz + 2.0,
		C_WORKTABLE_TOP,
		"SmoothPlastic",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)
	addAxisBox(
		specs,
		"Administration",
		"TableLeg",
		cx - 4.2,
		cx - 3.8,
		yFloor,
		yFloor + 2.60,
		cz - 1.5,
		cz + 1.5,
		C_MULLION,
		"SmoothPlastic",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)
	addAxisBox(
		specs,
		"Administration",
		"TableLeg",
		cx + 3.8,
		cx + 4.2,
		yFloor,
		yFloor + 2.60,
		cz - 1.5,
		cz + 1.5,
		C_MULLION,
		"SmoothPlastic",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)
	addAxisBox(
		specs,
		"Administration",
		"SeatBase",
		cx - 0.5,
		cx + 0.5,
		yFloor,
		yFloor + 1.50,
		cz + 3.5,
		cz + 4.5,
		C_MULLION,
		"SmoothPlastic",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)
	addAxisBox(
		specs,
		"Administration",
		"OfficeSeat",
		cx - 1.25,
		cx + 1.25,
		yFloor + 1.35,
		yFloor + 1.85,
		cz + 2.75,
		cz + 5.25,
		C_CUSHION_TEAL,
		"SmoothPlastic",
		"Seat",
		{
			cls = "Seat",
			floorIndex = floorIndex,
		}
	)
end

-- Adds a steel filing cabinet with 3 drawer pulls
local function addFilingCabinet(specs: { HubPartSpec }, yFloor: number, cx: number, cz: number, floorIndex: number)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"FilingCabinet",
		cx - 2.0,
		cx + 2.0,
		yFloor,
		yFloor + 5.30,
		cz - 1.75,
		cz + 1.75,
		C_CABINET_METAL,
		"Metal",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)
	for _, dy in ipairs({ 1.05, 2.65, 4.25 }) do
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"DrawerPull",
			cx - 0.65,
			cx + 0.65,
			yFloor + dy - 0.085,
			yFloor + dy + 0.085,
			cz + 1.75,
			cz + 1.95,
			C_KEYBOARD_DARK,
			"SmoothPlastic",
			"Furniture",
			{
				floorIndex = floorIndex,
			}
		)
	end
end

-- Adds a service desk counter, suspended CounterSign (leaving North glazing panoramic), desk light, & optional kiosk
local function addServiceDesk(
	specs: { HubPartSpec },
	floorIndex: number,
	cx: number,
	yFloor: number,
	yCeil: number,
	signText: string,
	terminalName: string?,
	promptCfg: PromptSpec?
)
	local deskZ = 331.0
	addAxisBox(
		specs,
		"Administration",
		"Desk" .. tostring(floorIndex - 1),
		cx - 9.0,
		cx + 9.0,
		yFloor,
		yFloor + 3.30,
		deskZ - 1.5,
		deskZ + 1.5,
		C_DESK_BODY,
		"Concrete",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"Countertop",
		cx - 9.2,
		cx + 9.2,
		yFloor + 3.30,
		yFloor + 3.46,
		deskZ - 1.75,
		deskZ + 1.75,
		C_WOOD_TEAK,
		"Wood",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"CounterFrontInset",
		cx - 8.0,
		cx + 8.0,
		yFloor + 0.92,
		yFloor + 2.77,
		deskZ + 1.45,
		deskZ + 1.55,
		C_DESK_INSET,
		"SmoothPlastic",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"WorkstationKeyboard",
		cx - 3.55,
		cx - 1.05,
		yFloor + 3.46,
		yFloor + 3.58,
		deskZ + 0.35,
		deskZ + 1.25,
		C_KEYBOARD_DARK,
		"SmoothPlastic",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)

	-- Staff chair behind desk facing South (+Z)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"SeatPedestal",
		cx + 3.4,
		cx + 4.6,
		yFloor,
		yFloor + 1.50,
		326.2,
		327.4,
		C_CABINET_METAL,
		"Metal",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"SeatCushion",
		cx + 2.6,
		cx + 5.4,
		yFloor + 1.48,
		yFloor + 1.93,
		325.45,
		327.83,
		C_DESK_INSET,
		"Fabric",
		"Seat",
		{
			cls = "Seat",
			floorIndex = floorIndex,
		}
	)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"UpholsteredBack",
		cx + 2.6,
		cx + 5.4,
		yFloor + 1.65,
		yFloor + 4.15,
		327.85,
		328.15,
		C_DESK_INSET,
		"Fabric",
		"Furniture",
		{
			floorIndex = floorIndex,
		}
	)

	-- Terminal kiosk & optional ProximityPrompt
	if terminalName then
		addAxisBox(
			specs,
			"Administration",
			terminalName,
			cx - 1.4,
			cx + 1.4,
			yFloor + 3.35,
			yFloor + 5.25,
			deskZ - 0.35,
			deskZ + 0.35,
			C_NAVY_SIGN,
			"Metal",
			"Furniture",
			{
				floorIndex = floorIndex,
				prompt = promptCfg,
			}
		)
	end

	-- Ceiling-suspended CounterSign at Z = 327.2 (so the rear curtain glass stays completely open to light & bus views)
	local signYMid = math.min(yCeil - 2.60, yFloor + 8.40)
	addAxisBox(
		specs,
		"Administration",
		"CounterSign",
		cx - 17.0,
		cx + 17.0,
		signYMid - 1.5,
		signYMid + 1.5,
		326.95,
		327.45,
		C_NAVY_SIGN,
		"Concrete",
		"Signage",
		{
			floorIndex = floorIndex,
			surfaceGui = {
				face = "Back",
				text = signText,
				canvasSize = { 1000, 100 },
			},
		}
	)
	for _, hx in ipairs({ cx - 12.0, cx + 12.0 }) do
		addAxisBox(
			specs,
			"Administration",
			"CounterHanger",
			hx - 0.14,
			hx + 0.14,
			signYMid + 1.5,
			yCeil,
			327.06,
			327.34,
			C_SLATE_STEEL,
			"Metal",
			"Furniture",
			{
				floorIndex = floorIndex,
			}
		)
	end

	-- Primary Desk Light above the service counter
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"DeskLight",
		cx - 7.0,
		cx + 7.0,
		yCeil - 0.25,
		yCeil,
		332.3,
		333.7,
		C_WARM_LIGHT,
		"Neon",
		"Furniture",
		{
			floorIndex = floorIndex,
			canCollide = false,
			surfaceLight = {
				face = "Bottom",
				brightness = 1.4,
				range = 30.0,
				color = { 255, 255, 255 },
			},
		}
	)
end

-- Adds a glazed curtain wall section spanning [x1..x2, y1..y2] centered at wallZ with steel mullions spaced <= 6 studs
local function addCurtainWallRun(
	specs: { HubPartSpec },
	prefix: string,
	x1: number,
	x2: number,
	y1: number,
	y2: number,
	wallZ: number,
	floorIndex: number,
	glassColor: { number }?
)
	local col = glassColor or C_GLASS_FRONT
	addAxisBox(
		specs,
		"Administration",
		prefix .. "_Glass",
		x1,
		x2,
		y1,
		y2,
		wallZ - 0.20,
		wallZ + 0.20,
		col,
		"Glass",
		"Glass",
		{
			floorIndex = floorIndex,
			transparency = 0.42,
		}
	)
	-- Place vertical mullions every 6 studs aligned cleanly to the 6-stud module grid
	local startTick = math.ceil(x1 / 6.0) * 6.0
	local endTick = math.floor(x2 / 6.0) * 6.0
	local idx = 0
	for mx = startTick, endTick, 6.0 do
		idx += 1
		local isMajor = (mx - 250.0) % 12.0 == 0
		local halfW = if isMajor then 0.26 else 0.16
		local halfD = if isMajor then 0.34 else 0.24
		addAxisBox(
			specs,
			"Administration",
			string.format("%s_Fin%02d", prefix, idx),
			mx - halfW,
			mx + halfW,
			y1,
			y2,
			wallZ - halfD,
			wallZ + halfD,
			if isMajor then C_SPANDREL else C_MULLION,
			if isMajor then "Concrete" else "Metal",
			"Structure",
			{ floorIndex = floorIndex }
		)
	end
end

function BusStationHubBuilder.buildAll(): { HubPartSpec }
	local specs: { HubPartSpec } = {}

	-- === 1. STRUCTURAL SLABS, SKYLIGHT ROOF & VERTICAL STAIRCASE CORE ===
	-- Ground Floor Slab (unifies HallFloor + ConcourseFloor cleanly at TopY = 3.60)
	addAxisBox(
		specs,
		"Administration",
		"HallFloor",
		X_MIN,
		X_MAX,
		3.04,
		3.60,
		Z_BACK,
		Z_FRONT,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{
			floorIndex = 1,
		}
	)

	-- Upper Floor Slabs (Floors 2, 3, 4 leave Stairwell Pit X=218..248, Z=322.5..335.4 open cleanly!)
	for _, fInfo in ipairs({
		{ name = "Floor2", fIdx = 2, y1 = 23.55, y2 = 24.25 },
		{ name = "Floor3", fIdx = 3, y1 = 36.55, y2 = 37.25 },
		{ name = "Floor4", fIdx = 4, y1 = 49.55, y2 = 50.25 },
	}) do
		addAxisBox(
			specs,
			"Administration",
			fInfo.name,
			248.0,
			X_MAX,
			fInfo.y1,
			fInfo.y2,
			Z_BACK,
			Z_FRONT,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{
				floorIndex = fInfo.fIdx,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			"StairLobby",
			X_MIN,
			248.0,
			fInfo.y1,
			fInfo.y2,
			335.4,
			Z_FRONT,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{
				floorIndex = fInfo.fIdx,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			"Landing",
			X_MIN,
			218.0,
			fInfo.y1,
			fInfo.y2,
			Z_BACK,
			335.5,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{
				floorIndex = fInfo.fIdx,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			"LandingLink",
			X_MIN,
			220.0,
			fInfo.y1,
			fInfo.y2,
			332.0,
			336.0,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{
				floorIndex = fInfo.fIdx,
			}
		)

		-- Stairwell pit guardrails along the South cut of the stair shaft + East end on Floor 4 only
		addAxisBox(
			specs,
			"Administration",
			"StairGuardrail_S",
			220.0,
			248.0,
			fInfo.y2,
			fInfo.y2 + 3.40,
			335.35,
			335.65,
			C_GLASS_STAIR,
			"Glass",
			"Glass",
			{
				floorIndex = fInfo.fIdx,
				transparency = 0.45,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			"StairHandrail_S",
			220.0,
			248.0,
			fInfo.y2 + 3.40,
			fInfo.y2 + 3.65,
			335.25,
			335.75,
			C_SLATE_STEEL,
			"Metal",
			"Structure",
			{
				floorIndex = fInfo.fIdx,
			}
		)
		if fInfo.fIdx == 4 then
			addAxisBox(
				specs,
				"Administration",
				"StairGuardrail_E_Top",
				247.85,
				248.15,
				fInfo.y2,
				fInfo.y2 + 3.40,
				Z_BACK,
				335.4,
				C_GLASS_STAIR,
				"Glass",
				"Glass",
				{
					floorIndex = 4,
					transparency = 0.45,
				}
			)
			addAxisBox(
				specs,
				"Administration",
				"StairHandrail_E_Top",
				247.75,
				248.25,
				fInfo.y2 + 3.40,
				fInfo.y2 + 3.65,
				Z_BACK,
				335.5,
				C_SLATE_STEEL,
				"Metal",
				"Structure",
				{
					floorIndex = 4,
				}
			)
		end
	end

	-- Roof Deck & 6 Translucent Roof Monitors
	addAxisBox(
		specs,
		"Administration",
		"Roof",
		211.0,
		413.0,
		62.30,
		63.50,
		321.5,
		349.5,
		C_CONCRETE,
		"Concrete",
		"Structure"
	)
	for _, rx in ipairs({ 249.0, 275.0, 301.0, 327.0, 353.0, 379.0 }) do
		addAxisBox(
			specs,
			"Administration",
			"RoofMonitor",
			rx - 7.0,
			rx + 7.0,
			63.30,
			64.70,
			330.5,
			339.5,
			C_ROOF_MONITOR,
			"Glass",
			"Glass",
			{
				transparency = 0.25,
			}
		)
	end

	-- West Stairwell Core & Treads (96 treads walking cleanly F1 -> F2 -> F3 -> F4 along Z = [325..333])
	local stairFlights = {
		{ yStart = 3.60, yEnd = 24.25 },
		{ yStart = 24.25, yEnd = 37.25 },
		{ yStart = 37.25, yEnd = 50.25 },
	}
	for _, fl in ipairs(stairFlights) do
		local steps = 32
		local dy = (fl.yEnd - fl.yStart) / steps
		for s = 1, steps do
			local xCenter = 247.0 - (s - 1) * (29.0 / (steps - 1))
			local yTop = fl.yStart + s * dy
			addAxisBox(
				specs,
				"Administration",
				"StairTread",
				xCenter - 0.45,
				xCenter + 0.45,
				yTop - 0.42,
				yTop,
				325.0,
				333.0,
				C_CONCRETE,
				"Concrete",
				"Structure"
			)
		end
	end

	-- Side End Walls:
	-- West EndWall (solid stair shaft enclosure with light window slits on upper floors)
	addAxisBox(
		specs,
		"Administration",
		"EndWall_W_F1",
		X_MIN,
		X_MIN + 0.6,
		3.60,
		23.55,
		Z_BACK,
		Z_FRONT,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)
	for fIdx, bY in ipairs({ { 24.25, 36.55 }, { 37.25, 49.55 }, { 50.25, 62.30 } }) do
		local floorNum = fIdx + 1
		addAxisBox(
			specs,
			"Administration",
			"EndWall_W_SideN",
			X_MIN,
			X_MIN + 0.6,
			bY[1],
			bY[2],
			Z_BACK,
			331.0,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = floorNum }
		)
		addAxisBox(
			specs,
			"Administration",
			"EndWall_W_SideS",
			X_MIN,
			X_MIN + 0.6,
			bY[1],
			bY[2],
			340.0,
			Z_FRONT,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = floorNum }
		)
		addAxisBox(
			specs,
			"Administration",
			"EndWall_W_Glass",
			X_MIN + 0.10,
			X_MIN + 0.50,
			bY[1] + 2.0,
			bY[2] - 1.5,
			331.0,
			340.0,
			C_GLASS_STAIR,
			"Glass",
			"Glass",
			{
				floorIndex = floorNum,
				transparency = 0.35,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			"EndWall_W_BandB",
			X_MIN,
			X_MIN + 0.6,
			bY[1],
			bY[1] + 2.0,
			331.0,
			340.0,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = floorNum }
		)
		addAxisBox(
			specs,
			"Administration",
			"EndWall_W_BandT",
			X_MIN,
			X_MIN + 0.6,
			bY[2] - 1.5,
			bY[2],
			331.0,
			340.0,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = floorNum }
		)
	end

	-- East EndWall: Floor 1 opens an 8-stud Concourse Portal (Z=325.5..333.5) straight onto SW_Concourse_EastLink & LotusPavilion474!
	addAxisBox(
		specs,
		"Administration",
		"EndWall_E_F1_N",
		X_MAX - 0.6,
		X_MAX,
		3.60,
		20.50,
		Z_BACK,
		325.5,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"Administration",
		"EndWall_E_F1_S",
		X_MAX - 0.6,
		X_MAX,
		3.60,
		20.50,
		333.5,
		Z_FRONT,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"Administration",
		"EastPortalFrame",
		X_MAX - 0.65,
		X_MAX + 0.05,
		13.45,
		13.75,
		325.3,
		333.7,
		C_SLATE_STEEL,
		"Metal",
		"Structure",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"Administration",
		"EndWall_E_F1_Transom",
		X_MAX - 0.5,
		X_MAX - 0.1,
		13.75,
		20.50,
		325.5,
		333.5,
		C_GLASS_FRONT,
		"Glass",
		"Glass",
		{
			floorIndex = 1,
			transparency = 0.40,
		}
	)
	addAxisBox(
		specs,
		"Administration",
		"EndWall_E_F1_Header",
		X_MAX - 0.6,
		X_MAX,
		20.50,
		23.55,
		Z_BACK,
		Z_FRONT,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)
	-- Threshold bridge resting cleanly atop SW_Concourse_EastLink (TopY=3.45 -> 3.53 -> HallFloor 3.60)
	addAxisBox(
		specs,
		"Administration",
		"EastPortal_Threshold",
		412.0,
		413.4,
		3.455,
		3.53,
		325.5,
		333.5,
		C_SIDEWALK,
		"Concrete",
		"Walkway",
		{ floorIndex = 1 }
	)
	-- Front Entrance Stoop linking HallFloor (Z=348.5) under FlatCanopy directly toward Stop_05 platform
	addAxisBox(
		specs,
		"Administration",
		"FrontEntranceApron",
		298.0,
		326.0,
		3.05,
		3.52,
		348.5,
		352.6,
		C_SIDEWALK,
		"Concrete",
		"Walkway",
		{ floorIndex = 1 }
	)

	for fIdx, bY in ipairs({ { 24.25, 36.55 }, { 37.25, 49.55 }, { 50.25, 62.30 } }) do
		local floorNum = fIdx + 1
		addAxisBox(
			specs,
			"Administration",
			"EndWall_E_PierN",
			X_MAX - 0.6,
			X_MAX,
			bY[1],
			bY[2],
			Z_BACK,
			326.5,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = floorNum }
		)
		addAxisBox(
			specs,
			"Administration",
			"EndWall_E_PierS",
			X_MAX - 0.6,
			X_MAX,
			bY[1],
			bY[2],
			344.5,
			Z_FRONT,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = floorNum }
		)
		addAxisBox(
			specs,
			"Administration",
			"EndWall_E_Sill",
			X_MAX - 0.6,
			X_MAX,
			bY[1],
			bY[1] + 2.2,
			326.5,
			344.5,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = floorNum }
		)
		addAxisBox(
			specs,
			"Administration",
			"EndWall_E_Head",
			X_MAX - 0.6,
			X_MAX,
			bY[2] - 1.4,
			bY[2],
			326.5,
			344.5,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = floorNum }
		)
		addAxisBox(
			specs,
			"Administration",
			"EndWall_E_Glass",
			X_MAX - 0.5,
			X_MAX - 0.1,
			bY[1] + 2.2,
			bY[2] - 1.4,
			326.5,
			344.5,
			C_GLASS_FRONT,
			"Glass",
			"Glass",
			{
				floorIndex = floorNum,
				transparency = 0.42,
			}
		)
	end

	-- === 2. HARMONIZED FLAT FRONT FACADE (SOUTH, Z = 348.2) — ZERO UNDULATING ELEMENTS ON FRONT ===
	-- Floor 1 Front: clean glazed bays across X=252..406 with wide open central entrance X=[306..318]
	addAxisBox(
		specs,
		"Administration",
		"FacadeWing_F1_W",
		X_MIN,
		252.0,
		3.60,
		20.50,
		348.0,
		348.5,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"Administration",
		"FacadeCornerPier_F1_E",
		406.0,
		X_MAX,
		3.60,
		20.50,
		348.0,
		348.5,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)
	addCurtainWallRun(specs, "FrontF1_West", 252.0, 306.0, 3.60, 20.50, 348.2, 1, C_GLASS_FRONT)
	addAxisBox(
		specs,
		"Administration",
		"EntranceTransom",
		306.0,
		318.0,
		14.10,
		20.50,
		348.0,
		348.4,
		C_GLASS_FRONT,
		"Glass",
		"Glass",
		{ floorIndex = 1, transparency = 0.35 }
	)
	addAxisBox(
		specs,
		"Administration",
		"EntrancePortalFrame",
		305.8,
		318.2,
		13.80,
		14.10,
		347.95,
		348.55,
		C_SLATE_STEEL,
		"Metal",
		"Structure",
		{ floorIndex = 1 }
	)
	addCurtainWallRun(specs, "FrontF1_East", 318.0, 406.0, 3.60, 20.50, 348.2, 1, C_GLASS_FRONT)
	addAxisBox(
		specs,
		"Administration",
		"UpperRail_F1_W",
		252.0,
		306.0,
		13.86,
		14.14,
		348.4,
		348.7,
		C_MULLION,
		"Metal",
		"Structure",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"Administration",
		"UpperRail_F1_E",
		318.0,
		406.0,
		13.86,
		14.14,
		348.4,
		348.7,
		C_MULLION,
		"Metal",
		"Structure",
		{ floorIndex = 1 }
	)

	-- Flat horizontal modern entrance canopy (strictly flat & minimalist — NO waves on the front!)
	addAxisBox(
		specs,
		"Administration",
		"FrontFlatEntranceCanopy",
		296.0,
		328.0,
		19.30,
		20.00,
		348.4,
		352.0,
		C_SPANDREL,
		"Concrete",
		"FrontCanopy",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"Administration",
		"FrontFlatCanopyTrim",
		296.0,
		328.0,
		19.22,
		19.55,
		351.8,
		352.2,
		C_SLATE_STEEL,
		"Metal",
		"FrontCanopy",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"Administration",
		"FrontEntranceLight",
		302.0,
		322.0,
		19.16,
		19.30,
		349.6,
		350.6,
		C_WARM_LIGHT,
		"Neon",
		"FrontCanopy",
		{
			floorIndex = 1,
			canCollide = false,
			surfaceLight = { face = "Bottom", brightness = 1.2, range = 20.0, color = { 255, 255, 255 } },
		}
	)

	-- Fascia Header & Sign (Floor 1-2 boundary)
	addAxisBox(
		specs,
		"Administration",
		"FrontSpandrel_F1_W",
		X_MIN,
		250.5,
		20.50,
		23.80,
		348.0,
		348.6,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"Administration",
		"FrontSpandrel_F1_E",
		373.5,
		X_MAX,
		20.50,
		23.80,
		348.0,
		348.6,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"Administration",
		"Fascia",
		250.5,
		373.5,
		20.50,
		23.50,
		348.0,
		348.8,
		C_NAVY_SIGN,
		"Concrete",
		"Signage",
		{
			floorIndex = 1,
			surfaceGui = { face = "Back", text = "NHÀ HÀNH CHÍNH BẾN XE", canvasSize = { 1000, 100 } },
		}
	)

	-- Upper Floors (F2, F3, F4) Front Curtain Facades (flat, wide glass X=250..406 + stair glass slit on West pier)
	for fIdx = 2, 4 do
		local f = FLOOR_HEIGHTS[fIdx]
		addAxisBox(
			specs,
			"Administration",
			"Spandrel_F" .. tostring(fIdx),
			X_MIN,
			X_MAX,
			f.yFloor - 0.45,
			f.yFloor + 1.35,
			348.0,
			348.8,
			C_SPANDREL,
			"Concrete",
			"Structure",
			{
				floorIndex = fIdx,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			"FrontPierW_A",
			X_MIN,
			224.0,
			f.yFloor + 1.35,
			f.yCeil,
			348.0,
			348.6,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = fIdx }
		)
		addAxisBox(
			specs,
			"Administration",
			"FrontStairGlass",
			224.0,
			238.0,
			f.yFloor + 1.35,
			f.yCeil,
			348.1,
			348.5,
			C_GLASS_STAIR,
			"Glass",
			"Glass",
			{
				floorIndex = fIdx,
				transparency = 0.35,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			"FrontPierW_B",
			238.0,
			250.0,
			f.yFloor + 1.35,
			f.yCeil,
			348.0,
			348.6,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = fIdx }
		)
		addCurtainWallRun(
			specs,
			"FrontCurtain_F" .. tostring(fIdx),
			250.0,
			406.0,
			f.yFloor + 1.35,
			f.yCeil,
			348.2,
			fIdx,
			C_GLASS_FRONT
		)
		addAxisBox(
			specs,
			"Administration",
			"FrontPierE",
			406.0,
			X_MAX,
			f.yFloor + 1.35,
			f.yCeil,
			348.0,
			348.6,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = fIdx }
		)
	end

	-- === 3. HARMONIZED REAR FACADE (NORTH, Z = 322.5) + RETAINED UNDULATING WAVE CANOPY (Z = 312.6..322.6) ===
	-- Floor 1 Rear: Panoramic curtain glazing across X=250..406 + 3 wide open Boarding Portals clearing all RearForkedColumns!
	addAxisBox(
		specs,
		"Administration",
		"RearPierW_F1",
		X_MIN,
		250.0,
		3.60,
		20.50,
		322.3,
		322.8,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"Administration",
		"RearCornerPier_F1_E",
		406.0,
		X_MAX,
		3.60,
		20.50,
		322.3,
		322.8,
		C_CONCRETE,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)
	addCurtainWallRun(specs, "RearF1_Bay1", 250.0, 276.0, 3.60, 20.50, 322.5, 1, C_GLASS_FRONT)
	addCurtainWallRun(specs, "RearF1_Bay2", 288.0, 302.0, 3.60, 20.50, 322.5, 1, C_GLASS_FRONT)
	addCurtainWallRun(specs, "RearF1_Bay3", 314.0, 350.0, 3.60, 20.50, 322.5, 1, C_GLASS_FRONT)
	addCurtainWallRun(specs, "RearF1_Bay4", 362.0, 406.0, 3.60, 20.50, 322.5, 1, C_GLASS_FRONT)
	-- 3 Open Boarding Portals (Y = 3.60..14.00 completely clear, glazed RearTransom Y = 14.00..20.50 above)
	for pIdx, pr in ipairs({ { 276.0, 288.0 }, { 302.0, 314.0 }, { 350.0, 362.0 } }) do
		addAxisBox(
			specs,
			"Administration",
			"RearPortalTransom_" .. pIdx,
			pr[1],
			pr[2],
			14.00,
			20.50,
			322.3,
			322.7,
			C_GLASS_FRONT,
			"Glass",
			"Glass",
			{
				floorIndex = 1,
				transparency = 0.35,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			"RearPortalFrame_" .. pIdx,
			pr[1] - 0.2,
			pr[2] + 0.2,
			13.75,
			14.05,
			322.2,
			322.8,
			C_SLATE_STEEL,
			"Metal",
			"Structure",
			{
				floorIndex = 1,
			}
		)
	end
	-- Rear Floor 1-2 spandrel beam supporting the retained rear wave canopy ledger cleanly
	addAxisBox(
		specs,
		"Administration",
		"RearSpandrel_F1",
		X_MIN,
		X_MAX,
		20.50,
		23.80,
		322.2,
		322.8,
		C_SPANDREL,
		"Concrete",
		"Structure",
		{ floorIndex = 1 }
	)

	-- Upper Floors (F2, F3, F4) Rear Curtain Facades (mirrored glass view out over Wave Canopy & Bus Bays!)
	for fIdx = 2, 4 do
		local f = FLOOR_HEIGHTS[fIdx]
		addAxisBox(
			specs,
			"Administration",
			"RearSpandrel_F" .. tostring(fIdx),
			X_MIN,
			X_MAX,
			f.yFloor - 0.45,
			f.yFloor + 1.35,
			322.2,
			322.8,
			C_SPANDREL,
			"Concrete",
			"Structure",
			{
				floorIndex = fIdx,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			"RearPierW_A",
			X_MIN,
			224.0,
			f.yFloor + 1.35,
			f.yCeil,
			322.3,
			322.8,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = fIdx }
		)
		addAxisBox(
			specs,
			"Administration",
			"RearStairGlass",
			224.0,
			238.0,
			f.yFloor + 1.35,
			f.yCeil,
			322.35,
			322.75,
			C_GLASS_STAIR,
			"Glass",
			"Glass",
			{
				floorIndex = fIdx,
				transparency = 0.35,
			}
		)
		addAxisBox(
			specs,
			"Administration",
			"RearPierW_B",
			238.0,
			250.0,
			f.yFloor + 1.35,
			f.yCeil,
			322.3,
			322.8,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = fIdx }
		)
		addCurtainWallRun(
			specs,
			"RearCurtain_F" .. tostring(fIdx),
			250.0,
			406.0,
			f.yFloor + 1.35,
			f.yCeil,
			322.5,
			fIdx,
			C_GLASS_FRONT
		)
		addAxisBox(
			specs,
			"Administration",
			"RearPierE",
			406.0,
			X_MAX,
			f.yFloor + 1.35,
			f.yCeil,
			322.3,
			322.8,
			C_CONCRETE,
			"Concrete",
			"Structure",
			{ floorIndex = fIdx }
		)
	end

	-- Rear Sheltered Boarding Walk (TopY = 3.45, Z = 319.2..322.5) + Flush Ramps at the 3 Portals
	addAxisBox(
		specs,
		"RearWaveCanopy",
		"RearBoardingWalk",
		X_MIN,
		X_MAX,
		2.55,
		3.45,
		319.2,
		322.5,
		C_SIDEWALK,
		"Concrete",
		"Walkway"
	)
	for pIdx, pr in ipairs({ { 276.0, 288.0 }, { 302.0, 314.0 }, { 350.0, 362.0 } }) do
		local wCx = (pr[1] + pr[2]) * 0.5
		addOriented(
			specs,
			"RearWaveCanopy",
			"RearPortalCurbRamp_" .. pIdx,
			{ wCx, 3.245, 317.95 },
			{ pr[2] - pr[1], 0.41, 2.5 },
			{ 1, 0, 0 },
			{ 0, 1, 0 },
			{ 0, 0, 1 },
			C_RAMP_KHAKI,
			"Concrete",
			"Walkway",
			{ cls = "WedgePart" }
		)
	end

	-- Retained Undulating Wave Roof along the BACK ONLY (Z = 312.6 .. 322.5) + Truss + 8 pairs ForkedColumns
	for i = 1, 32 do
		local wx = 216.0 + (i - 1) * 6.20
		local wy = waveY(wx)
		local rz = waveRotZ(wx)
		local rV = { math.cos(rz), math.sin(rz), 0 }
		local uV = { -math.sin(rz), math.cos(rz), 0 }
		local bV = { 0, 0, 1 }

		-- Wave roof panel extending strictly behind Z = 322.5 (North overhang Z = 312.6..322.5)
		addOriented(
			specs,
			"RearWaveCanopy",
			"RearWaveRoof",
			{ wx, wy, 317.55 },
			{ 6.30, 0.85, 9.90 },
			rV,
			uV,
			bV,
			C_WAVE_ROOF,
			"Metal",
			"RearWave",
			{
				canCollide = false,
			}
		)
		addOriented(
			specs,
			"RearWaveCanopy",
			"RearPlantedRoofStrip",
			{ wx, wy + 0.48, 318.2 },
			{ 6.27, 0.20, 4.20 },
			rV,
			uV,
			bV,
			C_PLANTED_STRIP,
			"Grass",
			"RearWave",
			{
				canCollide = false,
			}
		)
		-- North outer edge space-frame truss chord & web
		addOriented(
			specs,
			"RearWaveCanopy",
			"RearTrussChord",
			{ wx, wy - 1.50, 313.10 },
			{ 6.30, 0.23, 0.30 },
			rV,
			uV,
			bV,
			C_WAVE_TRUSS,
			"Metal",
			"RearWave",
			{
				canCollide = false,
			}
		)
		addOriented(
			specs,
			"RearWaveCanopy",
			"RearTrussWeb",
			{ wx, wy - 0.90, 313.10 },
			{ 6.30, 0.22, 0.23 },
			rV,
			uV,
			bV,
			C_WAVE_TRUSS,
			"Metal",
			"RearWave",
			{
				canCollide = false,
			}
		)
	end

	-- 8 V-shaped ForkedColumn pairs supporting the rear wave canopy along Z = 320.2
	for _, baseX in ipairs({ 224.0, 248.0, 272.0, 296.0, 320.0, 344.0, 368.0, 392.0 }) do
		for _, pair in ipairs({ { -1.8, 0.23 }, { 1.8, -0.23 } }) do
			local cx = baseX + pair[1]
			local colTopY = waveY(cx) - 0.35
			local colH = colTopY - 3.45
			local rz = pair[2]
			local rV = { math.cos(rz), math.sin(rz), 0 }
			local uV = { -math.sin(rz), math.cos(rz), 0 }
			addOriented(
				specs,
				"RearWaveCanopy",
				"RearForkedColumn",
				{ cx, 3.45 + colH * 0.5, 320.20 },
				{ 1.05, colH, 1.10 },
				rV,
				uV,
				{ 0, 0, 1 },
				C_FORKED_COL,
				"Metal",
				"RearColumn"
			)
		end
	end

	-- === 4. ALL 4 FLOORS FUNCTIONALITY: SERVICE DESKS, PANORAMIC WAITING LOUNGES, LIGHTING & DIRECTORIES ===

	-- Floor 1: Attendance (`CHẤM CÔNG`), Info Desk (`THÔNG TIN BẾN XE`), & Waiting Benches facing N & S
	addServiceDesk(specs, 1, 259.0, 3.60, 23.55, "CHẤM CÔNG", "Terminal0", {
		name = "Attendance",
		objectText = "CHẤM CÔNG",
		actionText = "Chấm công",
		maxDistance = 9.0,
		holdDuration = 0.5,
	})
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"ClockReader",
		253.1,
		254.9,
		7.06,
		7.62,
		330.55,
		332.45,
		C_KEYBOARD_DARK,
		"SmoothPlastic",
		"Furniture",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"ClockReaderIndicator",
		253.4,
		254.6,
		7.60,
		7.68,
		331.35,
		331.65,
		C_GREEN_LED,
		"Neon",
		"Furniture",
		{ floorIndex = 1 }
	)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"RoomDivider",
		275.3,
		275.7,
		3.60,
		9.10,
		329.00,
		334.00,
		C_DIVIDER_IVORY,
		"SmoothPlastic",
		"Furniture",
		{ floorIndex = 1 }
	)

	-- Floor 1 East Concourse Info & Ticketing Counter (harmonizing Bus Station terminal function into F1)
	addServiceDesk(specs, 1, 384.0, 3.60, 23.55, "THÔNG TIN BẾN XE · ĐÓN KHÁCH", nil, nil)

	-- Floor 1 Waiting Lounges (South boulevard view & North wave-canopy bus-bay view, clearing center Entrance & 3 North Portals)
	addWaitingBenchRow(specs, 1, "F1_WaitS_W", 284.0, 3.60, 344.2, "South", 3)
	addWaitingBenchRow(specs, 1, "F1_WaitS_C", 334.0, 3.60, 344.2, "South", 3)
	addWaitingBenchRow(specs, 1, "F1_WaitS_E", 378.0, 3.60, 344.2, "South", 3)
	addWaitingBenchRow(specs, 1, "F1_WaitN_C", 332.0, 3.60, 326.2, "North", 4)

	-- Floor 2: Medical & Alcohol Screening + 2 Worktables + Waiting Benches (N & S)
	addServiceDesk(specs, 2, 288.0, 24.25, 36.55, "SỨC KHỎE · NỒNG ĐỘ CỒN", "Terminal1", {
		name = "Screening",
		objectText = "SỨC KHỎE · NỒNG ĐỘ CỒN",
		actionText = "Kiểm tra đầu ca",
		maxDistance = 9.0,
		holdDuration = 2.0,
	})
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"BreathAnalyzerBase",
		290.8,
		293.3,
		27.71,
		28.16,
		331.1,
		332.5,
		C_DIVIDER_IVORY,
		"SmoothPlastic",
		"Furniture",
		{ floorIndex = 2 }
	)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"BreathAnalyzerHandset",
		293.5,
		294.2,
		27.73,
		28.88,
		331.45,
		332.15,
		C_DESK_INSET,
		"SmoothPlastic",
		"Furniture",
		{ floorIndex = 2 }
	)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"BreathAnalyzerMouthpiece",
		294.2,
		295.0,
		28.59,
		28.85,
		331.65,
		331.95,
		C_DIVIDER_IVORY,
		"SmoothPlastic",
		"Furniture",
		{ floorIndex = 2 }
	)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"RoomDivider",
		309.8,
		310.2,
		24.25,
		29.85,
		325.20,
		332.75,
		C_DIVIDER_IVORY,
		"SmoothPlastic",
		"Furniture",
		{ floorIndex = 2 }
	)
	addWorktableUnit(specs, 2, 338.0, 24.25, 331.0)
	addWorktableUnit(specs, 2, 382.0, 24.25, 331.0)
	addWaitingBenchRow(specs, 2, "F2_WaitS_W", 272.0, 24.25, 344.2, "South", 3)
	addWaitingBenchRow(specs, 2, "F2_WaitS_C", 326.0, 24.25, 344.2, "South", 3)
	addWaitingBenchRow(specs, 2, "F2_WaitS_E", 378.0, 24.25, 344.2, "South", 3)
	addWaitingBenchRow(specs, 2, "F2_WaitN_W", 262.0, 24.25, 326.0, "North", 3)
	addWaitingBenchRow(specs, 2, "F2_WaitN_E", 360.0, 24.25, 326.0, "North", 3)

	-- Floor 3: Dispatch & Trip Documents + 2 Cabinets + 2 Worktables + Waiting Benches (N & S)
	addServiceDesk(specs, 3, 336.0, 37.25, 49.55, "HỒ SƠ VÀ LỆNH VẬN CHUYỂN", "Terminal2", {
		name = "Dispatch",
		objectText = "HỒ SƠ VÀ LỆNH VẬN CHUYỂN",
		actionText = "Nhận hồ sơ và lệnh",
		maxDistance = 9.0,
		holdDuration = 0.5,
	})
	for _, tray in ipairs({ { 331.0, "LỆNH VẬN CHUYỂN" }, { 342.0, "PHIẾU GIAO NHẬN CA" } }) do
		local tx = tray[1] :: number
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"DocumentTray",
			tx - 1.5,
			tx + 1.5,
			40.73,
			41.05,
			330.0,
			332.4,
			C_KEYBOARD_DARK,
			"SmoothPlastic",
			"Furniture",
			{ floorIndex = 3 }
		)
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"DocumentStack",
			tx - 1.35,
			tx + 1.35,
			41.05,
			41.23,
			330.15,
			332.25,
			C_DIVIDER_IVORY,
			"SmoothPlastic",
			"Furniture",
			{ floorIndex = 3 }
		)
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"TrayLabel",
			tx - 2.9,
			tx + 2.9,
			39.55,
			40.45,
			332.55,
			332.75,
			C_KEYBOARD_DARK,
			"SmoothPlastic",
			"Signage",
			{
				floorIndex = 3,
				surfaceGui = { face = "Back", text = tray[2] :: string, canvasSize = { 1000, 100 } },
			}
		)
	end
	addFilingCabinet(specs, 37.25, 323.0, 325.4, 3)
	addFilingCabinet(specs, 37.25, 349.0, 325.4, 3)
	addWorktableUnit(specs, 3, 288.0, 37.25, 331.0)
	addWorktableUnit(specs, 3, 382.0, 37.25, 331.0)
	addWaitingBenchRow(specs, 3, "F3_WaitS_W", 272.0, 37.25, 344.2, "South", 3)
	addWaitingBenchRow(specs, 3, "F3_WaitS_C", 326.0, 37.25, 344.2, "South", 3)
	addWaitingBenchRow(specs, 3, "F3_WaitS_E", 378.0, 37.25, 344.2, "South", 3)
	addWaitingBenchRow(specs, 3, "F3_WaitN_W", 262.0, 37.25, 326.0, "North", 3)
	addWaitingBenchRow(specs, 3, "F3_WaitN_E", 364.0, 37.25, 326.0, "North", 3)

	-- Floor 4: Completed Staff Meal/Bonus Appeal Desk (`Terminal3` / `Appeal`) + Lounge & Panoramic Waiting Benches (N & S)
	addServiceDesk(specs, 4, 384.0, 50.25, 62.30, "KHIẾU NẠI ĂN CA & THƯỞNG", "Terminal3", {
		name = "Appeal",
		objectText = "KHIẾU NẠI ĂN CA VÀ THƯỞNG",
		actionText = "Gửi kiến nghị & tra cứu",
		maxDistance = 9.0,
		holdDuration = 0.5,
	})
	for _, tray in ipairs({ { 378.5, "ĐƠN ĂN CA" }, { 389.5, "XÉT THƯỞNG CA LÁI" } }) do
		local tx = tray[1] :: number
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"DocumentTray",
			tx - 1.5,
			tx + 1.5,
			53.73,
			54.05,
			330.0,
			332.4,
			C_KEYBOARD_DARK,
			"SmoothPlastic",
			"Furniture",
			{ floorIndex = 4 }
		)
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"DocumentStack",
			tx - 1.35,
			tx + 1.35,
			54.05,
			54.23,
			330.15,
			332.25,
			C_DIVIDER_IVORY,
			"SmoothPlastic",
			"Furniture",
			{ floorIndex = 4 }
		)
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"TrayLabel",
			tx - 2.9,
			tx + 2.9,
			52.55,
			53.45,
			332.55,
			332.75,
			C_KEYBOARD_DARK,
			"SmoothPlastic",
			"Signage",
			{
				floorIndex = 4,
				surfaceGui = { face = "Back", text = tray[2] :: string, canvasSize = { 1000, 100 } },
			}
		)
	end
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"RoomDivider",
		360.8,
		361.2,
		50.25,
		55.85,
		325.20,
		332.75,
		C_DIVIDER_IVORY,
		"SmoothPlastic",
		"Furniture",
		{ floorIndex = 4 }
	)
	addFilingCabinet(specs, 50.25, 398.0, 325.4, 4)
	addWorktableUnit(specs, 4, 288.0, 50.25, 331.0)
	addWorktableUnit(specs, 4, 338.0, 50.25, 331.0)
	addWaitingBenchRow(specs, 4, "F4_WaitS_W", 272.0, 50.25, 344.2, "South", 3)
	addWaitingBenchRow(specs, 4, "F4_WaitS_C", 326.0, 50.25, 344.2, "South", 3)
	addWaitingBenchRow(specs, 4, "F4_WaitS_E", 378.0, 50.25, 344.2, "South", 3)
	addWaitingBenchRow(specs, 4, "F4_WaitN_W", 262.0, 50.25, 326.0, "North", 3)
	addWaitingBenchRow(specs, 4, "F4_WaitN_C", 316.0, 50.25, 326.0, "North", 3)
	addWaitingBenchRow(specs, 4, "F4_WaitN_E", 348.0, 50.25, 326.0, "North", 3)

	-- Stair Landing Directories & Balanced Bay Ceiling Lighting on ALL 4 Floors
	local directories = {
		{ y = 10.40, txt = "T1 · CHẤM CÔNG & ĐÓN KHÁCH\nT2 ↑ SỨC KHỎE", fIdx = 1 },
		{ y = 31.05, txt = "T2 · SỨC KHỎE & PHÒNG CHỜ\nT3 ↑ ĐIỀU ĐỘ", fIdx = 2 },
		{ y = 44.05, txt = "T3 · HỒ SƠ & LỆNH VẬN CHUYỂN\nT4 ↑ KHIẾU NẠI", fIdx = 3 },
		{ y = 57.05, txt = "T4 · KHIẾU NẠI ĂN CA & THƯỞNG\nSẢNH QUAN SÁT", fIdx = 4 },
	}
	for _, dir in ipairs(directories) do
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"LandingDirectory",
			233.0,
			247.0,
			dir.y - 1.70,
			dir.y + 1.70,
			346.8,
			347.0,
			C_NAVY_SIGN,
			"Concrete",
			"Signage",
			{
				floorIndex = dir.fIdx,
				surfaceGui = { face = "Front", text = dir.txt, canvasSize = { 1400, 340 } },
			}
		)
	end

	for _, f in ipairs(FLOOR_HEIGHTS) do
		for _, lx in ipairs({ 304.0, 344.0, 384.0, 264.0 }) do
			if math.abs(lx - f.deskX) > 12.0 then
				addAxisBox(
					specs,
					"DriverServicesInterior",
					"BayCeilingLight",
					lx - 5.5,
					lx + 5.5,
					f.yCeil - 0.25,
					f.yCeil,
					336.5,
					337.9,
					C_WARM_LIGHT,
					"Neon",
					"Furniture",
					{
						floorIndex = f.floor,
						canCollide = false,
						surfaceLight = { face = "Bottom", brightness = 1.15, range = 26.0, color = { 255, 255, 255 } },
					}
				)
			end
		end

		-- Stairwell Lobby & West Turnaround Landing Ceiling Fixtures across ALL 4 floors (bright + warm shadow-free fill)
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"StairLobbyLight",
			225.0,
			239.0,
			f.yCeil - 0.25,
			f.yCeil,
			341.25,
			342.75,
			C_WARM_LIGHT,
			"Neon",
			"LightFixture",
			{
				floorIndex = f.floor,
				canCollide = false,
				surfaceLight = {
					face = "Bottom",
					brightness = 0.85,
					range = 26.0,
					color = { 255, 244, 218 },
					pointBrightness = 0.28,
					pointRange = 20.0,
				},
			}
		)
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"StairLandingLight",
			213.9,
			216.5,
			f.yCeil - 0.25,
			f.yCeil,
			325.5,
			332.5,
			C_WARM_LIGHT,
			"Neon",
			"LightFixture",
			{
				floorIndex = f.floor,
				canCollide = false,
				surfaceLight = {
					face = "Bottom",
					brightness = 0.75,
					range = 22.0,
					color = { 255, 244, 218 },
				},
			}
		)
	end

	-- Floor 1 West Transition Lounge Light (bridges Entrance Lobby & Stairwell)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"F1_WestCorridorLight",
		280.0,
		292.0,
		23.30,
		23.55,
		336.5,
		337.9,
		C_WARM_LIGHT,
		"Neon",
		"LightFixture",
		{
			floorIndex = 1,
			canCollide = false,
			surfaceLight = {
				face = "Bottom",
				brightness = 1.0,
				range = 26.0,
				color = { 255, 244, 218 },
			},
		}
	)

	-- StairShaftRoofLight directly above the open stair treads (shining down Floor 4 stair opening)
	addAxisBox(
		specs,
		"DriverServicesInterior",
		"StairShaftRoofLight",
		224.5,
		239.5,
		62.05,
		62.30,
		328.25,
		329.75,
		C_WARM_LIGHT,
		"Neon",
		"LightFixture",
		{
			floorIndex = 4,
			canCollide = false,
			surfaceLight = {
				face = "Bottom",
				brightness = 0.90,
				range = 30.0,
				color = { 255, 244, 218 },
			},
		}
	)

	-- Linear Wall Sconces along Stairwell Shaft (North concrete walls facing treads + West turnaround walls)
	local northSconces = {
		{ x = 242.0, y = 9.8, f = 1 },
		{ x = 232.0, y = 14.8, f = 1 },
		{ x = 221.0, y = 19.6, f = 1 },
		{ x = 243.5, y = 29.2, f = 2 },
		{ x = 219.0, y = 33.0, f = 2 },
		{ x = 243.5, y = 42.2, f = 3 },
		{ x = 219.0, y = 46.0, f = 3 },
		{ x = 243.5, y = 55.8, f = 4 },
		{ x = 219.0, y = 55.8, f = 4 },
	}
	for _, sc in ipairs(northSconces) do
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"StairSconceHousing",
			sc.x - 1.9,
			sc.x + 1.9,
			sc.y - 0.30,
			sc.y + 0.30,
			322.78,
			322.92,
			C_SLATE_STEEL,
			"Metal",
			"LightFixture",
			{ floorIndex = sc.f, canCollide = false }
		)
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"StairSconce",
			sc.x - 1.75,
			sc.x + 1.75,
			sc.y - 0.21,
			sc.y + 0.21,
			322.92,
			323.08,
			C_WARM_LIGHT,
			"Neon",
			"LightFixture",
			{
				floorIndex = sc.f,
				canCollide = false,
				surfaceLight = {
					face = "Front",
					brightness = 0.45,
					range = 16.0,
					color = { 245, 234, 208 },
				},
			}
		)
	end

	local westSconces = {
		{ z = 327.0, y = 11.5, f = 1 },
		{ z = 342.5, y = 11.5, f = 1 },
		{ z = 327.0, y = 30.8, f = 2 },
		{ z = 344.0, y = 30.8, f = 2 },
		{ z = 327.0, y = 43.8, f = 3 },
		{ z = 344.0, y = 43.8, f = 3 },
		{ z = 327.0, y = 56.6, f = 4 },
		{ z = 344.0, y = 56.6, f = 4 },
	}
	for _, wc in ipairs(westSconces) do
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"StairSconceHousing_W",
			X_MIN + 0.60,
			X_MIN + 0.72,
			wc.y - 0.30,
			wc.y + 0.30,
			wc.z - 1.6,
			wc.z + 1.6,
			C_SLATE_STEEL,
			"Metal",
			"LightFixture",
			{ floorIndex = wc.f, canCollide = false }
		)
		addAxisBox(
			specs,
			"DriverServicesInterior",
			"StairSconce_W",
			X_MIN + 0.72,
			X_MIN + 0.88,
			wc.y - 0.21,
			wc.y + 0.21,
			wc.z - 1.45,
			wc.z + 1.45,
			C_WARM_LIGHT,
			"Neon",
			"LightFixture",
			{
				floorIndex = wc.f,
				canCollide = false,
				surfaceLight = {
					face = "Right",
					brightness = 0.45,
					range = 16.0,
					color = { 245, 234, 208 },
				},
			}
		)
	end

	return specs
end

-- Rotates a local offset (u, v, w) using orthogonal basis rightV/upV/backV around origin
local function portalWorldPoint(
	origin: { number },
	rightV: { number },
	upV: { number },
	backV: { number },
	u: number,
	v: number,
	w: number
): { number }
	return {
		origin[1] + rightV[1] * u + upV[1] * v + backV[1] * w,
		origin[2] + rightV[2] * u + upV[2] * v + backV[2] * w,
		origin[3] + rightV[3] * u + upV[3] * v + backV[3] * w,
	}
end

local function makeRotatedBasisY(rightV: { number }, backV: { number }, angleRad: number): ({ number }, { number })
	local c = math.cos(angleRad)
	local s = math.sin(angleRad)
	-- Right-handed rotation around world Y (+up)
	local newRight = {
		rightV[1] * c - backV[1] * s,
		0,
		rightV[3] * c - backV[3] * s,
	}
	local newBack = {
		rightV[1] * s + backV[1] * c,
		0,
		rightV[3] * s + backV[3] * c,
	}
	return normalize(newRight), normalize(newBack)
end

local function buildDoubleGlassDoor(
	name: string,
	portalSide: "South" | "North" | "East",
	origin: { number },
	outNormal: { number },
	width: number,
	doorY1: number,
	doorY2: number
): DoorAssemblySpec
	local upV = { 0, 1, 0 }
	local backV = normalize(outNormal)
	local rightV = normalize(cross(upV, backV))
	local frameParts: { HubPartSpec } = {}
	local doorH = doorY2 - doorY1
	local midY = (doorY1 + doorY2) * 0.5
	local halfW = width * 0.5

	local function addPortalPart(
		pName: string,
		du: number,
		yMid: number,
		dw: number,
		su: number,
		sy: number,
		sw: number,
		color: { number },
		mat: string,
		canCollide: boolean,
		role: string,
		transp: number?
	)
		local pos = portalWorldPoint({ origin[1], yMid, origin[3] }, rightV, upV, backV, du, 0, dw)
		addOriented(frameParts, "Administration", pName, pos, { su, sy, sw }, rightV, upV, backV, color, mat, role, {
			floorIndex = 1,
			canCollide = canCollide,
			transparency = transp,
		})
	end

	-- Fixed perimeter jambs and flush threshold plate inside Frame folder
	addPortalPart("FrameJamb_L", -halfW + 0.12, midY, 0, 0.24, doorH, 0.56, C_SLATE_STEEL, "Metal", true, "DoorFrame")
	addPortalPart("FrameJamb_R", halfW - 0.12, midY, 0, 0.24, doorH, 0.56, C_SLATE_STEEL, "Metal", true, "DoorFrame")
	addPortalPart("FrameSill", 0, doorY1 + 0.03, 0, width - 0.48, 0.06, 0.56, C_MULLION, "Metal", false, "DoorFrame")

	local clearSpan = width - 0.48
	local leafW = (clearSpan - 0.14) * 0.5
	local leafH = doorH - 0.14
	local leafMinY = doorY1 + 0.08
	local leafMaxY = doorY2 - 0.06
	local leafMidY = (leafMinY + leafMaxY) * 0.5
	local doorGlassColor = { 118, 178, 188 }
	local handleSilver = { 212, 218, 222 }

	local wings: { DoorWingSpec } = {}
	for _, wCfg in ipairs({
		{
			name = "LeftWing" :: "LeftWing",
			side = "Left" :: "Left",
			hingeU = -clearSpan * 0.5 + 0.04,
			uDir = 1,
			angleDeg = 88,
		},
		{
			name = "RightWing" :: "RightWing",
			side = "Right" :: "Right",
			hingeU = clearSpan * 0.5 - 0.04,
			uDir = -1,
			angleDeg = -88,
		},
	}) do
		local hingePos = portalWorldPoint({ origin[1], leafMidY, origin[3] }, rightV, upV, backV, wCfg.hingeU, 0, 0)
		local closedMat = makeBoxMatrix(hingePos, rightV, upV, backV)
		local oRight, oBack = makeRotatedBasisY(rightV, backV, math.rad(wCfg.angleDeg))
		local openMat = makeBoxMatrix(hingePos, oRight, upV, oBack)
		local slideVec = {
			round4(-rightV[1] * wCfg.uDir * (leafW - 0.20)),
			0,
			round4(-rightV[3] * wCfg.uDir * (leafW - 0.20)),
		}

		local wingParts: { DoorWingPartSpec } = {}
		local function addLeafBox(
			partName: string,
			u1: number,
			u2: number,
			y1: number,
			y2: number,
			dw: number,
			sw: number,
			col: { number },
			mat: string,
			canCol: boolean,
			transp: number?
		)
			local uLocal = (u1 + u2) * 0.5 * wCfg.uDir
			local su = math.abs(u2 - u1)
			local sy = y2 - y1
			local pos = portalWorldPoint(
				{ origin[1], (y1 + y2) * 0.5, origin[3] },
				rightV,
				upV,
				backV,
				wCfg.hingeU + uLocal,
				0,
				dw
			)
			table.insert(wingParts, {
				name = partName,
				cframe = makeBoxMatrix(pos, rightV, upV, backV),
				size = { round4(su), round4(sy), round4(sw) },
				color = col,
				material = mat,
				canCollide = canCol,
				transparency = transp,
				partShape = "Block",
			})
		end

		-- Exact pivot rod at hinge axis
		table.insert(wingParts, {
			name = "Hinge",
			cframe = closedMat,
			size = { 0.18, round4(leafH), 0.18 },
			color = C_SLATE_STEEL,
			material = "Metal",
			canCollide = false,
			transparency = 1,
			partShape = "Block",
		})
		-- Stile, top/bottom rails, mid push-bar rail, clear tinted tempered glass pane, inner & outer pull handles
		addLeafBox("StileHinge", 0.0, 0.24, leafMinY, leafMaxY, 0, 0.28, C_SLATE_STEEL, "Metal", true)
		addLeafBox("StileLatch", leafW - 0.24, leafW, leafMinY, leafMaxY, 0, 0.28, C_SLATE_STEEL, "Metal", true)
		addLeafBox("RailBottom", 0.24, leafW - 0.24, leafMinY, leafMinY + 0.45, 0, 0.26, C_SLATE_STEEL, "Metal", true)
		addLeafBox("RailTop", 0.24, leafW - 0.24, leafMaxY - 0.34, leafMaxY, 0, 0.26, C_SLATE_STEEL, "Metal", true)
		addLeafBox(
			"MidMullion",
			0.24,
			leafW - 0.24,
			doorY1 + 4.35,
			doorY1 + 4.61,
			0,
			0.24,
			C_SLATE_STEEL,
			"Metal",
			true
		)
		addLeafBox(
			"DoorGlass",
			0.24,
			leafW - 0.24,
			leafMinY + 0.45,
			leafMaxY - 0.34,
			0,
			0.14,
			doorGlassColor,
			"Glass",
			true,
			0.36
		)
		addLeafBox(
			"HandleOuter",
			leafW - 0.56,
			leafW - 0.42,
			doorY1 + 3.2,
			doorY1 + 5.9,
			0.24,
			0.14,
			handleSilver,
			"Metal",
			false
		)
		addLeafBox(
			"HandleInner",
			leafW - 0.56,
			leafW - 0.42,
			doorY1 + 3.2,
			doorY1 + 5.9,
			-0.24,
			0.14,
			handleSilver,
			"Metal",
			false
		)

		table.insert(wings, {
			name = wCfg.name,
			side = wCfg.side,
			hingeCFrame = closedMat,
			openAngleDeg = wCfg.angleDeg,
			openCFrame = openMat,
			slideOffset = slideVec,
			parts = wingParts,
		})
	end

	-- Compute world AABB covering the inward swing zone (`0 .. leafW` inside concourse)
	local p1 =
		portalWorldPoint({ origin[1], leafMinY, origin[3] }, rightV, upV, backV, -clearSpan * 0.5, 0, -leafW - 0.25)
	local p2 = portalWorldPoint({ origin[1], leafMaxY, origin[3] }, rightV, upV, backV, clearSpan * 0.5, 0, 0.25)

	return {
		name = name,
		portalSide = portalSide,
		floorIndex = 1,
		frameParts = frameParts,
		wings = wings,
		swingAABB = {
			minX = math.min(p1[1], p2[1]),
			maxX = math.max(p1[1], p2[1]),
			minY = leafMinY,
			maxY = leafMaxY,
			minZ = math.min(p1[3], p2[3]),
			maxZ = math.max(p1[3], p2[3]),
		},
	}
end

function BusStationHubBuilder.buildDoorAssemblies(): { DoorAssemblySpec }
	return {
		buildDoubleGlassDoor("Door_FrontMain", "South", { 312.0, 3.60, 348.20 }, { 0, 0, 1 }, 12.0, 3.60, 13.80),
		buildDoubleGlassDoor("Door_RearBay1", "North", { 282.0, 3.60, 322.50 }, { 0, 0, -1 }, 12.0, 3.60, 13.75),
		buildDoubleGlassDoor("Door_RearBay2", "North", { 308.0, 3.60, 322.50 }, { 0, 0, -1 }, 12.0, 3.60, 13.75),
		buildDoubleGlassDoor("Door_RearBay3", "North", { 356.0, 3.60, 322.50 }, { 0, 0, -1 }, 12.0, 3.60, 13.75),
		buildDoubleGlassDoor("Door_EastConcourse", "East", { 411.70, 3.60, 329.50 }, { 1, 0, 0 }, 8.0, 3.60, 13.45),
	}
end

-- Runs geometric consistency checks across all 4 floors, lighting, doors & front/rear fidelity
function BusStationHubBuilder.audit(
	specs: { HubPartSpec },
	doors: { DoorAssemblySpec }?
): {
	ok: boolean,
	partCount: number,
	doorCount: number,
	doorWingCount: number,
	stairLightCount: number,
	seatsPerFloor: { number },
	prompts: { string },
	frontWavesFound: number,
	rearWavesFound: number,
	overlaps: { string },
	summary: string,
}
	local seatsPerFloor = { 0, 0, 0, 0 }
	local prompts: { string } = {}
	local frontWavesFound = 0
	local rearWavesFound = 0
	local stairLightCount = 0
	local stairLightFloors = { false, false, false, false }
	local overlaps: { string } = {}
	local colliders: { HubPartSpec } = {}

	for _, sp in ipairs(specs) do
		if sp.instanceClass == "Seat" and sp.floorIndex then
			seatsPerFloor[sp.floorIndex] += 1
		end
		if sp.prompt then
			table.insert(prompts, sp.prompt.name)
		end
		if (sp.name:find("Wave") or sp.name:find("Forked")) and sp.aabb.maxZ > 323.0 then
			frontWavesFound += 1
		end
		if sp.name == "RearWaveRoof" and sp.aabb.maxZ <= 322.6 and sp.aabb.minZ >= 312.5 then
			rearWavesFound += 1
		end
		if sp.surfaceLight and sp.name:find("Stair") then
			stairLightCount += 1
			if sp.floorIndex then
				stairLightFloors[sp.floorIndex] = true
			end
		end
		if sp.role == "Seat" or sp.role == "Furniture" then
			table.insert(colliders, sp)
		end
	end

	-- Verify furniture/seats within the same floor do not overlap each other
	for i = 1, #colliders - 1 do
		local a = colliders[i]
		for j = i + 1, #colliders do
			local b = colliders[j]
			if a.floorIndex == b.floorIndex then
				local eps = 0.08
				local ox = math.min(a.aabb.maxX, b.aabb.maxX) - math.max(a.aabb.minX, b.aabb.minX)
				local oy = math.min(a.aabb.maxY, b.aabb.maxY) - math.max(a.aabb.minY, b.aabb.minY)
				local oz = math.min(a.aabb.maxZ, b.aabb.maxZ) - math.max(a.aabb.minZ, b.aabb.minZ)
				-- Ignore intentional counter accessories resting slightly flush on desk/cabinet surfaces
				local ignorePair = (a.name == "Worktable" or b.name == "Worktable")
					or (a.name == "Desk" .. tostring((a.floorIndex or 1) - 1) or b.name == "Desk" .. tostring(
						(b.floorIndex or 1) - 1
					))
					or a.name == "Countertop"
					or b.name == "Countertop"
					or a.name:find("Cabinet")
					or b.name:find("Cabinet")
					or a.name:find("DocumentTray")
					or b.name:find("DocumentTray")
					or a.name:find("_Leg")
					or b.name:find("_Leg")
					or a.name:find("_Beam")
					or b.name:find("_Beam")
					or a.name:find("_Back")
					or b.name:find("_Back")
					or a.name:find("SeatPedestal")
					or b.name:find("SeatPedestal")
					or a.name:find("SeatBase")
					or b.name:find("SeatBase")
				if not ignorePair and ox > eps and oy > eps and oz > eps then
					table.insert(overlaps, string.format("F%d: %s vs %s", a.floorIndex or 0, a.name, b.name))
				end
			end
		end
	end

	-- Verify door inward swing arcs never clip Floor-1 furniture or dividers
	local doorAssemblies = doors or {}
	local wingCount = 0
	for _, d in ipairs(doorAssemblies) do
		wingCount += #d.wings
		for _, c in ipairs(colliders) do
			if c.floorIndex == d.floorIndex then
				local ox = math.min(d.swingAABB.maxX, c.aabb.maxX) - math.max(d.swingAABB.minX, c.aabb.minX)
				local oy = math.min(d.swingAABB.maxY, c.aabb.maxY) - math.max(d.swingAABB.minY, c.aabb.minY)
				local oz = math.min(d.swingAABB.maxZ, c.aabb.maxZ) - math.max(d.swingAABB.minZ, c.aabb.minZ)
				if ox > 0.05 and oy > 0.05 and oz > 0.05 then
					table.insert(overlaps, string.format("DoorSwing %s vs %s", d.name, c.name))
				end
			end
		end
	end

	local allFloorsSeated = seatsPerFloor[1] >= 12
		and seatsPerFloor[2] >= 12
		and seatsPerFloor[3] >= 12
		and seatsPerFloor[4] >= 12
	local allStairsLit = stairLightFloors[1] and stairLightFloors[2] and stairLightFloors[3] and stairLightFloors[4]
	local ok = frontWavesFound == 0
		and rearWavesFound == 32
		and allFloorsSeated
		and allStairsLit
		and #overlaps == 0
		and #prompts == 4
	local totalSeats = seatsPerFloor[1] + seatsPerFloor[2] + seatsPerFloor[3] + seatsPerFloor[4]
	local summary = string.format(
		"BusStationHub: %d base parts + %d Doors (%d Wings) | %d StairLights | %d Seats (F1:%d, F2:%d, F3:%d, F4:%d) | %d Prompts (%s) | FrontWaves:%d RearWaves:%d | Overlaps:%d",
		#specs,
		#doorAssemblies,
		wingCount,
		stairLightCount,
		totalSeats,
		seatsPerFloor[1],
		seatsPerFloor[2],
		seatsPerFloor[3],
		seatsPerFloor[4],
		#prompts,
		table.concat(prompts, ","),
		frontWavesFound,
		rearWavesFound,
		#overlaps
	)
	return {
		ok = ok,
		partCount = #specs,
		doorCount = #doorAssemblies,
		doorWingCount = wingCount,
		stairLightCount = stairLightCount,
		seatsPerFloor = seatsPerFloor,
		prompts = prompts,
		frontWavesFound = frontWavesFound,
		rearWavesFound = rearWavesFound,
		overlaps = overlaps,
		summary = summary,
	}
end

return BusStationHubBuilder
