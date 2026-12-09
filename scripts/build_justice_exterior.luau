--!strict
-- Builds maps/JusticeExterior.rbxm from JusticeExteriorBuilder and verifies:
-- 1) 0 unintended 3D SAT self-overlaps across all architectural elements;
-- 2) Every part stays strictly inside Co_Quan_Tu_Phap Footprint (X=[-530..-390], Z=[-182..-78], Y>=2.90);
-- 3) Top-down Co_Quan_Tu_Phap_RoofLabel box at ROOF_LABEL_SPEC has 0 occlusion above bottomY=30.00.

local fs = require("@lune/fs")
local rb = require("@lune/roblox")
local JusticeExteriorBuilder = require("./JusticeExteriorBuilder")

type Pt2D = JusticeExteriorBuilder.Pt2D
type PartSpec = JusticeExteriorBuilder.PartSpec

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

local specs: { PartSpec } = JusticeExteriorBuilder.build()

-- 1. Self-overlap + Footprint + RoofLabel audit
local items = {}
local footprintErrors = {}
local roofSpec = JusticeExteriorBuilder.ROOF_LABEL_SPEC
local lblHw, lblHz = roofSpec.size[1] * 0.5, roofSpec.size[2] * 0.5
local lblPoly: { Pt2D } = {
	{ roofSpec.cx - lblHw, roofSpec.cz - lblHz },
	{ roofSpec.cx + lblHw, roofSpec.cz - lblHz },
	{ roofSpec.cx + lblHw, roofSpec.cz + lblHz },
	{ roofSpec.cx - lblHw, roofSpec.cz + lblHz },
}
local lblAabb = polyAABB(lblPoly)
local roofErrors = {}

for _, s in specs do
	local aabb = polyAABB(s.polyXZ)
	table.insert(items, { name = s.name, poly = s.polyXZ, aabb = aabb, yRange = s.yRange })
	if aabb.minX < -530.0 or aabb.maxX > -390.0 or aabb.minZ < -182.0 or aabb.maxZ > -78.0 then
		table.insert(
			footprintErrors,
			string.format(
				"Out of footprint: %s X=[%.2f..%.2f] Z=[%.2f..%.2f]",
				s.name,
				aabb.minX,
				aabb.maxX,
				aabb.minZ,
				aabb.maxZ
			)
		)
	end
	if s.yRange[1] < 2.90 - 1e-4 then
		table.insert(footprintErrors, string.format("Penetrates Footprint Y<2.90: %s minY=%.3f", s.name, s.yRange[1]))
	end
	if
		s.yRange[2] > roofSpec.bottomY + 1e-2
		and aabbOverlap(aabb, lblAabb, 1e-2)
		and satIntersect(s.polyXZ, lblPoly, 1e-2)
	then
		table.insert(
			roofErrors,
			string.format("Occludes RoofLabel (topY=%.2f > %.2f): %s", s.yRange[2], roofSpec.bottomY, s.name)
		)
	end
end

local overlaps = {}
for i = 1, #items do
	local a = items[i]
	for j = i + 1, #items do
		local b = items[j]
		if
			a.yRange[1] < b.yRange[2] - 1e-2
			and a.yRange[2] > b.yRange[1] + 1e-2
			and aabbOverlap(a.aabb, b.aabb, 1e-2)
			and satIntersect(a.poly, b.poly, 1e-2)
		then
			table.insert(overlaps, string.format("%s <-> %s", a.name, b.name))
		end
	end
end

if #footprintErrors > 0 or #roofErrors > 0 or #overlaps > 0 then
	for _, e in footprintErrors do
		print("FOOTPRINT_ERR: " .. e)
	end
	for _, e in roofErrors do
		print("ROOF_OCCLUSION_ERR: " .. e)
	end
	local seen = {}
	for _, ov in overlaps do
		local a, b = ov:match("^(.-) <%-> (.-)$")
		local key = string.gsub(a or ov, "_%d+$", "") .. " <-> " .. string.gsub(b or "", "_%d+$", "")
		if not seen[key] then
			seen[key] = true
			print("OVERLAP_CAT: " .. key .. " (" .. ov .. ")")
		end
	end
	error(
		string.format(
			"JusticeExterior audit failed: %d footprint, %d roof, %d overlap(s)",
			#footprintErrors,
			#roofErrors,
			#overlaps
		)
	)
end

-- 2. Build & serialize maps/JusticeExterior.rbxm
local root = rb.Instance.new("Model")
root.Name = "JusticeExterior"

for _, s in specs do
	local isWedge = s.shapeKind == "Wedge"
	local p = rb.Instance.new(if isWedge then "WedgePart" else "Part")
	p.Name = s.name
	p.Anchored = true
	p.CanCollide = s.canCollide
	p.CanTouch = s.canTouch ~= false
	p.CanQuery = s.canQuery ~= false
	p.CastShadow = s.castShadow ~= false
	p.Size = rb.Vector3.new(s.size[1], s.size[2], s.size[3])
	if not isWedge and s.partShape then
		p.Shape = rb.Enum.PartType[s.partShape]
	end
	if s.cframeMatrix then
		local m = s.cframeMatrix
		p.CFrame = rb.CFrame.new(m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12])
	else
		local cf = rb.CFrame.new(s.pos[1], s.pos[2], s.pos[3])
		if s.rotDeg then
			cf *= rb.CFrame.Angles(math.rad(s.rotDeg[1]), math.rad(s.rotDeg[2]), math.rad(s.rotDeg[3]))
		end
		p.CFrame = cf
	end
	p.Color = rb.Color3.fromRGB(s.colorRGB[1], s.colorRGB[2], s.colorRGB[3])
	p.Material = rb.Enum.Material[s.material]
	p.Transparency = s.transparency or 0
	p.Parent = root
end

if not fs.isDir("maps") then
	fs.writeDir("maps")
end
fs.writeFile("maps/JusticeExterior.rbxm", rb.serializeModel({ root }))
local roundtrip = rb.deserializeModel(fs.readFile("maps/JusticeExterior.rbxm"))[1]
assert(#roundtrip:GetChildren() == #specs, "Roundtrip part count mismatch")
print(
	string.format(
		"JusticeExterior: %d exterior parts | 0 overlaps | 0 footprint errors | 0 RoofLabel occlusion",
		#specs
	)
)
