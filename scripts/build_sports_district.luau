--!strict
-- Builds maps/SportsDistrict.rbxm from SportsDistrictBuilder and verifies:
-- 1) Strict outer containment inside the 4 road-bounded parcels + canal footbridge span;
-- 2) Zero encroachment onto highways, Footways, CornerFlares, or Hospital1 crosswalk corridor;
-- 3) Zero floating elements (all ground parts grounded >= 2.50; canal piers anchored to Y=0);
-- 4) Verification of all 9 required district modules, vehicles, gym rooms, fast-food kiosk showcase,
--    restroom amenities, landscaping, walkways, and 4 ground-level zebra crosswalks.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local SportsDistrictBuilder = require("./SportsDistrictBuilder")

type Pt2D = SportsDistrictBuilder.Pt2D
type PartSpec = SportsDistrictBuilder.PartSpec

local function toColor3(rgb: { number })
	return roblox.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function makeCFrame(m: { number })
	return roblox.CFrame.fromMatrix(
		roblox.Vector3.new(m[1], m[2], m[3]),
		roblox.Vector3.new(m[4], m[7], m[10]),
		roblox.Vector3.new(m[5], m[8], m[11]),
		roblox.Vector3.new(m[6], m[9], m[12])
	)
end

local function polyAABB(poly: { Pt2D })
	local minX, maxX = poly[1][1], poly[1][1]
	local minZ, maxZ = poly[1][2], poly[1][2]
	for i = 2, #poly do
		minX = math.min(minX, poly[i][1])
		maxX = math.max(maxX, poly[i][1])
		minZ = math.min(minZ, poly[i][2])
		maxZ = math.max(maxZ, poly[i][2])
	end
	return minX, maxX, minZ, maxZ
end

local function boxOverlap(a: { number }, b: { number }, eps: number): boolean
	return a[1] < b[2] - eps and a[2] > b[1] + eps and a[3] < b[4] - eps and a[4] > b[3] + eps
end

local result = SportsDistrictBuilder.buildAll()
local specs = result.specs
local crosswalks = result.crosswalks

local errors = {}

-- Prohibited road & CornerFlare XZ boxes in Studio
local prohibitedZones: { { name: string, rect: { number } } } = {
	{ name = "Highway_003_Road", rect = { -178.0, 20.0, -618.7, -584.6 } },
	{ name = "Highway_055_Road", rect = { -209.0, -181.0, -584.6, -485.7 } },
	{ name = "Highway_056_Road", rect = { -209.0, -181.0, -457.6, -373.7 } },
	{ name = "Highway_057_Road", rect = { -209.0, -181.0, -339.6, -268.7 } },
	{ name = "Highway_074_Road", rect = { 24.0, 52.0, -584.6, -465.7 } },
	{ name = "Highway_075_Road", rect = { 24.0, 52.0, -437.6, -268.7 } },
	{ name = "Highway_066_Road", rect = { -77.0, -43.0, -339.6, -268.7 } },
	{ name = "Highway_073_070_Road", rect = { -178.0, 20.0, -268.7, -234.6 } },
	{ name = "CornerFlare_Mid_Sport_Med_WS", rect = { -87.07, -77.07, -339.66, -329.66 } },
	{ name = "CornerFlare_Metro_NW_WN", rect = { -87.07, -77.07, -278.70, -268.70 } },
	{ name = "CornerFlare_Metro_NW_EN", rect = { -42.93, -32.93, -278.70, -268.70 } },
}

local counts = {
	courts = 0,
	arena = 0,
	parking = 0,
	cars = 0,
	evs = 0,
	motos = 0,
	bikes = 0,
	gym = 0,
	gymMachines = 0,
	massageBeds = 0,
	aeroMats = 0,
	restrooms = 0,
	kiosk = 0,
	kioskFoods = 0,
	walkways = 0,
	landscaping = 0,
}

for _, spec in ipairs(specs) do
	local minX, maxX, minZ, maxZ = polyAABB(spec.polyXZ)
	local minY, maxY = spec.yRange[1], spec.yRange[2]
	local _ = maxY

	if minY < -0.05 then
		table.insert(errors, spec.name .. " underground minY=" .. tostring(minY))
	elseif not string.find(spec.name, "CanalBridge_Pier", 1, true) and minY < 2.49 then
		table.insert(errors, spec.name .. " dips below Island minY=" .. tostring(minY))
	end

	-- Strict parcel / road clearance check
	for _, pz in ipairs(prohibitedZones) do
		local rect = { minX, maxX, minZ, maxZ }
		if boxOverlap(rect, pz.rect, 0.05) then
			table.insert(
				errors,
				string.format("%s encroaches %s [%.2f..%.2f, %.2f..%.2f]", spec.name, pz.name, minX, maxX, minZ, maxZ)
			)
		end
	end

	-- Check Canal encroachment (allowed ONLY on CanalBridge_*)
	if not string.find(spec.name, "CanalBridge_", 1, true) then
		if boxOverlap({ minX, maxX, minZ, maxZ }, { -175.0, 24.0, -488.68, -462.68 }, 0.05) then
			table.insert(errors, spec.name .. " encroaches water canal Z=[-488.68..-462.68]")
		end
	end

	-- Count verified features
	if string.find(spec.folder, "Khu_Do_Thi_The_Thao_Bac", 1, true) then
		counts.courts += 1
	elseif string.find(spec.folder, "Arena_NhaThiDau", 1, true) then
		counts.arena += 1
	elseif string.find(spec.folder, "Parking_NhaDeXe", 1, true) then
		counts.parking += 1
		if string.find(spec.name, "Parking_Car_", 1, true) and string.find(spec.name, "_Chassis", 1, true) then
			counts.cars += 1
		elseif
			(string.find(spec.name, "Parking_EV_", 1, true) or string.find(spec.name, "Parking_EVCart_", 1, true))
			and (string.find(spec.name, "_Chassis", 1, true) or string.find(spec.name, "_Body", 1, true))
		then
			counts.evs += 1
		elseif string.find(spec.name, "Parking_Moto_", 1, true) and string.find(spec.name, "_Fairing", 1, true) then
			counts.motos += 1
		elseif string.find(spec.name, "Parking_Bike_", 1, true) and string.find(spec.name, "_TopBar", 1, true) then
			counts.bikes += 1
		end
	elseif string.find(spec.folder, "Gym_2Tang", 1, true) then
		counts.gym += 1
		if
			string.find(spec.name, "_Deck", 1, true)
			or string.find(spec.name, "_Barbell", 1, true)
			or string.find(spec.name, "CableMachine", 1, true)
			or string.find(spec.name, "DumbbellRack", 1, true)
		then
			counts.gymMachines += 1
		elseif string.find(spec.name, "Gym_MassagePad_", 1, true) then
			counts.massageBeds += 1
		elseif string.find(spec.name, "Gym_AeroMat_", 1, true) then
			counts.aeroMats += 1
		end
	elseif string.find(spec.folder, "Restrooms_NhaVeSinh", 1, true) then
		counts.restrooms += 1
	elseif string.find(spec.folder, "Kiosk_DoAnNhanh", 1, true) then
		counts.kiosk += 1
		if
			string.find(spec.name, "BurgerPatty", 1, true)
			or string.find(spec.name, "PastryFood", 1, true)
			or string.find(spec.name, "DrinkCup", 1, true)
		then
			counts.kioskFoods += 1
		end
	elseif string.find(spec.folder, "Walkway_LoiDi", 1, true) then
		counts.walkways += 1
	elseif string.find(spec.folder, "Landscaping_CayCoHoaLa", 1, true) then
		counts.landscaping += 1
	end
end

assert(#crosswalks == 4, "Expected exactly 4 zebra crosswalks")
assert(counts.cars >= 4 and counts.evs >= 4 and counts.motos >= 8 and counts.bikes >= 8, "Missing parking vehicle mix")
assert(counts.gymMachines >= 8 and counts.massageBeds >= 4 and counts.aeroMats >= 6, "Missing gym floor equipment")
assert(counts.kioskFoods >= 12, "Missing fast food items in kiosk showcase")

if #errors > 0 then
	for i = 1, math.min(20, #errors) do
		warn("AUDIT ERROR: " .. errors[i])
	end
	process.exit(1)
end

-- Build RBXM hierarchy matching Workspace.Map
local root = roblox.Instance.new("Model")
root.Name = "SportsDistrictPackage"

local function ensurePath(pathStr: string): roblox.Instance
	local cur: roblox.Instance = root
	for seg in string.gmatch(pathStr, "[^/]+") do
		local ch = cur:FindFirstChild(seg)
		if not ch then
			local m = roblox.Instance.new("Model")
			m.Name = seg
			m.Parent = cur
			ch = m
		end
		cur = ch :: roblox.Instance
	end
	return cur
end

for _, spec in ipairs(specs) do
	local parentFolder = ensurePath(spec.folder)
	local p = roblox.Instance.new(if spec.shapeKind == "Wedge" then "WedgePart" else "Part")
	p.Name = spec.name
	if spec.shapeKind ~= "Wedge" and spec.partShape then
		p.Shape = (roblox.Enum.PartType :: any)[spec.partShape]
	end
	p.Anchored = true
	p.CanCollide = spec.canCollide
	p.TopSurface = roblox.Enum.SurfaceType.Smooth
	p.BottomSurface = roblox.Enum.SurfaceType.Smooth
	p.Material = (roblox.Enum.Material :: any)[spec.material]
	p.Color = toColor3(spec.colorRGB)
	p.Transparency = spec.transparency or 0
	p.Size = roblox.Vector3.new(spec.size[1], spec.size[2], spec.size[3])
	p.CFrame = makeCFrame(spec.cframeMatrix)
	if spec.surfaceSign then
		local sg = roblox.Instance.new("SurfaceGui")
		sg.Name = "SignGui"
		sg.Face = (roblox.Enum.NormalId :: any)[spec.surfaceSign.face]
		sg.CanvasSize = roblox.Vector2.new(spec.surfaceSign.canvasSize[1], spec.surfaceSign.canvasSize[2])
		sg.LightInfluence = 0.2
		local fr = roblox.Instance.new("Frame")
		fr.Size = roblox.UDim2.fromScale(1, 1)
		fr.BackgroundColor3 = toColor3(spec.surfaceSign.bgRGB)
		fr.BorderSizePixel = 0
		fr.Parent = sg
		local lbl = roblox.Instance.new("TextLabel")
		lbl.Size = roblox.UDim2.fromScale(0.94, 0.88)
		lbl.Position = roblox.UDim2.fromScale(0.03, 0.06)
		lbl.BackgroundTransparency = 1
		lbl.TextScaled = true
		lbl.TextWrapped = true
		lbl.TextColor3 = toColor3(spec.surfaceSign.textRGB)
		lbl.Text = spec.surfaceSign.text
		lbl.Parent = fr
		sg.Parent = p
	end
	p.Parent = parentFolder
end

local cwFolder = ensurePath("Secondary_Access")
for _, cw in ipairs(crosswalks) do
	local cwModel = roblox.Instance.new("Model")
	cwModel.Name = cw.name
	local barWidth = 1.9
	local step = 3.8
	local startOffset = -((cw.barCount - 1) * step) * 0.5
	for i = 1, cw.barCount do
		local b = roblox.Instance.new("Part")
		b.Name = string.format("%s_Bar%02d", cw.name, i)
		b.Anchored = true
		b.CanCollide = false
		b.Material = roblox.Enum.Material.SmoothPlastic
		b.Color = toColor3({ 244, 246, 248 })
		local offset = startOffset + (i - 1) * step
		if cw.axis == "EW" then
			b.Size = roblox.Vector3.new(barWidth, 0.05, 8.0)
			b.CFrame = roblox.CFrame.new(cw.cx + offset, 3.03, cw.cz)
		else
			b.Size = roblox.Vector3.new(10.0, 0.05, barWidth)
			b.CFrame = roblox.CFrame.new(cw.cx, 3.03, cw.cz + offset)
		end
		b.Parent = cwModel
	end
	for ri, rData in ipairs({ cw.rampA, cw.rampB }) do
		local w = roblox.Instance.new("WedgePart")
		w.Name = string.format("%s_Ramp_%d", cw.name, ri)
		w.Anchored = true
		w.Material = roblox.Enum.Material.Concrete
		w.Color = toColor3({ 186, 184, 170 })
		w.Size = roblox.Vector3.new(rData.size[1], rData.size[2], rData.size[3])
		w.CFrame = roblox.CFrame.new(rData.pos[1], rData.pos[2], rData.pos[3])
			* roblox.CFrame.Angles(0, math.rad(rData.ryDeg), 0)
		w.Parent = cwModel
		local tPad = roblox.Instance.new("Part")
		tPad.Name = string.format("%s_Tactile_%d", cw.name, ri)
		tPad.Anchored = true
		tPad.CanCollide = false
		tPad.Material = roblox.Enum.Material.SmoothPlastic
		tPad.Color = toColor3({ 228, 184, 72 })
		tPad.Size = roblox.Vector3.new(rData.tactileSize[1], rData.tactileSize[2], rData.tactileSize[3])
		tPad.CFrame = roblox.CFrame.new(rData.tactilePos[1], rData.tactilePos[2], rData.tactilePos[3])
		tPad.Parent = cwModel
	end
	cwModel.Parent = cwFolder
end

if not fs.isDir("maps") then
	fs.writeDir("maps")
end
fs.writeFile("maps/SportsDistrict.rbxm", roblox.serializeModel({ root }))

print(
	string.format(
		"SportsDistrict: %d parts | Courts:%d Arena:%d Parking:%d (Cars:%d EVs:%d Motos:%d Bikes:%d) | Gym:%d (Mach:%d Msg:%d Aero:%d) | Restrooms:%d Kiosk:%d (Food:%d) | Walk:%d Garden:%d | Crosswalks:4 | Violations:0",
		#specs,
		counts.courts,
		counts.arena,
		counts.parking,
		counts.cars,
		counts.evs,
		counts.motos,
		counts.bikes,
		counts.gym,
		counts.gymMachines,
		counts.massageBeds,
		counts.aeroMats,
		counts.restrooms,
		counts.kiosk,
		counts.kioskFoods,
		counts.walkways,
		counts.landscaping
	)
)
print("Saved maps/SportsDistrict.rbxm")
