--!strict
-- Builds and verifies the unified 4-floor MetropolisBusStation hub (`Administration`,
-- `DriverServicesInterior`, `RearWaveCanopy`), saves maps/BusStationHub.rbxm, and
-- reports the Lune audit summary.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local BusStationHubBuilder = require("./BusStationHubBuilder")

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

local specs = BusStationHubBuilder.buildAll()
local doors = BusStationHubBuilder.buildDoorAssemblies()
local audit = BusStationHubBuilder.audit(specs, doors)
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
root.Name = "BusStationHubPackage"

local adminModel = roblox.Instance.new("Model")
adminModel.Name = "Administration"
adminModel.Parent = root

local interiorModel = roblox.Instance.new("Model")
interiorModel.Name = "DriverServicesInterior"
interiorModel.Parent = adminModel

local rearCanopyModel = roblox.Instance.new("Model")
rearCanopyModel.Name = "RearWaveCanopy"
rearCanopyModel.Parent = root

local containers: { [string]: any } = {
	Administration = adminModel,
	DriverServicesInterior = interiorModel,
	RearWaveCanopy = rearCanopyModel,
}

for _, sp in ipairs(specs) do
	local inst: any = roblox.Instance.new(sp.instanceClass)
	inst.Name = sp.name
	inst.Size = roblox.Vector3.new(sp.size[1], sp.size[2], sp.size[3])
	inst.CFrame = makeCFrame(sp.cframe)
	inst.Anchored = true
	inst.CanCollide = sp.canCollide
	inst.Color = toColor3(sp.color)
	inst.Material = (roblox.Enum.Material :: any)[sp.material]
	if sp.transparency and sp.transparency > 0 then
		inst.Transparency = sp.transparency
	end
	if sp.instanceClass == "Part" then
		local shapeName = sp.partShape or "Block"
		inst.Shape = (roblox.Enum.PartType :: any)[shapeName]
	elseif sp.instanceClass == "Seat" then
		inst.Disabled = false
	end

	if sp.surfaceGui then
		local sg: any = roblox.Instance.new("SurfaceGui")
		sg.Name = "SignGui"
		sg.Face = (roblox.Enum.NormalId :: any)[sp.surfaceGui.face]
		sg.SizingMode = (roblox.Enum.SurfaceGuiSizingMode :: any).FixedSize
		local cs = sp.surfaceGui.canvasSize or { 1000, 100 }
		sg.CanvasSize = roblox.Vector2.new(cs[1], cs[2])
		sg.PixelsPerStud = 50
		sg.ClipsDescendants = true
		local lbl: any = roblox.Instance.new("TextLabel")
		lbl.Name = "Label"
		lbl.Size = roblox.UDim2.fromScale(0.92, 0.84)
		lbl.Position = roblox.UDim2.fromScale(0.04, 0.08)
		lbl.BackgroundTransparency = 1
		lbl.TextColor3 = roblox.Color3.new(1, 1, 1)
		lbl.TextScaled = true
		lbl.TextWrapped = true
		lbl.Text = sp.surfaceGui.text
		lbl.Parent = sg
		sg.Parent = inst
	end

	if sp.prompt then
		local pp: any = roblox.Instance.new("ProximityPrompt")
		pp.Name = sp.prompt.name
		pp.ObjectText = sp.prompt.objectText
		pp.ActionText = sp.prompt.actionText
		pp.MaxActivationDistance = sp.prompt.maxDistance
		pp.HoldDuration = sp.prompt.holdDuration
		pp.RequiresLineOfSight = false
		pp.Parent = inst
	end

	if sp.surfaceLight then
		local sl: any = roblox.Instance.new("SurfaceLight")
		sl.Name = "FixtureLight"
		sl.Face = (roblox.Enum.NormalId :: any)[sp.surfaceLight.face]
		sl.Brightness = sp.surfaceLight.brightness
		sl.Range = sp.surfaceLight.range
		sl.Color = toColor3(sp.surfaceLight.color)
		sl.Parent = inst
		if sp.surfaceLight.pointBrightness and sp.surfaceLight.pointRange then
			local pl: any = roblox.Instance.new("PointLight")
			pl.Name = "AmbientFillLight"
			pl.Brightness = sp.surfaceLight.pointBrightness
			pl.Range = sp.surfaceLight.pointRange
			pl.Color = toColor3(sp.surfaceLight.color)
			pl.Parent = inst
		end
	end

	inst.Parent = containers[sp.model]
end

local doorsFolder = roblox.Instance.new("Model")
doorsFolder.Name = "GlassDoors"
doorsFolder:SetAttribute("DoorGroup", "ExteriorGlassDoor")
doorsFolder.Parent = adminModel

for _, d in ipairs(doors) do
	local doorModel: any = roblox.Instance.new("Model")
	doorModel.Name = d.name
	doorModel:SetAttribute("DoorGroup", "ExteriorGlassDoor")
	doorModel:SetAttribute("DoorKind", "DoubleSwing")
	doorModel:SetAttribute("PortalSide", d.portalSide)
	doorModel:SetAttribute("IsOpen", false)
	doorModel:SetAttribute("OpenAngleDeg", 88)
	doorModel.Parent = doorsFolder

	local frameFolder: any = roblox.Instance.new("Folder")
	frameFolder.Name = "Frame"
	frameFolder.Parent = doorModel
	for _, fp in ipairs(d.frameParts) do
		local inst: any = roblox.Instance.new("Part")
		inst.Name = fp.name
		inst.Shape = (roblox.Enum.PartType :: any).Block
		inst.Size = roblox.Vector3.new(fp.size[1], fp.size[2], fp.size[3])
		inst.CFrame = makeCFrame(fp.cframe)
		inst.Anchored = true
		inst.CanCollide = fp.canCollide
		inst.Color = toColor3(fp.color)
		inst.Material = (roblox.Enum.Material :: any)[fp.material]
		inst.Parent = frameFolder
	end

	for _, w in ipairs(d.wings) do
		local wingModel: any = roblox.Instance.new("Model")
		wingModel.Name = w.name
		wingModel:SetAttribute("Side", w.side)
		wingModel:SetAttribute("IsOpen", false)
		wingModel:SetAttribute("OpenAngleDeg", w.openAngleDeg)
		wingModel:SetAttribute("ClosedCFrame", makeCFrame(w.hingeCFrame))
		wingModel:SetAttribute("OpenCFrame", makeCFrame(w.openCFrame))
		wingModel:SetAttribute("SlideOffset", roblox.Vector3.new(w.slideOffset[1], w.slideOffset[2], w.slideOffset[3]))
		wingModel.Parent = doorModel

		local hingePart: any = nil
		local createdParts: { any } = {}
		for _, wp in ipairs(w.parts) do
			local part: any = roblox.Instance.new("Part")
			part.Name = wp.name
			part.Shape = (roblox.Enum.PartType :: any)[wp.partShape or "Block"]
			part.Size = roblox.Vector3.new(wp.size[1], wp.size[2], wp.size[3])
			part.CFrame = makeCFrame(wp.cframe)
			part.Anchored = true
			part.CanCollide = wp.canCollide
			part.Color = toColor3(wp.color)
			part.Material = (roblox.Enum.Material :: any)[wp.material]
			if wp.transparency and wp.transparency > 0 then
				part.Transparency = wp.transparency
			end
			part.Parent = wingModel
			if wp.name == "Hinge" then
				hingePart = part
			else
				table.insert(createdParts, part)
			end
		end
		if hingePart then
			for _, p in ipairs(createdParts) do
				local weld: any = roblox.Instance.new("WeldConstraint")
				weld.Name = "HingeWeld"
				weld.Part0 = hingePart
				weld.Part1 = p
				weld.Parent = p
			end
			wingModel.PrimaryPart = hingePart
			wingModel.WorldPivot = hingePart.CFrame
		end
	end
end

if not fs.isDir("maps") then
	fs.writeDir("maps")
end
fs.writeFile("maps/BusStationHub.rbxm", roblox.serializeModel({ root }))
print("Saved maps/BusStationHub.rbxm")
