-- Times PathFinder on a 48x48 map, interpreted and compiled natively (as `--!native` runs on
-- Roblox):
--   lune run tests/bench/pathfinder [variant.luau]
-- A path to another copy of PathFinder.luau times that copy instead (to try a change).
-- The map has a wall border and a quarter of its inner cells walls, drawn from java.util.Random
-- (seed 48) so every run times the same map.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local L = require("../lib/load")
local J = L.shared("J")
local Random = L.shared("watabou/utils/Random")

local W, H = 48, 48
local SOURCE = process.args[1] or "src/shared/watabou/utils/PathFinder.luau"

local function makeMap(): any
	local r = Random.JRandom.fromLong(0, 48)
	local passable = J.JArray.new(W * H, false)
	for i = 0, W * H - 1 do
		local x, y = i % W, i // W
		local edge = x == 0 or y == 0 or x == W - 1 or y == H - 1
		local open = r:nextFloat() >= 0.25
		passable[i] = not edge and open
	end
	return passable
end

-- The module loaded as Roblox loads it, in the default environment (a custom one, as the test
-- loader gives, turns off Luau's fast paths for globals such as buffer.readi32), optionally
-- compiled natively. Its one require is J, which the chunk receives as its argument.
local function loadModule(native: boolean): any
	local src = fs.readFile(SOURCE)
	local n
	src, n = string.gsub(src, "require%(script%.Parent%.Parent%.Parent%.J%)", "(...)")
	assert(n == 1, "PathFinder requires J once")
	local chunk = luau.load(src, { debugName = SOURCE, codegenEnabled = native })
	return chunk(J)
end

-- microseconds per call: the best of five rounds of n calls
local function time(n: number, fn: () -> ()): number
	local best = math.huge
	for _ = 1, 5 do
		local t = os.clock()
		for _ = 1, n do
			fn()
		end
		best = math.min(best, os.clock() - t)
	end
	return best / n * 1e6
end

local function run(label: string, PathFinder: any)
	PathFinder.setMapSize(W, H)
	local passable = makeMap()
	-- two open cells far apart, and a pair a few cells apart for fleeing
	local from, to = W + 1, W * (H - 2) + W - 2
	while not passable[from] do
		from += 1
	end
	while not passable[to] do
		to -= 1
	end
	local reached = 0
	PathFinder.buildDistanceMap(to, passable)
	for i = 0, W * H - 1 do
		if PathFinder.distance[i] < 2147483647 then
			reached += 1
		end
	end
	local copy = J.JArray.clone(passable)
	local rows = {
		{
			"buildDistanceMap(to, passable)",
			time(400, function()
				PathFinder.buildDistanceMap(to, passable)
			end),
		},
		{
			"buildDistanceMap(to, passable, 8)",
			time(4000, function()
				PathFinder.buildDistanceMap(to, passable, 8)
			end),
		},
		{
			"getStep(from, to, passable)",
			time(400, function()
				PathFinder.getStep(from, to, passable)
			end),
		},
		{
			"find(from, to, passable)",
			time(400, function()
				PathFinder.find(from, to, passable)
			end),
		},
		{
			"getStepBack(cur, from, 8, passable, true)",
			time(400, function()
				PathFinder.getStepBack(to, to - W - 1, 8, passable, true)
			end),
		},
		{
			"getStepBack(cur, from, 4, passable, false)",
			time(400, function()
				-- it marks cells impassable: each call starts from the map (timed on its own below)
				table.move(passable, 1, passable.length - 1, 1, copy)
				copy[0] = passable[0]
				PathFinder.getStepBack(to, to - W - 1, 4, copy, false)
			end),
		},
		{
			"  of which restoring the map",
			time(400, function()
				table.move(passable, 1, passable.length - 1, 1, copy)
				copy[0] = passable[0]
			end),
		},
	}
	print(`{label}: {W}x{H}, {reached} cells reachable from the target`)
	for _, row in rows do
		print(string.format("  %-44s %8.1f us", row[1], row[2]))
	end
end

run("interpreted", loadModule(false))
run("native", loadModule(true))
