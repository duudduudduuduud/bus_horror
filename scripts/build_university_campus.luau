--!strict
-- Build maps/UniversityCampus.rbxm (no .rbxl created) and run an exhaustive 3D overlap self-audit.
local fs = require("@lune/fs")
local rb = require("@lune/roblox")
local UniversityCampusBuilder = require("./UniversityCampusBuilder")

local specs = UniversityCampusBuilder.build()

-- Verify 0 self-intersections in 3D between EVERY pair except Uni_CampusBaseLawn floor vs layer-2 pads above it
local function aabbFromPoly(poly: { { number } }): (number, number, number, number)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, p in poly do
		minX, maxX = math.min(minX, p[1]), math.max(maxX, p[1])
		minZ, maxZ = math.min(minZ, p[2]), math.max(maxZ, p[2])
	end
	return minX, maxX, minZ, maxZ
end

local function projectPolyAxis(poly: { { number } }, ax: number, az: number): (number, number)
	local lo, hi = math.huge, -math.huge
	for _, p in poly do
		local d = p[1] * ax + p[2] * az
		if d < lo then
			lo = d
		end
		if d > hi then
			hi = d
		end
	end
	return lo, hi
end

local function polygonsIntersectSAT(a: { { number } }, b: { { number } }, eps: number): boolean
	for _, poly in { a, b } do
		for i = 1, #poly do
			local p1 = poly[i]
			local p2 = poly[(i % #poly) + 1]
			local dx, dz = p2[1] - p1[1], p2[2] - p1[2]
			local len = math.sqrt(dx * dx + dz * dz)
			if len > 1e-6 then
				local nx, nz = -dz / len, dx / len
				local a1, a2 = projectPolyAxis(a, nx, nz)
				local b1, b2 = projectPolyAxis(b, nx, nz)
				if a2 <= b1 + eps or b2 <= a1 + eps then
					return false
				end
			end
		end
	end
	return true
end

local overlaps = 0
for i = 1, #specs do
	local a = specs[i]
	local ax1, ax2, az1, az2 = aabbFromPoly(a.polyXZ)
	for j = i + 1, #specs do
		local b = specs[j]
		if a.yRange[1] < b.yRange[2] - 1e-3 and a.yRange[2] > b.yRange[1] + 1e-3 then
			local bx1, bx2, bz1, bz2 = aabbFromPoly(b.polyXZ)
			if
				ax1 < bx2 - 1e-2
				and ax2 > bx1 + 1e-2
				and az1 < bz2 - 1e-2
				and az2 > bz1 + 1e-2
				and polygonsIntersectSAT(a.polyXZ, b.polyXZ, 1e-2)
			then
				overlaps += 1
				print(
					string.format(
						"OVERLAP #%d: %s (Y=%.2f..%.2f) vs %s (Y=%.2f..%.2f)",
						overlaps,
						a.name,
						a.yRange[1],
						a.yRange[2],
						b.name,
						b.yRange[1],
						b.yRange[2]
					)
				)
			end
		end
	end
end
assert(overlaps == 0, string.format("Found %d 3D overlaps in UniversityCampusBuilder!", overlaps))

local root = rb.Instance.new("Model")
root.Name = "Khuon_Vien_Dai_Hoc"

local folderMap: { [string]: any } = {
	["Districts/Khuon_Vien_Dai_Hoc"] = root,
}

local function getFolder(path: string): any
	if folderMap[path] then
		return folderMap[path]
	end
	local node = rb.Instance.new("Model")
	node.Name = path:match("([^/]+)$") or path
	node.Parent = root
	folderMap[path] = node
	return node
end

local function makeSurfaceSign(part: any, sign: UniversityCampusBuilder.SurfaceSignSpec)
	local sg = rb.Instance.new("SurfaceGui")
	sg.Name = "SignSurfaceGui"
	sg.Face = rb.Enum.NormalId[sign.face]
	local cw, ch = 900, 320
	if sign.canvasSize then
		cw = math.min(986, sign.canvasSize[1])
		ch = math.max(48, math.floor(sign.canvasSize[2] * cw / math.max(sign.canvasSize[1], 1)))
	elseif part.Size.X / math.max(part.Size.Y, 0.1) > 4.5 then
		cw = math.min(986, math.max(300, math.floor(part.Size.X * 50)))
		ch = math.max(48, math.floor(cw * part.Size.Y / math.max(part.Size.X, 0.1)))
	end
	sg.CanvasSize = rb.Vector2.new(cw, ch)
	local bg = rb.Instance.new("Frame")
	bg.Size = rb.UDim2.fromScale(1, 1)
	local bgC = sign.bgRGB or { 242, 111, 33 }
	bg.BackgroundColor3 = rb.Color3.fromRGB(bgC[1], bgC[2], bgC[3])
	bg.BorderSizePixel = 0
	bg.Parent = sg
	local lbl = rb.Instance.new("TextLabel")
	lbl.Size = rb.UDim2.fromScale(0.92, 0.8)
	lbl.Position = rb.UDim2.fromScale(0.04, 0.1)
	lbl.BackgroundTransparency = 1
	local tc = sign.textRGB or { 255, 255, 255 }
	lbl.TextColor3 = rb.Color3.fromRGB(tc[1], tc[2], tc[3])
	lbl.TextScaled = true
	lbl.TextWrapped = true
	lbl.Text = sign.text
	lbl.Parent = bg
	sg.Parent = part
end

for _, s in specs do
	local isWedge = s.shapeKind == "Wedge"
	local p = rb.Instance.new(if isWedge then "WedgePart" else "Part")
	p.Name = s.name
	p.Anchored = true
	p.CanCollide = s.canCollide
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
	if s.surfaceSign then
		makeSurfaceSign(p, s.surfaceSign)
	end
	p.Parent = getFolder(s.folder)
end

if not fs.isDir("maps") then
	fs.writeDir("maps")
end
fs.writeFile("maps/UniversityCampus.rbxm", rb.serializeModel({ root }))
local roundtrip = rb.deserializeModel(fs.readFile("maps/UniversityCampus.rbxm"))[1]
local uc = roundtrip:FindFirstChild("UniversityCampus")
local pf = roundtrip:FindFirstChild("PerimeterFence")
assert(uc and pf, "Expected UniversityCampus and PerimeterFence submodels")
print(
	string.format(
		"UniversityCampus: %d interior parts | PerimeterFence: %d fence parts | 0 overlaps",
		#uc:GetChildren(),
		#pf:GetChildren()
	)
)
