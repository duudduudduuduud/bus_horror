--!strict
-- Unit tests for Bootstrap deterministic Init-before-Start lifecycle and failure guards.

local Bootstrap = require("../../src/shared/Util/Bootstrap")

describe("Bootstrap", function()
	it("runs all init hooks sequentially before spawning any start hook", function()
		local events: { string } = {}
		local sharedDeps = { tag = "bus_horror" }

		local modA = {
			init = function(_self, deps)
				assertEqual(deps.tag, "bus_horror")
				table.insert(events, "init:A")
			end,
			start = function(_self)
				table.insert(events, "start:A")
			end,
		}
		local modB = {
			init = function(_self, deps)
				assertEqual(deps.tag, "bus_horror")
				table.insert(events, "init:B")
			end,
			start = function(_self)
				table.insert(events, "start:B")
			end,
		}

		local report = Bootstrap.run(
			{
				{ name = "Alpha", module = modA },
				{ name = "Beta", module = modB },
			},
			sharedDeps,
			function(fn)
				fn()
			end
		)

		assertEqual(#report.initialized, 2)
		assertEqual(#report.started, 2)
		assertEqual(events[1], "init:A")
		assertEqual(events[2], "init:B")
		assertEqual(events[3], "start:A")
		assertEqual(events[4], "start:B")
	end)

	it("rejects duplicate module entries", function()
		local ok = pcall(function()
			Bootstrap.run(
				{
					{ name = "Dup", module = {} },
					{ name = "Dup", module = {} },
				},
				nil,
				function(fn)
					fn()
				end
			)
		end)
		assertFalse(ok)
	end)

	it("rejects init hooks that attempt to yield", function()
		local yieldingMod = {
			init = function(_self)
				coroutine.yield()
			end,
		}
		local ok = pcall(function()
			Bootstrap.run(
				{
					{ name = "Yielding", module = yieldingMod },
				},
				nil,
				function(fn)
					fn()
				end
			)
		end)
		assertFalse(ok)
	end)
end)
