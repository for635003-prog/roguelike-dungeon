-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/messages/Messages.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The original's text lookup. Its bundles are the original's .properties files converted to data
-- by tools/messages/convert.py; the part of libGDX's I18NBundle that Messages uses is kept here as
-- `createBundle`/`bundleGet`, and the parts of java.util.Formatter and java.text.DecimalFormat it
-- needs that src/shared/java does not have are `checkFormat` and `DecimalFormat` below. Checked
-- against the compiled original by tests/spec/messages.spec.luau and translations.spec.luau
-- (tools/oracle/MessagesOracle.java).
--
-- Where the bundles come from (issue #143): English (properties/) is in every client. Every other
-- language the original ships is on the server (src/lang, ServerStorage) and reaches a client
-- only when it is chosen: `Messages.addFiles` takes a language's bundles, `Messages.available`
-- says whether a language's bundles are here, and `Messages.whenAvailable` runs a function once
-- they are, through `Messages.loader` (the client's: it asks the server; none in Lune, where specs
-- add the languages they read). Messages.setup is the original's and reads only what is here: a
-- language whose bundles have not arrived reads the English base, as the original does for a
-- language without files.
--
-- This game's own texts (src/shared/Rebrand) are a tenth bundle, "own", read first while
-- Rebrand.ON is set: the chosen language's own file with the English one as its parent.
--
-- Differences from Java, all from Luau having one number type and byte strings:
-- - a whole number passed for %d is an int even where Java would pass 3.0f and throw, and any
--   number passed for %f is a float even where Java would pass an int and throw;
-- - a date or time conversion (%tH) throws for any argument but nil, as it does in Java for an
--   int, a float or a string (the original formats no dates);
-- - what Jm.format does not render (%o, %g, %a, %h, %S, %C, %E, %G, %A, %H, the '(' flag and the
--   flags of %e) comes out as written, where Java prints the value, and an error inside Jm.format
--   is reported as a formatting error, where Java's catch takes only an IllegalFormatException;
-- - decimalFormat reads a double of 2^53 (about 9e15) or more as its shortest digits padded with
--   zeros, where FloatingDecimal gives more of the exact integer (87767213700226144 with "#.##" is
--   87767213700226140 here); the original formats no such numbers;
-- - upper- and lower-casing map the characters the bundles use (properties/case.luau, made from
--   Unicode's full case mappings), with the Turkish dotted and dotless i in Turkish and the final
--   sigma where a word ends; other characters keep their case;
-- - the locale's number symbols (LOCALES below) are the JDK's for the locales the languages give;
--   Java's Formatter takes the decimal separator, the grouping separator and the zero digit from
--   them, DecimalFormat also the minus sign;
-- - a Locale is kept as its Locale.toString() form ("en", "zh_TW_#Hant").
-- The private statics bundles (ArrayList), formatters (HashMap) and noCaps (HashSet) are plain
-- tables: nothing outside this module sees them, and they are only walked in order or looked up.

local J = require(script.Parent.Parent.Parent.J)
local Class = require(script.Parent.Parent.Parent.Class)
local Jm = require(script.Parent.Parent.Parent.java.Jm)
local JArray = require(script.Parent.Parent.Parent.java.JArray)
local Case = require(script.Parent.properties.case)

-- the modules of each bundle, by path (properties.files: a function that requires the parts),
-- with the languages added since
local files: { [string]: () -> { { [string]: string } } } = table.clone(require(script.Parent.properties.files))

--[[
	Simple wrapper class for libGDX I18NBundles.

	The core idea here is that each string resource's key is a combination of the class definition and a local value.
	An object or static method would usually call this with an object/class reference (usually its own) and a local key.
	This means that an object can just ask for "name" rather than, say, "items.weapon.enchantments.death.name"
]]
local Messages = Class.new("com.shatteredpixel.shatteredpixeldungeon.messages.Messages")

local bundles: { any } = {}
local lang: any = nil
local locale: string = nil :: any

Messages.NO_TEXT_FOUND = "!!!NO TEXT FOUND!!!"
local NO_TEXT_FOUND = Messages.NO_TEXT_FOUND

function Messages.lang(): any
	return lang
end

function Messages.locale(): string
	return locale
end

-- ---------- the locale's number symbols ----------

-- DecimalFormatSymbols.getInstance(locale) for the locales Messages.setup gives (JDK 21, checked by
-- translations.spec against tools/oracle/MessagesOracle.java): the grouping separator, the decimal
-- separator and the minus sign. Every one has the zero digit '0'. Locales not listed use English's.
type Symbols = { grouping: string, decimal: string, minus: string }
local EN_SYMBOLS: Symbols = { grouping = ",", decimal = ".", minus = "-" }
local DOT_COMMA: Symbols = { grouping = ".", decimal = ",", minus = "-" }
local SPACE_COMMA: Symbols = { grouping = "\u{A0}", decimal = ",", minus = "-" }
local LOCALES: { [string]: Symbols } = {
	ru = SPACE_COMMA,
	es = DOT_COMMA,
	pt = DOT_COMMA,
	fr = { grouping = "\u{202F}", decimal = ",", minus = "-" },
	de = DOT_COMMA,
	pl = SPACE_COMMA,
	it = DOT_COMMA,
	tr = DOT_COMMA,
	vi = DOT_COMMA,
	uk = SPACE_COMMA,
	id = DOT_COMMA,
	cs = SPACE_COMMA,
	nl = DOT_COMMA,
	sv = { grouping = "\u{A0}", decimal = ",", minus = "\u{2212}" },
	hu = SPACE_COMMA,
	el = DOT_COMMA,
	be = SPACE_COMMA,
	eo = SPACE_COMMA,
}
Messages.LOCALES = LOCALES

local function symbols(): Symbols
	return LOCALES[locale] or EN_SYMBOLS
end

-- ---------- libGDX I18NBundle, as Messages uses it ----------

-- the merged key/value table of each loaded .properties file, by path without the extension
local loaded: { [string]: { [string]: string } } = {}

local function loadProperties(path: string): { [string]: string }?
	local cached = loaded[path]
	if cached then
		return cached
	end
	local parts = files[path]
	if parts == nil then
		return nil
	end
	local properties = {}
	for _, part in parts() do
		for k, v in part do
			properties[k] = v
		end
	end
	loaded[path] = properties
	return properties
end

-- I18NBundle.createBundle(file, locale): the locale's file with the base file as its parent, or
-- the base file alone when the locale has none. ("" is Locale.ROOT, which loads the base file
-- only.) The original then also tries the device's default locale, which finds nothing more:
-- every language Languages lists has all nine files, and Indonesian's ("_in" read as a base with
-- the locale "id") has no file for any other locale either.
local function createBundle(file: string, bundleLocale: string): any
	local base = loadProperties(file)
	if base == nil then
		error(
			"MissingResourceException: Can't find bundle for base file handle " .. file .. ", locale " .. bundleLocale
		)
	end
	local baseBundle = { properties = base, parent = nil }
	if bundleLocale ~= "" then
		local own = loadProperties(file .. "_" .. bundleLocale)
		if own then
			return { properties = own, parent = baseBundle }
		end
	end
	return baseBundle
end

-- ---------- the languages a client has ----------

-- Adds bundles: `more` maps a bundle path ("messages/ui/ui_ru") to its parts, the tables of a
-- language's modules (src/lang/<code>), in order. Text already read for a path is dropped.
function Messages.addFiles(more: { [string]: { { [string]: string } } })
	for path, parts in more do
		files[path] = function()
			return parts
		end
		loaded[path] = nil
	end
end

-- The bundle file name suffix of a language (Messages.setup's bundle locale; "in" for
-- Indonesian, whose files the original reads as the base), or "" for English.
local function suffixOf(l: any): string
	if l == J.Languages.ENGLISH then
		return ""
	end
	return "_" .. l:code()
end
Messages.suffixOf = suffixOf

-- Whether a language's bundles are here: English always, any other once its bundles were added.
function Messages.available(l: any): boolean
	local suffix = suffixOf(l)
	return suffix == "" or files["messages/actors/actors" .. suffix] ~= nil
end

-- Set by the client: loader(language, done) fetches a language's bundles, adds them
-- (Messages.addFiles) and calls done(ok) on the render thread. Nil where every language that is
-- read has been added (Lune).
Messages.loader = nil :: ((any, (boolean) -> ()) -> ())?

-- the number of the latest whenAvailable call: only the latest one's `fn` runs
local latestRequest = 0

-- Runs `fn` once the language's bundles are here: at once when they are (or when there is no
-- loader to fetch them), otherwise when the loader is done, whether or not it got them (the
-- language then reads the English base, as one without files does). Only the latest call counts:
-- a call made while an earlier one waits drops the earlier one's `fn`, so a language that arrives
-- late never overrides a newer pick (in the original the change runs at once, inside the click).
-- Returns whether `fn` waits for the text.
function Messages.whenAvailable(l: any, fn: () -> ()): boolean
	latestRequest += 1
	local request = latestRequest
	local loader = Messages.loader
	if Messages.available(l) or loader == nil then
		fn()
		return false
	end
	loader(l, function(_ok: boolean)
		if request == latestRequest then
			fn()
		end
	end)
	return true
end

-- I18NBundle.get(key) with setExceptionOnMissingKey(false): a missing key gives "???key???".
local function bundleGet(b: any, key: string): string
	local result = b.properties[key]
	if result == nil then
		if b.parent ~= nil then
			result = bundleGet(b.parent, key)
		end
		if result == nil then
			return "???" .. key .. "???"
		end
	end
	return result
end

-- Locale.getLanguage() of `new Locale(code)`: Java 17 and later give the current ISO code for the
-- old "in" (Indonesian), which is why setup checks for "id".
local function languageOf(code: string): string
	return if code == "in" then "id" else code
end

--[[
	Setup Methods
]]

local prop_files: any = nil

-- this game's own bundle (assets/messages/own) and the one Messages.setup made of it
local OWN = "messages/own/own"
local ownBundle: any = nil

local formatters: { [string]: any } = nil :: any

-- the static field initializer of prop_files (it needs Assets), then the static block
function Messages.__clinit()
	local Assets = J.Assets
	prop_files = JArray.of(
		Assets.Messages.ACTORS,
		Assets.Messages.ITEMS,
		Assets.Messages.JOURNAL,
		Assets.Messages.LEVELS,
		Assets.Messages.MISC,
		Assets.Messages.PLANTS,
		Assets.Messages.SCENES,
		Assets.Messages.UI,
		Assets.Messages.WINDOWS
	)

	formatters = {}
	Messages.setup(J.SPDSettings.language())
end

function Messages.setup(l: any)
	local Languages = J.Languages
	--seeing as missing keys are part of our process, this is faster than throwing an exception
	-- (I18NBundle.setExceptionOnMissingKey(false): bundleGet above)

	--store language and locale info for various string logic
	lang = l
	-- the glyphs the baked fonts hold from now on (Gfx/Fonts; not in the original, whose fonts
	-- have every glyph a font file has)
	J.Fonts.setLanguage(l:code())
	local bundleLocal
	if l == Languages.ENGLISH then
		locale = "en" -- Locale.ENGLISH
		bundleLocal = "" --english is source, uses root locale for fetching bundle
	else
		locale = languageOf(l:code())
		bundleLocal = locale
		--Currently we use English numerals (0-9) in Arabic, so we want English here
		if l == Languages.ARABIC then
			locale = "en"
		end
	end
	table.clear(formatters)

	bundles = {}
	for _, file in prop_files do
		if bundleLocal == "id" then
			--This is a really silly hack to fix some platforms using "id" for indonesian and some using "in" (Android 14- mostly).
			--So if we detect "id" then we treat "###_in" as the base bundle so that it gets loaded instead of English.
			-- (Until the _in bundles have reached the client there is no "###_in" here, and
			-- Indonesian reads the English base, as every language without text here does.)
			local base = if files[file .. "_in"] ~= nil then file .. "_in" else file
			table.insert(bundles, createBundle(base, bundleLocal))
		else
			table.insert(bundles, createBundle(file, bundleLocal))
		end
	end

	-- this game's own texts: the language's own file over the English one (no "in" hack: the own
	-- base is English, which a missing own key falls back to)
	local ownBase = loadProperties(OWN)
	ownBundle = { properties = ownBase or {}, parent = nil }
	local ownLocal = if l == Languages.ENGLISH then nil else loadProperties(OWN .. "_" .. l:code())
	if ownLocal ~= nil then
		ownBundle = { properties = ownLocal, parent = ownBundle }
	end
end

--[[
	Resource grabbing methods
]]

-- String.length(): UTF-16 code units
local function length(s: string): number
	if not string.find(s, "[\128-\255]") then
		return #s
	end
	local n = 0
	for _, c in utf8.codes(s) do
		n += if c >= 0x10000 then 2 else 1
	end
	return n
end

local function getFromBundle(key: string): string?
	-- this game's own text where the original's names Shattered Pixel Dungeon as this game, and
	-- the texts the port adds (src/shared/Rebrand; docs/PORTING.md section 9)
	if J.Rebrand.ON and ownBundle ~= nil then
		local b = ownBundle
		while b ~= nil do
			local own = b.properties[key]
			if own ~= nil then
				return own
			end
			b = b.parent
		end
	end
	local result
	for _, b in bundles do
		result = bundleGet(b, key)
		--if it isn't the return string for no key found, return it
		if length(result) ~= length(key) + 6 or not string.find(result, key, 1, true) then
			return result
		end
	end
	return nil
end

local PREFIX = "com%.shatteredpixel%.shatteredpixeldungeon%."

-- get(Class c, String k, Object... args)
local function getClass(c: any, k: string, ...: any): string
	local key
	if c ~= nil then
		key = (string.gsub(Class.name(c), PREFIX, ""))
		key ..= "." .. k
	else
		key = k
	end

	-- key.toLowerCase(Locale.ENGLISH)
	local value = getFromBundle(string.lower(key))
	if value ~= nil then
		if select("#", ...) > 0 then
			return Messages.format(value, ...)
		else
			return value
		end
	else
		--this is so child classes can inherit properties from their parents.
		--in cases where text is commonly grabbed as a utility from classes that aren't mean to be instantiated
		--(e.g. flavourbuff.dispTurns()) using .class directly is probably smarter to prevent unnecessary recursive calls.
		local super = if c ~= nil then rawget(c, "super") else nil
		if super ~= nil then
			return getClass(super, k, ...)
		else
			return NO_TEXT_FOUND
		end
	end
end

-- The three overloads: get(String key, Object... args) when the first argument is a string,
-- get(Class c, String k, Object... args) when it is a class (or nil, a null class), and
-- get(Object o, String k, Object... args) for any other object, which asks with o.getClass().
-- (A number or boolean is a java.lang class, which no bundle has text for.)
function Messages.get(o: any, ...: any): string
	if type(o) == "string" then
		return getClass(nil, o, ...)
	elseif o ~= nil and type(o) ~= "table" then
		return NO_TEXT_FOUND
	elseif o ~= nil and rawget(o, "__fullName") == nil then
		return getClass(Class.of(o), ...)
	end
	return getClass(o, ...)
end

--[[
	String Utility Methods
]]

-- ---------- java.util.Formatter's checks ----------

-- java.util.Formatter throws an IllegalFormatException where Jm.format just carries on: a % that
-- starts no valid specifier, flags a conversion does not take, a missing argument, an argument of
-- the wrong type. checkFormat makes the same checks (Formatter.parse, the FormatSpecifier
-- constructor and its print methods, in that order) and errors where Java would throw, so
-- Messages.format falls back to the bare string exactly where the original does.

local FLAG = { ["-"] = 1, ["#"] = 2, ["+"] = 4, [" "] = 8, ["0"] = 16, [","] = 32, ["("] = 64, ["<"] = 128 }
local LEFT_JUSTIFY, ALTERNATE, PLUS, LEADING_SPACE, ZERO_PAD, GROUP, PARENTHESES, PREVIOUS = 1, 2, 4, 8, 16, 32, 64, 128

local GENERAL, CHARACTER, INTEGER, FLOAT, TEXT = 1, 2, 3, 4, 5
local CONVERSION = {
	b = GENERAL,
	h = GENERAL,
	s = GENERAL,
	c = CHARACTER,
	d = INTEGER,
	o = INTEGER,
	x = INTEGER,
	e = FLOAT,
	g = FLOAT,
	f = FLOAT,
	a = FLOAT,
	["%"] = TEXT,
	n = TEXT,
}
local UPPER_CONVERSION = { B = true, H = true, S = true, C = true, X = true, E = true, G = true, A = true }
-- Formatter.DateTime.isValid: the letters that may follow a 't' or 'T'
local DATE_TIME = {}
for _, c in string.split("HIklMNLQpsSTzZaAbBCdehjmyYrRcDF", "") do
	DATE_TIME[c] = true
end

local function has(flags: number, flag: number): boolean
	return bit32.band(flags, flag) ~= 0
end

local function fail(exception: string)
	error(exception, 0)
end

local function checkBadFlags(flags: number, ...: number)
	for i = 1, select("#", ...) do
		if has(flags, (select(i, ...))) then
			fail("FormatFlagsConversionMismatchException")
		end
	end
end

local function checkNumeric(flags: number, width: number)
	-- '-' and '0' require a width
	if width == -1 and (has(flags, LEFT_JUSTIFY) or has(flags, ZERO_PAD)) then
		fail("MissingFormatWidthException")
	end
	-- bad combination
	if (has(flags, PLUS) and has(flags, LEADING_SPACE)) or (has(flags, LEFT_JUSTIFY) and has(flags, ZERO_PAD)) then
		fail("IllegalFormatFlagsException")
	end
end

-- the digits of a width, precision or index as Integer.parseInt reads them, or nil past the int range
local function parseInt(digits: string): number?
	local n = tonumber(digits) :: number
	return if n <= Jm.INT_MAX then n else nil
end

type Spec = {
	start: number, -- where the specifier's '%' is in the format string
	stop: number, -- and its conversion character
	index: number,
	flags: number,
	width: number,
	precision: number,
	conv: string, -- lower case; for a date or time, the letter after the 't'
	upper: boolean, -- Flags.UPPERCASE: an upper-case conversion, or 'T'
	dt: boolean,
	text: string, -- the specifier without its '%', its index and a '<' flag
	arg: number?, -- the argument it prints (1-based), resolved by checkFormat
}

-- Formatter.parse and the FormatSpecifier constructor.
local function parse(s: string): { Spec }
	local specs = {}
	local i, max = 1, #s
	while i <= max do
		local n = string.find(s, "%", i, true)
		if n == nil then
			break
		end
		local start = n
		i = n + 1
		if i > max then
			fail("UnknownFormatConversionException")
		end
		-- %(\d+\$)?([-#+ 0,(\<]*)?(\d+)?(\.\d+)?([tT])?([a-zA-Z%])
		local pos = i
		local index = 0
		local idx = string.match(s, "^(%d+)%$", pos)
		if idx then
			pos += #idx + 1
			local v = parseInt(idx)
			if v == nil or v <= 0 then
				fail("IllegalFormatArgumentIndexException")
			end
			index = v :: number
		end
		local flagChars = string.match(s, "^[%-#+ 0,(<]*", pos) :: string
		pos += #flagChars
		local width = string.match(s, "^%d+", pos)
		if width then
			pos += #width
		end
		local precision = string.match(s, "^%.(%d+)", pos)
		if precision then
			pos += #precision + 1
		end
		local tT = string.match(s, "^([tT])[a-zA-Z%%]", pos)
		local dt = tT ~= nil
		if dt then
			pos += 1
		end
		local conv = string.match(s, "^[a-zA-Z%%]", pos)
		if conv == nil then
			fail("UnknownFormatConversionException")
		end
		local stop = pos
		i = pos + 1

		local flags = 0
		for k = 1, #flagChars do
			local f = FLAG[string.sub(flagChars, k, k)]
			if has(flags, f) then
				fail("DuplicateFormatFlagsException")
			end
			flags = bit32.bor(flags, f)
		end
		if has(flags, PREVIOUS) then
			index = -1
		end
		local w = -1
		if width then
			local v = parseInt(width)
			if v == nil then
				fail("IllegalFormatWidthException")
			end
			w = v :: number
		end
		local p = -1
		if precision then
			local v = parseInt(precision)
			if v == nil then
				fail("IllegalFormatPrecisionException")
			end
			p = v :: number
		end
		local c = conv :: string
		local upper = tT == "T"
		local kind
		if not dt then
			if CONVERSION[c] == nil and not UPPER_CONVERSION[c] then
				fail("UnknownFormatConversionException")
			end
			if UPPER_CONVERSION[c] then
				upper = true
				c = string.lower(c)
			end
			kind = CONVERSION[c]
			if kind == TEXT then
				index = -2
			end
		end

		if dt then
			-- checkDateTime
			if precision then
				fail("IllegalFormatPrecisionException")
			end
			if not DATE_TIME[c] then
				fail("UnknownFormatConversionException")
			end
			checkBadFlags(flags, ALTERNATE, PLUS, LEADING_SPACE, ZERO_PAD, GROUP, PARENTHESES)
			-- '-' requires a width
			if w == -1 and has(flags, LEFT_JUSTIFY) then
				fail("MissingFormatWidthException")
			end
		elseif kind == GENERAL then
			if (c == "b" or c == "h") and has(flags, ALTERNATE) then
				fail("FormatFlagsConversionMismatchException")
			end
			-- '-' requires a width
			if w == -1 and has(flags, LEFT_JUSTIFY) then
				fail("MissingFormatWidthException")
			end
			checkBadFlags(flags, PLUS, LEADING_SPACE, ZERO_PAD, GROUP, PARENTHESES)
		elseif kind == CHARACTER then
			if precision then
				fail("IllegalFormatPrecisionException")
			end
			checkBadFlags(flags, ALTERNATE, PLUS, LEADING_SPACE, ZERO_PAD, GROUP, PARENTHESES)
			-- '-' requires a width
			if w == -1 and has(flags, LEFT_JUSTIFY) then
				fail("MissingFormatWidthException")
			end
		elseif kind == INTEGER then
			checkNumeric(flags, w)
			if precision then
				fail("IllegalFormatPrecisionException")
			end
			if c == "d" then
				checkBadFlags(flags, ALTERNATE)
			else
				checkBadFlags(flags, GROUP)
			end
		elseif kind == FLOAT then
			checkNumeric(flags, w)
			if c == "a" then
				checkBadFlags(flags, PARENTHESES, GROUP)
			elseif c == "e" then
				checkBadFlags(flags, GROUP)
			elseif c == "g" then
				checkBadFlags(flags, ALTERNATE)
			end
		else -- TEXT
			if precision then
				fail("IllegalFormatPrecisionException")
			end
			if c == "%" then
				if flags ~= LEFT_JUSTIFY and flags ~= 0 then
					fail("IllegalFormatFlagsException")
				end
				-- '-' requires a width
				if w == -1 and has(flags, LEFT_JUSTIFY) then
					fail("MissingFormatWidthException")
				end
			else
				if w ~= -1 then
					fail("IllegalFormatWidthException")
				end
				if flags ~= 0 then
					fail("IllegalFormatFlagsException")
				end
			end
		end
		local text = (string.gsub(flagChars, "<", ""))
			.. (width or "")
			.. (if precision then "." .. precision else "")
			.. (tT or "")
			.. conv :: string
		table.insert(specs, {
			start = start,
			stop = stop,
			index = index,
			flags = flags,
			width = w,
			precision = p,
			conv = c,
			upper = upper,
			dt = dt,
			text = text,
		})
	end
	return specs
end

local function isWhole(v: any): boolean
	return type(v) == "number" and v % 1 == 0
end

-- Formatter.format's walk over the arguments, and the type checks of each print method. Returns
-- the specifiers, each with the argument it prints.
local function checkFormat(format: string, n: number, args: { any }): { Spec }
	local specs = parse(format)
	local last, lasto = -1, -1
	for _, fs in specs do
		local arg
		if fs.index == -2 then -- "%n" or "%%"
			continue
		elseif fs.index == -1 then -- relative index
			if last < 0 or last > n - 1 then
				fail("MissingFormatArgumentException")
			end
			fs.arg = last + 1
		elseif fs.index == 0 then -- ordinary index
			lasto += 1
			last = lasto
			if lasto > n - 1 then
				fail("MissingFormatArgumentException")
			end
			fs.arg = lasto + 1
		else -- explicit index
			last = fs.index - 1
			if last > n - 1 then
				fail("MissingFormatArgumentException")
			end
			fs.arg = last + 1
		end
		arg = args[fs.arg :: number]
		if fs.dt then
			-- printDateTime prints null; an int, a float or a string is no date
			if arg ~= nil then
				fail("IllegalFormatConversionException")
			end
			continue
		end
		local kind = CONVERSION[fs.conv]
		if kind == GENERAL then
			-- printString looks at the flag before the argument (nothing here is a
			-- java.util.Formattable)
			if fs.conv == "s" and has(fs.flags, ALTERNATE) then
				fail("FormatFlagsConversionMismatchException")
			end
		end
		if arg == nil then
			continue -- every print method takes null (nullText below)
		end
		if kind == CHARACTER then
			if not isWhole(arg) then
				fail("IllegalFormatConversionException")
			elseif arg < 0 or arg > 0x10FFFF then
				fail("IllegalFormatCodePointException")
			end
		elseif kind == INTEGER then
			if not isWhole(arg) then
				fail("IllegalFormatConversionException")
			end
			if fs.conv ~= "d" then
				checkBadFlags(fs.flags, PARENTHESES, LEADING_SPACE, PLUS)
			end
		elseif kind == FLOAT then
			if type(arg) ~= "number" then
				fail("IllegalFormatConversionException")
			end
		end
	end
	return specs
end

-- What Java prints for a null argument: printBoolean's "false" for %b, "null" for every other
-- conversion, through FormatSpecifier.print(fmt, String, l): cut to the precision, upper-cased by
-- an upper-case conversion, then padded with spaces to the width (appendJustified).
local function nullText(fs: Spec): string
	local s = if fs.conv == "b" and not fs.dt then "false" else "null"
	if fs.precision ~= -1 and fs.precision < #s then
		s = string.sub(s, 1, fs.precision)
	end
	if fs.upper then
		s = string.upper(s)
	end
	if fs.width ~= -1 and #s < fs.width then
		local pad = string.rep(" ", fs.width - #s)
		s = if has(fs.flags, LEFT_JUSTIFY) then s .. pad else pad .. s
	end
	return s
end

-- The format string Jm.format is given: each specifier that takes an argument names it by the
-- explicit index checkFormat resolved (so '<' and the arguments after a null one line up as
-- Formatter has them), and one whose argument is nil is replaced by nullText, which Jm.format
-- would not print.
local function forJm(format: string, specs: { Spec }, args: { any }): string
	local out, pos = {}, 1
	for _, fs in specs do
		local k = fs.arg
		if k == nil then
			continue -- "%n" and "%%" stay as they are
		end
		table.insert(out, string.sub(format, pos, fs.start - 1))
		local sym = symbols()
		if args[k] == nil then
			table.insert(out, nullText(fs))
		elseif
			sym ~= EN_SYMBOLS
			and not fs.dt
			and (fs.conv == "f" or fs.conv == "e" or (fs.conv == "d" and has(fs.flags, GROUP)))
		then
			-- Formatter's localizedMagnitude: the locale's decimal and grouping separators in place
			-- of English's, in the text Jm.format gives (as Java pads before, a separator counts as
			-- one character either way)
			local text = Jm.format("%" .. fs.text, args[k])
			text = string.gsub(text, "[.,]", function(c: string): string
				return if c == "." then sym.decimal else sym.grouping
			end)
			table.insert(out, (string.gsub(text, "%%", "%%%%")))
		else
			table.insert(out, "%" .. k .. "$" .. fs.text)
		end
		pos = fs.stop + 1
	end
	table.insert(out, string.sub(format, pos))
	return table.concat(out)
end

function Messages.format(format: string, ...: any): string
	local n = select("#", ...)
	local args = { ... }
	local ok, result = pcall(function()
		local specs = checkFormat(format, n, args)
		return Jm.format(forJm(format, specs, args), table.unpack(args, 1, n))
	end)
	if ok then
		return result
	end
	J.ShatteredPixelDungeon.reportException(
		"formatting error for the string: " .. format .. " (" .. tostring(result) .. ")"
	)
	return format
end

-- ---------- java.text.DecimalFormat, as decimalFormat uses it ----------

-- A double's exact value in decimal: its integer digits (no leading zeros, "" for none) and its
-- fraction digits (no trailing zeros), from mantissa * 2^exponent with big-number arithmetic.
local LIMB = 10000000
local function exactDecimal(x: number): (string, string)
	if x == 0 then
		return "", ""
	end
	local m, e = math.frexp(x)
	local mant, exp = m * 2 ^ 53, e - 53
	while mant % 2 == 0 do
		mant /= 2
		exp += 1
	end
	local limbs = {}
	while mant > 0 do
		table.insert(limbs, mant % LIMB)
		mant = math.floor(mant / LIMB)
	end
	local function mul(k: number, times: number)
		for _ = 1, times do
			local carry = 0
			for i = 1, #limbs do
				local v = limbs[i] * k + carry
				limbs[i] = v % LIMB
				carry = math.floor(v / LIMB)
			end
			while carry > 0 do
				table.insert(limbs, carry % LIMB)
				carry = math.floor(carry / LIMB)
			end
		end
	end
	-- x = mant * 2^exp; below one, mant * 5^-exp / 10^-exp
	local fracLen = 0
	if exp >= 0 then
		mul(2 ^ 20, exp // 20)
		mul(2 ^ (exp % 20), 1)
	else
		fracLen = -exp
		mul(5 ^ 10, fracLen // 10)
		mul(5 ^ (fracLen % 10), 1)
	end
	local parts = { tostring(limbs[#limbs]) }
	for i = #limbs - 1, 1, -1 do
		table.insert(parts, string.format("%07d", limbs[i]))
	end
	local digits = table.concat(parts)
	if #digits <= fracLen then
		digits = string.rep("0", fracLen - #digits + 1) .. digits
	end
	local int = string.sub(digits, 1, #digits - fracLen)
	local frac = string.sub(digits, #digits - fracLen + 1)
	int = string.gsub(int, "^0+", "")
	frac = string.gsub(frac, "0+$", "")
	return int, frac
end

-- The sign of x minus the decimal 0.<digits> * 10^decimalAt, both non-negative.
local function compareExact(x: number, digits: string, decimalAt: number): number
	local int, frac = exactDecimal(x)
	local sInt, sFrac
	if decimalAt > 0 then
		sInt = string.sub(digits, 1, decimalAt)
		sInt ..= string.rep("0", decimalAt - #sInt)
		sFrac = string.sub(digits, decimalAt + 1)
	else
		sInt, sFrac = "", string.rep("0", -decimalAt) .. digits
	end
	if #int ~= #sInt then
		return if #int > #sInt then 1 else -1
	elseif int ~= sInt then
		return if int > sInt then 1 else -1
	end
	local n = math.max(#frac, #sFrac)
	local a, b = frac .. string.rep("0", n - #frac), sFrac .. string.rep("0", n - #sFrac)
	return if a == b then 0 elseif a > b then 1 else -1
end

-- java.text.DigitList.set(isNegative, number, maximumFractionDigits, fixedPoint = true) with
-- HALF_EVEN rounding: the double's digits as FloatingDecimal gives them (the shortest decimal that
-- reads back as the double; nothing past them, so big numbers end in zeros), rounded to the
-- fraction digits. A 5 that ends the digits is settled by the double's exact value, which is what
-- FloatingDecimal's digitsRoundedUp and decimalDigitsExact tell DigitList. Returns the digits
-- (no trailing zeros, "" for zero) and decimalAt (the value is 0.<digits> * 10^decimalAt).
local function digitList(x: number, maximumDigits: number): (string, number)
	if x == 0 then
		return "", 0
	end
	local digits, decimalAt = "", 0
	for d = 1, 17 do
		local s = string.format("%." .. (d - 1) .. "e", x)
		if tonumber(s) == x or d == 17 then
			local mant, e = string.match(s, "^([%d%.]+)e([-+]%d+)$")
			digits = string.gsub(string.gsub(mant :: string, "%.", ""), "0+$", "")
			decimalAt = (tonumber(e) :: number) + 1
			break
		end
	end
	local count = #digits

	local function shouldRoundUp(maximum: number): boolean
		-- Implement IEEE half-even rounding
		local d = string.byte(digits, maximum + 1) - 48
		if d == 5 then
			-- Rounding position is the last index, there are 3 Cases.
			if maximum == count - 1 then
				local cmp = compareExact(x, digits, decimalAt)
				if cmp < 0 then
					-- If FloatingDecimal rounded up (value was below tie),
					-- then we should not round up again.
					return false
				elseif cmp > 0 then
					-- Otherwise if the digits don't represent exact value,
					-- value was above tie and FloatingDecimal truncated
					-- digits to tie while rounding: we must round up.
					return true
				end
				-- This is an exact tie value, and FloatingDecimal provided
				-- all of the exact digits. We thus apply half-even rule.
				return maximum > 0 and (string.byte(digits, maximum) - 48) % 2 ~= 0
			end
			-- Rounds up if it gives a non null digit after '5'
			for i = maximum + 2, count do
				if string.byte(digits, i) ~= 48 then
					return true
				end
			end
			return false
		end
		return d > 5
	end

	-- The negative of the exponent represents the number of leading
	-- zeros between the decimal and the first non-zero digit, for
	-- a value < 0.1 (e.g., for 0.00123, -decimalAt == 2).  If this
	-- is more than the maximum fraction digits, then we have an underflow
	-- for the printed representation.
	if -decimalAt > maximumDigits then
		-- Handle an underflow to zero when we round something like
		-- 0.0009 to 2 fractional digits.
		return "", 0
	elseif -decimalAt == maximumDigits then
		-- If we round 0.0009 to 3 fractional digits, then we have to
		-- create a new one digit in the least significant location.
		-- (Trailing zeros are not yet taken off here, and FloatingDecimal writes a value below 1e-3
		-- as "d.dddE-n", so a single digit comes as "d.0E-n": DigitList holds a trailing zero, and
		-- an exact 5 there does not round up.)
		if decimalAt <= -3 and count == 1 then
			digits ..= "0"
			count = 2
		end
		if shouldRoundUp(0) then
			return "1", decimalAt + 1
		end
		return "", 0
	end

	-- Eliminate digits beyond maximum digits to be displayed.
	-- Round up if appropriate.
	local maximum = maximumDigits + decimalAt
	if maximum >= 0 and maximum < count then
		if shouldRoundUp(maximum) then
			-- Rounding up involved incrementing digits from LSD to MSD.
			-- In most cases this is simple, but in a worst case situation
			-- (9999..99) we have to adjust the decimalAt value.
			while true do
				maximum -= 1
				if maximum < 0 then
					-- We have all 9's, so we increment to a single digit
					-- of one and adjust the exponent.
					digits = "1"
					decimalAt += 1
					maximum = 0 -- Adjust the count
					break
				end
				local digit = string.byte(digits, maximum + 1) + 1
				digits = string.sub(digits, 1, maximum) .. string.char(digit) .. string.sub(digits, maximum + 2)
				if digit <= 57 then
					break
				end
			end
			maximum += 1 -- Increment for use as count
		end
		digits = string.sub(digits, 1, maximum)
		-- Eliminate trailing zeros.
		digits = string.gsub(digits, "0+$", "")
	end
	if digits == "" then
		decimalAt = 0
	end
	return digits, decimalAt
end

local DecimalFormat = {}
DecimalFormat.__index = DecimalFormat

-- new DecimalFormat(pattern, DecimalFormatSymbols.getInstance(Locale.ENGLISH)), for patterns of
-- digits ('#', '0'), grouping (','), a decimal point and literal prefix and suffix text, which is
-- what the original's patterns use. applyPattern's other features (quotes, %, per mille,
-- currency, exponents, a negative subpattern) raise an error. A pattern grouped by three, with
-- one minimum integer digit and fraction digits "###" ("#,##0.###"), takes Java's fast path
-- (fastFormat) for values up to Integer.MAX_VALUE; everything else goes through DigitList
-- (digitList above) and subformat.
function DecimalFormat.new(pattern: string, localeSymbols: Symbols?): any
	local prefix, suffix = {}, {}
	local affix = prefix
	local phase = 0
	local decimalPos = -1
	local digitLeftCount, zeroDigitCount, digitRightCount = 0, 0, 0
	local groupingCount = -1
	local pos = 1
	while pos <= #pattern do
		local ch = string.sub(pattern, pos, pos)
		if phase == 0 or phase == 2 then
			-- Process unquoted characters seen in prefix or suffix phase.
			if ch == "#" or ch == "0" or ch == "," or ch == "." then
				phase = 1
				continue -- reprocess this character
			elseif ch == "'" or ch == ";" or ch == "%" or string.byte(ch) >= 0x80 then
				-- quotes, a negative subpattern, percent, per mille and currency signs
				error("DecimalFormat: the port does not support '" .. ch .. "' in pattern \"" .. pattern .. '"')
			end
			-- '-' is the minus sign, which is "-" in English
			table.insert(affix, ch)
		else
			if ch == "#" then
				if zeroDigitCount > 0 then
					digitRightCount += 1
				else
					digitLeftCount += 1
				end
				if groupingCount >= 0 and decimalPos < 0 then
					groupingCount += 1
				end
			elseif ch == "0" then
				if digitRightCount > 0 then
					error("IllegalArgumentException: Unexpected '0' in pattern \"" .. pattern .. '"')
				end
				zeroDigitCount += 1
				if groupingCount >= 0 and decimalPos < 0 then
					groupingCount += 1
				end
			elseif ch == "," then
				groupingCount = 0
			elseif ch == "." then
				if decimalPos >= 0 then
					error('IllegalArgumentException: Multiple decimal separators in pattern "' .. pattern .. '"')
				end
				decimalPos = digitLeftCount + zeroDigitCount + digitRightCount
			elseif ch == "E" then
				error('DecimalFormat: the port does not support exponents, in pattern "' .. pattern .. '"')
			else
				phase = 2
				affix = suffix
				continue -- reprocess this character
			end
		end
		pos += 1
	end
	-- Handle patterns with no '0' pattern character. These patterns
	-- are legal, but must be interpreted.  "##.###" -> "#0.###".
	-- ".###" -> ".0##".
	if zeroDigitCount == 0 and digitLeftCount > 0 and decimalPos >= 0 then
		-- Handle "###.###" and "###." and ".###"
		local n = decimalPos
		if n == 0 then -- Handle ".###"
			n += 1
		end
		digitRightCount = digitLeftCount - n
		digitLeftCount = n - 1
		zeroDigitCount = 1
	end
	-- Do syntax checking on the digits.
	if
		(decimalPos < 0 and digitRightCount > 0)
		or (decimalPos >= 0 and (decimalPos < digitLeftCount or decimalPos > (digitLeftCount + zeroDigitCount)))
		or groupingCount == 0
	then
		error('IllegalArgumentException: Malformed pattern "' .. pattern .. '"')
	end
	local digitTotalCount = digitLeftCount + zeroDigitCount + digitRightCount
	local effectiveDecimalPos = if decimalPos >= 0 then decimalPos else digitTotalCount
	local self = setmetatable({}, DecimalFormat)
	self.positivePrefix = table.concat(prefix)
	self.positiveSuffix = table.concat(suffix)
	-- the locale's symbols (DecimalFormatSymbols): the minus sign the negative prefix starts with,
	-- the decimal and grouping separators
	local sym = localeSymbols or EN_SYMBOLS
	self.decimalSep, self.groupingSep = sym.decimal, sym.grouping
	self.negativePrefix = sym.minus .. self.positivePrefix
	self.negativeSuffix = self.positiveSuffix
	self.minInt = effectiveDecimalPos - digitLeftCount
	self.maxInt = 309 -- DOUBLE_INTEGER_DIGITS
	self.maxFrac = if decimalPos >= 0 then digitTotalCount - decimalPos else 0
	self.minFrac = if decimalPos >= 0 then digitLeftCount + zeroDigitCount - decimalPos else 0
	self.groupingSize = if groupingCount > 0 then groupingCount else 0
	self.decimalSeparatorAlwaysShown = decimalPos == 0 or decimalPos == digitTotalCount
	-- checkAndSetFastPathStatus (rounding is HALF_EVEN, the multiplier 1 and there is no exponent
	-- here; Java's own maximumIntegerDigits is Integer.MAX_VALUE, which passes as 309 does)
	self.isFastPath = self.groupingSize == 3
		and not self.decimalSeparatorAlwaysShown
		and self.minInt == 1
		and self.maxInt >= 10
		and self.minFrac == 0
		and self.maxFrac == 3
	return self
end

-- DecimalFormat.exactRoundUp for the decimal case: the exact roundoff of fractionalPart * 1000
-- (a TwoProduct as 1024 - 16 - 8, each an exact multiply), when that product came out as 0.5.
local function exactRoundUp(fractionalPart: number, scaledFractionalPartAsInt: number): boolean
	local approxMax = fractionalPart * 1024
	local approxMedium = -(fractionalPart * 16)
	local approxMin = -(fractionalPart * 8)

	-- Shewchuk/Dekker's FastTwoSum(approxMedium, approxMin).
	local fastTwoSumApproximation = approxMedium + approxMin
	local bVirtual = fastTwoSumApproximation - approxMedium
	local fastTwoSumRoundOff = approxMin - bVirtual
	local approxS1 = fastTwoSumApproximation
	local roundoffS1 = fastTwoSumRoundOff

	-- Shewchuk/Dekker's FastTwoSum(approxMax, approxS1);
	fastTwoSumApproximation = approxMax + approxS1
	bVirtual = fastTwoSumApproximation - approxMax
	fastTwoSumRoundOff = approxS1 - bVirtual
	local roundoff1000 = fastTwoSumRoundOff
	local approx1000 = fastTwoSumApproximation
	local roundoffTotal = roundoffS1 + roundoff1000

	-- Shewchuk/Dekker's FastTwoSum(approx1000, roundoffTotal);
	fastTwoSumApproximation = approx1000 + roundoffTotal
	bVirtual = fastTwoSumApproximation - approx1000

	-- Now we have got the roundoff for the scaled fractional
	local scaledFractionalRoundoff = roundoffTotal - bVirtual

	if scaledFractionalRoundoff > 0 then
		return true
	elseif scaledFractionalRoundoff < 0 then
		return false
	elseif scaledFractionalPartAsInt % 2 ~= 0 then
		return true
	end
	return false
end

-- DecimalFormat.fastDoubleFormat for the decimal case, d not negative.
local function fastDoubleFormat(self: any, d: number, negative: boolean): string
	-- Exact integral part of d.
	local integralPartAsInt = Jm.toInt(d)
	-- Exact fractional part of d (since we subtract it's integral part).
	local exactFractionalPart = d - integralPartAsInt
	-- Approximated scaled fractional part of d (due to multiplication).
	local scaledFractional = exactFractionalPart * 1000
	-- Exact integral part of scaled fractional above.
	local fractionalPartAsInt = Jm.toInt(scaledFractional)
	-- Exact fractional part of scaled fractional above.
	scaledFractional = scaledFractional - fractionalPartAsInt

	-- Only when scaledFractional is exactly 0.5d do we have to do exact
	-- calculations and take fine-grained rounding decision, since
	-- approximated results above may lead to incorrect decision.
	-- Otherwise comparing against 0.5d (strictly greater or less) is ok.
	local roundItUp = false
	if scaledFractional >= 0.5 then
		if scaledFractional == 0.5 then
			-- Rounding need fine-grained decision.
			roundItUp = exactRoundUp(exactFractionalPart, fractionalPartAsInt)
		else
			roundItUp = true
		end
		if roundItUp then
			-- Rounds up both fractional part (and also integral if needed).
			if fractionalPartAsInt < 999 then
				fractionalPartAsInt += 1
			else
				-- Propagates rounding to integral part since "all nines" case.
				fractionalPartAsInt = 0
				integralPartAsInt += 1
			end
		end
	end

	-- collectFractionalDigits: the hundreds always, then no ending zeros; no decimal point for a
	-- zero fractional part
	local fraction = ""
	if fractionalPartAsInt ~= 0 then
		fraction = self.decimalSep .. (string.gsub(string.format("%03d", fractionalPartAsInt), "0+$", ""))
	end
	-- collectIntegralDigits: three digits and a grouping separator per step, from the right
	local integral = {}
	local number = integralPartAsInt
	while number > 999 do
		local q = number // 1000
		table.insert(integral, 1, self.groupingSep .. string.format("%03d", number - q * 1000))
		number = q
	end
	table.insert(integral, 1, string.format("%d", number))

	-- Adding prefix and suffix.
	if negative then
		return self.negativePrefix .. table.concat(integral) .. fraction .. self.negativeSuffix
	end
	return self.positivePrefix .. table.concat(integral) .. fraction .. self.positiveSuffix
end

-- DecimalFormat.fastFormat(double): nil where the fast path does not apply.
function DecimalFormat:fastFormat(d: number): string?
	if not self.isFastPath then
		-- DecimalFormat instance is not in a fast-path state.
		return nil
	end
	if d ~= d or d == math.huge or d == -math.huge then
		-- Should not use fast-path for Infinity and NaN.
		return nil
	end
	-- Extracts and records sign of double value, possibly changing it
	-- to a positive one, before calling fastDoubleFormat().
	local negative = false
	if d < 0 then
		negative = true
		d = -d
	elseif d == 0 then
		negative = 1 / d < 0
		d = 0
	end
	if d > Jm.INT_MAX then
		-- Filters out values that are outside expected fast-path range
		return nil
	end
	return fastDoubleFormat(self, d, negative)
end

-- DecimalFormat.format(double), HALF_EVEN as DecimalFormat rounds by default.
function DecimalFormat:format(number: number): string
	-- NumberFormat.format(double): use fast-path for double result if that works
	local result = self:fastFormat(number)
	if result ~= nil then
		return result
	end
	if number ~= number then
		return "NaN"
	end
	local isNegative = number < 0 or (number == 0 and 1 / number < 0)
	local prefix = if isNegative then self.negativePrefix else self.positivePrefix
	local suffix = if isNegative then self.negativeSuffix else self.positiveSuffix
	if number == math.huge or number == -math.huge then
		return prefix .. "∞" .. suffix
	end
	local digits, decimalAt = digitList(math.abs(number), self.maxFrac)

	-- subformat
	local out = { prefix }
	local count = self.minInt
	local digitIndex = 0 -- Index into digitList.fDigits[]
	if decimalAt > 0 and count < decimalAt then
		count = decimalAt
	end
	-- Handle the case where getMaximumIntegerDigits() is smaller
	-- than the real number of integer digits.  If this is so, we
	-- output the least significant max integer digits.
	if count > self.maxInt then
		count = self.maxInt
		digitIndex = decimalAt - count
	end
	for i = count - 1, 0, -1 do
		if i < decimalAt and digitIndex < #digits then
			-- Output a real digit
			table.insert(out, string.sub(digits, digitIndex + 1, digitIndex + 1))
			digitIndex += 1
		else
			-- Output a leading zero
			table.insert(out, "0")
		end
		-- Output grouping separator if necessary.  Don't output a
		-- grouping separator if i==0 though; that's at the end of
		-- the integer part.
		if self.groupingSize ~= 0 and i > 0 and i % self.groupingSize == 0 then
			table.insert(out, self.groupingSep)
		end
	end
	-- Determine whether or not there are any printable fractional
	-- digits.  If we've used up the digits we know there aren't.
	local fractionPresent = self.minFrac > 0 or digitIndex < #digits
	-- If there is no fraction present, and we haven't printed any
	-- integer digits, then print a zero.  Otherwise we won't print
	-- _any_ digits, and we won't be able to parse this string.
	if not fractionPresent and count == 0 then
		table.insert(out, "0")
	end
	-- Output the decimal separator if we always do so.
	if self.decimalSeparatorAlwaysShown or fractionPresent then
		table.insert(out, self.decimalSep)
	end
	for i = 0, self.maxFrac - 1 do
		-- Here is where we escape from the loop.  We escape if we've
		-- output the maximum fraction digits (specified in the for
		-- expression above).
		-- We also stop when we've output the minimum digits and
		-- we're out of significant digits.
		if i >= self.minFrac and digitIndex >= #digits then
			break
		end
		-- Output leading fractional zeros. These are zeros that come
		-- after the decimal but before any significant digits. These
		-- are only output if abs(number being formatted) < 1.0.
		if -1 - i > (decimalAt - 1) then
			table.insert(out, "0")
			continue
		end
		-- Output a digit, if we have any precision left, or a
		-- zero if we don't.  We don't want to output noise digits.
		if digitIndex < #digits then
			table.insert(out, string.sub(digits, digitIndex + 1, digitIndex + 1))
			digitIndex += 1
		else
			table.insert(out, "0")
		end
	end
	table.insert(out, suffix)
	return table.concat(out)
end

function Messages.decimalFormat(format: string, number: number): string
	if formatters[format] == nil then
		formatters[format] = DecimalFormat.new(format, symbols())
	end
	return formatters[format]:format(number)
end

-- ---------- case ----------

-- String.toUpperCase(locale) and toLowerCase(locale) over the characters the bundles use
-- (properties/case.luau): Unicode's full mappings (one character can become two: "ß" upper is
-- "SS"), the Turkish i and dotless i where the locale's language is Turkish (Locale "tr"), and the
-- final sigma, which ConditionalSpecialCasing lower-cases to "ς" where a cased letter comes before
-- it in its word and none after it (a word: letters, marks, digits and the apostrophes and dots
-- inside it, as the word BreakIterator keeps them together). Plain ASCII outside Turkish goes
-- through string.upper and string.lower, which give the same.
local UPPER: { [string]: string }, LOWER: { [string]: string }, KIND: { [string]: number } =
	Case.upper, Case.lower, Case.kind
local SIGMA = 0x03A3
local MID_LETTER = { [0x27] = true, [0x2E] = true, [0x3A] = true, [0xB7] = true, [0x2019] = true }

local function turkish(): boolean
	return locale == "tr" or string.sub(locale or "", 1, 3) == "tr_"
end

-- the code points of a string, 1-based, and their UTF-8 forms
local function codes(str: string): ({ number }, { string })
	local cps, chars = {}, {}
	for p, c in utf8.codes(str) do
		table.insert(cps, c)
		table.insert(chars, string.sub(str, p, p + #utf8.char(c) - 1))
	end
	return cps, chars
end

local function inWord(c: number?): boolean
	if c == nil then
		return false
	end
	return KIND[utf8.char(c)] ~= nil or MID_LETTER[c] == true
end

local function isCased(c: number): boolean
	return KIND[utf8.char(c)] == 1
end

-- ConditionalSpecialCasing.isFinalCased for the sigma at i
local function finalSigma(cps: { number }, i: number): boolean
	local j = i - 1
	while j >= 1 and inWord(cps[j]) do
		if isCased(cps[j]) then
			local k = i + 1
			while k <= #cps and inWord(cps[k]) do
				if isCased(cps[k]) then
					return false
				end
				k += 1
			end
			return true
		end
		j -= 1
	end
	return false
end

local function toUpper(str: string): string
	local tr = turkish()
	if not tr and not string.find(str, "[\128-\255]") then
		return string.upper(str)
	end
	local cps, chars = codes(str)
	local out = table.create(#cps)
	for i, c in cps do
		if tr and c == 0x69 then
			out[i] = "\u{130}" -- i -> İ
		else
			out[i] = UPPER[chars[i]] or chars[i]
		end
	end
	return table.concat(out)
end

local function toLower(str: string): string
	local tr = turkish()
	if not tr and not string.find(str, "[\128-\255]") then
		return string.lower(str)
	end
	local cps, chars = codes(str)
	local out = table.create(#cps)
	for i, c in cps do
		if tr and c == 0x49 then
			out[i] = "\u{131}" -- I -> ı
		elseif tr and c == 0x130 then
			out[i] = "i" -- İ -> i
		elseif c == SIGMA then
			out[i] = if finalSigma(cps, i) then "\u{3C2}" else "\u{3C3}"
		else
			out[i] = LOWER[chars[i]] or chars[i]
		end
	end
	return table.concat(out)
end

function Messages.capitalize(str: string): string
	if #str == 0 then
		return str
	else
		-- str.substring(0, 1): the first UTF-16 unit; a character past U+FFFF starts with a high
		-- surrogate, which has no case
		local first = utf8.codepoint(str, 1)
		if first >= 0x10000 then
			return str
		end
		local n = #utf8.char(first)
		return toUpper(string.sub(str, 1, n)) .. string.sub(str, n + 1)
	end
end

--Words which should not be capitalized in title case, mostly prepositions which appear ingame
--This list is not comprehensive!
local noCaps =
	{ a = true, an = true, ["and"] = true, of = true, by = true, to = true, the = true, x = true, ["for"] = true }

-- \p{Zs}, the Unicode space separators
local SPACE = {
	[0x20] = true,
	[0xA0] = true,
	[0x1680] = true,
	[0x202F] = true,
	[0x205F] = true,
	[0x3000] = true,
}
for c = 0x2000, 0x200A do
	SPACE[c] = true
end

-- String.trim(): drops the characters up to U+0020 at both ends
local function trim(s: string): string
	return (string.gsub(s, "^[%z\1- ]*(.-)[%z\1- ]*$", "%1"))
end

function Messages.titleCase(str: string): string
	--English capitalizes every word except for a few exceptions
	if lang == J.Languages.ENGLISH then
		local result = ""
		--split by any unicode space character
		local words, start = {}, 1
		for p, c in utf8.codes(str) do
			if SPACE[c] then
				local after = p + #utf8.char(c)
				table.insert(words, string.sub(str, start, after - 1))
				start = after
			end
		end
		if start <= #str then
			table.insert(words, string.sub(str, start))
		end
		for _, word in words do
			if noCaps[(string.gsub(string.lower(trim(word)), "[:0-9]", ""))] then
				result ..= word
			else
				result ..= Messages.capitalize(word)
			end
		end
		--first character is always capitalized.
		return Messages.capitalize(result)
	end

	--Otherwise, use sentence case
	return Messages.capitalize(str)
end

function Messages.upperCase(str: string): string
	return toUpper(str)
end

function Messages.lowerCase(str: string): string
	return toLower(str)
end

return Messages
