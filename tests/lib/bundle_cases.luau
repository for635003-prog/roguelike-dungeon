-- The port's side of tools/oracle/BundleOracle.java, case for case: the same Bundlable classes
-- (under the oracle's Java names), the same bundle built through the port's Bundle, and the same
-- listing of what every getter returns, so tests/spec/bundle.spec.luau can compare it line by
-- line with the original's. Also writes the files the oracle reads back (tools/oracle/bundle_port).
local L = require("./load")
local J = L.shared("J")
local Class = J.Class
local Bundle = J.Bundle
local Long = J.Long
local Jm = J.Jm
local JArray = J.JArray

local M = {}

-- ---------- reports ----------

-- Game.reportException is faked while a case runs, counting what the port reports.
local reports = 0
local fakeGame = {
	reportException = function(_e)
		reports += 1
	end,
}

function M.withReports(fn: () -> ...any): ...any
	local previous = rawget(J, "Game")
	rawset(J, "Game", fakeGame)
	local result = table.pack(pcall(fn))
	rawset(J, "Game", previous)
	if not result[1] then
		error(result[2], 0)
	end
	return table.unpack(result, 2, result.n)
end

function M.reports(): number
	return reports
end

-- ---------- the oracle's classes ----------

local Kind = J.JEnum.new("BundleOracle$Kind", { "RAT", "SNAKE", "GNOLL" })
M.Kind = Kind

local Thing = Class.new("BundleOracle$Thing")
Class.implements(Thing, J.Bundlable)
M.Thing = Thing

function Thing:init()
	self.hp = 0
	self.name = ""
	self.kind = Kind.RAT
	self.child = nil
	self.parts = Class.make(J.ArrayList)
end

function Thing:storeInBundle(bundle: any)
	bundle:put("hp", self.hp)
	bundle:put("name", self.name)
	bundle:put("kind", self.kind)
	if self.child ~= nil then
		bundle:put("child", self.child)
	end
	bundle:put("parts", self.parts)
end

function Thing:restoreFromBundle(bundle: any)
	self.hp = bundle:getInt("hp")
	self.name = bundle:getString("name")
	self.kind = bundle:getEnum("kind", Kind)
	self.child = bundle:get("child")
	self.parts = Class.make(J.ArrayList)
	for _, b in bundle:getCollection("parts") do
		self.parts:add(b)
	end
end

local Part = Class.new("BundleOracle$Part", Thing)
M.Part = Part

function Part:init()
	Thing.init(self)
	self.weight = 0
end

function Part:storeInBundle(bundle: any)
	Thing.storeInBundle(self, bundle)
	bundle:put("weight", self.weight)
end

function Part:restoreFromBundle(bundle: any)
	Thing.restoreFromBundle(self, bundle)
	self.weight = bundle:getFloat("weight")
end

-- non-static: skipped when a collection is stored, never made on restore
local Inner = Class.inner(Class.new("BundleOracle$Inner", Thing))
M.Inner = Inner

Bundle.addAlias(Thing, "old.Thing")

local f32 = Jm.f32
local NEG_ZERO = -1 / math.huge

-- A 64-bit long as Long.box, from its decimal text.
local function long64(s: string): any
	return Long.box(Long.parse(s))
end

local ESC = 'quote" back\\ slash/ </tag> tab\t nl\n cr\r ff\f bs\b nul\0 bell\7'
	.. " del\127 c1\u{85} nbsp\u{a0} ls\u{2028} euro\u{20ac} emoji\u{1F600} cyr\u{43a}\u{440}\u{44b}\u{441}\u{430}"

local function thing(hp: number, name: string, kind: any): any
	local t = Class.make(Thing)
	t.hp, t.name, t.kind = hp, name, kind
	return t
end

local function part(hp: number, name: string, weight: number): any
	local p = Class.make(Part)
	p.hp, p.name, p.weight = hp, name, weight
	return p
end

local function inner(hp: number): any
	local i = Class.make(Inner)
	i.hp = hp
	return i
end

-- Values that the port writes as the original does, character for character. Where the oracle
-- has a float literal (0.1f), most cases here pass the double (0.1), as a caller that computes a
-- float field in doubles does: put rounds it to float as Java's put(String, float) does.
function M.nested(): any
	local n = Class.make(Bundle)
	n:put("a", 1)
	n:put("b", "two")
	n:put("c", f32(0.25))
	n:put("d", true)
	n:put("e", JArray.of(1, 2, 3))
	local f = Class.make(Bundle)
	f:put("x", -5)
	n:put("f", f)
	local g = thing(5, "g", Kind.SNAKE)
	g.child = part(6, "gc", 1.5)
	g.parts:add(part(7, "gp", 0.1))
	n:put("g", g)
	n:put("h", JArray.of(0.5, 0.1, -1.0e-5))
	n:put("i", Kind.RAT)
	n:put("j", Thing)
	n:put("k", JArray.of("p", "q"))
	n:put("l", JArray.of(false))
	n:put("m", "</script>\u{e9}\u{2028}")
	return n
end

function M.build(): any
	local b = Class.make(Bundle)
	b:put("bool_t", true)
	b:put("bool_f", false)
	b:put("int_0", 0)
	b:put("int_neg", -17)
	b:put("int_max", 2147483647)
	b:put("int_min", -2147483648)
	-- longs as boxes (one that fits 2^53 among them), as a plain number and as halves
	b:put("long_small", long64("42"))
	b:put("long_mid", 5429503678976)
	b:put("long_big", long64("8123456789012345678"))
	b:put("long_min", long64("-9223372036854775808"))
	b:put("long_max", long64("9223372036854775807"))
	b:put("long_neg", Long.parse("-6917529027641081856"))
	b:put("float_tenth", 0.1)
	b:put("float_half", 0.5)
	b:put("float_int", 3)
	b:put("float_big", 1.0e7)
	b:put("float_small", 1.0e-5)
	b:put("float_negzero", NEG_ZERO)
	b:put("float_neg", -2.75)
	b:put("float_max", Jm.FLOAT_MAX)
	b:put("float_nan", 0 / 0)
	b:put("float_inf", math.huge)
	b:put("str", "rat")
	b:put("str_empty", "")
	b:put("str_esc", ESC)
	b:put("cls", Thing)
	b:put("cls_nested", Part)
	b:put("cls_iface", J.Bundlable)
	b:put("enum", Kind.SNAKE)
	b:put("enum_bad", "DRAGON")
	b:put("ints", JArray.of(3, -1, 0, 2147483647, -2147483648))
	b:put("ints_empty", JArray.new(0))
	b:put("longs", JArray.of(0, -1, 5429503678976, -4503599627370496))
	b:put(
		"longs_big",
		JArray.of(
			long64("-9223372036854775808"),
			long64("-8123456789012345677"),
			long64("9223372036854775807"),
			long64("7"),
			long64("9007199254740993")
		)
	)
	b:put("floats", JArray.of(0.1, -2.5, 3, f32(1.0e-5), 1.0e7))
	b:put("floats_nan", JArray.of(1, 0 / 0))
	b:put("bools", JArray.of(true, false, true))
	b:put("strs", JArray.of("a", "", "\u{e9}"))
	b:put("strs_null", JArray.of("a", nil))
	b:put("classes", JArray.of(Thing, Part))
	b:put("nested", M.nested())

	local t = thing(12, "Goo \u{e9}", Kind.GNOLL)
	t.child = part(3, "slime", 0.75)
	local p = part(1, "p1", 2.5)
	p.child = thing(9, "", Kind.RAT)
	t.parts:add(p)
	t.parts:add(nil)
	t.parts:add(inner(5))
	t.parts:add(thing(2, "x", Kind.SNAKE))
	b:put("thing", t)

	local things = Class.make(J.ArrayList)
	things:add(thing(4, "four", Kind.RAT))
	things:add(inner(6))
	things:add(part(8, "eight", 0.125))
	b:put("things", things)

	b:put("inner", inner(11))

	local ghost = Class.make(Bundle)
	ghost:put("__className", "BundleOracle$Missing")
	ghost:put("hp", 1)
	b:put("ghost", ghost)

	local aliased = Class.make(Bundle)
	aliased:put("__className", "old.Thing")
	aliased:put("hp", 7)
	b:put("aliased", aliased)
	return b
end

-- ---------- the listing ----------

local out: { string } = {}

local function row(name: string, f: () -> string)
	local before = reports
	local v = f()
	local n = reports - before
	table.insert(out, name .. " " .. v .. (if n > 0 then " !" .. n else ""))
end

-- a string as UTF-16 code units, printable ASCII kept, the rest as \uXXXX (BundleOracle.esc)
local function esc(s: string?): string
	if s == nil then
		return "null"
	end
	local parts = { '"' }
	local function unit(u: number)
		if u >= 0x20 and u < 0x7f and u ~= 92 and u ~= 34 then
			table.insert(parts, string.char(u))
		else
			table.insert(parts, string.format("\\u%04x", u))
		end
	end
	for _, cp in utf8.codes(s) do
		if cp >= 0x10000 then
			cp -= 0x10000
			unit(0xD800 + cp // 1024)
			unit(0xDC00 + cp % 1024)
		else
			unit(cp)
		end
	end
	table.insert(parts, '"')
	return table.concat(parts)
end
M.esc = esc

-- Float.floatToIntBits, NaN canonical
local function fbits(f: number): string
	if f ~= f then
		return "7fc00000"
	end
	return string.format("%08x", (string.unpack("<I4", string.pack("<f", f))))
end

local function cls(c: any): string
	return if c == nil then "null" else Class.name(c)
end

local function thingString(o: any): string
	if o == nil then
		return "null"
	end
	local s = "{" .. Class.name(Class.of(o) :: any)
	s ..= " hp=" .. string.format("%d", o.hp) .. " name=" .. esc(o.name) .. " kind=" .. o.kind:name()
	if Class.isA(o, Part) then
		s ..= " weight=" .. fbits(o.weight)
	end
	s ..= " child=" .. thingString(o.child) .. " parts=["
	local items = {}
	for _, x in o.parts do
		table.insert(items, thingString(x))
	end
	return s .. table.concat(items, ",") .. "]}"
end

local function list(a: any, each: (any) -> string): string
	if a == nil then
		return "null"
	end
	local items = {}
	for i = 0, a.length - 1 do
		items[i + 1] = each(a[i])
	end
	return "[" .. table.concat(items, ",") .. "]"
end

local function int(x: number): string
	return string.format("%d", x)
end

local function ints(a: any): string
	return list(a, int)
end
local function floats(a: any): string
	return list(a, fbits)
end
local function bools(a: any): string
	return list(a, tostring)
end
local function strs(a: any): string
	return list(a, esc)
end
local function classes(a: any): string
	return list(a, cls)
end
local function bundles(a: any): string
	return list(a, function(b)
		return esc(b:getString("__className"))
	end)
end
local function coll(c: any): string
	local items = {}
	for _, o in c do
		table.insert(items, thingString(o))
	end
	return "[" .. table.concat(items, ",") .. "]"
end
local function long(b: any, k: string): string
	return Long.toString(Long.unbox(b:getBoxedLong(k)))
end
local function longs(a: any): string
	return list(a, function(x)
		return Long.toString(Long.unbox(x))
	end)
end

local BOOLS = { "bool_t", "bool_f" }
local INTS = { "int_0", "int_neg", "int_max", "int_min" }
local LONGS = { "long_small", "long_mid", "long_big", "long_min", "long_max", "long_neg" }
local FLOATS = {
	"float_tenth",
	"float_half",
	"float_int",
	"float_big",
	"float_small",
	"float_negzero",
	"float_neg",
	"float_max",
	"float_nan",
	"float_inf",
}
local STRS = { "str", "str_empty", "str_esc" }
local CLASSES = { "cls", "cls_nested", "cls_iface", "str" }

-- BundleOracle.dump
function M.dump(b: any): { string }
	return M.withReports(function()
		out = {}
		row("keys", function()
			return b:getKeys():toString()
		end)
		for _, k in BOOLS do
			row(k .. " bool", function()
				return tostring(b:getBoolean(k))
			end)
		end
		for _, k in INTS do
			row(k .. " int", function()
				return int(b:getInt(k))
			end)
		end
		for _, k in LONGS do
			row(k .. " long", function()
				return long(b, k)
			end)
		end
		for _, k in FLOATS do
			row(k .. " float", function()
				return fbits(b:getFloat(k))
			end)
		end
		for _, k in FLOATS do
			row(k .. " has", function()
				return tostring(b:contains(k))
			end)
		end
		for _, k in STRS do
			row(k .. " str", function()
				return esc(b:getString(k))
			end)
		end
		for _, k in CLASSES do
			row(k .. " class", function()
				return cls(b:getClass(k))
			end)
		end
		row("enum enum", function()
			return b:getEnum("enum", Kind):name()
		end)
		row("enum_bad enum", function()
			return b:getEnum("enum_bad", Kind):name()
		end)
		row("str enum", function()
			return b:getEnum("str", Kind):name()
		end)
		row("ints ints", function()
			return ints(b:getIntArray("ints"))
		end)
		row("ints_empty ints", function()
			return ints(b:getIntArray("ints_empty"))
		end)
		row("longs longs", function()
			return ints(b:getLongArray("longs"))
		end)
		row("longs_big longs", function()
			return longs(b:getBoxedLongArray("longs_big"))
		end)
		row("floats floats", function()
			return floats(b:getFloatArray("floats"))
		end)
		row("floats_nan has", function()
			return tostring(b:contains("floats_nan"))
		end)
		row("bools bools", function()
			return bools(b:getBooleanArray("bools"))
		end)
		row("strs strs", function()
			return strs(b:getStringArray("strs"))
		end)
		row("strs_null strs", function()
			return strs(b:getStringArray("strs_null"))
		end)
		row("classes classes", function()
			return classes(b:getClassArray("classes"))
		end)
		row("strs classes", function()
			return classes(b:getClassArray("strs"))
		end)
		-- one type read as another
		row("float_neg int", function()
			return int(b:getInt("float_neg"))
		end)
		row("float_neg long", function()
			return long(b, "float_neg")
		end)
		row("int_neg float", function()
			return fbits(b:getFloat("int_neg"))
		end)
		row("int_neg str", function()
			return esc(b:getString("int_neg"))
		end)
		row("bool_t str", function()
			return esc(b:getString("bool_t"))
		end)
		row("float_half str", function()
			return esc(b:getString("float_half"))
		end)
		row("float_neg str", function()
			return esc(b:getString("float_neg"))
		end)
		row("str bool", function()
			return tostring(b:getBoolean("str"))
		end)
		row("str int", function()
			return int(b:getInt("str"))
		end)
		row("enum int", function()
			return int(b:getInt("enum"))
		end)
		row("ints str", function()
			return esc(b:getString("ints"))
		end)
		row("floats ints", function()
			return ints(b:getIntArray("floats"))
		end)
		row("ints strs", function()
			return strs(b:getStringArray("ints"))
		end)
		row("strs bools", function()
			return bools(b:getBooleanArray("strs"))
		end)
		row("ints coll", function()
			return coll(b:getCollection("ints"))
		end)
		row("ints bundles", function()
			return bundles(b:getBundleArray("ints"))
		end)
		row("int_0 bundle", function()
			return tostring(b:getBundle("int_0"):isNull())
		end)
		row("str obj", function()
			return thingString(b:get("str"))
		end)
		row("nested obj", function()
			return thingString(b:get("nested"))
		end)
		-- nested bundles and objects
		local n = b:getBundle("nested")
		row("nested keys", function()
			return n:getKeys():toString()
		end)
		row("nested text", function()
			return n:toString()
		end)
		row("nested.f.x int", function()
			return int(n:getBundle("f"):getInt("x"))
		end)
		row("nested.g obj", function()
			return thingString(n:get("g"))
		end)
		row("nested.h floats", function()
			return floats(n:getFloatArray("h"))
		end)
		row("nested.j class", function()
			return cls(n:getClass("j"))
		end)
		row("nested.m str", function()
			return esc(n:getString("m"))
		end)
		row("nested str", function()
			return esc(b:getString("nested"))
		end)
		row("thing obj", function()
			return thingString(b:get("thing"))
		end)
		row("things coll", function()
			return coll(b:getCollection("things"))
		end)
		row("things bundles", function()
			return bundles(b:getBundleArray("things"))
		end)
		row("inner obj", function()
			return thingString(b:get("inner"))
		end)
		row("ghost obj", function()
			return thingString(b:get("ghost"))
		end)
		row("aliased obj", function()
			return thingString(b:get("aliased"))
		end)
		-- missing keys
		row("missing bool", function()
			return tostring(b:getBoolean("missing"))
		end)
		row("missing int", function()
			return int(b:getInt("missing"))
		end)
		row("missing long", function()
			return long(b, "missing")
		end)
		row("missing float", function()
			return fbits(b:getFloat("missing"))
		end)
		row("missing str", function()
			return esc(b:getString("missing"))
		end)
		row("missing class", function()
			return cls(b:getClass("missing"))
		end)
		row("missing has", function()
			return tostring(b:contains("missing"))
		end)
		row("missing bundle", function()
			return tostring(b:getBundle("missing"):isNull())
		end)
		row("missing obj", function()
			return thingString(b:get("missing"))
		end)
		row("missing enum", function()
			return b:getEnum("missing", Kind):name()
		end)
		row("missing ints", function()
			return ints(b:getIntArray("missing"))
		end)
		row("missing longs", function()
			return ints(b:getLongArray("missing"))
		end)
		row("missing floats", function()
			return floats(b:getFloatArray("missing"))
		end)
		row("missing bools", function()
			return bools(b:getBooleanArray("missing"))
		end)
		row("missing strs", function()
			return strs(b:getStringArray("missing"))
		end)
		row("missing classes", function()
			return classes(b:getClassArray("missing"))
		end)
		row("missing bundles", function()
			return bundles(b:getBundleArray("missing"))
		end)
		row("missing coll", function()
			return coll(b:getCollection("missing"))
		end)
		return out
	end)
end

-- BundleOracle.dumpAny: every getter on every key of a bundle read from a literal text
function M.dumpAny(b: any): { string }
	return M.withReports(function()
		out = {}
		row("keys", function()
			return b:getKeys():toString()
		end)
		local keys = b:getKeys()
		J.Collections.sort(keys)
		for _, k in keys do
			local e = esc(k)
			row(e .. " int", function()
				return int(b:getInt(k))
			end)
			row(e .. " long", function()
				return long(b, k)
			end)
			row(e .. " float", function()
				return fbits(b:getFloat(k))
			end)
			row(e .. " bool", function()
				return tostring(b:getBoolean(k))
			end)
			row(e .. " has", function()
				return tostring(b:contains(k))
			end)
			row(e .. " str", function()
				return esc(b:getString(k))
			end)
			row(e .. " ints", function()
				return ints(b:getIntArray(k))
			end)
			row(e .. " coll", function()
				return coll(b:getCollection(k))
			end)
		end
		return out
	end)
end

-- BundleOracle.readLiteral: the listing, or the exception's name
function M.readLiteral(text: string): string
	local ok, b = pcall(function()
		return M.withReports(function()
			return Bundle.read(text)
		end)
	end)
	if not ok then
		return string.match(tostring(b), "^(%a+)") :: string
	end
	return table.concat(M.dumpAny(b), "\n")
end

-- ---------- fixtures ----------

-- the oracle's output split into its "== name" sections, in order: { name, lines }
function M.sections(text: string): { { name: string, lines: { string } } }
	local result = {}
	local current = nil
	for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
		line = string.gsub(line, "\r$", "")
		local name = string.match(line, "^== (.*)$")
		if name then
			current = { name = name, lines = {} }
			table.insert(result, current)
		elseif current then
			table.insert(current.lines, line)
		end
	end
	-- the text ends in a newline, which leaves no empty line at the end of the last section
	if current and current.lines[#current.lines] == "" then
		table.remove(current.lines)
	end
	return result
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

function M.base64(s: string): string
	local out64 = {}
	for i = 1, #s, 3 do
		local a, b, c = string.byte(s, i, i + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)
		local chunk = {}
		for k = 3, 0, -1 do
			local v = (n // 64 ^ k) % 64
			table.insert(chunk, string.sub(B64, v + 1, v + 1))
		end
		if c == nil then
			chunk[4] = "="
		end
		if b == nil then
			chunk[3] = "="
		end
		table.insert(out64, table.concat(chunk))
	end
	return table.concat(out64)
end

function M.unbase64(s: string): string
	local map = {}
	for i = 1, #B64 do
		map[string.byte(B64, i)] = i - 1
	end
	s = string.gsub(s, "[^%w%+/]", "")
	local bytes = {}
	local bits, nbits = 0, 0
	for i = 1, #s do
		bits = bits * 64 + map[string.byte(s, i)]
		nbits += 6
		if nbits >= 8 then
			nbits -= 8
			table.insert(bytes, string.char((bits // 2 ^ nbits) % 256))
			bits %= 2 ^ nbits
		end
	end
	return table.concat(bytes)
end

-- the files tools/oracle/bundle_port writes for the oracle to read: the port's bundle as plain
-- text and as gzip
function M.portFiles(): (string, string)
	return M.withReports(function()
		local root = M.build()
		return Bundle.write(root), Bundle.write(root, true)
	end)
end

return M
