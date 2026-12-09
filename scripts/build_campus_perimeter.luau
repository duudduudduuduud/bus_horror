-- Produce a property-scoped Rojo patch for PerimeterFence + Stop_06 (Cảng - Khu Công Nghiệp) in GuideRealm Experience 2.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local function model()
	return { ["$className"] = "Model", ["$ignoreUnknownInstances"] = true }
end
local fence = model()
local stop = model()
local function box(parent, name, x, y, z, w, h, d, color, mat)
	local p = { Anchored = true, Size = { w, h, d }, Position = { x, y, z }, Color = color, Material = mat }
	parent[name] = { ["$className"] = "Part", ["$properties"] = p }
	return parent[name]
end
local brick = { 0.60, 0.35, 0.26 }
local gateBrick = { 0.50, 0.29, 0.21 }
local metal = { 0.31, 0.36, 0.35 }
local function postKey(px, pz)
	return string.format("Post_%d_%d", math.round(px * 10), math.round(pz * 10))
end
local function run(id, x, z, xx, zz)
	local n = math.ceil(math.max(math.abs(xx - x), math.abs(zz - z)) / 18)
	local horiz = math.abs(xx - x) >= math.abs(zz - z)
	for i = 0, n do
		local t = i / n
		local px, pz = x + (xx - x) * t, z + (zz - z) * t
		local key = postKey(px, pz)
		if not fence[key] then
			box(fence, key, px, 6, pz, 1, 5.5, 1, brick, "Concrete")
		end
	end
	for i = 0, n - 1 do
		local ax, az = x + (xx - x) * i / n, z + (zz - z) * i / n
		local bx, bz = x + (xx - x) * (i + 1) / n, z + (zz - z) * (i + 1) / n
		local seg = math.max(math.abs(bx - ax), math.abs(bz - az)) - 1.04
		if seg > 0.25 then
			for r, y in { 5, 7.5 } do
				box(
					fence,
					string.format("%s_%d_r%d", id, i, r),
					(ax + bx) / 2,
					y,
					(az + bz) / 2,
					if horiz then seg else 0.35,
					0.35,
					if horiz then 0.35 else seg,
					metal,
					"Metal"
				)
			end
		end
	end
end
run("West", -809, -382.5, -809, -32.5)
run("North", -809, -382.5, -601, -382.5)
run("SouthW", -809, -32.5, -638, -32.5)
run("SouthE", -622, -32.5, -601, -32.5)
for _, gx in { -638, -622 } do
	box(fence, "GatePillar_" .. math.abs(gx), gx, 6.75, -32.5, 1.4, 7.0, 1.4, gateBrick, "Concrete")
	box(fence, "GateCap_" .. math.abs(gx), gx, 10.45, -32.5, 1.7, 0.45, 1.7, { 0.75, 0.78, 0.80 }, "Concrete")
end
box(fence, "SouthGateThreshold", -630, 3.12, -27.75, 16, 0.56, 5.5, { 0.72, 0.72, 0.68 }, "Concrete")
-- Bridge corner posts (-601, -382.5) and (-601, -32.5) to existing East fence rails (-378.45 and -36.55).
for _, y in { 5, 7.5 } do
	box(fence, "EastNorth_" .. math.round(y * 10), -601, y, (-382.0 + -378.45) / 2, 0.35, 0.35, 3.55, metal, "Metal")
	box(fence, "EastSouth_" .. math.round(y * 10), -601, y, (-36.55 + -33.0) / 2, 0.35, 0.35, 3.55, metal, "Metal")
end
-- Official Stop_06 located on Highway_Segment_045 (Z=10) between Cảng & Khu Công Nghiệp.
box(stop, "Stop_06_Platform", -632, 3.2, -17.5, 64, 0.5, 10, { 0.72, 0.72, 0.68 }, "Concrete")
box(stop, "Stop_06_KCN_Path", -630, 3.2, -23.75, 16, 0.5, 2.46, { 0.72, 0.72, 0.68 }, "Concrete")
local pole = box(stop, "Stop_06_Marker", -651.75, 8.0, -18.4, 2.5, 9.0, 1.6, metal, "Metal")
local zone = box(stop, "Stop_06_Zone", -634, 4.9, -7.2, 28, 3.8, 10, { 0.28, 0.75, 0.42 }, "SmoothPlastic")
zone["$properties"].CanCollide = false
zone["$properties"].Transparency = 1
for _, node in { zone, pole } do
	node["$attributes"] = { StopIndex = 6, StopName = "Cảng – Khu Công Nghiệp", DwellTimeSeconds = 8 }
end
zone["$properties"].Tags = { "BH_Stop", "BH_BoardingZone" }
pole["$properties"].Tags = { "BH_Stop" }
local sign = box(stop, "Stop_06_Flag", -652.2, 11.4, -18.4, 6.2, 3.1, 0.5, { 0.10, 0.26, 0.30 }, "Metal")
sign["Back"] = {
	["$className"] = "SurfaceGui",
	["$properties"] = { Face = "Back" },
	Number = {
		["$className"] = "TextLabel",
		["$properties"] = {
			Size = { UDim2 = { { 1, 0 }, { 1, 0 } } },
			Text = "TRẠM 06 | CẢNG - KCN",
			TextScaled = true,
			TextColor3 = { 1, 0.96, 0.8 },
			BackgroundTransparency = 1,
		},
	},
}
box(stop, "Stop_06_ShelterRoof", -634, 11.35, -19.5, 16.4, 0.45, 5.0, { 0.16, 0.28, 0.34 }, "Metal")
box(stop, "Stop_06_Bench", -634, 4.9, -18.4, 9.0, 0.45, 1.8, { 0.55, 0.37, 0.23 }, "Wood")
local map = model()
map.Districts = { ["$className"] = "Folder", ["$ignoreUnknownInstances"] = true, Khu_Cong_Nghiep = model() }
map.Districts.Khu_Cong_Nghiep.FactoryCampus = model()
map.Districts.Khu_Cong_Nghiep.FactoryCampus.PerimeterFence = fence
map.Route = model()
map.Route.Stops = model()
map.Route.Stops.Stop_06 = stop
local tree = {
	["$className"] = "DataModel",
	["$ignoreUnknownInstances"] = true,
	Workspace = { ["$className"] = "Workspace", ["$ignoreUnknownInstances"] = true, Map = map },
}
fs.writeFile(
	"maps/campus.project.json",
	serde.encode("json", {
		name = "Industrial campus fence and Stop 06",
		servePort = 34886,
		servePlaceIds = { 105750473077842 },
		tree = tree,
	}, true)
)
