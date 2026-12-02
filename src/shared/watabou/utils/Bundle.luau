-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/Bundle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The save format: a JSON object (java/Json.luau, the port's own JSON) with typed getters and one
-- put that takes what Java's put overloads take. A Bundlable is stored as an object whose
-- "__className" is its Java class name and is made again through Class.byName, which loads its
-- module through J. Checked against the compiled original by tests/spec/bundle.spec.luau.
--
-- How Java's static types are told apart, since Luau has one number type (docs/PORTING.md
-- sections 5 and 9):
-- - put(key, n) with a number: a whole number up to 2^53 is an int or a long and is written as
--   digits, as the original writes both; any other number is a float, rounded to float as Java's
--   put(String, float) rounds it.
-- - A long that can hold any 64-bit value is a Long box: put(key, box), or put(key, hi, lo) with
--   the halves Random.Long() gives. Every long is written as digits, as the original's org.json
--   writes it (Json.luau holds one beyond 2^53 as a Long box and reads it back exactly), so getInt
--   of it gives its low 32 bits, as Java's does. Saves the port wrote before quoted a long beyond
--   2^53 as its decimal string; getLong and the long getters still read that form.
-- - getLong(key) gives a number, exact up to 2^53; getBoxedLong(key) a Long box and
--   getLongHalves(key) its halves, exact for every long. getLongArray and getBoxedLongArray are
--   the same for long[].
-- - put(key, nil) removes the key, as Java's put of a null String or Class does (a null Bundlable
--   or Enum stores nothing, which on a new bundle is the same).
-- - An array is a JArray, and its elements pick the overload: numbers and Long boxes (int[],
--   long[], float[]), booleans, strings (String[], which may hold nil) or classes (Class[]). An
--   array of anything else, or of more than one of these, is refused, as Java has no put for it.
-- - A collection is an ArrayList or a HashSet (or their linked kinds) of Bundlables.
--
-- A non-static inner class is marked with Class.inner (docs/PORTING.md section 3). Java skips
-- such objects when it stores a collection and refuses to make one on restore; so does this port.
--
-- Bundle.read takes the file's text and Bundle.write returns it (there are no streams). read
-- decompresses gzip, found by its magic number, as the original does. write gives plain JSON
-- unless asked to compress: our saves stay text (the original gzips by default), and the gzip it
-- writes keeps the data in stored deflate blocks, uncompressed but readable by any gzip reader.
--
-- Game.reportException, called where the original reports a caught exception, is reached through
-- J; until noosa's Game is ported the report is a warning.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Bundle = Class.new("com.watabou.utils.Bundle")

local CLASS_NAME = "__className"

Bundle.DEFAULT_KEY = "key"

local aliases: { [string]: string } = {}

local floor, abs = math.floor, math.abs
local TWO53 = 2 ^ 53

local function reportException(e: any)
	local ok, Game = pcall(function()
		return J.Game
	end)
	if ok and Game and Game.reportException then
		Game.reportException(e)
	else
		warn(tostring(e))
	end
end

-- Runs f(...), catching JSONException as Java's `catch (JSONException e)` does; any other error
-- goes on up.
local function tryJson(f: (...any) -> ...any, ...: any): (boolean, any)
	local ok, result = pcall(f, ...)
	if not ok and not J.Jm.catches(result, "JSONException") then
		error(result, 0)
	end
	return ok, result
end

-- Reflection.forName: the class, or nil (reported) when there is none
local function forName(name: string): any
	local cl = Class.byName(name)
	if cl == nil then
		reportException("ReflectionException: Class not found: " .. name)
	end
	return cl
end

-- Reflection.newInstance: an object made with the no-argument init, or nil (reported)
local function newInstance(cl: any): any
	if rawget(cl, "__isInterface") then
		reportException("ReflectionException: Could not instantiate instance of class: " .. Class.name(cl))
		return nil
	end
	local ok, object = pcall(Class.make, cl)
	if not ok then
		reportException(object)
		return nil
	end
	return object
end

-- Reflection.isMemberClass(cl) && !Reflection.isStatic(cl): a class marked with Class.inner
local function isInner(cl: any): boolean
	return rawget(cl, "__isInner") == true
end

-- Class.toString(): what the original writes for a Class value
local function classToString(cl: any): string
	return (if rawget(cl, "__isInterface") then "interface " else "class ") .. Class.name(cl)
end

-- ---------- construction ----------

-- new Bundle(), and the original's private Bundle(JSONObject data), whose data may be null
function Bundle:init(...: any)
	if select("#", ...) == 0 then
		self.data = Class.make(J.Json.Object)
	else
		self.data = (...)
	end
end

function Bundle:toString(): string
	return self.data:toString()
end
Bundle.__tostring = function(self)
	return self:toString()
end

function Bundle:isNull(): boolean
	return self.data == nil
end

function Bundle:contains(key: string): boolean
	return not self:isNull() and not self.data:isNull(key)
end

function Bundle:remove(key: string): boolean
	return self.data:remove(key) ~= nil
end

-- JSONObject.keyset() doesn't exist on Android/iOS
function Bundle:getKeys(): any
	local keys = self.data:keys()
	local result = Class.make(J.ArrayList)
	for _, k in keys do
		result:add(k)
	end
	return result
end

-- ---------- getters ----------

function Bundle:getBoolean(key: string): boolean
	return self.data:optBoolean(key)
end

function Bundle:getInt(key: string): number
	return self.data:optInt(key)
end

-- getLong(key) as a number, exact up to 2^53 (Dungeon.seed, times)
function Bundle:getLong(key: string): number
	return J.Long.toNumber(J.Long.unbox(self.data:optLong(key)))
end

-- getLong(key) as a Long box, exact for every long (set ids, generator seeds)
function Bundle:getBoxedLong(key: string): any
	return self.data:optLong(key)
end

-- getLong(key) as halves (hi, lo), exact for every long
function Bundle:getLongHalves(key: string): (number, number)
	return J.Long.unbox(self.data:optLong(key))
end

function Bundle:getFloat(key: string): number
	return J.Jm.f32(self.data:optDouble(key, 0.0))
end

function Bundle:getString(key: string): string
	return self.data:optString(key)
end

function Bundle:getClass(key: string): any
	local clName = string.gsub(self:getString(key), "class ", "")
	if clName ~= "" then
		if aliases[clName] ~= nil then
			clName = aliases[clName]
		end

		return forName(clName)
	end
	return nil
end

function Bundle:getBundle(key: string): any
	return Class.make(Bundle, self.data:optJSONObject(key))
end

-- the original's private get(): the Bundlable this bundle holds
local function getBundlable(self: any): any
	if self.data == nil then
		return nil
	end

	local clName = self:getString(CLASS_NAME)
	if aliases[clName] ~= nil then
		clName = aliases[clName]
	end

	local cl = forName(clName)
	--Skip none-static inner classes as they can't be instantiated through bundle restoring
	--Classes which make use of none-static inner classes must manage instantiation manually
	if cl ~= nil and not isInner(cl) then
		local object = newInstance(cl)
		if object ~= nil then
			object:restoreFromBundle(self)
			return object
		end
	end

	return nil
end

function Bundle:get(key: string): any
	return getBundlable(self:getBundle(key))
end

-- getEnum(key, enumClass): the constant named there, or the first one (reported)
function Bundle:getEnum(key: string, enumClass: any): any
	local ok, name = tryJson(self.data.getString, self.data, key)
	if not ok then
		reportException(name)
		return enumClass.values()[0]
	end
	local value = enumClass.byName(name)
	if value == nil then
		reportException("IllegalArgumentException: No enum constant " .. Class.name(enumClass) .. "." .. name)
		return enumClass.values()[0]
	end
	return value
end

-- Reads an array element by element; nil (reported) if the key holds no array or an element
-- does not convert, as the original's catch (JSONException) does.
local function readArray(self: any, key: string, element: (any, number) -> any): any
	local ok, result = tryJson(function()
		local array = self.data:getJSONArray(key)
		local length = array:length()
		local values = J.JArray.new(length)
		for i = 0, length - 1 do
			values[i] = element(array, i)
		end
		return values
	end)
	if not ok then
		reportException(result)
		return nil
	end
	return result
end

function Bundle:getIntArray(key: string): any
	return readArray(self, key, function(array, i)
		return array:getInt(i)
	end)
end

-- getLongArray(key): the longs as numbers, exact up to 2^53 (dates)
function Bundle:getLongArray(key: string): any
	return readArray(self, key, function(array, i)
		return J.Long.toNumber(J.Long.unbox(array:getLong(i)))
	end)
end

-- getLongArray(key): the longs as Long boxes, exact for every long (set ids)
function Bundle:getBoxedLongArray(key: string): any
	return readArray(self, key, function(array, i)
		return array:getLong(i)
	end)
end

function Bundle:getFloatArray(key: string): any
	return readArray(self, key, function(array, i)
		return J.Jm.f32(array:optDouble(i, 0.0))
	end)
end

function Bundle:getBooleanArray(key: string): any
	return readArray(self, key, function(array, i)
		return array:getBoolean(i)
	end)
end

function Bundle:getStringArray(key: string): any
	return readArray(self, key, function(array, i)
		return array:getString(i)
	end)
end

function Bundle:getClassArray(key: string): any
	return readArray(self, key, function(array, i)
		local clName = string.gsub(array:getString(i), "class ", "")
		if aliases[clName] ~= nil then
			clName = aliases[clName]
		end
		return forName(clName)
	end)
end

-- getBundleArray() and getBundleArray(key)
function Bundle:getBundleArray(key: string?): any
	return readArray(self, key or Bundle.DEFAULT_KEY, function(array, i)
		return Class.make(Bundle, array:getJSONObject(i))
	end)
end

function Bundle:getCollection(key: string): any
	local list = Class.make(J.ArrayList)

	local ok, array = tryJson(self.data.getJSONArray, self.data, key)
	if not ok then
		reportException(array)
		return list
	end
	for i = 0, array:length() - 1 do
		local okObj, object = tryJson(array.getJSONObject, array, i)
		if not okObj then
			reportException(object)
			return list
		end
		local O = getBundlable(Class.make(Bundle, object))
		if O ~= nil then
			list:add(O)
		end
	end

	return list
end

-- ---------- put ----------

-- A number as the overload Java would pick takes it (see the header): a whole number up to 2^53
-- (an int or a long) as it is, anything else as a float.
local function encodeNumber(v: number): number
	if v == floor(v) and abs(v) <= TWO53 and not (v == 0 and 1 / v < 0) then
		return v
	end
	return J.Jm.f32(v)
end

-- A long given as halves: a number when it fits 2^53, else a Long box, which Json writes as
-- digits (see the header).
local function encodeLong(hi: number, lo: number): any
	local Long = J.Long
	local n = Long.toNumber(hi, lo)
	local h2, l2 = Long.fromNumber(n)
	if h2 == hi and l2 == lo and abs(n) <= TWO53 then
		return n
	end
	return Long.box(hi, lo)
end

local function isClass(v: any): boolean
	return rawget(v, "__fullName") ~= nil
end

local function isLongBox(v: any): boolean
	return getmetatable(v) == nil and J.Long.isBox(v)
end

-- What an array element says about the array's Java type: "number" (int[], long[] or float[]),
-- "boolean", "string", "class", nil for nil, or "other" when no overload takes it.
local function elementKind(x: any): string?
	local t = type(x)
	if x == nil then
		return nil
	elseif t == "number" or t == "boolean" or t == "string" then
		return t
	elseif t == "table" and isClass(x) then
		return "class"
	elseif t == "table" and isLongBox(x) then
		return "number"
	end
	return "other"
end

local function putArray(self: any, key: string, array: any)
	-- Java picks the overload by the array's static type; here its elements tell
	local kind = nil
	for i = 0, array.length - 1 do
		local k = elementKind(array[i])
		if k == "other" then
			error(string.format("Bundle.put: no overload takes an array of %s (under %s)", tostring(array[i]), key), 3)
		elseif k ~= nil and kind ~= nil and k ~= kind then
			error(
				string.format("Bundle.put: no overload takes an array of both %ss and %ss (under %s)", kind, k, key),
				3
			)
		elseif k ~= nil then
			kind = k
		end
	end
	for i = 0, array.length - 1 do
		if array[i] == nil and kind ~= "string" and kind ~= nil then
			error(string.format("Bundle.put: element %d of the array under %s is nil", i, key), 3)
		end
	end
	local ok, err = tryJson(function()
		local jsonArray = Class.make(J.Json.Array)
		for i = 0, array.length - 1 do
			local x = array[i]
			if kind == "class" then
				jsonArray:put(i, Class.name(x))
			elseif type(x) == "number" then
				jsonArray:put(i, encodeNumber(x))
			elseif kind == "number" then
				jsonArray:put(i, encodeLong(J.Long.unbox(x)))
			else
				jsonArray:put(i, x)
			end
		end
		self.data:put(key, jsonArray)
	end)
	if not ok then
		reportException(err)
	end
end

local function putBundlable(self: any, key: string, object: any)
	local ok, err = tryJson(function()
		local bundle = Class.make(Bundle)
		bundle:put(CLASS_NAME, Class.name(Class.of(object) :: any))
		object:storeInBundle(bundle)
		self.data:put(key, bundle.data)
	end)
	if not ok then
		reportException(err)
	end
end

local function putCollection(self: any, key: string, collection: any)
	local array = Class.make(J.Json.Array)
	for _, object in collection do
		--Skip none-static inner classes as they can't be instantiated through bundle restoring
		--Classes which make use of none-static inner classes must manage instantiation manually
		if object ~= nil then
			local cl = Class.of(object) :: any
			if not isInner(cl) then
				local bundle = Class.make(Bundle)
				bundle:put(CLASS_NAME, Class.name(cl))
				object:storeInBundle(bundle)
				array:put(bundle.data)
			end
		end
	end
	local ok, err = tryJson(self.data.put, self.data, key, array)
	if not ok then
		reportException(err)
	end
end

-- data.put(key, value) inside the original's try { } catch (JSONException e) { report }
local function putValue(self: any, key: string, value: any)
	local ok, err = tryJson(self.data.put, self.data, key, value)
	if not ok then
		reportException(err)
	end
end

-- put(key, value) for every value type of the original's overloads; put(key, hi, lo) for a long
-- given as halves.
function Bundle:put(key: string, value: any, lo: number?)
	local t = type(value)
	if lo ~= nil then
		putValue(self, key, encodeLong(value, lo))
	elseif value == nil then
		self.data:put(key, nil)
	elseif t == "boolean" or t == "string" then
		putValue(self, key, value)
	elseif t == "number" then
		putValue(self, key, encodeNumber(value))
	elseif t == "table" then
		local mt = getmetatable(value)
		if mt == Bundle then
			putValue(self, key, value.data)
		elseif isClass(value) then
			putValue(self, key, classToString(value))
		elseif type(mt) == "table" and rawget(mt, "__isEnum") then
			putValue(self, key, value:name())
		elseif J.JArray.isArray(value) then
			putArray(self, key, value)
		elseif Class.isA(value, J.Bundlable) then
			putBundlable(self, key, value)
		elseif Class.isA(value, J.ArrayList) or Class.isA(value, J.HashSet) then
			putCollection(self, key, value)
		elseif isLongBox(value) then
			putValue(self, key, encodeLong(J.Long.unbox(value)))
		else
			error("Bundle.put: no overload takes " .. tostring(value) .. " (under " .. key .. ")", 2)
		end
	else
		error("Bundle.put: no overload takes a " .. t .. " (under " .. key .. ")", 2)
	end
end

-- ---------- gzip (java.util.zip's GZIP streams, for read and write) ----------

local band, bor, bxor, rshift, lshift = bit32.band, bit32.bor, bit32.bxor, bit32.rshift, bit32.lshift

local crcTable: { number }? = nil
local function crc32(data: buffer, from: number, len: number): number
	local tbl = crcTable
	if tbl == nil then
		local t = table.create(256)
		for n = 0, 255 do
			local c = n
			for _ = 1, 8 do
				c = if band(c, 1) == 1 then bxor(0xEDB88320, rshift(c, 1)) else rshift(c, 1)
			end
			t[n + 1] = c
		end
		crcTable = t
		tbl = t
	end
	local c = 0xFFFFFFFF
	for i = from, from + len - 1 do
		c = bxor((tbl :: { number })[band(bxor(c, buffer.readu8(data, i)), 0xFF) + 1], rshift(c, 8))
	end
	return bxor(c, 0xFFFFFFFF)
end

local LBASE = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131 }
table.move({ 163, 195, 227, 258 }, 1, 4, #LBASE + 1, LBASE)
local LEXT = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
local DBASE = { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049 }
table.move({ 3073, 4097, 6145, 8193, 12289, 16385, 24577 }, 1, 7, #DBASE + 1, DBASE)
local DEXT = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 }
local CLORDER = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }

local function zipError(msg: string)
	error("ZipException: " .. msg, 0)
end

-- canonical Huffman code from code lengths [0..n-1]: counts per length and symbols in code order
local function huffman(lengths: { [number]: number }, n: number): any
	local counts = table.create(16, 0)
	for i = 0, n - 1 do
		local l = lengths[i]
		counts[l + 1] += 1
	end
	counts[1] = 0
	-- offs[len]: where the codes of that length start among the symbols (0-based)
	local offs = table.create(16, 0)
	for len = 1, 15 do
		offs[len + 1] = offs[len] + counts[len + 1]
	end
	local symbols = table.create(n, 0)
	for i = 0, n - 1 do
		local l = lengths[i]
		if l ~= 0 then
			offs[l] += 1
			symbols[offs[l]] = i
		end
	end
	return { counts = counts, symbols = symbols }
end

-- inflates the raw deflate stream at byte `pos` of `src`; returns the bytes and the position after
local function inflate(src: buffer, pos: number): (buffer, number, number)
	local srcLen = buffer.len(src)
	local bitbuf, bitcnt = 0, 0
	local out = buffer.create(math.max(1024, srcLen * 4))
	local outLen = 0

	local function bits(n: number): number
		while bitcnt < n do
			if pos >= srcLen then
				zipError("Unexpected end of ZLIB input stream")
			end
			bitbuf = bor(bitbuf, lshift(buffer.readu8(src, pos), bitcnt))
			pos += 1
			bitcnt += 8
		end
		local v = band(bitbuf, lshift(1, n) - 1)
		bitbuf = rshift(bitbuf, n)
		bitcnt -= n
		return v
	end

	local function emit(b: number)
		if outLen >= buffer.len(out) then
			local bigger = buffer.create(buffer.len(out) * 2)
			buffer.copy(bigger, 0, out, 0, outLen)
			out = bigger
		end
		buffer.writeu8(out, outLen, b)
		outLen += 1
	end

	local function decode(h: any): number
		local code, first, index = 0, 0, 0
		local counts, symbols = h.counts, h.symbols
		for len = 1, 15 do
			code = bor(code, bits(1))
			local count = counts[len + 1]
			if code - count < first then
				return symbols[index + (code - first) + 1]
			end
			index += count
			first = (first + count) * 2
			code *= 2
		end
		zipError("invalid code")
		return 0
	end

	local function codes(lencode: any, distcode: any)
		while true do
			local sym = decode(lencode)
			if sym < 256 then
				emit(sym)
			elseif sym == 256 then
				return
			else
				sym -= 257
				if sym >= 29 then
					zipError("invalid literal/length code")
				end
				local len = LBASE[sym + 1] + bits(LEXT[sym + 1])
				local dsym = decode(distcode)
				if dsym >= 30 then
					zipError("invalid distance code")
				end
				local dist = DBASE[dsym + 1] + bits(DEXT[dsym + 1])
				if dist > outLen then
					zipError("invalid distance too far back")
				end
				for _ = 1, len do
					emit(buffer.readu8(out, outLen - dist))
				end
			end
		end
	end

	local fixedLen, fixedDist = nil, nil
	repeat
		local last = bits(1)
		local btype = bits(2)
		if btype == 0 then
			-- stored: the rest of this byte is padding
			bitbuf, bitcnt = 0, 0
			if pos + 4 > srcLen then
				zipError("Unexpected end of ZLIB input stream")
			end
			local len = buffer.readu16(src, pos)
			local nlen = buffer.readu16(src, pos + 2)
			pos += 4
			if bxor(len, 0xFFFF) ~= nlen then
				zipError("invalid stored block lengths")
			end
			if pos + len > srcLen then
				zipError("Unexpected end of ZLIB input stream")
			end
			for i = 0, len - 1 do
				emit(buffer.readu8(src, pos + i))
			end
			pos += len
		elseif btype == 1 then
			if fixedLen == nil then
				local l = {}
				for i = 0, 287 do
					l[i] = if i < 144 then 8 elseif i < 256 then 9 elseif i < 280 then 7 else 8
				end
				fixedLen = huffman(l, 288)
				local d = {}
				for i = 0, 29 do
					d[i] = 5
				end
				fixedDist = huffman(d, 30)
			end
			codes(fixedLen, fixedDist)
		elseif btype == 2 then
			local nlen = bits(5) + 257
			local ndist = bits(5) + 1
			local ncode = bits(4) + 4
			local lengths = {}
			for i = 0, 18 do
				lengths[i] = 0
			end
			for i = 1, ncode do
				lengths[CLORDER[i]] = bits(3)
			end
			local lencode = huffman(lengths, 19)
			local all = {}
			local index = 0
			while index < nlen + ndist do
				local sym = decode(lencode)
				if sym < 16 then
					all[index] = sym
					index += 1
				else
					local len, rep = 0, 0
					if sym == 16 then
						if index == 0 then
							zipError("invalid bit length repeat")
						end
						len = all[index - 1]
						rep = 3 + bits(2)
					elseif sym == 17 then
						rep = 3 + bits(3)
					else
						rep = 11 + bits(7)
					end
					if index + rep > nlen + ndist then
						zipError("invalid bit length repeat")
					end
					for _ = 1, rep do
						all[index] = len
						index += 1
					end
				end
			end
			local litLengths, distLengths = {}, {}
			for i = 0, nlen - 1 do
				litLengths[i] = all[i]
			end
			for i = 0, ndist - 1 do
				distLengths[i] = all[nlen + i]
			end
			codes(huffman(litLengths, nlen), huffman(distLengths, ndist))
		else
			zipError("invalid block type")
		end
	until last == 1
	return out, outLen, pos
end

-- GZIPInputStream: every gzip member of `data` inflated, trailers checked
local function gunzip(data: string): string
	local src = buffer.fromstring(data)
	local n = buffer.len(src)
	local parts = {}
	local pos = 0
	repeat
		if buffer.readu8(src, pos) ~= 0x1f or buffer.readu8(src, pos + 1) ~= 0x8b then
			zipError("Not in GZIP format")
		end
		if buffer.readu8(src, pos + 2) ~= 8 then
			zipError("Unsupported compression method")
		end
		local flg = buffer.readu8(src, pos + 3)
		pos += 10
		if band(flg, 4) ~= 0 then -- FEXTRA
			pos += 2 + buffer.readu16(src, pos)
		end
		for _, flag in { 8, 16 } do -- FNAME, FCOMMENT: zero-terminated
			if band(flg, flag) ~= 0 then
				while buffer.readu8(src, pos) ~= 0 do
					pos += 1
				end
				pos += 1
			end
		end
		if band(flg, 2) ~= 0 then -- FHCRC
			pos += 2
		end
		local out, outLen, after = inflate(src, pos)
		pos = after
		if
			pos + 8 > n
			or buffer.readu32(src, pos) ~= crc32(out, 0, outLen)
			or buffer.readu32(src, pos + 4) ~= outLen % 4294967296
		then
			zipError("Corrupt GZIP trailer")
		end
		pos += 8
		table.insert(parts, buffer.readstring(out, 0, outLen))
	-- another member follows only if a gzip header does; anything else is ignored
	until pos + 10 > n or buffer.readu8(src, pos) ~= 0x1f or buffer.readu8(src, pos + 1) ~= 0x8b
	return table.concat(parts)
end

-- GZIPOutputStream, with the data in stored blocks
local function gzip(text: string): string
	local data = buffer.fromstring(text)
	local n = #text
	local parts = { "\31\139\8\0\0\0\0\0\0\255" }
	local i = 0
	repeat
		local len = math.min(65535, n - i)
		local final = i + len >= n
		table.insert(parts, string.pack("<BI2I2", if final then 1 else 0, len, bxor(len, 0xFFFF)))
		table.insert(parts, string.sub(text, i + 1, i + len))
		i += len
	until final
	table.insert(parts, string.pack("<I4I4", crc32(data, 0, n), n % 4294967296))
	return table.concat(parts)
end

-- ---------- reading and writing ----------

--useful to turn this off for save data debugging.
local compressByDefault = false -- the original's is true (docs/PORTING.md section 9)

-- Bundle.read(stream): the bundle in a file's text (gzip or plain), or IOException
function Bundle.read(stream: string): any
	local ok, result = pcall(function()
		local text = stream
		--GZIP header is 0x1f8b
		if string.byte(text, 1) == 0x1f and string.byte(text, 2) == 0x8b then
			text = gunzip(text)
		end

		local Json = J.Json
		local json = Json.decode(text)

		--if the data is an array, put it in a fresh object with the default key
		if type(json) == "table" and getmetatable(json) == Json.Array then
			json = Class.make(Json.Object):put(Bundle.DEFAULT_KEY, json)
		end

		if type(json) ~= "table" or getmetatable(json) ~= Json.Object then
			J.Jm.throw("JSONException", "Malformed JSON Object: " .. text)
		end

		return Class.make(Bundle, json)
	end)
	if not ok then
		reportException(result)
		error("IOException", 0)
	end
	return result
end

-- Bundle.write(bundle, stream) and write(bundle, stream, compressed): the file's text
function Bundle.write(bundle: any, compressed: boolean?): string
	if compressed == nil then
		compressed = compressByDefault
	end
	--JSONObject.write does not exist on Android/iOS
	local text = bundle.data:toString()
	if compressed then
		return gzip(text)
	end
	return text
end

function Bundle.addAlias(cl: any, alias: string)
	aliases[alias] = Class.name(cl)
end

return Bundle
