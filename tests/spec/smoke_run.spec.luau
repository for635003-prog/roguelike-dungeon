-- The whole game, floor 1 to the Amulet, headless (issue #153): the short version of the smoke run
-- in tests/lib/smoke_run.luau, one class on one seed, every floor, the bosses, the quests and
-- specials met on the way, a save round trip on every floor, the Amulet and the win. The long
-- version (every class, several seeds) is tools/smoke/full-run.sh.
--
-- Frames are 1/20 s here (a slow phone's) to keep scripts/check.sh quick; the long version runs
-- the client's 1/60 s. Any error, any exception the game reports, any failed check or budget run
-- out fails the spec with where it happened (class, seed, floor) and its stack.
local Smoke = require("../lib/smoke_run")

local spec = {}

local function quiet(): (string) -> ()
	local lines = {}
	return function(s: string)
		table.insert(lines, s)
		if #lines > 400 then
			table.remove(lines, 1)
		end
	end
end

function spec.warrior_reaches_the_amulet_and_wins()
	local r = Smoke.run({ class = "WARRIOR", seed = "SMOKE-1", items = 4, dt = 1 / 20, log = quiet() })
	local out = {}
	for _, f in r.findings do
		table.insert(out, string.format("[%s] %s: %s\n%s", f.kind, f.at, f.msg, f.stack))
	end
	assert(#r.findings == 0, #r.findings .. " finding(s):\n" .. table.concat(out, "\n"))
	assert(r.deepest == 26, "the run reached floor " .. r.deepest)
	assert(r.amulet, "the Amulet was not picked up")
	assert(r.won, "the game was not won")
	print(string.format("smoke run: floor 26 and the win in %d frames, %.0f s", r.frames, r.seconds))
end

return spec
