-- The ported ShadowCaster, Ballistica and ConeAOE give the original's cells: every query in
-- tests/fixtures/utils_mechanics.txt (printed by tools/oracle/UtilsMechanicsOracle.java from the
-- original's source) is replayed on the same fixed maps, which the fixture carries too.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local rows: { { string } } = {}
local lines: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/utils_mechanics.txt"), "[^\r\n]+") do
	table.insert(lines, line)
	local words = {}
	for w in string.gmatch(line, "%S+") do
		table.insert(words, w)
	end
	table.insert(rows, words)
end

-- The stub Level of tools/oracle/stubs-utils: the same legend, and the original Level's methods.
local function makeLevel(map: { string }): any
	local h = #map
	local w = #map[1]
	local length = w * h
	local level: any = {
		passable = JArray.new(length, false),
		losBlocking = JArray.new(length, false),
		solid = JArray.new(length, false),
		avoid = JArray.new(length, false),
		chars = {},
	}
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local i = x + y * w
			local c = string.sub(map[y + 1], x + 1, x + 1)
			if c == "#" or c == "B" then
				level.solid[i], level.losBlocking[i] = true, true
			elseif c == "." or c == "'" then
				level.passable[i] = true
			elseif c == "+" then
				level.passable[i], level.losBlocking[i], level.solid[i] = true, true, true
			elseif c == '"' then
				level.passable[i], level.losBlocking[i] = true, true
			elseif c == "S" then
				level.solid[i] = true
			elseif c == "W" then
				level.passable[i], level.solid[i] = true, true
			elseif c == "w" then
				level.solid[i], level.avoid[i] = true, true
			elseif c == "~" then
				level.avoid[i] = true
			elseif c == "^" then
				level.passable[i], level.avoid[i] = true, true
			elseif c == "m" then
				level.passable[i] = true
				level.chars[i] = true
			elseif c == "D" then
				level.passable[i], level.losBlocking[i], level.solid[i] = true, true, true
				level.chars[i] = true
			elseif c == "X" then
				level.solid[i], level.losBlocking[i] = true, true
				level.chars[i] = true
			else
				error("tile " .. c)
			end
		end
	end
	function level.width(_self)
		return w
	end
	function level.height(_self)
		return h
	end
	function level.length(_self)
		return length
	end
	function level.insideMap(_self, tile: number): boolean
		--top and bottom row and beyond
		return not (
			(tile < w or tile >= length - w)
			--left and right column
			or (math.fmod(tile, w) == 0 or math.fmod(tile, w) == w - 1)
		)
	end
	function level.cellToPoint(_self, cell: number): any
		return Class.make(J.Point, math.fmod(cell, w), Jm.idiv(cell, w))
	end
	function level.pointToCell(_self, p: any): number
		return p.x + p.y * w
	end
	return level
end

local levels: { [number]: any } = {}
do
	local i = 1
	while i <= #rows do
		local r = rows[i]
		if r[1] == "M" then
			local h = tonumber(r[4]) :: number
			local map = {}
			for k = 1, h do
				table.insert(map, string.sub(lines[i + k], 3))
			end
			levels[tonumber(r[2]) :: number] = makeLevel(map)
			i += h
		end
		i += 1
	end
end

local reports = 0

-- Runs fn with Dungeon.level, Actor.findChar and ShatteredPixelDungeon.reportException faked in J,
-- putting back whatever J held before.
local function onLevel(level: any, fn: () -> ())
	local fakes = {
		Dungeon = { level = level },
		Actor = {
			findChar = function(pos: number): any
				return if level.chars[pos] then level.chars else nil
			end,
		},
		ShatteredPixelDungeon = {
			reportException = function(_e: any)
				reports += 1
			end,
		},
	}
	local saved = {}
	for name, fake in fakes do
		saved[name] = rawget(J, name)
		rawset(J, name, fake)
	end
	local ok, err = pcall(fn)
	for name in fakes do
		rawset(J, name, saved[name])
	end
	if not ok then
		error(err, 0)
	end
end

local HEX = "0123456789abcdef"
local function hex(a: any): string
	local out = {}
	for i = 0, a.length - 1, 4 do
		local v = 0
		for k = 0, 3 do
			v = v * 2 + (if i + k < a.length and a[i + k] then 1 else 0)
		end
		table.insert(out, string.sub(HEX, v + 1, v + 1))
	end
	return table.concat(out)
end

local function floatFromBits(bits: number): number
	return (string.unpack("<f", string.pack("<i4", bits)))
end

-- " x" for each element, as the oracle's StringBuilder appends them.
local function seq(list: any): string
	local out = {}
	for _, x in list do
		table.insert(out, " " .. tostring(x))
	end
	return table.concat(out)
end

-- Fails with the first few mismatches and how many there were.
local function report(bad: { string }, total: number, what: string)
	if #bad > 0 then
		local shown = table.concat(bad, "\n", 1, math.min(#bad, 4))
		error(string.format("%d of %d %s differ from Java:\n%s", #bad, total, what, shown), 2)
	end
	check(total > 0, "no " .. what .. " in the fixture")
end

return {
	["the rounding table is the original's"] = function()
		local rounding = J.ShadowCaster.rounding
		local got = { "RND" }
		for i = 1, J.ShadowCaster.MAX_DISTANCE do
			table.insert(got, "|")
			for j = 0, i do
				table.insert(got, tostring(rounding[i][j]))
			end
		end
		local want = lines[1]
		check(table.concat(got, " ") == want, "rounding:\n got  " .. table.concat(got, " ") .. "\n want " .. want)
	end,

	["ShadowCaster gives the original's field of view on fixed maps"] = function()
		local ShadowCaster = J.ShadowCaster
		local bad, total = {}, 0
		for _, r in rows do
			if r[1] ~= "F" then
				continue
			end
			total += 1
			local level = levels[tonumber(r[2]) :: number]
			local cell, dist = tonumber(r[3]) :: number, tonumber(r[4]) :: number
			local fov = JArray.new(level:length(), true)
			local before = reports
			onLevel(level, function()
				local w = level:width()
				ShadowCaster.castShadow(cell % w, cell // w, w, fov, level.losBlocking, dist)
			end)
			local got = string.format("F %s %d %d %d %s", r[2], cell, dist, reports - before, hex(fov))
			local want = table.concat(r, " ")
			if got ~= want then
				table.insert(bad, " got  " .. got .. "\n want " .. want)
			end
		end
		report(bad, total, "fields of view")
	end,

	["Ballistica gives the original's path and collisions on fixed maps"] = function()
		local Ballistica = J.Ballistica
		local params = {}
		for _, r in rows do
			if r[1] == "P" then
				for k = 2, #r do
					table.insert(params, tonumber(r[k]) :: number)
				end
			end
		end
		check(#params == 8, "eight parameter sets")
		local bad, total = {}, 0
		for _, line in lines do
			local m, from, to = string.match(line, "^B (%d+) (%d+) (%d+) |")
			if m == nil then
				continue
			end
			total += 1
			local level = levels[tonumber(m) :: number]
			local got
			onLevel(level, function()
				local first = Class.make(Ballistica, tonumber(from), tonumber(to), params[1])
				got = `B {m} {from} {to} | {first.path:size()}{seq(first.path)} |`
				for _, prm in params do
					local ray = Class.make(Ballistica, tonumber(from), tonumber(to), prm)
					check(ray.path:equals(first.path), "the path depends on the params")
					got ..= ` {ray.collisionPos} {ray.dist}`
				end
			end)
			if got ~= line then
				table.insert(bad, " got  " .. got .. "\n want " .. line)
			end
		end
		report(bad, total, "rays")
	end,

	["ConeAOE gives the original's cells and rays on fixed maps"] = function()
		local Ballistica, ConeAOE = J.Ballistica, J.ConeAOE
		local shapes = {}
		for _, r in rows do
			if r[1] == "K" then
				shapes[tonumber(r[2]) :: number] = {
					max = floatFromBits(tonumber(r[3]) :: number),
					deg = floatFromBits(tonumber(r[4]) :: number),
					params = tonumber(r[5]) :: number,
				}
			end
		end
		local bad, total = {}, 0
		for _, line in lines do
			local head, m, from, to, prm, v = string.match(line, "^(C (%d+) (%d+) (%d+) (%d+) (%d+)) |")
			if head == nil then
				continue
			end
			total += 1
			local shape = shapes[tonumber(v) :: number]
			local level = levels[tonumber(m) :: number]
			local got
			onLevel(level, function()
				local core = Class.make(Ballistica, tonumber(from), tonumber(to), tonumber(prm))
				local cone
				if shape.max ~= shape.max then
					cone = Class.make(ConeAOE, core, shape.deg)
				else
					cone = Class.make(ConeAOE, core, shape.max, shape.deg, shape.params)
				end
				local rays, outer = {}, {}
				for _, ray in cone.rays do
					table.insert(rays, `{ray.collisionPos}:{ray.dist}:{ray.path:size()}`)
				end
				for _, ray in cone.outerRays do
					table.insert(outer, ray.collisionPos)
				end
				got = `{head} |{seq(cone.cells)} |{seq(rays)} |{seq(outer)}`
				check(cone.coreRay == core, "coreRay")
			end)
			if got ~= line then
				table.insert(bad, " got  " .. got .. "\n want " .. line)
			end
		end
		report(bad, total, "cones")
	end,

	["subPath clamps and gives an empty list where subList throws"] = function()
		local Ballistica = J.Ballistica
		local bad, total = {}, 0
		for _, line in lines do
			local m, from, s, e = string.match(line, "^S (%d+) (%d+) (%-?%d+) (%-?%d+) %d+ |")
			if m == nil then
				continue
			end
			total += 1
			local level = levels[tonumber(m) :: number]
			local got
			onLevel(level, function()
				local src = tonumber(from) :: number
				local ray = Class.make(Ballistica, src, level:length() - 1 - src, Ballistica.MAGIC_BOLT)
				local before = reports
				local sub = ray:subPath(tonumber(s), tonumber(e))
				got = `S {m} {from} {s} {e} {reports - before} |{seq(sub)}`
			end)
			if got ~= line then
				table.insert(bad, " got  " .. got .. "\n want " .. line)
			end
		end
		report(bad, total, "sub-paths")
	end,

	["Ballistica reads the level and the chars when it is made"] = function()
		-- a corridor: the char at 10 stops a magic bolt; without it the bolt runs to 12, the last
		-- cell inside the map
		local level = makeLevel({ "#######", "#..m..#", "#######" })
		onLevel(level, function()
			local b = Class.make(J.Ballistica, 8, 12, J.Ballistica.MAGIC_BOLT)
			check(b.collisionPos == 10 and b.dist == 2, "stops on the char: " .. tostring(b.collisionPos))
			check(b.sourcePos == 8 and b.collisionProperties == 6, "source and properties kept")
			level.chars[10] = nil
			b = Class.make(J.Ballistica, 8, 12, J.Ballistica.MAGIC_BOLT)
			check(b.collisionPos == 12 and b.dist == 4, "runs to the edge: " .. tostring(b.collisionPos))
		end)
	end,
}
