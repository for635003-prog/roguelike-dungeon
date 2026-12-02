--!native
-- JSON for the save format, written for this port (docs/DECISIONS.md A6: no code from org.json,
-- whose licence is not GPL-compatible). It offers the part of the JSONObject and JSONArray API
-- that the original's Bundle calls, so Bundle.luau reads like Bundle.java, and gives the results
-- the original's getters give for every value a save holds. tests/spec/bundle.spec.luau checks it
-- against the original running on org.json 20170516.
--
-- Values: strings, numbers, booleans, Json.NULL, Long boxes (java/Long.luau) for integers beyond
-- 2^53, objects and arrays. An object keeps its members in the emulated java.util.HashMap, so its
-- keys iterate, and its text is written, in the order Java's do.
--
-- Json.decode reads strict JSON (RFC 8259): one value with nothing but whitespace around it.
-- - An integer that fits a Java long is exact: a number up to 2^53, a Long box beyond.
-- - "-0" is negative zero, a double, as the original reads it (it writes the float -0 that way).
-- - A number that fits nothing (an integer beyond 64 bits, a decimal beyond the double range) is
--   kept as its text, a string, so nothing is lost; the original keeps it as text too.
-- - A member name given twice is an error. A \u escape of a lone surrogate reads as U+FFFD.
--
-- toString writes what the original writes: integers and Long boxes as digits, other numbers as
-- Java's Double.toString without a trailing ".0" ("0.5", "1.0E7", "-0"), and strings with \b \t \n
-- \f \r \" \\, the other control characters, U+0080-U+009F and U+2000-U+20FF as \uXXXX, and "/"
-- after "<" as "\/".
--
-- Getters convert as the original's do. getInt and getLong take a number (a fraction truncates
-- and saturates, a long narrows to its low bits) or a string Integer.parseInt or Long.parseLong
-- accepts; getDouble a number or a string Double.parseDouble accepts; getBoolean true, false or
-- those words in any case; getString only a string, while optString gives any value's Java
-- toString. A get* that cannot convert throws JSONException; the opt* one gives its default.
--
-- Known differences from the original's org.json, none of them in text a save holds:
-- - Its lenient syntax is refused: unquoted names and values (it reads `{1.0: 5}` with the key
--   "1.0"), single quotes, ';' between members, trailing commas, empty array slots, leading zeros,
--   "+5", hexadecimal, NaN and Infinity, control characters inside a string, and text after the
--   value. A \u escape takes exactly four hex digits (org.json reads "\u+041" as "A").
-- - A whole-numbered double is an integer here, as Luau has one number type. It is written as one
--   ("10000000" where Java writes "1.0E7"; both read back as the same value), optString gives it
--   as one ("3" where Java gives "3.0"), and getInt of one beyond the int range wraps where Java
--   saturates.
-- - getDouble does not parse hexadecimal floats ("0x1p3") given as strings.
--
-- Errors are Java exceptions (docs/PORTING.md section 7): JSONException.

local Class = require(script.Parent.Parent.Class)
local HashMap = require(script.Parent.HashMap)
local Long = require(script.Parent.Long)
local Jm = require(script.Parent.Jm)

local Json = {}

local floor, abs, huge = math.floor, math.abs, math.huge
local byte, sub, find, match, format, gsub =
	string.byte, string.sub, string.find, string.match, string.format, string.gsub
local concat = table.concat
local TWO53 = 2 ^ 53
local TWO63 = 2 ^ 63
local INT_MIN, INT_MAX = -2 ^ 31, 2 ^ 31 - 1

local function fail(message: string): never
	Jm.throw("JSONException", message)
	error("unreachable")
end

-- JSON's null, as opposed to a missing member
local NULL = table.freeze(setmetatable({}, {
	__tostring = function()
		return "null"
	end,
}))
Json.NULL = NULL

local isBox = Long.isBox
local LONG_ZERO = Long.box(0, 0)
local LONG_MAX = Long.box(0x7FFFFFFF, 0xFFFFFFFF)
local LONG_MIN = Long.box(0x80000000, 0)

-- A whole number that Java holds as an int or a long. Beyond 2^53 a number is a double: a long
-- that large is a Long box.
local function isWhole(v: number): boolean
	return v == floor(v) and abs(v) <= TWO53 and not (v == 0 and 1 / v < 0)
end

-- ---------- Java's Double.toString ----------

-- A digit string one more or one less in its last place (no sign; it may get longer).
local function bumpDigits(digits: string, by: number): string
	local d = table.create(#digits)
	for i = 1, #digits do
		d[i] = byte(digits, i) - 48
	end
	local i = #d
	while i >= 1 do
		local v = d[i] + by
		if v >= 0 and v <= 9 then
			d[i] = v
			break
		end
		d[i] = if v < 0 then 9 else 0
		i -= 1
	end
	if i == 0 then
		table.insert(d, 1, 1)
	end
	return (gsub(concat(d), "^0+(%d)", "%1"))
end

-- The shortest digits that read back as a (finite, > 0) and the exponent of the first digit.
-- Java 19+ takes the closest such decimal and, with one digit, also tries two.
local function shortestDigits(a: number): (string, number)
	for p = 1, 17 do
		local s = format("%." .. (p - 1) .. "e", a)
		local mant, e = match(s, "^(%d[%.%d]*)e([-+]%d+)$")
		local digits = gsub(mant :: string, "%.", "")
		local exp = tonumber(e) :: number
		if tonumber(s) == a then
			if p == 1 then
				-- a two-digit decimal closer to a wins (Double.MIN_VALUE prints as 4.9E-324)
				local s2 = format("%.1e", a)
				local m2, e2 = match(s2, "^(%d[%.%d]*)e([-+]%d+)$")
				local d2 = gsub(m2 :: string, "%.", "")
				if tonumber(s2) == a and sub(d2, 2, 2) ~= "0" then
					return d2, tonumber(e2) :: number
				end
			end
			return digits, exp
		end
		-- the nearest p-digit decimal can miss the wider half of a power of two's interval while
		-- a neighbour of it reads back
		for _, by in { -1, 1 } do
			local d = bumpDigits(digits, by)
			if d ~= "0" then
				local ex = exp + (#d - #digits)
				if tonumber(sub(d, 1, 1) .. "." .. sub(d, 2) .. "e" .. ex) == a then
					return (gsub(d, "0+$", "")), ex
				end
			end
		end
	end
	error("unreachable")
end

-- Double.toString(d) as Java 21 prints it.
local function doubleToString(d: number): string
	if d ~= d then
		return "NaN"
	elseif d == huge then
		return "Infinity"
	elseif d == -huge then
		return "-Infinity"
	elseif d == 0 then
		return if 1 / d < 0 then "-0.0" else "0.0"
	end
	local a = abs(d)
	local digits, e = shortestDigits(a)
	local s
	if a >= 1e-3 and a < 1e7 then
		local whole = e + 1
		if whole <= 0 then
			s = "0." .. string.rep("0", -whole) .. digits
		elseif whole >= #digits then
			s = digits .. string.rep("0", whole - #digits) .. ".0"
		else
			s = sub(digits, 1, whole) .. "." .. sub(digits, whole + 1)
		end
	else
		s = sub(digits, 1, 1) .. "." .. (if #digits > 1 then sub(digits, 2) else "0") .. "E" .. e
	end
	return if d < 0 then "-" .. s else s
end
Json.doubleToString = doubleToString

-- A number as the save text holds it: a whole number as digits, any other as Double.toString
-- without its ".0" (only "-0.0" and whole doubles beyond 2^53 can end that way here).
local function formatNumber(v: number): string
	if isWhole(v) then
		return format("%d", v)
	end
	local s = doubleToString(v)
	return if sub(s, -2) == ".0" then sub(s, 1, -3) else s
end
Json.formatNumber = formatNumber

-- ---------- Java's parsers: nil where Java throws NumberFormatException ----------

-- Integer.parseInt(s)
local function parseInt(s: string): number?
	local sign, digits = match(s, "^([+-]?)0*(%d+)$")
	if digits == nil or #digits > 10 then
		return nil
	end
	local n = tonumber(digits) :: number
	if sign == "-" then
		n = -n
	end
	return if n >= INT_MIN and n <= INT_MAX then n + 0 else nil
end

-- Long.parseLong(s) as halves
local function parseLong(s: string): (number?, number?)
	local sign, digits = match(s, "^([+-]?)0*(%d*)$")
	if sign == nil or (digits == "" and not find(s, "0", 1, true)) then
		return nil, nil
	elseif digits == "" then
		return 0, 0
	end
	local limit = if sign == "-" then "9223372036854775808" else "9223372036854775807"
	if #digits > 19 or (#digits == 19 and digits > limit) then
		return nil, nil
	end
	return Long.parse((if sign == "-" then "-" else "") .. digits)
end

-- Double.parseDouble(s): whitespace around it, a sign, NaN, Infinity, and decimals with an
-- exponent and an f/F/d/D suffix
local function parseDouble(text: string): number?
	local s = match(text, "^[%z\1- ]*(.-)[%z\1- ]*$") :: string
	local sign, body = match(s, "^([+-]?)(.*)$")
	local v
	if body == "NaN" then
		return 0 / 0
	elseif body == "Infinity" then
		v = huge
	else
		local num = match(body :: string, "^(%d*%.?%d*[eE][+-]?%d+)[fFdD]?$")
			or match(body :: string, "^(%d*%.?%d*)[fFdD]?$")
		if num == nil or not find(num, "^%.?%d") then
			return nil
		end
		v = tonumber(num)
		if v == nil then
			return nil
		end
	end
	return if sign == "-" then -v else v
end
Json.parseDouble = parseDouble

-- ---------- conversions: what each typed getter makes of a value (nil: it cannot) ----------

local JSONObject = Class.new("org.json.JSONObject")
local JSONArray = Class.new("org.json.JSONArray")
Json.Object = JSONObject
Json.Array = JSONArray

local function isObject(v: any): boolean
	return type(v) == "table" and getmetatable(v) == JSONObject
end

local function isArray(v: any): boolean
	return type(v) == "table" and getmetatable(v) == JSONArray
end

local convert = {}

-- Number.intValue(), or Integer.parseInt of a string
function convert.Int(v: any): number?
	if type(v) == "number" then
		-- a long keeps its low 32 bits; a double truncates toward zero and saturates
		return if isWhole(v) then Jm.i32(v) else Jm.toInt(v) + 0
	elseif type(v) == "string" then
		return parseInt(v)
	elseif isBox(v) then
		return Jm.i32(v.lo)
	end
	return nil
end

-- Number.longValue(), or Long.parseLong of a string: a Long box
function convert.Long(v: any): any
	if type(v) == "number" then
		if v ~= v then
			return LONG_ZERO
		elseif v >= TWO63 then
			return LONG_MAX
		elseif v <= -TWO63 then
			return LONG_MIN
		end
		return Long.box(Long.fromNumber(if v >= 0 then floor(v) else -floor(-v)))
	elseif type(v) == "string" then
		local hi, lo = parseLong(v)
		return if hi == nil then nil else Long.box(hi, lo :: number)
	elseif isBox(v) then
		return v
	end
	return nil
end

-- Number.doubleValue(), or Double.parseDouble of a string
function convert.Double(v: any): number?
	if type(v) == "number" then
		return v
	elseif type(v) == "string" then
		return parseDouble(v)
	elseif isBox(v) then
		return Long.toNumber(v.hi, v.lo)
	end
	return nil
end

-- a boolean, or "true" / "false" in any case
function convert.Boolean(v: any): boolean?
	if type(v) == "boolean" then
		return v
	elseif type(v) == "string" then
		local word = string.lower(v)
		if word == "true" then
			return true
		elseif word == "false" then
			return false
		end
	end
	return nil
end

function convert.String(v: any): string?
	return if type(v) == "string" then v else nil
end

function convert.JSONObject(v: any): any
	return if isObject(v) then v else nil
end

function convert.JSONArray(v: any): any
	return if isArray(v) then v else nil
end

-- What opt<Kind> gives for a member that is missing or does not convert.
local OPT_DEFAULT = { Int = 0, Long = LONG_ZERO, Double = 0 / 0, Boolean = false }

-- Object.toString() of a value
local function javaString(v: any): string
	local t = type(v)
	if t == "string" then
		return v
	elseif t == "number" then
		return if isWhole(v) then format("%d", v) else doubleToString(v)
	elseif t == "boolean" then
		return if v then "true" else "false"
	elseif isBox(v) then
		return Long.toString(v.hi, v.lo)
	end
	return tostring(v) -- null, an object or an array: their text
end

-- A value as it may be stored: nil stays nil, a non-finite number is refused as Java refuses it,
-- and anything that is not JSON is a porting error.
local function admit(v: any): any
	local t = type(v)
	if t == "number" then
		if v ~= v or v == huge or v == -huge then
			fail("a non-finite number cannot be stored: " .. tostring(v))
		end
	elseif not (v == nil or t == "string" or t == "boolean" or v == NULL or isObject(v) or isArray(v) or isBox(v)) then
		error("Json: not a JSON value: " .. tostring(v), 3)
	end
	return v
end

-- ---------- writing ----------

local SHORT_ESCAPE = {
	['"'] = '\\"',
	["\\"] = "\\\\",
	["\b"] = "\\b",
	["\t"] = "\\t",
	["\n"] = "\\n",
	["\f"] = "\\f",
	["\r"] = "\\r",
}

local function escapeAscii(c: string): string
	return SHORT_ESCAPE[c] or format("\\u%04x", byte(c))
end

-- U+0080-U+009F: the two bytes C2 80..C2 9F
local function escapeC1(second: string): string
	return format("\\u%04x", byte(second))
end

-- U+2000-U+20FF: the three bytes E2 80 80..E2 83 BF
local function escapeGeneral(second: string, third: string): string
	return format("\\u%04x", 0x2000 + (byte(second) - 0x80) * 64 + byte(third) - 0x80)
end

-- A string in double quotes, escaped as the original's writer escapes it. In UTF-8 the bytes it
-- looks for start a character wherever they appear, so it works on the bytes.
local function quote(s: string): string
	if not find(s, '[%z\1-\31"\\<\194\226]') then
		return '"' .. s .. '"'
	end
	s = gsub(s, '[%z\1-\31"\\]', escapeAscii)
	s = gsub(s, "</", "<\\/")
	s = gsub(s, "\194([\128-\159])", escapeC1)
	s = gsub(s, "\226([\128-\131])([\128-\191])", escapeGeneral)
	return '"' .. s .. '"'
end
Json.quote = quote

local function write(root: any): string
	local out, n = {}, 0
	local function emit(v: any)
		local t = type(v)
		n += 1
		if t == "string" then
			out[n] = quote(v)
		elseif t == "number" then
			out[n] = formatNumber(v)
		elseif t == "boolean" then
			out[n] = if v then "true" else "false"
		elseif v == NULL then
			out[n] = "null"
		elseif isObject(v) then
			out[n] = "{"
			local first = true
			for key, member in v._members do
				if not first then
					n += 1
					out[n] = ","
				end
				first = false
				n += 1
				out[n] = quote(key) .. ":"
				emit(member)
			end
			n += 1
			out[n] = "}"
		elseif isArray(v) then
			out[n] = "["
			local items = v._items
			for i = 1, v._n do
				if i > 1 then
					n += 1
					out[n] = ","
				end
				emit(items[i])
			end
			n += 1
			out[n] = "]"
		else
			out[n] = Long.toString(v.hi, v.lo)
		end
	end
	emit(root)
	return concat(out)
end

-- ---------- reading ----------

local UNESCAPE = {
	['"'] = '"',
	["\\"] = "\\",
	["/"] = "/",
	b = "\b",
	f = "\f",
	n = "\n",
	r = "\r",
	t = "\t",
}

-- characters a string cannot hold as they are, and the quote and backslash
local STRING_STOP = '[%z\1-\31"\\]'

-- An integer token: exact as a number up to 2^53, a Long box up to 64 bits, its text beyond.
local function integerValue(token: string): any
	if #token <= 15 then
		return tonumber(token) -- 15 digits are exact in a double; "-0" is negative zero
	end
	local hi, lo = parseLong(token)
	if hi == nil then
		return token
	end
	local v = Long.toNumber(hi, lo :: number)
	local h2, l2 = Long.fromNumber(v)
	if h2 == hi and l2 == lo and abs(v) <= TWO53 then
		return v
	end
	return Long.box(hi, lo :: number)
end

-- Json.decode(text): the value the text holds. Throws JSONException for anything else.
function Json.decode(text: string): any
	local pos = 1
	local size = #text

	local function syntax(problem: string)
		fail(format("%s at byte %d of %d", problem, pos, size))
	end

	-- the byte at the next non-whitespace position (nil at the end), with pos there
	local function peek(): number?
		local c = byte(text, pos)
		if c == 32 or c == 10 or c == 13 or c == 9 then
			pos = find(text, "[^ \n\r\t]", pos + 1) or (size + 1)
			c = byte(text, pos)
		end
		return c
	end

	local function readString(): string
		local from = pos + 1
		local stop = find(text, STRING_STOP, from)
		if stop ~= nil and byte(text, stop) == 34 then
			pos = stop + 1
			return sub(text, from, stop - 1)
		end
		local parts, count = {}, 0
		while true do
			if stop == nil then
				pos = size + 1
				syntax("unterminated string")
			end
			count += 1
			parts[count] = sub(text, from, stop - 1)
			local c = byte(text, stop)
			if c == 34 then
				pos = stop + 1
				return concat(parts)
			elseif c ~= 92 then
				pos = stop
				syntax("raw control character in a string")
			end
			local kind = sub(text, stop + 1, stop + 1)
			count += 1
			if kind == "u" then
				local hex = match(text, "^%x%x%x%x", stop + 2)
				if hex == nil then
					pos = stop
					syntax("\\u needs four hex digits")
				end
				local cp = tonumber(hex, 16) :: number
				from = stop + 6
				if cp >= 0xD800 and cp < 0xDC00 then
					local low = match(text, "^\\u([dD][c-fC-F]%x%x)", from)
					if low then
						cp = 0x10000 + (cp - 0xD800) * 1024 + (tonumber(low, 16) :: number) - 0xDC00
						from += 6
					else
						cp = 0xFFFD
					end
				elseif cp >= 0xDC00 and cp < 0xE000 then
					cp = 0xFFFD
				end
				parts[count] = utf8.char(cp)
			else
				local ch = UNESCAPE[kind]
				if ch == nil then
					pos = stop
					syntax("unknown escape \\" .. kind)
				end
				parts[count] = ch
				from = stop + 2
			end
			stop = find(text, STRING_STOP, from)
		end
	end

	local function readNumber(): any
		local first, last = find(text, "^-?%d+", pos)
		if first == nil then
			syntax("not a value")
		end
		local lead = if byte(text, first) == 45 then first + 1 else first
		if byte(text, lead) == 48 and last > lead then
			syntax("a number cannot start with 0")
		end
		local decimal = false
		local _, fraction = find(text, "^%.%d+", last + 1)
		if fraction then
			last, decimal = fraction, true
		end
		local _, exponent = find(text, "^[eE][+-]?%d+", last + 1)
		if exponent then
			last, decimal = exponent, true
		end
		local token = sub(text, first, last)
		pos = last + 1
		if not decimal then
			return integerValue(token)
		end
		local v = tonumber(token) :: number
		return if v == huge or v == -huge then token else v
	end

	local readValue

	local function readObject(): any
		local object = Class.make(JSONObject)
		local members = object._members
		pos += 1
		if peek() == 125 then
			pos += 1
			return object
		end
		while true do
			if peek() ~= 34 then
				syntax("expected a member name")
			end
			local name = readString()
			if peek() ~= 58 then
				syntax("expected ':' after a member name")
			end
			pos += 1
			if members:put(name, readValue()) ~= nil then
				syntax("member name given twice: " .. name)
			end
			local c = peek()
			pos += 1
			if c == 125 then
				return object
			elseif c ~= 44 then
				pos -= 1
				syntax("expected ',' or '}' in an object")
			end
		end
	end

	local function readArray(): any
		local array = Class.make(JSONArray)
		local items, n = array._items, 0
		pos += 1
		if peek() == 93 then
			pos += 1
			return array
		end
		while true do
			n += 1
			items[n] = readValue()
			local c = peek()
			pos += 1
			if c == 93 then
				array._n = n
				return array
			elseif c ~= 44 then
				pos -= 1
				syntax("expected ',' or ']' in an array")
			end
		end
	end

	local function word(w: string, value: any): any
		if sub(text, pos, pos + #w - 1) ~= w then
			syntax("not a value")
		end
		pos += #w
		return value
	end

	readValue = function(): any
		local c = peek()
		if c == 34 then
			return readString()
		elseif c == 123 then
			return readObject()
		elseif c == 91 then
			return readArray()
		elseif c == 116 then
			return word("true", true)
		elseif c == 102 then
			return word("false", false)
		elseif c == 110 then
			return word("null", NULL)
		elseif c == nil then
			syntax("no value")
		end
		return readNumber()
	end

	local value = readValue()
	if peek() ~= nil then
		syntax("text after the value")
	end
	return value
end

-- ---------- JSONObject ----------

function JSONObject:init()
	self._members = Class.make(HashMap)
end

-- put(key, value): nil removes the member
function JSONObject:put(key: string, value: any): any
	if value == nil then
		self._members:remove(key)
	else
		self._members:put(key, admit(value))
	end
	return self
end

-- the value, Json.NULL for null, nil when missing
function JSONObject:opt(key: string): any
	return self._members:get(key)
end

function JSONObject:get(key: string): any
	local v = self._members:get(key)
	if v == nil then
		fail("no member " .. quote(key))
	end
	return v
end

function JSONObject:has(key: string): boolean
	return self._members:containsKey(key)
end

function JSONObject:isNull(key: string): boolean
	local v = self._members:get(key)
	return v == nil or v == NULL
end

function JSONObject:remove(key: string): any
	return self._members:remove(key)
end

function JSONObject:length(): number
	return self._members:size()
end

-- the member names in iteration order (an ArrayList)
function JSONObject:keys(): any
	return self._members:keySet()
end

function JSONObject:toString(): string
	return write(self)
end
JSONObject.__tostring = JSONObject.toString

-- ---------- JSONArray ----------

function JSONArray:init()
	self._items = {}
	self._n = 0
end

-- put(value) appends; put(index, value) sets one, filling any gap with nulls. nil is null.
function JSONArray:put(...: any): any
	local index, value
	if select("#", ...) == 1 then
		index, value = self._n, ...
	else
		index, value = ...
	end
	value = admit(value)
	if index < 0 then
		fail("negative index " .. index)
	end
	local items = self._items
	while self._n < index do
		self._n += 1
		items[self._n] = NULL
	end
	if index == self._n then
		self._n += 1
	end
	items[index + 1] = if value == nil then NULL else value
	return self
end

function JSONArray:length(): number
	return self._n
end

function JSONArray:opt(index: number): any
	return if index >= 0 and index < self._n then self._items[index + 1] else nil
end

function JSONArray:get(index: number): any
	local v = self:opt(index)
	if v == nil then
		fail("no element " .. index)
	end
	return v
end

function JSONArray:isNull(index: number): boolean
	local v = self:opt(index)
	return v == nil or v == NULL
end

function JSONArray:toString(): string
	return write(self)
end
JSONArray.__tostring = JSONArray.toString

-- ---------- typed getters, the same on objects (by key) and arrays (by index) ----------

-- get<Kind>(at) throws when the value is missing or does not convert; opt<Kind>(at, default)
-- gives the default (or OPT_DEFAULT's) instead.
for kind, conversion in convert do
	local function getTyped(self: any, at: any): any
		local v = conversion(self:get(at))
		if v == nil then
			fail(format("%s cannot be read as %s", javaString(at), kind))
		end
		return v
	end
	local function optTyped(self: any, at: any, default: any?): any
		local v = conversion(self:opt(at))
		if v ~= nil then
			return v
		elseif default ~= nil then
			return default
		end
		return OPT_DEFAULT[kind]
	end
	for _, cls in { JSONObject, JSONArray } do
		cls["get" .. kind] = getTyped
		cls["opt" .. kind] = optTyped
	end
end

-- optString(at, default): the value's Java toString; the default ("") when missing or null
local function optString(self: any, at: any, default: string?): string
	local v = self:opt(at)
	if v == nil or v == NULL then
		return default or ""
	end
	return javaString(v)
end
JSONObject.optString = optString
JSONArray.optString = optString

return Json
