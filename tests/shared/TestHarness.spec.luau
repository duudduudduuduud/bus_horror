--!strict
-- Non-gameplay skeleton smoke test verifying AGENTS.md test runner globals.

describe("TestRunnerSkeleton", function()
	it("provides assertion globals for Lune tests", function()
		assertEqual(1 + 1, 2)
		assertTrue(true)
		assertFalse(false)
		assertNil(nil)
		assertNotNil("skeleton")
	end)
end)
