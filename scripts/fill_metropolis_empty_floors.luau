-- Run in Roblox Studio Command Bar, Edit mode, on the existing place.
-- Preview first. Set APPLY = true only after reviewing the listed empty floors.
-- No original instance is moved, resized, recolored, removed or replaced.
local APPLY = false
local EPS = 0.03
local RunService = game:GetService("RunService")
assert(RunService:IsStudio() and not RunService:IsRunning(), "Edit mode only")

local map = workspace:FindFirstChild("Map")
local districts = map and map:FindFirstChild("Districts")
assert(districts, "Existing Workspace.Map.Districts is required")

local districtNames = {
	"Khu_Metropolitan_MoRong_Bac",
	"Khu_Metropolitan_MoRong_Giua",
	"Khu_Metropolitan_MoRong_Nam",
}

-- Exact office design already present in MetroHousingBuilder and exported models.
local function suffixes(floor)
	local result = { "_OfficeCore_F" .. floor, "_CeilingGlow_F" .. floor }
	for row = 1, 3 do
		for _, side in ipairs({ "W", "E" }) do
			for _, kind in ipairs({ "Desk", "Mon", "Chair" }) do
				table.insert(result, string.format("_%s_F%d_%d_%s", kind, floor, row, side))
			end
		end
	end
	return result
end

local function localBounds(frame, cf, size)
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	local rel = frame:ToObjectSpace(cf)
	for _, x in ipairs({ -1, 1 }) do
		for _, y in ipairs({ -1, 1 }) do
			for _, z in ipairs({ -1, 1 }) do
				local p = rel:PointToWorldSpace(Vector3.new(x * size.X, y * size.Y, z * size.Z) / 2)
				low = Vector3.new(math.min(low.X, p.X), math.min(low.Y, p.Y), math.min(low.Z, p.Z))
				high = Vector3.new(math.max(high.X, p.X), math.max(high.Y, p.Y), math.max(high.Z, p.Z))
			end
		end
	end
	return low, high
end

local function overlap(a, b, c, d)
	return a.X < d.X - EPS and b.X > c.X + EPS
		and a.Y < d.Y - EPS and b.Y > c.Y + EPS
		and a.Z < d.Z - EPS and b.Z > c.Z + EPS
end

local function inside(a, b, c, d)
	return a.X >= c.X - EPS and b.X <= d.X + EPS
		and a.Y >= c.Y - EPS and b.Y <= d.Y + EPS
		and a.Z >= c.Z - EPS and b.Z <= d.Z + EPS
end

local function near(a, b)
	return (a - b).Magnitude <= EPS
end

local floors = {}
local upperCores = 0
local upperModels = 0
for _, districtName in ipairs(districtNames) do
	local district = districts:FindFirstChild(districtName)
	if not district then
		warn("MISSING DISTRICT:", districtName)
		continue
	end
	for _, tower in ipairs(district:GetChildren()) do
		if not tower:IsA("Model") or not string.match(tower.Name, "_Tower$") then
			continue
		end
		local name = tower.Name
		-- Upper shafts in the committed design contain a full-volume WindowCore.
		-- Never modify the core, its opacity, its collision or the facade.
		for _, part in ipairs(tower:GetDescendants()) do
			if part:IsA("BasePart") and string.match(part.Name, "_WindowCore$") then
				upperCores += 1
			end
		end
		upperModels += 1
		for f = 2, 3 do
			local lower = tower:FindFirstChild(name .. "_PodiumSlab_" .. (f - 1))
			local upper = tower:FindFirstChild(name .. "_PodiumSlab_" .. f)
			if not lower or not upper or not lower:IsA("BasePart") or not upper:IsA("BasePart") then
				continue
			end
			local gap = lower.CFrame:ToObjectSpace(upper.CFrame)
			if math.abs(gap.X) > EPS or math.abs(gap.Z) > EPS
				or not near(gap.XVector, Vector3.xAxis)
				or not near(gap.YVector, Vector3.yAxis)
				or not near(gap.ZVector, Vector3.zAxis)
				or not near(lower.Size, upper.Size)
				or gap.Y <= lower.Size.Y then
				warn("SKIP non-matching slabs:", name, f)
				continue
			end
			local halfX = lower.Size.X / 2 - 2
			local halfZ = lower.Size.Z / 2 - 2
			if halfX <= 0 or halfZ <= 0 then
				continue
			end
			local record = {
				tower = tower, f = f, lower = lower, upper = upper, gap = gap.Y,
				lo = Vector3.new(-halfX, lower.Size.Y / 2, -halfZ),
				hi = Vector3.new(halfX, gap.Y - upper.Size.Y / 2, halfZ),
				parts = {}, present = 0, valid = true,
			}
			for i, suffix in ipairs(suffixes(f)) do
				local found = tower:FindFirstChild(name .. suffix, true)
				if found then
					record.present += 1
					if found:IsA("BasePart") and found.Archivable and found.Anchored
						and #found:GetDescendants() == 0 then
						record.parts[i] = found
					else
						record.valid = false
					end
				end
			end
			table.insert(floors, record)
		end
	end
end

local function empty(target)
	-- Inspect all parts, including CanQuery=false parts; never ignore unknown furniture.
	for _, part in ipairs(target.tower:GetDescendants()) do
		if part:IsA("BasePart") then
			local a, b = localBounds(target.lower.CFrame, part.CFrame, part.Size)
			if overlap(a, b, target.lo, target.hi) then
				return false, part.Name
			end
		end
	end
	return true
end

local function compatible(source, target)
	if source.present ~= 20 or not source.valid
		or not near(source.lower.Size, target.lower.Size)
		or math.abs(source.gap - target.gap) > EPS then
		return false
	end
	for i = 1, 20 do
		local part = source.parts[i]
		if not part then return false end
		local a, b = localBounds(source.lower.CFrame, part.CFrame, part.Size)
		if not inside(a, b, target.lo, target.hi) then return false end
	end
	return true
end

local planned, added, complete, blocked = 0, 0, 0, 0
for _, target in ipairs(floors) do
	local label = target.tower.Name .. " F" .. target.f
	if target.present == 20 and target.valid then
		complete += 1
		continue
	elseif target.present > 0 then
		blocked += 1
		warn("SKIP partially furnished:", label)
		continue
	end
	local isEmpty, occupant = empty(target)
	if not isEmpty then
		blocked += 1
		warn("SKIP occupied:", label, occupant)
		continue
	end
	local source = nil
	for _, candidate in ipairs(floors) do
		if compatible(candidate, target) then
			if not source or candidate.tower == target.tower then
				source = candidate
			end
			if candidate.tower == target.tower then break end
		end
	end
	if not source then
		blocked += 1
		warn("SKIP no exact-size template:", label)
		continue
	end
	planned += 1
	print("EMPTY FLOOR:", label, "COPY FROM:", source.tower.Name, source.f)
	if APPLY then
		local clones = {}
		local ok, err = pcall(function()
			local names = suffixes(target.f)
			for i = 1, 20 do
				local original = source.parts[i]
				local clone = original:Clone()
				table.insert(clones, clone)
				clone.Name = target.tower.Name .. names[i]
				clone.CFrame = target.lower.CFrame * source.lower.CFrame:ToObjectSpace(original.CFrame)
			end
			for _, clone in ipairs(clones) do
				clone.Parent = target.tower
			end
		end)
		if not ok then
			for _, clone in ipairs(clones) do clone:Destroy() end
			blocked += 1
			warn("COPY FAILED:", label, err)
		else
			added += #clones
		end
	end
end
print(string.format(
	"Metropolis: towers=%d completeOfficeFloors=%d candidateFloors=%d addedParts=%d skippedFloors=%d upperCores=%d apply=%s",
	upperModels, complete, planned, added, blocked, upperCores, tostring(APPLY)
))
if upperCores > 0 then
	warn("Upper WindowCore shafts not modified: no verified empty volume.")
end
if added == 0 then
	warn("NO NEW CONSTRUCTION APPLIED.")
else
	warn("Geometry added in Edit mode; visual verification and saving the place are still required.")
end
