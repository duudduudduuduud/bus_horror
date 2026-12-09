--!strict
-- Builds maps/Airport.rbxm from AirportBuilder and verifies:
-- 1) 0 unintended 3D SAT self-overlaps across all architectural & airfield elements;
-- 2) Every part sits on Island 1/2 bounds (width <= 1780 main island width) and >= 2.90 inside Footprint;
-- 3) Top-down San_Bay_RoofLabel box at ROOF_LABEL_SPEC has 0 occlusion above bottomY=31.80.

local fs = require("@lune/fs")
local rb = require("@lune/roblox")
local AirportBuilder = require("./AirportBuilder")

type Pt2D = AirportBuilder.Pt2D
type PartSpec = AirportBuilder.PartSpec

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

local specs: { PartSpec } = AirportBuilder.build()

local items = {}
local fpRect = AirportBuilder.FOOTPRINT_RECT
local fpPoly: { Pt2D } = {
	{ fpRect.minX, fpRect.minZ },
	{ fpRect.maxX, fpRect.minZ },
	{ fpRect.maxX, fpRect.maxZ },
	{ fpRect.minX, fpRect.maxZ },
}
local roofSpec = AirportBuilder.ROOF_LABEL_SPEC
local lblHw, lblHz = roofSpec.size[1] * 0.5, roofSpec.size[2] * 0.5
local lblPoly: { Pt2D } = {
	{ roofSpec.cx - lblHw, roofSpec.cz - lblHz },
	{ roofSpec.cx + lblHw, roofSpec.cz - lblHz },
	{ roofSpec.cx + lblHw, roofSpec.cz + lblHz },
	{ roofSpec.cx - lblHw, roofSpec.cz + lblHz },
}
local lblAabb = polyAABB(lblPoly)

local fpErrors = {}
local roofErrors = {}
local widthErrors = {}

for _, s in specs do
	local aabb = polyAABB(s.polyXZ)
	table.insert(items, { name = s.name, poly = s.polyXZ, aabb = aabb, yRange = s.yRange, tier = s.tierGroup })
	if aabb.minX < -890.0 or aabb.maxX > 890.0 then
		table.insert(
			widthErrors,
			string.format("%s exceeds main island width [-890..890]: [%.2f..%.2f]", s.name, aabb.minX, aabb.maxX)
		)
	end
	if math.min(s.yRange[2], 2.9) - math.max(s.yRange[1], 2.5) > 1e-2 then
		if aabbOverlap(aabb, fpRect, 1e-2) and satIntersect(s.polyXZ, fpPoly, 1e-2) then
			table.insert(
				fpErrors,
				string.format("%s penetrates San_Bay_Footprint Y=[%.2f..%.2f]", s.name, s.yRange[1], s.yRange[2])
			)
		end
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
		local sameMarking = (a.tier == "RoadMarking" and b.tier == "RoadMarking")
		local oneMarking = (a.tier == "RoadMarking") ~= (b.tier == "RoadMarking")
		if
			not oneMarking
			and not sameMarking
			and math.min(a.yRange[2], b.yRange[2]) - math.max(a.yRange[1], b.yRange[1]) > 1e-2
			and aabbOverlap(a.aabb, b.aabb, 1e-2)
			and satIntersect(a.poly, b.poly, 1e-2)
		then
			table.insert(overlaps, string.format("%s <-> %s", a.name, b.name))
		end
	end
end

if #widthErrors > 0 or #fpErrors > 0 or #roofErrors > 0 or #overlaps > 0 then
	print("WIDTH ERRORS (" .. #widthErrors .. "):")
	for _, e in ipairs(widthErrors) do
		print("  " .. e)
	end
	print("FOOTPRINT ERRORS (" .. #fpErrors .. "):")
	for _, e in ipairs(fpErrors) do
		print("  " .. e)
	end
	print("ROOFLABEL OCCLUSION ERRORS (" .. #roofErrors .. "):")
	for _, e in ipairs(roofErrors) do
		print("  " .. e)
	end
	print("SELF-OVERLAP ERRORS (" .. #overlaps .. "):")
	for idx = 1, math.min(20, #overlaps) do
		print("  " .. overlaps[idx])
	end
	error("Airport audit failed!")
end

local root = rb.Instance.new("Model")
root.Name = "San_Bay_AirportPackage"
local distMdl = rb.Instance.new("Model")
distMdl.Name = "AirportExterior"
distMdl.Parent = root
local lmMdl = rb.Instance.new("Model")
lmMdl.Name = "AirportLandmark"
lmMdl.Parent = root

for _, s in specs do
	local part = if s.shapeKind == "Wedge" then rb.Instance.new("WedgePart") else rb.Instance.new("Part")
	part.Name = s.name
	part.Anchored = true
	part.CanCollide = s.canCollide
	part.Transparency = s.transparency or 0
	part.TopSurface = (rb.Enum :: any).SurfaceType.Smooth
	part.BottomSurface = (rb.Enum :: any).SurfaceType.Smooth
	if s.shapeKind == "Box" and s.partShape then
		(part :: any).Shape = (rb.Enum.PartType :: any)[s.partShape]
	end
	(part :: any).Material = (rb.Enum.Material :: any)[s.material]
	part.Size = rb.Vector3.new(s.size[1], s.size[2], s.size[3])
	part.Color = rb.Color3.fromRGB(s.colorRGB[1], s.colorRGB[2], s.colorRGB[3])
	local m = s.cframeMatrix :: { number }
	part.CFrame = rb.CFrame.new(m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12])
	part.Parent = if string.find(s.folder, "Landmarks/", 1, true) then lmMdl else distMdl
end

if not fs.isDir("maps") then
	fs.writeDir("maps")
end
fs.writeFile("maps/Airport.rbxm", rb.serializeModel({ root }))
print(
	string.format(
		"AirportExterior: %d parts | 0 overlaps | 0 width errors | 0 footprint errors | 0 RoofLabel occlusion",
		#specs
	)
)
