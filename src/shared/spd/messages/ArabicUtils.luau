-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/messages/ArabicUtils.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java reads a String as UTF-16 chars; a Luau string is UTF-8. convertTextBlockForDisplay reads
-- the text as its UTF-16 code units, works on them as the original does on its chars, and writes
-- the result back as UTF-8 (a surrogate left unpaired, as reversing an Arabic word that holds a
-- pair leaves it, is written as U+FFFD). The regular expression of containsARChars
-- (\p{InArabic}|\p{InARABIC_PRESENTATION_FORMS_B}) is the two Unicode blocks it names, and
-- Character.isWhitespace is Java's rule. The static SparseArrays and the ArrayList are plain
-- tables: the code only asks whether they hold a key and what it maps to.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

--various functions needed to convert or adjust Arabic text for display
local ArabicUtils = Class.new("com.shatteredpixel.shatteredpixeldungeon.messages.ArabicUtils")

-- the UTF-16 code units of s, 1-based, and their number
local function toUnits(s: string): ({ number }, number)
	local units = {}
	local n = 0
	for _, c in utf8.codes(s) do
		if c >= 0x10000 then
			c -= 0x10000
			units[n + 1] = 0xD800 + c // 0x400
			units[n + 2] = 0xDC00 + c % 0x400
			n += 2
		else
			n += 1
			units[n] = c
		end
	end
	return units, n
end

-- UTF-16 code units back to a string
local function fromUnits(units: { number }, n: number): string
	local out = table.create(n)
	local i = 1
	while i <= n do
		local c = units[i]
		if c >= 0xD800 and c <= 0xDBFF and i < n and units[i + 1] >= 0xDC00 and units[i + 1] <= 0xDFFF then
			table.insert(out, utf8.char(0x10000 + (c - 0xD800) * 0x400 + (units[i + 1] - 0xDC00)))
			i += 2
		elseif c >= 0xD800 and c <= 0xDFFF then
			table.insert(out, utf8.char(0xFFFD))
			i += 1
		else
			table.insert(out, utf8.char(c))
			i += 1
		end
	end
	return table.concat(out)
end

-- Pattern.compile("\\p{InArabic}|\\p{InARABIC_PRESENTATION_FORMS_B}").matcher(text).find()
function ArabicUtils.containsARChars(text: string): boolean
	for _, c in utf8.codes(text) do
		if (c >= 0x0600 and c <= 0x06FF) or (c >= 0xFE70 and c <= 0xFEFF) then
			return true
		end
	end
	return false
end

--Maps Arabic Unicode block chars to their equivalents in Arabic Presentation Forms
--then we can further increment based on specific form:
-- Isolated:    +0
-- End:         +1 (leftmost, remember we read right-to-left!)
-- Start:       +2 (rightmost)
-- Middle:      +3
local ARMap: { [number]: number } = {
	[0x0622] = 0xFE81,
	[0x0623] = 0xFE83,
	[0x0624] = 0xFE85,
	[0x0625] = 0xFE87,
	[0x0626] = 0xFE89,
	[0x0627] = 0xFE8D,
	[0x0628] = 0xFE8F,
	[0x0629] = 0xFE93,
	[0x062A] = 0xFE95,
	[0x062B] = 0xFE99,
	[0x062C] = 0xFE9D,
	[0x062D] = 0xFEA1,
	[0x062E] = 0xFEA5,
	[0x062F] = 0xFEA9,
	[0x0630] = 0xFEAB,
	[0x0631] = 0xFEAD,
	[0x0632] = 0xFEAF,
	[0x0633] = 0xFEB1,
	[0x0634] = 0xFEB5,
	[0x0635] = 0xFEB9,
	[0x0636] = 0xFEBD,
	[0x0637] = 0xFEC1,
	[0x0638] = 0xFEC5,
	[0x0639] = 0xFEC9,
	[0x063A] = 0xFECD,
	[0x0641] = 0xFED1,
	[0x0642] = 0xFED5,
	[0x0643] = 0xFED9,
	[0x0644] = 0xFEDD,
	[0x0645] = 0xFEE1,
	[0x0646] = 0xFEE5,
	[0x0647] = 0xFEE9,
	[0x0648] = 0xFEED,
	[0x0649] = 0xFEEF,
	[0x064A] = 0xFEF1,
}

--these chars only have transformations for being at the end of a sequence
local finalOnly: { [number]: boolean } = {}
for _, c in { 0x0622, 0x0623, 0x0624, 0x0625, 0x0627, 0x0629, 0x062F, 0x0630, 0x0631, 0x0632, 0x0648, 0x0649 } do
	finalOnly[c] = true
end

--the four variants of the 'Alef' symbol form ligatures with 'Lam' if they are after it
--Alef is also final only
local LAM = 0x0644
local AlefLamLigatures: { [number]: number } = {
	[0x0622] = 0xFEF5,
	[0x0623] = 0xFEF7,
	[0x0625] = 0xFEF9,
	[0x0627] = 0xFEFB,
}

--These symbols are meant to sit between two other chars, and so should be skipped when determining combining
local function isZeroWidthSymbol(c: number): boolean
	return c >= 0x064B and c <= 0x065F
end

-- Character.isWhitespace(char): a space, line or paragraph separator that is not a no-break space,
-- or one of the controls \t \n \u000B \f \r \u001C-\u001F
local function isWhitespace(c: number): boolean
	if c == 0x20 or c == 0x1680 or (c >= 0x2000 and c <= 0x200A and c ~= 0x2007) then
		return true
	end
	if c == 0x205F or c == 0x3000 or c == 0x2028 or c == 0x2029 then
		return true
	end
	return (c >= 0x09 and c <= 0x0D) or (c >= 0x1C and c <= 0x1F)
end

local function splitOn(c: number): boolean
	return isWhitespace(c) or c == 0x29 or c == 0x28 -- ')' or '('
end

-- the chars below are 0-based indices into `input`, as Java's charAt; units are 1-based
local function getLeftSymbol(input: { number }, idx: number): number
	local i = idx - 1
	while i >= 0 do
		local c = input[i + 1]
		if ARMap[c] ~= nil then
			return c
		elseif isZeroWidthSymbol(c) then
			i -= 1 --loop again
		else
			return 0
		end
	end
	return 0
end

local function getRightSymbol(input: { number }, len: number, idx: number): number
	local i = idx + 1
	while i < len do
		local c = input[i + 1]
		if ARMap[c] ~= nil then
			return c
		elseif isZeroWidthSymbol(c) then
			i += 1 --loop again
		else
			return 0
		end
	end
	return 0
end

function ArabicUtils.convertTextBlockForDisplay(text: string): string
	local input, len = toUnits(text)
	local function charAt(k: number): number
		return input[k + 1]
	end
	local result: { number } = {}

	--TODO when some English is present it gets reversed too, should see if we can fix that (creates issues with line-breaks though)
	local i = 0
	while i < len do
		local c = charAt(i)
		if splitOn(c) then
			--swap ( and )
			if c == 0x28 then
				table.insert(result, 0x29)
			elseif c == 0x29 then
				table.insert(result, 0x28)
			else
				table.insert(result, c)
			end
		else
			local arabicWord = false
			local j = i + 1
			while j < len and not splitOn(charAt(j)) do
				-- Character.UnicodeBlock.of(c) == Character.UnicodeBlock.ARABIC
				if charAt(j) >= 0x0600 and charAt(j) <= 0x06FF then
					arabicWord = true
				end
				j += 1
			end

			--for arabic words, we need to invert character order and also handle combining forms
			if arabicWord then
				local resultEnd = #result

				for k = i, j - 1 do
					c = charAt(k)
					local skip = false

					if ARMap[c] ~= nil then
						--these chars aren't joinable to the left, so they can only 'end' a sequence
						--we need to check whether they're isolated or can join with a letter to their right
						if finalOnly[c] then
							--Alef specifically forms ligatures with Lam, so we need to handle that
							if AlefLamLigatures[c] ~= nil and k ~= i and charAt(k - 1) == LAM then
								c = AlefLamLigatures[c]

								--Lam wasn't added, so we need to check the symbol before it
								if
									k ~= i + 1
									and ARMap[getLeftSymbol(input, k - 1)] ~= nil
									and not finalOnly[getLeftSymbol(input, k - 1)]
								then
									c += 1
								end

							--otherwise handle as normal
							else
								c = ARMap[c]

								if
									k ~= i
									and ARMap[getLeftSymbol(input, k)] ~= nil
									and not finalOnly[getLeftSymbol(input, k)]
								then
									c += 1
								end
							end

						--these chars can be isolated, or at the start/middle/end of a sequence
						else
							--we're going to form a ligature, so skip inserting this char
							if c == LAM and k ~= j - 1 and AlefLamLigatures[charAt(k + 1)] ~= nil then
								skip = true
							else
								c = ARMap[c]
								local ending = k == j - 1 or ARMap[getRightSymbol(input, len, k)] == nil
								local start = k == i or ARMap[getLeftSymbol(input, k)] == nil

								--need to check if the char to the right is final only
								-- final only chars don't join in this direction
								if not start and finalOnly[getLeftSymbol(input, k)] then
									start = true
								end

								-- selene: allow(empty_if)
								if ending and start then
									--isolated, no change
								elseif ending then
									c += 1 --end (no combining char after)
								elseif start then
									c += 2 --start (no combining char before)
								else
									c += 3 --middle (combining before and after)
								end
							end
						end
					end

					if not skip then
						table.insert(result, resultEnd + 1, c)
					end
				end
			else
				--non-Arabic words just get appended
				for k = i, j - 1 do
					table.insert(result, charAt(k))
				end
			end

			i = j - 1 --because it's about to be incremented
		end
		i += 1
	end

	return fromUnits(result, #result)
end

return ArabicUtils
