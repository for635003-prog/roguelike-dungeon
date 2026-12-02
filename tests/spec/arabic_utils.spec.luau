-- messages/ArabicUtils gives the original's right-to-left text (issue #131): every line of
-- tests/fixtures/arabic_utils.txt, printed by tools/oracle/ArabicUtilsOracle.java from the
-- original's class compiled unchanged, is rebuilt here by the same calls on the port. The inputs
-- are every value of the original's Arabic ui, scenes and windows messages (589 texts) and
-- hand-made cases (Lam-Alef ligatures, zero-width marks, parentheses, mixed English, whitespace of
-- every kind); for each, containsARChars and convertTextBlockForDisplay are compared char for char
-- (the fixture holds the UTF-16 chars, escaped).
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- the oracle's escaped UTF-16 chars as a Luau string (pairs of surrogates joined)
local function unescape(s: string): string
	local units = {}
	local i = 1
	while i <= #s do
		local ch = string.sub(s, i, i)
		if ch == "\\" then
			local nx = string.sub(s, i + 1, i + 1)
			if nx == "u" then
				table.insert(units, tonumber(string.sub(s, i + 2, i + 5), 16))
				i += 6
			else
				table.insert(units, if nx == "n" then 10 elseif nx == "r" then 13 elseif nx == "t" then 9 else 92)
				i += 2
			end
		else
			table.insert(units, string.byte(ch))
			i += 1
		end
	end
	local out = {}
	local k = 1
	while k <= #units do
		local c = units[k]
		if c >= 0xD800 and c <= 0xDBFF and units[k + 1] ~= nil then
			table.insert(out, utf8.char(0x10000 + (c - 0xD800) * 0x400 + (units[k + 1] - 0xDC00)))
			k += 2
		else
			table.insert(out, utf8.char(c))
			k += 1
		end
	end
	return table.concat(out)
end

-- a Luau string escaped as the oracle escapes its chars
local function escape(s: string): string
	local out = {}
	for _, c in utf8.codes(s) do
		if c >= 0x10000 then
			c -= 0x10000
			table.insert(out, string.format("\\u%04X\\u%04X", 0xD800 + c // 0x400, 0xDC00 + c % 0x400))
		elseif c == 92 then
			table.insert(out, "\\\\")
		elseif c == 10 then
			table.insert(out, "\\n")
		elseif c == 13 then
			table.insert(out, "\\r")
		elseif c == 9 then
			table.insert(out, "\\t")
		elseif c <= 0x20 or c > 0x7E then
			table.insert(out, string.format("\\u%04X", c))
		else
			table.insert(out, utf8.char(c))
		end
	end
	return table.concat(out)
end

local cases: { { string } } = {}
local current: { string }? = nil
for line in string.gmatch(fs.readFile("tests/fixtures/arabic_utils.txt"), "[^\r\n]+") do
	local kind, name, rest = string.match(line, "^(%u) (%S+) ?(.*)$")
	if kind == "I" then
		current = { name :: string, rest :: string }
		table.insert(cases, current :: { string })
	elseif kind == "O" then
		check(current ~= nil and (current :: { string })[1] == name, "an O line without its I: " .. line)
		table.insert(current :: { string }, rest :: string)
	end
end

return {
	["containsARChars and convertTextBlockForDisplay match the original"] = function()
		local ArabicUtils = J.ArabicUtils
		check(#cases > 600, "the fixture has " .. #cases .. " cases")
		local bad = {}
		for _, c in cases do
			local text = unescape(c[2])
			local got = tostring(ArabicUtils.containsARChars(text))
				.. " "
				.. escape(ArabicUtils.convertTextBlockForDisplay(text))
			if got ~= c[3] then
				table.insert(bad, c[1] .. "\n  got  " .. got .. "\n  want " .. c[3])
				if #bad >= 5 then
					break
				end
			end
		end
		check(#bad == 0, table.concat(bad, "\n"))
	end,
}
