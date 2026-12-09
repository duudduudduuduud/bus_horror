--!strict
local LabelRegistry = require("../../src/shared/Config/LabelRegistry")

local EXPECTED_TODO_KEYS = {
	"Khu_Do_Thi_The_Thao_Bac",
	"Khu_Same",
	"Khu_Do_Thi_The_Thao_Nam",
	"Thap",
	"Data_Center",
	"Khuon_Vien_Dai_Hoc",
	"Co_Quan_Tu_Phap",
	"Ngoai_Giao_Doan",
	"Benh_Vien_1",
	"Benh_Vien_2",
	"Nha_Tho_Duc_Ba",
	"Khuon_Vien_Cong_Vien_Bac",
	"Khuon_Vien_Cong_Vien_Nam",
	"Cum_Cong_Vien_Cay_Xanh_Dong",
}

describe("LabelRegistry", function()
	it("is deeply frozen to prevent runtime mutation", function()
		assertTrue(table.isfrozen(LabelRegistry))
		assertTrue(table.isfrozen(LabelRegistry.ENTRIES))
		assertTrue(table.isfrozen(LabelRegistry.BY_KEY))
		assertTrue(table.isfrozen(LabelRegistry.UNLABELLED_MAP_NOTES))
	end)

	it("covers all 14 requirement groups with 21 unique entries", function()
		assertEqual(LabelRegistry.REQUIREMENT_GROUP_COUNT, 14)
		assertEqual(LabelRegistry.ENTRY_COUNT, 21)
		assertEqual(#LabelRegistry.ENTRIES, 21)

		local seenGroups = {}
		local countByKey = 0
		for _, entry in LabelRegistry.ENTRIES do
			seenGroups[entry.requirementGroup] = true
			assertNotNil(LabelRegistry.BY_KEY[entry.key])
			assertEqual(LabelRegistry.BY_KEY[entry.key], entry)
			countByKey += 1
		end
		assertEqual(countByKey, 21)
		for g = 1, 14 do
			assertTrue(seenGroups[g] == true)
		end
	end)

	it("marks all 14 provisional or unclear districts with TODO tags and visible markers", function()
		local expectedSet: { [string]: boolean } = {}
		for _, key in EXPECTED_TODO_KEYS do
			expectedSet[key] = true
		end

		local todoCount = 0
		for _, entry in LabelRegistry.ENTRIES do
			if expectedSet[entry.key] then
				todoCount += 1
				assertTrue(entry.isTodo)
				assertTrue(entry.labelStatus == "TODO_TEMP_NAME" or entry.labelStatus == "TODO_UNCLEAR_NAME")
				assertNotNil(entry.todoTag)
				assertNotNil(entry.todoNote)
				assertNotNil(string.find(entry.provisionalName, "TODO", 1, true))
				assertNotNil(string.find(entry.roofText, "TODO", 1, true))
				assertNotNil(string.find(entry.signText, "TODO", 1, true))
			else
				assertFalse(entry.isTodo)
				assertEqual(entry.labelStatus, "CONFIRMED_PROVISIONAL")
				assertNil(entry.todoTag)
			end
		end
		assertEqual(todoCount, 14)
	end)

	it("does not invent unverified JPG text on symbol-only parks or airport signage", function()
		local greenStrip = LabelRegistry.BY_KEY["Cum_Cong_Vien_Cay_Xanh_Dong"]
		assertNotNil(greenStrip)
		assertEqual(greenStrip.jpgLabel, "✿")

		local airport = LabelRegistry.BY_KEY["San_Bay"]
		assertNotNil(airport)
		assertNil(string.find(airport.signText, "Ga Điểm Cuối", 1, true))
		assertNotNil(string.find(airport.signText, "Phía Nam", 1, true))
	end)
end)
