-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/PlatformSupport.java, with splitforTextBlock from
-- desktop/src/main/java/com/shatteredpixel/shatteredpixeldungeon/desktop/DesktopPlatformSupport.java
-- (v4.0.3). GPL-3.0-or-later: see LICENSE.
--
-- The per-platform services the game asks Game.platform for. The original's class is abstract and
-- each platform (desktop, Android, iOS) extends it; the Roblox platform is meant to extend this one
-- (Game.platform = an object of a subclass) and override what Roblox does differently: the safe
-- insets (GuiService's), vibration, opening a link. Defaults where libGDX would answer:
-- - getSafeInsets: the desktop backend's insets, all zero (Gdx.graphics.getSafeInset* on desktop).
-- - vibrate, openURI, setOnscreenKeyboardVisible: nothing (false for openURI), as there is no
--   Gdx.input or Gdx.net; ControllerHandler.vibrate still runs when a controller is connected.
-- - External data files: nil, as the desktop folders do not exist on Roblox.
-- - Fonts: getFont is Gfx/Fonts' (FreeType text baked per size, and Roblox's own text where the
--   original uses droid_sans; see its header), setupFontGenerators keeps the page size and the
--   system-font flag as the original does and hands the flag to Fonts, resetGenerators releases
--   the baked fonts (Fonts.reset); getGeneratorForString has no generators to hand out.
-- - splitforTextBlock: the desktop platform's, the original's two regular expressions written out
--   as the boundaries they split at (below).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local PlatformSupport = Class.new("com.watabou.utils.PlatformSupport")

function PlatformSupport:init()
	self.pageSize = 0
	self.packer = nil
	self.systemfont = false
end

function PlatformSupport:updateDisplaySize() end

function PlatformSupport:supportsFullScreen(): boolean
	return true -- default
end

PlatformSupport.INSET_ALL = 3 -- All insets, from hole punches to nav bars
PlatformSupport.INSET_LRG = 2 -- Only big insets, full size notches and nav bars
PlatformSupport.INSET_BLK = 1 -- only complete blocker assets like navbars

function PlatformSupport:getSafeInsets(_level: number): any
	return Class.make(J.RectF, 0, 0, 0, 0)
end

-- returns a display cutout (if one is present) in device pixels, or empty if none is present
function PlatformSupport:getDisplayCutout(): any
	return Class.make(J.RectF)
end

function PlatformSupport:updateSystemUI() end

function PlatformSupport:connectedToUnmeteredNetwork(): boolean
	return false
end

function PlatformSupport:supportsVibration(): boolean
	return false
end

function PlatformSupport:vibrate(millis: number)
	local ControllerHandler = J.ControllerHandler
	if ControllerHandler.isControllerConnected() then
		ControllerHandler.vibrate(millis)
	end
end

function PlatformSupport:setHonorSilentSwitch(_value: boolean)
	-- does nothing by default
end

function PlatformSupport:openURI(_uri: string): boolean
	return false
end

function PlatformSupport:setOnscreenKeyboardVisible(_value: boolean, _multiline: boolean) end

function PlatformSupport:getExternalDataFolder(_folderName: string): string?
	return nil
end

function PlatformSupport:createExternalDataFolder(_folderName: string, callback: (string?) -> ())
	callback(nil)
end

-- readExternalDataFile: the file's text (the original's InputStream), nil when there is none
function PlatformSupport:readExternalDataFile(_folderName: string, _fileName: string): string?
	return nil
end

-- writeExternalDataFile: an object with write(text) and close() (the original's OutputStream), nil
-- when there is none
function PlatformSupport:writeExternalDataFile(_folderName: string, _fileName: string): any
	return nil
end

function PlatformSupport:setupFontGenerators(pageSize: number, systemFont: boolean)
	self.pageSize = pageSize
	self.systemfont = systemFont
	-- the system font draws every text with droid_sans: here, with Roblox's own text (Fonts)
	J.Fonts.systemFont = systemFont
end

function PlatformSupport:getGeneratorForString(_input: string): any
	return nil
end

-- resetGenerators() and resetGenerators(setupAfter)
function PlatformSupport:resetGenerators(setupAfter: boolean?)
	if setupAfter == nil then
		setupAfter = true
	end
	J.Fonts.reset()
	if setupAfter then
		self:setupFontGenerators(self.pageSize, self.systemfont)
	end
end

function PlatformSupport:reloadGenerators() end

-- flipped is needed because Shattered's graphics are y-down, while GDX graphics are y-up.
function PlatformSupport:getFont(size: number, text: string, flipped: boolean, border: boolean): any
	return J.Fonts.getFont(size, text, flipped, border)
end

-- ---------- DesktopPlatformSupport.splitforTextBlock ----------
-- splits on:
--  newline for layout
--  chinese/japanese for font choice
--  '('/')' for font choice and layout in Arabic
--  '_'/'**' for highlighting
-- and, multiline, additionally on spaces, so that each word can be laid out individually.
-- Each alternative of the original's patterns is a zero-width lookbehind or lookahead, so the text
-- is split at every position with one of those characters right before or right after it (two
-- '*' for '**'). Java's Pattern.split never gives a leading empty string for a zero-width match at
-- the start, and drops trailing empty strings: the positions are those inside the text.

-- Hiragana, Katakana, CJK Unified Ideographs, CJK Symbols and Punctuation (Java's Unicode blocks)
local function cjk(c: number): boolean
	return (c >= 0x3040 and c <= 0x309F)
		or (c >= 0x30A0 and c <= 0x30FF)
		or (c >= 0x4E00 and c <= 0x9FFF)
		or (c >= 0x3000 and c <= 0x303F)
end

local NEWLINE, UNDERSCORE, STAR, LPAREN, RPAREN, SPACE = 10, 95, 42, 40, 41, 32

local function single(c: number?, multiline: boolean): boolean
	if c == nil then
		return false
	end
	return c == NEWLINE or c == UNDERSCORE or c == LPAREN or c == RPAREN or (multiline and c == SPACE) or cjk(c)
end

function PlatformSupport:splitforTextBlock(text: string, multiline: boolean): any
	local units, n = J.Fonts.toChars(text)
	local parts = {}
	local start = 0
	for i = 1, n - 1 do
		local before, after = units[i - 1], units[i]
		local split = single(before, multiline)
			or single(after, multiline)
			or (i >= 2 and units[i - 2] == STAR and before == STAR)
			or (i + 1 < n and after == STAR and units[i + 1] == STAR)
		if split then
			table.insert(parts, { start, i })
			start = i
		end
	end
	table.insert(parts, { start, n })
	-- the pieces as strings (code units back to UTF-8; a surrogate pair is never split, as no
	-- boundary falls between its halves)
	local out = J.JArray.new(#parts, nil)
	for k, p in parts do
		local buf = {}
		local i = p[1]
		while i < p[2] do
			local c = units[i]
			if c >= 0xD800 and c < 0xDC00 and i + 1 < p[2] then
				table.insert(buf, utf8.char(0x10000 + (c - 0xD800) * 0x400 + (units[i + 1] - 0xDC00)))
				i += 2
			else
				table.insert(buf, utf8.char(c))
				i += 1
			end
		end
		out[k - 1] = table.concat(buf)
	end
	return out
end

return PlatformSupport
