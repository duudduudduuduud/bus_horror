-- Offline Studio preview: dress the existing Day 03 geometry in a separate place.
local Builder = require("./build_jpg_greybox_map")

local Preview = {}
local asphalt = { 56, 62, 68 }
local concrete = { 189, 187, 173 }
local chalk = { 235, 231, 205 }
local yellow = { 237, 183, 62 }
local navy = { 27, 53, 63 }
local steel = { 69, 93, 98 }
local orange = { 211, 81, 43 }
local wood = { 156, 111, 74 }
local glass = { 145, 195, 196 }

function Preview.generateLayout()
	local layout = Builder.generateLayout()
	local parts = {}
	for _, p in layout.boxes do
		local isStand = string.match(p.name, "^San_Van_Dong_Stand_") ~= nil
		if isStand or p.name == "San_Van_Dong_RoofLabel" then
			continue
		end
		if p.tierGroup == "GuideOverlay" then
			p.transparency = 1
		elseif p.name == "Stop_02_Zone" then
			p.pos = { -289, 5.05, -431 }
			p.size = { 28, 4, 13 }
			p.transparency = 1
		elseif p.name == "Stop_02_Marker" then
			p.pos = { -308, 8.4, -420.5 }
			p.size = { 0.55, 9.8, 0.55 }
			p.colorRGB = navy
			p.material = "Metal"
		end
		table.insert(parts, p)
	end
	layout.boxes = parts

	local road = "Roads/Highway_Main/Stadium_Street"
	local stop = "Route/Stops/Stop_02"
	local arena = "Landmarks/San_Van_Dong_Landmark"
	local function box(folder, name, x, y, z, w, h, d, color, material, solid)
		local p = {
			name = name,
			folder = folder,
			shapeKind = "Box",
			pos = { x, y, z },
			size = { w, h, d },
			colorRGB = color,
			material = material,
			canCollide = solid == true,
			canTouch = false,
			canQuery = solid == true,
		}
		table.insert(parts, p)
		return p
	end

	local function stripe(name, ax, az, bx, bz, width, color, height)
		local dx, dz = bx - ax, bz - az
		local p = box(
			road,
			name,
			(ax + bx) / 2,
			height or 3.04,
			(az + bz) / 2,
			math.sqrt(dx * dx + dz * dz),
			0.06,
			width,
			color,
			"SmoothPlastic"
		)
		p.rotDeg = { 0, -math.deg(math.atan2(dz, dx)), 0 }
	end
	local function sign(folder, name, x, y, z, w, h, text, bg)
		local p = box(folder, name, x, y, z, w, h, 0.38, bg, "Metal")
		p.surfaceSign = { face = "Front", text = text, bgRGB = bg, textRGB = chalk, accentRGB = bg }
	end

	-- The apron is level with the road. Hatched tapers keep both through lanes clear.
	box(road, "Bay_Apron", -287.5, 2.65, -431, 123, 0.7, 14, asphalt, "Asphalt", true)
	box(road, "Boarding_Platform", -289.5, 3.0, -418, 119, 1.0, 12, concrete, "Concrete", true)
	box(road, "Bridge_Footway", -346.5, 3.0, -400.5, 9, 1.0, 23, concrete, "Concrete", true)
	box(road, "Bridge_Landing", -350, 3.0, -418, 2, 1, 12, concrete, "Concrete", true)
	box(road, "Far_Sidewalk", -281, 3.0, -476.5, 162, 1.0, 9, concrete, "Concrete", true)
	box(road, "Approach_Sidewalk", -428.5, 3.0, -476.5, 103, 1.0, 9, concrete, "Concrete", true)
	box(road, "Gate_Forecourt", -361, 3.0, -356.5, 126, 1.0, 9, concrete, "Concrete", true)
	for x = -338, -238, 20 do
		for _, z in { -431, -416 } do
			box(road, "Pier_" .. x .. "_" .. z, x, 0, z, 2.4, 5, 2.4, steel, "Concrete", true)
		end
	end
	box(road, "Quay_Beam", -289.5, 2.0, -413, 119, 1.2, 1.4, steel, "Concrete", true)
	for _, x in { -345, -337, -329, -321, -313, -305, -297, -289, -281, -273, -265, -257, -249, -241, -233 } do
		if x > -342 then
			box(road, "Quay_Post_" .. x, x, 5.2, -412.5, 0.35, 3.4, 0.35, steel, "Metal", true)
		end
	end
	for _, y in { 4.8, 6.85 } do
		box(road, "Quay_Rail_" .. y, -286, y, -412.5, 110, 0.22, 0.25, steel, "Metal", true)
		box(road, "Bridge_Rail_" .. y, -342.15, y, -400.5, 0.25, 0.22, 23, steel, "Metal", true)
	end
	for _, z in { -410, -401, -391 } do
		box(road, "Bridge_Post_" .. z, -342.15, 5.2, z, 0.35, 3.4, 0.35, steel, "Metal", true)
	end
	for _, x in { -470, -453, -436, -419, -402, -385, -342, -325, -308, -291, -274, -257, -240, -223 } do
		stripe("Centre_Dash_" .. x, x, -455, x + 9, -455, 0.42, yellow)
	end
	stripe("Lane_Edge_W", -480, -470.8, -382, -470.8, 0.3, chalk)
	stripe("Lane_Edge_E", -349, -470.8, -211, -470.8, 0.3, chalk)
	stripe("Bay_Entry", -349, -438, -319, -425, 0.65, chalk)
	stripe("Bay_Departure", -257, -425, -226, -438, 0.65, chalk)
	for i = 0, 4 do
		local x = -345 + i * 5
		stripe("Entry_Hatch_" .. i, x, -424.7, x + 2, -436 + i * 2.1, 0.5, chalk)
		local xx = -231 - i * 5
		stripe("Exit_Hatch_" .. i, xx, -424.7, xx - 2, -435.5 + i * 2.1, 0.5, chalk)
	end
	for x = -317, -262, 11 do
		stripe("Bay_Dash_" .. x, x, -438, x + 5, -438, 0.5, chalk)
	end
	for z = -387, -363, 4 do
		box(road, "Ring_Crossing_" .. z, -346.5, 3.05, z, 8, 0.07, 1.8, chalk, "SmoothPlastic")
	end
	for x = -347, -234, 6 do
		box(road, "Platform_Edge_" .. x, x, 3.54, -423.2, 5.85, 0.07, 0.85, yellow, "Concrete")
	end

	-- A cantilevered shelter leaves the curb and the walk to the bridge open.
	box(stop, "Shelter_Roof", -288, 13.3, -417.8, 31, 0.75, 9.4, navy, "Metal", true)
	box(stop, "Shelter_Fascia", -288, 13.0, -422.55, 31, 0.85, 0.18, orange, "Metal")
	for i, x in { -301, -288, -275 } do
		box(stop, "Shelter_Frame_" .. i, x, 8.25, -414.7, 0.55, 9.5, 0.55, steel, "Metal", true)
		box(stop, "Shelter_Bracket_" .. i, x, 12.7, -418.1, 0.55, 0.55, 7.2, steel, "Metal")
	end
	for i, x in { -294.5, -281.5 } do
		local pane = box(stop, "Shelter_Glass_" .. i, x, 8.0, -414.7, 12.35, 6.8, 0.2, glass, "Glass", true)
		pane.transparency = 0.48
		box(stop, "Bench_" .. i, x, 5.1, -416.4, 9, 0.38, 1.7, wood, "Wood", true)
		box(stop, "Bench_Foot_" .. i, x, 4.25, -416.4, 4.8, 1.45, 0.65, navy, "Metal", true)
	end
	sign(stop, "Stop_Flag", -308, 12, -420.5, 4.4, 4.8, "02", orange)
	sign(stop, "Station_Name", -288, 12.05, -421.8, 18, 1.65, "SÂN VẬN ĐỘNG", navy)

	-- The entry passes through the north stand. Service wings frame the open portal.
	local gateX = -346.5
	for i, wing in { { -428, -354 }, { -339, -302 } } do
		local x = (wing[1] + wing[2]) / 2
		local w = wing[2] - wing[1]
		box(arena, "Concourse_" .. i, x, 8.5, -349.3, w, 11, 5.4, navy, "Concrete", true)
		box(arena, "Facade_Sill_" .. i, x, 5.0, -352.2, w, 3.0, 0.5, concrete, "Concrete", true)
		for fx = wing[1] + 2, wing[2] - 2, 4 do
			box(arena, "Facade_Fin_" .. fx, fx, 9.6, -352.55, 0.85, 10.6, 0.95, orange, "Metal", true)
		end
		box(arena, "Gallery_Band_" .. i, x, 14.4, -350.4, w, 1.2, 4.4, concrete, "Concrete", true)
	end
	box(arena, "Gate_Lintel", gateX, 15.1, -350.5, 18, 3, 5.5, navy, "Metal", true)
	sign(arena, "Gate_Letters", gateX, 15.25, -353.55, 16, 2, "CỔNG A", navy)
	for i, x in { -425, -401, -377, -354, -339, -320, -305 } do
		box(arena, "Roof_Pier_" .. i, x, 13.7, -350, 0.95, 21.4, 1.2, concrete, "Concrete", true)
		box(arena, "Roof_Rib_" .. i, x, 23.9, -345, 0.8, 1.2, 22, steel, "Metal", true)
	end
	box(arena, "Grandstand_Canopy", -365, 24.8, -345.4, 130, 1.1, 22, navy, "Metal", true)
	box(arena, "Canopy_Lip", -365, 24.2, -356.4, 130, 1.5, 0.45, orange, "Metal")
	sign(arena, "Stadium_Letters", -388, 21.6, -355.9, 58, 3.3, "SÂN VẬN ĐỘNG", navy)
	for row = 0, 3 do
		local seatHeight = 1.4 + row * 1.6
		for i, wing in { { -428, -354 }, { -339, -302 } } do
			local x = (wing[1] + wing[2]) / 2
			local w = wing[2] - wing[1]
			local z = -340.5 - row * 1.9
			box(
				arena,
				"North_Terrace_" .. i .. "_" .. row,
				x,
				3 + seatHeight / 2,
				z,
				w,
				seatHeight,
				1.9,
				concrete,
				"Concrete",
				true
			)
			box(arena, "North_Seats_" .. i .. "_" .. row, x, 3.15 + seatHeight, z, w - 1.2, 0.3, 1.1, orange, "Metal")
		end
		local southZ = -309.5 + row * 2.6
		box(
			arena,
			"South_Terrace_" .. row,
			-365,
			3 + seatHeight / 2,
			southZ,
			126,
			seatHeight,
			2.6,
			concrete,
			"Concrete",
			true
		)
		box(arena, "South_Seats_" .. row, -365, 3.16 + seatHeight, southZ, 124, 0.32, 1.4, navy, "Metal")
		for i, x in { -411.8 - row * 2.8, -318.2 + row * 2.8 } do
			box(
				arena,
				"End_Terrace_" .. i .. "_" .. row,
				x,
				3 + seatHeight / 2,
				-325,
				2.8,
				seatHeight,
				28,
				concrete,
				"Concrete",
				true
			)
			box(arena, "End_Seats_" .. i .. "_" .. row, x, 3.15 + seatHeight, -325, 1.4, 0.3, 26, orange, "Metal")
		end
	end
	for i, x in { -426, -304 } do
		box(arena, "Floodlight_Mast_" .. i, x, 24, -300, 1.2, 42, 1.2, steel, "Metal", true)
		box(arena, "Floodlight_Bank_" .. i, x, 44, -300, 8, 3, 0.8, navy, "Metal")
		for k = -1, 1 do
			box(arena, "Lamp_" .. i .. "_" .. k, x + k * 2.45, 44, -300.5, 1.9, 1.65, 0.2, chalk, "Neon")
		end
	end
	for _, x in { -407, -365, -323 } do
		box(arena, "Pitch_Line_" .. x, x, 3.09, -325, 0.28, 0.06, 24, chalk, "SmoothPlastic")
	end
	for _, z in { -337, -313 } do
		box(arena, "Touchline_" .. z, -365, 3.09, z, 84, 0.06, 0.28, chalk, "SmoothPlastic")
	end
	for i, x in { -453, -381, -313, -245 } do
		box(road, "Streetlight_" .. i, x, 11.5, -477.3, 0.45, 16, 0.45, steel, "Metal", true)
		box(road, "Streetlight_Arm_" .. i, x, 19.5, -475.1, 0.45, 0.45, 4.8, steel, "Metal")
		box(road, "Streetlight_Head_" .. i, x, 19.35, -472.7, 1.6, 0.45, 2.4, navy, "Metal")
		box(road, "Streetlight_Lens_" .. i, x, 19.09, -472.6, 1.3, 0.08, 2.0, chalk, "Neon")
	end
	return layout
end

return Preview
