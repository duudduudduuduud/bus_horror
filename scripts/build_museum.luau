--!strict
-- Builds maps/Museum.rbxm from MuseumBuilder and verifies:
-- 1) 0 unintended 3D SAT self-overlaps across all parts;
-- 2) Every part stays strictly inside Bao_Tang_Lich_Su Footprint (X=[62..408], Z=[-428..-328], Y>=2.90);
-- 3) Top-down Bao_Tang_Lich_Su_RoofLabel box at ROOF_LABEL_SPEC has 0 occlusion above bottomY=24.50.

local fs = require("@lune/fs")
local rb = require("@lune/roblox")
local MuseumBuilder = require("./MuseumBuilder")

type Pt2D = MuseumBuilder.Pt2D
type PartSpec = MuseumBuilder.PartSpec

local function polyAABB(poly: { Pt2D })
	local minX, maxX = poly[1][1], poly[1][1]
	local minZ, maxZ = poly[1][2], poly[1][2]
	for i = 2, #poly do
		local x, z = poly[i][1], poly[i][2]
		if x < minX then
			minX = x
		end
		if x > maxX then
			maxX = x
		end
		if z < minZ then
			minZ = z
		end
		if z > maxZ then
			maxZ = z
		end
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

local specs: { PartSpec } = MuseumBuilder.build()

local items = {}
local fpErrors = {}
local roofErrors = {}
local fpRect = MuseumBuilder.FOOTPRINT_RECT
local roofSpec = MuseumBuilder.ROOF_LABEL_SPEC
local lblHw, lblHz = roofSpec.size[1] * 0.5, roofSpec.size[2] * 0.5
local lblPoly: { Pt2D } = {
	{ roofSpec.cx - lblHw, roofSpec.cz - lblHz },
	{ roofSpec.cx + lblHw, roofSpec.cz - lblHz },
	{ roofSpec.cx + lblHw, roofSpec.cz + lblHz },
	{ roofSpec.cx - lblHw, roofSpec.cz + lblHz },
}
local lblAabb = polyAABB(lblPoly)

for _, s in specs do
	local aabb = polyAABB(s.polyXZ)
	table.insert(items, { name = s.name, poly = s.polyXZ, aabb = aabb, yRange = s.yRange })
	if aabb.minX < fpRect.minX or aabb.maxX > fpRect.maxX or aabb.minZ < fpRect.minZ or aabb.maxZ > fpRect.maxZ then
		table.insert(
			fpErrors,
			string.format(
				"%s out of footprint: [%.2f..%.2f, %.2f..%.2f]",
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
	if
		s.yRange[2] > roofSpec.bottomY + 1e-2
		and aabbOverlap(aabb, lblAabb, 1e-2)
		and satIntersect(s.polyXZ, lblPoly, 1e-2)
	then
		table.insert(
			roofErrors,
			string.format("%s occludes RoofLabel (maxY=%.2f > %.2f)", s.name, s.yRange[2], roofSpec.bottomY)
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
	error("Museum audit failed!")
end

local root = rb.Instance.new("Model")
root.Name = "MuseumExterior"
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
fs.writeFile("maps/Museum.rbxm", rb.serializeModel({ root }))
print(
	string.format("MuseumExterior: %d exterior parts | 0 overlaps | 0 footprint errors | 0 RoofLabel occlusion", #specs)
)
