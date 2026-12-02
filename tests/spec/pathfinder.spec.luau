-- The port of watabou PathFinder gives the original's distances and steps: every line of
-- tests/fixtures/pathfinder.txt (printed by tools/oracle/PathFinderOracle.java from the compiled
-- original, on random maps of several sizes and wall densities) is replayed here and every cell of
-- PathFinder.distance compared after every call.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local PathFinder = L.shared("watabou/utils/PathFinder")

local INT_MAX = 2147483647

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function split(s: string, sep: string): { string }
	local out = {}
	local at = 1
	while true do
		local i, j = string.find(s, sep, at, true)
		if not i then
			table.insert(out, string.sub(s, at))
			return out
		end
		table.insert(out, string.sub(s, at, i - 1))
		at = (j :: number) + 1
	end
end

local function words(s: string): { string }
	local out = {}
	for w in string.gmatch(s, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- "1011" -> a boolean JArray
local function bits(s: string): any
	local a = J.JArray.new(#s, false)
	for i = 1, #s do
		a[i - 1] = string.byte(s, i) == 49
	end
	return a
end

local function bitString(a: any): string
	local out = table.create(a.length)
	for i = 0, a.length - 1 do
		out[i + 1] = if a[i] then "1" else "0"
	end
	return table.concat(out)
end

-- the oracle's dump ("x" for Integer.MAX_VALUE, "v*k" for a run) against PathFinder.distance
local function checkDistance(dump: string, where: string)
	local d = PathFinder.distance
	local i = 0
	for _, w in words(dump) do
		local v, k = string.match(w, "^([^*]+)%*(%d+)$")
		local value = if v then v else w
		local want = if value == "x" then INT_MAX else tonumber(value) :: number
		for _ = 1, if k then tonumber(k) :: number else 1 do
			if d[i] ~= want then
				error(`{where}: distance[{i}] is {d[i]}, the original has {want}`, 2)
			end
			i += 1
		end
	end
	check(i == d.length, `{where}: {d.length} cells, the original has {i}`)
end

local function ints(a: any): string
	local out = {}
	for _, x in a do
		table.insert(out, tostring(x))
	end
	return table.concat(out, " ")
end

-- runs fn, giving "throws" if it raises, else its result as text
local function try(fn: () -> any): string
	local ok, res = pcall(fn)
	if not ok then
		return "throws"
	end
	return tostring(res)
end

local function replay(): { [string]: number }
	local count: { [string]: number } = {}
	local passable: any = nil
	local lineNo = 0
	for line in string.gmatch(fs.readFile("tests/fixtures/pathfinder.txt"), "[^\r\n]+") do
		lineNo += 1
		local f = split(line, " | ")
		local head = words(f[1])
		local kind = head[1]
		local a = table.create(#head - 1)
		for k = 2, #head do
			a[k - 1] = tonumber(head[k]) or head[k]
		end
		local where = `line {lineNo} ({f[1]})`
		count[kind] = (count[kind] or 0) + 1
		if kind == "M" then
			passable = bits(head[4])
			check(passable.length == a[1] * a[2], where .. ": map size")
			PathFinder.setMapSize(a[1], a[2])
			continue
		elseif kind == "N" then
			check(ints(PathFinder.NEIGHBOURS4) == string.sub(f[1], 3), where .. ": NEIGHBOURS4")
			check(ints(PathFinder.NEIGHBOURS8) == f[2], where .. ": NEIGHBOURS8")
			check(ints(PathFinder.NEIGHBOURS9) == f[3], where .. ": NEIGHBOURS9")
			check(ints(PathFinder.CIRCLE4) == f[4], where .. ": CIRCLE4")
			check(ints(PathFinder.CIRCLE8) == f[5], where .. ": CIRCLE8")
			continue
		end
		local want, got = f[2], nil
		local dump = f[#f]
		if kind == "Z" then
			got = "-"
		elseif kind == "D" then
			PathFinder.buildDistanceMap(a[1], passable)
			got = "-"
		elseif kind == "L" then
			PathFinder.buildDistanceMap(a[1], passable, a[2])
			got = "-"
		elseif kind == "F" then
			local ok, path = pcall(PathFinder.find, a[1], a[2], passable)
			if not ok then
				got = "throws"
			elseif path == nil then
				got = "null"
			else
				check(J.Class.isA(path, PathFinder.Path) and J.Class.isA(path, J.LinkedList), where .. ": a Path")
				got = "path " .. ints(path)
			end
		elseif kind == "S" then
			got = try(function()
				return PathFinder.getStep(a[1], a[2], passable)
			end)
		elseif kind == "B" then
			local copy = J.JArray.clone(passable)
			got = try(function()
				return PathFinder.getStepBack(a[1], a[2], a[3], copy, a[4] == 1)
			end)
			check(bitString(copy) == f[3], where .. ": passable after getStepBack")
		elseif kind == "P" then
			got = try(function()
				return PathFinder._buildDistanceMapFromTo(a[1], a[2], passable)
			end)
		elseif kind == "G" then
			local goals = bits(head[3])
			got = try(function()
				return PathFinder._buildDistanceMapToGoals(a[1], goals, passable)
			end)
		elseif kind == "E" then
			got = try(function()
				return PathFinder._buildEscapeDistanceMap(a[1], a[2], a[3], passable)
			end)
		else
			error(where .. ": unknown line")
		end
		check(got == want, `{where}: {got}, the original gives {want}`)
		checkDistance(dump, where)
	end
	return count
end

local function plainMap(w: number, h: number): any
	local passable = J.JArray.new(w * h, false)
	for y = 1, h - 2 do
		for x = 1, w - 2 do
			passable[x + y * w] = true
		end
	end
	return passable
end

return {
	["every call on the oracle's random maps gives the original's results and distances"] = function()
		local count = replay()
		check(count.M == 39, `39 maps, got {count.M}`)
		for _, kind in { "D", "L", "F", "S", "B", "P", "G", "E", "Z", "N" } do
			check((count[kind] or 0) > 0, "the fixture has " .. kind .. " lines")
		end
	end,
	["the neighbour tables keep the original's order"] = function()
		PathFinder.setMapSize(10, 7)
		check(ints(PathFinder.NEIGHBOURS4) == "-10 -1 1 10", "NEIGHBOURS4")
		check(ints(PathFinder.NEIGHBOURS8) == "-11 -10 -9 -1 1 9 10 11", "NEIGHBOURS8")
		check(ints(PathFinder.NEIGHBOURS9) == "-11 -10 -9 -1 0 1 9 10 11", "NEIGHBOURS9")
		check(ints(PathFinder.CIRCLE4) == "-10 1 10 -1", "CIRCLE4")
		check(ints(PathFinder.CIRCLE8) == "-11 -10 -9 1 11 10 9 -1", "CIRCLE8")
		check(J.JArray.isArray(PathFinder.NEIGHBOURS8) and PathFinder.NEIGHBOURS8.length == 8, "a JArray")
		check(J.JArray.isArray(PathFinder.distance) and PathFinder.distance.length == 70, "distance is a JArray")
		check(PathFinder.distance[0] == 0 and PathFinder.distance[69] == 0, "a new int[] is zeros")
	end,
	-- Luau's collector is incremental and takes a step only when something allocates, so a call that
	-- allocates nothing leaves collectgarbage("count") (bytes, in KB) exactly where it was. One that
	-- allocates raises it, or lowers it when the allocation set off a step that freed older garbage:
	-- the heap is read around each call of a round (the four searches, 250 times) and any change
	-- fails. A round is tried again, up to three times, so a one-off outside the searches (the stack
	-- growing back after a step elsewhere shrank it) does not fail the spec; a search that allocates
	-- fails every round.
	["a search allocates nothing"] = function()
		PathFinder.setMapSize(48, 48)
		local passable = plainMap(48, 48)
		for i = 0, 48 * 48 - 1, 7 do
			if i % 3 == 0 then
				passable[i] = false
			end
		end
		local copy = J.JArray.clone(passable)
		local from, to = 49 + 1, 48 * 46 + 45
		local cur, away = from + 48 * 10, from + 48 * 9
		-- every search: getStep runs the from/to one, getStepBack(.., false) the escape one, its own
		-- and the one to goals
		local searches: { { any } } = {
			{
				"buildDistanceMap(to, passable)",
				function()
					PathFinder.buildDistanceMap(to, passable)
				end,
			},
			{
				"buildDistanceMap(to, passable, limit)",
				function()
					PathFinder.buildDistanceMap(to, passable, 20)
				end,
			},
			{
				"getStep",
				function()
					PathFinder.getStep(from, to, passable)
				end,
			},
			{
				"getStepBack",
				function()
					PathFinder.getStepBack(cur, away, 8, copy, false)
				end,
			},
		}
		-- getStepBack walls off cells in the map it is given: each call gets the map back first
		local function restore()
			for i = 0, passable.length - 1 do
				copy[i] = passable[i]
			end
		end
		check(PathFinder.getStepBack(cur, away, 8, copy, false) >= 0, "getStepBack finds a step")
		restore()
		for _, s in searches do
			s[2]()
		end
		local function round(): string?
			for _ = 1, 250 do
				for _, s in searches do
					restore()
					local before = collectgarbage("count")
					s[2]()
					local after = collectgarbage("count")
					if after ~= before then
						return `{s[1]} changed the heap by {(after - before) * 1024} bytes`
					end
				end
			end
			return nil
		end
		local failure = round()
		for _ = 2, 3 do
			if failure == nil then
				break
			end
			failure = round()
		end
		check(failure == nil, `in every round, {failure}`)
	end,
}
