-- The ported geometry and helpers (Point, PointF, Rect, RectF, GameMath, ColorMath, BArray,
-- Signal) and DungeonSeed give the original's results: every line of tests/fixtures/utils.txt
-- (printed by tools/oracle/UtilsOracle.java from the original's source) is rebuilt here from the
-- same calls. GLog is checked against fakes of Messages and DeviceCompat.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local f32, i32 = Jm.f32, Jm.i32

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local fixture: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/utils.txt"), "[^\r\n]+") do
	table.insert(fixture, line)
end

-- The fixture's lines with these tags, in order, must be the lines given.
local function expect(tags: { string }, got: { string })
	local want = {}
	for _, line in fixture do
		if table.find(tags, string.match(line, "^(%S+)") :: string) then
			table.insert(want, line)
		end
	end
	check(#want > 0, "no " .. table.concat(tags, "/") .. " lines in the fixture")
	local bad = {}
	for i = 1, math.max(#want, #got) do
		if got[i] ~= want[i] then
			table.insert(bad, `\n got  {got[i]}\n want {want[i]}`)
		end
	end
	if #bad > 0 then
		error(`{#bad} of {#want} lines differ from Java:` .. table.concat(bad, "", 1, math.min(#bad, 3)), 2)
	end
end

-- Float.floatToIntBits (every NaN is 0x7fc00000)
local function fb(x: number): number
	if x ~= x then
		return 2143289344
	end
	return (string.unpack("<i4", string.pack("<f", x)))
end

-- Java's "" + v for the ints, booleans and float bits printed here. Every number printed is a
-- Java int or long, so one with a fraction is a port that left out an int cast or an int division:
-- %d alone would truncate it toward zero, which is the answer Java gives, and hide the bug.
local function str(v: any): string
	if type(v) == "number" then
		if v ~= v or v ~= math.floor(v) or math.abs(v) == math.huge then
			error("not an int or a long: " .. tostring(v), 2)
		end
		return string.format("%d", v)
	end
	return tostring(v)
end

local function line(...: any): string
	local out = {}
	for i = 1, select("#", ...) do
		table.insert(out, str((select(i, ...))))
	end
	return table.concat(out, " ")
end

local function r(rect: any): string
	if Class.isA(rect, J.RectF) then
		return `{fb(rect.left)},{fb(rect.top)},{fb(rect.right)},{fb(rect.bottom)}`
	end
	return `{str(rect.left)},{str(rect.top)},{str(rect.right)},{str(rect.bottom)}`
end

local function p(pt: any): string
	if Class.isA(pt, J.PointF) then
		return `{fb(pt.x)},{fb(pt.y)}`
	end
	return `{str(pt.x)},{str(pt.y)}`
end

local function bits(a: any): string
	local out = {}
	for _, x in a do
		table.insert(out, if x then "1" else "0")
	end
	return table.concat(out)
end

local function unhex(h: string): string
	if h == "-" then
		return ""
	end
	return (
		string.gsub(h, "%x%x", function(byte: string): string
			return string.char(tonumber(byte, 16) :: number)
		end)
	)
end

local function hex(s: string): string
	if s == "" then
		return "-"
	end
	return (string.gsub(s, ".", function(c: string): string
		return string.format("%02x", string.byte(c))
	end))
end

-- Runs fn with these classes faked in J, then puts back what J held.
local function faking(fakes: { [string]: any }, fn: () -> ())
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

local RECTS = {
	{ 0, 0, 4, 4 },
	{ 1, 2, 6, 7 },
	{ 2, 3, 9, 8 },
	{ 0, 0, 1, 1 },
	{ -5, -3, 2, 4 },
	{ -6, -4, -1, 0 },
	{ 3, 3, 3, 3 },
	{ 5, 5, 2, 2 },
	{ -7, -7, -2, -2 },
	{ 10, 4, 17, 12 },
}

local POINTS = { { 0, 0 }, { 3, 4 }, { -5, 7 }, { 12, -9 }, { -1, -1 } }

return {
	["Rect.center draws from Random as the original does"] = function()
		local Rect, Random = J.Rect, J.Random
		local got = {}
		for _, seed in { 3, 77, -5 } do
			Random.pushGenerator(seed)
			local b = { "RC " .. seed }
			for _, q in RECTS do
				table.insert(b, p(Class.make(Rect, q[1], q[2], q[3], q[4]):center()))
			end
			table.insert(b, "next " .. Random.Int(1000000))
			Random.popGenerator()
			table.insert(got, table.concat(b, " "))
		end
		expect({ "RC" }, got)
	end,

	["Rect matches the original"] = function()
		local Rect, Point = J.Rect, J.Point
		local other = Class.make(Rect, 2, 1, 7, 5)
		local got = {}
		for i, q in RECTS do
			local a = Class.make(Rect, q[1], q[2], q[3], q[4])
			local b = { line("RO", i - 1, a:width(), a:height(), a:square(), a:isEmpty()) }
			table.insert(b, r(a:intersect(other)))
			table.insert(b, r(a:union(other)))
			table.insert(b, r(a:shrink()))
			table.insert(b, r(a:shrink(2)))
			table.insert(b, r(a:scale(3)))
			table.insert(b, r(Class.make(Rect, a):setPos(4, -2)))
			table.insert(b, r(Class.make(Rect, a):shift(-1, 5)))
			table.insert(b, r(Class.make(Rect, a):resize(3, 7)))
			local u = Class.make(Rect, a)
			u:union(8, 0)
			table.insert(b, r(u))
			u:union(-1, 9)
			table.insert(b, r(u))
			u:union(Class.make(Point, 3, 3))
			table.insert(b, r(u))
			for _, t in
				{
					Class.make(Point, 0, 0),
					Class.make(Point, 3, 3),
					Class.make(Point, q[1], q[2]),
					Class.make(Point, q[3], q[4]),
				}
			do
				table.insert(b, str(a:inside(t)))
			end
			local pts = a:getPoints()
			table.insert(b, str(pts:size()))
			if not pts:isEmpty() then
				table.insert(b, p(pts:get(0)))
				table.insert(b, p(pts:get(pts:size() - 1)))
			end
			table.insert(b, r(Class.make(Rect, a):setEmpty()))
			table.insert(b, r(Class.make(Rect):set(a)))
			table.insert(got, table.concat(b, " "))
		end
		expect({ "RO" }, got)
	end,

	["Point matches the original"] = function()
		local Point = J.Point
		local got = {}
		for i, q in POINTS do
			local a = Class.make(Point, q[1], q[2])
			table.insert(
				got,
				line(
					"P",
					i - 1,
					p(a:clone():scale(f32(1.7))),
					p(a:clone():scale(f32(-0.33))),
					p(a:clone():scale(2.5)),
					fb(a:length()),
					fb(Point.distance(a, Class.make(Point, 2, -3))),
					p(Class.make(Point, a):offset(3, -2)),
					p(Class.make(Point, a):offset(Class.make(Point, 1, 1))),
					p(Class.make(Point):set(a)),
					p(Class.make(Point):set(7, 8)),
					a:isZero(),
					a:equals(Class.make(Point, a)),
					a:equals(Class.make(Point, 9, 9))
				)
			)
		end
		-- float32 boundaries: 0.7f * 10 is 6.99999988 as a double but rounds to 7.0f
		local b = { "PS" }
		for _, f in { f32(0.7), f32(0.9), f32(2.3) } do
			table.insert(b, p(Class.make(Point, 10, -20):scale(f)))
			table.insert(b, p(Class.make(Point, -10, 30):scale(f)))
		end
		table.insert(got, table.concat(b, " "))
		expect({ "P", "PS" }, got)
	end,

	["PointF matches the original in float32"] = function()
		local PointF, Point = J.PointF, J.Point
		local got = { line("PFC", fb(PointF.PI), fb(PointF.PI2), fb(PointF.G2R)) }
		local q = Class.make(PointF, 2.5, -1)
		local POINTFS = {
			{ 0, 0 },
			{ 1.5, -2.25 },
			{ f32(0.1), f32(0.2) },
			{ f32(-3.7), f32(8.9) },
			{ f32(1e-3), f32(12345.678) },
		}
		for i, v in POINTFS do
			local a = Class.make(PointF, v[1], v[2])
			local pt = Class.make(Point, POINTS[i][1], POINTS[i][2])
			table.insert(
				got,
				line(
					"PF",
					i - 1,
					p(a:clone():scale(f32(1.7))),
					p(a:clone():invScale(3)),
					p(a:clone():normalize()),
					p(a:floor()),
					p(a:clone():negate():floor()),
					fb(a:length()),
					fb(PointF.distance(a, q)),
					fb(PointF.angle(a, q)),
					fb(PointF.angle(a.x, a.y)),
					p(PointF.sum(a, q)),
					p(PointF.diff(a, q)),
					p(PointF.inter(a, q, f32(0.3))),
					p(a:clone():negate()),
					p(a:clone():offset(f32(0.1), f32(-0.2))),
					p(a:clone():offset(q)),
					p(a:clone():set(f32(0.7))),
					p(a:clone():set(q)),
					p(a:clone():set(f32(-1.1), f32(2.2))),
					a:isZero(),
					a:equals(Class.make(PointF, a)),
					a:equals(q),
					p(Class.make(PointF, pt)),
					fb(PointF.angle(pt, Class.make(Point, 2, -3)))
				)
			)
		end
		-- float32 boundaries: the squares and their sum round in float before the root
		local d = { "PFD" }
		for _, v in { { -6, f32(-5.6) }, { -6, f32(4.1) }, { f32(-5.9), f32(-5.8) } } do
			table.insert(d, str(fb(PointF.distance(Class.make(PointF, v[1], v[2]), q))))
		end
		table.insert(got, table.concat(d, " "))
		local b = { "PFP" }
		for _, an in { 0, 0.5, f32(1.5707964), f32(3.1415926), f32(-2.1), f32(10.3), f32(45 * PointF.G2R) } do
			for _, l in { 1, f32(3.3) } do
				table.insert(b, p(Class.make(PointF):polar(an, l)))
			end
		end
		table.insert(got, table.concat(b, " "))
		expect({ "PFC", "PF", "PFD", "PFP" }, got)
	end,

	["RectF matches the original in float32"] = function()
		local RectF, Rect, Point = J.RectF, J.Rect, J.Point
		local other = Class.make(RectF, f32(0.1), f32(0.2), f32(3.3), f32(2.2))
		local RECTFS = {
			{ 0, 0, 4, 4 },
			{ 0.5, 1.25, 7.75, f32(3.1) },
			{ f32(-2.2), f32(-3.3), f32(1.1), f32(0.9) },
			{ 3, 3, 1, 5 },
		}
		local got = {}
		for i = 1, #RECTFS + 1 do
			local v = RECTFS[i]
			local a = if v
				then Class.make(RectF, v[1], v[2], v[3], v[4])
				else Class.make(RectF, Class.make(Rect, 1, 2, 6, 7))
			local b = { line("RF", i - 1, fb(a:width()), fb(a:height()), fb(a:square()), a:isEmpty()) }
			table.insert(b, r(Class.make(RectF, a):setPos(f32(0.3), f32(-1.7))))
			table.insert(b, r(Class.make(RectF, a):shift(0.25, f32(0.1))))
			table.insert(b, r(Class.make(RectF, a):resize(2.5, f32(1.1))))
			table.insert(b, r(a:intersect(other)))
			table.insert(b, r(a:union(other)))
			local u = Class.make(RectF, a)
			u:union(4.5, f32(-1.2))
			table.insert(b, r(u))
			u:union(Class.make(Point, 9, 9))
			table.insert(b, r(u))
			table.insert(b, str(a:inside(Class.make(Point, 1, 1))))
			table.insert(b, r(a:shrink()))
			table.insert(b, r(a:shrink(f32(0.4))))
			table.insert(b, r(a:scale(1.5)))
			table.insert(b, r(Class.make(RectF, a):setEmpty()))
			table.insert(b, r(Class.make(RectF):set(Class.make(Rect, 1, 2, 3, 4))))
			table.insert(got, table.concat(b, " "))
		end
		expect({ "RF" }, got)
	end,

	["GameMath reads Game.elapsed when called"] = function()
		local GameMath = J.GameMath
		local Game = { elapsed = f32(0.016) }
		local got
		faking({ Game = Game }, function()
			local b = {
				"GM",
				fb(GameMath.speed(1.5, 0)),
				fb(GameMath.speed(1.5, 2.25)),
				fb(GameMath.speed(-3, f32(-9.81))),
				fb(GameMath.speed(100, f32(0.3))),
			}
			Game.elapsed = f32(1 / 60)
			table.insert(b, fb(GameMath.speed(0, 1)))
			table.insert(b, fb(GameMath.speed(f32(0.1), f32(7.7))))
			table.insert(b, fb(GameMath.gate(0, -1, 5)))
			table.insert(b, fb(GameMath.gate(0, 3.5, 5)))
			table.insert(b, fb(GameMath.gate(0, 7, 5)))
			table.insert(b, fb(GameMath.gate(-2.5, -2.5, 1)))
			got = line(table.unpack(b))
		end)
		expect({ "GM" }, { got })
	end,

	["ColorMath matches the original, alpha bits included"] = function()
		local ColorMath, Random = J.ColorMath, J.Random
		local PAIRS = {
			{ 0xFFFFFF, 0x000000 },
			{ 0xFF4D4D, 0x801A1A },
			{ i32(0xFF112233), 0x00445566 },
			{ i32(0x80FF00FF), i32(0xFF00FF00) },
			{ 0xb7b0a5, 0x6a6662 },
			-- at 0.3f each channel's sum rounds up to an int in float32, not in double
			{ 0x0A0B0C, 0x000102 },
		}
		local P = { f32(-0.1), 0, f32(0.3), 0.5, f32(0.999), 1, 1.5, f32(0.1234567) }
		-- unsigned: the colours as Luau literals with alpha bits are written (0xFF112233 is positive)
		local function interpolations(unsigned: boolean): { string }
			local out = {}
			for _, c in PAIRS do
				local a, b = c[1], c[2]
				if unsigned then
					a, b = a % 2 ^ 32, b % 2 ^ 32
				end
				local row = { line("CI", c[1], c[2]) }
				for _, pr in P do
					table.insert(row, str(ColorMath.interpolate(a, b, pr)))
				end
				table.insert(out, table.concat(row, " "))
			end
			return out
		end
		local got = interpolations(false)
		table.insert(
			got,
			line(
				"CV",
				ColorMath.interpolateColors(f32(0.4), 0xFF0000, 0x00FF00, 0x0000FF),
				ColorMath.interpolateColors(0.75, JArray.of(0x112233, 0x445566, 0x778899, 0xAABBCC)),
				ColorMath.interpolateColors(0, 0x112233, 0x445566),
				ColorMath.interpolateColors(1, 0x112233, 0x445566, 0x778899),
				ColorMath.interpolateColors(f32(0.99), 0x112233, 0x445566, 0xFF778899),
				ColorMath.interpolateColors(0.5, JArray.of(0x123456, 0x654321)),
				ColorMath.interpolateColors(0xd0bca3, 0xa38d81),
				-- the early returns give Java's int for a Luau literal with alpha bits
				ColorMath.interpolateColors(0, 0xFF112233, 0x445566),
				ColorMath.interpolateColors(1, 0x112233, 0xFF445566)
			)
		)
		for _, seed in { 5, 9 } do
			Random.pushGenerator(seed)
			local b = { "CR " .. seed }
			for _ = 1, 4 do
				table.insert(b, str(ColorMath.random(0xFFF266, 0x80771A)))
			end
			for _ = 1, 2 do
				table.insert(b, str(ColorMath.random(0x805500, 0x332500)))
			end
			for _ = 1, 2 do
				table.insert(b, str(ColorMath.random(0xFF112233, 0x11FFEEDD)))
			end
			table.insert(b, "next " .. Random.Int(1000000))
			Random.popGenerator()
			table.insert(got, table.concat(b, " "))
		end
		expect({ "CI", "CV", "CR" }, got)
		-- a Luau literal with alpha bits is the same colour as Java's negative int, on every path
		expect({ "CI" }, interpolations(true))
	end,

	["BArray matches the original"] = function()
		local BArray = J.BArray
		local map = JArray.of(0, 1, 2, 3, 1, 4, 0, 2, 5, 1)
		local a = JArray.of(true, false, true, false, true, true, false, false, true, false)
		local c = JArray.of(true, true, false, false, false, true, true, false, false, true)
		local into = JArray.new(10, false)
		local andInto = bits(BArray.and_(a, c, into))
		local f = JArray.clone(a)
		BArray.setFalse(f)
		local got = line(
			"BA",
			bits(BArray.and_(a, c, nil)),
			bits(BArray.or_(a, c, nil)),
			bits(BArray.or_(a, c, 2, 5, JArray.new(10, false))),
			bits(BArray.not_(a, nil)),
			bits(BArray.is(map, nil, 1)),
			bits(BArray.isOneOf(map, nil, 1, 2)),
			bits(BArray.isOneOf(map, nil, JArray.of(0, 5))),
			bits(BArray.isNot(map, nil, 1)),
			bits(BArray.isNotOneOf(map, nil, 0, 4)),
			andInto,
			bits(into),
			bits(f)
		)
		expect({ "BA" }, { got })
		-- a longer array after a shorter one: the cached false array grows
		local big = JArray.new(25, true)
		BArray.setFalse(big)
		check(bits(big) == string.rep("0", 25), "setFalse after growing")
	end,

	["Signal keeps stack mode, the snapshot and the contains check"] = function()
		local Signal = J.Signal
		local Rec = Class.new("spec.utils.SignalRec")
		Class.implements(Rec, Signal.Listener)
		function Rec:init(name: string, consumeOn: string?, log: { string })
			self.name, self.consumeOn, self.log = name, consumeOn, log
		end
		function Rec:onSignal(t: string): boolean
			table.insert(self.log, self.name .. ":" .. t)
			if self.hook then
				self.hook(t)
			end
			return t == self.consumeOn
		end
		check(Class.isA(Class.make(Rec, "r", nil, {}), Signal.Listener), "a class implements Signal.Listener")

		local got = {}
		for _, stack in { false, true } do
			local s = Class.make(Signal, stack)
			local log = { "SG " .. tostring(stack) }
			-- a, b and c are objects with onSignal; d and e are plain functions
			local a = Class.make(Rec, "a", "stop", log)
			local b = Class.make(Rec, "b", nil, log)
			local c = Class.make(Rec, "c", "halt", log)
			local e = function(t: string): boolean
				table.insert(log, "e:" .. t)
				return false
			end
			local d
			d = function(t: string): boolean
				table.insert(log, "d:" .. t)
				if t == "x" then
					s:add(e)
				end
				if t == "y" then
					s:remove(d)
				end
				return false
			end
			a.hook = function(t: string)
				if t == "x" then
					s:remove(b)
				end
			end
			s:add(a)
			s:add(b)
			s:add(c)
			s:add(d)
			s:add(a)
			table.insert(log, "n" .. s:numListeners())
			s:dispatch("x")
			table.insert(log, "/")
			s:dispatch("y")
			table.insert(log, "/")
			s:dispatch("stop")
			table.insert(log, "/")
			s:dispatch("halt")
			table.insert(log, "/")
			s:remove(a)
			s:dispatch("stop")
			table.insert(log, "/")
			s:add(b)
			s:add(d)
			s:dispatch("z")
			table.insert(log, "n" .. s:numListeners())
			s:replace(c)
			s:dispatch("halt")
			s:dispatch("w")
			table.insert(log, "n" .. s:numListeners())
			s:removeAll()
			s:dispatch("q")
			table.insert(log, "n" .. s:numListeners())
			table.insert(got, table.concat(log, " "))
		end
		expect({ "SG" }, got)
	end,

	["DungeonSeed matches the original"] = function()
		local DungeonSeed, Random = J.DungeonSeed, J.Random
		local got = {}
		for _, seed in { 1, 2, 3, 42, 1000, -7 } do
			Random.pushGenerator(seed)
			local s = DungeonSeed.randomSeed()
			table.insert(got, line("DR", seed, s, DungeonSeed.convertToCode(s), Random.Int(1000000)))
			Random.popGenerator()
		end
		for _, v in { 0, 1, 25, 26, 675, 676, 123456789012, 794280046581, 5429503678975, 5429503678976, -1 } do
			local ok, code = pcall(DungeonSeed.convertToCode, v)
			if not ok then
				check(string.find(code, "IllegalArgumentException", 1, true) ~= nil, "convertToCode throws " .. code)
				code = "ERR"
			end
			table.insert(got, line("DC", v, code))
		end
		local codes, texts = {}, {}
		for _, l in fixture do
			local tag, h = string.match(l, "^(D[FTX]) (%S+)")
			if tag == "DF" then
				table.insert(codes, unhex(h :: string))
			elseif tag == "DT" then
				table.insert(texts, unhex(h :: string))
			end
		end
		check(#codes == 13 and #texts == 30, "the fixture's inputs")
		-- bytes that are not well-formed UTF-8, as text from outside the game can be: the seed
		-- methods read the String that Java's UTF-8 decoder makes of them
		local malformed = {}
		for _, l in fixture do
			local h = string.match(l, "^DB (%S+)")
			if h then
				local t = unhex(h)
				table.insert(malformed, line("DB", h, DungeonSeed.convertFromText(t), hex(DungeonSeed.formatText(t))))
			end
		end
		check(#malformed == 43, "the fixture's byte inputs")
		for _, c in codes do
			local ok, v = pcall(DungeonSeed.convertFromCode, c)
			if not ok then
				check(string.find(v, "IllegalArgumentException", 1, true) ~= nil, "convertFromCode throws " .. v)
			end
			table.insert(got, line("DF", hex(c), if ok then v else "ERR"))
		end
		for _, t in texts do
			table.insert(got, line("DT", hex(t), DungeonSeed.convertFromText(t)))
		end
		for _, c in codes do
			table.insert(got, line("DX", hex(c), hex(DungeonSeed.formatText(c))))
		end
		for _, l in malformed do
			table.insert(got, l)
		end
		expect({ "DR", "DC", "DF", "DT", "DX", "DB" }, got)
	end,

	["GLog prefixes, formats only with arguments, logs and dispatches"] = function()
		local GLog = J.GLog
		local formatted, logged, heard = {}, {}, {}
		local Messages = {
			format = function(text: string, ...: any): string
				table.insert(formatted, text)
				return Jm.format(text, ...)
			end,
		}
		local DeviceCompat = {
			log = function(tag: string, text: string)
				table.insert(logged, tag .. "|" .. text)
			end,
		}
		local listener = function(text: string): boolean
			table.insert(heard, text)
			return false
		end
		faking({ Messages = Messages, DeviceCompat = DeviceCompat }, function()
			GLog.update:add(listener)
			GLog.i("plain %d")
			GLog.p("found %d gold", 12)
			GLog.n("ouch")
			GLog.w("careful %s", "now")
			GLog.h("@ %s %s", "a", "b")
			GLog.newLine()
			GLog.update:remove(listener)
		end)
		check(
			table.concat(heard, ";") == "plain %d;++ found 12 gold;-- ouch;** careful now;@@ @ a b;\n",
			"heard " .. table.concat(heard, ";")
		)
		check(table.concat(formatted, ";") == "++ found %d gold;** careful %s;@@ @ %s %s", "formatted with args only")
		check(logged[1] == "GAME|plain %d" and #logged == 5, "logged under GAME, newLine is not logged")
		check(GLog.update:numListeners() == 0, "listener removed")
	end,
}
