--!strict
-- Deterministic D03-MAP-02..08 Greybox Island Builder, Modular Highway/Junction Compiler & SAT Validator.
-- Dual-mode:
--   1. In Lune (`typeof(game) ~= "Instance"`): builds planar road graph (straight + circular curve/turn modules
--      + polygonal multi-way Junction models + Overpasses_2Tier + toggleable red RoadGuide overlays), checks
--      parity with src/shared/Config/MapConfig.luau, and runs full 2D SAT overlap & route continuity checks.
--   2. In Roblox Studio (`Edit` context via execute_luau): archives legacy `Workspace.BH_Route` into
--      `ServerStorage.BH_LegacyArchive`, builds `Workspace.Map`, and runs Studio OverlapParams/Raycast checks.

export type Rect2D = {
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
}

export type Pt2D = { number } -- { x, z }

export type SurfaceSignSpec = {
	face: "Front" | "Top" | "Back",
	text: string,
	bgRGB: { number }?,
	textRGB: { number }?,
	accentRGB: { number }?,
	canvasSize: { number }?,
}

export type BillboardSpec = {
	text: string,
	maxDistance: number?,
	offsetY: number?,
}

export type PartSpec = {
	name: string,
	folder: string,
	shapeKind: "Box" | "Wedge",
	partShape: ("Block" | "Ball" | "Cylinder")?,
	pos: { number },
	size: { number },
	rotDeg: { number }?,
	cframeMatrix: { number }?, -- optional 12-component CFrame.new(...) / CFrame.fromMatrix components
	colorRGB: { number },
	material: string,
	canCollide: boolean,
	canTouch: boolean?,
	canQuery: boolean?,
	castShadow: boolean?,
	transparency: number?,
	tags: { string }?,
	attributes: { [string]: any }?,
	labelText: string?,
	surfaceSign: SurfaceSignSpec?,
	billboard: BillboardSpec?,
	isPrimaryPart: boolean?,
	modelPivot: { number }?,
	reconcileNote: string?,
	polyXZ: { Pt2D }?, -- exact 2D XZ footprint for SAT overlap audit
	polyXY: { Pt2D }?, -- exact 2D XY side profile for overpass 3D ramp audit
	zRange: Pt2D?, -- { minZ, maxZ } for extruded XY parts
	yRange: Pt2D?, -- { minY, maxY } for Y-interval checks
	tierGroup: string?, -- e.g. "RoadSurface", "Overpass2Tier", "DistrictCollidable", "LandmarkDecor", "GuideOverlay", "IslandGround"
}

local Builder = {}

local function loadLabelRegistry(): any
	if typeof(game) == "Instance" then
		return require(
			game:GetService("ReplicatedStorage")
				:WaitForChild("Shared")
				:WaitForChild("Config")
				:WaitForChild("LabelRegistry")
		)
	end
	return require("../src/shared/Config/LabelRegistry")
end

local LabelRegistry = loadLabelRegistry()

local function loadUniversityCampusBuilder(): any?
	if typeof(game) == "Instance" then
		return nil
	end
	return require("./UniversityCampusBuilder")
end

local UniversityCampusBuilder = loadUniversityCampusBuilder()

local function loadJusticeExteriorBuilder(): any?
	if typeof(game) == "Instance" then
		return nil
	end
	return require("./JusticeExteriorBuilder")
end

local JusticeExteriorBuilder = loadJusticeExteriorBuilder()

local function loadEmbassyBuilder(): any?
	if typeof(game) == "Instance" then
		return nil
	end
	return require("./EmbassyBuilder")
end

local EmbassyBuilder = loadEmbassyBuilder()

local function loadAirportBuilder(): any?
	if typeof(game) == "Instance" then
		return nil
	end
	return require("./AirportBuilder")
end

local AirportBuilder = loadAirportBuilder()

local function loadMuseumBuilder(): any?
	if typeof(game) == "Instance" then
		return nil
	end
	return require("./MuseumBuilder")
end

local MuseumBuilder = loadMuseumBuilder()

local function loadHospitalBuilder(): any?
	if typeof(game) == "Instance" then
		return nil
	end
	return require("./HospitalBuilder")
end

local HospitalBuilder = loadHospitalBuilder()

local function loadParkBuilder(): any?
	if typeof(game) == "Instance" then
		return nil
	end
	return require("./ParkBuilder")
end

local ParkBuilder = loadParkBuilder()

-- Must stay synced with src/shared/Config/MapConfig.luau (verified by Lune audit below)
local W_MAIN = 34
local W_SEC = 28
local W_BLVD_4L = 56 -- 4 x 13-stud lanes (52 carriageway) + 2 x 2-stud curb gutter shoulders (MAP-10 proposal)
local ROAD_TOP_Y = 3.0
local ROAD_BOTTOM_Y = 2.5
local BRIDGE_BOTTOM_Y = 2.5
local SIDEWALK_TOP_Y = 3.45
local STADIUM_SIDEWALK_TOP_Y = 3.50
local MARKING_BOTTOM_Y = 3.005
local MARKING_TOP_Y = 3.058
local GUIDE_WIDTH = 3.8
local GUIDE_BOTTOM_Y = 3.07

local function rectsIntersect2D(a: Rect2D, b: Rect2D, eps: number?): boolean
	local e = eps or 1e-4
	return (a.minX < b.maxX - e) and (a.maxX > b.minX + e) and (a.minZ < b.maxZ - e) and (a.maxZ > b.minZ + e)
end

local function subtractRect2D(rect: Rect2D, cutter: Rect2D): { Rect2D }
	if not rectsIntersect2D(rect, cutter) then
		return { rect }
	end
	local out: { Rect2D } = {}
	local cx1 = math.max(rect.minX, cutter.minX)
	local cx2 = math.min(rect.maxX, cutter.maxX)
	local cz1 = math.max(rect.minZ, cutter.minZ)
	local cz2 = math.min(rect.maxZ, cutter.maxZ)

	if rect.minX < cx1 - 1e-4 then
		table.insert(out, { minX = rect.minX, maxX = cx1, minZ = rect.minZ, maxZ = rect.maxZ })
	end
	if cx2 < rect.maxX - 1e-4 then
		table.insert(out, { minX = cx2, maxX = rect.maxX, minZ = rect.minZ, maxZ = rect.maxZ })
	end
	if rect.minZ < cz1 - 1e-4 then
		table.insert(out, { minX = cx1, maxX = cx2, minZ = rect.minZ, maxZ = cz1 })
	end
	if cz2 < rect.maxZ - 1e-4 then
		table.insert(out, { minX = cx1, maxX = cx2, minZ = cz2, maxZ = rect.maxZ })
	end
	return out
end

local function subtractManyRects(initial: { Rect2D }, cutters: { Rect2D }): { Rect2D }
	local current = initial
	for _, cutter in cutters do
		local nextList: { Rect2D } = {}
		for _, r in current do
			for _, piece in subtractRect2D(r, cutter) do
				table.insert(nextList, piece)
			end
		end
		current = nextList
	end
	return current
end

local function polyAABB(poly: { Pt2D }): Rect2D
	local minX, maxX = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for _, p in poly do
		if p[1] < minX then
			minX = p[1]
		end
		if p[1] > maxX then
			maxX = p[1]
		end
		if p[2] < minZ then
			minZ = p[2]
		end
		if p[2] > maxZ then
			maxZ = p[2]
		end
	end
	return { minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }
end

local function polygonsIntersectSAT(a: { Pt2D }, b: { Pt2D }, eps: number?): boolean
	local tol = eps or 1e-2
	local function checkAxes(poly: { Pt2D }): boolean
		local n = #poly
		for i = 1, n do
			local p1 = poly[i]
			local p2 = poly[(i % n) + 1]
			local ex, ez = p2[1] - p1[1], p2[2] - p1[2]
			local len = math.sqrt(ex * ex + ez * ez)
			if len > 1e-6 then
				local nx, nz = -ez / len, ex / len
				local minA, maxA = math.huge, -math.huge
				for _, pt in a do
					local d = pt[1] * nx + pt[2] * nz
					if d < minA then
						minA = d
					end
					if d > maxA then
						maxA = d
					end
				end
				local minB, maxB = math.huge, -math.huge
				for _, pt in b do
					local d = pt[1] * nx + pt[2] * nz
					if d < minB then
						minB = d
					end
					if d > maxB then
						maxB = d
					end
				end
				if (maxA - minB) <= tol or (maxB - minA) <= tol then
					return false
				end
			end
		end
		return true
	end
	return checkAxes(a) and checkAxes(b)
end

local function pointInPoly2D(px: number, pz: number, poly: { Pt2D }, tol: number?): boolean
	local eps = tol or 1e-2
	local n = #poly
	-- Signed area orientation
	local area2 = 0
	for i = 1, n do
		local p1 = poly[i]
		local p2 = poly[(i % n) + 1]
		area2 += p1[1] * p2[2] - p2[1] * p1[2]
	end
	local signDir = if area2 >= 0 then 1 else -1
	for i = 1, n do
		local p1 = poly[i]
		local p2 = poly[(i % n) + 1]
		local ex, ez = p2[1] - p1[1], p2[2] - p1[2]
		local len = math.sqrt(ex * ex + ez * ez)
		if len > 1e-6 then
			local cross = ((px - p1[1]) * ez - (pz - p1[2]) * ex) / len
			if signDir * cross > eps then
				return false
			end
		end
	end
	return true
end

function Builder.generateLayout()
	local parts: { PartSpec } = {}

	type RectOpts = {
		isPrimaryPart: boolean?,
		modelPivot: { number }?,
		surfaceSign: SurfaceSignSpec?,
		billboard: BillboardSpec?,
		labelText: string?,
		reconcileNote: string?,
	}

	local function addRectPart(
		name: string,
		folder: string,
		r: Rect2D,
		bottomY: number,
		topY: number,
		colorRGB: { number },
		material: string,
		canCollide: boolean,
		transparency: number?,
		tags: { string }?,
		attributes: { [string]: any }?,
		tierGroup: string?,
		opts: RectOpts?
	)
		local sx = r.maxX - r.minX
		local sz = r.maxZ - r.minZ
		local sy = topY - bottomY
		if sx < 0.05 or sz < 0.05 or sy < 0.05 then
			return
		end
		local isGuide = tierGroup == "GuideOverlay"
		table.insert(parts, {
			name = name,
			folder = folder,
			shapeKind = "Box",
			pos = { (r.minX + r.maxX) * 0.5, (bottomY + topY) * 0.5, (r.minZ + r.maxZ) * 0.5 },
			size = { sx, sy, sz },
			colorRGB = colorRGB,
			material = material,
			canCollide = canCollide,
			canTouch = not isGuide,
			canQuery = not isGuide,
			castShadow = not isGuide,
			transparency = transparency,
			tags = tags,
			attributes = attributes,
			labelText = opts and opts.labelText or nil,
			surfaceSign = opts and opts.surfaceSign or nil,
			billboard = opts and opts.billboard or nil,
			isPrimaryPart = opts and opts.isPrimaryPart or nil,
			modelPivot = opts and opts.modelPivot or nil,
			reconcileNote = opts and opts.reconcileNote or nil,
			tierGroup = tierGroup,
			yRange = { bottomY, topY },
			zRange = { r.minZ, r.maxZ },
			polyXY = {
				{ r.minX, bottomY },
				{ r.maxX, bottomY },
				{ r.maxX, topY },
				{ r.minX, topY },
			},
			polyXZ = {
				{ r.minX, r.minZ },
				{ r.maxX, r.minZ },
				{ r.maxX, r.maxZ },
				{ r.minX, r.maxZ },
			},
		})
	end

	-- Emits a right-angled horizontal WedgePart triangle in XZ: right-angle at h, tips at p1 and p2
	local function addRightTriangleXZ(
		name: string,
		folder: string,
		h: Pt2D,
		p1: Pt2D,
		p2: Pt2D,
		bottomY: number,
		topY: number,
		colorRGB: { number },
		material: string,
		canCollide: boolean,
		transparency: number?,
		tags: { string }?,
		attributes: { [string]: any }?,
		tierGroup: string?
	)
		local e1x, e1z = p1[1] - h[1], p1[2] - h[2]
		local e2x, e2z = p2[1] - h[1], p2[2] - h[2]
		local len1 = math.sqrt(e1x * e1x + e1z * e1z)
		local len2 = math.sqrt(e2x * e2x + e2z * e2z)
		if len1 < 0.05 or len2 < 0.05 then
			return
		end
		local ux, uz = e1x / len1, e1z / len1
		local vx, vz = e2x / len2, e2z / len2
		assert(
			math.abs(ux * vx + uz * vz) < 1e-3,
			string.format("Non-orthogonal XZ wedge in %s (dot=%.6f)", name, ux * vx + uz * vz)
		)
		-- Ensure lookVec:Cross(upVec) == +Y, i.e., vz*ux - vx*uz > 0
		if (vz * ux - vx * uz) < 0 then
			ux, uz, vx, vz = vx, vz, ux, uz
			len1, len2 = len2, len1
		end
		local cx = h[1] + ux * (len1 * 0.5) + vx * (len2 * 0.5)
		local cz = h[2] + uz * (len1 * 0.5) + vz * (len2 * 0.5)
		local cy = (bottomY + topY) * 0.5
		-- Rotation matrix columns: Right = (0,1,0), Up = (ux,0,uz), Back = -Look = (-vx,0,-vz)
		local matrix12 = { cx, cy, cz, 0, ux, -vx, 1, 0, 0, 0, uz, -vz }
		table.insert(parts, {
			name = name,
			folder = folder,
			shapeKind = "Wedge",
			pos = { cx, cy, cz },
			size = { topY - bottomY, len1, len2 },
			cframeMatrix = matrix12,
			colorRGB = colorRGB,
			material = material,
			canCollide = canCollide,
			transparency = transparency,
			tags = tags,
			attributes = attributes,
			tierGroup = tierGroup,
			yRange = { bottomY, topY },
			polyXZ = { h, p1, p2 },
		})
	end

	-- Splits arbitrary non-degenerate 2D triangle (a, b, c) cleanly into 1-2 flush orthogonal WedgeParts.
	local function addTriangleXZ(
		baseName: string,
		folder: string,
		a: Pt2D,
		b: Pt2D,
		c: Pt2D,
		bottomY: number,
		topY: number,
		colorRGB: { number },
		material: string,
		canCollide: boolean,
		transparency: number?,
		tags: { string }?,
		attributes: { [string]: any }?,
		tierGroup: string?,
		avoidEdgeBC: boolean?
	)
		local dAB2 = (b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2
		local dBC2 = (c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2
		local dCA2 = (a[1] - c[1]) ^ 2 + (a[2] - c[2]) ^ 2
		local p, q, r = a, b, c
		if not avoidEdgeBC then
			if dBC2 >= dAB2 and dBC2 >= dCA2 then
				p, q, r = b, c, a
			elseif dCA2 >= dAB2 and dCA2 >= dBC2 then
				p, q, r = c, a, b
			end
		else
			-- Try a->b; fallback to longest edge if foot falls outside segment [p, q]
			local tAB = ((c[1] - a[1]) * (b[1] - a[1]) + (c[2] - a[2]) * (b[2] - a[2])) / math.max(1e-6, dAB2)
			if tAB <= 0.02 or tAB >= 0.98 then
				if dBC2 >= dAB2 and dBC2 >= dCA2 then
					p, q, r = b, c, a
				elseif dCA2 >= dAB2 and dCA2 >= dBC2 then
					p, q, r = c, a, b
				end
			end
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
			addRightTriangleXZ(
				baseName,
				folder,
				h,
				q,
				r,
				bottomY,
				topY,
				colorRGB,
				material,
				canCollide,
				transparency,
				tags,
				attributes,
				tierGroup
			)
		elseif dHQ < 1e-4 then
			addRightTriangleXZ(
				baseName,
				folder,
				h,
				p,
				r,
				bottomY,
				topY,
				colorRGB,
				material,
				canCollide,
				transparency,
				tags,
				attributes,
				tierGroup
			)
		else
			addRightTriangleXZ(
				baseName .. "_A",
				folder,
				h,
				p,
				r,
				bottomY,
				topY,
				colorRGB,
				material,
				canCollide,
				transparency,
				tags,
				attributes,
				tierGroup
			)
			addRightTriangleXZ(
				baseName .. "_B",
				folder,
				h,
				q,
				r,
				bottomY,
				topY,
				colorRGB,
				material,
				canCollide,
				transparency,
				tags,
				attributes,
				tierGroup
			)
		end
	end

	-- Emits a right-angled vertical WedgePart triangle in XY extruded along Z (for zero-overlap overpass ramps)
	local function addRightTriangleXY(
		name: string,
		folder: string,
		h: Pt2D,
		p1: Pt2D,
		p2: Pt2D,
		minZ: number,
		maxZ: number,
		colorRGB: { number },
		material: string,
		canCollide: boolean,
		tags: { string }?,
		tierGroup: string?
	)
		local e1x, e1y = p1[1] - h[1], p1[2] - h[2]
		local e2x, e2y = p2[1] - h[1], p2[2] - h[2]
		local len1 = math.sqrt(e1x * e1x + e1y * e1y)
		local len2 = math.sqrt(e2x * e2x + e2y * e2y)
		if len1 < 0.05 or len2 < 0.05 then
			return
		end
		local ux, uy = e1x / len1, e1y / len1
		local vx, vy = e2x / len2, e2y / len2
		assert(
			math.abs(ux * vx + uy * vy) < 1e-3,
			string.format("Non-orthogonal XY wedge in %s (dot=%.6f)", name, ux * vx + uy * vy)
		)
		-- World Right (+X_local) = (0,0,1) => Up x Back = vx*uy - vy*ux > 0
		if (vx * uy - vy * ux) < 0 then
			ux, uy, vx, vy = vx, vy, ux, uy
			len1, len2 = len2, len1
		end
		local cx = h[1] + ux * (len1 * 0.5) + vx * (len2 * 0.5)
		local cy = h[2] + uy * (len1 * 0.5) + vy * (len2 * 0.5)
		local cz = (minZ + maxZ) * 0.5
		local depthZ = maxZ - minZ
		local matrix12 = { cx, cy, cz, 0, ux, -vx, 0, uy, -vy, 1, 0, 0 }
		local minX = math.min(h[1], p1[1], p2[1])
		local maxX = math.max(h[1], p1[1], p2[1])
		local minY = math.min(h[2], p1[2], p2[2])
		local maxY = math.max(h[2], p1[2], p2[2])
		table.insert(parts, {
			name = name,
			folder = folder,
			shapeKind = "Wedge",
			pos = { cx, cy, cz },
			size = { depthZ, len1, len2 },
			cframeMatrix = matrix12,
			colorRGB = colorRGB,
			material = material,
			canCollide = canCollide,
			tags = tags,
			tierGroup = tierGroup,
			polyXY = { h, p1, p2 },
			zRange = { minZ, maxZ },
			yRange = { minY, maxY },
			polyXZ = {
				{ minX, minZ },
				{ maxX, minZ },
				{ maxX, maxZ },
				{ minX, maxZ },
			},
		})
	end

	local function addTriangleXY(
		baseName: string,
		folder: string,
		a: Pt2D,
		b: Pt2D,
		c: Pt2D,
		minZ: number,
		maxZ: number,
		colorRGB: { number },
		material: string,
		canCollide: boolean,
		tags: { string }?,
		tierGroup: string?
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
		local pqx, pqy = q[1] - p[1], q[2] - p[2]
		local len2 = pqx * pqx + pqy * pqy
		if len2 < 1e-4 then
			return
		end
		local t = ((r[1] - p[1]) * pqx + (r[2] - p[2]) * pqy) / len2
		local h: Pt2D = { p[1] + pqx * t, p[2] + pqy * t }
		local dHP = math.sqrt((p[1] - h[1]) ^ 2 + (p[2] - h[2]) ^ 2)
		local dHQ = math.sqrt((q[1] - h[1]) ^ 2 + (q[2] - h[2]) ^ 2)
		if dHP < 1e-4 then
			addRightTriangleXY(baseName, folder, h, q, r, minZ, maxZ, colorRGB, material, canCollide, tags, tierGroup)
		elseif dHQ < 1e-4 then
			addRightTriangleXY(baseName, folder, h, p, r, minZ, maxZ, colorRGB, material, canCollide, tags, tierGroup)
		else
			addRightTriangleXY(
				baseName .. "_A",
				folder,
				h,
				p,
				r,
				minZ,
				maxZ,
				colorRGB,
				material,
				canCollide,
				tags,
				tierGroup
			)
			addRightTriangleXY(
				baseName .. "_B",
				folder,
				h,
				q,
				r,
				minZ,
				maxZ,
				colorRGB,
				material,
				canCollide,
				tags,
				tierGroup
			)
		end
	end

	-- Emits a rotated flat rectangle from start pt A to end pt B of given width
	local function addOrientedStripXZ(
		name: string,
		folder: string,
		ax: number,
		az: number,
		bx: number,
		bz: number,
		width: number,
		bottomY: number,
		topY: number,
		colorRGB: { number },
		material: string,
		canCollide: boolean,
		transparency: number?,
		tags: { string }?,
		attributes: { [string]: any }?,
		tierGroup: string?
	)
		local dx, dz = bx - ax, bz - az
		local len = math.sqrt(dx * dx + dz * dz)
		if len < 0.05 then
			return
		end
		local ux, uz = dx / len, dz / len -- forward (-Z of local part)
		local nx, nz = -uz, ux -- CCW perpendicular
		local cx, cz = (ax + bx) * 0.5, (az + bz) * 0.5
		local cy = (bottomY + topY) * 0.5
		local hw = width * 0.5
		local matrix12 = { cx, cy, cz, nx, 0, -ux, 0, 1, 0, nz, 0, -uz }
		local isGuide = tierGroup == "GuideOverlay"
		table.insert(parts, {
			name = name,
			folder = folder,
			shapeKind = "Box",
			pos = { cx, cy, cz },
			size = { width, topY - bottomY, len },
			cframeMatrix = matrix12,
			colorRGB = colorRGB,
			material = material,
			canCollide = canCollide,
			canTouch = not isGuide,
			canQuery = not isGuide,
			castShadow = not isGuide,
			transparency = transparency,
			tags = tags,
			attributes = attributes,
			tierGroup = tierGroup,
			yRange = { bottomY, topY },
			polyXZ = {
				{ ax - nx * hw, az - nz * hw },
				{ ax + nx * hw, az + nz * hw },
				{ bx + nx * hw, bz + nz * hw },
				{ bx - nx * hw, bz - nz * hw },
			},
		})
	end

	-- =========================================================================
	-- 1. OCEAN, SEABED & PERIMETER GUARD BOUNDARY (D03-MAP-02)
	-- =========================================================================
	local worldMinX, worldMaxX = -1300, 1300
	local worldMinZ, worldMaxZ = -1000, 1200

	addRectPart(
		"SeaBed_SafetyFloor",
		"Water",
		{ minX = worldMinX, maxX = worldMaxX, minZ = worldMinZ, maxZ = worldMaxZ },
		-3.0,
		-1.5,
		{ 32, 54, 72 },
		"Sand",
		true,
		0,
		{ "BH_WaterBed" }
	)

	local wallSpecs = {
		{ "Boundary_North", { minX = worldMinX, maxX = worldMaxX, minZ = worldMinZ - 20, maxZ = worldMinZ } },
		{ "Boundary_South", { minX = worldMinX, maxX = worldMaxX, minZ = worldMaxZ, maxZ = worldMaxZ + 20 } },
		{ "Boundary_West", { minX = worldMinX - 20, maxX = worldMinX, minZ = worldMinZ, maxZ = worldMaxZ } },
		{ "Boundary_East", { minX = worldMaxX, maxX = worldMaxX + 20, minZ = worldMinZ, maxZ = worldMaxZ } },
	}
	for _, w in wallSpecs do
		addRectPart(w[1], "Water", w[2], -3.0, 45.0, { 80, 120, 160 }, "ForceField", true, 1.0, { "BH_WorldBound" })
	end

	-- =========================================================================
	-- 2. INTERNAL YELLOW WATERWAY (nước) & MAIN ISLAND SILHOUETTE (JPG-faithful)
	-- =========================================================================
	local waterChannels: { { name: string, rect: Rect2D } } = {
		-- NW river estuary wrapping OUTSIDE the red oval Stadium loop
		{ name = "River_NW_Inlet", rect = { minX = -680, maxX = -535, minZ = -630, maxZ = -430 } },
		{ name = "River_Stadium_North", rect = { minX = -535, maxX = -212, minZ = -434, maxZ = -402 } },
		{ name = "River_Stadium_West", rect = { minX = -536, maxX = -502, minZ = -402, maxZ = -228 } },
		{ name = "River_Stadium_South", rect = { minX = -502, maxX = -212, minZ = -252, maxZ = -228 } },
		{ name = "River_Stadium_East", rect = { minX = -248, maxX = -212, minZ = -402, maxZ = -252 } },
		{ name = "River_Sports_Fork", rect = { minX = -175, maxX = 24, minZ = -342, maxZ = -316 } },
		{ name = "River_Pond_Feed", rect = { minX = -320, maxX = -244, minZ = -228, maxZ = -70 } },
		{ name = "Pond_WestCentral", rect = { minX = -335, maxX = -225, minZ = -70, maxZ = 45 } },
		{ name = "River_South_Outlet", rect = { minX = -332, maxX = -245, minZ = 45, maxZ = 455 } },
	}

	local mainIslandBase: { Rect2D } = {
		{ minX = -890, maxX = 890, minZ = -630, maxZ = 445 },
	}
	-- Coastline cutouts faithfully matching the octagonal / East-tapered JPG silhouette
	local islandCutouts: { Rect2D } = {
		{ minX = -890, maxX = -610, minZ = -630, maxZ = -430 },
		{ minX = -890, maxX = -825, minZ = -430, maxZ = 20 },
		{ minX = 635, maxX = 890, minZ = -630, maxZ = -450 },
		{ minX = 720, maxX = 890, minZ = -450, maxZ = -245 },
		{ minX = 805, maxX = 890, minZ = -245, maxZ = -135 },
		-- SE coastal taper outside diagonal East Park Highway ((845, 70) -> (565, 395))
		{ minX = 825, maxX = 890, minZ = 140, maxZ = 445 },
		{ minX = 740, maxX = 825, minZ = 240, maxZ = 445 },
		{ minX = 650, maxX = 740, minZ = 345, maxZ = 445 },
		-- SW harbor water bays around Cảng wharf & piers
		{ minX = -890, maxX = -736, minZ = 228, maxZ = 340 },
		{ minX = -890, maxX = -785, minZ = 340, maxZ = 445 },
	}
	for _, wc in waterChannels do
		table.insert(islandCutouts, wc.rect)
	end

	local dryIslandRects = subtractManyRects(mainIslandBase, islandCutouts)
	local airportIslandRects: { { name: string, rect: Rect2D } } = {
		{ name = "Island_Airport_Base", rect = { minX = -720, maxX = 560, minZ = 570, maxZ = 835 } },
		{ name = "Island_Airport_2_Neck", rect = { minX = -330, maxX = 120, minZ = 895, maxZ = 965 } },
		{ name = "Island_Airport_2_Main", rect = { minX = -780, maxX = 660, minZ = 965, maxZ = 1135 } },
	}

	for idx, r in dryIslandRects do
		addRectPart(
			string.format("Island_Base_%02d", idx),
			"Island",
			r,
			0.6,
			2.5,
			{ 102, 148, 86 },
			"Grass",
			true,
			0,
			{ "BH_Terrain", "BH_Island" },
			nil,
			"IslandGround"
		)
	end
	for _, ai in airportIslandRects do
		addRectPart(
			ai.name,
			"Island",
			ai.rect,
			0.6,
			2.5,
			{ 122, 132, 118 },
			"Grass",
			true,
			0,
			{ "BH_Terrain", "BH_AirportIsland" },
			nil,
			"IslandGround"
		)
	end

	local allLandForWaterCut: { Rect2D } = {}
	for _, r in dryIslandRects do
		table.insert(allLandForWaterCut, r)
	end
	for _, ai in airportIslandRects do
		table.insert(allLandForWaterCut, ai.rect)
	end

	local oceanRects = subtractManyRects({
		{ minX = worldMinX, maxX = worldMaxX, minZ = worldMinZ, maxZ = worldMaxZ },
	}, allLandForWaterCut)

	for idx, r in oceanRects do
		addRectPart(
			string.format("Ocean_Water_%02d", idx),
			"Water",
			r,
			0.05,
			0.6,
			{ 46, 116, 168 },
			"Glass",
			false,
			0.25,
			{ "BH_Water", "BH_Ocean" }
		)
	end

	local greenSpaces: { { name: string, rect: Rect2D } } = {
		{ name = "GreenSpace_WestCenter_1", rect = { minX = -530, maxX = -480, minZ = -45, maxZ = 70 } },
		{ name = "GreenSpace_WestCenter_2", rect = { minX = -242, maxX = -214, minZ = -65, maxZ = 65 } },
	}
	for _, gs in greenSpaces do
		addRectPart(
			gs.name,
			"Island",
			gs.rect,
			2.5,
			2.65,
			{ 74, 138, 66 },
			"Grass",
			true,
			0,
			{ "BH_GreenSpace" },
			nil,
			"IslandGround"
		)
	end

	-- =========================================================================
	-- 3. MODULAR HIGHWAY GRAPH: STRAIGHTS + CURVE/TURN MODULES + JUNCTIONS
	-- =========================================================================
	local nodes: { [string]: Pt2D } = {
		-- NW Military Corner Curve & Stadium Perimeter
		NW_Corner_W = { -560, -390 },
		NW_Corner_N = { -495, -455 },
		-- Stadium Rounded Oval (4 cardinal tangent connectors + 4 inner corner tangent points)
		Stm_N_Jct = { -365, -455 },
		Stm_W_Jct = { -560, -325 },
		Stm_E_Jct = { -195, -325 },
		Stm_S_Jct = { -365, -210 },
		Stm_Ring_N1 = { -430, -375 },
		Stm_Ring_N_Mid = { -365, -375 },
		Stm_Ring_N2 = { -300, -375 },
		Stm_Ring_W1 = { -460, -345 },
		Stm_Ring_W_Mid = { -460, -325 },
		Stm_Ring_W2 = { -460, -305 },
		Stm_Ring_S1 = { -430, -275 },
		Stm_Ring_S_Mid = { -365, -275 },
		Stm_Ring_S2 = { -300, -275 },
		Stm_Ring_E1 = { -270, -345 },
		Stm_Ring_E_Mid = { -270, -325 },
		Stm_Ring_E2 = { -270, -305 },

		-- North Beltway & NE Tháp / Data Center + East Bulge
		North_SportW = { -195, -455 },
		North_SportE = { 38, -455 },
		North_MetroE = { 435, -455 },
		NE_DataN_End = { 590, -455 },
		NE_DataE_Top = { 625, -420 },
		NE_DataE_Mid1 = { 625, -388 },
		NE_Data_BulgeN = { 665, -388 },
		NE_Data_BulgeS = { 665, -305 },
		NE_Data_SE = { 625, -305 },

		-- Sports Urban / Museum / University East-West Spine
		Mid_Sport_W = { -195, -210 },
		Mid_Sport_Med = { -60, -210 },
		Uni_NW = { 38, -305 },
		Uni_NE = { 435, -305 },
		Park_W_MidN = { 550, -305 },

		-- East Curved Outer Parkway (wrapping Khuôn Viên Công Viên Bắc & Nam)
		East_Apex_N = { 845, -90 },
		East_Apex_Cross = { 845, -20 },
		East_Apex_S = { 845, 85 },
		Park_W_Cross = { 550, -20 },
		Metro_E_Cross = { 435, -20 },

		-- Metropolitan Perimeter & Internal Spine + SE Diagonal Park Join
		Center_W_North = { -365, -105 },
		Pond_NE = { -195, -105 },
		Metro_NW = { -60, -105 },
		Metro_Sport_S = { 38, -105 },
		Metro_Center_N = { 190, -105 },
		Metro_NE = { 435, -105 },
		Park_W_105 = { 550, -105 },
		Metro_W_Mid = { -60, 140 },
		Metro_Center_Mid = { 190, 140 },
		Metro_E_Mid = { 435, 140 },

		-- West-Central (Industrial, Cơ Quan, Ngoại Giao Đoàn, Bệnh Viện 1/2, Pond Loop)
		West_Ind_S = { -560, 10 },
		Cang_NW = { -712, 10 },
		West_Pond_NW = { -560, -210 },
		West_Pond_SW = { -560, 95 },
		Depot_N = { -495, 95 },
		Pond_SW = { -365, 95 },
		Pond_SE = { -195, 95 },
		Hospital2_S = { -60, 95 },

		-- Cảng Grid, SW Coastal Link, Nhà Thờ Đức Bà, Depot South & Highway_South
		Cang_Mid_W = { -712, 210 },
		Cang_Mid_E = { -560, 210 },
		Depot_Mid = { -495, 210 },
		Cang_SW_Corner = { -712, 345 },
		Cang_South_Grid = { -660, 395 },
		West_South = { -560, 395 },
		Depot_South = { -495, 395 },
		Church_W_South = { -195, 395 },
		Metro_SW_South = { 65, 395 },
		Airport_Jct = { 190, 395 },
		Metro_SE_South = { 435, 395 },
		Park_SE_South = { 565, 395 },

		-- Sân Bay South Causeway & Terminal Loop
		Air_Loop_NW = { 190, 595 },
		Air_Loop_NE = { 315, 595 },
		Air_Loop_SW = { 190, 695 },
		Air_Loop_SE = { 315, 695 },
	}

	type EdgeDef = {
		a: string,
		b: string,
		width: number,
		tier: "Primary" | "Secondary",
		isBridge: boolean?,
	}

	local straightEdges: { EdgeDef } = {
		-- NW & North Primary Highway
		{ a = "NW_Corner_N", b = "Stm_N_Jct", width = W_MAIN, tier = "Primary" },
		{ a = "Stm_N_Jct", b = "North_SportW", width = W_MAIN, tier = "Primary" },
		{ a = "North_SportW", b = "North_SportE", width = W_MAIN, tier = "Primary" },
		{ a = "North_SportE", b = "North_MetroE", width = W_MAIN, tier = "Primary" },
		{ a = "North_MetroE", b = "NE_DataN_End", width = W_MAIN, tier = "Primary" },

		-- NE Data Center East Vertical + D-Ear Bulge tangents
		{ a = "NE_DataE_Top", b = "NE_DataE_Mid1", width = W_MAIN, tier = "Primary" },
		{ a = "NE_DataE_Mid1", b = "NE_Data_SE", width = W_MAIN, tier = "Primary" },
		{ a = "NE_DataE_Mid1", b = "NE_Data_BulgeN", width = W_SEC, tier = "Secondary" },
		{ a = "NE_Data_SE", b = "NE_Data_BulgeS", width = W_SEC, tier = "Secondary" },

		-- East Curved Outer Parkway (diagonals into East Apex + South SE Park)
		{ a = "NE_Data_SE", b = "East_Apex_N", width = W_MAIN, tier = "Primary" },
		{ a = "East_Apex_N", b = "East_Apex_Cross", width = W_MAIN, tier = "Primary" },
		{ a = "East_Apex_Cross", b = "East_Apex_S", width = W_MAIN, tier = "Primary" },
		{ a = "East_Apex_S", b = "Park_SE_South", width = W_MAIN, tier = "Primary" },

		-- South Primary Beltway & SW Harbor Curve + Bridges
		-- Widened 4-lane Boulevard through Metropolitan South frontage (MAP-10: sufficient land >= 68 studs ROW for junctions & sidewalks)
		{ a = "Park_SE_South", b = "Metro_SE_South", width = W_MAIN, tier = "Primary" },
		{ a = "Metro_SE_South", b = "Airport_Jct", width = W_BLVD_4L, tier = "Primary" },
		{ a = "Airport_Jct", b = "Metro_SW_South", width = W_BLVD_4L, tier = "Primary" },
		{ a = "Metro_SW_South", b = "Church_W_South", width = W_MAIN, tier = "Primary" },
		{ a = "Church_W_South", b = "Depot_South", width = W_MAIN, tier = "Primary", isBridge = true }, -- Crosses River_South_Outlet
		{ a = "Depot_South", b = "West_South", width = W_MAIN, tier = "Primary" },
		{ a = "West_South", b = "Cang_South_Grid", width = W_MAIN, tier = "Primary" },
		{ a = "Cang_South_Grid", b = "Cang_SW_Corner", width = W_SEC, tier = "Secondary" },

		-- West Primary Spine (Industrial / Cảng / Depot)
		{ a = "NW_Corner_W", b = "Stm_W_Jct", width = W_MAIN, tier = "Primary" },
		{ a = "Stm_W_Jct", b = "West_Pond_NW", width = W_MAIN, tier = "Primary" },
		{ a = "West_Pond_NW", b = "West_Ind_S", width = W_MAIN, tier = "Primary" },
		{ a = "West_Ind_S", b = "West_Pond_SW", width = W_MAIN, tier = "Primary" },
		{ a = "West_Pond_SW", b = "Cang_Mid_E", width = W_MAIN, tier = "Primary" },
		{ a = "Cang_Mid_E", b = "West_South", width = W_MAIN, tier = "Primary" },

		-- Sân Bay Causeway & Terminal Turnaround Loop
		{ a = "Airport_Jct", b = "Air_Loop_NW", width = W_MAIN, tier = "Primary", isBridge = true }, -- Ocean strait bridge
		{ a = "Air_Loop_NW", b = "Air_Loop_SW", width = W_MAIN, tier = "Primary" },
		{ a = "Air_Loop_SW", b = "Air_Loop_SE", width = W_MAIN, tier = "Primary" },
		{ a = "Air_Loop_SE", b = "Air_Loop_NE", width = W_MAIN, tier = "Primary" },
		{ a = "Air_Loop_NE", b = "Air_Loop_NW", width = W_MAIN, tier = "Primary" },

		-- Stadium Inner Rounded Loop + 4 Cardinal Bridges over Yellow River Ring
		{ a = "Stm_Ring_N1", b = "Stm_Ring_N_Mid", width = W_SEC, tier = "Secondary" },
		{ a = "Stm_Ring_N_Mid", b = "Stm_Ring_N2", width = W_SEC, tier = "Secondary" },
		{ a = "Stm_Ring_S1", b = "Stm_Ring_S_Mid", width = W_SEC, tier = "Secondary" },
		{ a = "Stm_Ring_S_Mid", b = "Stm_Ring_S2", width = W_SEC, tier = "Secondary" },
		{ a = "Stm_Ring_W1", b = "Stm_Ring_W_Mid", width = W_SEC, tier = "Secondary" },
		{ a = "Stm_Ring_W_Mid", b = "Stm_Ring_W2", width = W_SEC, tier = "Secondary" },
		{ a = "Stm_Ring_E1", b = "Stm_Ring_E_Mid", width = W_SEC, tier = "Secondary" },
		{ a = "Stm_Ring_E_Mid", b = "Stm_Ring_E2", width = W_SEC, tier = "Secondary" },
		{ a = "Stm_Ring_N_Mid", b = "Stm_N_Jct", width = W_SEC, tier = "Secondary", isBridge = true },
		{ a = "Stm_Ring_W_Mid", b = "Stm_W_Jct", width = W_SEC, tier = "Secondary", isBridge = true },
		{ a = "Stm_Ring_E_Mid", b = "Stm_E_Jct", width = W_SEC, tier = "Secondary", isBridge = true },
		{ a = "Stm_Ring_S_Mid", b = "Stm_S_Jct", width = W_SEC, tier = "Secondary", isBridge = true },

		-- Cảng Harbor Network & Depot Links (Cảng <-> West/Center)
		{ a = "West_Ind_S", b = "Cang_NW", width = W_SEC, tier = "Secondary" },
		{ a = "Cang_NW", b = "Cang_Mid_W", width = W_SEC, tier = "Secondary" },
		{ a = "Cang_Mid_W", b = "Cang_SW_Corner", width = W_SEC, tier = "Secondary" },
		{ a = "Cang_Mid_W", b = "Cang_Mid_E", width = W_SEC, tier = "Secondary" },
		{ a = "Cang_Mid_E", b = "Depot_Mid", width = W_SEC, tier = "Secondary" },
		{ a = "Depot_N", b = "Depot_Mid", width = W_SEC, tier = "Secondary" },
		{ a = "Depot_Mid", b = "Depot_South", width = W_SEC, tier = "Secondary" },

		-- West-Central Cross Links & Yellow Pond Bridges
		{ a = "West_Pond_NW", b = "Stm_S_Jct", width = W_MAIN, tier = "Secondary" },
		{ a = "Stm_S_Jct", b = "Mid_Sport_W", width = W_MAIN, tier = "Secondary" },
		{ a = "Mid_Sport_W", b = "Mid_Sport_Med", width = W_MAIN, tier = "Secondary" },
		{ a = "North_SportW", b = "Stm_E_Jct", width = W_SEC, tier = "Secondary" },
		{ a = "Stm_E_Jct", b = "Mid_Sport_W", width = W_SEC, tier = "Secondary" },
		{ a = "Mid_Sport_W", b = "Pond_NE", width = W_SEC, tier = "Secondary" },
		{ a = "Pond_NE", b = "Pond_SE", width = W_SEC, tier = "Secondary" },
		{ a = "Pond_SE", b = "Church_W_South", width = W_SEC, tier = "Secondary" },
		{ a = "Center_W_North", b = "Pond_NE", width = W_MAIN, tier = "Secondary", isBridge = true }, -- Crosses River_Pond_Feed
		{ a = "Center_W_North", b = "Pond_SW", width = W_SEC, tier = "Secondary" },
		{ a = "West_Pond_SW", b = "Depot_N", width = W_SEC, tier = "Secondary" },
		{ a = "Depot_N", b = "Pond_SW", width = W_SEC, tier = "Secondary" },
		{ a = "Pond_SW", b = "Pond_SE", width = W_SEC, tier = "Secondary", isBridge = true }, -- Crosses River_South_Outlet
		{ a = "Pond_SE", b = "Hospital2_S", width = W_SEC, tier = "Secondary" },

		-- Metropolitan Diagonal SW Border (Chamfer next to Nhà Thờ Đức Bà) & Inner/East Grid
		{ a = "Mid_Sport_Med", b = "Metro_NW", width = W_MAIN, tier = "Secondary" },
		{ a = "Metro_NW", b = "Hospital2_S", width = W_MAIN, tier = "Secondary" },
		{ a = "Hospital2_S", b = "Metro_W_Mid", width = W_MAIN, tier = "Primary" },
	}

	-- Append remaining Diagonal Metropolitan + Center + East Grid edges cleanly
	local extraEdges: { EdgeDef } = {
		{ a = "Metro_W_Mid", b = "Metro_SW_South", width = W_MAIN, tier = "Primary" }, -- Chamfered SW diagonal along Metropolitan!
		{ a = "Metro_NW", b = "Metro_Sport_S", width = W_MAIN, tier = "Secondary" },
		{ a = "Metro_Sport_S", b = "Metro_NE", width = W_MAIN, tier = "Secondary" }, -- spans straight across Center_N!
		{ a = "Pond_NE", b = "Metro_NW", width = W_MAIN, tier = "Secondary" },

		{ a = "North_SportE", b = "Uni_NW", width = W_SEC, tier = "Secondary" },
		{ a = "Uni_NW", b = "Metro_Sport_S", width = W_SEC, tier = "Secondary" },
		{ a = "Uni_NW", b = "Uni_NE", width = W_SEC, tier = "Secondary", isBridge = false },
		{ a = "North_MetroE", b = "Uni_NE", width = W_MAIN, tier = "Secondary" },
		{ a = "Uni_NE", b = "Metro_NE", width = W_MAIN, tier = "Secondary" },
		{ a = "Metro_NE", b = "Metro_E_Cross", width = W_MAIN, tier = "Secondary" },
		{ a = "Metro_E_Cross", b = "Metro_E_Mid", width = W_MAIN, tier = "Secondary" },
		{ a = "Metro_E_Mid", b = "Metro_SE_South", width = W_MAIN, tier = "Secondary" },

		{ a = "Metro_W_Mid", b = "Metro_Center_Mid", width = W_SEC, tier = "Secondary" },
		{ a = "Metro_Center_Mid", b = "Metro_E_Mid", width = W_SEC, tier = "Secondary" },
		{ a = "Metro_Center_N", b = "Metro_Center_Mid", width = W_MAIN, tier = "Secondary" },
		{ a = "Metro_Center_Mid", b = "Airport_Jct", width = W_MAIN, tier = "Secondary" },

		-- East Park Divider & Cross Connectors
		{ a = "Uni_NE", b = "Park_W_MidN", width = W_SEC, tier = "Secondary" },
		{ a = "Park_W_MidN", b = "NE_Data_SE", width = W_SEC, tier = "Secondary" },
		{ a = "Park_W_MidN", b = "Park_W_105", width = W_SEC, tier = "Secondary" },
		{ a = "Metro_NE", b = "Park_W_105", width = W_SEC, tier = "Secondary" },
		{ a = "Park_W_105", b = "Park_W_Cross", width = W_SEC, tier = "Secondary" },
		{ a = "Metro_E_Cross", b = "Park_W_Cross", width = W_SEC, tier = "Secondary" },
		{ a = "Park_W_Cross", b = "East_Apex_Cross", width = W_SEC, tier = "Secondary" },
		{ a = "Park_W_Cross", b = "Park_SE_South", width = W_SEC, tier = "Secondary" },
	}
	-- Notice Metro_Sport_S (38, -105) -> Metro_NE (435, -105) passes through Metro_Center_N (190, -105)!
	-- Split that edge cleanly at Metro_Center_N so every Junction is a graph vertex with 0 collinear crossing!
	for _, ee in extraEdges do
		if ee.a == "Metro_Sport_S" and ee.b == "Metro_NE" then
			table.insert(
				straightEdges,
				{ a = "Metro_Sport_S", b = "Metro_Center_N", width = W_MAIN, tier = "Secondary" }
			)
			table.insert(straightEdges, { a = "Metro_Center_N", b = "Metro_NE", width = W_MAIN, tier = "Secondary" })
		else
			table.insert(straightEdges, ee)
		end
	end

	-- Circular Curve / Turn Modules (zero overlap, flush radial WedgePart + Box slices!)
	type ArcDef = {
		a: string,
		b: string,
		cx: number,
		cz: number,
		radius: number,
		startDeg: number,
		endDeg: number,
		slices: number,
		width: number,
		tier: "Primary" | "Secondary",
		note: string,
	}

	local arcModules: { ArcDef } = {
		-- 1. NW Corner Curve around Sân Vận Động / below Khu Quân Sự
		{
			a = "NW_Corner_W",
			b = "NW_Corner_N",
			cx = -495,
			cz = -390,
			radius = 65,
			startDeg = 180,
			endDeg = 270,
			slices = 6,
			width = W_MAIN,
			tier = "Primary",
			note = "NW_Beltway_Turn_90",
		},
		-- 2. NE Data Center Outer 90-deg Turn under Tháp
		{
			a = "NE_DataN_End",
			b = "NE_DataE_Top",
			cx = 590,
			cz = -420,
			radius = 35,
			startDeg = 270,
			endDeg = 360,
			slices = 6,
			width = W_MAIN,
			tier = "Primary",
			note = "NE_DataCenter_Turn_90",
		},
		-- 3. NE Data Center East D-Ear Loop (180-deg curve East of Data Center)
		{
			a = "NE_Data_BulgeN",
			b = "NE_Data_BulgeS",
			cx = 665,
			cz = -346.5,
			radius = 41.5,
			startDeg = -90,
			endDeg = 90,
			slices = 12,
			width = W_SEC,
			tier = "Secondary",
			note = "NE_DataCenter_EastEar_180",
		},
		-- 4..7. Stadium Inner Oval 4 Quarter-Turn Curve Modules
		{
			a = "Stm_Ring_N1",
			b = "Stm_Ring_W1",
			cx = -430,
			cz = -345,
			radius = 30,
			startDeg = 270,
			endDeg = 180,
			slices = 6,
			width = W_SEC,
			tier = "Secondary",
			note = "Stadium_Oval_NW_90",
		},
		{
			a = "Stm_Ring_W2",
			b = "Stm_Ring_S1",
			cx = -430,
			cz = -305,
			radius = 30,
			startDeg = 180,
			endDeg = 90,
			slices = 6,
			width = W_SEC,
			tier = "Secondary",
			note = "Stadium_Oval_SW_90",
		},
		{
			a = "Stm_Ring_S2",
			b = "Stm_Ring_E2",
			cx = -300,
			cz = -305,
			radius = 30,
			startDeg = 90,
			endDeg = 0,
			slices = 6,
			width = W_SEC,
			tier = "Secondary",
			note = "Stadium_Oval_SE_90",
		},
		{
			a = "Stm_Ring_E1",
			b = "Stm_Ring_N2",
			cx = -300,
			cz = -345,
			radius = 30,
			startDeg = 360,
			endDeg = 270,
			slices = 6,
			width = W_SEC,
			tier = "Secondary",
			note = "Stadium_Oval_NE_90",
		},
	}

	-- Compute graph adjacency for straight edges to trim ends cleanly into Junction polygons
	type IncidentEdge = {
		edgeIdx: number,
		otherId: string,
		angle: number,
		dirX: number,
		dirZ: number,
		halfW: number,
		setback: number,
	}
	local nodeIncidents: { [string]: { IncidentEdge } } = {}
	for k in nodes do
		nodeIncidents[k] = {}
	end
	for idx, e in straightEdges do
		local pa, pb = nodes[e.a], nodes[e.b]
		local dx, dz = pb[1] - pa[1], pb[2] - pa[2]
		local len = math.sqrt(dx * dx + dz * dz)
		assert(len > 1, "Zero-length edge: " .. e.a .. " -> " .. e.b)
		local ux, uz = dx / len, dz / len
		table.insert(nodeIncidents[e.a], {
			edgeIdx = idx,
			otherId = e.b,
			angle = math.atan2(uz, ux),
			dirX = ux,
			dirZ = uz,
			halfW = e.width * 0.5,
			setback = 0,
		})
		table.insert(nodeIncidents[e.b], {
			edgeIdx = idx,
			otherId = e.a,
			angle = math.atan2(-uz, -ux),
			dirX = -ux,
			dirZ = -uz,
			halfW = e.width * 0.5,
			setback = 0,
		})
	end

	-- Tangent Curve seam nodes ONLY have 1 straight edge + 1 arc edge (degree == 1 in straightEdges!) -> setback = 0!
	local trimA: { number } = table.create(#straightEdges, 0)
	local trimB: { number } = table.create(#straightEdges, 0)

	local segCounter = 0
	local jctCounter = 0
	local guideCounter = 0

	local function nextSegName(): string
		segCounter += 1
		return string.format("Highway_Segment_%03d", segCounter)
	end
	local function nextJctName(): string
		jctCounter += 1
		return string.format("Junction_%03d", jctCounter)
	end
	local function nextGuideName(): string
		guideCounter += 1
		return string.format("RoadGuide_%03d", guideCounter)
	end

	-- Assign deterministic greedy edge colors (edges sharing any node never share a Y band -> 0 Z-fighting)
	local edgeGuideTier: { number } = table.create(#straightEdges, -1)
	local maxGuideTier = 0
	for edgeIdx, e in straightEdges do
		local used: { [number]: boolean } = {}
		for _, inc in nodeIncidents[e.a] do
			local c = edgeGuideTier[inc.edgeIdx]
			if c >= 0 then
				used[c] = true
			end
		end
		for _, inc in nodeIncidents[e.b] do
			local c = edgeGuideTier[inc.edgeIdx]
			if c >= 0 then
				used[c] = true
			end
		end
		local chosen = 0
		while used[chosen] do
			chosen += 1
		end
		edgeGuideTier[edgeIdx] = chosen
		if chosen > maxGuideTier then
			maxGuideTier = chosen
		end
	end

	local function guideBandForTier(tierIdx: number): (number, number)
		local b = GUIDE_BOTTOM_Y + tierIdx * 0.07
		return b, b + 0.06
	end
	local hubBotY, hubTopY = guideBandForTier(maxGuideTier + 3)

	local jctOrthoRects: { [string]: { rx: number, rz: number, inc: { IncidentEdge } } } = {}

	-- Calculate per-edge setbacks & build Junction_### models for all nodes with >= 2 straight edges
	for nodeId, incList in nodeIncidents do
		if #incList >= 2 then
			table.sort(incList, function(i1, i2)
				return i1.angle < i2.angle
			end)
			local k = #incList
			local maxHw = 0
			for _, inc in incList do
				if inc.halfW > maxHw then
					maxHw = inc.halfW
				end
			end

			local allOrthogonal = true
			for _, inc in incList do
				local deg = (math.deg(inc.angle) % 360 + 360) % 360
				local mod90 = math.min(deg % 90, 90 - (deg % 90))
				if mod90 > 0.5 then
					allOrthogonal = false
					break
				end
			end
			local bevelMargin = if allOrthogonal then 0.05 else 0.35

			-- Setback computation for every branch so adjacent straight edges never touch before Junction
			for i = 1, k do
				local cur = incList[i]
				local nxt = incList[(i % k) + 1]
				local prev = incList[((i - 2) % k) + 1]
				local sMin = maxHw

				local dNext = (nxt.angle - cur.angle) % (2 * math.pi)
				if dNext > 0.08 and dNext < math.pi - 0.08 then
					local req = (nxt.halfW + cur.halfW * math.cos(dNext)) / math.sin(dNext)
					if req > sMin then
						sMin = req
					end
				end
				local dPrev = (cur.angle - prev.angle) % (2 * math.pi)
				if dPrev > 0.08 and dPrev < math.pi - 0.08 then
					local req = (prev.halfW + cur.halfW * math.cos(dPrev)) / math.sin(dPrev)
					if req > sMin then
						sMin = req
					end
				end
				cur.setback = sMin + bevelMargin
			end

			for _, inc in incList do
				local e = straightEdges[inc.edgeIdx]
				if e.a == nodeId then
					trimA[inc.edgeIdx] = inc.setback
				else
					trimB[inc.edgeIdx] = inc.setback
				end
			end

			-- Build Junction_### Model
			local jName = nextJctName()
			local jFolder = "Roads/Highway_Main/" .. jName
			local jColor = { 56, 58, 64 }
			local jTags = { "BH_Road", "BH_Junction" }
			local vPt = nodes[nodeId]

			if allOrthogonal then
				local rx, rz = 0, 0
				for _, inc in incList do
					if math.abs(inc.dirX) > 0.5 then
						rx = math.max(rx, inc.setback)
						rz = math.max(rz, inc.halfW)
					else
						rz = math.max(rz, inc.setback)
						rx = math.max(rx, inc.halfW)
					end
				end
				addRectPart(
					jName .. "_Deck",
					jFolder,
					{ minX = vPt[1] - rx, maxX = vPt[1] + rx, minZ = vPt[2] - rz, maxZ = vPt[2] + rz },
					ROAD_BOTTOM_Y,
					ROAD_TOP_Y,
					jColor,
					"Asphalt",
					true,
					0,
					jTags,
					{ NodeId = nodeId, JunctionDegree = k },
					"RoadSurface"
				)
				jctOrthoRects[nodeId] = { rx = rx, rz = rz, inc = incList }
			else
				-- Arbitrary-angle polygon around V(x, z): fan from V across CW..CCW boundary faces & bevel corners
				local cornersCW: { Pt2D } = {}
				local cornersCCW: { Pt2D } = {}
				for i, inc in incList do
					local nx, nz = -inc.dirZ, inc.dirX -- +90 deg CCW perpendicular
					local fx = vPt[1] + inc.dirX * inc.setback
					local fz = vPt[2] + inc.dirZ * inc.setback
					cornersCW[i] = { fx - nx * inc.halfW, fz - nz * inc.halfW }
					cornersCCW[i] = { fx + nx * inc.halfW, fz + nz * inc.halfW }
				end
				local hubPt: Pt2D = { vPt[1], vPt[2] }
				local triCount = 0
				for i = 1, k do
					triCount += 1
					addTriangleXZ(
						string.format("%s_Face%d", jName, triCount),
						jFolder,
						hubPt,
						cornersCW[i],
						cornersCCW[i],
						ROAD_BOTTOM_Y,
						ROAD_TOP_Y,
						jColor,
						"Asphalt",
						true,
						0,
						jTags,
						{ NodeId = nodeId, JunctionDegree = k },
						"RoadSurface",
						true
					)
					local nxtIdx = (i % k) + 1
					local incCur = incList[i]
					local incNxt = incList[nxtIdx]
					local dGap = (incNxt.angle - incCur.angle) % (2 * math.pi)
					local p1 = cornersCCW[i]
					local p2 = cornersCW[nxtIdx]

					-- If exterior sweep between adjacent road branches exceeds 180 deg, extend outer edges
					-- to their miter intersection M (or clipped miter bevel) so outer road width never pinches.
					local usedMiter = false
					if dGap > math.pi + 0.05 and dGap < (2 * math.pi - 0.15) then
						local a1, b1 = -incCur.dirX, -incCur.dirZ
						local a2, b2 = incNxt.dirX, incNxt.dirZ
						local rx, rz = p2[1] - p1[1], p2[2] - p1[2]
						local det = a1 * b2 - b1 * a2
						if math.abs(det) > 1e-4 then
							local t1 = (rx * b2 - rz * a2) / det
							local t2 = (a1 * rz - b1 * rx) / det
							if t1 > 0.05 and t2 > 0.05 then
								local mx = p1[1] + a1 * t1
								local mz = p1[2] + b1 * t1
								local distHub = math.sqrt((mx - vPt[1]) ^ 2 + (mz - vPt[2]) ^ 2)
								local maxMiter = math.max(incCur.halfW, incNxt.halfW) * 1.85
								if distHub > maxMiter and distHub > 1e-3 then
									local scale = maxMiter / distHub
									mx = vPt[1] + (mx - vPt[1]) * scale
									mz = vPt[2] + (mz - vPt[2]) * scale
								end
								local outerPt: Pt2D = { mx, mz }
								triCount += 1
								addTriangleXZ(
									string.format("%s_MiterA%d", jName, triCount),
									jFolder,
									hubPt,
									p1,
									outerPt,
									ROAD_BOTTOM_Y,
									ROAD_TOP_Y,
									jColor,
									"Asphalt",
									true,
									0,
									jTags,
									{ NodeId = nodeId, JunctionDegree = k },
									"RoadSurface"
								)
								triCount += 1
								addTriangleXZ(
									string.format("%s_MiterB%d", jName, triCount),
									jFolder,
									hubPt,
									outerPt,
									p2,
									ROAD_BOTTOM_Y,
									ROAD_TOP_Y,
									jColor,
									"Asphalt",
									true,
									0,
									jTags,
									{ NodeId = nodeId, JunctionDegree = k },
									"RoadSurface"
								)
								usedMiter = true
							end
						end
					end

					if not usedMiter then
						triCount += 1
						addTriangleXZ(
							string.format("%s_Bevel%d", jName, triCount),
							jFolder,
							hubPt,
							p1,
							p2,
							ROAD_BOTTOM_Y,
							ROAD_TOP_Y,
							jColor,
							"Asphalt",
							true,
							0,
							jTags,
							{ NodeId = nodeId, JunctionDegree = k },
							"RoadSurface"
						)
					end
				end
			end

			-- Junction Guide Hub dot elevated cleanly above all incoming straight guide tiers (0 Z-fighting)
			addRectPart(
				nextGuideName(),
				"Roads/Guides",
				{ minX = vPt[1] - 1.9, maxX = vPt[1] + 1.9, minZ = vPt[2] - 1.9, maxZ = vPt[2] + 1.9 },
				hubBotY,
				hubTopY,
				{ 220, 58, 64 },
				"Neon",
				false,
				0.20,
				{ "BH_RoadGuide" },
				{ IsEditorGuideOnly = true },
				"GuideOverlay"
			)
		end
	end

	-- Emit all modular Straight Highway_Segment_### Models + Red RoadGuide_###
	for idx, e in straightEdges do
		local pa, pb = nodes[e.a], nodes[e.b]
		local dx, dz = pb[1] - pa[1], pb[2] - pa[2]
		local fullLen = math.sqrt(dx * dx + dz * dz)
		local ux, uz = dx / fullLen, dz / fullLen
		local sA = trimA[idx]
		local sB = trimB[idx]
		local segLen = fullLen - sA - sB
		assert(segLen > 1.0, string.format("Trimmed segment too short on %s->%s (len=%.2f)", e.a, e.b, segLen))

		local ax, az = pa[1] + ux * sA, pa[2] + uz * sA
		local bx, bz = pb[1] - ux * sB, pb[2] - uz * sB

		local segName = nextSegName()
		local segFolder = "Roads/Highway_Main/" .. segName
		local color = if e.isBridge
			then { 80, 84, 92 }
			elseif e.tier == "Primary" then { 66, 68, 74 }
			else { 74, 76, 82 }
		local bottomY = if e.isBridge then BRIDGE_BOTTOM_Y else ROAD_BOTTOM_Y
		local tags = { "BH_Road" }
		if e.isBridge then
			table.insert(tags, "BH_Bridge")
		end
		addOrientedStripXZ(
			segName .. "_Surface",
			segFolder,
			ax,
			az,
			bx,
			bz,
			e.width,
			bottomY,
			ROAD_TOP_Y,
			color,
			"Asphalt",
			true,
			0,
			tags,
			{
				SegmentType = if e.isBridge then "Bridge" else "Straight",
				RoadTier = e.tier,
				WidthStuds = e.width,
				LengthStuds = segLen,
				IsBridge = e.isBridge == true,
				FromNode = e.a,
				ToNode = e.b,
			},
			"RoadSurface"
		)

		-- Guide line spans full center-to-center using disjoint Y tier (editor overlay only, CanCollide = false)
		local gBotY, gTopY = guideBandForTier(edgeGuideTier[idx])
		addOrientedStripXZ(
			nextGuideName(),
			"Roads/Guides",
			pa[1],
			pa[2],
			pb[1],
			pb[2],
			GUIDE_WIDTH,
			gBotY,
			gTopY,
			{ 220, 58, 64 },
			"Neon",
			false,
			0.20,
			{ "BH_RoadGuide" },
			{ IsEditorGuideOnly = true },
			"GuideOverlay"
		)
	end

	-- Emit all modular Circular Curve / Turn Highway_Segment_### Models + Red RoadGuide_### Arcs
	for _, arc in arcModules do
		local segName = nextSegName()
		local segFolder = "Roads/Highway_Main/" .. segName
		local color = if arc.tier == "Primary" then { 66, 68, 74 } else { 74, 76, 82 }
		local rIn = arc.radius - arc.width * 0.5
		local rOut = arc.radius + arc.width * 0.5
		local turnDeg = arc.endDeg - arc.startDeg

		for s = 1, arc.slices do
			local a0 = math.rad(arc.startDeg + turnDeg * ((s - 1) / arc.slices))
			local a1 = math.rad(arc.startDeg + turnDeg * (s / arc.slices))
			local i0: Pt2D = { arc.cx + math.cos(a0) * rIn, arc.cz + math.sin(a0) * rIn }
			local o0: Pt2D = { arc.cx + math.cos(a0) * rOut, arc.cz + math.sin(a0) * rOut }
			local i1: Pt2D = { arc.cx + math.cos(a1) * rIn, arc.cz + math.sin(a1) * rIn }
			local o1: Pt2D = { arc.cx + math.cos(a1) * rOut, arc.cz + math.sin(a1) * rOut }
			local sliceTag = string.format("%s_Slice%02d", segName, s)
			local sliceAttrs = {
				SegmentType = "Curve",
				RoadTier = arc.tier,
				WidthStuds = arc.width,
				CurveRadius = arc.radius,
				TurnAngleDeg = math.abs(turnDeg),
				CurveNote = arc.note,
			}
			-- Quad [i0, o0, o1, i1] split into 2 flush triangles sharing zero area along diagonal i0-o1
			addTriangleXZ(
				sliceTag .. "_T1",
				segFolder,
				i0,
				o0,
				o1,
				ROAD_BOTTOM_Y,
				ROAD_TOP_Y,
				color,
				"Asphalt",
				true,
				0,
				{ "BH_Road", "BH_Curve" },
				sliceAttrs,
				"RoadSurface"
			)
			addTriangleXZ(
				sliceTag .. "_T2",
				segFolder,
				i0,
				o1,
				i1,
				ROAD_BOTTOM_Y,
				ROAD_TOP_Y,
				color,
				"Asphalt",
				true,
				0,
				{ "BH_Road", "BH_Curve" },
				sliceAttrs,
				"RoadSurface"
			)

			-- Curved Red Editor Guide chord staggered on odd/even Y bands so adjacent chord inner edges never Z-fight
			local g0x, g0z = arc.cx + math.cos(a0) * arc.radius, arc.cz + math.sin(a0) * arc.radius
			local g1x, g1z = arc.cx + math.cos(a1) * arc.radius, arc.cz + math.sin(a1) * arc.radius
			local arcGBot, arcGTop = guideBandForTier(maxGuideTier + 1 + (s % 2))
			addOrientedStripXZ(
				nextGuideName(),
				"Roads/Guides",
				g0x,
				g0z,
				g1x,
				g1z,
				GUIDE_WIDTH,
				arcGBot,
				arcGTop,
				{ 220, 58, 64 },
				"Neon",
				false,
				0.20,
				{ "BH_RoadGuide" },
				{ IsEditorGuideOnly = true },
				"GuideOverlay"
			)
		end
	end

	-- Depot Flush Apron (TopY = 3.0, trimmed flush against X=-495 spine Junctions)
	addRectPart(
		"Depot_Apron_Main",
		"Route/Depot_Main",
		{ minX = -477.95, maxX = -382, minZ = 112.05, maxZ = 377.95 },
		ROAD_BOTTOM_Y,
		ROAD_TOP_Y,
		{ 78, 80, 86 },
		"Concrete",
		true,
		0,
		{ "BH_Depot", "BH_Road" },
		nil,
		"RoadSurface"
	)

	-- =========================================================================
	-- 4. 2-TIER METROPOLITAN OVERPASSES (Flush XY Wedge Ramps, TopY=3.0 -> 20.0)
	-- =========================================================================
	local function addOverpassRampXZ(
		baseName: string,
		xStart: number,
		botYStart: number,
		topYStart: number,
		xEnd: number,
		botYEnd: number,
		topYEnd: number,
		minZ: number,
		maxZ: number
	)
		local p1: Pt2D = { xStart, botYStart }
		local p2: Pt2D = { xStart, topYStart }
		local p3: Pt2D = { xEnd, topYEnd }
		local p4: Pt2D = { xEnd, botYEnd }
		local tags = { "BH_Overpass", "BH_2Tier" }
		addTriangleXY(
			baseName .. "_Upper",
			"Roads/Overpasses_2Tier",
			p1,
			p2,
			p3,
			minZ,
			maxZ,
			{ 76, 78, 84 },
			"Concrete",
			true,
			tags,
			"Overpass2Tier"
		)
		addTriangleXY(
			baseName .. "_Lower",
			"Roads/Overpasses_2Tier",
			p1,
			p3,
			p4,
			minZ,
			maxZ,
			{ 76, 78, 84 },
			"Concrete",
			true,
			tags,
			"Overpass2Tier"
		)
	end

	addRectPart(
		"Overpass_Metro_NW_Deck",
		"Roads/Overpasses_2Tier",
		{ minX = 27, maxX = 103, minZ = -70, maxZ = -42 },
		18.5,
		20.0,
		{ 76, 78, 84 },
		"Concrete",
		true,
		0,
		{ "BH_Overpass", "BH_2Tier" },
		nil,
		"Overpass2Tier"
	)
	addOverpassRampXZ("Overpass_Metro_NW_RampWest", -43, 2.5, 3.0, 27, 18.5, 20.0, -70, -42)
	addOverpassRampXZ("Overpass_Metro_NW_RampEast", 103, 18.5, 20.0, 173, 2.5, 3.0, -70, -42)

	addRectPart(
		"Overpass_Metro_SE_Deck",
		"Roads/Overpasses_2Tier",
		{ minX = 277, maxX = 348, minZ = 322, maxZ = 350 },
		18.5,
		20.0,
		{ 76, 78, 84 },
		"Concrete",
		true,
		0,
		{ "BH_Overpass", "BH_2Tier" },
		nil,
		"Overpass2Tier"
	)
	addOverpassRampXZ("Overpass_Metro_SE_RampWest", 207, 2.5, 3.0, 277, 18.5, 20.0, 322, 350)
	addOverpassRampXZ("Overpass_Metro_SE_RampEast", 348, 18.5, 20.0, 418, 2.5, 3.0, 322, 350)

	-- =========================================================================
	-- 5. DISTRICTS & LANDMARKS (Workspace/Map/Districts & Workspace/Map/Landmarks)
	-- =========================================================================
	local function addRoofLabelDecor(
		folder: string,
		name: string,
		cx: number,
		cz: number,
		bottomY: number,
		spanX: number,
		spanZ: number,
		text: string,
		explicitSize: Pt2D?
	)
		local pw = if explicitSize ~= nil then explicitSize[1] else math.clamp(spanX * 0.72, 28, 120)
		local pz = if explicitSize ~= nil then explicitSize[2] else math.clamp(spanZ * 0.42, 16, 48)
		local hw, hz = pw * 0.5, pz * 0.5
		local topY = bottomY + 0.18
		-- On NormalId.Top, canvas +U follows -Z_local and +V follows +X_local.
		-- Rotating -90 deg around Y maps +U to World +X (West->East) and +V to World +Z (North->South),
		-- with Size.Z = pw (E-W width) and Size.X = pz (N-S height) matching the exact same World XZ box.
		table.insert(parts, {
			name = name,
			folder = folder,
			shapeKind = "Box",
			pos = { cx, (bottomY + topY) * 0.5, cz },
			size = { pz, 0.18, pw },
			rotDeg = { 0, -90, 0 },
			colorRGB = { 26, 30, 40 },
			material = "SmoothPlastic",
			canCollide = false,
			canTouch = true,
			canQuery = true,
			castShadow = false,
			tags = { "BH_LandmarkLabel" },
			tierGroup = "LandmarkDecor",
			yRange = { bottomY, topY },
			zRange = { cz - hz, cz + hz },
			polyXY = {
				{ cx - hw, bottomY },
				{ cx + hw, bottomY },
				{ cx + hw, topY },
				{ cx - hw, topY },
			},
			polyXZ = {
				{ cx - hw, cz - hz },
				{ cx + hw, cz - hz },
				{ cx + hw, cz + hz },
				{ cx - hw, cz + hz },
			},
			surfaceSign = {
				face = "Top",
				text = text,
				bgRGB = { 20, 24, 34 },
				textRGB = { 255, 255, 255 },
				accentRGB = { 235, 190, 68 },
			},
		})
	end

	local function addRoadsideSign(
		landmarkKey: string,
		boardX: number,
		boardZ: number,
		roadX: number,
		roadZ: number,
		signTitle: string,
		billboardTitle: string,
		reconcileNote: string?
	)
		local lmFolder = "Landmarks/" .. landmarkKey .. "_Landmark"
		local postHalf = 0.4
		local reg = LabelRegistry.BY_KEY[landmarkKey]
		local signAttrs: { [string]: any } = {
			DistrictId = landmarkKey,
			JPGLabel = if reg then reg.jpgLabel else "",
			LabelStatus = if reg then reg.labelStatus else "CONFIRMED_PROVISIONAL",
			IsTodo = if reg then reg.isTodo else false,
		}
		if reg and reg.todoTag ~= nil then
			signAttrs.TodoTag = reg.todoTag
		end
		if reconcileNote ~= nil then
			signAttrs.BH_ReconcileNote = reconcileNote
		end
		addRectPart(
			landmarkKey .. "_SignPost",
			lmFolder,
			{
				minX = boardX - postHalf,
				maxX = boardX + postHalf,
				minZ = boardZ - postHalf,
				maxZ = boardZ + postHalf,
			},
			2.5,
			5.0,
			{ 56, 62, 74 },
			"Metal",
			true,
			0,
			{ "BH_Landmark" },
			signAttrs,
			"DistrictCollidable",
			{
				isPrimaryPart = true,
				modelPivot = { boardX, 2.5, boardZ },
			}
		)

		local dx, dz = roadX - boardX, roadZ - boardZ
		local dLen = math.max(1e-3, math.sqrt(dx * dx + dz * dz))
		local fx, fz = dx / dLen, dz / dLen -- LookVector (-Z_local) -> points toward road
		local rx, rz = -fz, fx -- RightVector (+X_local)
		local bx, bz = -fx, -fz -- BackVector (+Z_local)
		local bw, bh, bt = 11.0, 4.6, 0.8
		local cy = 7.3
		local hw, ht = bw * 0.5, bt * 0.5
		table.insert(parts, {
			name = landmarkKey .. "_SignBoard",
			folder = lmFolder,
			shapeKind = "Box",
			pos = { boardX, cy, boardZ },
			size = { bw, bh, bt },
			cframeMatrix = { boardX, cy, boardZ, rx, 0, bx, 0, 1, 0, rz, 0, bz },
			colorRGB = { 26, 30, 40 },
			material = "SmoothPlastic",
			canCollide = true,
			tags = { "BH_Landmark", "BH_RoadsideSign" },
			attributes = signAttrs,
			reconcileNote = reconcileNote,
			tierGroup = "DistrictCollidable",
			yRange = { cy - bh * 0.5, cy + bh * 0.5 },
			polyXZ = {
				{ boardX - rx * hw - bx * ht, boardZ - rz * hw - bz * ht },
				{ boardX + rx * hw - bx * ht, boardZ + rz * hw - bz * ht },
				{ boardX + rx * hw + bx * ht, boardZ + rz * hw + bz * ht },
				{ boardX - rx * hw + bx * ht, boardZ - rz * hw + bz * ht },
			},
			surfaceSign = {
				face = "Front",
				text = signTitle,
				bgRGB = { 22, 26, 36 },
				textRGB = { 248, 250, 252 },
				accentRGB = { 235, 190, 68 },
			},
			billboard = {
				text = billboardTitle,
				maxDistance = 260,
				offsetY = 4.2,
			},
		})
	end

	type DistrictSpec = {
		key: string,
		displayName: string?,
		jpgLabel: string?,
		roofText: string?,
		signText: string?,
		rect: Rect2D,
		massRect: Rect2D?,
		height: number,
		colorRGB: { number },
		footprintColorRGB: { number }?,
		accessRoad: string,
		regionApprox: string,
		signPos: Pt2D,
		signFace: Pt2D,
		reconcileNote: string?,
		skipDefaultMassing: boolean?,
		roofLabelOverride: { number }?, -- optional { cx, bottomY, cz }
		roofLabelSize: Pt2D?,
	}

	local function addDistrictModel(spec: DistrictSpec)
		local reg = assert(LabelRegistry.BY_KEY[spec.key], "Missing LabelRegistry entry for " .. spec.key)
		local displayName = spec.displayName or reg.provisionalName
		local jpgLabel = spec.jpgLabel or reg.jpgLabel
		local roofText = spec.roofText or reg.roofText
		local signText = spec.signText or reg.signText
		local billboardText = reg.billboardText
		local reconcileNote = spec.reconcileNote or reg.todoNote

		local r = spec.rect
		local cx, cz = (r.minX + r.maxX) * 0.5, (r.minZ + r.maxZ) * 0.5
		local distFolder = "Districts/" .. spec.key
		local baseAttrs: { [string]: any } = {
			DistrictId = spec.key,
			RequirementGroup = reg.requirementGroup,
			DisplayName = displayName,
			JPGLabel = jpgLabel,
			LabelStatus = reg.labelStatus,
			IsTodo = reg.isTodo,
			RegionApprox = spec.regionApprox,
			NearestAccessRoad = spec.accessRoad,
		}
		if reg.todoTag ~= nil then
			baseAttrs.TodoTag = reg.todoTag
		end
		if reconcileNote ~= nil then
			baseAttrs.BH_ReconcileNote = reconcileNote
		end

		local fpColor = spec.footprintColorRGB
			or {
				math.max(40, spec.colorRGB[1] - 24),
				math.max(40, spec.colorRGB[2] - 24),
				math.max(40, spec.colorRGB[3] - 24),
			}
		addRectPart(
			spec.key .. "_Footprint",
			distFolder,
			r,
			2.5,
			2.9,
			fpColor,
			"Concrete",
			true,
			0,
			{ "BH_District", "BH_DistrictFootprint" },
			baseAttrs,
			"DistrictCollidable",
			{
				isPrimaryPart = true,
				modelPivot = { cx, 2.5, cz },
			}
		)

		local roofTopY = 2.9
		if not spec.skipDefaultMassing then
			roofTopY = 2.9 + spec.height
			addRectPart(
				spec.key .. "_Blockout",
				distFolder,
				spec.massRect or r,
				2.9,
				roofTopY,
				spec.colorRGB,
				"SmoothPlastic",
				true,
				0,
				{ "BH_District" },
				baseAttrs,
				"DistrictMass"
			)
		end

		local lblX = if spec.roofLabelOverride then spec.roofLabelOverride[1] else cx
		local lblY = if spec.roofLabelOverride then spec.roofLabelOverride[2] else roofTopY
		local lblZ = if spec.roofLabelOverride then spec.roofLabelOverride[3] else cz
		addRoofLabelDecor(
			"Landmarks/" .. spec.key .. "_Landmark",
			spec.key .. "_RoofLabel",
			lblX,
			lblZ,
			lblY,
			r.maxX - r.minX,
			r.maxZ - r.minZ,
			roofText,
			spec.roofLabelSize
		)

		addRoadsideSign(
			spec.key,
			spec.signPos[1],
			spec.signPos[2],
			spec.signFace[1],
			spec.signFace[2],
			signText,
			billboardText,
			reconcileNote
		)
	end

	-- 1) Khu Quân Sự (Bắc)
	addDistrictModel({
		key = "Khu_Quan_Su",
		rect = { minX = -530, maxX = 410, minZ = -605, maxZ = -485 },
		height = 17.6,
		colorRGB = { 88, 108, 82 },
		accessRoad = "Highway_Main (Bắc)",
		regionApprox = "Dải dài rìa Bắc (-Z)",
		signPos = { -100, -478.5 },
		signFace = { -100, -455 },
		roofLabelOverride = { -60, 20.5, -562 },
		roofLabelSize = { 240, 52 },
	})
	addRectPart(
		"Khu_Quan_Su_Watchtower",
		"Landmarks/Khu_Quan_Su_Landmark",
		{ minX = -75, maxX = -45, minZ = -515, maxZ = -489 },
		20.5,
		34.0,
		{ 68, 84, 64 },
		"Concrete",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)

	-- 2) Đài Center (Đông-Bắc): THÁP & DATA CENTER theo JPG (MAP-03)
	addDistrictModel({
		key = "Thap",
		rect = { minX = 445, maxX = 575, minZ = -605, maxZ = -485 },
		height = 47.6,
		colorRGB = { 148, 152, 182 },
		accessRoad = "Junction_032 / Highway Bắc-Đông",
		regionApprox = "Cực Đông-Bắc (+X, -Z)",
		signPos = { 510, -478.5 },
		signFace = { 510, -455 },
		roofLabelOverride = { 496, 50.5, -518 },
		roofLabelSize = { 98, 44 },
	})
	addRectPart(
		"Thap_ObservationDeck",
		"Landmarks/Thap_Landmark",
		{ minX = 524, maxX = 570, minZ = -600, maxZ = -554 },
		50.5,
		62.5,
		{ 162, 168, 178 },
		"Concrete",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)
	addRectPart(
		"Thap_SpireCore",
		"Landmarks/Thap_Landmark",
		{ minX = 536, maxX = 558, minZ = -588, maxZ = -566 },
		62.5,
		78.0,
		{ 195, 200, 210 },
		"Metal",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)
	addRectPart(
		"Thap_BeaconCrown",
		"Landmarks/Thap_Landmark",
		{ minX = 540, maxX = 554, minZ = -584, maxZ = -570 },
		78.0,
		82.0,
		{ 245, 195, 75 },
		"Neon",
		false,
		0.1,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)

	addDistrictModel({
		key = "Data_Center",
		rect = { minX = 460, maxX = 595, minZ = -428, maxZ = -328 },
		height = 21.6,
		colorRGB = { 78, 118, 168 },
		accessRoad = "Highway Đông-Bắc & EastEar",
		regionApprox = "Đông-Bắc, Nam Tháp",
		signPos = { 530, -433 },
		signFace = { 530, -455 },
		roofLabelOverride = { 527.5, 24.5, -362 },
		roofLabelSize = { 118, 46 },
	})
	addRectPart(
		"Data_Center_TowerMast_W",
		"Landmarks/Data_Center_Landmark",
		{ minX = 490, maxX = 504, minZ = -414, maxZ = -400 },
		24.5,
		42.0,
		{ 148, 165, 188 },
		"Metal",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)
	addRectPart(
		"Data_Center_TowerMast_E",
		"Landmarks/Data_Center_Landmark",
		{ minX = 548, maxX = 562, minZ = -414, maxZ = -400 },
		24.5,
		38.0,
		{ 148, 165, 188 },
		"Metal",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)

	-- 3) Sân Vận Động (Tây-Bắc) — Open-air bowl silhouette + center field plate
	addDistrictModel({
		key = "San_Van_Dong",
		rect = { minX = -428, maxX = -302, minZ = -352, maxZ = -298 },
		height = 0,
		colorRGB = { 64, 162, 76 },
		footprintColorRGB = { 164, 168, 176 },
		accessRoad = "Stadium_Oval Perimeter",
		regionApprox = "Tây-Bắc (-X, -Z)",
		signPos = { -402, -356.5 },
		signFace = { -402, -375 },
		skipDefaultMassing = true,
		roofLabelOverride = { -365, 3.05, -325 },
		roofLabelSize = { 84, 24 },
	})
	addRectPart(
		"San_Van_Dong_PitchField",
		"Districts/San_Van_Dong",
		{ minX = -410, maxX = -320, minZ = -339, maxZ = -311 },
		2.9,
		3.05,
		{ 64, 162, 76 },
		"Grass",
		true,
		0,
		{ "BH_District" },
		nil,
		"DistrictMass"
	)
	for _, stand in
		{
			{ name = "Stand_North", rect = { minX = -428, maxX = -302, minZ = -352, maxZ = -340 } },
			{ name = "Stand_South", rect = { minX = -428, maxX = -302, minZ = -310, maxZ = -298 } },
			{ name = "Stand_West", rect = { minX = -428, maxX = -412, minZ = -340, maxZ = -310 } },
			{ name = "Stand_East", rect = { minX = -318, maxX = -302, minZ = -340, maxZ = -310 } },
		}
	do
		addRectPart(
			"San_Van_Dong_" .. stand.name,
			"Landmarks/San_Van_Dong_Landmark",
			stand.rect,
			2.9,
			19.5,
			{ 204, 210, 218 },
			"Concrete",
			true,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
	end

	-- 4) Khu Đô Thị Thể Thao (Bắc-trung tâm: Bắc, Nam & SAME)
	addDistrictModel({
		key = "Khu_Do_Thi_The_Thao_Bac",
		rect = { minX = -165, maxX = 15, minZ = -428, maxZ = -352 },
		height = 15.6,
		colorRGB = { 122, 174, 196 },
		accessRoad = "Highway Bắc & Nhánh Bắc-TT",
		regionApprox = "Bắc-trung tâm (nửa Bắc)",
		signPos = { -75, -433 },
		signFace = { -75, -455 },
		roofLabelOverride = { -75, 26.0, -390 },
		roofLabelSize = { 92, 34 },
	})
	addRectPart(
		"Khu_Do_Thi_The_Thao_Bac_ArenaCrown",
		"Landmarks/Khu_Do_Thi_The_Thao_Bac_Landmark",
		{ minX = -125, maxX = -25, minZ = -410, maxZ = -370 },
		18.5,
		26.0,
		{ 168, 204, 222 },
		"Metal",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)

	addDistrictModel({
		key = "Khu_Same",
		rect = { minX = -165, maxX = -45, minZ = -306, maxZ = -282 },
		height = 9.6,
		colorRGB = { 142, 186, 194 },
		accessRoad = "Highway_Segment_056 (Tây)",
		regionApprox = "Bờ Nam nhánh sông Sports Fork",
		signPos = { -173, -294 },
		signFace = { -195, -294 },
		roofLabelSize = { 108, 20 },
	})

	addDistrictModel({
		key = "Khu_Do_Thi_The_Thao_Nam",
		rect = { minX = -165, maxX = 15, minZ = -272, maxZ = -232 },
		height = 15.6,
		colorRGB = { 122, 174, 196 },
		accessRoad = "Nhánh Bắc-TT (Tây/Đông/Nam)",
		regionApprox = "Bắc-trung tâm (nửa Nam)",
		signPos = { -173, -252 },
		signFace = { -195, -252 },
		roofLabelSize = { 148, 32 },
	})

	-- 5) Bảo Tàng Lịch Sử (Bắc-trung tâm/Đông)
	addDistrictModel({
		key = "Bao_Tang_Lich_Su",
		rect = { minX = 62, maxX = 408, minZ = -428, maxZ = -328 },
		height = 19.6,
		colorRGB = { 212, 190, 142 },
		accessRoad = "Highway Bắc & Stop_03",
		regionApprox = "Bắc-trung tâm / Đông",
		signPos = { 140, -433 },
		signFace = { 140, -455 },
		skipDefaultMassing = MuseumBuilder ~= nil,
		roofLabelOverride = if MuseumBuilder ~= nil
			then {
				MuseumBuilder.ROOF_LABEL_SPEC.cx,
				MuseumBuilder.ROOF_LABEL_SPEC.bottomY,
				MuseumBuilder.ROOF_LABEL_SPEC.cz,
			}
			else { 235, 28.5, -378 },
		roofLabelSize = if MuseumBuilder ~= nil then MuseumBuilder.ROOF_LABEL_SPEC.size else { 176, 54 },
	})
	if MuseumBuilder ~= nil then
		for _, mPart in MuseumBuilder.build() do
			table.insert(parts, mPart)
		end
	else
		addRectPart(
			"Bao_Tang_PedimentRoof",
			"Landmarks/Bao_Tang_Lich_Su_Landmark",
			{ minX = 135, maxX = 335, minZ = -414, maxZ = -342 },
			22.5,
			28.5,
			{ 226, 206, 162 },
			"Concrete",
			true,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
	end

	-- 6) Thư Viện Đại Học / Khuôn Viên Đại Học Việt Nam Đương Đại (Đông-trung tâm) + Hàng rào hiện đại PerimeterFence
	addDistrictModel({
		key = "Khuon_Vien_Dai_Hoc",
		rect = { minX = 62, maxX = 408, minZ = -278, maxZ = -135 },
		height = 19.6,
		colorRGB = { 196, 138, 108 },
		footprintColorRGB = { 198, 200, 204 },
		accessRoad = "Trục Đại Học 4 phía (Cổng chính Nam Khuê Văn, Cổng Thể thao SW, Cổng Tây & Đông)",
		regionApprox = "Đông-trung tâm",
		signPos = { 57, -205 },
		signFace = { 38, -205 },
		skipDefaultMassing = true,
		roofLabelOverride = if UniversityCampusBuilder
			then {
				UniversityCampusBuilder.ROOF_LABEL_SPEC.cx,
				UniversityCampusBuilder.ROOF_LABEL_SPEC.bottomY,
				UniversityCampusBuilder.ROOF_LABEL_SPEC.cz,
			}
			else { 268, 19.95, -261 },
		roofLabelSize = if UniversityCampusBuilder then UniversityCampusBuilder.ROOF_LABEL_SPEC.size else { 74, 22 },
	})
	if UniversityCampusBuilder ~= nil then
		for _, uniPart in UniversityCampusBuilder.build() do
			table.insert(parts, uniPart)
		end
	end

	-- 7) Khu Công Nghiệp (Tây) + Hàng rào bao quanh khuôn viên (chừa cổng hướng Đông & cổng bộ Nam tới Stop_06)
	addDistrictModel({
		key = "Khu_Cong_Nghiep",
		rect = { minX = -815, maxX = -595, minZ = -390, maxZ = -25 },
		massRect = { minX = -804, maxX = -606, minZ = -377, maxZ = -40 },
		height = 19.6,
		colorRGB = { 136, 124, 112 },
		accessRoad = "Highway Tây, Stop_01 & Stop_06",
		regionApprox = "Rìa phía Tây (-X)",
		signPos = { -586, -250 },
		signFace = { -560, -250 },
		roofLabelOverride = { -705, 22.5, -170 },
		roofLabelSize = { 180, 62 },
	})
	do
		local fenceIdx = 0
		local function addKcnFenceRun(
			runName: string,
			x1: number,
			z1: number,
			x2: number,
			z2: number,
			skipStartPost: boolean,
			skipEndPost: boolean
		)
			local dx, dz = x2 - x1, z2 - z1
			local len = math.sqrt(dx * dx + dz * dz)
			local spans = math.max(1, math.round(len / 18))
			local isHoriz = math.abs(dx) >= math.abs(dz)
			for i = 0, spans do
				if not (i == 0 and skipStartPost) and not (i == spans and skipEndPost) then
					local t = i / spans
					local px, pz = x1 + dx * t, z1 + dz * t
					fenceIdx += 1
					addRectPart(
						string.format("KCN_FencePost_%s_%02d", runName, fenceIdx),
						"Districts/Khu_Cong_Nghiep",
						{ minX = px - 0.5, maxX = px + 0.5, minZ = pz - 0.5, maxZ = pz + 0.5 },
						3.25,
						8.75,
						{ 153, 89, 65 },
						"Concrete",
						true,
						0,
						{ "BH_District", "BH_PerimeterFence" },
						nil,
						"LandmarkDecor"
					)
				end
				if i > 0 then
					local ta, tb = (i - 1) / spans, i / spans
					local ax, az = x1 + dx * ta, z1 + dz * ta
					local bx, bz = x1 + dx * tb, z1 + dz * tb
					local railRect: Rect2D = if isHoriz
						then {
							minX = math.min(ax, bx) + 0.52,
							maxX = math.max(ax, bx) - 0.52,
							minZ = az - 0.175,
							maxZ = az + 0.175,
						}
						else {
							minX = ax - 0.175,
							maxX = ax + 0.175,
							minZ = math.min(az, bz) + 0.52,
							maxZ = math.max(az, bz) - 0.52,
						}
					if (railRect.maxX - railRect.minX) > 0.2 and (railRect.maxZ - railRect.minZ) > 0.2 then
						for rIdx, ry in { 5.0, 7.5 } do
							addRectPart(
								string.format("KCN_FenceRail_%s_%02d_%d", runName, i, rIdx),
								"Districts/Khu_Cong_Nghiep",
								railRect,
								ry - 0.175,
								ry + 0.175,
								{ 80, 91, 89 },
								"Metal",
								true,
								0,
								{ "BH_District", "BH_PerimeterFence" },
								nil,
								"LandmarkDecor"
							)
						end
					end
				end
			end
		end
		addKcnFenceRun("N", -809, -382.5, -601, -382.5, false, false)
		addKcnFenceRun("SW", -809, -32.5, -638, -32.5, true, false)
		addKcnFenceRun("SE", -622, -32.5, -601, -32.5, false, false)
		addKcnFenceRun("W", -809, -382.5, -809, -32.5, true, false)
		addKcnFenceRun("EN", -601, -382.5, -601, -288.5, true, false)
		addKcnFenceRun("EM", -601, -252.5, -601, -126.5, false, false)
		addKcnFenceRun("ES", -601, -90.5, -601, -32.5, false, true)
	end
	addRectPart(
		"Khu_Cong_Nghiep_Stack1",
		"Landmarks/Khu_Cong_Nghiep_Landmark",
		{ minX = -760, maxX = -744, minZ = -310, maxZ = -294 },
		22.5,
		50.0,
		{ 96, 94, 92 },
		"Metal",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)
	addRectPart(
		"Khu_Cong_Nghiep_Stack2",
		"Landmarks/Khu_Cong_Nghiep_Landmark",
		{ minX = -715, maxX = -699, minZ = -310, maxZ = -294 },
		22.5,
		46.0,
		{ 96, 94, 92 },
		"Metal",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)

	-- 8) Cơ Quan (Tây-trung tâm: Cơ Quan Tư Pháp & Ngoại Giao Đoàn)
	addDistrictModel({
		key = "Co_Quan_Tu_Phap",
		rect = { minX = -530, maxX = -390, minZ = -182, maxZ = -78 },
		height = 17.6,
		colorRGB = { 188, 178, 164 },
		accessRoad = "Highway Tây & Đường Cơ Quan",
		regionApprox = "Tây-trung tâm",
		signPos = { -536.5, -130 },
		signFace = { -560, -130 },
		skipDefaultMassing = JusticeExteriorBuilder ~= nil,
		roofLabelOverride = if JusticeExteriorBuilder ~= nil
			then {
				JusticeExteriorBuilder.ROOF_LABEL_SPEC.cx,
				JusticeExteriorBuilder.ROOF_LABEL_SPEC.bottomY,
				JusticeExteriorBuilder.ROOF_LABEL_SPEC.cz,
			}
			else { -460, 30.0, -130 },
		roofLabelSize = if JusticeExteriorBuilder ~= nil
			then JusticeExteriorBuilder.ROOF_LABEL_SPEC.size
			else { 82, 42 },
	})
	if JusticeExteriorBuilder ~= nil then
		for _, jPart in JusticeExteriorBuilder.build() do
			table.insert(parts, jPart)
		end
	else
		addRectPart(
			"Co_Quan_Tu_Phap_Dome",
			"Landmarks/Co_Quan_Tu_Phap_Landmark",
			{ minX = -504, maxX = -416, minZ = -156, maxZ = -104 },
			20.5,
			30.0,
			{ 208, 198, 184 },
			"Concrete",
			true,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
	end

	addDistrictModel({
		key = "Ngoai_Giao_Doan",
		rect = { minX = -468, maxX = -388, minZ = -42, maxZ = 68 },
		height = 17.6,
		colorRGB = { 152, 176, 150 },
		accessRoad = "Đường Ngoại Giao Đoàn (Đông/Bắc)",
		regionApprox = "Tây-trung tâm, Nam Cơ Quan Tư Pháp",
		signPos = { -383.5, 13 },
		signFace = { -365, 13 },
		skipDefaultMassing = EmbassyBuilder ~= nil,
		roofLabelOverride = if EmbassyBuilder ~= nil
			then {
				EmbassyBuilder.ROOF_LABEL_SPEC.cx,
				EmbassyBuilder.ROOF_LABEL_SPEC.bottomY,
				EmbassyBuilder.ROOF_LABEL_SPEC.cz,
			}
			else nil,
		roofLabelSize = if EmbassyBuilder ~= nil then EmbassyBuilder.ROOF_LABEL_SPEC.size else { 74, 50 },
	})
	if EmbassyBuilder ~= nil then
		for _, ePart in EmbassyBuilder.build() do
			table.insert(parts, ePart)
		end
	end

	-- 9) Bệnh Viện (2 cụm theo khả năng đọc trên ảnh JPG — giữ cả 2 và ghi MAP-11 chờ Producer xác nhận)
	addDistrictModel({
		key = "Benh_Vien_1",
		rect = { minX = -345, maxX = -218, minZ = -182, maxZ = -128 },
		height = 17.6,
		colorRGB = { 236, 240, 244 },
		accessRoad = "Đường Bệnh Viện Bắc hồ",
		regionApprox = "Tây-trung tâm (khối Bắc hồ)",
		signPos = { -282, -187.5 },
		signFace = { -282, -210 },
		skipDefaultMassing = HospitalBuilder ~= nil,
		roofLabelOverride = if HospitalBuilder ~= nil
			then {
				HospitalBuilder.BV1_ROOF_LABEL_SPEC.cx,
				HospitalBuilder.BV1_ROOF_LABEL_SPEC.bottomY,
				HospitalBuilder.BV1_ROOF_LABEL_SPEC.cz,
			}
			else { -256, 20.5, -155 },
		roofLabelSize = if HospitalBuilder ~= nil then HospitalBuilder.BV1_ROOF_LABEL_SPEC.size else { 74, 42 },
	})
	if HospitalBuilder == nil then
		addRectPart(
			"Benh_Vien_1_CrossH",
			"Landmarks/Benh_Vien_1_Landmark",
			{ minX = -336, maxX = -298, minZ = -161, maxZ = -149 },
			20.5,
			21.2,
			{ 212, 54, 62 },
			"SmoothPlastic",
			false,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
		addRectPart(
			"Benh_Vien_1_CrossN",
			"Landmarks/Benh_Vien_1_Landmark",
			{ minX = -323, maxX = -311, minZ = -173, maxZ = -161 },
			20.5,
			21.2,
			{ 212, 54, 62 },
			"SmoothPlastic",
			false,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
		addRectPart(
			"Benh_Vien_1_CrossS",
			"Landmarks/Benh_Vien_1_Landmark",
			{ minX = -323, maxX = -311, minZ = -149, maxZ = -137 },
			20.5,
			21.2,
			{ 212, 54, 62 },
			"SmoothPlastic",
			false,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
	end

	addDistrictModel({
		key = "Benh_Vien_2",
		rect = { minX = -170, maxX = -86, minZ = -80, maxZ = 68 },
		height = 19.6,
		colorRGB = { 236, 240, 244 },
		accessRoad = "Đường Tây-trung tâm (Tây)",
		regionApprox = "Tây-trung tâm (khối Đông hồ)",
		signPos = { -175.5, -6 },
		signFace = { -195, -6 },
		skipDefaultMassing = HospitalBuilder ~= nil,
		roofLabelOverride = if HospitalBuilder ~= nil
			then {
				HospitalBuilder.BV2_ROOF_LABEL_SPEC.cx,
				HospitalBuilder.BV2_ROOF_LABEL_SPEC.bottomY,
				HospitalBuilder.BV2_ROOF_LABEL_SPEC.cz,
			}
			else { -128, 22.5, 24 },
		roofLabelSize = if HospitalBuilder ~= nil then HospitalBuilder.BV2_ROOF_LABEL_SPEC.size else { 76, 52 },
	})
	if HospitalBuilder ~= nil then
		for _, hPart in HospitalBuilder.build() do
			table.insert(parts, hPart)
		end
	else
		addRectPart(
			"Benh_Vien_2_CrossH",
			"Landmarks/Benh_Vien_2_Landmark",
			{ minX = -148, maxX = -108, minZ = -48, maxZ = -36 },
			22.5,
			23.2,
			{ 212, 54, 62 },
			"SmoothPlastic",
			false,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
		addRectPart(
			"Benh_Vien_2_CrossN",
			"Landmarks/Benh_Vien_2_Landmark",
			{ minX = -134, maxX = -122, minZ = -62, maxZ = -48 },
			22.5,
			23.2,
			{ 212, 54, 62 },
			"SmoothPlastic",
			false,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
		addRectPart(
			"Benh_Vien_2_CrossS",
			"Landmarks/Benh_Vien_2_Landmark",
			{ minX = -134, maxX = -122, minZ = -36, maxZ = -22 },
			22.5,
			23.2,
			{ 212, 54, 62 },
			"SmoothPlastic",
			false,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
	end

	-- 10) Nhà Thờ Phú Bà / Nhà Thờ Đức Bà (Nam-Tây)
	addDistrictModel({
		key = "Nha_Tho_Duc_Ba",
		rect = { minX = -175, maxX = -80, minZ = 240, maxZ = 365 },
		height = 23.6,
		colorRGB = { 202, 168, 146 },
		accessRoad = "Highway Nam & ReturnPoint",
		regionApprox = "Nam-Tây (-X, +Z)",
		signPos = { -110, 371.5 },
		signFace = { -110, 395 },
		roofLabelOverride = { -127.5, 26.5, 284 },
		roofLabelSize = { 84, 52 },
	})
	addRectPart(
		"Nha_Tho_Spire_West",
		"Landmarks/Nha_Tho_Duc_Ba_Landmark",
		{ minX = -158, maxX = -138, minZ = 330, maxZ = 354 },
		26.5,
		52.0,
		{ 176, 138, 122 },
		"Concrete",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)
	addRectPart(
		"Nha_Tho_Spire_East",
		"Landmarks/Nha_Tho_Duc_Ba_Landmark",
		{ minX = -118, maxX = -98, minZ = 330, maxZ = 354 },
		26.5,
		52.0,
		{ 176, 138, 122 },
		"Concrete",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)

	-- 11) Cảng (Tây-Nam) — Cụm logistics/harbor modular (bến bờ, kho bãi, sân container, khu xe ra vào)
	-- Giữ nguyên ranh giới bờ biển (không đặt cầu cảng vượt khỏi đường bờ nếu chưa được Producer duyệt MAP-12).
	addDistrictModel({
		key = "Cang",
		rect = { minX = -825, maxX = -736, minZ = 45, maxZ = 175 },
		height = 0,
		colorRGB = { 96, 136, 168 },
		footprintColorRGB = { 78, 92, 108 },
		accessRoad = "Lưới Cảng & Highway Tây-Nam",
		regionApprox = "Tây-Nam (-X, +Z)",
		signPos = { -731, 110 },
		signFace = { -712, 110 },
		skipDefaultMassing = true,
		roofLabelOverride = { -781, 20.5, 76 },
		roofLabelSize = { 76, 48 },
	})
	-- 11A. Phân khu Nhà ga / Kho Tây & Sân xe ra vào (nằm trên nền Cang_Footprint X=-825..-736, Z=45..175)
	addRectPart(
		"Cang_Terminal_Warehouse_W",
		"Districts/Cang",
		{ minX = -822, maxX = -740, minZ = 48, maxZ = 104 },
		2.9,
		20.5,
		{ 96, 136, 168 },
		"Concrete",
		true,
		0,
		{ "BH_District" },
		nil,
		"DistrictMass"
	)
	addRectPart(
		"Cang_Terminal_LoadingDock_01",
		"Districts/Cang",
		{ minX = -822, maxX = -802, minZ = 110, maxZ = 138 },
		2.9,
		7.5,
		{ 122, 136, 150 },
		"Concrete",
		true,
		0,
		{ "BH_District" },
		nil,
		"DistrictMass"
	)
	addRectPart(
		"Cang_Terminal_LoadingDock_02",
		"Districts/Cang",
		{ minX = -822, maxX = -802, minZ = 144, maxZ = 172 },
		2.9,
		7.5,
		{ 122, 136, 150 },
		"Concrete",
		true,
		0,
		{ "BH_District" },
		nil,
		"DistrictMass"
	)
	addRectPart(
		"Cang_Terminal_GateHouse",
		"Districts/Cang",
		{ minX = -752, maxX = -738, minZ = 110, maxZ = 132 },
		2.9,
		10.0,
		{ 168, 174, 182 },
		"SmoothPlastic",
		true,
		0,
		{ "BH_District" },
		nil,
		"DistrictMass"
	)
	addRectPart(
		"Cang_Terminal_VehicleApron",
		"Districts/Cang",
		{ minX = -796, maxX = -740, minZ = 136, maxZ = 172 },
		2.9,
		3.02,
		{ 66, 70, 76 },
		"Asphalt",
		true,
		0,
		{ "BH_District", "BH_VehicleApron" },
		nil,
		"DistrictMass"
	)

	-- 11B. Bến / Kè cảng ven bờ biển (trên đất liền Island_Base Z=180..226, KHÔNG vượt ra mặt nước)
	addRectPart(
		"Cang_Wharf_QuayDeck",
		"Districts/Cang",
		{ minX = -884, maxX = -736, minZ = 180, maxZ = 226 },
		2.5,
		3.1,
		{ 126, 128, 134 },
		"Concrete",
		true,
		0,
		{ "BH_District", "BH_Cang_Wharf" },
		nil,
		"DistrictCollidable"
	)
	addRectPart(
		"Cang_Wharf_AccessRamp_E",
		"Districts/Cang",
		{ minX = -736, maxX = -728, minZ = 186, maxZ = 220 },
		2.5,
		3.0,
		{ 74, 76, 82 },
		"Asphalt",
		true,
		0,
		{ "BH_District", "BH_VehicleApron" },
		nil,
		"DistrictCollidable"
	)
	addRectPart(
		"Cang_Wharf_SeaWall",
		"Landmarks/Cang_Landmark",
		{ minX = -884, maxX = -736, minZ = 221, maxZ = 226 },
		3.1,
		4.3,
		{ 148, 150, 156 },
		"Concrete",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)
	for bIdx, bx in { -872, -844, -812, -754 } do
		addRectPart(
			string.format("Cang_Wharf_Bollard_%02d", bIdx),
			"Landmarks/Cang_Landmark",
			{ minX = bx - 2, maxX = bx + 2, minZ = 221.5, maxZ = 225.5 },
			4.3,
			6.2,
			{ 56, 62, 70 },
			"Metal",
			true,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
	end
	addRectPart(
		"Cang_Crane_01",
		"Landmarks/Cang_Landmark",
		{ minX = -860, maxX = -828, minZ = 194, maxZ = 218 },
		3.1,
		24.0,
		{ 206, 132, 48 },
		"Metal",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)
	addRectPart(
		"Cang_Crane_02",
		"Landmarks/Cang_Landmark",
		{ minX = -796, maxX = -764, minZ = 194, maxZ = 218 },
		3.1,
		24.0,
		{ 206, 132, 48 },
		"Metal",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)

	-- 11C. Bãi Container & Luồng xe nối trực tiếp sang Highway Tây
	addRectPart(
		"Cang_ContainerYard_Apron",
		"Districts/Cang",
		{ minX = -690, maxX = -588, minZ = 42, maxZ = 184 },
		2.5,
		2.9,
		{ 84, 88, 94 },
		"Concrete",
		true,
		0,
		{ "BH_District" },
		nil,
		"DistrictCollidable"
	)
	addRectPart(
		"Cang_Yard_VehicleLane_EW",
		"Districts/Cang",
		{ minX = -690, maxX = -588, minZ = 104, maxZ = 122 },
		2.9,
		3.0,
		{ 66, 68, 74 },
		"Asphalt",
		true,
		0,
		{ "BH_District", "BH_VehicleApron" },
		nil,
		"DistrictMass"
	)
	addRectPart(
		"Cang_ContainerYard_Office",
		"Districts/Cang",
		{ minX = -645, maxX = -633, minZ = 48, maxZ = 70 },
		2.9,
		9.5,
		{ 152, 162, 174 },
		"SmoothPlastic",
		true,
		0,
		{ "BH_District" },
		nil,
		"DistrictMass"
	)
	local cangContainerSpecs = {
		{
			name = "Cang_Container_01",
			rect = { minX = -684, maxX = -650, minZ = 46, maxZ = 68 },
			topY = 9.5,
			color = { 194, 102, 68 },
		},
		{
			name = "Cang_Container_02",
			rect = { minX = -684, maxX = -650, minZ = 74, maxZ = 96 },
			topY = 12.5,
			color = { 66, 122, 168 },
		},
		{
			name = "Cang_Container_03",
			rect = { minX = -628, maxX = -594, minZ = 46, maxZ = 68 },
			topY = 12.5,
			color = { 204, 152, 56 },
		},
		{
			name = "Cang_Container_04",
			rect = { minX = -628, maxX = -594, minZ = 74, maxZ = 96 },
			topY = 9.5,
			color = { 72, 148, 128 },
		},
		{
			name = "Cang_Container_05",
			rect = { minX = -684, maxX = -650, minZ = 128, maxZ = 150 },
			topY = 12.5,
			color = { 66, 122, 168 },
		},
		{
			name = "Cang_Container_06",
			rect = { minX = -684, maxX = -650, minZ = 156, maxZ = 178 },
			topY = 9.5,
			color = { 194, 102, 68 },
		},
		{
			name = "Cang_Container_07",
			rect = { minX = -628, maxX = -594, minZ = 128, maxZ = 150 },
			topY = 9.5,
			color = { 72, 148, 128 },
		},
		{
			name = "Cang_Container_08",
			rect = { minX = -628, maxX = -594, minZ = 156, maxZ = 178 },
			topY = 12.5,
			color = { 204, 152, 56 },
		},
	}
	for _, cs in cangContainerSpecs do
		addRectPart(
			cs.name,
			"Districts/Cang",
			cs.rect,
			2.9,
			cs.topY,
			cs.color,
			"Metal",
			true,
			0,
			{ "BH_District" },
			nil,
			"DistrictMass"
		)
	end

	-- 11D. Kho hậu cần Nam & 3 Bệ xe ra vào nối Đường Vành Đai Nam
	addRectPart(
		"Cang_SE_LogisticsApron",
		"Districts/Cang",
		{ minX = -682, maxX = -588, minZ = 236, maxZ = 340 },
		2.5,
		2.9,
		{ 84, 88, 94 },
		"Concrete",
		true,
		0,
		{ "BH_District" },
		nil,
		"DistrictCollidable"
	)
	addRectPart(
		"Cang_SE_Warehouse_Main",
		"Districts/Cang",
		{ minX = -652, maxX = -592, minZ = 242, maxZ = 298 },
		2.9,
		15.0,
		{ 108, 142, 172 },
		"Concrete",
		true,
		0,
		{ "BH_District" },
		nil,
		"DistrictMass"
	)
	addRectPart(
		"Cang_SE_DispatchOffice",
		"Districts/Cang",
		{ minX = -678, maxX = -658, minZ = 242, maxZ = 282 },
		2.9,
		11.0,
		{ 150, 160, 172 },
		"SmoothPlastic",
		true,
		0,
		{ "BH_District" },
		nil,
		"DistrictMass"
	)
	for bayIdx, bayX in { -674, -644, -614 } do
		addRectPart(
			string.format("Cang_SE_TruckBay_%02d", bayIdx),
			"Landmarks/Cang_Landmark",
			{ minX = bayX, maxX = bayX + 20, minZ = 308, maxZ = 332 },
			2.9,
			3.25,
			{ 212, 178, 66 },
			"SmoothPlastic",
			true,
			0,
			{ "BH_Landmark", "BH_VehicleApron" },
			nil,
			"LandmarkDecor"
		)
	end

	-- 12) Các cụm công viên / khuôn viên cây xanh (phía Đông: Bắc, Nam & Dải Cây Xanh giữa)
	local function addParkTrees(landmarkFolder: string, prefix: string, treeCenters: { Pt2D }, baseY: number)
		for tIdx, tc in treeCenters do
			addRectPart(
				string.format("%s_Trunk%02d", prefix, tIdx),
				landmarkFolder,
				{ minX = tc[1] - 1.5, maxX = tc[1] + 1.5, minZ = tc[2] - 1.5, maxZ = tc[2] + 1.5 },
				baseY,
				baseY + 5.5,
				{ 108, 78, 52 },
				"Wood",
				true,
				0,
				{ "BH_Landmark" },
				nil,
				"LandmarkDecor"
			)
			addRectPart(
				string.format("%s_Canopy%02d", prefix, tIdx),
				landmarkFolder,
				{ minX = tc[1] - 7, maxX = tc[1] + 7, minZ = tc[2] - 7, maxZ = tc[2] + 7 },
				baseY + 5.5,
				baseY + 13.0,
				{ 62, 136, 66 },
				"Grass",
				false,
				0,
				{ "BH_Landmark" },
				nil,
				"LandmarkDecor"
			)
		end
	end

	addDistrictModel({
		key = "Khuon_Vien_Cong_Vien_Bac",
		rect = if ParkBuilder ~= nil
			then ParkBuilder.BAC_FOOTPRINT_RECT
			else { minX = 576, maxX = 668, minZ = -220, maxZ = -58 },
		height = 3.0,
		colorRGB = { 86, 168, 76 },
		accessRoad = "Trục Công Viên Đông",
		regionApprox = "Đông-Bắc (+X)",
		signPos = { 570, -139 },
		signFace = { 550, -139 },
		skipDefaultMassing = ParkBuilder ~= nil,
		roofLabelOverride = if ParkBuilder ~= nil
			then {
				ParkBuilder.BAC_ROOF_LABEL_SPEC.cx,
				ParkBuilder.BAC_ROOF_LABEL_SPEC.bottomY,
				ParkBuilder.BAC_ROOF_LABEL_SPEC.cz,
			}
			else nil,
		roofLabelSize = if ParkBuilder ~= nil then ParkBuilder.BAC_ROOF_LABEL_SPEC.size else { 84, 44 },
	})

	addDistrictModel({
		key = "Khuon_Vien_Cong_Vien_Nam",
		rect = if ParkBuilder ~= nil
			then ParkBuilder.NAM_FOOTPRINT_RECT
			else { minX = 576, maxX = 678, minZ = 15, maxZ = 215 },
		height = 3.0,
		colorRGB = { 86, 168, 76 },
		accessRoad = "Trục Công Viên Đông & Stop_04",
		regionApprox = "Đông-Nam (+X)",
		signPos = { 570, 115 },
		signFace = { 550, 115 },
		skipDefaultMassing = ParkBuilder ~= nil,
		roofLabelOverride = if ParkBuilder ~= nil
			then {
				ParkBuilder.NAM_ROOF_LABEL_SPEC.cx,
				ParkBuilder.NAM_ROOF_LABEL_SPEC.bottomY,
				ParkBuilder.NAM_ROOF_LABEL_SPEC.cz,
			}
			else nil,
		roofLabelSize = if ParkBuilder ~= nil then ParkBuilder.NAM_ROOF_LABEL_SPEC.size else { 92, 48 },
	})

	addDistrictModel({
		key = "Cum_Cong_Vien_Cay_Xanh_Dong",
		rect = if ParkBuilder ~= nil
			then ParkBuilder.DONG_FOOTPRINT_RECT
			else { minX = 462, maxX = 526, minZ = 15, maxZ = 365 },
		height = 0.25,
		colorRGB = { 62, 136, 62 },
		footprintColorRGB = { 62, 136, 62 },
		accessRoad = "Đường Công Viên Đông-TT (Z=-20)",
		regionApprox = "Hành lang cây xanh phía Đông",
		signPos = { 494, 4 },
		signFace = { 494, -20 },
		skipDefaultMassing = true,
		roofLabelOverride = if ParkBuilder ~= nil
			then {
				ParkBuilder.DONG_ROOF_LABEL_SPEC.cx,
				ParkBuilder.DONG_ROOF_LABEL_SPEC.bottomY,
				ParkBuilder.DONG_ROOF_LABEL_SPEC.cz,
			}
			else { 494, 2.9, 165 },
		roofLabelSize = if ParkBuilder ~= nil then ParkBuilder.DONG_ROOF_LABEL_SPEC.size else { 58, 44 },
	})
	if ParkBuilder ~= nil then
		for _, pPart in ParkBuilder.build() do
			table.insert(parts, pPart)
		end
	else
		addParkTrees("Landmarks/Khuon_Vien_Cong_Vien_Bac_Landmark", "ParkBac", {
			{ 622, -195 },
			{ 622, -83 },
		}, 5.9)
		addParkTrees("Landmarks/Khuon_Vien_Cong_Vien_Nam_Landmark", "ParkNam", {
			{ 627, 45 },
			{ 627, 185 },
		}, 5.9)
		addRectPart(
			"Cum_Cong_Vien_Cay_Xanh_Dong_BacStrip",
			"Districts/Cum_Cong_Vien_Cay_Xanh_Dong",
			{ minX = 462, maxX = 526, minZ = -275, maxZ = -132 },
			2.5,
			2.9,
			{ 62, 136, 62 },
			"Grass",
			true,
			0,
			{ "BH_District", "BH_GreenSpace" },
			nil,
			"DistrictCollidable"
		)
		addParkTrees("Landmarks/Cum_Cong_Vien_Cay_Xanh_Dong_Landmark", "GreenStrip", {
			{ 494, -205 },
			{ 494, 90 },
			{ 494, 240 },
		}, 2.9)
	end

	-- 13) Khu Metropolitan (Trung tâm / Đông-Nam) — Một District thống nhất gồm 4 ô đô thị modular, đường nội bộ & quảng trường mở
	addDistrictModel({
		key = "Khu_Metropolitan",
		rect = { minX = 218, maxX = 408, minZ = -78, maxZ = 115 },
		height = 0,
		colorRGB = { 104, 120, 148 },
		footprintColorRGB = { 80, 96, 124 },
		accessRoad = "Vành đai Metro & Stop_05",
		regionApprox = "Trung tâm / Đông-Nam",
		signPos = { 120, 357.5 },
		signFace = { 120, 395 },
		skipDefaultMassing = true,
		roofLabelOverride = { 313, 56.0, 16.5 },
		roofLabelSize = { 86, 52 },
	})
	-- 13A. Phân khu NE (Lõi Trung Tâm Tài Chính): 2 đường nội bộ B-N + tháp trung tâm + 4 khối góc + 2 quảng trường mở Bắc/Nam
	local metroInternalStreets = {
		{ name = "Metro_NE_InternalStreet_W", rect = { minX = 258, maxX = 268, minZ = -78, maxZ = 115 } },
		{ name = "Metro_NE_InternalStreet_E", rect = { minX = 358, maxX = 368, minZ = -78, maxZ = 115 } },
		{ name = "Metro_NE_InternalStreet_N", rect = { minX = 268, maxX = 358, minZ = -34, maxZ = -24 } },
		{ name = "Metro_NE_InternalStreet_S", rect = { minX = 268, maxX = 358, minZ = 60, maxZ = 70 } },
		{ name = "Metro_NW_InternalStreet_NS", rect = { minX = 56, maxX = 68, minZ = -24, maxZ = 115 } },
		{ name = "Metro_NW_InternalStreet_EW_W", rect = { minX = -32, maxX = 56, minZ = 40, maxZ = 52 } },
		{ name = "Metro_NW_InternalStreet_EW_E", rect = { minX = 68, maxX = 160, minZ = 40, maxZ = 52 } },
		{ name = "Metro_SW_InternalStreet_NS", rect = { minX = 88, maxX = 100, minZ = 168, maxZ = 240 } },
		{ name = "Metro_SW_InternalStreet_EW", rect = { minX = 56, maxX = 160, minZ = 242, maxZ = 252 } },
		{ name = "Metro_SE_InternalStreet_NS", rect = { minX = 306, maxX = 318, minZ = 168, maxZ = 298 } },
		{ name = "Metro_SE_InternalStreet_EW_W", rect = { minX = 218, maxX = 306, minZ = 226, maxZ = 238 } },
		{ name = "Metro_SE_InternalStreet_EW_E", rect = { minX = 318, maxX = 408, minZ = 226, maxZ = 238 } },
	}
	for _, ms in metroInternalStreets do
		addRectPart(
			ms.name,
			"Districts/Khu_Metropolitan",
			ms.rect,
			2.9,
			3.0,
			{ 58, 62, 70 },
			"Asphalt",
			true,
			0,
			{ "BH_District", "BH_InternalRoad" },
			nil,
			"DistrictMass"
		)
	end

	-- 13B. Các nền đế cho 3 phân khu còn lại (NW, SW vát chéo, SE — tránh hoàn toàn cầu vượt 2 tầng)
	local metroPads = {
		{
			name = "Metro_NW_BasePad",
			rect = { minX = -32, maxX = 160, minZ = -24, maxZ = 115 },
			color = { 80, 96, 124 },
			mat = "Concrete",
		},
		{
			name = "Metro_SW_BasePad_N",
			rect = { minX = 24, maxX = 160, minZ = 168, maxZ = 240 },
			color = { 80, 96, 124 },
			mat = "Concrete",
		},
		{
			name = "Metro_SW_BasePad_S",
			rect = { minX = 56, maxX = 160, minZ = 240, maxZ = 310 },
			color = { 80, 96, 124 },
			mat = "Concrete",
		},
		{
			name = "Metro_SW_OpenEsplanade_S",
			rect = { minX = 82, maxX = 160, minZ = 310, maxZ = 352 },
			color = { 92, 152, 92 },
			mat = "Grass",
		},
		{
			name = "Metro_SE_BasePad",
			rect = { minX = 218, maxX = 408, minZ = 168, maxZ = 298 },
			color = { 80, 96, 124 },
			mat = "Concrete",
		},
	}
	for _, mp in metroPads do
		addRectPart(
			mp.name,
			"Districts/Khu_Metropolitan",
			mp.rect,
			2.5,
			2.9,
			mp.color,
			mp.mat,
			true,
			0,
			{ "BH_District" },
			nil,
			"DistrictCollidable"
		)
	end

	-- 13C. Các ô công trình placeholder modular trên cả 4 góc phần tư của Khu Metropolitan
	local metroBuildings = {
		{
			name = "Metro_NE_Tower_Center",
			rect = { minX = 268, maxX = 358, minZ = -24, maxZ = 60 },
			topY = 40.0,
			color = { 104, 120, 148 },
		},
		{
			name = "Metro_NE_Block_NW",
			rect = { minX = 220, maxX = 256, minZ = -74, maxZ = 10 },
			topY = 25.0,
			color = { 112, 126, 152 },
		},
		{
			name = "Metro_NE_Block_SW",
			rect = { minX = 220, maxX = 256, minZ = 24, maxZ = 111 },
			topY = 19.5,
			color = { 96, 112, 138 },
		},
		{
			name = "Metro_NE_Block_NE",
			rect = { minX = 370, maxX = 406, minZ = -74, maxZ = 10 },
			topY = 29.5,
			color = { 118, 132, 158 },
		},
		{
			name = "Metro_NE_Block_SE",
			rect = { minX = 370, maxX = 406, minZ = 24, maxZ = 111 },
			topY = 33.0,
			color = { 100, 116, 144 },
		},
		{
			name = "Metro_NW_Block_Office_W",
			rect = { minX = -28, maxX = 52, minZ = -20, maxZ = 36 },
			topY = 23.5,
			color = { 98, 114, 142 },
		},
		{
			name = "Metro_NW_Block_Mix_SW",
			rect = { minX = -28, maxX = 52, minZ = 56, maxZ = 111 },
			topY = 28.5,
			color = { 108, 124, 152 },
		},
		{
			name = "Metro_NW_Block_Civic_SE",
			rect = { minX = 72, maxX = 156, minZ = 56, maxZ = 111 },
			topY = 18.5,
			color = { 120, 134, 158 },
		},
		{
			name = "Metro_SW_Block_01_W",
			rect = { minX = 28, maxX = 84, minZ = 172, maxZ = 236 },
			topY = 24.5,
			color = { 110, 126, 154 },
		},
		{
			name = "Metro_SW_Block_02_E",
			rect = { minX = 104, maxX = 156, minZ = 172, maxZ = 236 },
			topY = 31.0,
			color = { 102, 118, 146 },
		},
		{
			name = "Metro_SW_Block_03_Res",
			rect = { minX = 60, maxX = 156, minZ = 256, maxZ = 306 },
			topY = 35.0,
			color = { 114, 130, 158 },
		},
		{
			name = "Metro_SE_Block_01_NW",
			rect = { minX = 222, maxX = 302, minZ = 172, maxZ = 222 },
			topY = 30.0,
			color = { 102, 118, 146 },
		},
		{
			name = "Metro_SE_Block_02_NE",
			rect = { minX = 322, maxX = 404, minZ = 172, maxZ = 222 },
			topY = 22.5,
			color = { 116, 132, 158 },
		},
		{
			name = "Metro_SE_Block_03_SW",
			rect = { minX = 222, maxX = 302, minZ = 242, maxZ = 294 },
			topY = 34.0,
			color = { 106, 122, 150 },
		},
	}
	for _, mb in metroBuildings do
		addRectPart(
			mb.name,
			"Districts/Khu_Metropolitan",
			mb.rect,
			2.9,
			mb.topY,
			mb.color,
			"Concrete",
			true,
			0,
			{ "BH_District" },
			nil,
			"DistrictMass"
		)
	end

	-- 13D. Khối vương miện skyline & không gian mở công cộng (Quảng trường / Công viên nội khu) của Khu Metropolitan
	addRectPart(
		"Metro_SkylineCrown_NE",
		"Landmarks/Khu_Metropolitan_Landmark",
		{ minX = 268, maxX = 358, minZ = -24, maxZ = 60 },
		40.0,
		56.0,
		{ 126, 144, 174 },
		"Concrete",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)
	addRectPart(
		"Metro_SW_RoofPenthouse",
		"Landmarks/Khu_Metropolitan_Landmark",
		{ minX = 76, maxX = 140, minZ = 266, maxZ = 296 },
		35.0,
		41.5,
		{ 136, 154, 184 },
		"Concrete",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)
	addRectPart(
		"Metro_SkylineCrown_SE",
		"Landmarks/Khu_Metropolitan_Landmark",
		{ minX = 234, maxX = 290, minZ = 250, maxZ = 286 },
		34.0,
		46.5,
		{ 126, 144, 174 },
		"Concrete",
		true,
		0,
		{ "BH_Landmark" },
		nil,
		"LandmarkDecor"
	)
	local metroOpenSpaces = {
		{
			name = "Metro_NE_OpenPlaza_North",
			rect = { minX = 268, maxX = 358, minZ = -76, maxZ = -34 },
			botY = 2.9,
			topY = 3.25,
			color = { 92, 152, 92 },
			mat = "Grass",
		},
		{
			name = "Metro_NE_OpenPlaza_South",
			rect = { minX = 268, maxX = 358, minZ = 70, maxZ = 113 },
			botY = 2.9,
			topY = 3.25,
			color = { 176, 180, 188 },
			mat = "Concrete",
		},
		{
			name = "Metro_NW_OpenSquare_Park",
			rect = { minX = 72, maxX = 156, minZ = -20, maxZ = 36 },
			botY = 2.9,
			topY = 3.25,
			color = { 88, 154, 86 },
			mat = "Grass",
		},
		{
			name = "Metro_NW_Square_Monument",
			rect = { minX = 104, maxX = 124, minZ = 0, maxZ = 16 },
			botY = 3.25,
			topY = 9.5,
			color = { 196, 202, 212 },
			mat = "Concrete",
		},
		{
			name = "Metro_SE_OpenPlaza_SE",
			rect = { minX = 322, maxX = 404, minZ = 242, maxZ = 294 },
			botY = 2.9,
			topY = 3.25,
			color = { 92, 152, 92 },
			mat = "Grass",
		},
	}
	for _, osSpec in metroOpenSpaces do
		addRectPart(
			osSpec.name,
			"Landmarks/Khu_Metropolitan_Landmark",
			osSpec.rect,
			osSpec.botY,
			osSpec.topY,
			osSpec.color,
			osSpec.mat,
			true,
			0,
			{ "BH_Landmark", "BH_PublicPlaza" },
			nil,
			"LandmarkDecor"
		)
	end

	-- 14) Sân Bay (phía Nam — đảo đôi KIX)
	local sanBayRect = if AirportBuilder ~= nil
		then AirportBuilder.FOOTPRINT_RECT
		else { minX = -80, maxX = 150, minZ = 605, maxZ = 700 }
	addDistrictModel({
		key = "San_Bay",
		rect = sanBayRect,
		height = 17.6,
		colorRGB = { 168, 182, 198 },
		accessRoad = "Cầu Sân Bay & Vòng quay Destination_Main",
		regionApprox = "Ngoài mép phía Nam (+Z)",
		signPos = { 156, 672 },
		signFace = { 190, 672 },
		skipDefaultMassing = AirportBuilder ~= nil,
		roofLabelOverride = if AirportBuilder ~= nil
			then {
				AirportBuilder.ROOF_LABEL_SPEC.cx,
				AirportBuilder.ROOF_LABEL_SPEC.bottomY,
				AirportBuilder.ROOF_LABEL_SPEC.cz,
			}
			else { 16, 20.5, 652 },
		roofLabelSize = if AirportBuilder ~= nil then AirportBuilder.ROOF_LABEL_SPEC.size else { 150, 54 },
	})
	if AirportBuilder ~= nil then
		for _, aPart in AirportBuilder.build() do
			table.insert(parts, aPart)
		end
	else
		addRectPart(
			"San_Bay_Runway",
			"Districts/San_Bay",
			{ minX = -110, maxX = 490, minZ = 720, maxZ = 755 },
			2.5,
			2.8,
			{ 52, 54, 60 },
			"Asphalt",
			true,
			0,
			{ "BH_District" },
			nil,
			"DistrictCollidable"
		)
		addRectPart(
			"San_Bay_ControlTower",
			"Landmarks/San_Bay_Landmark",
			{ minX = 104, maxX = 128, minZ = 615, maxZ = 639 },
			20.5,
			44.0,
			{ 188, 198, 210 },
			"Concrete",
			true,
			0,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
		addRectPart(
			"San_Bay_TowerCab",
			"Landmarks/San_Bay_Landmark",
			{ minX = 98, maxX = 134, minZ = 609, maxZ = 645 },
			44.0,
			49.5,
			{ 225, 232, 240 },
			"Glass",
			true,
			0.15,
			{ "BH_Landmark" },
			nil,
			"LandmarkDecor"
		)
	end

	-- =========================================================================
	-- 6. ROUTE: DEPOT_MAIN, STOP_01..05, DESTINATION_MAIN, RETURNPOINT
	-- =========================================================================
	addRectPart(
		"BH_Depot_Building",
		"Route/Depot_Main",
		{ minX = -455, maxX = -395, minZ = 225, maxZ = 265 },
		3.0,
		19.0,
		{ 148, 152, 158 },
		"Concrete",
		true,
		0,
		{ "BH_Depot" }
	)
	addRectPart(
		"BH_Depot_SpawnZone",
		"Route/Depot_Main",
		{ minX = -504, maxX = -486, minZ = 280, maxZ = 310 },
		3.05,
		7.05,
		{ 255, 220, 60 },
		"Neon",
		false,
		0.65,
		{ "BH_Depot", "BH_SpawnZone" }
	)

	local stopDefs = {
		{
			id = "Stop_01",
			idx = 1,
			name = "Khu Công Nghiệp",
			zone = { minX = -558, maxX = -542, minZ = -194, maxZ = -166 },
			marker = { minX = -538, maxX = -534, minZ = -182, maxZ = -178 },
		},
		{
			id = "Stop_02",
			idx = 2,
			name = "Sân Vận Động",
			zone = { minX = -302, maxX = -274, minZ = -437.5, maxZ = -424.5 },
			marker = { minX = -313.0, maxX = -310.0, minZ = -419.0, maxZ = -416.8 },
		},
		{
			id = "Stop_03",
			idx = 3,
			name = "Bảo Tàng Lịch Sử",
			zone = { minX = 216, maxX = 244, minZ = -454, maxZ = -438 },
			marker = { minX = 228, maxX = 232, minZ = -434, maxZ = -430 },
		},
		{
			id = "Stop_04",
			idx = 4,
			name = "Khuôn Viên Công Viên",
			zone = { minX = 828, maxX = 844, minZ = 16, maxZ = 44 },
			marker = { minX = 819, maxX = 823, minZ = 28, maxZ = 32 },
		},
		{
			id = "Stop_05",
			idx = 5,
			name = "Khu Metropolitan",
			zone = { minX = 296, maxX = 324, minZ = 358.8, maxZ = 368.8 },
			marker = { minX = 309.0, maxX = 311.5, minZ = 352.4, maxZ = 353.8 },
		},
		{
			id = "Stop_06",
			idx = 6,
			name = "Cảng – Khu Công Nghiệp",
			zone = { minX = -648.0, maxX = -620.0, minZ = -10.2, maxZ = -0.2 },
			marker = { minX = -653.0, maxX = -650.5, minZ = -19.2, maxZ = -17.6 },
		},
	}

	for _, st in stopDefs do
		local attrs = { StopIndex = st.idx, StopName = st.name, DwellTimeSeconds = 8 }
		addRectPart(
			st.id .. "_Zone",
			"Route/Stops/" .. st.id,
			st.zone,
			3.05,
			7.05,
			{ 80, 235, 110 },
			"Neon",
			false,
			0.65,
			{ "BH_Stop", "BH_BoardingZone" },
			attrs
		)
		local markerBottomY = if st.id == "Stop_02" or st.id == "Stop_05" or st.id == "Stop_06" then 3.52 else 2.5
		addRectPart(
			st.id .. "_Marker",
			"Route/Stops/" .. st.id,
			st.marker,
			markerBottomY,
			12.5,
			{ 80, 235, 110 },
			"Neon",
			true,
			0,
			{ "BH_Stop" },
			attrs,
			"DistrictCollidable"
		)
	end

	addRectPart(
		"Destination_Zone",
		"Route/Destination_Main",
		{ minX = 174, maxX = 192, minZ = 626, maxZ = 654 },
		3.05,
		7.05,
		{ 235, 65, 65 },
		"Neon",
		false,
		0.65,
		{ "BH_Destination" }
	)
	addRectPart(
		"Destination_Marker",
		"Route/Destination_Main",
		{ minX = 163, maxX = 169, minZ = 637, maxZ = 643 },
		2.5,
		15.5,
		{ 235, 65, 65 },
		"Neon",
		true,
		0,
		{ "BH_Destination" },
		nil,
		"DistrictCollidable"
	)

	addRectPart(
		"ReturnPoint_Zone",
		"Route/ReturnPoint_Depot",
		{ minX = -164, maxX = -136, minZ = 378, maxZ = 394 },
		3.05,
		7.05,
		{ 255, 165, 50 },
		"Neon",
		false,
		0.65,
		{ "BH_ReturnPoint" }
	)
	addRectPart(
		"ReturnPoint_Marker",
		"Route/ReturnPoint_Depot",
		{ minX = -152, maxX = -148, minZ = 370, maxZ = 374 },
		2.5,
		13.5,
		{ 255, 165, 50 },
		"Neon",
		true,
		0,
		{ "BH_ReturnPoint" },
		nil,
		"DistrictCollidable"
	)

	-- =========================================================================
	-- 6B. MULTI-TIER STREET CORRIDOR UPGRADES
	--   6B.1: Metropolitan 4-Lane South Blvd (Z=395, W_BLVD_4L=56, 68-stud ROW, Stop_05 Bay)
	--   6B.2: Stadium Street (Z=-455, 2-lane through, Stop_02 Bay & >4.5-stud door swing)
	--   6B.3: Secondary 28-stud Corner Flares (22-stud Bus tail-sweep), Crosswalks & Curb Cuts
	-- =========================================================================
	local existingPartsCount = #parts
	local SW_COLOR = { 196, 198, 202 }
	local CURB_RAMP_COLOR = { 216, 206, 182 }
	local TACTILE_COLOR = { 236, 196, 54 }
	local LANE_WHITE = { 242, 244, 248 }
	local CENTER_YELLOW = { 244, 198, 52 }

	local existingEntries: { { spec: PartSpec, aabb: Rect2D } } = {}
	for i = 1, existingPartsCount do
		local b = parts[i]
		if b.polyXZ ~= nil then
			table.insert(existingEntries, { spec = b, aabb = polyAABB(b.polyXZ) })
		end
	end

	local function rangesOverlapLocal(aMin: number, aMax: number, b: Pt2D?): boolean
		if b == nil then
			return true
		end
		return math.min(aMax, b[2]) - math.max(aMin, b[1]) > 1e-2
	end

	local function polyOverlapsExisting(poly: { Pt2D }, yMin: number, yMax: number, checkWater: boolean): boolean
		local aabb = polyAABB(poly)
		for _, entry in existingEntries do
			local b = entry.spec
			local isWater = string.find(b.name, "^Ocean_Water_", 1) ~= nil
			local relevant = if isWater
				then checkWater
				else (
					b.tierGroup == "RoadSurface"
					or b.tierGroup == "DistrictCollidable"
					or b.tierGroup == "DistrictMass"
					or b.tierGroup == "LandmarkDecor"
					or b.tierGroup == "Overpass2Tier"
					or b.tierGroup == "IslandGround"
				)
			if relevant and rectsIntersect2D(aabb, entry.aabb, 1e-2) then
				local yCheck = if b.tierGroup == "RoadSurface" or isWater
					then true
					else rangesOverlapLocal(yMin, yMax, b.yRange)
				if yCheck and polygonsIntersectSAT(poly, b.polyXZ :: { Pt2D }, 1e-2) then
					return true
				end
			end
		end
		return false
	end

	local function registerDynamicPart(startIdx: number)
		for i = startIdx, #parts do
			local b = parts[i]
			if b.polyXZ ~= nil then
				table.insert(existingEntries, { spec = b, aabb = polyAABB(b.polyXZ) })
			end
		end
	end

	local function addSafeRect(
		name: string,
		folder: string,
		r: Rect2D,
		bottomY: number,
		topY: number,
		colorRGB: { number },
		material: string,
		canCollide: boolean,
		tags: { string }?,
		attrs: { [string]: any }?,
		tierGroup: string?,
		checkWater: boolean?,
		opts: RectOpts?
	): boolean
		local poly: { Pt2D } = {
			{ r.minX, r.minZ },
			{ r.maxX, r.minZ },
			{ r.maxX, r.maxZ },
			{ r.minX, r.maxZ },
		}
		if polyOverlapsExisting(poly, bottomY, topY, checkWater == true) then
			return false
		end
		local idxBefore = #parts + 1
		addRectPart(name, folder, r, bottomY, topY, colorRGB, material, canCollide, 0, tags, attrs, tierGroup, opts)
		registerDynamicPart(idxBefore)
		return true
	end

	local function addRoadMarkingRect(
		name: string,
		folder: string,
		r: Rect2D,
		colorRGB: { number },
		tags: { string }?,
		bottomY: number?,
		topY: number?,
		layerName: string?
	)
		local by = bottomY or MARKING_BOTTOM_Y
		local ty = topY or MARKING_TOP_Y
		addRectPart(name, folder, r, by, ty, colorRGB, "SmoothPlastic", false, 0, tags, {
			MarkingLayer = layerName or "Road",
		}, "RoadMarking")
	end

	local function addDashedLineXZ(
		prefix: string,
		folder: string,
		x1: number,
		z1: number,
		x2: number,
		z2: number,
		thickness: number,
		dashLen: number,
		gapLen: number,
		colorRGB: { number },
		tags: { string }?
	)
		local isHoriz = math.abs(x2 - x1) >= math.abs(z2 - z1)
		local span = if isHoriz then math.abs(x2 - x1) else math.abs(z2 - z1)
		local startCoord = if isHoriz then math.min(x1, x2) else math.min(z1, z2)
		local fixedCoord = if isHoriz then (z1 + z2) * 0.5 else (x1 + x2) * 0.5
		local pos = startCoord
		local idx = 0
		while pos < startCoord + span - 0.5 do
			idx += 1
			local segEnd = math.min(pos + dashLen, startCoord + span)
			local r: Rect2D = if isHoriz
				then {
					minX = pos,
					maxX = segEnd,
					minZ = fixedCoord - thickness * 0.5,
					maxZ = fixedCoord + thickness * 0.5,
				}
				else {
					minX = fixedCoord - thickness * 0.5,
					maxX = fixedCoord + thickness * 0.5,
					minZ = pos,
					maxZ = segEnd,
				}
			addRoadMarkingRect(string.format("%s_%02d", prefix, idx), folder, r, colorRGB, tags)
			pos += dashLen + gapLen
		end
	end

	local function addZebraCrosswalk(
		prefix: string,
		folder: string,
		r: Rect2D,
		stripeAlongX: boolean,
		tags: { string }?,
		bottomY: number?,
		topY: number?
	)
		local span = if stripeAlongX then (r.maxZ - r.minZ) else (r.maxX - r.minX)
		local pitch = 3.8
		local stripeW = 1.9
		local n = math.max(3, math.floor((span - 1.0) / pitch))
		local usedSpan = n * stripeW + (n - 1) * (pitch - stripeW)
		local offset = ((if stripeAlongX then r.minZ else r.minX) + (span - usedSpan) * 0.5)
		local idx = 0
		for i = 0, n - 1 do
			idx += 1
			local p0 = offset + i * pitch
			local sr: Rect2D = if stripeAlongX
				then { minX = r.minX, maxX = r.maxX, minZ = p0, maxZ = p0 + stripeW }
				else { minX = p0, maxX = p0 + stripeW, minZ = r.minZ, maxZ = r.maxZ }
			local cwTags = { "BH_RoadMarking", "BH_Crosswalk" }
			if tags ~= nil then
				for _, t in tags do
					table.insert(cwTags, t)
				end
			end
			addRoadMarkingRect(string.format("%s_Bar%02d", prefix, idx), folder, sr, LANE_WHITE, cwTags, bottomY, topY)
		end
	end

	local function addCurbCutRamp(
		name: string,
		folder: string,
		r: Rect2D,
		highSide: "N" | "S" | "W" | "E",
		topY: number,
		tags: { string }?,
		attrs: { [string]: any }?,
		checkWater: boolean?
	): boolean
		local sx = r.maxX - r.minX
		local sz = r.maxZ - r.minZ
		local sy = topY - ROAD_TOP_Y
		if sx < 0.2 or sz < 0.2 or sy < 0.05 then
			return false
		end
		local poly: { Pt2D } = {
			{ r.minX, r.minZ },
			{ r.maxX, r.minZ },
			{ r.maxX, r.maxZ },
			{ r.minX, r.maxZ },
		}
		if polyOverlapsExisting(poly, ROAD_BOTTOM_Y, topY, checkWater == true) then
			return false
		end
		local ccTags = { "BH_Sidewalk", "BH_CurbCut" }
		if tags ~= nil then
			for _, t in tags do
				table.insert(ccTags, t)
			end
		end
		local ccAttrs: { [string]: any } = { IsCurbCut = true, HighSide = highSide }
		if attrs ~= nil then
			for k, v in attrs do
				ccAttrs[k] = v
			end
		end

		local idxBefore = #parts + 1
		addRectPart(
			name .. "_Base",
			folder,
			r,
			ROAD_BOTTOM_Y,
			ROAD_TOP_Y,
			{ 132, 136, 144 },
			"Concrete",
			true,
			0,
			ccTags,
			ccAttrs,
			"DistrictCollidable"
		)

		local cx = (r.minX + r.maxX) * 0.5
		local cz = (r.minZ + r.maxZ) * 0.5
		local cy = (ROAD_TOP_Y + topY) * 0.5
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

		table.insert(parts, {
			name = name .. "_Ramp",
			folder = folder,
			shapeKind = "Wedge",
			pos = { cx, cy, cz },
			size = wedgeSize,
			cframeMatrix = matrix12,
			colorRGB = CURB_RAMP_COLOR,
			material = "Concrete",
			canCollide = true,
			canQuery = true,
			tags = ccTags,
			attributes = ccAttrs,
			tierGroup = "DistrictCollidable",
			yRange = { ROAD_TOP_Y, topY },
			polyXZ = poly,
		})

		-- Bright yellow tactile warning lip along low road-side edge of the curb cut
		local padRect: Rect2D = if highSide == "N"
			then { minX = r.minX + 0.15, maxX = r.maxX - 0.15, minZ = r.maxZ - 0.7, maxZ = r.maxZ - 0.05 }
			elseif highSide == "S" then {
				minX = r.minX + 0.15,
				maxX = r.maxX - 0.15,
				minZ = r.minZ + 0.05,
				maxZ = r.minZ + 0.7,
			}
			elseif highSide == "W" then {
				minX = r.maxX - 0.7,
				maxX = r.maxX - 0.05,
				minZ = r.minZ + 0.15,
				maxZ = r.maxZ - 0.15,
			}
			else { minX = r.minX + 0.05, maxX = r.minX + 0.7, minZ = r.minZ + 0.15, maxZ = r.maxZ - 0.15 }
		addRoadMarkingRect(
			name .. "_TactilePad",
			folder,
			padRect,
			TACTILE_COLOR,
			{ "BH_TactileWarning" },
			MARKING_BOTTOM_Y,
			MARKING_TOP_Y
		)

		registerDynamicPart(idxBefore)
		return true
	end

	local function addStreetlight(
		prefix: string,
		folder: string,
		x: number,
		z: number,
		baseTopY: number,
		armDx: number,
		armDz: number
	)
		local pBot = baseTopY + 0.02
		local armLen = 4.6
		local tipX = x + armDx * armLen
		local tipZ = z + armDz * armLen
		addRectPart(
			prefix .. "_Pole",
			folder,
			{ minX = x - 0.22, maxX = x + 0.22, minZ = z - 0.22, maxZ = z + 0.22 },
			pBot,
			pBot + 16.0,
			{ 72, 78, 88 },
			"Metal",
			true,
			0,
			{ "BH_Streetlight" },
			nil,
			"LandmarkDecor"
		)
		local ax1 = math.min(x + armDx * 0.24, tipX)
		local ax2 = math.max(x + armDx * 0.24, tipX)
		local az1 = math.min(z + armDz * 0.24, tipZ)
		local az2 = math.max(z + armDz * 0.24, tipZ)
		if math.abs(armDx) > 0.5 then
			az1 -= 0.2
			az2 += 0.2
		else
			ax1 -= 0.2
			ax2 += 0.2
		end
		addRectPart(
			prefix .. "_Arm",
			folder,
			{ minX = ax1, maxX = ax2, minZ = az1, maxZ = az2 },
			pBot + 15.54,
			pBot + 15.98,
			{ 72, 78, 88 },
			"Metal",
			true,
			0,
			{ "BH_Streetlight" },
			nil,
			"LandmarkDecor"
		)
		addRectPart(
			prefix .. "_Head",
			folder,
			{ minX = tipX - 0.85, maxX = tipX + 0.85, minZ = tipZ - 1.1, maxZ = tipZ + 1.1 },
			pBot + 15.05,
			pBot + 15.52,
			{ 56, 62, 72 },
			"Metal",
			true,
			0,
			{ "BH_Streetlight" },
			nil,
			"LandmarkDecor"
		)
		addRectPart(
			prefix .. "_Lens",
			folder,
			{ minX = tipX - 0.65, maxX = tipX + 0.65, minZ = tipZ - 0.85, maxZ = tipZ + 0.85 },
			pBot + 14.92,
			pBot + 15.03,
			{ 255, 240, 198 },
			"Neon",
			false,
			0,
			{ "BH_Streetlight" },
			nil,
			"LandmarkDecor"
		)
	end

	-- -------------------------------------------------------------------------
	-- 6B.1: METROPOLITAN 4-LANE SOUTH BOULEVARD (Z=395, W_BLVD_4L=56, 68 ROW)
	-- -------------------------------------------------------------------------
	local metro4Folder = "Roads/Highway_Main/Metro_Boulevard_4L"
	local metroAttrs =
		{ CorridorTier = "Metropolitan4LaneBlvd", LaneCount = 4, CarriagewayWidth = 52, CorridorROW = 68 }

	-- East transition tapers from 4-lane deck (56) at X=463.05 down to 2-lane park highway (34) at X=485
	do
		local idxBefore = #parts + 1
		addRightTriangleXZ(
			"Metro_SE_Taper_N",
			metro4Folder,
			{ 463.07, 377.98 },
			{ 463.07, 367.0 },
			{ 485.0, 377.98 },
			ROAD_BOTTOM_Y,
			ROAD_TOP_Y,
			{ 56, 58, 64 },
			"Asphalt",
			true,
			0,
			{ "BH_Road", "BH_Metro4L" },
			metroAttrs,
			"RoadSurface"
		)
		addRightTriangleXZ(
			"Metro_SE_Taper_S",
			metro4Folder,
			{ 463.07, 412.02 },
			{ 463.07, 423.05 },
			{ 485.0, 412.02 },
			ROAD_BOTTOM_Y,
			ROAD_TOP_Y,
			{ 56, 58, 64 },
			"Asphalt",
			true,
			0,
			{ "BH_Road", "BH_Metro4L" },
			metroAttrs,
			"RoadSurface"
		)
		registerDynamicPart(idxBefore)
	end

	-- Stop_05 Bus Turnout Bay (Z=358.5..366.98, X=272..348 + 20-stud entry/exit tapers)
	addSafeRect(
		"Stop_05_Bay_Apron",
		metro4Folder,
		{ minX = 272.0, maxX = 348.0, minZ = 358.5, maxZ = 366.98 },
		ROAD_BOTTOM_Y,
		ROAD_TOP_Y,
		{ 54, 58, 66 },
		"Asphalt",
		true,
		{ "BH_Road", "BH_BusBay", "BH_Metro4L" },
		metroAttrs,
		"RoadSurface",
		true
	)
	do
		local idxBefore = #parts + 1
		addRightTriangleXZ(
			"Stop_05_Bay_Taper_W",
			metro4Folder,
			{ 272.0, 366.98 },
			{ 252.0, 366.98 },
			{ 272.0, 358.5 },
			ROAD_BOTTOM_Y,
			ROAD_TOP_Y,
			{ 54, 58, 66 },
			"Asphalt",
			true,
			0,
			{ "BH_Road", "BH_BusBay", "BH_Metro4L" },
			metroAttrs,
			"RoadSurface"
		)
		addRightTriangleXZ(
			"Stop_05_Bay_Taper_E",
			metro4Folder,
			{ 348.0, 366.98 },
			{ 368.0, 366.98 },
			{ 348.0, 358.5 },
			ROAD_BOTTOM_Y,
			ROAD_TOP_Y,
			{ 54, 58, 66 },
			"Asphalt",
			true,
			0,
			{ "BH_Road", "BH_BusBay", "BH_Metro4L" },
			metroAttrs,
			"RoadSurface"
		)
		registerDynamicPart(idxBefore)
	end

	-- 4-Lane Carriageway Markings (52 studs: 4x13 lanes at Z=369..382..395..408..421, 2-stud curb shoulders)
	for _, span in { { x1 = 96, x2 = 152 }, { x1 = 228, x2 = 397 } } do
		addRoadMarkingRect(
			string.format("Metro4L_Median_N_%d", span.x1),
			metro4Folder,
			{ minX = span.x1, maxX = span.x2, minZ = 394.3, maxZ = 394.75 },
			CENTER_YELLOW,
			{ "BH_RoadMarking", "BH_Metro4L" }
		)
		addRoadMarkingRect(
			string.format("Metro4L_Median_S_%d", span.x1),
			metro4Folder,
			{ minX = span.x1, maxX = span.x2, minZ = 395.25, maxZ = 395.7 },
			CENTER_YELLOW,
			{ "BH_RoadMarking", "BH_Metro4L" }
		)
		addDashedLineXZ(
			string.format("Metro4L_LaneN_%d", span.x1),
			metro4Folder,
			span.x1,
			382.0,
			span.x2,
			382.0,
			0.38,
			10,
			10,
			LANE_WHITE,
			{ "BH_RoadMarking", "BH_Metro4L" }
		)
		addDashedLineXZ(
			string.format("Metro4L_LaneS_%d", span.x1),
			metro4Folder,
			span.x1,
			408.0,
			span.x2,
			408.0,
			0.38,
			10,
			10,
			LANE_WHITE,
			{ "BH_RoadMarking", "BH_Metro4L" }
		)
		addRoadMarkingRect(
			string.format("Metro4L_EdgeN_%d", span.x1),
			metro4Folder,
			{ minX = span.x1, maxX = span.x2, minZ = 368.8, maxZ = 369.15 },
			LANE_WHITE,
			{ "BH_RoadMarking", "BH_Metro4L" }
		)
		addRoadMarkingRect(
			string.format("Metro4L_EdgeS_%d", span.x1),
			metro4Folder,
			{ minX = span.x1, maxX = span.x2, minZ = 420.85, maxZ = 421.2 },
			LANE_WHITE,
			{ "BH_RoadMarking", "BH_Metro4L" }
		)
	end
	addDashedLineXZ(
		"Stop_05_Bay_Split",
		metro4Folder,
		274,
		367.0,
		346,
		367.0,
		0.45,
		5,
		5,
		CENTER_YELLOW,
		{ "BH_RoadMarking", "BH_BusBay" }
	)

	-- Crosswalks around Airport_Jct (West/East 4-lane, North/South 2-lane) & Metro_SW/SE
	addZebraCrosswalk(
		"Metro4L_CW_SW_E",
		metro4Folder,
		{ minX = 95.0, maxX = 103.0, minZ = 369.5, maxZ = 420.5 },
		true,
		{ "BH_Metro4L" }
	)
	addZebraCrosswalk(
		"Metro4L_CW_Air_W",
		metro4Folder,
		{ minX = 152.5, maxX = 160.5, minZ = 369.5, maxZ = 420.5 },
		true,
		{ "BH_Metro4L" }
	)
	addZebraCrosswalk(
		"Metro4L_CW_Air_E",
		metro4Folder,
		{ minX = 219.5, maxX = 227.5, minZ = 369.5, maxZ = 420.5 },
		true,
		{ "BH_Metro4L" }
	)
	addZebraCrosswalk(
		"Metro4L_CW_Air_N",
		metro4Folder,
		{ minX = 174.5, maxX = 205.5, minZ = 358.0, maxZ = 366.0 },
		false,
		{ "BH_Metro4L" }
	)
	addZebraCrosswalk(
		"Metro4L_CW_Air_S",
		metro4Folder,
		{ minX = 174.5, maxX = 205.5, minZ = 424.0, maxZ = 432.0 },
		false,
		{ "BH_Metro4L" }
	)
	addZebraCrosswalk(
		"Metro4L_CW_SE_W",
		metro4Folder,
		{ minX = 398.0, maxX = 406.0, minZ = 369.5, maxZ = 420.5 },
		true,
		{ "BH_Metro4L" }
	)
	addZebraCrosswalk(
		"Metro4L_CW_SE_N",
		metro4Folder,
		{ minX = 419.5, maxX = 450.5, minZ = 358.0, maxZ = 366.0 },
		false,
		{ "BH_Metro4L" }
	)

	-- Continuous North & South Boulevard Sidewalks + CurbCuts (clearing Metro_SW_SignPos, Overpass_SE=350, Cum_Cong_Vien)
	local metroSidewalks: { { name: string, r: Rect2D, ramp: ("N" | "S" | "W" | "E")? } } = {
		-- North Sidewalks (West stretch + Stop_05 platform + East stretch)
		{ name = "Metro4L_SW_N_West_Ramp", r = { minX = 95.0, maxX = 103.0, minZ = 360.8, maxZ = 366.8 }, ramp = "N" },
		{ name = "Metro4L_SW_N_West_Mid", r = { minX = 103.05, maxX = 152.45, minZ = 360.8, maxZ = 366.8 } },
		{
			name = "Metro4L_SW_N_AirNW_RampS",
			r = { minX = 152.5, maxX = 160.5, minZ = 360.8, maxZ = 366.8 },
			ramp = "N",
		},
		{ name = "Metro4L_SW_N_AirNW_Corner", r = { minX = 160.55, maxX = 169.25, minZ = 360.8, maxZ = 366.8 } },
		{
			name = "Metro4L_SW_N_AirN_RampW",
			r = { minX = 169.3, maxX = 172.8, minZ = 358.0, maxZ = 366.0 },
			ramp = "W",
		},
		{
			name = "Metro4L_SW_N_AirN_RampE",
			r = { minX = 207.2, maxX = 210.7, minZ = 358.0, maxZ = 366.0 },
			ramp = "E",
		},
		{ name = "Metro4L_SW_N_AirNE_Corner", r = { minX = 210.75, maxX = 219.45, minZ = 360.8, maxZ = 366.8 } },
		{
			name = "Metro4L_SW_N_AirNE_RampS",
			r = { minX = 219.5, maxX = 227.5, minZ = 360.8, maxZ = 366.8 },
			ramp = "N",
		},
		{ name = "Metro4L_SW_N_East_1", r = { minX = 227.55, maxX = 251.9, minZ = 360.8, maxZ = 366.8 } },
		{ name = "Metro4L_SW_N_Stop05_LinkW", r = { minX = 251.95, maxX = 263.95, minZ = 352.2, maxZ = 358.3 } },
		{ name = "Stop_05_Platform", r = { minX = 264.0, maxX = 356.0, minZ = 352.2, maxZ = 358.45 } },
		{ name = "Metro4L_SW_N_Stop05_LinkE", r = { minX = 356.05, maxX = 368.0, minZ = 352.2, maxZ = 358.3 } },
		{ name = "Metro4L_SW_N_East_2", r = { minX = 368.05, maxX = 397.95, minZ = 360.8, maxZ = 366.8 } },
		{ name = "Metro4L_SW_N_SE_RampS", r = { minX = 398.0, maxX = 406.0, minZ = 360.8, maxZ = 366.8 }, ramp = "N" },
		{ name = "Metro4L_SW_N_SE_CornerW", r = { minX = 406.05, maxX = 414.25, minZ = 360.8, maxZ = 366.8 } },
		{ name = "Metro4L_SW_N_SE_RampW", r = { minX = 414.3, maxX = 417.8, minZ = 358.0, maxZ = 366.0 }, ramp = "W" },
		{ name = "Metro4L_SW_N_SE_RampE", r = { minX = 452.2, maxX = 455.7, minZ = 358.0, maxZ = 366.0 }, ramp = "E" },

		-- South Sidewalks (continuous from Metro_SW_South through Airport_Jct to Metro_SE_South)
		{ name = "Metro4L_SW_S_West_Ramp", r = { minX = 95.0, maxX = 103.0, minZ = 423.2, maxZ = 429.2 }, ramp = "S" },
		{ name = "Metro4L_SW_S_West_Mid", r = { minX = 103.05, maxX = 152.45, minZ = 423.2, maxZ = 429.2 } },
		{
			name = "Metro4L_SW_S_AirSW_RampN",
			r = { minX = 152.5, maxX = 160.5, minZ = 423.2, maxZ = 429.2 },
			ramp = "S",
		},
		{ name = "Metro4L_SW_S_AirSW_Corner", r = { minX = 160.55, maxX = 169.25, minZ = 423.2, maxZ = 429.2 } },
		{
			name = "Metro4L_SW_S_AirS_RampW",
			r = { minX = 169.3, maxX = 172.8, minZ = 424.0, maxZ = 432.0 },
			ramp = "W",
		},
		{
			name = "Metro4L_SW_S_AirS_RampE",
			r = { minX = 207.2, maxX = 210.7, minZ = 424.0, maxZ = 432.0 },
			ramp = "E",
		},
		{ name = "Metro4L_SW_S_AirSE_Corner", r = { minX = 210.75, maxX = 219.45, minZ = 423.2, maxZ = 429.2 } },
		{
			name = "Metro4L_SW_S_AirSE_RampN",
			r = { minX = 219.5, maxX = 227.5, minZ = 423.2, maxZ = 429.2 },
			ramp = "S",
		},
		{ name = "Metro4L_SW_S_East_Mid", r = { minX = 227.55, maxX = 397.95, minZ = 423.2, maxZ = 429.2 } },
		{ name = "Metro4L_SW_S_SE_RampN", r = { minX = 398.0, maxX = 406.0, minZ = 423.2, maxZ = 429.2 }, ramp = "S" },
		{ name = "Metro4L_SW_S_SE_End", r = { minX = 406.05, maxX = 463.0, minZ = 423.2, maxZ = 429.2 } },
	}

	for _, seg in metroSidewalks do
		if seg.ramp ~= nil then
			addCurbCutRamp(seg.name, metro4Folder, seg.r, seg.ramp, SIDEWALK_TOP_Y, { "BH_Metro4L" }, metroAttrs, true)
		else
			addSafeRect(
				seg.name,
				metro4Folder,
				seg.r,
				ROAD_BOTTOM_Y,
				SIDEWALK_TOP_Y,
				SW_COLOR,
				"Concrete",
				true,
				{ "BH_Sidewalk", "BH_Metro4L" },
				metroAttrs,
				"DistrictCollidable",
				true
			)
		end
	end
	addRoadMarkingRect(
		"Stop_05_Platform_Tactile",
		metro4Folder,
		{ minX = 266.0, maxX = 354.0, minZ = 357.7, maxZ = 358.35 },
		TACTILE_COLOR,
		{ "BH_RoadMarking", "BH_TactileWarning" },
		SIDEWALK_TOP_Y + 0.005,
		SIDEWALK_TOP_Y + 0.058,
		"Platform"
	)

	-- -------------------------------------------------------------------------
	-- 6B.2: STADIUM STREET & STOP_02 BUS BAY + DOOR-SWING CLEARANCE (>= 4.5)
	-- -------------------------------------------------------------------------
	local stmFolder = "Roads/Highway_Main/Stadium_Street"
	local stmAttrs = {
		CorridorTier = "StadiumFrontageStreet",
		LaneCount = 2,
		BusDoorSwingClearance = 4.5,
		StopCurbZ = -424.0,
	}

	-- North Sidewalk (split around West Crosswalk CurbCut at X=-391..-383)
	addSafeRect(
		"Approach_Sidewalk_W",
		stmFolder,
		{ minX = -480.0, maxX = -391.05, minZ = -480.8, maxZ = -472.2 },
		ROAD_BOTTOM_Y,
		STADIUM_SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_StadiumStreet" },
		stmAttrs,
		"DistrictCollidable",
		true
	)
	addCurbCutRamp(
		"Approach_Sidewalk_CW_Ramp",
		stmFolder,
		{ minX = -391.0, maxX = -383.0, minZ = -480.8, maxZ = -472.2 },
		"N",
		STADIUM_SIDEWALK_TOP_Y,
		{ "BH_StadiumStreet" },
		stmAttrs,
		true
	)
	addSafeRect(
		"Approach_Sidewalk_E",
		stmFolder,
		{ minX = -382.95, maxX = -212.0, minZ = -480.8, maxZ = -472.2 },
		ROAD_BOTTOM_Y,
		STADIUM_SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_StadiumStreet" },
		stmAttrs,
		"DistrictCollidable",
		true
	)
	for slIdx, slX in { -453, -381, -313, -245 } do
		addStreetlight(string.format("Streetlight_%d", slIdx), stmFolder, slX, -477.3, STADIUM_SIDEWALK_TOP_Y, 0, 1)
	end

	-- Through-road 2-lane markings & crosswalks (avoiding Stm_N_Jct [-382.05..-347.95])
	addDashedLineXZ(
		"Stadium_Centre_W",
		stmFolder,
		-480,
		-455,
		-394,
		-455,
		0.42,
		9,
		8,
		CENTER_YELLOW,
		{ "BH_RoadMarking", "BH_StadiumStreet" }
	)
	addDashedLineXZ(
		"Stadium_Centre_E",
		stmFolder,
		-344,
		-455,
		-214,
		-455,
		0.42,
		9,
		8,
		CENTER_YELLOW,
		{ "BH_RoadMarking", "BH_StadiumStreet" }
	)
	addRoadMarkingRect(
		"Stadium_LaneEdge_W",
		stmFolder,
		{ minX = -480, maxX = -394, minZ = -470.85, maxZ = -470.55 },
		LANE_WHITE,
		{ "BH_RoadMarking", "BH_StadiumStreet" }
	)
	addRoadMarkingRect(
		"Stadium_LaneEdge_E",
		stmFolder,
		{ minX = -345, maxX = -214, minZ = -470.85, maxZ = -470.55 },
		LANE_WHITE,
		{ "BH_RoadMarking", "BH_StadiumStreet" }
	)
	addZebraCrosswalk(
		"Stadium_Crosswalk_N",
		stmFolder,
		{ minX = -391.0, maxX = -383.0, minZ = -470.0, maxZ = -440.0 },
		true,
		{ "BH_StadiumStreet" }
	)

	-- Stop_02 Dedicated Bus Turnout Bay (X=-330..-248, Z=-437.95..-424.02 + entry/exit wedges)
	addSafeRect(
		"Bay_Apron",
		stmFolder,
		{ minX = -330.0, maxX = -248.0, minZ = -437.95, maxZ = -424.02 },
		ROAD_BOTTOM_Y,
		ROAD_TOP_Y,
		{ 54, 58, 66 },
		"Asphalt",
		true,
		{ "BH_Road", "BH_BusBay", "BH_StadiumStreet" },
		stmAttrs,
		"RoadSurface",
		false
	)
	do
		local idxBefore = #parts + 1
		addRightTriangleXZ(
			"Bay_Entry_Taper",
			stmFolder,
			{ -330.0, -437.95 },
			{ -347.5, -437.95 },
			{ -330.0, -424.02 },
			ROAD_BOTTOM_Y,
			ROAD_TOP_Y,
			{ 54, 58, 66 },
			"Asphalt",
			true,
			0,
			{ "BH_Road", "BH_BusBay", "BH_StadiumStreet" },
			stmAttrs,
			"RoadSurface"
		)
		addRightTriangleXZ(
			"Bay_Exit_Taper",
			stmFolder,
			{ -248.0, -437.95 },
			{ -222.0, -437.95 },
			{ -248.0, -424.02 },
			ROAD_BOTTOM_Y,
			ROAD_TOP_Y,
			{ 54, 58, 66 },
			"Asphalt",
			true,
			0,
			{ "BH_Road", "BH_BusBay", "BH_StadiumStreet" },
			stmAttrs,
			"RoadSurface"
		)
		registerDynamicPart(idxBefore)
	end
	addDashedLineXZ(
		"Bay_Sep_Dash",
		stmFolder,
		-328,
		-438.0,
		-250,
		-438.0,
		0.48,
		5,
		6,
		CENTER_YELLOW,
		{ "BH_RoadMarking", "BH_BusBay" }
	)

	-- Continuous South / Stadium Frontage Sidewalks & Boarding Platform (Z=-424..-410, 14 studs deep)
	-- Link North crosswalk to West Frontage Promenade over north river edge (-437.95..-424.05)
	addCurbCutRamp(
		"Stadium_CW_South_CurbCut",
		stmFolder,
		{ minX = -391.0, maxX = -383.0, minZ = -437.95, maxZ = -434.25 },
		"S",
		STADIUM_SIDEWALK_TOP_Y,
		{ "BH_StadiumStreet" },
		stmAttrs,
		false
	)
	addSafeRect(
		"Stadium_CW_South_PierWalk",
		stmFolder,
		{ minX = -391.5, maxX = -382.5, minZ = -434.2, maxZ = -424.05 },
		ROAD_BOTTOM_Y,
		STADIUM_SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_StadiumStreet" },
		stmAttrs,
		"DistrictCollidable",
		false
	)
	addSafeRect(
		"FrontSidewalk_W",
		stmFolder,
		{ minX = -480.0, maxX = -382.55, minZ = -424.0, maxZ = -410.0 },
		ROAD_BOTTOM_Y,
		STADIUM_SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_StadiumStreet" },
		stmAttrs,
		"DistrictCollidable",
		false
	)
	addCurbCutRamp(
		"FrontSidewalk_W_BridgeRamp",
		stmFolder,
		{ minX = -382.5, maxX = -379.05, minZ = -424.0, maxZ = -410.0 },
		"W",
		STADIUM_SIDEWALK_TOP_Y,
		{ "BH_StadiumStreet" },
		stmAttrs,
		false
	)
	addZebraCrosswalk(
		"Stadium_Bridge_Crosswalk",
		stmFolder,
		{ minX = -377.5, maxX = -352.5, minZ = -421.0, maxZ = -413.0 },
		false,
		{ "BH_StadiumStreet" }
	)
	addCurbCutRamp(
		"FrontSidewalk_E_BridgeRamp",
		stmFolder,
		{ minX = -350.95, maxX = -347.5, minZ = -424.0, maxZ = -410.0 },
		"E",
		STADIUM_SIDEWALK_TOP_Y,
		{ "BH_StadiumStreet" },
		stmAttrs,
		false
	)
	addSafeRect(
		"Boarding_Platform",
		stmFolder,
		{ minX = -347.45, maxX = -218.0, minZ = -424.0, maxZ = -410.0 },
		ROAD_BOTTOM_Y,
		STADIUM_SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_BoardingPlatform", "BH_StadiumStreet" },
		stmAttrs,
		"DistrictCollidable",
		false
	)
	addRoadMarkingRect(
		"Boarding_Platform_Tactile",
		stmFolder,
		{ minX = -344.0, maxX = -222.0, minZ = -423.6, maxZ = -422.85 },
		TACTILE_COLOR,
		{ "BH_RoadMarking", "BH_TactileWarning" },
		STADIUM_SIDEWALK_TOP_Y + 0.005,
		STADIUM_SIDEWALK_TOP_Y + 0.058,
		"Platform"
	)

	-- Footway Bridge & Ring Crosswalk connecting Boarding Platform (Z=-410) to Stadium Gate Forecourt (Z=-353.3)
	addSafeRect(
		"Bridge_Footway",
		stmFolder,
		{ minX = -350.5, maxX = -341.5, minZ = -409.95, maxZ = -392.55 },
		ROAD_BOTTOM_Y,
		STADIUM_SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_PedestrianBridge", "BH_StadiumStreet" },
		stmAttrs,
		"DistrictCollidable",
		false
	)
	addCurbCutRamp(
		"Bridge_Footway_CurbCut",
		stmFolder,
		{ minX = -350.5, maxX = -341.5, minZ = -392.5, maxZ = -389.05 },
		"N",
		STADIUM_SIDEWALK_TOP_Y,
		{ "BH_StadiumStreet" },
		stmAttrs,
		false
	)
	addZebraCrosswalk(
		"Ring_Crossing",
		stmFolder,
		{ minX = -350.0, maxX = -342.0, minZ = -387.5, maxZ = -362.5 },
		true,
		{ "BH_StadiumStreet" }
	)
	addCurbCutRamp(
		"Gate_Forecourt_CurbCut",
		stmFolder,
		{ minX = -350.5, maxX = -341.5, minZ = -360.95, maxZ = -357.5 },
		"S",
		SIDEWALK_TOP_Y,
		{ "BH_StadiumStreet" },
		stmAttrs,
		false
	)
	-- Stops at Z=-353.30 to clear San_Van_Dong_SignPost (-402) and Stadium_Stop_02.rbxl Facade_Fin (-353.025)
	addSafeRect(
		"Gate_Forecourt",
		stmFolder,
		{ minX = -388.0, maxX = -306.0, minZ = -357.45, maxZ = -353.30 },
		ROAD_BOTTOM_Y,
		SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_StadiumGate", "BH_StadiumStreet" },
		stmAttrs,
		"DistrictCollidable",
		false
	)

	-- Piers & Waterfront Safety Railings inside River_Stadium_North channel (Y=0..2.48 avoids IslandGround)
	for _, px in { -458, -422, -388, -338, -318, -298, -278, -258, -238 } do
		for _, pz in { -421.5, -412.5 } do
			addRectPart(
				string.format("Pier_%d_%d", px, math.floor(pz)),
				stmFolder,
				{ minX = px - 1.1, maxX = px + 1.1, minZ = pz - 1.1, maxZ = pz + 1.1 },
				0.0,
				2.48,
				{ 118, 122, 128 },
				"Concrete",
				true,
				0,
				{ "BH_StadiumStreet", "BH_BridgePier" },
				nil,
				"LandmarkDecor"
			)
		end
	end
	addRectPart(
		"Quay_Rail_E_Upper",
		stmFolder,
		{ minX = -340.5, maxX = -220.0, minZ = -410.55, maxZ = -410.25 },
		6.55,
		6.82,
		{ 78, 84, 94 },
		"Metal",
		true,
		0,
		{ "BH_StadiumStreet" },
		nil,
		"LandmarkDecor"
	)
	addRectPart(
		"Quay_Rail_W_Upper",
		stmFolder,
		{ minX = -476.0, maxX = -384.0, minZ = -410.55, maxZ = -410.25 },
		6.55,
		6.82,
		{ 78, 84, 94 },
		"Metal",
		true,
		0,
		{ "BH_StadiumStreet" },
		nil,
		"LandmarkDecor"
	)
	for rpIdx, rpx in { -474, -444, -414, -386, -338, -318, -298, -278, -258, -238, -222 } do
		addRectPart(
			string.format("Quay_Post_%02d", rpIdx),
			stmFolder,
			{ minX = rpx - 0.18, maxX = rpx + 0.18, minZ = -410.95, maxZ = -410.58 },
			STADIUM_SIDEWALK_TOP_Y + 0.02,
			6.82,
			{ 78, 84, 94 },
			"Metal",
			true,
			0,
			{ "BH_StadiumStreet" },
			nil,
			"LandmarkDecor"
		)
	end
	addRectPart(
		"Bridge_Rail_Upper",
		stmFolder,
		{ minX = -342.1, maxX = -341.8, minZ = -409.5, maxZ = -393.0 },
		6.55,
		6.82,
		{ 78, 84, 94 },
		"Metal",
		true,
		0,
		{ "BH_StadiumStreet" },
		nil,
		"LandmarkDecor"
	)

	-- Stop_02 Shelter & Signage (STRICTLY Z >= -419.45 => >= 4.55 studs behind Z=-424 curb!)
	local stop02Folder = "Route/Stops/Stop_02"
	local stop02ShelterAttrs = { StopIndex = 2, MinDoorSwingClearance = 4.5, ActualClearanceFromCurb = 4.62 }
	addRectPart(
		"Stop_Flag",
		stop02Folder,
		{ minX = -309.95, maxX = -305.5, minZ = -418.1, maxZ = -417.7 },
		10.2,
		12.48,
		{ 28, 134, 72 },
		"SmoothPlastic",
		true,
		0,
		{ "BH_Stop", "BH_StadiumStreet" },
		stop02ShelterAttrs,
		"LandmarkDecor",
		{
			surfaceSign = {
				face = "Front",
				text = "TRẠM 02 | SÂN VẬN ĐỘNG",
				bgRGB = { 22, 64, 40 },
				textRGB = { 255, 255, 255 },
				accentRGB = { 80, 235, 110 },
			},
		}
	)
	addRectPart(
		"Shelter_Roof",
		stop02Folder,
		{ minX = -304.0, maxX = -272.0, minZ = -419.05, maxZ = -411.4 },
		13.02,
		13.77,
		{ 48, 56, 70 },
		"Metal",
		true,
		0,
		{ "BH_Stop", "BH_Shelter" },
		stop02ShelterAttrs,
		"LandmarkDecor"
	)
	addRectPart(
		"Shelter_Fascia",
		stop02Folder,
		{ minX = -304.0, maxX = -272.0, minZ = -419.25, maxZ = -419.07 },
		12.2,
		13.0,
		{ 22, 118, 64 },
		"SmoothPlastic",
		true,
		0,
		{ "BH_Stop", "BH_Shelter" },
		stop02ShelterAttrs,
		"LandmarkDecor"
	)
	addRectPart(
		"Station_Name",
		stop02Folder,
		{ minX = -297.0, maxX = -279.0, minZ = -419.48, maxZ = -419.27 },
		12.22,
		12.98,
		{ 22, 26, 36 },
		"SmoothPlastic",
		true,
		0,
		{ "BH_Stop", "BH_Shelter" },
		stop02ShelterAttrs,
		"LandmarkDecor",
		{
			surfaceSign = {
				face = "Front",
				text = "BUS BAY 02 - STADIUM",
				bgRGB = { 18, 28, 38 },
				textRGB = { 255, 255, 255 },
				accentRGB = { 80, 235, 110 },
			},
		}
	)
	for fIdx, fx in { -301.0, -288.0, -275.0 } do
		addRectPart(
			string.format("Shelter_Frame_%d", fIdx),
			stop02Folder,
			{ minX = fx - 0.28, maxX = fx + 0.28, minZ = -413.45, maxZ = -412.9 },
			STADIUM_SIDEWALK_TOP_Y + 0.02,
			13.0,
			{ 56, 62, 74 },
			"Metal",
			true,
			0,
			{ "BH_Stop", "BH_Shelter" },
			stop02ShelterAttrs,
			"LandmarkDecor"
		)
		addRectPart(
			string.format("Shelter_Bracket_%d", fIdx),
			stop02Folder,
			{ minX = fx - 0.28, maxX = fx + 0.28, minZ = -419.0, maxZ = -413.48 },
			12.42,
			12.98,
			{ 56, 62, 74 },
			"Metal",
			true,
			0,
			{ "BH_Stop", "BH_Shelter" },
			stop02ShelterAttrs,
			"LandmarkDecor"
		)
	end
	for gIdx, gxSpan in { { -300.65, -288.35 }, { -287.65, -275.35 } } do
		local bMid = (gxSpan[1] + gxSpan[2]) * 0.5
		addRectPart(
			string.format("Shelter_Glass_%d", gIdx),
			stop02Folder,
			{ minX = gxSpan[1], maxX = gxSpan[2], minZ = -412.88, maxZ = -412.66 },
			4.2,
			11.2,
			{ 164, 212, 232 },
			"Glass",
			true,
			0,
			{ "BH_Stop", "BH_Shelter" },
			stop02ShelterAttrs,
			"LandmarkDecor"
		)
		addRectPart(
			string.format("Bench_Foot_%d", gIdx),
			stop02Folder,
			{ minX = bMid - 2.4, maxX = bMid + 2.4, minZ = -415.4, maxZ = -414.7 },
			STADIUM_SIDEWALK_TOP_Y + 0.02,
			4.95,
			{ 72, 78, 88 },
			"Metal",
			true,
			0,
			{ "BH_Stop", "BH_Shelter" },
			stop02ShelterAttrs,
			"LandmarkDecor"
		)
		addRectPart(
			string.format("Bench_%d", gIdx),
			stop02Folder,
			{ minX = bMid - 4.5, maxX = bMid + 4.5, minZ = -415.85, maxZ = -414.25 },
			4.97,
			5.35,
			{ 168, 122, 78 },
			"Wood",
			true,
			0,
			{ "BH_Stop", "BH_Shelter" },
			stop02ShelterAttrs,
			"LandmarkDecor"
		)
	end

	-- -------------------------------------------------------------------------
	-- 6B.3: SECONDARY 28-STUD ROADS & ENTRANCES (Corner Flares, Crosswalks, Curb Cuts)
	-- -------------------------------------------------------------------------
	local secFolder = "Roads/Highway_Main/Secondary_Access"
	local secAttrs = { CorridorTier = "Secondary28", LaneCount = 2, RoadWidth = W_SEC, BusTailSweepLeg = 10 }

	-- Systematic 10-stud corner turn flares across orthogonal junctions (for 10x22 Bus tail-sweep)
	local sortedJctNodes: { string } = {}
	for nodeId in jctOrthoRects do
		table.insert(sortedJctNodes, nodeId)
	end
	table.sort(sortedJctNodes)

	for _, nodeId in sortedJctNodes do
		local jInfo = jctOrthoRects[nodeId]
		local hasSec = false
		local incPosX: IncidentEdge? = nil
		local incNegX: IncidentEdge? = nil
		local incPosZ: IncidentEdge? = nil
		local incNegZ: IncidentEdge? = nil
		for _, inc in jInfo.inc do
			local e = straightEdges[inc.edgeIdx]
			if e.tier == "Secondary" or e.width == W_SEC then
				hasSec = true
			end
			if inc.dirX > 0.5 then
				incPosX = inc
			elseif inc.dirX < -0.5 then
				incNegX = inc
			elseif inc.dirZ > 0.5 then
				incPosZ = inc
			elseif inc.dirZ < -0.5 then
				incNegZ = inc
			end
		end
		if hasSec then
			local vPt = nodes[nodeId]
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local ex = if sx > 0 then incPosX else incNegX
					local ez = if sz > 0 then incPosZ else incNegZ
					if ex ~= nil and ez ~= nil then
						local leg = 10.0
						local hX = vPt[1] + sx * (jInfo.rx + 0.02)
						local hZ = vPt[2] + sz * (ex.halfW + 0.02)
						local legX = leg
						local legZ = if math.abs(ex.halfW - jInfo.rz) < 0.25 then leg else (jInfo.rz - ex.halfW)
						if legZ >= 2.0 and math.abs(ez.halfW - jInfo.rx) < 0.25 then
							local tryPoly: { Pt2D } = {
								{ hX, hZ },
								{ hX + sx * legX, hZ },
								{ hX, hZ + sz * legZ },
							}
							if not polyOverlapsExisting(tryPoly, ROAD_BOTTOM_Y, ROAD_TOP_Y, true) then
								local qName = string.format(
									"CornerFlare_%s_%s%s",
									nodeId,
									if sx > 0 then "E" else "W",
									if sz > 0 then "S" else "N"
								)
								local idxBefore = #parts + 1
								addRightTriangleXZ(
									qName,
									secFolder,
									{ hX, hZ },
									{ hX + sx * legX, hZ },
									{ hX, hZ + sz * legZ },
									ROAD_BOTTOM_Y,
									ROAD_TOP_Y,
									{ 56, 58, 64 },
									"Asphalt",
									true,
									0,
									{ "BH_Road", "BH_CornerFlare" },
									secAttrs,
									"RoadSurface"
								)
								registerDynamicPart(idxBefore)
							end
						end
					end
				end
			end
		end
	end

	-- Secondary & Facility Crosswalks + Dropped Curbs + Entry Sidewalk Aprons
	local facilityCrossings: {
		{
			id: string,
			cwRect: Rect2D,
			stripeX: boolean,
			sidewalks: { { suffix: string, r: Rect2D, ramp: ("N" | "S" | "W" | "E")? } },
		}
	} =
		{
			-- Stop_01 (Khu Công Nghiệp / Cơ Quan)
			{
				id = "Stop01_CN",
				cwRect = { minX = -575.5, maxX = -544.5, minZ = -164.0, maxZ = -156.0 },
				stripeX = false,
				sidewalks = {
					{ suffix = "SW_W_Pad", r = { minX = -584.0, maxX = -577.2, minZ = -192.0, maxZ = -164.05 } },
					{ suffix = "SW_W", r = { minX = -584.0, maxX = -577.2, minZ = -164.0, maxZ = -156.0 }, ramp = "E" },
					{ suffix = "SW_E", r = { minX = -542.8, maxX = -531.0, minZ = -164.0, maxZ = -156.0 }, ramp = "W" },
					{ suffix = "SW_E_S", r = { minX = -542.8, maxX = -531.0, minZ = -177.0, maxZ = -164.05 } },
				},
			},
			-- Stop_03 (Bảo Tàng Lịch Sử & Khu Đô Thị Thể Thao Bắc)
			{
				id = "Stop03_Museum",
				cwRect = { minX = 194.0, maxX = 202.0, minZ = -470.5, maxZ = -439.5 },
				stripeX = true,
				sidewalks = {
					{
						suffix = "SW_N_Ramp",
						r = { minX = 194.0, maxX = 202.0, minZ = -480.0, maxZ = -472.2 },
						ramp = "N",
					},
					{ suffix = "SW_N_Pad", r = { minX = 180.0, maxX = 193.95, minZ = -480.0, maxZ = -472.2 } },
					{
						suffix = "SW_S_Ramp",
						r = { minX = 194.0, maxX = 202.0, minZ = -437.8, maxZ = -430.0 },
						ramp = "S",
					},
					{ suffix = "SW_S_Bay", r = { minX = 202.05, maxX = 227.5, minZ = -437.8, maxZ = -430.0 } },
					{ suffix = "SW_S_BayE", r = { minX = 232.5, maxX = 258.0, minZ = -437.8, maxZ = -430.0 } },
				},
			},
			-- Stop_04 (Khuôn Viên Công Viên Nam)
			{
				id = "Stop04_Park",
				cwRect = { minX = 829.5, maxX = 860.5, minZ = 2.0, maxZ = 10.0 },
				stripeX = false,
				sidewalks = {
					{ suffix = "SW_W_Ramp", r = { minX = 816.0, maxX = 827.8, minZ = 2.0, maxZ = 10.0 }, ramp = "E" },
					{ suffix = "SW_W_N", r = { minX = 816.0, maxX = 827.8, minZ = 10.05, maxZ = 27.5 } },
					{ suffix = "SW_W_S", r = { minX = 816.0, maxX = 827.8, minZ = 32.5, maxZ = 54.0 } },
				},
			},
			-- Depot_Main North & South Service Crosswalks across Depot Spine
			{
				id = "Depot_Service",
				cwRect = { minX = -507.5, maxX = -482.5, minZ = 236.0, maxZ = 244.0 },
				stripeX = false,
				sidewalks = {
					{ suffix = "SW_W_N", r = { minX = -516.0, maxX = -509.2, minZ = 236.0, maxZ = 244.0 }, ramp = "E" },
					{ suffix = "SW_W_Mid", r = { minX = -516.0, maxX = -509.2, minZ = 244.05, maxZ = 269.95 } },
					{ suffix = "SW_W_S", r = { minX = -516.0, maxX = -509.2, minZ = 270.0, maxZ = 278.0 }, ramp = "E" },
				},
			},
			-- Cảng Internal Harbor Yard Crossing (Cang_Mid_W -> Cang_Mid_E)
			{
				id = "Cang_Yard",
				cwRect = { minX = -670.0, maxX = -662.0, minZ = 197.5, maxZ = 222.5 },
				stripeX = true,
				sidewalks = {
					{
						suffix = "SW_N_Ramp",
						r = { minX = -670.0, maxX = -662.0, minZ = 191.0, maxZ = 195.8 },
						ramp = "N",
					},
					{
						suffix = "SW_S_Ramp",
						r = { minX = -670.0, maxX = -662.0, minZ = 224.2, maxZ = 230.0 },
						ramp = "S",
					},
				},
			},
			-- Khu Bệnh Viện 1 East Secondary Entrance Crossing (X=-195 corridor -> Bệnh Viện 1)
			{
				id = "Hospital1_Jct",
				cwRect = { minX = -207.5, maxX = -182.5, minZ = -165.0, maxZ = -157.0 },
				stripeX = false,
				sidewalks = {
					{
						suffix = "SW_W_Ramp",
						r = { minX = -216.0, maxX = -209.2, minZ = -165.0, maxZ = -157.0 },
						ramp = "E",
					},
					{
						suffix = "SW_E_Ramp",
						r = { minX = -179.8, maxX = -172.0, minZ = -165.0, maxZ = -157.0 },
						ramp = "W",
					},
				},
			},
			-- Khu Bệnh Viện 2 Entrance Crossing (Hospital2_S Z=95)
			{
				id = "Hospital2_Ent",
				cwRect = { minX = -152.0, maxX = -144.0, minZ = 82.5, maxZ = 107.5 },
				stripeX = true,
				sidewalks = {
					{
						suffix = "SW_N_Ramp",
						r = { minX = -152.0, maxX = -144.0, minZ = 75.0, maxZ = 80.8 },
						ramp = "N",
					},
					{
						suffix = "SW_S_Ramp",
						r = { minX = -152.0, maxX = -144.0, minZ = 109.2, maxZ = 115.0 },
						ramp = "S",
					},
				},
			},
			-- Khuôn Viên Đại Học South Crossing (Uni -> Metro Spine)
			{
				id = "DaiHoc_South",
				cwRect = { minX = 115.0, maxX = 123.0, minZ = -120.5, maxZ = -89.5 },
				stripeX = true,
				sidewalks = {
					{
						suffix = "SW_N_Ramp",
						r = { minX = 115.0, maxX = 123.0, minZ = -128.0, maxZ = -122.2 },
						ramp = "N",
					},
					{ suffix = "SW_N_Pad", r = { minX = 123.05, maxX = 165.0, minZ = -128.0, maxZ = -122.2 } },
					{
						suffix = "SW_S_Ramp",
						r = { minX = 115.0, maxX = 123.0, minZ = -87.8, maxZ = -82.0 },
						ramp = "S",
					},
				},
			},
			-- Nhà Thờ Đức Bà South Access Crossing
			{
				id = "NhaTho_South",
				cwRect = { minX = -142.0, maxX = -134.0, minZ = 379.5, maxZ = 410.5 },
				stripeX = true,
				sidewalks = {
					{
						suffix = "SW_N_Ramp",
						r = { minX = -142.0, maxX = -134.0, minZ = 372.0, maxZ = 377.8 },
						ramp = "N",
					},
					{
						suffix = "SW_S_Ramp",
						r = { minX = -142.0, maxX = -134.0, minZ = 412.2, maxZ = 418.0 },
						ramp = "S",
					},
				},
			},
		}

	addZebraCrosswalk(
		"Depot_South_CW",
		secFolder,
		{ minX = -507.5, maxX = -482.5, minZ = 270.0, maxZ = 278.0 },
		false,
		{ "BH_Secondary" }
	)

	for _, fc in facilityCrossings do
		addZebraCrosswalk("Sec_CW_" .. fc.id, secFolder, fc.cwRect, fc.stripeX, { "BH_Secondary" })
		for _, sw in fc.sidewalks do
			local pName = "Sec_" .. fc.id .. "_" .. sw.suffix
			if sw.ramp ~= nil then
				addCurbCutRamp(pName, secFolder, sw.r, sw.ramp, SIDEWALK_TOP_Y, { "BH_Secondary" }, secAttrs, true)
			else
				addSafeRect(
					pName,
					secFolder,
					sw.r,
					ROAD_BOTTOM_Y,
					SIDEWALK_TOP_Y,
					SW_COLOR,
					"Concrete",
					true,
					{ "BH_Sidewalk", "BH_Secondary" },
					secAttrs,
					"DistrictCollidable",
					true
				)
			end
		end
	end

	-- -------------------------------------------------------------------------
	-- 6B.4: STOP_06 (Cảng <-> Khu Công Nghiệp, trục Z=10 giữa Cang_NW và West_Ind_S)
	-- -------------------------------------------------------------------------
	local stop06RoadFolder = "Roads/Highway_Main/Secondary_Access"
	local stop06Attrs = {
		CorridorTier = "Secondary28",
		BusDoorSwingClearance = 4.5,
		StopCurbZ = -12.5,
		ConnectsDistricts = "Cang <-> Khu_Cong_Nghiep",
	}
	addSafeRect(
		"Stop_06_Bay_Apron",
		stop06RoadFolder,
		{ minX = -658.0, maxX = -610.0, minZ = -12.5, maxZ = -4.02 },
		ROAD_BOTTOM_Y,
		ROAD_TOP_Y,
		{ 54, 58, 66 },
		"Asphalt",
		true,
		{ "BH_Road", "BH_BusBay", "BH_Secondary" },
		stop06Attrs,
		"RoadSurface",
		true
	)
	do
		local idxBefore = #parts + 1
		addRightTriangleXZ(
			"Stop_06_Bay_Taper_W",
			stop06RoadFolder,
			{ -658.0, -4.02 },
			{ -674.0, -4.02 },
			{ -658.0, -12.5 },
			ROAD_BOTTOM_Y,
			ROAD_TOP_Y,
			{ 54, 58, 66 },
			"Asphalt",
			true,
			0,
			{ "BH_Road", "BH_BusBay", "BH_Secondary" },
			stop06Attrs,
			"RoadSurface"
		)
		addRightTriangleXZ(
			"Stop_06_Bay_Taper_E",
			stop06RoadFolder,
			{ -610.0, -4.02 },
			{ -594.0, -4.02 },
			{ -610.0, -12.5 },
			ROAD_BOTTOM_Y,
			ROAD_TOP_Y,
			{ 54, 58, 66 },
			"Asphalt",
			true,
			0,
			{ "BH_Road", "BH_BusBay", "BH_Secondary" },
			stop06Attrs,
			"RoadSurface"
		)
		registerDynamicPart(idxBefore)
	end
	addDashedLineXZ(
		"Stop_06_Bay_Split",
		stop06RoadFolder,
		-656.0,
		-4.0,
		-612.0,
		-4.0,
		0.45,
		5,
		5,
		CENTER_YELLOW,
		{ "BH_RoadMarking", "BH_BusBay" }
	)
	addSafeRect(
		"Stop_06_Platform",
		stop06RoadFolder,
		{ minX = -664.0, maxX = -600.0, minZ = -22.5, maxZ = -12.5 },
		ROAD_BOTTOM_Y,
		SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_BoardingPlatform", "BH_Secondary" },
		stop06Attrs,
		"DistrictCollidable",
		true
	)
	addRoadMarkingRect(
		"Stop_06_Platform_Tactile",
		stop06RoadFolder,
		{ minX = -660.0, maxX = -604.0, minZ = -13.2, maxZ = -12.6 },
		TACTILE_COLOR,
		{ "BH_RoadMarking", "BH_TactileWarning" },
		SIDEWALK_TOP_Y + 0.005,
		SIDEWALK_TOP_Y + 0.058,
		"Platform"
	)
	addSafeRect(
		"Stop_06_KCN_Path",
		stop06RoadFolder,
		{ minX = -638.0, maxX = -622.0, minZ = -24.98, maxZ = -22.52 },
		ROAD_BOTTOM_Y,
		SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_Secondary" },
		stop06Attrs,
		"DistrictCollidable",
		true
	)
	addZebraCrosswalk(
		"Sec_CW_Stop06_PortKCN",
		stop06RoadFolder,
		{ minX = -684.0, maxX = -676.0, minZ = -3.5, maxZ = 23.5 },
		true,
		{ "BH_Secondary" }
	)
	addCurbCutRamp(
		"Stop_06_CW_CurbCut_N",
		stop06RoadFolder,
		{ minX = -684.0, maxX = -676.0, minZ = -10.0, maxZ = -4.05 },
		"N",
		SIDEWALK_TOP_Y,
		{ "BH_Secondary" },
		stop06Attrs,
		true
	)
	addSafeRect(
		"Stop_06_CW_WalkN",
		stop06RoadFolder,
		{ minX = -684.0, maxX = -675.95, minZ = -22.5, maxZ = -10.05 },
		ROAD_BOTTOM_Y,
		SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_Secondary" },
		stop06Attrs,
		"DistrictCollidable",
		true
	)
	addSafeRect(
		"Stop_06_CW_LinkN",
		stop06RoadFolder,
		{ minX = -675.9, maxX = -664.05, minZ = -22.5, maxZ = -12.55 },
		ROAD_BOTTOM_Y,
		SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_Secondary" },
		stop06Attrs,
		"DistrictCollidable",
		true
	)
	addCurbCutRamp(
		"Stop_06_CW_CurbCut_S",
		stop06RoadFolder,
		{ minX = -684.0, maxX = -676.0, minZ = 24.05, maxZ = 30.0 },
		"S",
		SIDEWALK_TOP_Y,
		{ "BH_Secondary" },
		stop06Attrs,
		true
	)
	addSafeRect(
		"Stop_06_Cang_Apron",
		stop06RoadFolder,
		{ minX = -684.0, maxX = -634.0, minZ = 30.05, maxZ = 36.0 },
		ROAD_BOTTOM_Y,
		SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_Secondary" },
		stop06Attrs,
		"DistrictCollidable",
		true
	)
	addSafeRect(
		"Stop_06_Cang_OfficeWalk",
		stop06RoadFolder,
		{ minX = -645.0, maxX = -634.0, minZ = 36.05, maxZ = 41.8 },
		ROAD_BOTTOM_Y,
		SIDEWALK_TOP_Y,
		SW_COLOR,
		"Concrete",
		true,
		{ "BH_Sidewalk", "BH_Secondary" },
		stop06Attrs,
		"DistrictCollidable",
		true
	)

	-- Stop_06 Shelter & Signage (STRICTLY maxZ <= -17.0 => >= 4.5 studs clear from curb Z=-12.5, facing +Z South)
	local stop06Folder = "Route/Stops/Stop_06"
	local stop06ShelterAttrs = { StopIndex = 6, MinDoorSwingClearance = 4.5, ActualClearanceFromCurb = 4.5 }
	addRectPart(
		"Stop_06_Flag",
		stop06Folder,
		{ minX = -650.45, maxX = -646.0, minZ = -18.6, maxZ = -18.2 },
		10.2,
		12.48,
		{ 28, 134, 72 },
		"SmoothPlastic",
		true,
		0,
		{ "BH_Stop", "BH_Secondary" },
		stop06ShelterAttrs,
		"LandmarkDecor",
		{
			surfaceSign = {
				face = "Back",
				text = "TRẠM 06 | CẢNG - KCN",
				bgRGB = { 22, 64, 40 },
				textRGB = { 255, 255, 255 },
				accentRGB = { 80, 235, 110 },
			},
		}
	)
	addRectPart(
		"Stop_06_Shelter_Roof",
		stop06Folder,
		{ minX = -646.0, maxX = -622.0, minZ = -22.2, maxZ = -17.2 },
		13.02,
		13.77,
		{ 48, 56, 70 },
		"Metal",
		true,
		0,
		{ "BH_Stop", "BH_Shelter" },
		stop06ShelterAttrs,
		"LandmarkDecor"
	)
	addRectPart(
		"Stop_06_Shelter_Fascia",
		stop06Folder,
		{ minX = -646.0, maxX = -622.0, minZ = -17.35, maxZ = -17.18 },
		12.2,
		13.0,
		{ 22, 118, 64 },
		"SmoothPlastic",
		true,
		0,
		{ "BH_Stop", "BH_Shelter" },
		stop06ShelterAttrs,
		"LandmarkDecor"
	)
	addRectPart(
		"Stop_06_Station_Name",
		stop06Folder,
		{ minX = -642.0, maxX = -626.0, minZ = -17.16, maxZ = -17.0 },
		12.22,
		12.98,
		{ 22, 26, 36 },
		"SmoothPlastic",
		true,
		0,
		{ "BH_Stop", "BH_Shelter" },
		stop06ShelterAttrs,
		"LandmarkDecor",
		{
			surfaceSign = {
				face = "Back",
				text = "BUS BAY 06 - CẢNG / KCN",
				bgRGB = { 18, 28, 38 },
				textRGB = { 255, 255, 255 },
				accentRGB = { 80, 235, 110 },
			},
		}
	)
	for fIdx, fx in { -644.0, -634.0, -624.0 } do
		addRectPart(
			string.format("Stop_06_Shelter_Frame_%d", fIdx),
			stop06Folder,
			{ minX = fx - 0.28, maxX = fx + 0.28, minZ = -21.6, maxZ = -21.05 },
			SIDEWALK_TOP_Y + 0.02,
			13.0,
			{ 56, 62, 74 },
			"Metal",
			true,
			0,
			{ "BH_Stop", "BH_Shelter" },
			stop06ShelterAttrs,
			"LandmarkDecor"
		)
		addRectPart(
			string.format("Stop_06_Shelter_Bracket_%d", fIdx),
			stop06Folder,
			{ minX = fx - 0.28, maxX = fx + 0.28, minZ = -21.03, maxZ = -17.38 },
			12.42,
			12.98,
			{ 56, 62, 74 },
			"Metal",
			true,
			0,
			{ "BH_Stop", "BH_Shelter" },
			stop06ShelterAttrs,
			"LandmarkDecor"
		)
	end
	addRectPart(
		"Stop_06_Shelter_Windscreen",
		stop06Folder,
		{ minX = -643.6, maxX = -624.4, minZ = -21.95, maxZ = -21.7 },
		4.2,
		11.2,
		{ 164, 212, 232 },
		"Glass",
		true,
		0,
		{ "BH_Stop", "BH_Shelter" },
		stop06ShelterAttrs,
		"LandmarkDecor"
	)
	addRectPart(
		"Stop_06_Bench_Foot_1",
		stop06Folder,
		{ minX = -638.5, maxX = -636.8, minZ = -20.5, maxZ = -19.8 },
		SIDEWALK_TOP_Y + 0.02,
		4.95,
		{ 72, 78, 88 },
		"Metal",
		true,
		0,
		{ "BH_Stop", "BH_Shelter" },
		stop06ShelterAttrs,
		"LandmarkDecor"
	)
	addRectPart(
		"Stop_06_Bench_Foot_2",
		stop06Folder,
		{ minX = -631.2, maxX = -629.5, minZ = -20.5, maxZ = -19.8 },
		SIDEWALK_TOP_Y + 0.02,
		4.95,
		{ 72, 78, 88 },
		"Metal",
		true,
		0,
		{ "BH_Stop", "BH_Shelter" },
		stop06ShelterAttrs,
		"LandmarkDecor"
	)
	addRectPart(
		"Stop_06_Bench",
		stop06Folder,
		{ minX = -639.5, maxX = -628.5, minZ = -20.8, maxZ = -19.2 },
		4.97,
		5.35,
		{ 168, 122, 78 },
		"Wood",
		true,
		0,
		{ "BH_Stop", "BH_Shelter" },
		stop06ShelterAttrs,
		"LandmarkDecor"
	)

	return {
		boxes = parts,
		nodes = nodes,
		straightEdges = straightEdges,
		arcModules = arcModules,
		spawnLocationPos = { -468, 3.0, 295 },
		depotSpawnCenter = { -495, 3.0, 295 },
		stopCount = #stopDefs,
		segmentCount = segCounter,
		junctionCount = jctCounter,
		guideCount = guideCounter,
	}
end

function Builder.auditLayout(layout: any): (boolean, { string })
	local errors: { string } = {}
	type PolyEntry = { name: string, poly: { Pt2D }, aabb: Rect2D, yRange: Pt2D? }
	type OverpassEntry = {
		name: string,
		polyXZ: { Pt2D },
		aabbXZ: Rect2D,
		polyXY: { Pt2D },
		aabbXY: Rect2D,
		yRange: Pt2D,
		zRange: Pt2D,
	}
	type OccluderEntry = {
		name: string,
		poly: { Pt2D },
		aabb: Rect2D,
		yRange: Pt2D,
		tierGroup: string,
		isTree: boolean,
	}
	local roadPolys: { PolyEntry } = {}
	local districtPolys: { PolyEntry } = {}
	local districtMassPolys: { PolyEntry } = {}
	local landmarkDecorPolys: { PolyEntry } = {}
	local islandPolys: { PolyEntry } = {}
	local guidePolys: { PolyEntry } = {}
	local markingPolys: { { name: string, yRange: Pt2D?, layer: string } } = {}
	local corridorCounts = {
		metro4Edges = 0,
		stop05Bay = 0,
		stop05Platform = 0,
		stop02Bay = 0,
		stop02Platform = 0,
		stop06Bay = 0,
		stop06Platform = 0,
		kcnFenceParts = 0,
		cornerFlares = 0,
		curbCuts = 0,
		crosswalks = 0,
	}
	local stop02ZoneSpec: PartSpec? = nil
	local stop02BaySpec: PartSpec? = nil
	local stop02ShelterViolations: { string } = {}
	local stop06ZoneSpec: PartSpec? = nil
	local stop06BaySpec: PartSpec? = nil
	local stop06ShelterViolations: { string } = {}
	local overpassItems: { OverpassEntry } = {}
	local occluderPolys: { OccluderEntry } = {}
	local waterPolys: { PolyEntry } = {}
	local cangPolys: { PolyEntry } = {}
	local metroPolys: { PolyEntry } = {}
	local modelPrimarySet: { [string]: boolean } = {}
	local expectedPivotModels: { [string]: boolean } = {}
	local districtFolderKeys: { [string]: boolean } = {}
	local landmarkFolderKeys: { [string]: boolean } = {}
	local footprintSpecs: { [string]: PartSpec } = {}
	local roofLabelSpecs: { [string]: PartSpec } = {}
	local signBoardSpecs: { [string]: PartSpec } = {}
	local signPostSpecs: { [string]: PartSpec } = {}

	for _, b: PartSpec in layout.boxes do
		local dModel = string.match(b.folder, "^(Districts/[^/]+)$") or string.match(b.folder, "^(Landmarks/[^/]+)$")
		if dModel ~= nil then
			expectedPivotModels[dModel] = true
			if b.isPrimaryPart then
				modelPrimarySet[dModel] = true
			end
		end
		local distKey = string.match(b.folder, "^Districts/([^/]+)$")
		if distKey ~= nil then
			districtFolderKeys[distKey] = true
			if b.name == distKey .. "_Footprint" then
				footprintSpecs[distKey] = b
			end
		end
		local lmKey = string.match(b.folder, "^Landmarks/([^/]+)_Landmark$")
		if lmKey ~= nil then
			landmarkFolderKeys[lmKey] = true
			if b.name == lmKey .. "_RoofLabel" then
				roofLabelSpecs[lmKey] = b
			elseif b.name == lmKey .. "_SignBoard" then
				signBoardSpecs[lmKey] = b
			elseif b.name == lmKey .. "_SignPost" then
				signPostSpecs[lmKey] = b
			end
		end

		if b.polyXZ ~= nil then
			local aabb = polyAABB(b.polyXZ)
			if b.tierGroup == "RoadSurface" then
				table.insert(roadPolys, { name = b.name, poly = b.polyXZ, aabb = aabb, yRange = b.yRange })
			elseif b.tierGroup == "DistrictCollidable" then
				table.insert(districtPolys, { name = b.name, poly = b.polyXZ, aabb = aabb, yRange = b.yRange })
			elseif b.tierGroup == "DistrictMass" then
				table.insert(districtMassPolys, { name = b.name, poly = b.polyXZ, aabb = aabb, yRange = b.yRange })
			elseif b.tierGroup == "LandmarkDecor" then
				table.insert(landmarkDecorPolys, { name = b.name, poly = b.polyXZ, aabb = aabb, yRange = b.yRange })
			elseif b.tierGroup == "IslandGround" then
				table.insert(islandPolys, { name = b.name, poly = b.polyXZ, aabb = aabb, yRange = b.yRange })
			elseif b.tierGroup == "GuideOverlay" then
				table.insert(guidePolys, { name = b.name, poly = b.polyXZ, aabb = aabb, yRange = b.yRange })
			elseif b.tierGroup == "RoadMarking" then
				local layer = if b.attributes ~= nil and b.attributes.MarkingLayer ~= nil
					then tostring(b.attributes.MarkingLayer)
					else "Road"
				table.insert(markingPolys, { name = b.name, yRange = b.yRange, layer = layer })
			elseif string.find(b.name, "^Ocean_Water_") ~= nil then
				table.insert(waterPolys, { name = b.name, poly = b.polyXZ, aabb = aabb, yRange = b.yRange })
			elseif b.tierGroup == "Overpass2Tier" and b.polyXY ~= nil and b.yRange ~= nil and b.zRange ~= nil then
				table.insert(overpassItems, {
					name = b.name,
					polyXZ = b.polyXZ,
					aabbXZ = aabb,
					polyXY = b.polyXY,
					aabbXY = polyAABB(b.polyXY),
					yRange = b.yRange,
					zRange = b.zRange,
				})
			end

			if
				b.yRange ~= nil
				and (
					b.tierGroup == "RoadSurface"
					or b.tierGroup == "Overpass2Tier"
					or b.tierGroup == "DistrictMass"
					or b.tierGroup == "DistrictCollidable"
					or (b.tierGroup == "LandmarkDecor" and string.find(b.name, "_RoofLabel$", 1) == nil)
				)
			then
				local isTree = (string.find(b.name, "_Trunk", 1, true) ~= nil)
					or (string.find(b.name, "_Canopy", 1, true) ~= nil)
				table.insert(occluderPolys, {
					name = b.name,
					poly = b.polyXZ,
					aabb = aabb,
					yRange = b.yRange,
					tierGroup = b.tierGroup or "",
					isTree = isTree,
				})
			end
			if b.folder == "Districts/Cang" or b.folder == "Landmarks/Cang_Landmark" then
				table.insert(cangPolys, { name = b.name, poly = b.polyXZ, aabb = aabb, yRange = b.yRange })
			elseif b.folder == "Districts/Khu_Metropolitan" or b.folder == "Landmarks/Khu_Metropolitan_Landmark" then
				table.insert(metroPolys, { name = b.name, poly = b.polyXZ, aabb = aabb, yRange = b.yRange })
			end
		end
	end

	-- 0. Verify every District and Landmark Model defines an explicit PrimaryPart & WorldPivot
	for mPath in expectedPivotModels do
		if not modelPrimarySet[mPath] then
			table.insert(errors, string.format("Missing PrimaryPart/WorldPivot on model '%s'", mPath))
		end
	end

	-- 0b. Verify 1:1 LabelRegistry coverage across all 14 requirement groups, 0 invented labels, and TODO tagging
	local coveredGroups: { [number]: boolean } = {}
	for _, reg in LabelRegistry.ENTRIES do
		coveredGroups[reg.requirementGroup] = true
		local fp = footprintSpecs[reg.key]
		local rl = roofLabelSpecs[reg.key]
		local sb = signBoardSpecs[reg.key]
		local sp = signPostSpecs[reg.key]
		if fp == nil or rl == nil or sb == nil or sp == nil then
			table.insert(errors, string.format("Missing District/Sign components for registered key '%s'", reg.key))
		else
			local fpAttrs = fp.attributes or {}
			local sbAttrs = sb.attributes or {}
			if fpAttrs.LabelStatus ~= reg.labelStatus or fpAttrs.IsTodo ~= reg.isTodo then
				table.insert(errors, string.format("Mismatched LabelRegistry attributes on '%s_Footprint'", reg.key))
			end
			if reg.isTodo then
				if fpAttrs.TodoTag ~= reg.todoTag or sbAttrs.IsTodo ~= true or sbAttrs.TodoTag ~= reg.todoTag then
					table.insert(errors, string.format("Missing TODO attributes/tag on '%s'", reg.key))
				end
				local roofTxt = if rl.surfaceSign then rl.surfaceSign.text else ""
				local signTxt = if sb.surfaceSign then sb.surfaceSign.text else ""
				if string.find(roofTxt, "TODO", 1, true) == nil or string.find(signTxt, "TODO", 1, true) == nil then
					table.insert(
						errors,
						string.format("TODO district '%s' missing visible 'TODO' marker in sign text", reg.key)
					)
				end
			end
		end
	end
	for g = 1, LabelRegistry.REQUIREMENT_GROUP_COUNT do
		if not coveredGroups[g] then
			table.insert(errors, string.format("Requirement group %d missing from built districts", g))
		end
	end
	for dk in districtFolderKeys do
		if LabelRegistry.BY_KEY[dk] == nil then
			table.insert(errors, string.format("Undocumented District folder '%s' not found in LabelRegistry", dk))
		end
	end
	for lk in landmarkFolderKeys do
		if LabelRegistry.BY_KEY[lk] == nil then
			table.insert(
				errors,
				string.format("Undocumented Landmark folder '%s_Landmark' not found in LabelRegistry", lk)
			)
		end
	end

	local function rangesOverlap(a: Pt2D?, b: Pt2D?, tol: number?): boolean
		if a == nil or b == nil then
			return true
		end
		local eps = tol or 1e-2
		return math.min(a[2], b[2]) - math.max(a[1], b[1]) > eps
	end

	-- 1. 2D SAT verification across ALL road pieces, curve wedges, junction triangles & Depot Apron (0 overlaps!)
	for i = 1, #roadPolys do
		local ra = roadPolys[i]
		for j = i + 1, #roadPolys do
			local rb = roadPolys[j]
			if rectsIntersect2D(ra.aabb, rb.aabb, 1e-2) and polygonsIntersectSAT(ra.poly, rb.poly, 1e-2) then
				table.insert(errors, string.format("Same-elevation road overlap: %s vs %s", ra.name, rb.name))
			end
		end
	end

	local function pointOnRoad(px: number, pz: number): boolean
		for _, r in roadPolys do
			if
				px >= r.aabb.minX - 0.1
				and px <= r.aabb.maxX + 0.1
				and pz >= r.aabb.minZ - 0.1
				and pz <= r.aabb.maxZ + 0.1
				and pointInPoly2D(px, pz, r.poly, 0.1)
			then
				return true
			end
		end
		return false
	end

	-- 1b. Verify full edge width continuity, curved chord fidelity, and zero pinched outer Junction miter corners
	local incCheck: { [string]: { { ang: number, w: number } } } = {}
	for nodeId in layout.nodes do
		incCheck[nodeId] = {}
	end
	for _, e in layout.straightEdges do
		local pa, pb = layout.nodes[e.a], layout.nodes[e.b]
		local dx, dz = pb[1] - pa[1], pb[2] - pa[2]
		local len = math.sqrt(dx * dx + dz * dz)
		local nx, nz = -dz / len, dx / len
		table.insert(incCheck[e.a], { ang = math.atan2(dz, dx), w = e.width })
		table.insert(incCheck[e.b], { ang = math.atan2(-dz, -dx), w = e.width })
		local steps = math.max(2, math.ceil(len / 4))
		local hwCheck = e.width * 0.5 - 0.5
		for s = 0, steps do
			local t = s / steps
			local px, pz = pa[1] + dx * t, pa[2] + dz * t
			if not pointOnRoad(px, pz) then
				table.insert(errors, string.format("Centerline road gap on %s->%s at (%.1f, %.1f)", e.a, e.b, px, pz))
				break
			end
			if (t * len > 25) and ((1 - t) * len > 25) then
				if
					not pointOnRoad(px + nx * hwCheck, pz + nz * hwCheck)
					or not pointOnRoad(px - nx * hwCheck, pz - nz * hwCheck)
				then
					table.insert(
						errors,
						string.format("Road edge width gap on %s->%s at (%.1f, %.1f)", e.a, e.b, px, pz)
					)
					break
				end
			end
		end
	end
	for nodeId, incList in incCheck do
		if #incList >= 2 then
			table.sort(incList, function(a, b)
				return a.ang < b.ang
			end)
			local p = layout.nodes[nodeId]
			for i = 1, #incList do
				local a1 = incList[i].ang
				local a2 = incList[(i % #incList) + 1].ang
				local diff = (a2 - a1) % (2 * math.pi)
				local midAng = a1 + diff * 0.5
				local hwReq = math.min(incList[i].w, incList[(i % #incList) + 1].w) * 0.5
				local maxClear = 0
				for r = 1, math.ceil(hwReq) do
					if pointOnRoad(p[1] + math.cos(midAng) * r, p[2] + math.sin(midAng) * r) then
						maxClear = r
					else
						break
					end
				end
				if maxClear < hwReq - 0.5 then
					table.insert(
						errors,
						string.format(
							"Pinched outer Junction corner at %s sector %d (clear=%d < %.1f)",
							nodeId,
							i,
							maxClear,
							hwReq
						)
					)
				end
			end
		end
	end
	for _, arc in layout.arcModules do
		local steps = arc.slices * 6
		local hwCheck = arc.width * 0.5 - 0.8
		for s = 0, steps do
			local ang = math.rad(arc.startDeg + (arc.endDeg - arc.startDeg) * (s / steps))
			local ux, uz = math.cos(ang), math.sin(ang)
			local cx, cz = arc.cx + ux * arc.radius, arc.cz + uz * arc.radius
			if
				not pointOnRoad(cx, cz)
				or not pointOnRoad(cx - ux * hwCheck, cz - uz * hwCheck)
				or not pointOnRoad(cx + ux * hwCheck, cz + uz * hwCheck)
			then
				table.insert(errors, string.format("Arc seam/width gap on %s at deg=%.1f", arc.note, math.deg(ang)))
				break
			end
		end
	end

	-- 2. Verify ZERO collidable District / Roadside Signboard / Marker intersections with road surface or neighboring footprints
	for _, d in districtPolys do
		for _, rd in roadPolys do
			if rectsIntersect2D(d.aabb, rd.aabb, 1e-2) and polygonsIntersectSAT(d.poly, rd.poly, 1e-2) then
				table.insert(errors, string.format("District/Sign/Marker %s overlaps road %s", d.name, rd.name))
			end
		end
	end
	for i = 1, #districtPolys do
		local da = districtPolys[i]
		for j = i + 1, #districtPolys do
			local db = districtPolys[j]
			if
				rangesOverlap(da.yRange, db.yRange, 1e-2)
				and rectsIntersect2D(da.aabb, db.aabb, 1e-2)
				and polygonsIntersectSAT(da.poly, db.poly, 1e-2)
			then
				table.insert(errors, string.format("District/Sign overlap: %s vs %s", da.name, db.name))
			end
		end
	end

	-- 2b. Verify DistrictMass & LandmarkDecor have ZERO 3D overlap against Roads, Footprints, and each other
	for _, dm in districtMassPolys do
		for _, rd in roadPolys do
			if
				rangesOverlap(dm.yRange, rd.yRange, 1e-2)
				and rectsIntersect2D(dm.aabb, rd.aabb, 1e-2)
				and polygonsIntersectSAT(dm.poly, rd.poly, 1e-2)
			then
				table.insert(errors, string.format("DistrictMass %s overlaps road %s", dm.name, rd.name))
			end
		end
		for _, fp in districtPolys do
			if
				rangesOverlap(dm.yRange, fp.yRange, 1e-2)
				and rectsIntersect2D(dm.aabb, fp.aabb, 1e-2)
				and polygonsIntersectSAT(dm.poly, fp.poly, 1e-2)
			then
				table.insert(errors, string.format("DistrictMass %s penetrates %s", dm.name, fp.name))
			end
		end
	end
	for _, ld in landmarkDecorPolys do
		for _, rd in roadPolys do
			if
				rangesOverlap(ld.yRange, rd.yRange, 1e-2)
				and rectsIntersect2D(ld.aabb, rd.aabb, 1e-2)
				and polygonsIntersectSAT(ld.poly, rd.poly, 1e-2)
			then
				table.insert(errors, string.format("LandmarkDecor %s overlaps road %s", ld.name, rd.name))
			end
		end
		for _, fp in districtPolys do
			if
				rangesOverlap(ld.yRange, fp.yRange, 1e-2)
				and rectsIntersect2D(ld.aabb, fp.aabb, 1e-2)
				and polygonsIntersectSAT(ld.poly, fp.poly, 1e-2)
			then
				table.insert(errors, string.format("LandmarkDecor %s overlaps %s", ld.name, fp.name))
			end
		end
		for _, dm in districtMassPolys do
			if
				rangesOverlap(ld.yRange, dm.yRange, 1e-2)
				and rectsIntersect2D(ld.aabb, dm.aabb, 1e-2)
				and polygonsIntersectSAT(ld.poly, dm.poly, 1e-2)
			then
				table.insert(errors, string.format("LandmarkDecor %s penetrates %s", ld.name, dm.name))
			end
		end
	end
	for i = 1, #landmarkDecorPolys do
		local la = landmarkDecorPolys[i]
		for j = i + 1, #landmarkDecorPolys do
			local lb = landmarkDecorPolys[j]
			if
				rangesOverlap(la.yRange, lb.yRange, 1e-2)
				and rectsIntersect2D(la.aabb, lb.aabb, 1e-2)
				and polygonsIntersectSAT(la.poly, lb.poly, 1e-2)
			then
				table.insert(errors, string.format("LandmarkDecor self-overlap: %s vs %s", la.name, lb.name))
			end
		end
	end

	-- 2c. Verify top-down non-occlusion of every RoofLabel & SignBoard against roads, overpasses, trees, and taller structures
	local function checkTopDownOcclusion(labelSpec: PartSpec?, ownerKey: string, skipSignPostName: string?)
		if labelSpec == nil or labelSpec.polyXZ == nil or labelSpec.yRange == nil then
			return
		end
		local lblPoly = labelSpec.polyXZ
		local lblAabb = polyAABB(lblPoly)
		local lblBottomY = labelSpec.yRange[1]
		for _, occ in occluderPolys do
			if occ.name == labelSpec.name or (skipSignPostName ~= nil and occ.name == skipSignPostName) then
				continue
			end
			local mustClearTopDown = (occ.tierGroup == "RoadSurface")
				or (occ.tierGroup == "Overpass2Tier")
				or occ.isTree
				or (occ.yRange[2] > lblBottomY + 1e-2)
			if
				mustClearTopDown
				and rectsIntersect2D(lblAabb, occ.aabb, 1e-2)
				and polygonsIntersectSAT(lblPoly, occ.poly, 1e-2)
			then
				table.insert(
					errors,
					string.format(
						"Top-down label occlusion (%s): %s occluded by %s",
						ownerKey,
						labelSpec.name,
						occ.name
					)
				)
			end
		end
	end

	for key, rl in roofLabelSpecs do
		checkTopDownOcclusion(rl, key, nil)
	end
	for key, sb in signBoardSpecs do
		checkTopDownOcclusion(sb, key, key .. "_SignPost")
	end

	-- 2d. Verify every District Footprint has direct unobstructed road access within <= 25 studs
	local function distPointToSegment2D(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
		local vx, vz = bx - ax, bz - az
		local wx, wz = px - ax, pz - az
		local lenSq = vx * vx + vz * vz
		local t = if lenSq > 1e-9 then math.clamp((wx * vx + wz * vz) / lenSq, 0, 1) else 0
		local projX, projZ = ax + t * vx, az + t * vz
		return math.sqrt((px - projX) ^ 2 + (pz - projZ) ^ 2)
	end

	local function distPointToAABB2D(px: number, pz: number, box: Rect2D): number
		local dx = math.max(box.minX - px, 0, px - box.maxX)
		local dz = math.max(box.minZ - pz, 0, pz - box.maxZ)
		return math.sqrt(dx * dx + dz * dz)
	end

	local function distPolyToAABB2D(poly: { Pt2D }, box: Rect2D): number
		local corners = {
			{ box.minX, box.minZ },
			{ box.maxX, box.minZ },
			{ box.maxX, box.maxZ },
			{ box.minX, box.maxZ },
		}
		if polygonsIntersectSAT(poly, corners, 1e-4) then
			return 0
		end
		local minDist = math.huge
		local n = #poly
		for idx = 1, n do
			local pa = poly[idx]
			local pb = poly[(idx % n) + 1]
			local dVert = distPointToAABB2D(pa[1], pa[2], box)
			if dVert < minDist then
				minDist = dVert
			end
			for _, corner in corners do
				local dCorner = distPointToSegment2D(corner[1], corner[2], pa[1], pa[2], pb[1], pb[2])
				if dCorner < minDist then
					minDist = dCorner
				end
			end
		end
		return minDist
	end

	for key, fp in footprintSpecs do
		if fp.polyXZ ~= nil then
			local fpAabb = polyAABB(fp.polyXZ)
			local minRoadDist = math.huge
			for _, rd in roadPolys do
				local d = distPolyToAABB2D(rd.poly, fpAabb)
				if d < minRoadDist then
					minRoadDist = d
				end
			end
			if minRoadDist > 25.0 then
				table.insert(
					errors,
					string.format(
						"District footprint '%s' exceeds 25-stud road access distance (%.1f studs)",
						key,
						minRoadDist
					)
				)
			end
		end
	end

	-- 2e. Verify Cảng stays strictly inside coastline (0 parts jutting over water) & Metropolitan clears 2-tier overpasses
	for _, cp in cangPolys do
		for _, wp in waterPolys do
			if rectsIntersect2D(cp.aabb, wp.aabb, 1e-2) and polygonsIntersectSAT(cp.poly, wp.poly, 1e-2) then
				table.insert(
					errors,
					string.format("Cang part extends past coastline onto water %s: %s", wp.name, cp.name)
				)
			end
		end
	end
	for _, mp in metroPolys do
		for _, ov in overpassItems do
			if rectsIntersect2D(mp.aabb, ov.aabbXZ, 1e-2) and polygonsIntersectSAT(mp.poly, ov.polyXZ, 1e-2) then
				table.insert(
					errors,
					string.format("Khu_Metropolitan part intersects Overpass2Tier %s: %s", ov.name, mp.name)
				)
			end
		end
	end

	-- 2f. Verify Multi-Tier Street Upgrades (4L Metro Blvd, Stadium St Stop_02 door-swing >= 4.5, Secondary Flares & CurbCuts)
	for _, e in layout.straightEdges do
		if e.width == W_BLVD_4L then
			corridorCounts.metro4Edges += 1
		end
	end
	for _, b: PartSpec in layout.boxes do
		if b.name == "Stop_05_Bay_Apron" then
			corridorCounts.stop05Bay += 1
		elseif b.name == "Stop_05_Platform" then
			corridorCounts.stop05Platform += 1
		elseif b.name == "Bay_Apron" then
			corridorCounts.stop02Bay += 1
			stop02BaySpec = b
		elseif b.name == "Boarding_Platform" then
			corridorCounts.stop02Platform += 1
		elseif b.name == "Stop_02_Zone" then
			stop02ZoneSpec = b
		elseif b.name == "Stop_06_Bay_Apron" then
			corridorCounts.stop06Bay += 1
			stop06BaySpec = b
		elseif b.name == "Stop_06_Platform" then
			corridorCounts.stop06Platform += 1
		elseif b.name == "Stop_06_Zone" then
			stop06ZoneSpec = b
		elseif b.tags ~= nil and table.find(b.tags, "BH_PerimeterFence") ~= nil then
			corridorCounts.kcnFenceParts += 1
		elseif string.find(b.name, "^CornerFlare_") ~= nil then
			corridorCounts.cornerFlares += 1
		elseif b.attributes ~= nil and b.attributes.IsCurbCut then
			corridorCounts.curbCuts += 1
		elseif b.tags ~= nil and table.find(b.tags, "BH_Crosswalk") ~= nil then
			corridorCounts.crosswalks += 1
		end
		if b.folder == "Route/Stops/Stop_02" and b.name ~= "Stop_02_Zone" and b.polyXZ ~= nil then
			local sb = polyAABB(b.polyXZ)
			if sb.minZ < -424.0 + 4.5 then
				table.insert(stop02ShelterViolations, string.format("%s minZ=%.2f (< -419.5)", b.name, sb.minZ))
			end
		end
		if b.folder == "Route/Stops/Stop_06" and b.name ~= "Stop_06_Zone" and b.polyXZ ~= nil then
			local sb = polyAABB(b.polyXZ)
			if sb.maxZ > -12.5 - 4.5 then
				table.insert(stop06ShelterViolations, string.format("%s maxZ=%.2f (> -17.0)", b.name, sb.maxZ))
			end
		end
	end
	for _, mk in markingPolys do
		if mk.layer == "Road" and mk.yRange ~= nil then
			if mk.yRange[1] <= ROAD_TOP_Y + 0.002 or mk.yRange[2] >= GUIDE_BOTTOM_Y - 0.002 then
				table.insert(
					errors,
					string.format(
						"RoadMarking %s Y=[%.3f,%.3f] not isolated in (%.2f, %.2f)",
						mk.name,
						mk.yRange[1],
						mk.yRange[2],
						ROAD_TOP_Y,
						GUIDE_BOTTOM_Y
					)
				)
			end
		end
	end
	if corridorCounts.metro4Edges < 2 or corridorCounts.stop05Bay < 1 or corridorCounts.stop05Platform < 1 then
		table.insert(errors, "Missing 4-lane Metropolitan South Boulevard segments, Stop_05 bay, or Stop_05 platform")
	end
	if
		corridorCounts.stop02Bay < 1
		or corridorCounts.stop02Platform < 1
		or stop02BaySpec == nil
		or stop02ZoneSpec == nil
	then
		table.insert(errors, "Missing Stop_02 Bus turnout bay, Boarding_Platform, or boarding zone")
	else
		local bayRect = polyAABB(stop02BaySpec.polyXZ :: { Pt2D })
		local zRect = polyAABB(stop02ZoneSpec.polyXZ :: { Pt2D })
		if (bayRect.maxX - bayRect.minX) < 26 then
			table.insert(errors, "Stop_02 Bay_Apron too short for 22-stud bus")
		end
		if zRect.minX < bayRect.minX or zRect.maxX > bayRect.maxX or zRect.maxZ > -424.0 then
			table.insert(errors, "Stop_02_Zone falls outside recessed Bus turnout bay")
		end
	end
	if #stop02ShelterViolations > 0 then
		table.insert(
			errors,
			"Stop_02 door-swing violation (< 4.5 studs from curb Z=-424): "
				.. table.concat(stop02ShelterViolations, ", ")
		)
	end
	if
		corridorCounts.stop06Bay < 1
		or corridorCounts.stop06Platform < 1
		or stop06BaySpec == nil
		or stop06ZoneSpec == nil
	then
		table.insert(errors, "Missing Stop_06 Bus turnout bay, Stop_06_Platform, or boarding zone")
	else
		local bayRect = polyAABB(stop06BaySpec.polyXZ :: { Pt2D })
		local zRect = polyAABB(stop06ZoneSpec.polyXZ :: { Pt2D })
		if (bayRect.maxX - bayRect.minX) < 26 then
			table.insert(errors, "Stop_06 Bay_Apron too short for 22-stud bus")
		end
		if zRect.minX < bayRect.minX or zRect.maxX > bayRect.maxX or zRect.minZ < -12.5 then
			table.insert(errors, "Stop_06_Zone falls outside recessed Bus turnout bay")
		end
	end
	if #stop06ShelterViolations > 0 then
		table.insert(
			errors,
			"Stop_06 door-swing violation (< 4.5 studs from curb Z=-12.5): "
				.. table.concat(stop06ShelterViolations, ", ")
		)
	end
	if corridorCounts.kcnFenceParts < 40 then
		table.insert(errors, "Missing full 4-sided perimeter fence around Khu_Cong_Nghiep")
	end
	if corridorCounts.cornerFlares < 8 or corridorCounts.curbCuts < 12 or corridorCounts.crosswalks < 8 then
		table.insert(
			errors,
			string.format(
				"Insufficient secondary/pedestrian upgrades (flares=%d, curbCuts=%d, crosswalkBars=%d)",
				corridorCounts.cornerFlares,
				corridorCounts.curbCuts,
				corridorCounts.crosswalks
			)
		)
	end

	-- 3. Verify 3D Overpass separation (0 Z-fighting against ground RoadSurface & 0 Deck/Ramp self-overlap!)
	for _, ov in overpassItems do
		for _, rd in roadPolys do
			if
				rangesOverlap(ov.yRange, rd.yRange, 1e-2)
				and rectsIntersect2D(ov.aabbXZ, rd.aabb, 1e-2)
				and polygonsIntersectSAT(ov.polyXZ, rd.poly, 1e-2)
			then
				table.insert(errors, string.format("Overpass 3D overlap with ground road: %s vs %s", ov.name, rd.name))
			end
		end
	end
	for i = 1, #overpassItems do
		local oa = overpassItems[i]
		for j = i + 1, #overpassItems do
			local ob = overpassItems[j]
			if
				rangesOverlap(oa.zRange, ob.zRange, 1e-2)
				and rectsIntersect2D(oa.aabbXY, ob.aabbXY, 1e-2)
				and polygonsIntersectSAT(oa.polyXY, ob.polyXY, 1e-2)
			then
				table.insert(errors, string.format("Overpass XY prism overlap: %s vs %s", oa.name, ob.name))
			end
		end
	end

	-- 4. Verify ZERO buried District / GreenSpace / Bridge intersections inside IslandGround
	for _, ig in islandPolys do
		for _, rd in roadPolys do
			if
				rangesOverlap(ig.yRange, rd.yRange, 1e-2)
				and rectsIntersect2D(ig.aabb, rd.aabb, 1e-2)
				and polygonsIntersectSAT(ig.poly, rd.poly, 1e-2)
			then
				table.insert(
					errors,
					string.format("Island/GreenSpace overlaps road 3D volume: %s vs %s", ig.name, rd.name)
				)
			end
		end
		for _, d in districtPolys do
			if
				rangesOverlap(ig.yRange, d.yRange, 1e-2)
				and rectsIntersect2D(ig.aabb, d.aabb, 1e-2)
				and polygonsIntersectSAT(ig.poly, d.poly, 1e-2)
			then
				table.insert(errors, string.format("District buried in IslandGround: %s vs %s", d.name, ig.name))
			end
		end
	end

	-- 5. Verify ZERO 3D Z-fighting overlaps across RoadGuide_### overlays
	for i = 1, #guidePolys do
		local ga = guidePolys[i]
		for j = i + 1, #guidePolys do
			local gb = guidePolys[j]
			if
				rangesOverlap(ga.yRange, gb.yRange, 0.005)
				and rectsIntersect2D(ga.aabb, gb.aabb, 1e-2)
				and polygonsIntersectSAT(ga.poly, gb.poly, 1e-2)
			then
				table.insert(errors, string.format("RoadGuide 3D Z-fighting overlap: %s vs %s", ga.name, gb.name))
			end
		end
	end

	-- 6. Verify Graph Connectivity (1 component, 0 degree <= 1 dead ends)
	local adj: { [string]: { string } } = {}
	for nodeId in layout.nodes do
		adj[nodeId] = {}
	end
	for _, e in layout.straightEdges do
		table.insert(adj[e.a], e.b)
		table.insert(adj[e.b], e.a)
	end
	for _, arc in layout.arcModules do
		table.insert(adj[arc.a], arc.b)
		table.insert(adj[arc.b], arc.a)
	end
	local visited: { [string]: boolean } = {}
	local startNode: string? = nil
	local expectedCount = 0
	for nodeId, neighbors in adj do
		expectedCount += 1
		if startNode == nil then
			startNode = nodeId
		end
		if #neighbors <= 1 then
			table.insert(errors, string.format("Unintentional dead-end node '%s' (degree=%d)", nodeId, #neighbors))
		end
	end
	if startNode ~= nil then
		local queue = { startNode }
		visited[startNode] = true
		local reached = 0
		while #queue > 0 do
			local cur = table.remove(queue, 1) :: string
			reached += 1
			for _, nxt in adj[cur] do
				if not visited[nxt] then
					visited[nxt] = true
					table.insert(queue, nxt)
				end
			end
		end
		if reached ~= expectedCount then
			table.insert(errors, string.format("Disconnected road graph: reached %d/%d nodes", reached, expectedCount))
		end
	end

	-- 7. Verify Clockwise Bus Route floor continuity along curved + angled East Parkway + Airport + Depot
	local routeSamples: { Pt2D } = {
		{ -495, 295 }, -- Depot_SpawnZone
		{ -495, 95 },
		{ -560, 95 },
		{ -560, 10 }, -- West_Ind_S
		{ -634, 10 }, -- Stop_06 (Cảng - Khu Công Nghiệp)
		{ -712, 10 }, -- Cang_NW
		{ -560, 10 }, -- Back onto West Highway spine
		{ -560, -180 }, -- Stop_01
		{ -560, -390 }, -- NW curve start
		{ -541, -436 }, -- NW curve mid
		{ -495, -455 }, -- NW curve end
		{ -340, -455 }, -- Stop_02
		{ 230, -455 }, -- Stop_03
		{ 590, -455 }, -- NE curve start
		{ 615, -445 }, -- NE curve mid
		{ 625, -420 }, -- NE curve end
		{ 625, -305 }, -- Data Center SE
		{ 845, -90 }, -- Outer East Parkway N->Apex
		{ 845, 30 }, -- Stop_04
		{ 845, 85 }, -- Apex south
		{ 565, 395 }, -- SE Park join
		{ 310, 395 }, -- Stop_05
		{ 190, 395 },
		{ 190, 640 }, -- Destination_Main (Sân Bay)
		{ 190, 695 },
		{ 315, 695 },
		{ 315, 595 },
		{ 190, 595 },
		{ 190, 395 },
		{ -150, 395 }, -- ReturnPoint_Depot (Nhà Thờ Đức Bà)
		{ -495, 395 },
		{ -495, 295 },
	}
	for i = 1, #routeSamples - 1 do
		local a, b = routeSamples[i], routeSamples[i + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dx * dx + dz * dz)
		local steps = math.max(1, math.ceil(len / 4))
		for s = 0, steps do
			local t = s / steps
			local px, pz = a[1] + dx * t, a[2] + dz * t
			if not pointOnRoad(px, pz) then
				table.insert(errors, string.format("Route floor gap at (%.1f, %.1f) on leg %d", px, pz, i))
				break
			end
		end
	end

	return #errors == 0, errors
end

function Builder.setGuidesVisible(mapModel: Instance, visible: boolean)
	local roads = mapModel:FindFirstChild("Roads")
	local guides = roads and roads:FindFirstChild("Guides")
	if guides == nil then
		return
	end
	for _, desc in guides:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Transparency = if visible then 0.20 else 1.0
		end
	end
end

function Builder.buildInStudio()
	local Workspace = game:GetService("Workspace")
	local ServerStorage = game:GetService("ServerStorage")
	local ChangeHistoryService = game:GetService("ChangeHistoryService")

	local rec = ChangeHistoryService:TryBeginRecording("Build_JPG_Modular_Highway_Map")

	local legacyRoute = Workspace:FindFirstChild("BH_Route")
	if legacyRoute ~= nil then
		local archive = ServerStorage:FindFirstChild("BH_LegacyArchive")
		if archive == nil then
			local folder = Instance.new("Folder")
			folder.Name = "BH_LegacyArchive"
			folder.Parent = ServerStorage
			archive = folder
		end
		local existingBackup = archive:FindFirstChild("BH_Route_400x400")
		if existingBackup ~= nil then
			existingBackup:Destroy()
		end
		legacyRoute.Name = "BH_Route_400x400"
		legacyRoute.Parent = archive
	end

	local oldMap = Workspace:FindFirstChild("Map")
	if oldMap ~= nil then
		oldMap:Destroy()
	end

	local layout = Builder.generateLayout()
	local okAudit, auditErrs = Builder.auditLayout(layout)
	assert(okAudit, "Layout audit failed: " .. table.concat(auditErrs, "; "))

	local mapModel = Instance.new("Model")
	mapModel.Name = "Map"
	mapModel.Parent = Workspace

	local folderCache: { [string]: Instance } = {}
	local function ensureFolderPath(pathStr: string): Instance
		if folderCache[pathStr] ~= nil then
			return folderCache[pathStr]
		end
		local parent: Instance = mapModel
		local acc = ""
		for seg in string.gmatch(pathStr, "[^/]+") do
			acc = if acc == "" then seg else (acc .. "/" .. seg)
			if folderCache[acc] ~= nil then
				parent = folderCache[acc]
			else
				local node: Instance
				if acc == "Districts" or acc == "Landmarks" then
					node = Instance.new("Folder")
				else
					local mdl = Instance.new("Model")
					if seg == "Route" or acc == "Roads" then
						mdl.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
					end
					node = mdl
				end
				node.Name = seg
				node.Parent = parent
				folderCache[acc] = node
				parent = node
			end
		end
		return parent
	end

	local matMap: { [string]: Enum.Material } = {
		Grass = Enum.Material.Grass,
		Sand = Enum.Material.Sand,
		Glass = Enum.Material.Glass,
		Asphalt = Enum.Material.Asphalt,
		Concrete = Enum.Material.Concrete,
		SmoothPlastic = Enum.Material.SmoothPlastic,
		Metal = Enum.Material.Metal,
		Wood = Enum.Material.Wood,
		Neon = Enum.Material.Neon,
		ForceField = Enum.Material.ForceField,
	}

	local function createSurfaceSign(part: BasePart, sign: SurfaceSignSpec)
		local isTop = sign.face == "Top"
		local sg = Instance.new("SurfaceGui")
		sg.Name = "SignSurfaceGui"
		sg.Face = if isTop
			then Enum.NormalId.Top
			elseif sign.face == "Back" then Enum.NormalId.Back
			else Enum.NormalId.Front
		sg.Adornee = part
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		local aspect = part.Size.X / math.max(part.Size.Y, 0.1)
		if sign.canvasSize then
			local cw = math.min(986, sign.canvasSize[1])
			local ch = math.max(48, math.floor(sign.canvasSize[2] * cw / math.max(sign.canvasSize[1], 1)))
			sg.CanvasSize = Vector2.new(cw, ch)
		elseif isTop then
			sg.CanvasSize = Vector2.new(280, 108)
		elseif aspect > 4.5 then
			local cw = math.min(986, math.max(300, math.floor(part.Size.X * 50)))
			local ch = math.max(48, math.floor(cw * part.Size.Y / math.max(part.Size.X, 0.1)))
			sg.CanvasSize = Vector2.new(cw, ch)
		else
			sg.CanvasSize = Vector2.new(520, 220)
		end
		sg.LightInfluence = 0
		sg.Parent = part

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		local bgc = sign.bgRGB or { 22, 26, 36 }
		bg.BackgroundColor3 = Color3.fromRGB(bgc[1], bgc[2], bgc[3])
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = if isTop then 4 else 6
		local ac = sign.accentRGB or { 235, 190, 68 }
		stroke.Color = Color3.fromRGB(ac[1], ac[2], ac[3])
		stroke.Parent = bg

		local hPad = if isTop then 0.04 else 0.06
		local vPad = if isTop then 0.06 else 0.08
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(hPad, 0)
		pad.PaddingRight = UDim.new(hPad, 0)
		pad.PaddingTop = UDim.new(vPad, 0)
		pad.PaddingBottom = UDim.new(vPad, 0)
		pad.Parent = bg

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		local tc = sign.textRGB or { 248, 250, 252 }
		lbl.TextColor3 = Color3.fromRGB(tc[1], tc[2], tc[3])
		lbl.TextScaled = true
		lbl.TextWrapped = true
		lbl.Font = if isTop then Enum.Font.GothamBlack else Enum.Font.GothamBold
		lbl.Text = sign.text
		lbl.Parent = bg
	end

	local createdCount = 0
	for idx, b: PartSpec in layout.boxes do
		local part: BasePart = if b.shapeKind == "Wedge" then Instance.new("WedgePart") else Instance.new("Part")
		if b.shapeKind == "Box" and b.partShape ~= nil then
			(part :: Part).Shape = Enum.PartType[b.partShape]
		end
		part.Name = b.name
		part.Anchored = true
		part.CanCollide = b.canCollide
		part.CanTouch = b.canTouch ~= false
		part.CanQuery = b.canQuery ~= false
		part.CastShadow = b.castShadow ~= false
		part.Size = Vector3.new(b.size[1], b.size[2], b.size[3])
		if b.cframeMatrix ~= nil then
			local m = b.cframeMatrix
			part.CFrame = CFrame.new(m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12])
		else
			local cf = CFrame.new(b.pos[1], b.pos[2], b.pos[3])
			if b.rotDeg ~= nil then
				cf = cf * CFrame.Angles(math.rad(b.rotDeg[1]), math.rad(b.rotDeg[2]), math.rad(b.rotDeg[3]))
			end
			part.CFrame = cf
		end
		part.Color = Color3.fromRGB(b.colorRGB[1], b.colorRGB[2], b.colorRGB[3])
		part.Material = matMap[b.material] or Enum.Material.SmoothPlastic
		part.Transparency = b.transparency or 0
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth

		if b.tags ~= nil then
			for _, tag in b.tags do
				part:AddTag(tag)
			end
		end
		if b.attributes ~= nil then
			for k, v in b.attributes do
				part:SetAttribute(k, v)
			end
		end
		if b.surfaceSign ~= nil then
			createSurfaceSign(part, b.surfaceSign)
		end
		if b.billboard ~= nil then
			local bb = Instance.new("BillboardGui")
			bb.Name = "RoadBillboardGui"
			bb.Size = UDim2.fromOffset(220, 48)
			bb.StudsOffset = Vector3.new(0, b.billboard.offsetY or 4.2, 0)
			bb.AlwaysOnTop = false
			bb.MaxDistance = b.billboard.maxDistance or 260
			bb.Parent = part

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
			lbl.BackgroundTransparency = 0.15
			lbl.TextColor3 = Color3.fromRGB(248, 250, 252)
			lbl.TextScaled = true
			lbl.Font = Enum.Font.GothamBold
			lbl.Text = b.billboard.text
			lbl.Parent = bb
		elseif b.labelText ~= nil then
			local bb = Instance.new("BillboardGui")
			bb.Name = "LabelGui"
			bb.Size = UDim2.fromOffset(220, 44)
			bb.StudsOffset = Vector3.new(0, 6, 0)
			bb.AlwaysOnTop = true
			bb.MaxDistance = 1200
			bb.Parent = part

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
			lbl.BackgroundTransparency = 0.25
			lbl.TextColor3 = Color3.fromRGB(245, 248, 255)
			lbl.TextScaled = true
			lbl.Font = Enum.Font.GothamBold
			lbl.Text = b.labelText
			lbl.Parent = bb
		end

		local parentInst = ensureFolderPath(b.folder)
		part.Parent = parentInst
		if b.isPrimaryPart and parentInst:IsA("Model") then
			parentInst.PrimaryPart = part
			if b.modelPivot ~= nil then
				parentInst.WorldPivot = CFrame.new(b.modelPivot[1], b.modelPivot[2], b.modelPivot[3])
			end
		end
		createdCount += 1
		if idx % 50 == 0 then
			task.wait()
		end
	end

	local spawnLoc = Workspace:FindFirstChild("SpawnLocation")
	if spawnLoc ~= nil and spawnLoc:IsA("BasePart") then
		spawnLoc.CFrame = CFrame.new(layout.spawnLocationPos[1], 2.5, layout.spawnLocationPos[3])
	end

	if rec ~= nil then
		ChangeHistoryService:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
	end
	return {
		createdParts = createdCount,
		stopCount = layout.stopCount,
		segmentCount = layout.segmentCount,
		junctionCount = layout.junctionCount,
		guideCount = layout.guideCount,
	}
end

if typeof(game) == "Instance" then
	return Builder.buildInStudio()
else
	local MapConfig = require("../src/shared/Config/MapConfig")
	assert(W_MAIN == MapConfig.HIGHWAY_MAIN.totalPavedWidth, "W_MAIN must match MapConfig.HIGHWAY_MAIN.totalPavedWidth")
	assert(
		W_SEC == MapConfig.SECONDARY_ROAD.totalPavedWidth,
		"W_SEC must match MapConfig.SECONDARY_ROAD.totalPavedWidth"
	)
	assert(
		W_BLVD_4L == MapConfig.HIGHWAY_BOULEVARD_4L.totalPavedWidth,
		"W_BLVD_4L must match MapConfig.HIGHWAY_BOULEVARD_4L.totalPavedWidth"
	)

	local layout = Builder.generateLayout()
	local ok, errs = Builder.auditLayout(layout)
	print(
		string.format(
			"[JPG Map Dry-Run] Generated %d parts | %d Highway_Segments | %d Junctions | %d RoadGuides | %d stops",
			#layout.boxes,
			layout.segmentCount,
			layout.junctionCount,
			layout.guideCount,
			layout.stopCount
		)
	)
	if not ok then
		for _, e in errs do
			warn("AUDIT ERROR: " .. e)
		end
		error("Map layout audit failed")
	end
	print(
		"[JPG Map Dry-Run] SAT AUDIT PASS: 0 road/overpass/island/guide/district overlaps, 0 dead ends, 0 route gaps, 21/21 LabelRegistry/TODO/non-occlusion/road-access PASS"
	)
end

return Builder
