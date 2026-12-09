-- Run from the project root with lune run scripts/build_city_streets.
-- Bake only the new street furniture. Rojo merges it into the existing authored place.
local rb = require("@lune/roblox")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local layout = require("./build_jpg_greybox_map").generateLayout()
local V, CF, Color, Enum = rb.Vector3, rb.CFrame, rb.Color3, rb.Enum
local root = rb.Instance.new("Model")
root.Name = "CityStreets"
local function group(parent, name)
	local f = rb.Instance.new("Model")
	f.Name, f.Parent = name, parent
	return f
end
local streets, stops, bridges = group(root, "Streets"), group(root, "Platforms"), group(root, "Bridges")
local ivory, gold, basalt = { 231, 224, 199 }, { 228, 179, 77 }, { 64, 69, 72 }
local stone, steel, wood = { 186, 184, 170 }, { 42, 74, 78 }, { 158, 100, 58 }
local function part(parent, name, cf, w, h, d, rgb, material, solid)
	local p = rb.Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = name, true, solid == true, solid == true, false
	p.Size, p.CFrame = V.new(w, h, d), cf
	p.Material, p.Color = Enum.Material[material], Color.fromRGB(table.unpack(rgb))
	p.CastShadow = h > 0.12
	p.Parent = parent
	return p
end
local function beam(parent, name, a, b, w, h, color)
	local delta = b - a
	if delta.Magnitude < 0.05 then
		return
	end
	local up = if math.abs(delta.Unit.Y) > 0.98 then V.zAxis else V.yAxis
	return part(parent, name, CF.lookAt((a + b) / 2, b, up), w, h, delta.Magnitude, color, "Metal", false)
end
-- Local +Z follows the direction of each road, +X is its left curb.
local function frame(x, z, dx, dz)
	return CF.fromMatrix(V.new(x, 0, z), V.new(dz, 0, -dx), V.yAxis, V.new(dx, 0, dz))
end
local function localBox(g, name, f, x, y, z, w, h, d, color, mat, solid)
	return part(g, name, f * CF.new(x, y, z), w, h, d, color, mat, solid)
end
local function footprint(f, w, d)
	local corners = {}
	for _, v in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local p = f * V.new(v[1] * w / 2, 0, v[2] * d / 2)
		table.insert(corners, { p.X, p.Z })
	end
	return corners
end
local function bounds(poly)
	local a, b, c, d = math.huge, -math.huge, math.huge, -math.huge
	for _, p in poly do
		a, b, c, d = math.min(a, p[1]), math.max(b, p[1]), math.min(c, p[2]), math.max(d, p[2])
	end
	return { a, b, c, d }
end
local function separated(a, b)
	for i, p in a do
		local q = a[i % #a + 1]
		local nx, nz = q[2] - p[2], p[1] - q[1]
		local amin, amax, bmin, bmax = math.huge, -math.huge, math.huge, -math.huge
		for _, k in a do
			local v = nx * k[1] + nz * k[2]
			amin, amax = math.min(amin, v), math.max(amax, v)
		end
		for _, k in b do
			local v = nx * k[1] + nz * k[2]
			bmin, bmax = math.min(bmin, v), math.max(bmax, v)
		end
		if amax <= bmin + 0.001 or bmax <= amin + 0.001 then
			return true
		end
	end
	return false
end
local blockers, water, byName = {}, {}, {}
local function reserve(poly, name)
	table.insert(blockers, { poly = poly, limits = bounds(poly), name = name })
end
for _, b in layout.boxes do
	byName[b.name] = b
	if b.name:match("^Ocean_Water_") then
		table.insert(water, bounds(b.polyXZ))
	end
	if
		b.polyXZ
		and (b.tierGroup == "RoadSurface" or b.canCollide and b.yRange and b.yRange[2] > 3.01 and b.yRange[1] < 15)
		and not b.name:match("^Stop_0[134]_Marker$")
	then
		reserve(b.polyXZ, b.name)
	end
end
local function free(f, w, d)
	local poly = footprint(f, w, d)
	local a = bounds(poly)
	for _, v in blockers do
		local b = v.limits
		if
			a[1] < b[2]
			and a[2] > b[1]
			and a[3] < b[4]
			and a[4] > b[3]
			and not separated(poly, v.poly)
			and not separated(v.poly, poly)
		then
			return false
		end
	end
	return true
end
local function overWater(p)
	for _, b in water do
		if p.X > b[1] and p.X < b[2] and p.Z > b[3] and p.Z < b[4] then
			return true
		end
	end
	return false
end
local surfaces = {}
for _, b in layout.boxes do
	local attr = b.attributes
	if attr and attr.FromNode then
		local a, c = layout.nodes[attr.FromNode], layout.nodes[attr.ToNode]
		local dx, dz = c[1] - a[1], c[2] - a[2]
		local len = math.sqrt(dx * dx + dz * dz)
		table.insert(surfaces, {
			b = b,
			f = frame(b.pos[1], b.pos[3], dx / len, dz / len),
			len = b.size[3],
			width = b.size[1],
			attr = attr,
		})
	end
end
local changes = {}
local function patchStop(id, name, cf, w, h, d)
	local current = byName[id .. "_" .. name]
	assert(current and current.attributes.StopIndex == tonumber(id:sub(-2)))
	changes[id] = changes[id] or {}

	changes[id][current.name] = {
		["$className"] = "Part",
		["$ignoreUnknownInstances"] = true,
		["$attributes"] = current.attributes,
		["$properties"] = {
			CFrame = { cf:GetComponents() },
			Size = { w, h, d },
			Anchored = true,
			CanCollide = current.canCollide,
			CanTouch = true,
			CanQuery = true,
			Tags = current.tags,
			Transparency = if name == "Zone" then 1 else 0,
			Color = { 0.19, 0.34, 0.36 },
			Material = "Metal",
		},
	}
end
local function shelter(id, f, depth)
	local g = group(stops, id)
	local function box(name, x, y, z, w, h, d, col, mat, solid)
		return localBox(g, name, f, x, y, z, w, h, d, col, mat, solid)
	end
	local back = depth / 2 - 0.65
	for i, z in { -9, 9 } do
		box("RoofPost" .. i, back, 8.1, z, 0.55, 9.3, 0.6, steel, "Metal", true)
	end
	box("Canopy", back - 2.5, 13.0, 0, 6.8, 0.6, 23, steel, "Metal", true)
	box("Fascia", back - 5.95, 12.9, 0, 0.24, 0.72, 23, gold, "Metal", false)
	local pane = box("WindScreen", back, 8, 0, 0.22, 6.4, 17.5, { 135, 182, 182 }, "Glass", true)
	pane.Transparency = 0.5
	box("Bench", back - 1.1, 5.2, 0, 1.4, 0.4, 13, wood, "Wood", true)
	for _, z in { -4.5, 4.5 } do
		box("BenchFoot", back - 1.1, 4.32, z, 1, 1.4, 0.6, steel, "Metal", true)
	end
end
-- Search in travel order on the existing right-hand side. The entire apron and
-- boarding platform have to fit; an old ramp, building or intersection vetoes a site.
for _, spec in { { 1, -560, -180, 0, -1 }, { 4, 845, 30, 0, 1 } } do
	local idx, x, z, dx, dz = table.unpack(spec)
	local id = string.format("Stop_%02d", idx)
	local best, score = nil, math.huge
	for _, s in surfaces do
		local forward = s.f.ZVector
		local dot = forward.X * dx + forward.Z * dz
		if math.abs(dot) < 0.65 or s.attr.IsBridge then
			continue
		end
		if dot < 0 then
			forward = -forward
		end
		for t = -s.len / 2 + 30, s.len / 2 - 30, 3 do
			local mid = s.f * V.new(0, 0, t)
			local dist = (mid - V.new(x, 0, z)).Magnitude
			if dist >= score or dist > 260 then
				continue
			end
			local f = frame(mid.X, mid.Z, forward.X, forward.Z)
			local side = f * CF.new(-(s.width / 2 + 11.15), 0, 0)
			if free(side, 22.2, 59.8) and not overWater(side.Position) then
				best, score = { f = f, width = s.width }, dist
			end
		end
	end
	assert(best, "No clear bay site for " .. id)
	local f = best.f * CF.new(-best.width / 2, 0, 0)
	local g = group(stops, id .. "_Bay")
	localBox(g, "Apron", f, -6, 2.75, 0, 12, 0.5, 60, basalt, "Asphalt", true)
	localBox(g, "Platform", f, -17, 3.00, 0, 10, 0.90, 60, stone, "Concrete", true)
	localBox(g, "TactileEdge", f, -12.65, 3.48, 0, 0.75, 0.06, 57, gold, "Concrete", false)
	for _, endSign in { -1, 1 } do
		local a = f * V.new(-0.4, 3.06, 29 * endSign)
		local b = f * V.new(-11.2, 3.06, 15 * endSign)
		beam(g, "EntryLine", a, b, 0.34, 0.08, ivory)
	end
	local zone = f * CF.new(-6, 5.05, 0)
	patchStop(id, "Zone", zone, 12, 4, 28)
	patchStop(id, "Marker", f * CF.new(-20, 8, 17), 1.3, 9, 1.3)
	shelter(id, f * CF.new(-17, 0, 0) * CF.Angles(0, math.pi, 0), 10)
	reserve(footprint(f * CF.new(-11, 0, 0), 22, 60), id)
	print(id, "bay", zone.Position, "offset from original frontage", math.round(score))
end
-- Metropolitan already has an apron and a 6.25-stud platform. Set the bench
-- at its back, with the existing pole left clear and a free boarding aisle.
shelter("Stop_05", frame(331, 355.325, 1, 0), 6.25)

-- The museum wall is only ten studs from the south curb. Borrow eight studs
-- on the clear north side and deflect both traffic lanes around the bus bay.
local museum = group(stops, "Stop_03_Bay")
local museumFrame = frame(315, -455, 1, 0)
assert(free(museumFrame * CF.new(21.05, 0, 0), 7.9, 125), "Museum bypass blocked")
assert(free(museumFrame * CF.new(-21.7, 0, 0), 9.0, 54), "Museum platform blocked")
localBox(museum, "NorthWidening", museumFrame, 21, 2.75, 0, 8, 0.5, 126, basalt, "Asphalt", true)
localBox(museum, "BoardingPlatform", museumFrame, -21.7, 3, 0, 9.25, 0.9, 54, stone, "Concrete", true)
localBox(museum, "TactileEdge", museumFrame, -17.8, 3.49, 0, 0.75, 0.08, 52, gold, "Concrete", false)
localBox(museum, "BayLine", museumFrame, -5.0, 3.065, 0, 0.4, 0.08, 54, ivory, "SmoothPlastic", false)
for _, sign in { -1, 1 } do
	beam(
		museum,
		"BayTaper",
		museumFrame * V.new(-5, 3.065, 27 * sign),
		museumFrame * V.new(-16.6, 3.065, 60 * sign),
		0.4,
		0.08,
		ivory
	)
end
for _, s in { { -64, -27, 0, 7 }, { -27, 27, 7, 7 }, { 27, 64, 7, 0 } } do
	beam(
		museum,
		"CentreDeflection",
		museumFrame * V.new(s[3], 3.065, s[1]),
		museumFrame * V.new(s[4], 3.065, s[2]),
		0.42,
		0.08,
		gold
	)
end
patchStop("Stop_03", "Zone", museumFrame * CF.new(-11, 5.05, 0), 11.5, 4, 28)
patchStop("Stop_03", "Marker", museumFrame * CF.new(-24, 8, -20), 1.3, 9, 1.3)
shelter("Stop_03", museumFrame * CF.new(-21.7, 0, 0) * CF.Angles(0, math.pi, 0), 9.25)
reserve(footprint(museumFrame * CF.new(21, 0, 0), 8.1, 126), "MuseumBypass")
reserve(footprint(museumFrame * CF.new(-21.7, 0, 0), 9.25, 54), "MuseumPlatform")

local bridgeDesigns = {
	Church_W_South = { "TrongDong", "Trống đồng", { 184, 118, 62 } },
	Airport_Jct = { "ChimLac", "Chim Lạc", { 192, 151, 74 } },
	Stm_Ring_N_Mid = { "ThuyDinh", "Thủy đình rối nước", { 149, 56, 45 } },
	Stm_Ring_W_Mid = { "Tre", "Lũy tre", { 89, 137, 95 } },
	Stm_Ring_E_Mid = { "HoaSen", "Cánh sen", { 184, 108, 123 } },
	Stm_Ring_S_Mid = { "DenLong", "Đèn lồng", { 194, 68, 44 } },
	Stm_S_Jct = { "NonLa", "Nón lá", { 197, 169, 113 } },
	Center_W_North = { "ThoCam", "Dệt thổ cẩm", { 130, 77, 106 } },
	Pond_SW = { "SongNuoc", "Sóng nước", { 72, 143, 151 } },
}
local built = {}
local function designBridge(s, mid, length)
	local recipe = assert(bridgeDesigns[s.attr.FromNode], "Missing design for " .. s.attr.FromNode)
	local style, title, color = table.unpack(recipe)
	assert(not built[style], "Duplicate bridge style")
	built[style] = true
	local g = group(bridges, style)
	g:SetAttribute("DesignName", title)
	g:SetAttribute("RoadSegment", s.b.name)
	local f = s.f * CF.new(0, 0, mid)
	-- All structural silhouettes stay outside the pavement. The river determines
	-- the architectural span; dry approach roads keep their ordinary sidewalks.
	for _, sign in { -1, 1 } do
		local walkWidth = if style == "ThuyDinh" and (s.f.XVector.X * sign) > 0 then 9.5 else 3.8
		local lateral = sign * (s.width / 2 + walkWidth - 0.1)
		local function pt(t, y, flare)
			return f * V.new(lateral + sign * (flare or 0), y, t)
		end
		local function rib(name, a, b, w, col)
			beam(g, name, a, b, w, w, col or color)
		end
		local half = length / 2
		if walkWidth < 9 then
			localBox(
				g,
				"WalkDeck",
				f,
				sign * (s.width / 2 + walkWidth / 2),
				2.9,
				0,
				walkWidth,
				0.8,
				length,
				stone,
				"Concrete",
				true
			)
		else
			localBox(
				g,
				"Cantilever",
				f,
				sign * (s.width / 2 + walkWidth / 2),
				2.58,
				0,
				walkWidth,
				0.5,
				length,
				stone,
				"Concrete",
				true
			)
		end
		localBox(g, "Parapet", f, lateral, 4.0, 0, 0.65, 1.9, length, steel, "Metal", true)
		rib("Handrail", pt(-half, 6.8), pt(half, 6.8), 0.35)
		local cells = math.max(2, math.ceil(length / 15))
		for j = 0, cells do
			local t = -half + length * j / cells
			rib("Baluster", pt(t, 4.8), pt(t, 6.8), 0.32, steel)
		end
		if style == "ChimLac" then
			rib("FlightSpine", pt(-half * 0.35, 4), pt(0, 29, 2), 1.2)
			rib("SweptWing", pt(0, 29, 2), pt(half * 0.92, 11, 4), 1.0)
			rib("Beak", pt(0, 29, 2), pt(-half * 0.31, 24, 3), 0.8)
			for k = 1, 6 do
				rib(
					"FlightFeather",
					pt(half * k * 0.11, 29 - k * 1.8, 2 + k * 0.18),
					pt(half * k * 0.13, 5),
					0.32,
					ivory
				)
			end
		elseif style == "ThuyDinh" then
			for _, t in { -half * 0.55, half * 0.55 } do
				rib("LacquerColumn", pt(t, 4), pt(t, 15), 1)
			end
			rib("PavilionEave", pt(-half * 0.85, 15), pt(half * 0.85, 15), 1.1, steel)
			for _, endSign in { -1, 1 } do
				rib("RoofPitch", pt(0, 20), pt(endSign * half * 0.6, 15), 1.2)
				rib("UpturnedEave", pt(endSign * half * 0.6, 15), pt(endSign * half * 0.93, 17), 0.85)
			end
		elseif style == "TrongDong" then
			for _, t in { -half * 0.56, half * 0.56 } do
				rib("Plinth", pt(t, 4), pt(t, 10), 1.35, steel)
				for k = 0, 11 do
					local a, b = k * math.pi / 6, (k + 1) * math.pi / 6
					local v = pt(t + 5 * math.cos(a), 14 + 5 * math.sin(a))
					rib("BronzeRim", v, pt(t + 5 * math.cos(b), 14 + 5 * math.sin(b)), 0.65)
					rib("SolarRay", pt(t, 14), v, if k % 2 == 0 then 0.52 else 0.25)
				end
			end
		else
			local modules = math.max(2, math.floor(length / 13))
			for j = 1, modules do
				local span = length / modules
				local t = -half + span * (j - 0.5)
				local h = span * 0.46
				if style == "Tre" then
					for k = -1, 1 do
						rib("BambooStem", pt(t + k * 0.65, 4), pt(t + k * 2.7, 13 + (j % 3) * 2, 1), 0.48)
						rib("Leaf", pt(t + k * 1.8, 10), pt(t + k * 1.8 + 2, 12.3, 1), 0.28, ivory)
					end
				elseif style == "HoaSen" then
					for k = -1, 1 do
						local tip = pt(t + k * h * 0.8, 14 - math.abs(k) * 2, 1)
						rib("Petal", pt(t, 5), pt(t + k * h * 0.4 - 1.4, 9), 0.45)
						rib("Petal", pt(t + k * h * 0.4 - 1.4, 9), tip, 0.45)
						rib("PetalReturn", tip, pt(t + 1.3, 6), 0.4)
					end
				elseif style == "DenLong" then
					rib("LanternMast", pt(t, 4), pt(t, 17), 0.45, steel)
					localBox(g, "LanternSilk", f, lateral, 12.8, t, 1.8, 3.4, 2.7, color, "SmoothPlastic", false)
					for _, y in { 10.8, 14.8 } do
						localBox(g, "LanternCap", f, lateral, y, t, 2.2, 0.45, 3.2, gold, "Metal", false)
					end
					rib("Tassel", pt(t, 10.5), pt(t, 8.8), 0.22, gold)
				elseif style == "NonLa" then
					rib("HatPost", pt(t, 4), pt(t, 15), 0.6, steel)
					for _, k in { -1, 1 } do
						rib("ConicalRib", pt(t, 15), pt(t + k * h, 10, 1.6), 0.65)
						rib("HatBrim", pt(t + k * h, 10, 1.6), pt(t, 9.4, 2.4), 0.42, wood)
					end
				elseif style == "ThoCam" then
					for _, k in { -1, 1 } do
						rib("Warp", pt(t - h, 9), pt(t, 9 + k * 3.5), 0.7)
						rib("Weft", pt(t, 9 + k * 3.5), pt(t + h, 9), 0.7, gold)
					end
				else
					for k = 0, 5 do
						local a, b = k / 6, (k + 1) / 6
						rib(
							"WaveRib",
							pt(t + (a - 0.5) * span, 7 + 5 * math.sin(a * math.pi)),
							pt(t + (b - 0.5) * span, 7 + 5 * math.sin(b * math.pi)),
							0.72
						)
					end
				end
			end
		end
	end
end
local count = { two = 0, four = 0, service = 0, curve = 0 }
local function sidewalks(g, f, width, len, skip)
	-- Coalesce adjacent clear samples; narrow the walk where full width would
	-- touch a landmark, then leave existing driveways/curb ramps open.
	for _, side in { -1, 1 } do
		local cells = math.max(1, math.ceil(len / 8))
		local run, start = 0, -len / 2
		for j = 1, cells + 1 do
			local edge = -len / 2 + (j - 1) * len / cells
			local t = edge + len / cells / 2
			local w = 0
			if j <= cells and not (skip and skip(t, side)) then
				for _, candidate in { 5, 3 } do
					local site = f * CF.new(side * (width / 2 + candidate / 2 + 0.03), 0, t)
					if free(site, candidate, len / cells - 0.04) and not overWater(site.Position) then
						w = candidate
						break
					end
				end
			end
			if w ~= run then
				if run > 0 then
					localBox(
						g,
						"Footway",
						f,
						side * (width / 2 + run / 2 + 0.03),
						2.94,
						(start + edge) / 2,
						run,
						0.78,
						edge - start,
						stone,
						"Concrete",
						true
					)
				end
				run, start = w, edge
			end
		end
	end
end
for _, s in surfaces do
	local b, f = s.b, s.f
	local id = b.name:gsub("_Surface$", "")
	local g = group(streets, id)
	local lanes = if s.width >= 52 then 4 else 2
	g:SetAttribute("LaneCount", lanes)
	count[if lanes == 4 then "four" else "two"] += 1
	local existingPaint = lanes == 4 or id == "Highway_Segment_001" or id == "Highway_Segment_002"
	if not existingPaint then
		local n = math.max(1, math.floor(s.len / 16))
		for j = 1, n do
			local t = -s.len / 2 + (j - 0.5) * s.len / n
			local pos = f * V.new(0, 0, t)
			if not (math.abs(pos.Z + 455) < 1 and math.abs(pos.X - 315) < 69) then
				localBox(
					g,
					"Centre",
					f,
					0,
					3.10,
					t,
					0.38,
					0.07,
					math.min(8, s.len / n * 0.6),
					gold,
					"SmoothPlastic",
					false
				)
			end
		end
	end
	local wetA, wetB = nil, nil
	for t = -s.len / 2 + 0.5, s.len / 2, 1 do
		if overWater(f * V.new(0, 0, t)) then
			wetA = wetA or t
			wetB = t
		end
	end
	if wetA then
		designBridge(s, (wetA + wetB) / 2, wetB - wetA + 1)
	end
	sidewalks(g, f, s.width, s.len, function(t, side)
		if wetA and t >= wetA - 3 and t <= wetB + 3 then
			return true
		end
		if id == "Highway_Segment_045" then
			local pos = f * V.new(0, 0, t)
			-- Keep Stop_06 bay apron/tapers (X=-685..-593) on North side and crosswalk (X=-685..-675) clear on South side.
			if side == -1 and pos.X >= -685 and pos.X <= -593 then
				return true
			end
			if side == 1 and pos.X >= -685 and pos.X <= -675 then
				return true
			end
		end
		return false
	end)
end
for _, arc in layout.arcModules do
	local g = group(streets, arc.note)
	count.curve += 1
	g:SetAttribute("LaneCount", 2)
	local function point(theta, r)
		return V.new(arc.cx + r * math.cos(theta), 0, arc.cz + r * math.sin(theta))
	end
	for j = 1, arc.slices do
		local a = math.rad(arc.startDeg + (arc.endDeg - arc.startDeg) * (j - 1) / arc.slices)
		local b = math.rad(arc.startDeg + (arc.endDeg - arc.startDeg) * j / arc.slices)
		local p, q = point(a, arc.radius), point(b, arc.radius)
		local d = (q - p).Unit
		local c = (p + q) / 2
		local f = frame(c.X, c.Z, d.X, d.Z)
		localBox(g, "Centre", f, 0, 3.1, 0, 0.38, 0.07, (q - p).Magnitude * 0.64, gold, "SmoothPlastic", false)
		-- Follow radial boundaries so both walks track the turn instead of cutting its corners.
		for _, sign in { -1, 1 } do
			local rad = arc.radius + sign * (arc.width / 2 + 2.2)
			local u, v = point(a, rad), point(b, rad)
			local cf = frame((u.X + v.X) / 2, (u.Z + v.Z) / 2, d.X, d.Z)
			if free(cf, 4, (v - u).Magnitude - 0.1) then
				localBox(g, "CurvedFootway", cf, 0, 2.94, 0, 4, 0.78, (v - u).Magnitude, stone, "Concrete", true)
			end
		end
	end
end
for _, b in layout.boxes do
	if not (b.tags and table.find(b.tags, "BH_InternalRoad") or b.name == "Cang_Yard_VehicleLane_EW") then
		continue
	end
	local g = group(streets, b.name)
	local alongX = b.size[1] > b.size[3]
	local w, len = math.min(b.size[1], b.size[3]), math.max(b.size[1], b.size[3])
	local f = frame(b.pos[1], b.pos[3], if alongX then 1 else 0, if alongX then 0 else 1)
	local lanes = if w >= 22 then 2 else 1
	g:SetAttribute("LaneCount", lanes)
	local top = b.pos[2] + b.size[2] / 2
	-- A single service lane gets edge paint, never a centre line implying two lanes.
	for _, side in { -1, 1 } do
		localBox(
			g,
			"Edge",
			f,
			side * (w / 2 - 0.4),
			top + 0.05,
			0,
			0.22,
			0.055,
			len - 0.4,
			ivory,
			"SmoothPlastic",
			false
		)
	end
	if lanes == 2 then
		localBox(g, "Centre", f, 0, top + 0.05, 0, 0.32, 0.055, len - 0.4, gold, "SmoothPlastic", false)
	end
	sidewalks(g, f, w, len)
	count.service += 1
end
for _, recipe in bridgeDesigns do
	assert(built[recipe[1]], "Unbuilt design: " .. recipe[1])
end
local function mergeNode(className)
	return { ["$className"] = className, ["$ignoreUnknownInstances"] = true }
end
local map = mergeNode("Model")
map.CityStreets = { ["$path"] = "CityStreets.rbxm" }
map.Route = mergeNode("Model")
map.Route.Stops = mergeNode("Model")
for id, props in changes do
	local stop = mergeNode("Model")
	for name, node in props do
		stop[name] = node
	end
	map.Route.Stops[id] = stop
end
local world = mergeNode("Workspace")
world.Map = map
local tree = mergeNode("DataModel")
tree.Workspace = world
local project =
	{ name = "Bus Horror - City Streets", servePort = 34885, servePlaceIds = { 105750473077842 }, tree = tree }
if not fs.isDir("maps") then
	fs.writeDir("maps")
end
fs.writeFile("maps/CityStreets.rbxm", rb.serializeModel({ root }))
fs.writeFile("maps/city.project.json", serde.encode("json", project, true) .. "\n")
local readback = rb.deserializeModel(fs.readFile("maps/CityStreets.rbxm"))[1]
assert(#readback.Bridges:GetChildren() == 9 and #readback.Streets:GetChildren() == #streets:GetChildren())
print(
	"City streets:",
	count.two,
	"two-lane straights,",
	count.four,
	"boulevard straights,",
	count.curve,
	"curves,",
	count.service,
	"local streets,",
	#readback.Bridges:GetChildren(),
	"distinct bridges,",
	#readback:GetDescendants(),
	"instances"
)

-- Optional local preview: supply an existing .rbxl map and a distinct output path.
local args = require("@lune/process").args
if #args > 0 then
	assert(#args == 2 and args[1] ~= args[2] and not fs.isFile(args[2]), "Supply a source place and a new output path")
	local place = rb.deserializePlace(fs.readFile(args[1]))
	local ws = place:GetService("Workspace")
	local authored = ws.Map
	assert(not authored:FindFirstChild("CityStreets"), "Input already has the city upgrade")
	assert(authored:FindFirstChild("Stop_05_Platform", true), "Expected the current metropolitan boulevard")
	assert(authored:FindFirstChild("Boarding_Platform", true), "Expected the current stadium street")
	for id, props in changes do
		for name, node in props do
			local original = authored.Route.Stops[id][name]
			assert(original:GetAttribute("StopIndex") == node["$attributes"].StopIndex)
			local properties = node["$properties"]
			original.CFrame = CF.new(table.unpack(properties.CFrame))
			original.Size = V.new(table.unpack(properties.Size))
			original.Transparency = properties.Transparency
			original.Color = Color.new(table.unpack(properties.Color))
			original.Material = Enum.Material.Metal
		end
	end
	readback.Parent = authored
	ws.CurrentCamera.CameraType = Enum.CameraType.Custom
	ws.CurrentCamera.CFrame = CF.lookAt(V.new(116, 44, 447), V.new(190, 10, 507))
	ws.CurrentCamera.Focus = CF.new(190, 10, 507)
	fs.writeFile(args[2], rb.serializePlace(place))
	local check = rb.deserializePlace(fs.readFile(args[2])):GetService("Workspace").Map
	assert(#check.CityStreets.Bridges:GetChildren() == 9 and #check.Route.Stops:GetChildren() >= 5)
	for _, stop in check.Route.Stops:GetChildren() do
		assert(stop[stop.Name .. "_Zone"]:HasTag("BH_BoardingZone"))
	end
	print("Verified local place", args[2])
end
