--!strict
-- Builds maps/Hospitals.rbxm from HospitalBuilder and verifies:
-- 1) 0 unintended 3D SAT self-overlaps;
-- 2) Every part stays strictly inside Benh_Vien_1 or Benh_Vien_2 Footprint with Y >= 2.90;
-- 3) Zero top-down occlusion of Benh_Vien_1_RoofLabel and Benh_Vien_2_RoofLabel.

local fs = require("@lune/fs")
local rb = require("@lune/roblox")
local HospitalBuilder = require("./HospitalBuilder")

type Pt2D = HospitalBuilder.Pt2D
type PartSpec = HospitalBuilder.PartSpec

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

local specs: { PartSpec } = HospitalBuilder.build()
local fp1 = HospitalBuilder.BV1_FOOTPRINT
local fp2 = HospitalBuilder.BV2_FOOTPRINT
local rl1Poly, rl1Aabb, rl1Y = roofPoly(HospitalBuilder.BV1_ROOF_LABEL_SPEC)
local rl2Poly, rl2Aabb, rl2Y = roofPoly(HospitalBuilder.BV2_ROOF_LABEL_SPEC)

local items = {}
local fpErrors = {}
local roofErrors = {}

for _, s in specs do
	local aabb = polyAABB(s.polyXZ)
	local isBV1 = string.find(s.folder, "Benh_Vien_1", 1, true) ~= nil
	local fp = if isBV1 then fp1 else fp2
	local rlPoly, rlAabb, rlY =
		if isBV1 then rl1Poly else rl2Poly, if isBV1 then rl1Aabb else rl2Aabb, if isBV1 then rl1Y else rl2Y

	table.insert(items, { name = s.name, poly = s.polyXZ, aabb = aabb, yRange = s.yRange })
	if aabb.minX < fp.minX or aabb.maxX > fp.maxX or aabb.minZ < fp.minZ or aabb.maxZ > fp.maxZ then
		table.insert(
			fpErrors,
			string.format(
				"%s out of footprint [%.2f..%.2f, %.2f..%.2f]",
				s.name,
				aabb.minX,
				aabb.maxX,
				aabb.minZ,
				aabb.maxZ
			)
		)
	end
	if s.yRange[1] < 2.90 - 1e-4 then
		table.insert(fpErrors, string.format("%s below Y=2.90: %.2f", s.name, s.yRange[1]))
	end
	if s.yRange[2] > rlY + 1e-2 and aabbOverlap(aabb, rlAabb, 1e-2) and satIntersect(s.polyXZ, rlPoly, 1e-2) then
		table.insert(roofErrors, string.format("%s occludes RoofLabel (maxY=%.2f > %.2f)", s.name, s.yRange[2], rlY))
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
	print("FOOTPRINT ERRORS (" .. #fpErrors .. "):")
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
	error("Hospital audit failed!")
end

local root = rb.Instance.new("Model")
root.Name = "HospitalsPackage"
for _, s in specs do
	local part = rb.Instance.new("Part")
	part.Name = s.name
	part.Anchored = true
	part.CanCollide = s.canCollide
	part.Transparency = s.transparency or 0
	part.TopSurface = (rb.Enum :: any).SurfaceType.Smooth
	part.BottomSurface = (rb.Enum :: any).SurfaceType.Smooth
	if s.partShape then
		(part :: any).Shape = (rb.Enum.PartType :: any)[s.partShape]
	end
	(part :: any).Material = (rb.Enum.Material :: any)[s.material]
	part.Size = rb.Vector3.new(s.size[1], s.size[2], s.size[3])
	part.Color = rb.Color3.fromRGB(s.colorRGB[1], s.colorRGB[2], s.colorRGB[3])
	local m = s.cframeMatrix :: { number }
	part.CFrame = rb.CFrame.new(m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12])
	part.Parent = root
end

if not fs.isDir("maps") then
	fs.writeDir("maps")
end
fs.writeFile("maps/Hospitals.rbxm", rb.serializeModel({ root }))
print(
	string.format(
		"HospitalsExterior: %d exterior parts | 0 overlaps | 0 footprint errors | 0 RoofLabel occlusion",
		#specs
	)
)
