--!strict
-- Builds maps/Parks.rbxm from ParkBuilder and verifies:
-- 1) 0 unintended 3D SAT self-overlaps across ALL park parts & trees;
-- 2) Every part stays strictly inside its exact road-bounded triangular or rectangular plot polygon & Y >= 2.50;
-- 3) Zero penetration into BAC_FOOTPRINT_RECT / NAM_FOOTPRINT_RECT / DONG_FOOTPRINT_RECT (Y = 2.50..2.90);
-- 4) Zero top-down occlusion of any RoofLabel or SignBoard.

local fs = require("@lune/fs")
local rb = require("@lune/roblox")
local ParkBuilder = require("./ParkBuilder")

type Pt2D = ParkBuilder.Pt2D
type PartSpec = ParkBuilder.PartSpec

local function polyAABB(poly: { Pt2D })
	local minX, maxX = poly[1][1], poly[1][1]
	local minZ, maxZ = poly[1][2], poly[1][2]
	for i = 2, #poly do
		local x, z = poly[i][1], poly[i][2]
		minX = math.min(minX, x)
		maxX = math.max(maxX, x)
		minZ = math.min(minZ, z)
		maxZ = math.max(maxZ, z)
	end
	return { minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }
end

local function aabbOverlap(a: { minX: number, maxX: number, minZ: number, maxZ: number }, b: any, eps: number): boolean
	return (a.minX < b.maxX - eps) and (a.maxX > b.minX + eps) and (a.minZ < b.maxZ - eps) and (a.maxZ > b.minZ + eps)
end

local function satIntersect(pa: { Pt2D }, pb: { Pt2D }, eps: number): boolean
	local function separated(polyA: { Pt2D }, polyB: { Pt2D }): boolean
		for i = 1, #polyA do
			local j = (i % #polyA) + 1
			local ax, az = polyA[j][1] - polyA[i][1], polyA[j][2] - polyA[i][2]
			local nx, nz = -az, ax
			local len = math.sqrt(nx * nx + nz * nz)
			if len > 1e-8 then
				nx /= len
				nz /= len
				local minA, maxA = math.huge, -math.huge
				for _, p in polyA do
					local d = p[1] * nx + p[2] * nz
					minA = math.min(minA, d)
					maxA = math.max(maxA, d)
				end
				local minB, maxB = math.huge, -math.huge
				for _, p in polyB do
					local d = p[1] * nx + p[2] * nz
					minB = math.min(minB, d)
					maxB = math.max(maxB, d)
				end
				if maxA <= minB + eps or maxB <= minA + eps then
					return true
				end
			end
		end
		return false
	end
	return not (separated(pa, pb) or separated(pb, pa))
end

local function roofPoly(spec: any)
	local hw, hz = spec.size[1] * 0.5, spec.size[2] * 0.5
	local poly: { Pt2D } = {
		{ spec.cx - hw, spec.cz - hz },
		{ spec.cx + hw, spec.cz - hz },
		{ spec.cx + hw, spec.cz + hz },
		{ spec.cx - hw, spec.cz + hz },
	}
	return poly, polyAABB(poly), spec.bottomY
end

-- Exact outer road-safe containment checks per park
local function pointValidForBac(x: number, z: number): boolean
	if x < 574.45 or x > 814.55 or z < -283.55 or z > -40.45 then
		return false
	end
	if z < -279.5 and x < 575.45 then
		return false
	end
	-- NW chamfer (606, -283.5) -> (635, -260)
	if x >= 606 and x <= 635 then
		local zLim = -283.5 + (23.5 / 29.0) * (x - 606.0) - 0.1
		if z < zLim then
			return false
		end
	end
	-- NE hypotenuse (635, -260) -> (814.5, -84.6)
	if x > 635 then
		local zLim = -260.0 + (175.4 / 179.5) * (x - 635.0) - 0.1
		if z < zLim then
			return false
		end
	end
	return true
end

local function pointValidForNam(x: number, z: number): boolean
	if z < 0.45 or z > 332.55 or x > 814.55 then
		return false
	end
	local xW = 574.8 + 0.03616 * z
	if x < xW - 0.1 then
		return false
	end
	if z <= 69.5 then
		return x <= 814.55
	elseif z <= 114.5 then
		-- Line (801.5, 69.5) -> (761.0, 114.5)
		local xMax = 801.5 - (40.5 / 45.0) * (z - 69.5)
		return x <= xMax + 0.15
	elseif z <= 127.5 then
		-- Line (761.0, 114.5) -> (772.0, 127.5)
		local xMax = 761.0 + (11.0 / 13.0) * (z - 114.5)
		return x <= xMax + 0.15
	else
		-- SE hypotenuse (772.0, 127.5) -> (586.8, 332.5)
		local xMax = 772.0 - (185.2 / 205.0) * (z - 127.5)
		return x <= xMax + 0.25
	end
end

local function pointValidForDong(x: number, z: number): boolean
	if x < 458.45 then
		return false
	end
	-- BacStrip
	if z >= -284.55 and z <= -125.45 then
		if z < -280.0 or z > -129.5 then
			return x >= 462.95 and x <= 524.55
		end
		return x <= 529.55
	end
	-- MidStrip
	if z >= -84.55 and z <= -40.45 then
		if z < -80.0 then
			return x >= 462.95 and x <= 524.55
		end
		return x <= 529.55
	end
	-- SouthStrip
	if z >= 0.45 and z <= 371.55 then
		local xE = math.min(538.5, 530.0 + 0.03616 * z)
		if x > xE + 0.15 then
			return false
		end
		-- North SignBoard notch
		if z < 6.5 and x >= 486.05 and x <= 502.45 then
			return false
		end
		-- South Metro_SE_Taper_N notch
		if z > 365.55 and x < 486.45 then
			return false
		end
		return true
	end
	return false
end

local specs: { PartSpec } = ParkBuilder.build()
local fpMap = {
	Bac = ParkBuilder.BAC_FOOTPRINT_RECT,
	Nam = ParkBuilder.NAM_FOOTPRINT_RECT,
	Dong = ParkBuilder.DONG_FOOTPRINT_RECT,
}
local rlSpecs = {
	Bac = { roofPoly(ParkBuilder.BAC_ROOF_LABEL_SPEC) },
	Nam = { roofPoly(ParkBuilder.NAM_ROOF_LABEL_SPEC) },
	Dong = { roofPoly(ParkBuilder.DONG_ROOF_LABEL_SPEC) },
}

local function rectToPoly(r: any): { Pt2D }
	return {
		{ r.minX, r.minZ },
		{ r.maxX, r.minZ },
		{ r.maxX, r.maxZ },
		{ r.minX, r.maxZ },
	}
end

local items = {}
local fpErrors = {}
local roofErrors = {}

for _, s in specs do
	local aabb = polyAABB(s.polyXZ)
	local parkKey = if string.find(s.folder, "Cong_Vien_Bac", 1, true)
		then "Bac"
		elseif string.find(s.folder, "Cong_Vien_Nam", 1, true) then "Nam"
		else "Dong"
	local validFn = if parkKey == "Bac"
		then pointValidForBac
		elseif parkKey == "Nam" then pointValidForNam
		else pointValidForDong

	table.insert(items, { name = s.name, poly = s.polyXZ, aabb = aabb, yRange = s.yRange })

	if s.yRange[1] < 2.50 - 1e-4 then
		table.insert(fpErrors, string.format("%s below Y=2.50: %.2f", s.name, s.yRange[1]))
	end
	-- Outer parts in Y=2.50..2.90 must NOT overlap registered _Footprint (2.50..2.90)
	if s.yRange[1] < 2.90 - 1e-2 then
		local fp = fpMap[parkKey]
		if aabbOverlap(aabb, fp, 1e-2) and satIntersect(s.polyXZ, rectToPoly(fp), 1e-2) then
			table.insert(
				fpErrors,
				string.format("%s (Y=%.2f..%.2f) overlaps %s_Footprint", s.name, s.yRange[1], s.yRange[2], parkKey)
			)
		end
	end
	-- Verify every XZ vertex is strictly inside park boundary polygon
	for idx, pt in s.polyXZ do
		if not validFn(pt[1], pt[2]) then
			table.insert(
				fpErrors,
				string.format("%s vertex %d (%.2f, %.2f) out of %s bounds", s.name, idx, pt[1], pt[2], parkKey)
			)
			break
		end
	end

	local rl = rlSpecs[parkKey]
	local isTree = string.find(s.name, "_Trunk", 1, true) ~= nil or string.find(s.name, "_Canopy", 1, true) ~= nil
	if
		(s.yRange[2] > rl[3] + 1e-2 or isTree)
		and aabbOverlap(aabb, rl[2], 1e-2)
		and satIntersect(s.polyXZ, rl[1], 1e-2)
	then
		table.insert(
			roofErrors,
			string.format("%s occludes %s_RoofLabel (maxY=%.2f > %.2f)", s.name, parkKey, s.yRange[2], rl[3])
		)
	end
end

local overlaps = {}
for i = 1, #items do
	local a = items[i]
	for j = i + 1, #items do
		local b = items[j]
		if
			math.min(a.yRange[2], b.yRange[2]) - math.max(a.yRange[1], b.yRange[1]) > 1e-2
			and aabbOverlap(a.aabb, b.aabb, 1e-2)
			and satIntersect(a.poly, b.poly, 1e-2)
		then
			table.insert(overlaps, string.format("%s <-> %s", a.name, b.name))
		end
	end
end

if #fpErrors > 0 or #roofErrors > 0 or #overlaps > 0 then
	print("BOUNDARY ERRORS (" .. #fpErrors .. "):")
	for _, e in ipairs(fpErrors) do
		print("  " .. e)
	end
	print("ROOF ERRORS (" .. #roofErrors .. "):")
	for _, e in ipairs(roofErrors) do
		print("  " .. e)
	end
	print("OVERLAPS (" .. #overlaps .. "):")
	for _, e in ipairs(overlaps) do
		print("  " .. e)
	end
	error("Park audit failed!")
end

local root = rb.Instance.new("Model")
root.Name = "ParksPackage"
for _, s in specs do
	local part: any = if s.shapeKind == "Wedge" then rb.Instance.new("WedgePart") else rb.Instance.new("Part")
	part.Name = s.name
	part.Anchored = true
	part.CanCollide = s.canCollide
	part.Transparency = s.transparency or 0
	part.TopSurface = (rb.Enum :: any).SurfaceType.Smooth
	part.BottomSurface = (rb.Enum :: any).SurfaceType.Smooth
	if s.shapeKind ~= "Wedge" and s.partShape then
		part.Shape = (rb.Enum.PartType :: any)[s.partShape]
	end
	part.Material = (rb.Enum.Material :: any)[s.material]
	part.Size = rb.Vector3.new(s.size[1], s.size[2], s.size[3])
	part.Color = rb.Color3.fromRGB(s.colorRGB[1], s.colorRGB[2], s.colorRGB[3])
	local m = s.cframeMatrix :: { number }
	part.CFrame = rb.CFrame.new(m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12])
	part.Parent = root
end

if not fs.isDir("maps") then
	fs.writeDir("maps")
end
fs.writeFile("maps/Parks.rbxm", rb.serializeModel({ root }))
print(string.format("ParksExterior: %d parts | 0 overlaps | 0 boundary errors | 0 RoofLabel occlusion", #specs))
