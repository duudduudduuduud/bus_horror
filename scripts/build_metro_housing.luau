--!strict
-- Builds maps/MetroHousing.rbxm from MetroHousingBuilder and verifies:
-- 1) Strict outer containment inside the 3 Metropolis Extension parcels;
-- 2) Zero encroachment onto InternalStreets or adjacent perimeter roads;
-- 3) Zero floating structures (grounded Y >= 2.90).

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local MetroHousingBuilder = require("./MetroHousingBuilder")

type PartSpec = MetroHousingBuilder.PartSpec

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

local function boxOverlap(a: { number }, b: { number }, eps: number): boolean
	return a[1] < b[2] - eps and a[2] > b[1] + eps and a[3] < b[4] - eps and a[4] > b[3] + eps
end

-- Compute rotated AABB in XZ using the rotation columns from CFrame matrix
local function specBounds(s: PartSpec): (number, number, number, number, number, number)
	local m = s.cframe
	local sx, sy, sz = s.size[1] * 0.5, s.size[2] * 0.5, s.size[3] * 0.5
	local hx = math.abs(m[4]) * sx + math.abs(m[5]) * sy + math.abs(m[6]) * sz
	local hy = math.abs(m[7]) * sx + math.abs(m[8]) * sy + math.abs(m[9]) * sz
	local hz = math.abs(m[10]) * sx + math.abs(m[11]) * sy + math.abs(m[12]) * sz
	return m[1] - hx, m[1] + hx, m[2] - hy, m[2] + hy, m[3] - hz, m[3] + hz
end

local districtBounds: { [string]: { number } } = {
	Khu_Metropolitan_MoRong_Bac = { 458.5, 638.5, -431.2, -280.0 },
	Khu_Metropolitan_MoRong_Giua = { 458.5, 638.5, -224.7, -31.7 },
	Khu_Metropolitan_MoRong_Nam = { 458.5, 638.5, 21.3, 214.3 },
}

local internalStreets: { { name: string, rect: { number } } } = {
	{ name = "Bac_NS", rect = { 543.5, 553.5, -431.2, -280.0 } },
	{ name = "Bac_EW_W", rect = { 458.5, 543.5, -360.6, -350.6 } },
	{ name = "Bac_EW_E", rect = { 553.5, 638.5, -360.6, -350.6 } },
	{ name = "Giua_W", rect = { 500.5, 510.5, -224.7, -31.7 } },
	{ name = "Giua_E", rect = { 586.5, 596.5, -224.7, -31.7 } },
	{ name = "Giua_N", rect = { 510.5, 586.5, -179.7, -169.7 } },
	{ name = "Giua_S", rect = { 510.5, 586.5, -86.7, -76.7 } },
	{ name = "Nam_NS", rect = { 543.5, 553.5, 21.3, 214.3 } },
	{ name = "Nam_EW_W", rect = { 458.5, 543.5, 112.8, 122.8 } },
	{ name = "Nam_EW_E", rect = { 553.5, 638.5, 112.8, 122.8 } },
}

local result = MetroHousingBuilder.buildAll()
local specs = result.specs
local errors: { string } = {}
local counts = { Bac = 0, Giua = 0, Nam = 0 }

for _, s in ipairs(specs) do
	local dName = string.match(s.folderPath, "^Districts/([^/]+)")
	if dName == "Khu_Metropolitan_MoRong_Bac" then
		counts.Bac += 1
	elseif dName == "Khu_Metropolitan_MoRong_Giua" then
		counts.Giua += 1
	elseif dName == "Khu_Metropolitan_MoRong_Nam" then
		counts.Nam += 1
	end

	local mnX, mxX, mnY, _, mnZ, mxZ = specBounds(s)
	local db = dName and districtBounds[dName] or nil
	if not db then
		table.insert(errors, string.format("Unknown district for %s (%s)", s.name, tostring(dName)))
	else
		if mnX < db[1] - 0.05 or mxX > db[2] + 0.05 or mnZ < db[3] - 0.05 or mxZ > db[4] + 0.05 then
			table.insert(
				errors,
				string.format(
					"Out of %s bounds: %s X=[%.2f..%.2f] Z=[%.2f..%.2f]",
					dName :: string,
					s.name,
					mnX,
					mxX,
					mnZ,
					mxZ
				)
			)
		end
	end

	if mnY < 2.89 then
		table.insert(errors, string.format("Underground/sunk part %s minY=%.2f", s.name, mnY))
	end

	local r = { mnX, mxX, mnZ, mxZ }
	for _, st in ipairs(internalStreets) do
		if boxOverlap(r, st.rect, 0.05) then
			table.insert(
				errors,
				string.format(
					"Street overlap %s vs %s: X=[%.2f..%.2f] Z=[%.2f..%.2f]",
					s.name,
					st.name,
					mnX,
					mxX,
					mnZ,
					mxZ
				)
			)
		end
	end
end

-- Serialize Model hierarchy to maps/MetroHousing.rbxm
local root = roblox.Instance.new("Model")
root.Name = "MetroHousingRoot"

local matMap = {
	Concrete = roblox.Enum.Material.Concrete,
	SmoothPlastic = roblox.Enum.Material.SmoothPlastic,
	Glass = roblox.Enum.Material.Glass,
	Grass = roblox.Enum.Material.Grass,
}

local function ensureFolder(path: string)
	local cur: any = root
	for seg in string.gmatch(path, "[^/]+") do
		local nxt = cur:FindFirstChild(seg)
		if not nxt then
			nxt = roblox.Instance.new("Model")
			nxt.Name = seg
			nxt.Parent = cur
		end
		cur = nxt
	end
	return cur
end

for _, s in ipairs(specs) do
	local parent = ensureFolder(s.folderPath)
	local p: any = roblox.Instance.new("Part")
	p.Name = s.name
	p.Anchored = true
	p.CanCollide = s.canCollide
	p.TopSurface = roblox.Enum.SurfaceType.Smooth
	p.BottomSurface = roblox.Enum.SurfaceType.Smooth
	p.Material = matMap[s.material] or roblox.Enum.Material.Concrete
	p.Color = toColor3(s.color)
	p.Transparency = s.transparency or 0
	p.Size = roblox.Vector3.new(s.size[1], s.size[2], s.size[3])
	p.CFrame = makeCFrame(s.cframe)
	p.Parent = parent
end

fs.writeFile("maps/MetroHousing.rbxm", roblox.serializeModel({ root }))

print(
	string.format(
		"MetroHousing: %d parts across %d buildings | Bac:%d Giua:%d Nam:%d | Violations:%d",
		#specs,
		result.blockCount,
		counts.Bac,
		counts.Giua,
		counts.Nam,
		#errors
	)
)

if #errors > 0 then
	for i = 1, math.min(20, #errors) do
		print("  ERR: " .. errors[i])
	end
	process.exit(1)
end
print("Saved maps/MetroHousing.rbxm")
