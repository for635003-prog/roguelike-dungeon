-- The original's translations (issue #143): every language the original ships, converted by
-- tools/messages/convert.py into src/lang, read through Messages as the original reads it.
-- tests/fixtures/messages_translations.txt is printed by tools/oracle/MessagesOracle.java
-- (translations mode) from the original compiled unchanged, reading its own bundles through
-- libGDX: for each language, the keys of its own files, every English key resolved through
-- Messages.get (digested, and how many fell back to English), the locale and its number symbols,
-- formatted numbers, and the case functions over every short string. This game's own texts are
-- off for the comparison (src/shared/Rebrand) and checked by their own test.
local L = require("../lib/load")
local fs = require("@lune/fs")
local J = L.shared("J")

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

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
local Rebrand = J.Rebrand
Rebrand.ON = false

local CODES = L.langs()
for _, code in CODES do
	Messages.addFiles(L.lang(code))
end

-- the fixture, by tag, as tab-separated fields with the escapes undone
local function unesc(s: string): string
	local out, i = {}, 1
	while i <= #s do
		local c = string.sub(s, i, i)
		if c == "\\" then
			local n = string.sub(s, i + 1, i + 1)
			if n == "u" then
				table.insert(out, utf8.char(tonumber(string.sub(s, i + 2, i + 5), 16) :: number))
				i += 6
			else
				table.insert(out, if n == "t" then "\t" elseif n == "n" then "\n" elseif n == "r" then "\r" else n)
				i += 2
			end
		else
			table.insert(out, c)
			i += 1
		end
	end
	return table.concat(out)
end

local fixture: { [string]: { { string } } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/messages_translations.txt"), "[^\n]+") do
	local fields = string.split(line, "\t")
	local tag = fields[1]
	fixture[tag] = fixture[tag] or {}
	table.insert(fixture[tag], fields)
end

-- String.hashCode over UTF-16 units, as a signed int, and the 31 * h + x fold the oracle uses
local TWO32 = 4294967296
local function units(s: string): { number }
	local out = {}
	for _, c in utf8.codes(s) do
		if c >= 0x10000 then
			c -= 0x10000
			table.insert(out, 0xD800 + c // 0x400)
			table.insert(out, 0xDC00 + c % 0x400)
		else
			table.insert(out, c)
		end
	end
	return out
end
local function fold(h: number, x: number): number
	return (31 * h + x) % TWO32
end
local function signed(h: number): number
	return if h >= 2 ^ 31 then h - TWO32 else h
end
local function hashCode(s: string): number
	local h = 0
	for _, u in units(s) do
		h = fold(h, u)
	end
	return signed(h)
end

-- the language of a Languages constant name
local function language(name: string): any
	return (Languages :: any)[name]
end

-- the English keys of each of the nine bundles, sorted (TreeSet<String>: the keys are ASCII)
local englishKeys: { { string } } = {}
do
	local files = L.shared("spd/messages/properties/files")
	local paths = {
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
	for i, path in paths do
		local keys, seen = {}, {}
		for _, part in files[path]() do
			for k in part do
				if not seen[k] then
					seen[k] = true
					table.insert(keys, k)
				end
			end
		end
		table.sort(keys)
		englishKeys[i] = keys
	end
end
local BUNDLE_NAMES = { "actors", "items", "journal", "levels", "misc", "plants", "scenes", "ui", "windows" }

local tests = {}

-- the English text of every key, for the fallback counts
local englishText: { [string]: string } = {}
do
	Messages.setup(Languages.ENGLISH)
	for _, keys in englishKeys do
		for _, k in keys do
			englishText[k] = Messages.get(k)
		end
	end
end

-- B: the keys of each language's own file in each bundle, as libGDX's PropertiesUtils read them
tests["every language has the keys of the original's files"] = function()
	local seen = 0
	for _, f in fixture.B do
		local name, bundle, count = f[2], tonumber(f[3]) :: number, tonumber(f[4]) :: number
		local l = language(name)
		if l == Languages.ENGLISH then
			continue
		end
		local code = l:code()
		local parts = L.lang(code)["messages/" .. BUNDLE_NAMES[bundle] .. "/" .. BUNDLE_NAMES[bundle] .. "_" .. code]
		check(parts ~= nil, `{code}: no {BUNDLE_NAMES[bundle]} bundle`)
		local keys = {}
		local n = 0
		for _, part in parts do
			for k in part do
				if not keys[k] then
					keys[k] = true
					n += 1
				end
			end
		end
		check(n == count, `{code} {BUNDLE_NAMES[bundle]}: {n} keys, the original's file has {count}`)
		seen += 1
	end
	check(seen == 23 * 9, `{seen} language bundles checked`)
	check(#CODES == 23, `{#CODES} languages in src/lang`)
end

-- U and H: Messages.setup for each language, then every English key through Messages.get
tests["every key resolves as in the original, falling back to English"] = function()
	local digests: { [string]: { [number]: { number } } } = {}
	for _, f in fixture.H do
		digests[f[2]] = digests[f[2]] or {}
		digests[f[2]][tonumber(f[3]) :: number] = { tonumber(f[4]) :: number, tonumber(f[5]) :: number }
	end
	local locales: { [string]: string } = {}
	for _, f in fixture.U do
		locales[f[2]] = f[3]
	end
	local bad = {}
	for name, byBundle in digests do
		local l = language(name)
		Messages.setup(l)
		check(Messages.locale() == locales[name], `{name}: locale {Messages.locale()}, the original's {locales[name]}`)
		for bundle, want in byBundle do
			local h, same = 0, 0
			for _, k in englishKeys[bundle] do
				local v = Messages.get(k)
				h = fold(h, hashCode(v) % TWO32)
				if v == englishText[k] then
					same += 1
				end
			end
			if signed(h) ~= want[1] or same ~= want[2] then
				table.insert(
					bad,
					`{name} {BUNDLE_NAMES[bundle]}: digest {signed(h)} with {same} in English, want {want[1]} with {want[2]}`
				)
			end
		end
	end
	Messages.setup(Languages.ENGLISH)
	check(#bad == 0, table.concat(bad, "\n"))
end

-- E: a few keys in full
tests["sample texts read in full"] = function()
	for _, f in fixture.E do
		Messages.setup(language(f[2]))
		local got, want = Messages.get(f[3]), unesc(f[4])
		check(got == want, `{f[2]} {f[3]}:\n got  {got}\n want {want}`)
	end
	Messages.setup(Languages.ENGLISH)
end

-- N: DecimalFormatSymbols of each language's locale
tests["number symbols are the locale's"] = function()
	for _, f in fixture.N do
		Messages.setup(language(f[2]))
		local sym = Messages.LOCALES[Messages.locale()] or { grouping = ",", decimal = ".", minus = "-" }
		local function cp(s: string): number
			return utf8.codepoint(s, 1)
		end
		check(
			cp(sym.grouping) == tonumber(f[3]) and cp(sym.decimal) == tonumber(f[4]) and cp(sym.minus) == tonumber(f[5]),
			`{f[2]}: symbols {cp(sym.grouping)} {cp(sym.decimal)} {cp(sym.minus)}, want {f[3]} {f[4]} {f[5]}`
		)
		check(f[6] == "48", `{f[2]}: zero digit {f[6]}`)
	end
	Messages.setup(Languages.ENGLISH)
end

-- a float from its bits, a double from its hex bits
local function float(bits: number): number
	return (string.unpack("<f", string.pack("<I4", bits % TWO32)))
end
local function double(hex: string): number
	local hi = tonumber(string.sub(string.rep("0", 16 - #hex) .. hex, 1, 8), 16) :: number
	local lo = tonumber(string.sub(string.rep("0", 16 - #hex) .. hex, 9, 16), 16) :: number
	return (string.unpack("<d", string.pack("<I4I4", lo, hi)))
end
local function args(s: string): { any }
	local out = {}
	if s == "" then
		return out
	end
	for _, a in string.split(s, "|") do
		local kind, v = string.sub(a, 1, 1), string.sub(a, 3)
		if kind == "i" then
			table.insert(out, tonumber(v))
		elseif kind == "f" then
			table.insert(out, float(tonumber(v) :: number))
		else
			table.insert(out, v)
		end
	end
	return out
end

-- Q and Y: Messages.format and decimalFormat in each language's locale
tests["numbers are formatted in the locale"] = function()
	local bad = {}
	for _, f in fixture.Q do
		Messages.setup(language(f[2]))
		local a = args(f[4])
		local got, want = Messages.format(unesc(f[3]), table.unpack(a)), unesc(f[5])
		if got ~= want then
			table.insert(bad, `{f[2]} format {f[3]} {f[4]}: got {got}, want {want}`)
		end
	end
	for _, f in fixture.Y do
		Messages.setup(language(f[2]))
		local got, want = Messages.decimalFormat("#.##", double(f[3])), unesc(f[4])
		if got ~= want then
			table.insert(bad, `{f[2]} decimalFormat {f[3]}: got {got}, want {want}`)
		end
	end
	Messages.setup(Languages.ENGLISH)
	check(#bad == 0, table.concat(bad, "\n"))
end

-- C and X: upperCase, lowerCase, capitalize and titleCase in each language's locale
tests["case follows the language's locale"] = function()
	local bad = {}
	for _, f in fixture.C do
		Messages.setup(language(f[2]))
		local hu, hl, hc, ht, count = 0, 0, 0, 0, 0
		local done = {}
		for _, keys in englishKeys do
			for _, k in keys do
				local v = Messages.get(k)
				if #units(v) > 60 or string.find(v, "\n", 1, true) or done[k] then
					continue
				end
				done[k] = true
				hu = fold(hu, hashCode(Messages.upperCase(v)) % TWO32)
				hl = fold(hl, hashCode(Messages.lowerCase(v)) % TWO32)
				hc = fold(hc, hashCode(Messages.capitalize(v)) % TWO32)
				ht = fold(ht, hashCode(Messages.titleCase(v)) % TWO32)
				count += 1
			end
		end
		local got = `{signed(hu)} {signed(hl)} {signed(hc)} {signed(ht)} {count}`
		local want = `{f[3]} {f[4]} {f[5]} {f[6]} {f[7]}`
		if got ~= want then
			table.insert(bad, `{f[2]}: upper lower capitalize title count {got}, want {want}`)
		end
	end
	-- written inputs, where every character is one the bundles use (properties/case.luau maps those)
	local case = L.shared("spd/messages/properties/case")
	for _, f in fixture.X do
		local input = unesc(f[3])
		local known = true
		for _, c in utf8.codes(input) do
			local ch = utf8.char(c)
			if c >= 0x80 and case.upper[ch] == nil and case.lower[ch] == nil and case.kind[ch] == nil then
				known = false
			end
		end
		if not known then
			continue
		end
		Messages.setup(language(f[2]))
		local got = {
			Messages.upperCase(input),
			Messages.lowerCase(input),
			Messages.capitalize(input),
			Messages.titleCase(input),
		}
		for i = 1, 4 do
			if got[i] ~= unesc(f[3 + i]) then
				table.insert(bad, `{f[2]} {input} ({i}): got {got[i]}, want {unesc(f[3 + i])}`)
			end
		end
	end
	Messages.setup(Languages.ENGLISH)
	check(#bad == 0, table.concat(bad, "\n"))
end

-- A first run picks the language from the player's Roblox locale (src/shared/Platform/Locale)
-- through the original's Languages.matchLocale.
tests["the Roblox locale picks the language"] = function()
	local Locale = L.shared("Platform/Locale")
	local cases = {
		{ "en-us", "en_US", "ENGLISH" },
		{ "ru-ru", "ru_RU", "RUSSIAN" },
		{ "pt-br", "pt_BR", "PORTUGUESE" },
		{ "zh-cn", "zh_CN_#Hans", "CHI_SMPL" },
		{ "zh-cjv", "zh_CN_#Hans", "CHI_SMPL" },
		{ "zh-tw", "zh_TW_#Hant", "CHI_TRAD" },
		{ "zh-hk", "zh_HK_#Hant", "CHI_TRAD" },
		{ "zh-hant", "zh__#Hant", "CHI_TRAD" },
		{ "es-es", "es_ES", "SPANISH" },
		{ "es-mx", "es_MX", "SPANISH" },
		{ "de-de", "de_DE", "GERMAN" },
		{ "fr-fr", "fr_FR", "FRENCH" },
		{ "ja-jp", "ja_JP", "JAPANESE" },
		{ "ko-kr", "ko_KR", "KOREAN" },
		{ "id-id", "in_ID", "INDONESIAN" },
		{ "tr-tr", "tr_TR", "TURKISH" },
		{ "it-it", "it_IT", "ITALIAN" },
		{ "pl-pl", "pl_PL", "POLISH" },
		{ "vi-vn", "vi_VN", "VIETNAMESE" },
		{ "uk-ua", "uk_UA", "UKRANIAN" },
		{ "ar-001", "ar_001", "ARABIC" },
		{ "cs-cz", "cs_CZ", "CZECH" },
		{ "nl-nl", "nl_NL", "DUTCH" },
		{ "sv-se", "sv_SE", "SWEDISH" },
		{ "hu-hu", "hu_HU", "HUNGARIAN" },
		{ "el-gr", "el_GR", "GREEK" },
		{ "be-by", "be_BY", "BELARUSIAN" },
		{ "th-th", "th_TH", "ENGLISH" },
		{ "fil-ph", "fil_PH", "ENGLISH" },
		{ "", "en", "ENGLISH" },
	}
	for _, c in cases do
		local locale = Locale.fromRoblox(c[1])
		check(locale == c[2], `{c[1]}: locale {locale}, want {c[2]}`)
		local l = Languages.matchLocale(locale)
		check(l == language(c[3]), `{c[1]}: {l:name()}, want {c[3]}`)
	end
	-- what the original's matchLocale gives for the same Locale strings, from the languages fixture
	for line in string.gmatch(fs.readFile("tests/fixtures/messages_languages.txt"), "[^\n]+") do
		local f = string.split(line, "\t")
		if f[1] == "M" and f[2] ~= "" then
			check(Languages.matchLocale(f[2]):name() == f[4], `matchLocale {f[2]}: want {f[4]}`)
		end
	end
end

-- Every character of every shipped text has a glyph: the smooth font's (Roblox's own text) for
-- what the original gives droid_sans, otherwise the baked pixel font's, among the glyphs a font
-- holds in that language (Fonts.setLanguage: the base and the language's extra). The only
-- exceptions are the characters the original cannot draw either (Index.missing: pixel_font.ttf
-- lacks them and droid_sans is not asked). The check covers the system font turned off, where
-- even Chinese text draws its Latin letters with the pixel font.
tests["every character of every translation has a glyph"] = function()
	local Fonts = J.Fonts
	local Index = L.shared("Assets/Fonts/Index")
	local baked, missing = {}, {}
	for _, c in utf8.codes(Index.chars) do
		baked[c] = true
	end
	for _, c in utf8.codes(Index.missing) do
		missing[c] = true
	end
	local held = function(code: string): { [number]: boolean }
		local set = {}
		for _, c in utf8.codes(Index.base) do
			check(baked[c], `base character {c} is not baked`)
			set[c] = true
		end
		for _, c in utf8.codes(Index.extra[code] or "") do
			check(baked[c], `{code} character {c} is not baked`)
			set[c] = true
		end
		return set
	end
	local bad = {}
	local checked = 0
	local function cover(code: string, text: string, set: { [number]: boolean }, where: string)
		for _, c in utf8.codes(text) do
			if c < 0x20 or set[c] or missing[c] then
				continue
			end
			if Fonts.isSmooth(utf8.char(c)) then
				continue
			end
			table.insert(bad, `{code} {where}: U+{string.format("%04X", c)} ({utf8.char(c)}) has no glyph`)
			if #bad > 20 then
				error(table.concat(bad, "\n"))
			end
		end
		checked += 1
	end
	-- English and this game's own English texts
	local enSet = held("en")
	local files = L.shared("spd/messages/properties/files")
	for _, parts in files do
		for _, part in parts() do
			for k, v in part do
				cover("en", v, enSet, k)
			end
		end
	end
	for _, code in CODES do
		local set = held(code)
		for _, parts in L.lang(code) do
			for _, part in parts do
				for k, v in part do
					cover(code, v, set, k)
				end
			end
		end
		-- every language's name, which the language window shows in any language
		for _, l in Languages.values() do
			cover(code, l:nativeName(), set, "name of " .. l:name())
		end
		-- the symbols its numbers are formatted with
		Messages.setup(Languages.matchCode(code))
		local sym = Messages.LOCALES[Messages.locale()]
		if sym ~= nil then
			cover(code, sym.grouping .. sym.decimal .. sym.minus, set, "number symbols")
		end
	end
	Messages.setup(Languages.ENGLISH)
	check(#bad == 0, table.concat(bad, "\n"))
	check(checked > 110000, `{checked} texts checked`)
	-- what the original cannot draw is few and known: a combining dot and diaeresis, a joiner, the
	-- per mille sign and an emoji
	check(utf8.len(Index.missing) <= 5, "missing glyphs: " .. Index.missing)
end

-- This game's own texts (assets/messages/own, tools/messages/own-strings.md) in every language:
-- each text that names the game and each text the port adds reads its translation, not the
-- English under it; a text whose English does not name Shattered Pixel Dungeon does not name it
-- in any language either (nor by the names the original's translators gave it), and the yellow
-- highlight markers stay paired. Greek also replaces the two daily-run texts that name the
-- original only in Greek.
tests["this game's own texts are translated into every language"] = function()
	local KEYS = {
		"roguelike.aboutscene.body",
		"roguelike.changesscene.intro",
		"roguelike.revive.button",
		"roguelike.revive.revived",
	}
	for k in Rebrand.TEXTS do
		table.insert(KEYS, k)
	end
	table.sort(KEYS)
	check(#KEYS == 14, `{#KEYS} own texts to translate`)
	local ORIGINAL_NAMES = { "Shattered", "破碎", "섀터드", "녹픽던" }
	Rebrand.ON = true
	local ok, err = pcall(function()
		Messages.setup(Languages.ENGLISH)
		local english = {}
		for _, k in KEYS do
			english[k] = Messages.get(k)
		end
		local bad = {}
		for _, code in CODES do
			local l = Languages.matchCode(code)
			Messages.setup(l)
			local keys = table.clone(KEYS)
			if code == "el" then
				table.insert(keys, "scenes.heroselectscene.daily_desc")
				table.insert(keys, "scenes.heroselectscene.daily_nowin")
			end
			for _, k in keys do
				local text = Messages.get(k)
				if english[k] ~= nil and text == english[k] then
					table.insert(bad, `{code} {k}: still English`)
				end
				local _, marks = string.gsub(text, "_", "")
				if marks % 2 ~= 0 then
					table.insert(bad, `{code} {k}: unpaired _`)
				end
				if english[k] == nil or not string.find(english[k], "Shattered", 1, true) then
					for _, name in ORIGINAL_NAMES do
						if string.find(text, name, 1, true) then
							table.insert(bad, `{code} {k}: names the original ({name})`)
						end
					end
				end
			end
		end
		check(#bad == 0, table.concat(bad, "\n"))
	end)
	Messages.setup(Languages.ENGLISH)
	Rebrand.ON = false
	if not ok then
		error(err, 0)
	end
end

-- Every language is complete (issue #188): with this game's own bundle read, every English key of
-- the nine bundles reads in the language, not in English. The original's translators left some
-- texts out or in English; the own bundle (assets/messages/own/own_<code>.properties) fills them.
-- A text may read as the English only when it has no letters (DM-300, "...", "???") or when the
-- language writes it the same (tests/fixtures/translations_same_as_english.txt: names, shared
-- words, the bundle's own loanwords); a listed text that no longer reads as the English is
-- reported too, so the list cannot go stale.
tests["every English text reads in every language"] = function()
	local same: { [string]: { [string]: boolean } } = {}
	for line in string.gmatch(fs.readFile("tests/fixtures/translations_same_as_english.txt"), "[^\n]+") do
		if string.sub(line, 1, 1) ~= "#" then
			local f = string.split(line, "\t")
			same[f[1]] = same[f[1]] or {}
			same[f[1]][f[2]] = true
		end
	end
	local function noLetters(s: string): boolean
		local rest = string.gsub(string.gsub(s, "DM%-%d+", ""), "%%%d*%$?[sd]", "")
		return string.find(rest, "%a") == nil
	end
	Rebrand.ON = true
	local ok, err = pcall(function()
		Messages.setup(Languages.ENGLISH)
		local english = {}
		for _, keys in englishKeys do
			for _, k in keys do
				english[k] = Messages.get(k)
			end
		end
		local bad, checked = {}, 0
		for _, code in CODES do
			Messages.setup(Languages.matchCode(code))
			local listed = same[code] or {}
			for _, keys in englishKeys do
				for _, k in keys do
					local text = Messages.get(k)
					checked += 1
					if text == english[k] and not noLetters(text) and not listed[k] then
						table.insert(bad, `{code} {k}: reads in English`)
					elseif text ~= english[k] and listed[k] then
						table.insert(bad, `{code} {k}: listed as the same as English, but translated`)
					end
				end
			end
		end
		check(#bad == 0, table.concat(bad, "\n"))
		local total = 0
		for _, keys in englishKeys do
			total += #keys
		end
		check(total > 4900 and checked == 23 * total, `{checked} texts checked`)
	end)
	Messages.setup(Languages.ENGLISH)
	Rebrand.ON = false
	if not ok then
		error(err, 0)
	end
end

-- With every text filled in, the language window shows every language as complete; the
-- original's statuses (X_UNFINISH, __UNREVIEW for the community bundles alone) stay in
-- Languages and are what it returns while a spec compares the port with the original.
tests["every language is shown complete"] = function()
	local original = {}
	for _, l in Languages.values() do
		original[l:name()] = l:status()
	end
	check(original.RUSSIAN == Languages.Status.X_UNFINISH, "the original's Russian status")
	Rebrand.ON = true
	local bad, n = {}, 0
	for _, l in Languages.values() do
		n += 1
		if l:status() ~= Languages.Status.O_COMPLETE then
			table.insert(bad, l:name())
		end
	end
	Rebrand.ON = false
	check(#bad == 0, "not complete: " .. table.concat(bad, ", "))
	check(n == 24, `{n} languages`)
end

return tests
