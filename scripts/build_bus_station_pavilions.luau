--!strict
-- Builds and verifies the circular lotus-dome bus station pavilions & sidewalk network,
-- saves maps/BusStationPavilions.rbxm, and reports the Lune audit summary.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local BusStationPavilionBuilder = require("./BusStationPavilionBuilder")

local function toColor3(rgb: { number })
	return roblox.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function makeCFrame(sp: BusStationPavilionBuilder.PartSpec)
	if sp.cframeMatrix then
		local m = sp.cframeMatrix
		return roblox.CFrame.fromMatrix(
			roblox.Vector3.new(m[1], m[2], m[3]),
			roblox.Vector3.new(m[4], m[5], m[6]),
			roblox.Vector3.new(m[7], m[8], m[9]),
			roblox.Vector3.new(m[10], m[11], m[12])
		)
	end
	return roblox.CFrame.new(sp.pos[1], sp.pos[2], sp.pos[3])
end

local specs = BusStationPavilionBuilder.buildAll()
local audit = BusStationPavilionBuilder.audit(specs)
print(audit.summary)
if #audit.overlaps > 0 then
	for _, o in ipairs(audit.overlaps) do
		warn("OVERLAP: " .. o)
	end
end
if not audit.ok then
	process.exit(1)
end

local root = roblox.Instance.new("Model")
root.Name = "BusStationPavilionsPackage"

local containers: { [string]: any } = {}
for _, modelName in ipairs({ "LotusPavilion27", "LotusPavilion474", "SidewalkNetwork" }) do
	local m = roblox.Instance.new("Model")
	m.Name = modelName
	m.Parent = root
	containers[modelName] = m
end

for _, sp in ipairs(specs) do
	local inst: any = roblox.Instance.new(sp.instanceClass)
	inst.Name = sp.name
	inst.Size = roblox.Vector3.new(sp.size[1], sp.size[2], sp.size[3])
	inst.CFrame = makeCFrame(sp)
	inst.Anchored = true
	inst.CanCollide = sp.canCollide
	inst.Color = toColor3(sp.colorRGB)
	inst.Material = (roblox.Enum.Material :: any)[sp.material]
	if sp.transparency and sp.transparency > 0 then
		inst.Transparency = sp.transparency
	end
	if sp.instanceClass == "Part" then
		local shapeName = sp.partShape or "Block"
		inst.Shape = (roblox.Enum.PartType :: any)[shapeName]
	elseif sp.instanceClass == "Seat" then
		inst.Disabled = if sp.disabled ~= nil then sp.disabled else false
	end
	inst.Parent = containers[sp.model]
end

if not fs.isDir("maps") then
	fs.writeDir("maps")
end
fs.writeFile("maps/BusStationPavilions.rbxm", roblox.serializeModel({ root }))
print("Saved maps/BusStationPavilions.rbxm")
