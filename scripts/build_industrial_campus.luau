-- Build the industrial campus + 4-sided perimeter fence model cleanly into maps/FactoryCampus.rbxm (no .rbxl created).
local rb = require("@lune/roblox")
local fs = require("@lune/fs")
local model = rb.Instance.new("Model")
model.Name = "FactoryCampus"
local function box(name, x, y, z, w, h, d, color, mat)
	local p = rb.Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = rb.Vector3.new(w, h, d)
	p.CFrame = rb.CFrame.new(-705 + x, y, -207.5 + z)
	p.Material = rb.Enum.Material[mat or "Concrete"]
	p.Color = rb.Color3.fromHex(color)
	p.Parent = model
	return p
end
local white, blue, dark = "e1e3dd", "345f82", "354950"
box("LogisticsYard", 0, 3, 0, 214, 0.6, 354, "565a60", "Asphalt")
box("ProductionHall", -20, 15, -5, 109, 24, 268, white)
for _, sign in { -1, 1 } do
	local roof = box("StandingSeamRoof", -20 + sign * 28, 28.3, -5, 56.5, 0.7, 271, blue, "Metal")
	roof.CFrame *= rb.CFrame.Angles(0, 0, -sign * 0.045)
end
for z = -135, 125, 10 do
	box("FacadeJoint", 34.6, 15, z, 0.24, 23, 0.22, "b6bfc2")
	box("Clerestory", 34.7, 24, z, 0.3, 2.2, 8.6, dark, "Glass")
end
for z = -116, 14, 22 do
	box("DockShutter", 34.8, 8.2, z, 0.55, 9.8, 11, "88959a", "Metal")
	box("DockCanopy", 42, 15, z, 15, 0.7, 15, blue, "Metal")
	for _, s in { -1, 1 } do
		box("DockGuide", 52, 3.34, z + s * 6, 27, 0.08, 0.23, "e9d18c")
	end
end
box("OfficeWing", 0, 15.5, 103, 122, 25, 57, white)
box("OfficeParapet", 0, 28.3, 103, 123, 1.2, 58, "c0c8cb")
for x = -55, 56, 11 do
	for _, y in { 11, 21 } do
		box("OfficeWindow", x, y, 131.65, 7.4, 3.5, 0.45, dark, "Glass")
	end
end
for z = 82, 125, 10 do
	for _, y in { 11, 21 } do
		box("EastWindow", 61.1, y, z, 0.45, 3.5, 6.4, dark, "Glass")
	end
end
box("EntryGlass", 61.4, 8.5, 105, 0.6, 10, 12, dark, "Glass")
box("EntryCanopy", 69, 14, 105, 17, 0.7, 22, "c2c9cc", "Metal")
for _, z in { 95, 115 } do
	box("EntryColumn", 76, 8.6, z, 0.7, 10.6, 0.7, white, "Metal")
end
for x = -46, 47, 24 do
	box("RooftopAirUnit", x, 30.6, 103, 10, 3.4, 7, "a3afb3", "Metal")
end
for z = -162, 163, 18 do
	if math.abs(z - 105) > 15 and math.abs(z + 65) > 18 then
		box("PlantingBed", 98, 3.55, z, 10, 0.5, 17, "72865e", "Grass")
		box("TreeTrunk", 98, 6.9, z, 1.1, 7, 1.1, "735b43", "Wood")
		local crown = box("TreeCrown", 98, 12.7, z, 7.8, 11, 7.8, "4d785a", "Grass")
		crown.Shape = rb.Enum.PartType.Ball
		box("FencePost", 104, 6, z, 1, 5.5, 1, "995941")
		for _, y in { 5, 7.5 } do
			box("FenceRail", 104, y, z, 0.35, 0.35, 17.9, "505b59", "Metal")
		end
	end
end
for z = -110, 66, 22 do
	box("YardCentreLine", 83, 3.35, z, 0.35, 0.08, 9, "e5d5a8")
end
for x = -87, 70, 18 do
	box("FrontLawn", x, 3.55, 164, 17.8, 0.5, 12, "759261", "Grass")
	box("FrontTree", x, 6.6, 164, 0.9, 6, 0.9, "745b45", "Wood")
	local c = box("FrontCrown", x, 11, 164, 7, 9, 7, "558061", "Grass")
	c.Shape = rb.Enum.PartType.Ball
end
local fence = rb.Instance.new("Model")
fence.Name = "PerimeterFence"
fence.Parent = model

local function fbox(name, wx, y, wz, w, h, d, color, mat)
	local p = rb.Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = rb.Vector3.new(w, h, d)
	p.CFrame = rb.CFrame.new(wx, y, wz)
	p.Material = rb.Enum.Material[mat or "Concrete"]
	p.Color = rb.Color3.fromHex(color)
	p.Parent = fence
	return p
end

local seenPosts = {}
local function addPost(wx, wz)
	local key = string.format("%.1f_%.1f", wx, wz)
	if seenPosts[key] then
		return
	end
	seenPosts[key] = true
	fbox("FencePost", wx, 6, wz, 1, 5.5, 1, "995941")
end

-- Seed existing East fence end posts (-601, -369.5) .. (-601, -45.5) so we only add corners/extensions.
for dz = -162, 163, 18 do
	if math.abs(dz - 105) > 15 and math.abs(dz + 65) > 18 then
		seenPosts[string.format("%.1f_%.1f", -601, -207.5 + dz)] = true
	end
end

local function fenceRun(x1, z1, x2, z2, skipPostA, skipPostB)
	local dx, dz = x2 - x1, z2 - z1
	local span = math.max(math.abs(dx), math.abs(dz))
	local n = math.max(1, math.ceil(span / 18))
	local horizontal = math.abs(dx) >= math.abs(dz)
	for i = 0, n do
		if not (i == 0 and skipPostA) and not (i == n and skipPostB) then
			addPost(x1 + dx * i / n, z1 + dz * i / n)
		end
	end
	for i = 0, n - 1 do
		local ax, az = x1 + dx * i / n, z1 + dz * i / n
		local bx, bz = x1 + dx * (i + 1) / n, z1 + dz * (i + 1) / n
		local segLen = math.max(math.abs(bx - ax), math.abs(bz - az)) - 1.04
		if segLen > 0.25 then
			local cx, cz = (ax + bx) / 2, (az + bz) / 2
			local w = if horizontal then segLen else 0.35
			local d = if horizontal then 0.35 else segLen
			for _, y in { 5, 7.5 } do
				fbox("FenceRail", cx, y, cz, w, 0.35, d, "505b59", "Metal")
			end
		end
	end
end

-- West (-809), North (-382.5), South (-32.5 with pedestrian gate -638..-622), East corner bridges (-601)
fenceRun(-809, -382.5, -809, -32.5)
fenceRun(-809, -382.5, -601, -382.5)
fenceRun(-809, -32.5, -638, -32.5)
fenceRun(-622, -32.5, -601, -32.5)
addPost(-601, -382.5)
addPost(-601, -32.5)
-- Bridge (-601, -382.5) to existing Northmost East rail end (-378.45), and existing Southmost East rail end (-36.55) to (-601, -32.5)
for _, y in { 5, 7.5 } do
	fbox("FenceRail", -601, y, (-382.0 + -378.45) / 2, 0.35, 0.35, 3.55, "505b59", "Metal")
	fbox("FenceRail", -601, y, (-36.55 + -33.0) / 2, 0.35, 0.35, 3.55, "505b59", "Metal")
end
-- South pedestrian gate pillars (-638..-622) + threshold walkway connecting LogisticsYard (-30.5) to Stop_06_KCN_Path (-25)
for _, gx in { -638, -622 } do
	fbox("SouthGatePillar", gx, 6.75, -32.5, 1.4, 7.0, 1.4, "804935")
	fbox("SouthGateCap", gx, 10.45, -32.5, 1.7, 0.45, 1.7, "c0c8cb")
end
fbox("SouthGateThreshold", -630, 3.12, -27.75, 16, 0.56, 5.5, "b8b6aa")

if not fs.isDir("maps") then
	fs.writeDir("maps")
end
fs.writeFile("maps/FactoryCampus.rbxm", rb.serializeModel({ model }))
local check = rb.deserializeModel(fs.readFile("maps/FactoryCampus.rbxm"))[1]
assert(check and check:FindFirstChild("PerimeterFence"))
print(#check:GetChildren(), "FactoryCampus children |", #check.PerimeterFence:GetChildren(), "PerimeterFence parts")
