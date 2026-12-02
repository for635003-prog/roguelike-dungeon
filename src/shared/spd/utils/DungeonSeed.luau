-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/utils/DungeonSeed.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Seeds stay below 26^9 < 2^53, so they are plain numbers; only the text hash of
-- convertFromText overflows a long, and it runs on Long halves. Strings are read as Java's UTF-16
-- chars. IllegalArgumentException is thrown and caught as docs/PORTING.md section 7 says.
--
-- A Java String is never malformed, but seed text that reaches the game from outside (a remote)
-- can be bytes that are not well-formed UTF-8. Such text is read as the String Java's UTF-8
-- decoder (new String(bytes, UTF_8)) makes of it, so every method still runs the original's
-- steps; formatText hands back that String.
--
-- Known differences from Java, both on custom seed text only: toUpperCase changes ASCII letters
-- only (Java also maps a few others onto A-Z, such as the dotless i and the sharp s), and
-- parseLong reads ASCII digits only (Java's also reads other scripts' decimal digits). Such text
-- falls through to the text hash here.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local Long = J.Long

local floor = math.floor
local TWO31 = 2147483648

--This class defines the parameters for seeds in ShatteredPD and contains a few convenience methods
local DungeonSeed = Class.new("com.shatteredpixel.shatteredpixeldungeon.utils.DungeonSeed")

DungeonSeed.TOTAL_SEEDS = 5429503678976 --larges possible seed has a value of 26^9

--Seed codes take the form @@@-@@@-@@@ where @ is any letter from A to Z (only uppercase)
--This is effectively a base-26 number system, therefore 26^9 unique seeds are possible.

--Seed codes exist to make sharing and inputting seeds easier
--ZZZ-ZZZ-ZZZ is much easier to enter and share than 5,429,503,678,975

local DASH = 45 -- '-'
-- what Java's regex \s matches: [ \t\n\x0B\f\r]
local WHITESPACE = { [32] = true, [9] = true, [10] = true, [11] = true, [12] = true, [13] = true }

local REPL = 0xFFFD

local function isContinuation(b: number?): boolean
	return b ~= nil and b >= 0x80 and b <= 0xBF
end

-- The code points of the String Java's UTF-8 decoder makes of these bytes, and whether it had to
-- replace any. Java puts U+FFFD for a byte that cannot start a character, and one U+FFFD for a
-- sequence cut short: its lead byte and the continuation bytes that fit it before the cut. A
-- surrogate written in three bytes (ED A0..BF xx) is one U+FFFD as well. A byte after a cut
-- starts over, as a new character.
local function decode(s: string): ({ number }, boolean)
	local out: { number }, replaced = {}, false
	local i, n = 1, #s
	while i <= n do
		local b1, b2, b3, b4 = string.byte(s, i, i + 3)
		local cp: number?, used
		if b1 < 0x80 then
			cp, used = b1, 1
		elseif b1 >= 0xC2 and b1 <= 0xDF then
			if isContinuation(b2) then
				cp, used = (b1 - 0xC0) * 64 + (b2 - 0x80), 2
			else
				used = 1
			end
		elseif b1 >= 0xE0 and b1 <= 0xEF then
			-- E0 goes on with A0..BF: anything lower is an overlong form
			if not isContinuation(b2) or (b1 == 0xE0 and b2 < 0xA0) then
				used = 1
			elseif not isContinuation(b3) then
				used = 2
			else
				local c = (b1 - 0xE0) * 4096 + (b2 - 0x80) * 64 + (b3 - 0x80)
				used = 3
				if c < 0xD800 or c > 0xDFFF then
					cp = c
				end
			end
		elseif b1 >= 0xF0 and b1 <= 0xF4 then
			-- F0 goes on with 90..BF (lower is overlong), F4 with 80..8F (higher is past U+10FFFF)
			if not isContinuation(b2) or (b1 == 0xF0 and b2 < 0x90) or (b1 == 0xF4 and b2 > 0x8F) then
				used = 1
			elseif not isContinuation(b3) then
				used = 2
			elseif not isContinuation(b4) then
				used = 3
			else
				cp, used = (b1 - 0xF0) * 262144 + (b2 - 0x80) * 4096 + (b3 - 0x80) * 64 + (b4 - 0x80), 4
			end
		else
			-- a continuation byte, C0 and C1 (overlong), F5..FF (past U+10FFFF)
			used = 1
		end
		if cp == nil then
			replaced = true
		end
		table.insert(out, cp or REPL)
		i += used
	end
	return out, replaced
end

-- the string's UTF-16 chars (Java's charAt and toCharArray)
local function chars(s: string): { number }
	local out = {}
	for _, c in (decode(s)) do
		if c >= 0x10000 then
			c -= 0x10000
			table.insert(out, 0xD800 + c // 1024)
			table.insert(out, 0xDC00 + c % 1024)
		else
			table.insert(out, c)
		end
	end
	return out
end

-- the UTF-8 of the String Java holds for these bytes: the bytes themselves when they are well formed
local function javaText(s: string): string
	local points, replaced = decode(s)
	if not replaced then
		return s
	end
	local out = table.create(#points)
	for k, c in points do
		out[k] = utf8.char(c)
	end
	return table.concat(out)
end

-- Long.toString(seed, 26) for 0 <= seed < 2^53
local DIGITS26 = "0123456789abcdefghijklmnop"
local function toString26(seed: number): string
	if seed == 0 then
		return "0"
	end
	local out = {}
	while seed > 0 do
		local d = seed % 26
		table.insert(out, 1, string.sub(DIGITS26, d + 1, d + 1))
		seed = (seed - d) / 26
	end
	return table.concat(out)
end

-- Long.parseLong(s) % m, or nil where parseLong throws NumberFormatException (nothing to read, a
-- character that is not a digit, or a value outside the long range).
local function parseLongMod(s: string, m: number): number?
	local sign, digits = string.match(s, "^([+-]?)(%d+)$")
	if digits == nil then
		return nil
	end
	local significant = string.gsub(digits, "^0+", "")
	local limit = if sign == "-" then "9223372036854775808" else "9223372036854775807"
	if #significant > #limit or (#significant == #limit and significant > limit) then
		return nil
	end
	local r = 0
	for i = 1, #digits do
		r = (r * 10 + (string.byte(digits, i) - 48)) % m
	end
	-- the remainder keeps the sign of the dividend
	if sign == "-" and r ~= 0 then
		r = -r
	end
	return r
end

-- (hi * 2^32 + lo) % m for a non-negative long and m below 2^45, a byte at a time
local function mod64(hi: number, lo: number, m: number): number
	local r = 0
	for shift = 24, 0, -8 do
		r = (r * 256 + floor(hi / 2 ^ shift) % 256) % m
	end
	for shift = 24, 0, -8 do
		r = (r * 256 + floor(lo / 2 ^ shift) % 256) % m
	end
	return r
end

--generates a random seed, omitting seeds that contain vowels (to minimize real words appearing randomly)
--This means that there are 21^9 = 794,280,046,581 unique seeds that can be randomly generated
function DungeonSeed.randomSeed(): number
	local seed
	local seedText
	repeat
		seed = J.Random.Long(DungeonSeed.TOTAL_SEEDS)
		seedText = DungeonSeed.convertToCode(seed)
	until not (
			string.find(seedText, "A", 1, true)
			or string.find(seedText, "E", 1, true)
			or string.find(seedText, "I", 1, true)
			or string.find(seedText, "O", 1, true)
			or string.find(seedText, "U", 1, true)
		)
	return seed
end

--Takes a seed code (@@@@@@@@@) and converts it to the equivalent long value
function DungeonSeed.convertFromCode(code: string): number
	local c = chars(code)

	--if code is formatted properly, force uppercase
	if #c == 11 and c[4] == DASH and c[8] == DASH then
		for i, ch in c do
			if ch >= 97 and ch <= 122 then
				c[i] = ch - 32
			end
		end
	end

	--ignore whitespace characters and dashes
	local kept = {}
	for _, ch in c do
		if ch ~= DASH and not WHITESPACE[ch] then
			table.insert(kept, ch)
		end
	end

	if #kept ~= 9 then
		Jm.throw("IllegalArgumentException", "codes must be 9 A-Z characters.")
	end

	local result = 0
	for i = 8, 0, -1 do
		local ch = kept[i + 1]
		if ch > 90 or ch < 65 then
			Jm.throw("IllegalArgumentException", "codes must be 9 A-Z characters.")
		end

		result += (ch - 65) * 26 ^ (8 - i)
	end
	return result
end

--Takes a long value and converts it to the equivalent seed code
function DungeonSeed.convertToCode(seed: number): string
	if seed < 0 or seed >= DungeonSeed.TOTAL_SEEDS then
		Jm.throw("IllegalArgumentException", "seeds must be within the range [0, TOTAL_SEEDS)")
	end

	--this almost gives us the right answer, but its 0-p instead of A-Z
	local interrim = toString26(seed)
	local result = {}

	--so we convert
	for i = 0, 8 do
		if i < #interrim then
			local c = string.byte(interrim, i + 1)
			if c <= 57 then
				c += 17 --convert 0-9 to A-J
			else
				c -= 22 --convert a-p to K-Z
			end

			table.insert(result, string.char(c))
		else
			table.insert(result, 1, "A") --pad with A (zeroes) until we reach length of 9
		end
	end

	--insert dashes for readability
	table.insert(result, 4, "-")
	table.insert(result, 8, "-")

	return table.concat(result)
end

--Creates a seed from arbitrary user text input
function DungeonSeed.convertFromText(inputText: string): number
	if inputText == "" then
		return -1
	end

	--First see if input is a seed code, use that format if it is
	local ok, code = pcall(DungeonSeed.convertFromCode, inputText)
	if ok then
		return code
	elseif not Jm.catches(code, "IllegalArgumentException") then
		error(code, 0)
	end

	--Then see if input is a number (ignoring spaces), if so parse as a long seed (with overflow)
	local number = parseLongMod((string.gsub(inputText, "%s", "")), DungeonSeed.TOTAL_SEEDS)
	if number ~= nil then
		return number
	end

	--Finally, if the user has entered unformatted text, convert it to a long seed equivalent
	-- This is basically the same as string.hashcode except with long, and overflow
	-- this lets the user input 'fun' seeds, like names or places
	local hi, lo = 0, 0
	for _, c in chars(inputText) do
		hi, lo = Long.mul(hi, lo, 0, 31)
		hi, lo = Long.add(hi, lo, 0, c)
	end
	if hi >= TWO31 then
		-- total += Long.MAX_VALUE
		hi, lo = Long.add(hi, lo, 0x7FFFFFFF, 0xFFFFFFFF)
	end
	-- total %= TOTAL_SEEDS; total is still negative (-1) only if it was Long.MIN_VALUE
	if hi >= TWO31 then
		return math.fmod(Long.toNumber(hi, lo), DungeonSeed.TOTAL_SEEDS)
	end
	return mod64(hi, lo, DungeonSeed.TOTAL_SEEDS)
end

function DungeonSeed.formatText(inputText: string): string
	--if the seed matches a code, then just convert it to using the code system
	local ok, text = pcall(function()
		return DungeonSeed.convertToCode(DungeonSeed.convertFromCode(inputText))
	end)
	if ok then
		return text
	elseif Jm.catches(text, "IllegalArgumentException") then
		--otherwise just return the input text
		return javaText(inputText)
	end
	error(text, 0)
end

return DungeonSeed
