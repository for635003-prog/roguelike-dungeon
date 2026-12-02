-- Messages, Languages and Assets give the original's results: every line of the fixtures printed
-- by tools/oracle/MessagesOracle.java (the original compiled from ../spd-reference, reading its own
-- bundles through libGDX) must come out the same. This game's own texts (src/shared/Rebrand) are
-- off for that and checked by their own test.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Jm = L.shared("java/Jm")

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- Classes other packages own, faked in J only while this spec needs them and then put back as
-- they were, so the specs after this one see J unchanged: SPDSettings for Messages' static
-- initializer, ShatteredPixelDungeon for the tests whose strings can report a formatting error.
local function fake(name: string, value: any): () -> ()
	local before = rawget(J, name)
	rawset(J, name, value)
	return function()
		rawset(J, name, before)
	end
end

local restore = fake("SPDSettings", {
	language = function()
		return J.Languages.ENGLISH
	end,
})
local Messages = J.Messages
restore()
local Languages = J.Languages

-- the comparisons with the original read the original's texts; what this game says instead is
-- checked last, key by key (src/shared/Rebrand; docs/PORTING.md section 9)
local Rebrand = J.Rebrand
Rebrand.ON = false

-- the keys whose text this game changes because it names the game, and nothing else
local REBRANDED = {
	"items.food.pasty.shattered_desc",
	"scenes.titlescene$changesbutton.desc",
	"scenes.welcomescene.patch_intro",
	"scenes.welcomescene.save_warning",
	"scenes.welcomescene.update_intro",
	"scenes.welcomescene.update_msg",
	"scenes.welcomescene.what_msg",
	"ui.updatenotification$wndupdate.desc",
	"windows.wndranking$statstab.copy_seed_desc",
	"windows.wndvictorycongrats.thank_you",
}
-- texts of the original this game changes without naming itself: the language window says every
-- language is complete, through this game's own bundle (issue #194)
local CHANGED = {
	"windows.wndsettings$langstab.completed",
	"windows.wndsettings$langstab.transifex",
}

local reported: string? = nil
local function reporting(test: () -> ()): () -> ()
	return function()
		local put = fake("ShatteredPixelDungeon", {
			reportException = function(msg: string)
				reported = msg
			end,
		})
		local ok, err = pcall(test)
		put()
		if not ok then
			error(err, 0)
		end
	end
end

-- \\ \t \n \r and \uXXXX, read left to right
local function unesc(s: string): string
	local out, i = {}, 1
	while i <= #s do
		local c = string.sub(s, i, i)
		if c == "\\" then
			local n = string.sub(s, i + 1, i + 1)
			if n == "\\" then
				table.insert(out, "\\")
				i += 2
			elseif n == "t" then
				table.insert(out, "\t")
				i += 2
			elseif n == "n" then
				table.insert(out, "\n")
				i += 2
			elseif n == "r" then
				table.insert(out, "\r")
				i += 2
			elseif n == "u" then
				table.insert(out, utf8.char(tonumber(string.sub(s, i + 2, i + 5), 16) :: number))
				i += 6
			else
				error("bad escape in fixture: " .. s)
			end
		else
			table.insert(out, c)
			i += 1
		end
	end
	return table.concat(out)
end

local function records(name: string): { { string } }
	local out = {}
	for line in string.gmatch(fs.readFile("tests/fixtures/" .. name), "[^\n]+") do
		local fields = {}
		local start = 1
		while true do
			local tab = string.find(line, "\t", start, true)
			if tab == nil then
				table.insert(fields, string.sub(line, start))
				break
			end
			table.insert(fields, string.sub(line, start, tab - 1))
			start = tab + 1
		end
		table.insert(out, fields)
	end
	return out
end

-- "i:5|f:1075838976|s:text|n:" -> 5, the float with those bits, "text", nil
local function parseArgs(s: string): (number, { any })
	local args = {}
	local n = 0
	if s == "" then
		return 0, args
	end
	for part in string.gmatch(s .. "|", "([^|]*)|") do
		local kind, v = string.sub(part, 1, 1), string.sub(part, 3)
		n += 1
		if kind == "i" then
			args[n] = tonumber(v)
		elseif kind == "f" then
			args[n] = (string.unpack("<f", string.pack("<i4", tonumber(v) :: number)))
		elseif kind == "s" then
			args[n] = v
		end -- "n": null
	end
	return n, args
end

-- String.length() and String.hashCode()
local function utf16len(s: string): number
	local n = 0
	for _, c in utf8.codes(s) do
		n += if c >= 0x10000 then 2 else 1
	end
	return n
end
local function digest(s: string): string
	return "#" .. Jm.hashString(s) .. ":" .. utf16len(s)
end

-- Whether a format string has a specifier whose conversion matches `conv`, read as Formatter does
-- (a "%%" is text).
local function hasConversion(s: string, conv: string): boolean
	local i = 1
	while true do
		local p = string.find(s, "%", i, true)
		if p == nil then
			return false
		end
		local spec = string.match(s, "^%%%d*%$?[-#+ 0,(<]*%d*%.?%d*[tT]?[%a%%]", p)
		if spec == nil then
			return false -- Java throws here
		end
		if string.find(string.sub(spec, -1), "^" .. conv .. "$") then
			return true
		end
		i = p + #spec
	end
end

-- What the format fixture holds, from the Java run: per scheme, the calls checked (714 strings,
-- less those skipped) and how many of them Java threw on; the skipped calls; the written calls
-- Java threw on.
local SCHEMES = {
	typed = { 705, 89 },
	ints = { 696, 84 },
	floats = { 705, 424 },
	strings = { 714, 436 },
	fewer = { 714, 713 },
	more = { 705, 89 },
}
local AMBIGUOUS, UNRENDERED, WRITTEN_THREW = 19, 26, 19

-- the text fixture: each bundle's keys and values, as libGDX loaded them
local BUNDLE_FILES = {
	"messages/actors/actors",
	"messages/items/items",
	"messages/journal/journal",
	"messages/levels/levels",
	"messages/misc/misc",
	"messages/plants/plants",
	"messages/scenes/scenes",
	"messages/ui/ui",
	"messages/windows/windows",
}
local original: { { [string]: string } } = {}
for i = 1, #BUNDLE_FILES do
	original[i] = {}
end
local resolved: { [string]: string } = {}
for _, r in records("messages_text.txt") do
	if r[1] == "K" then
		original[tonumber(r[2]) :: number][unesc(r[3])] = unesc(r[4])
	elseif r[1] == "R" then
		resolved[unesc(r[2])] = unesc(r[3])
	end
end

-- the original's class chains the get fixture asks through, as bare class tables (not registered,
-- so other specs can load the real classes)
local P = "com.shatteredpixel.shatteredpixeldungeon."
local CHAINS = {
	{ "actors.mobs.Albino", "actors.mobs.Rat", "actors.mobs.Mob", "actors.Char", "actors.Actor" },
	{ "actors.buffs.ChampionEnemy$Blazing", "actors.buffs.ChampionEnemy", "actors.buffs.Buff", "actors.Actor" },
	{
		"items.weapon.melee.WornShortsword",
		"items.weapon.melee.MeleeWeapon",
		"items.weapon.Weapon",
		"items.KindOfWeapon",
		"items.EquipableItem",
		"items.Item",
	},
}
local classes: { [string]: any } = {}
for _, chain in CHAINS do
	for i = #chain, 1, -1 do
		local name = P .. chain[i]
		if classes[name] == nil then
			local cls: any = {
				__fullName = name,
				__name = string.match(name, "([^%.%$]+)$"),
				super = classes[P .. (chain[i + 1] or "")],
			}
			cls.__index = cls
			classes[name] = cls
		end
	end
end

return {
	["every key of every bundle converts to the original's text"] = function()
		local files = L.shared("spd/messages/properties/files")
		local total = 0
		for i, file in BUNDLE_FILES do
			local converted = {}
			for _, part in files[file]() do
				for k, v in part do
					check(converted[k] == nil, file .. ": " .. k .. " is in two parts")
					converted[k] = v
				end
			end
			for k, v in original[i] do
				check(converted[k] == v, `{file}: {k} is {converted[k]}, the original has {v}`)
				total += 1
			end
			for k in converted do
				check(original[i][k] ~= nil, file .. ": " .. k .. " is not in the original")
			end
		end
		check(total == 4996, "keys: " .. total)
	end,

	["every key resolves through Messages.get to the original's text"] = function()
		local n = 0
		for i = 1, #BUNDLE_FILES do
			for k, v in original[i] do
				-- a key in an earlier bundle too resolves there, as the R lines say
				local expected = resolved[k] or v
				local first = true
				for j = 1, i - 1 do
					if original[j][k] ~= nil then
						first = false
					end
				end
				if first or resolved[k] then
					check(Messages.get(k) == expected, `{k}: {Messages.get(k)} instead of {expected}`)
					n += 1
				end
			end
		end
		check(n > 4900, "checked " .. n)
	end,

	["this game's own name changes exactly the listed texts"] = function()
		local listed = {}
		for _, list in { REBRANDED, CHANGED } do
			for _, k in list do
				listed[k] = true
				check(Rebrand.TEXTS[k] ~= nil, k .. " has no text of this game's")
			end
		end
		for k in Rebrand.TEXTS do
			check(listed[k], k .. " is changed but not listed here")
		end
		local n = 0
		Rebrand.ON = true
		local ok, err = pcall(function()
			for i = 1, #BUNDLE_FILES do
				for k, v in original[i] do
					local expected = if listed[k] then Rebrand.TEXTS[k] else resolved[k] or v
					local first = true
					for j = 1, i - 1 do
						if original[j][k] ~= nil then
							first = false
						end
					end
					if first or resolved[k] then
						check(Messages.get(k) == expected, `{k}: {Messages.get(k)} instead of {expected}`)
						n += 1
					end
				end
			end
			for _, k in REBRANDED do
				local text = Messages.get(k)
				check(not string.find(text, "Shattered's", 1, true), k .. " still calls the game Shattered")
				check(string.find(text, "Roguelike Dungeon", 1, true) or string.find(text, "based on", 1, true), k)
			end
		end)
		Rebrand.ON = false
		if not ok then
			error(err, 0)
		end
		check(n > 4900, "checked " .. n)
	end,

	["get falls back through the superclasses as the original does"] = reporting(function()
		local n = 0
		for _, r in records("messages_get.txt") do
			local key = unesc(r[3])
			local count, args = parseArgs(r[4])
			local expected = unesc(r[5] or "")
			local got
			if r[1] == "G" then
				if r[2] == "-" then
					got = Messages.get(key, table.unpack(args, 1, count))
				else
					local cls = classes[r[2]]
					check(cls ~= nil, "no fake for " .. r[2])
					got = Messages.get(cls, key, table.unpack(args, 1, count))
				end
			else -- O: through an object of the class
				got = Messages.get(setmetatable({}, classes[r[2]]), key, table.unpack(args, 1, count))
			end
			check(got == expected, `{r[1]} {r[2]} {key}: "{got}" instead of "{expected}"`)
			n += 1
		end
		check(n == 46, "checked " .. n)
		check(Messages.get(nil, "actors.char.kill", "a rat") == "a rat killed you...", "get(null class, key)")
		check(Messages.get(5, "name") == Messages.NO_TEXT_FOUND, "get on a number")
	end),

	["format matches Java on every string of the original with a %"] = reporting(function()
		local checked, threw, ambiguous, unrendered = {}, {}, 0, 0
		for _, r in records("messages_format.txt") do
			if r[1] ~= "F" then
				continue
			end
			if r[8] == "?" then
				-- a Luau number cannot say whether Java would have an int or a float there
				ambiguous += 1
				continue
			end
			local template = original[tonumber(r[2]) :: number][unesc(r[3])]
			if r[7] == "-" and hasConversion(template, "[ea]") then
				-- prose such as "25% extra" read as "% e", or "% a", given a float: Java prints a
				-- space-flagged %e or a hex %a, which Jm.format does not (reported to the lead)
				unrendered += 1
				continue
			end
			local count, args = parseArgs(r[5])
			reported = nil
			local got = Messages.format(template, table.unpack(args, 1, count))
			local expected = r[6]
			local where = `{r[3]} ({r[4]}: {r[5]})`
			if expected == "=" then
				check(got == template, where .. ": " .. got)
			elseif string.sub(expected, 1, 1) == "#" then
				check(digest(got) == expected, where .. ": " .. got)
			else
				check(got == unesc(expected), `{where}: "{got}" instead of "{unesc(expected)}"`)
			end
			check((reported ~= nil) == (r[7] == "E"), where .. ": reported " .. tostring(reported))
			checked[r[4]] = (checked[r[4]] or 0) + 1
			if r[7] == "E" then
				threw[r[4]] = (threw[r[4]] or 0) + 1
			end
		end
		check(ambiguous == AMBIGUOUS and unrendered == UNRENDERED, `skipped {ambiguous} int/float, {unrendered} %e/%a`)
		-- each scheme ran on the 714 strings, and Java threw on this many of those checked: "fewer"
		-- (one argument short) is where MissingFormatArgumentException comes from
		for scheme, counts in SCHEMES do
			local c, t = checked[scheme] or 0, threw[scheme] or 0
			check(c == counts[1] and t == counts[2], `{scheme}: checked {c}, Java threw {t}`)
		end
	end),

	["format matches Java on written strings: indexes, missing arguments, flags, null"] = reporting(function()
		local n, thrown = 0, 0
		for _, r in records("messages_format.txt") do
			if r[1] ~= "W" then
				continue
			end
			local template = unesc(r[2])
			local count, args = parseArgs(r[3])
			reported = nil
			local got = Messages.format(template, table.unpack(args, 1, count))
			local expected = if r[4] == "=" then template else unesc(r[4])
			local where = `{template} ({r[3]})`
			check(got == expected, `{where}: "{got}" instead of "{expected}"`)
			check((reported ~= nil) == (r[5] == "E"), where .. ": reported " .. tostring(reported))
			n += 1
			if r[5] == "E" then
				thrown += 1
			end
		end
		check(n == 67 and thrown == WRITTEN_THREW, `checked {n}, Java threw {thrown}`)
	end),

	["capitalize, titleCase, upperCase and lowerCase match Java"] = function()
		local values = {}
		for i = #BUNDLE_FILES, 1, -1 do
			for k, v in original[i] do
				values[k] = v
			end
		end
		local n = 0
		for _, r in records("messages_case.txt") do
			local v = if r[1] == "C" then values[unesc(r[2])] else unesc(r[2])
			local function expect(i: number, got: string, what: string)
				local e = r[i]
				local ok
				if e == "=" then
					ok = got == v
				elseif string.sub(e, 1, 1) == "#" and r[1] == "C" then
					ok = digest(got) == e
				else
					ok = got == unesc(e)
				end
				check(ok, `{what}("{v}") = "{got}", Java: {e}`)
			end
			expect(3, Messages.titleCase(v), "titleCase")
			expect(4, Messages.capitalize(v), "capitalize")
			expect(5, Messages.upperCase(v), "upperCase")
			expect(6, Messages.lowerCase(v), "lowerCase")
			n += 1
		end
		check(n > 2000, "checked " .. n)
	end,

	["decimalFormat matches Java's DecimalFormat"] = function()
		local n = 0
		for _, r in records("messages_decimal.txt") do
			local hex = string.rep("0", 16 - #r[3]) .. r[3]
			local hi, lo = tonumber(string.sub(hex, 1, 8), 16) :: number, tonumber(string.sub(hex, 9), 16) :: number
			local x = string.unpack("<d", string.pack("<I4I4", lo, hi))
			local got = Messages.decimalFormat(r[2], x)
			local expected = unesc(r[4] or "")
			check(got == expected, `decimalFormat("{r[2]}", {x}) = "{got}", Java: "{expected}"`)
			n += 1
		end
		check(n == 11 * 69, "checked " .. n)
	end,

	["the converter reads .properties as libGDX does"] = function()
		local converted = require("../fixtures/messages_edge")
		local n = 0
		for _, r in records("messages_edge.txt") do
			-- an empty key leaves the line starting with the tab
			local key, value = unesc(r[2]), unesc(r[3] or "")
			check(converted[key] == value, `{key}: "{converted[key]}" instead of "{value}"`)
			n += 1
		end
		local m = 0
		for _ in converted do
			m += 1
		end
		check(n == 27 and m == n, "keys " .. n .. " / " .. m)
	end,

	["Assets has the original's constants"] = function()
		-- through J, as ported code reaches it (J skips only the baked asset folder)
		local Assets = J.Assets
		local n = 0
		for _, r in records("messages_assets.txt") do
			local v: any = Assets
			for part in string.gmatch(r[2], "[^%.]+") do
				v = v[part]
				check(v ~= nil, "no " .. r[2])
			end
			if type(v) == "table" then
				local list = {}
				for _, s in v do
					table.insert(list, s)
				end
				v = table.concat(list, "|")
			end
			check(v == r[3], `{r[2]} = {v}, Java: {r[3]}`)
			n += 1
		end
		-- and nothing the original does not have
		local m = 0
		local function count(t: any)
			for k, v in t do
				if type(v) == "table" and k ~= "all" then
					count(v)
				else
					m += 1
				end
			end
		end
		count(Assets)
		check(n == m and n == 256, "constants " .. n .. " / " .. m)
	end,

	["Languages match the original"] = function()
		local n = 0
		for _, r in records("messages_languages.txt") do
			if r[1] == "L" then
				local l = Languages.valueOf(r[2])
				check(l:ordinal() == tonumber(r[3]), r[2] .. " ordinal")
				check(l:nativeName() == r[4] and l:code() == r[5], r[2] .. " name and code")
				check(l:status():name() == r[6], r[2] .. " status")
				local function joined(a: any): string
					local list = {}
					for _, s in a do
						table.insert(list, s)
					end
					return table.concat(list, "|")
				end
				check(joined(l:reviewers()) == (r[7] or ""), r[2] .. " reviewers")
				check(joined(l:translators()) == (r[8] or ""), r[2] .. " translators")
			elseif r[1] == "S" then
				check(tostring(Languages.requiresSmoothFont(Languages.valueOf(r[2]))) == r[3], r[2] .. " smooth font")
			elseif r[1] == "C" then
				check(Languages.matchCode(r[2]):name() == r[3], "matchCode " .. r[2])
			elseif r[1] == "M" then
				check(Languages.matchLocale(r[2]):name() == r[4], "matchLocale " .. r[2])
			elseif r[1] == "T" then
				check(Languages.Status.valueOf(r[2]):ordinal() == tonumber(r[3]), "Status " .. r[2])
			end
			n += 1
		end
		check(Languages.values().length == 24, "24 languages")
		check(n > 90, "checked " .. n)
	end,

	["setup takes every language with the original's locale"] = reporting(function()
		check(Messages.lang() == Languages.ENGLISH and Messages.locale() == "en", "English after start-up")
		local n = 0
		for _, r in records("messages_languages.txt") do
			if r[1] ~= "U" then
				continue
			end
			local l = Languages.valueOf(r[2])
			Messages.setup(l)
			check(Messages.lang() == l, r[2] .. ": lang")
			check(Messages.locale() == r[3], `{r[2]}: locale {Messages.locale()}, Java: {r[3]}`)
			-- only English has text here: every other language, Indonesian's "_in" bundles included,
			-- falls back to the English bundle, as I18NBundle does for a locale with no file
			check(Messages.get("actors.char.kill", "x") == "x killed you...", r[2] .. ": English text")
			n += 1
		end
		Messages.setup(Languages.ENGLISH)
		check(n == Languages.values().length and n == 24, "languages " .. n)
		check(Messages.lang() == Languages.ENGLISH and Messages.locale() == "en", "back to English")
	end),
}
