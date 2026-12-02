--!native
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/PlatformSupport.java (getFont, resetGenerators) and
-- SPD-classes/src/main/java/com/watabou/noosa/BitmapText.java (Font.splitBy) (v4.0.3), together
-- with the parts of libGDX 1.14.2 (Apache-2.0, Copyright 2011 See AUTHORS file) that the
-- original's text goes through: BitmapFont, BitmapFont.Glyph, BitmapFont.BitmapFontData,
-- FreeTypeFontGenerator.FreeTypeBitmapFontData.getGlyph, GlyphLayout and BitmapFontCache, with the
-- utils Array, Pool and FlushablePool they use. GPL-3.0-or-later: see LICENSE.
--
-- The original rasterises fonts/pixel_font.ttf with FreeType at run time. Roblox cannot load a TTF,
-- so tools/fonts/FontBaker.java ran the original's getFont on libGDX's own FreeType for every pixel
-- size the original asks for (a text size times PixelScene.defaultZoom, zooms 2 to 8) and stored
-- the metrics and every glyph's pixels in src/shared/Assets/Fonts, one set of modules per pixel
-- size. A size is read the first time getFont asks for it. Layout is libGDX's, ported line by
-- line for what RenderedText uses: one line per '\n', no wrapping, truncation, alignment or colour
-- markup (the original never asks for them there), no kerning (the baker checks that
-- pixel_font.ttf has no FT_FACE_FLAG_KERNING, without which FreeTypeFontGenerator kerns nothing).
-- Layouts and their runs are pooled as libGDX pools them, so drawing allocates nothing once warm.
-- Checked against the original by tests/spec/fonts.spec.luau.
--
-- Differences, on purpose:
-- - Glyphs live on this module's own pages (1024 wide, packed tallest first), one set per font,
--   not on the original's PixmapPacker pages shared by every size. Pixels are the same; a word
--   whose glyphs fall on two pages is drawn page by page, as libGDX does, but the split differs.
-- - Only the pixel font with flip and border (RenderedText's getFont(size, text, true, true)) and
--   the characters in Assets/Fonts/Index.luau (every language's, issue #143) are baked; other
--   characters show the missing glyph (U+FFFD), as they do in the original, which lacks them too
--   (Index.missing). A font holds the glyphs of the chosen language only (Fonts.setLanguage).
-- - Text that the original gives to droid_sans (CJK, Hangul, kana, Arabic, and all text with the
--   'system font' setting, which SPDSettings.systemFont turns on by default for those languages)
--   gets a smooth font: Roblox's own text renderer draws it (below, "the smooth font").
-- - Pixel sizes are baked for PixelScene.defaultZoom 2 to 8 only, and getFont raises an error for
--   a size that is not baked. The original has no upper bound (maxDefaultZoom follows the screen,
--   and pages grow to 1024 above zoom 8), so the PixelScene port must clamp its defaultZoom to 8.
-- - Memory: with every size of zoom 8 loaded, the fonts of English hold 10 pages, 13.0 MB of RGBA
--   buffers (Russian 15.9 MB, Vietnamese, which needs the most, 22.9 MB; every glyph of every
--   language would be 36.6 MB); at zoom 2, 1.3 to 2.0 MB (decimal megabytes, buffer.len summed
--   in Lune, issue #143), before any EditableImage copy. Fonts are never dropped on their own;
--   Fonts.reset (resetGenerators) releases them, and the PixelScene port is to call it where the
--   original resets its generators.
-- - Fonts.pixelFont is only BitmapText.Font.colorMarked's cut: it has no Font.get(ch) with its '?'
--   fallback and no TextureFilm width and height, which come with the BitmapText port. Vertex
--   colours are carried but untested, as RenderedText's TextRenderBatch ignores them.
--
-- Arrays: GlyphLayout's runs and colours and a run's glyphs and xAdvances are libGDX Arrays,
-- 0-based with :get(i) and .size, as in Java. Two are not: BitmapFont:getRegions() is a 1-based
-- Luau array (getRegion(i) takes Java's 0-based index), and the per-page vertices handed to
-- batch:draw are a 0-based table without a length (the count comes with them, as in libGDX).

local Class = require(script.Parent.Parent.Class)
local Jm = require(script.Parent.Parent.java.Jm)
local Png = require(script.Parent.Png)

local Assets = script.Parent.Parent.Assets.Fonts
local Index = require(Assets.Index)

local readu8, readu16, readi16 = buffer.readu8, buffer.readu16, buffer.readi16
local writeu32 = buffer.writeu32
local f32 = Jm.f32

local Fonts = {}

-- The pixel sizes each PixelScene.defaultZoom asks for, and every baked character, from the bake.
Fonts.zooms = Index.zooms :: { [number]: { number } }
Fonts.chars = Index.chars :: string

-- Width of this module's glyph pages (EditableImage holds at most 1024 x 1024).
Fonts.PAGE_WIDTH = 1024
local PAGE_HEIGHT = 1024
local PADDING = 1 -- as the original's PixmapPacker(pageSize, pageSize, RGBA8888, 1, false)

-- Color.WHITE.toIntBits(): the font's colour (RenderedText ignores vertex colours)
local WHITE_INT_BITS = -1

-- NumberUtils.intToFloatColor: an ABGR8888 colour as the float a vertex carries (through a buffer,
-- which, unlike string.pack, makes nothing for the collector)
local colorBits = buffer.create(4)
local function intToFloatColor(value: number): number
	writeu32(colorBits, 0, bit32.band(value % 4294967296, 0xFEFFFFFF))
	return buffer.readf32(colorBits, 0)
end

-- ---------- text as Java chars ----------

-- A Luau string as the UTF-16 code units a Java String holds, 0-based, with its length, in `out`
-- when given (stale entries past the length are left), else in a new table. The string is read
-- with utf8.codepoint, which raises an error on bad UTF-8 as utf8.codes does but, unlike it, makes
-- no iterator, so a reused `out` makes the conversion allocate nothing.
local function toChars(s: string, out: { [number]: number }?): ({ [number]: number }, number)
	local units: { [number]: number } = out or {}
	local n = 0
	local i, len = 1, #s
	while i <= len do
		local c = utf8.codepoint(s, i)
		i += if c < 0x80 then 1 elseif c < 0x800 then 2 elseif c < 0x10000 then 3 else 4
		if c >= 0x10000 then
			c -= 0x10000
			units[n] = 0xD800 + c // 0x400
			units[n + 1] = 0xDC00 + c % 0x400
			n += 2
		else
			units[n] = c
			n += 1
		end
	end
	return units, n
end
Fonts.toChars = toChars

-- The chars of the string GlyphLayout:setText is laying out. Java reads its CharSequence in place;
-- here the string is converted, always into this one buffer, which nothing keeps after setText.
local scratchChars: { [number]: number } = {}

-- ---------- com.badlogic.gdx.utils.Array and FloatArray, as GlyphLayout uses them ----------

local GdxArray = {}
GdxArray.__index = GdxArray

local function newArray()
	return setmetatable({ items = {}, size = 0 }, GdxArray)
end

function GdxArray:add(v: any)
	self.items[self.size] = v
	self.size += 1
end

function GdxArray:addAll(other: any)
	for i = 0, other.size - 1 do
		self:add(other.items[i])
	end
end

function GdxArray:get(i: number): any
	return self.items[i]
end

function GdxArray:first(): any
	return self.items[0]
end

function GdxArray:peek(): any
	return self.items[self.size - 1]
end

function GdxArray:pop(): any
	assert(self.size > 0, "Array is empty.")
	self.size -= 1
	local item = self.items[self.size]
	self.items[self.size] = nil
	return item
end

function GdxArray:notEmpty(): boolean
	return self.size > 0
end

function GdxArray:clear()
	table.clear(self.items)
	self.size = 0
end

-- ---------- com.badlogic.gdx.utils.Pool and FlushablePool, as the text classes use them ----------

-- Objects kept for reuse. `newObject` makes one when none is free; every pooled object here is
-- Poolable (GlyphRun, GlyphLayout), so freeing one resets it.
local Pool = {}
Pool.__index = Pool

-- new Pool(16, Integer.MAX_VALUE)
local function newPool(newObject: () -> any): any
	return setmetatable({ max = Jm.INT_MAX, peak = 0, freeObjects = newArray(), newObject = newObject }, Pool)
end

-- Returns an object from this pool. The object may be new or reused (previously freed).
function Pool:obtain(): any
	return if self.freeObjects.size == 0 then self.newObject() else self.freeObjects:pop()
end

-- Puts the specified object in the pool, making it eligible to be returned by obtain().
function Pool:free(object: any)
	assert(object ~= nil, "object cannot be null.")
	if self.freeObjects.size < self.max then
		self.freeObjects:add(object)
		self.peak = math.max(self.peak, self.freeObjects.size)
		object:reset()
	else
		object:reset() -- discard
	end
end

-- Puts the specified objects in the pool. Null objects within the array are silently ignored.
function Pool:freeAll(objects: any)
	local freeObjects = self.freeObjects
	local max = self.max
	for i = 0, objects.size - 1 do
		local object = objects:get(i)
		if object == nil then
			continue
		end
		if freeObjects.size < max then
			freeObjects:add(object)
			object:reset()
		else
			object:reset() -- discard
		end
	end
	self.peak = math.max(self.peak, freeObjects.size)
end

-- A pool that tracks the objects it gave out, so flush() frees them all at once. (Its overrides of
-- free and freeAll, which nothing here calls, are left out.)
local FlushablePool = setmetatable({}, { __index = Pool })
FlushablePool.__index = FlushablePool

local function newFlushablePool(newObject: () -> any): any
	local pool = newPool(newObject)
	pool.obtained = newArray()
	return setmetatable(pool, FlushablePool)
end

function FlushablePool:obtain(): any
	local result = Pool.obtain(self)
	self.obtained:add(result)
	return result
end

-- Frees all obtained instances.
function FlushablePool:flush()
	Pool.freeAll(self, self.obtained)
	self.obtained:clear()
end

-- ---------- BitmapFont.Glyph ----------

-- Represents a single character in a font page.
local Glyph = Class.new("com.badlogic.gdx.graphics.g2d.BitmapFont$Glyph")
Fonts.Glyph = Glyph

function Glyph:init()
	self.id = 0
	self.srcX = 0
	self.srcY = 0
	self.width, self.height = 0, 0
	self.u, self.v, self.u2, self.v2 = 0, 0, 0, 0
	self.xoffset, self.yoffset = 0, 0
	self.xadvance = 0
	self.kerning = nil
	self.fixedWidth = false
	-- The index to the texture page that holds this glyph.
	self.page = 0
end

function Glyph:getKerning(_ch: number): number
	-- pixel_font.ttf has no kerning table, so no glyph has a kerning page
	return 0
end

function Glyph:toString(): string
	return utf8.char(self.id)
end

-- ---------- BitmapFont.BitmapFontData (FreeTypeBitmapFontData) ----------

-- Backing data for a BitmapFont.
local BitmapFontData = Class.new("com.badlogic.gdx.graphics.g2d.BitmapFont$BitmapFontData")
Fonts.BitmapFontData = BitmapFontData

function BitmapFontData:init()
	self.name = nil
	self.flipped = false
	self.padTop, self.padRight, self.padBottom, self.padLeft = 0, 0, 0, 0
	self.lineHeight = 0
	self.capHeight = 1
	self.ascent = 0
	self.descent = 0
	self.down = 0
	self.blankLineScale = 1
	self.scaleX, self.scaleY = 1, 1
	self.markupEnabled = false
	self.cursorX = 0
	self.glyphs = {} :: { [number]: any }
	self.missingGlyph = nil
	self.spaceXadvance = 0
	self.xHeight = 1
	self.breakChars = nil
end

function BitmapFontData:setGlyph(ch: number, glyph: any)
	self.glyphs[ch] = glyph
end

-- FreeTypeBitmapFontData.getGlyph: the glyph, rendered on first use in the original; here every
-- glyph was rendered by the baker. A character the font lacks gives the missing glyph.
function BitmapFontData:getGlyph(ch: number): any
	local glyph = self.glyphs[ch]
	if glyph == nil then
		return self.missingGlyph
	end
	return glyph
end

-- Returns true if the font has the glyph, or if the font has a missingGlyph.
function BitmapFontData:hasGlyph(ch: number): boolean
	if self.missingGlyph ~= nil then
		return true
	end
	return self:getGlyph(ch) ~= nil
end

-- Using the specified string, populates the glyphs and positions of the specified glyph run.
-- `str` is 0-based Java chars (Fonts.toChars).
function BitmapFontData:getGlyphs(run: any, str: { [number]: number }, start: number, finish: number, lastGlyph: any)
	local max = finish - start
	if max == 0 then
		return
	end
	local markupEnabled = self.markupEnabled
	local scaleX = self.scaleX
	local glyphs = run.glyphs
	local xAdvances = run.xAdvances

	repeat
		local ch = str[start]
		start += 1
		if ch == 13 then -- '\r': ignore
			continue
		end
		local glyph = self:getGlyph(ch)
		if glyph == nil then
			if self.missingGlyph == nil then
				continue
			end
			glyph = self.missingGlyph
		end
		glyphs:add(glyph)
		-- first glyph on line, adjust the position so it isn't drawn left of 0
		xAdvances:add(
			if lastGlyph == nil
				then (if glyph.fixedWidth then 0 else -glyph.xoffset * scaleX - self.padLeft)
				else (lastGlyph.xadvance + lastGlyph:getKerning(ch)) * scaleX
		)
		lastGlyph = glyph

		-- "[[" is an escaped left square bracket, skip second character.
		if markupEnabled and ch == 91 and start < finish and str[start] == 91 then
			start += 1
		end
	until start >= finish
	if lastGlyph ~= nil then
		local lastGlyphWidth = if lastGlyph.fixedWidth
			then lastGlyph.xadvance * scaleX
			else (lastGlyph.width + lastGlyph.xoffset) * scaleX - self.padRight
		xAdvances:add(lastGlyphWidth)
	end
end

function BitmapFontData:isWhitespace(c: number): boolean
	return c == 10 or c == 13 or c == 9 or c == 32
end

function BitmapFontData:toString(): string
	return self.name
end

-- ---------- GlyphLayout ----------

-- Stores glyphs and positions for a line of text.
local GlyphRun = Class.new("com.badlogic.gdx.graphics.g2d.GlyphLayout$GlyphRun")
Fonts.GlyphRun = GlyphRun

function GlyphRun:init()
	self.glyphs = newArray()
	-- glyphs.size + 1 entries: the X offset relative to the drawing position, the X advance of each
	-- glyph from the previous one, and the width of the last glyph
	self.xAdvances = newArray()
	self.x, self.y, self.width = 0, 0, 0
	self.wrapState = "notWrapped"
end

function GlyphRun:appendRun(run: any)
	self.glyphs:addAll(run.glyphs)
	-- Remove the width of the last glyph. The first xadvance of the appended run has kerning for the
	-- last glyph of this run.
	if self.xAdvances:notEmpty() then
		self.xAdvances.size -= 1
		self.xAdvances.items[self.xAdvances.size] = nil
	end
	self.xAdvances:addAll(run.xAdvances)
end

function GlyphRun:reset()
	self.glyphs:clear()
	self.xAdvances:clear()
	self.wrapState = "notWrapped"
end

-- Stores runs of glyphs for a piece of text: Class.make(Fonts.GlyphLayout, font, str) is
-- new GlyphLayout(font, str).
local GlyphLayout = Class.new("com.badlogic.gdx.graphics.g2d.GlyphLayout")
Fonts.GlyphLayout = GlyphLayout

-- static: the runs of every layout come from here and go back on reset(), so runs are pooled and
-- references should not be kept past the next setText or reset
local glyphRunPool = newPool(function()
	return Class.make(GlyphRun)
end)

function GlyphLayout:init(font: any?, str: string?)
	self.runs = newArray()
	-- pairs of a glyph index and the colour (ABGR8888) from it on
	self.colors = newArray()
	-- Number of glyphs across all runs.
	self.glyphCount = 0
	self.width, self.height = 0, 0
	if font ~= nil then
		self:setText(font, str :: string)
	end
end

-- Returns the distance from the glyph's drawing position to the right edge of the glyph.
local function getGlyphWidth(glyph: any, fontData: any): number
	return (if glyph.fixedWidth then glyph.xadvance else glyph.width + glyph.xoffset) * fontData.scaleX
		- fontData.padRight
end

-- Sets the xadvance of the last glyph to use its width instead of xadvance.
local function setLastGlyphXAdvance(fontData: any, run: any)
	local last = run.glyphs:peek()
	if not last.fixedWidth then
		run.xAdvances.items[run.xAdvances.size - 1] = getGlyphWidth(last, fontData)
	end
end

-- setText(font, str): the whole string, the font's colour, no target width, left aligned, no wrap,
-- no truncation, as `new GlyphLayout(font, str)` and BitmapFont.draw(batch, str, x, y) ask.
-- `str` is a Luau string or 0-based Java chars with their count.
function GlyphLayout:setText(font: any, str: any, n: number?)
	local text: { [number]: number }, finish: number
	if type(str) == "string" then
		text, finish = toChars(str, scratchChars)
	else
		text, finish = str, n :: number
	end
	local start = 0

	self:reset()

	local fontData = font.data
	if start == finish then -- Empty string.
		self.height = fontData.capHeight
		return
	end

	local currentColor = WHITE_INT_BITS
	self.colors:add(0)
	self.colors:add(currentColor)

	local isLastRun = false
	local y, down = 0, fontData.down
	local lineRun = nil -- Collects glyphs for the current line.
	local lastGlyph = nil -- Last glyph of the previous run on the same line, used for kerning between runs.
	local runStart = start
	while true do
		local runEnd
		local newline = false
		if start == finish then -- End of text.
			if runStart == finish then -- No run to process, we're done.
				break
			end
			runEnd = finish -- Process the final run.
			isLastRun = true
		else
			-- Each run is delimited by newline (or a colour tag when markup is enabled, which it is not).
			local ch = text[start]
			start += 1
			if ch == 10 then -- End of line.
				runEnd = start - 1
				newline = true
			else
				continue
			end
		end

		-- Store the run that has ended.
		local run = glyphRunPool:obtain()
		run.x = 0
		run.y = y
		fontData:getGlyphs(run, text, runStart, runEnd, lastGlyph)
		self.glyphCount += run.glyphs.size

		local stored = true
		if run.glyphs.size == 0 then
			glyphRunPool:free(run)
			if lineRun == nil then
				stored = false
			end
		elseif lineRun == nil then
			lineRun = run
			self.runs:add(lineRun)
		else
			lineRun:appendRun(run)
			glyphRunPool:free(run)
		end

		if stored then
			if newline or isLastRun then
				setLastGlyphXAdvance(fontData, lineRun)
				lastGlyph = nil
			else
				lastGlyph = lineRun.glyphs:peek()
			end
			-- no wrap or truncate
		end

		if newline then
			lineRun = nil
			lastGlyph = nil

			-- Next run will be on the next line.
			if runEnd == runStart then -- Blank line.
				y += down * fontData.blankLineScale
			else
				y += down
			end
		end

		runStart = start
	end

	self.height = fontData.capHeight + math.abs(y)

	self:calculateWidths(fontData)
	-- left aligned: alignRuns moves nothing
end

-- Calculate run widths and the entire layout width (calculateWidthsAndJustify with Justify.None).
function GlyphLayout:calculateWidths(fontData: any)
	local width = 0
	local runsItems = self.runs.items
	for i = 0, self.runs.size - 1 do
		local run = runsItems[i]
		local xAdvances = run.xAdvances.items
		-- run.x is needed to ensure floats are rounded same as above.
		local runWidth, max = run.x + xAdvances[0], 0
		local glyphs = run.glyphs.items
		local ii, nn = 0, run.glyphs.size
		while true do
			local glyph = glyphs[ii]
			local glyphWidth = getGlyphWidth(glyph, fontData)
			-- A glyph can extend past the right edge of subsequent glyphs.
			max = math.max(max, runWidth + glyphWidth)
			ii += 1
			runWidth += xAdvances[ii]
			if ii >= nn then
				break
			end
		end
		run.width = math.max(runWidth, max) - run.x
		width = math.max(width, run.x + run.width)
	end
	self.width = width
end

function GlyphLayout:reset()
	glyphRunPool:freeAll(self.runs)
	self.runs:clear()
	self.colors:clear()
	self.glyphCount = 0
	self.width = 0
	self.height = 0
end

-- ---------- BitmapFont, with its BitmapFontCache ----------

-- A font: Fonts.getFont gives one per pixel size.
local BitmapFont = Class.new("com.badlogic.gdx.graphics.g2d.BitmapFont")
Fonts.BitmapFont = BitmapFont

function BitmapFont:init(data: any, pageRegions: { any }, integer: boolean)
	self.flipped = data.flipped
	self.data = data
	self.integer = integer
	-- the glyph pages: { width, height, pixels } with RGBA bytes as EditableImage takes them
	self.regions = pageRegions
	-- BitmapFontCache: the layouts it holds and the pool they come from, vertices per page, and how
	-- many floats of each are used
	self._layouts = newArray()
	self._pooledLayouts = newFlushablePool(function()
		return Class.make(GlyphLayout)
	end)
	self._pageVertices = {}
	self._idx = {}
	for j = 1, #pageRegions do
		self._pageVertices[j] = {}
		self._idx[j] = 0
	end
end

function BitmapFont:getData(): any
	return self.data
end

function BitmapFont:getRegions(): { any }
	return self.regions
end

function BitmapFont:getRegion(index: number?): any
	return self.regions[(index or 0) + 1]
end

function BitmapFont:getLineHeight(): number
	return self.data.lineHeight
end

function BitmapFont:getSpaceXadvance(): number
	return self.data.spaceXadvance
end

function BitmapFont:getXHeight(): number
	return self.data.xHeight
end

function BitmapFont:getCapHeight(): number
	return self.data.capHeight
end

function BitmapFont:getAscent(): number
	return self.data.ascent
end

function BitmapFont:getDescent(): number
	return self.data.descent
end

function BitmapFont:isFlipped(): boolean
	return self.flipped
end

function BitmapFont:toString(): string
	return self.data.name
end

-- BitmapFontCache.addGlyph
function BitmapFont:_addGlyph(glyph: any, x: number, y: number, color: number)
	local scaleX, scaleY = self.data.scaleX, self.data.scaleY
	x += glyph.xoffset * scaleX
	y += glyph.yoffset * scaleY
	local width, height = glyph.width * scaleX, glyph.height * scaleY
	local u, u2, v, v2 = glyph.u, glyph.u2, glyph.v, glyph.v2

	if self.integer then
		x = Jm.round(x)
		y = Jm.round(y)
		width = Jm.round(width)
		height = Jm.round(height)
	end
	local x2, y2 = x + width, y + height

	local page = glyph.page + 1
	local idx = self._idx[page]
	self._idx[page] += 20

	local vertices = self._pageVertices[page]
	vertices[idx], vertices[idx + 1], vertices[idx + 2], vertices[idx + 3], vertices[idx + 4] = x, y, color, u, v
	vertices[idx + 5], vertices[idx + 6], vertices[idx + 7], vertices[idx + 8], vertices[idx + 9] = x, y2, color, u, v2
	vertices[idx + 10], vertices[idx + 11], vertices[idx + 12], vertices[idx + 13], vertices[idx + 14] =
		x2, y2, color, u2, v2
	vertices[idx + 15], vertices[idx + 16], vertices[idx + 17], vertices[idx + 18], vertices[idx + 19] =
		x2, y, color, u2, v
end

-- BitmapFontCache.addToCache (a Luau table grows as it is written, so requireGlyphs has nothing to do)
function BitmapFont:_addToCache(layout: any, x: number, y: number)
	local runCount = layout.runs.size
	if runCount == 0 then
		return
	end
	self._layouts:add(layout)
	local colors = layout.colors
	local colorsIndex, nextColorGlyphIndex, glyphIndex = 0, 0, 0
	local lastColorFloatBits = 0
	for i = 0, runCount - 1 do
		local run = layout.runs:get(i)
		local glyphs = run.glyphs.items
		local xAdvances = run.xAdvances.items
		local gx, gy = x + run.x, y + run.y
		for ii = 0, run.glyphs.size - 1 do
			if glyphIndex == nextColorGlyphIndex then
				colorsIndex += 1
				lastColorFloatBits = intToFloatColor(colors:get(colorsIndex))
				colorsIndex += 1
				nextColorGlyphIndex = if colorsIndex < colors.size then colors:get(colorsIndex) else -1
			end
			glyphIndex += 1
			gx += xAdvances[ii]
			self:_addGlyph(glyphs[ii], gx, gy, lastColorFloatBits)
		end
	end
end

-- Draws text at the specified position: lays it out, then hands the batch each page's quads,
-- `batch:draw(page, vertices, 0, count)` with libGDX's vertex layout (20 floats a quad: x, y,
-- colour, u, v for the corners top-left, bottom-left, bottom-right, top-right of a flipped font;
-- `vertices` 0-based, its floats past the count left from earlier text). Returns the GlyphLayout,
-- which is pooled: the next draw with this font reuses it, so drawing the same text again
-- allocates nothing.
function BitmapFont:draw(batch: any, str: string, x: number, y: number): any
	-- cache.clear()
	self._pooledLayouts:flush()
	self._layouts:clear()
	for j = 1, #self.regions do
		self._idx[j] = 0
	end
	-- cache.addText(str, x, y)
	local layout = self._pooledLayouts:obtain()
	layout:setText(self, str)
	self:_addToCache(layout, x, y + self.data.ascent)
	-- cache.draw(batch): ignore pages with no glyphs
	for j = 1, #self.regions do
		if self._idx[j] > 0 then
			batch:draw(self.regions[j], self._pageVertices[j], 0, self._idx[j])
		end
	end
	return layout
end

-- ---------- the glyphs a language needs ----------

-- The characters whose glyphs a font holds: nil for every baked one; with a language chosen,
-- what English needs (Index.base: ASCII, the English bundles, the original's Java sources, which
-- hold every language's name and its translators') and what the language's own bundles add
-- (Index.extra). The bake holds every language's characters, 495 of them; a font of one language
-- holds about half, so its pages take about what they took before the translations came.
local active: { [number]: boolean }? = nil

-- the pixel fonts made so far, by size
local fonts: { [number]: any } = {}

-- The language the fonts are for (Messages.setup sets it): the fonts made from then on hold its
-- glyphs. The ones made before are let go, not released: text already laid out with them still
-- draws until the original resets its fonts, which it does when the language changes
-- (WndSettings.LangsTab).
local activeCode: string? = nil
function Fonts.setLanguage(code: string?)
	if code ~= activeCode then
		table.clear(fonts)
	end
	activeCode = code
	if code == nil then
		active = nil
		return
	end
	local set = {}
	for _, c in utf8.codes(Index.base) do
		set[c] = true
	end
	for _, c in utf8.codes((Index.extra :: any)[code] or "") do
		set[c] = true
	end
	active = set
end

-- ---------- reading the bake ----------

local function setGlyphRegion(data: any, glyph: any, page: any)
	-- BitmapFontData.setGlyphRegion for a whole page region of a flipped font
	local invTexWidth = f32(1 / page.width)
	local invTexHeight = f32(1 / page.height)
	local x, x2 = glyph.srcX, glyph.srcX + glyph.width
	local y, y2 = glyph.srcY, glyph.srcY + glyph.height
	glyph.u = f32(x * invTexWidth)
	glyph.u2 = f32(x2 * invTexWidth)
	if data.flipped then
		glyph.v = f32(y * invTexHeight)
		glyph.v2 = f32(y2 * invTexHeight)
	else
		glyph.v2 = f32(y * invTexHeight)
		glyph.v = f32(y2 * invTexHeight)
	end
end

-- Packs glyphs onto pages, tallest first, in rows; returns the pages without pixels yet.
local function pack(glyphs: { any }): { any }
	local order = table.clone(glyphs)
	table.sort(order, function(a, b)
		if a.height ~= b.height then
			return a.height > b.height
		end
		return a.id < b.id
	end)
	local pages = {}
	local page = { width = Fonts.PAGE_WIDTH, height = 0 }
	local x, y, rowHeight = 0, 0, 0
	for _, g in order do
		local w, h = g.width + PADDING, g.height + PADDING
		if x + w > page.width then
			x, y, rowHeight = 0, y + rowHeight, 0
		end
		if y + h > PAGE_HEIGHT then
			table.insert(pages, page)
			page = { width = Fonts.PAGE_WIDTH, height = 0 }
			x, y, rowHeight = 0, 0, 0
		end
		g.srcX, g.srcY, g.page = x, y, #pages
		x += w
		rowHeight = math.max(rowHeight, h)
		page.height = math.max(page.height, y + rowHeight)
	end
	table.insert(pages, page)
	return pages
end

-- Reads one pixel size of the bake (the blob format is in tools/fonts/FontBaker.java).
local function load(size: number): any
	local names = Index.sizes[size]
	if names == nil then
		error("Fonts: pixel size " .. size .. " is not baked (tools/fonts/FontBaker.java)", 3)
	end
	local parts = {}
	for _, name in names do
		for _, s in require(Assets[name]) :: any do
			table.insert(parts, s)
		end
	end
	local z = Png.base64(table.concat(parts))
	local b = Png.inflate(z, 0, buffer.len(z))

	local p = 0
	local function u16(): number
		local v = readu16(b, p)
		p += 2
		return v
	end
	local function i16(): number
		local v = readi16(b, p)
		p += 2
		return v
	end
	assert(readu8(b, 0) == 1, "Fonts: unknown bake version")
	p = 1
	assert(u16() == size, "Fonts: wrong module for size " .. size)

	local data = Class.make(BitmapFontData)
	data.name = "pixel_font-" .. size
	data.flipped = true
	data.lineHeight = i16()
	data.capHeight = i16()
	data.ascent = i16()
	data.descent = i16()
	data.down = i16()
	data.spaceXadvance = i16()
	data.xHeight = i16()
	local count = u16()
	local missing = u16()

	-- every glyph of the bake, and those the chosen language needs (all without one)
	local glyphs = table.create(count)
	local kept = table.create(count)
	for i = 1, count do
		local g = Class.make(Glyph)
		g.id = u16()
		g.width = u16()
		g.height = u16()
		g.xoffset = i16()
		g.yoffset = i16()
		g.xadvance = i16()
		glyphs[i] = g
		if active == nil or active[g.id] or g.id == missing then
			g._kept = true
			table.insert(kept, g)
			data:setGlyph(g.id, g)
		end
	end
	if missing ~= 0 then
		data.missingGlyph = data.glyphs[missing]
	end

	-- pages, then the pixels, glyph by glyph, rows top down (a glyph not kept is read past)
	local pages = pack(kept)
	for _, page in pages do
		page.pixels = buffer.create(page.width * page.height * 4)
	end
	local mode = readu8(b, p)
	p += 1
	local total = 0
	for _, g in glyphs do
		total += g.width * g.height
	end
	-- mode 0: an alpha for every pixel, then a grey level for every pixel that is not clear;
	-- mode 1: runs, as a run count, an alpha per run, a grey level per run that is not clear, and
	-- the length less one of every run as a varint
	local runs = 0
	if mode == 1 then
		runs = readu16(b, p) + readu16(b, p + 2) * 65536
		p += 4
	end
	local ap = p -- next alpha
	local gp = p + (if mode == 0 then total else runs) -- next grey level
	local lp = 0 -- next run length, after the grey levels
	if mode == 1 then
		lp = gp
		for k = p, p + runs - 1 do
			if readu8(b, k) ~= 0 then
				lp += 1
			end
		end
	end
	local left, value = 0, 0 -- pixels left in the current run, and its RGBA
	for _, g in glyphs do
		local page = if g._kept then pages[g.page + 1] else nil
		local px: any, stride = if page then page.pixels else nil, if page then page.width else 0
		for y = 0, g.height - 1 do
			local o = ((g.srcY + y) * stride + g.srcX) * 4
			local n = g.width
			while n > 0 do
				if left == 0 then
					local a = readu8(b, ap)
					ap += 1
					value = 0
					if a ~= 0 then
						local grey = readu8(b, gp)
						gp += 1
						value = grey + grey * 256 + grey * 65536 + a * 16777216
					end
					left = 1
					if mode == 1 then
						local shift = 1
						repeat
							local byte = readu8(b, lp)
							lp += 1
							left += (byte % 128) * shift
							shift *= 128
						until byte < 128
					end
				end
				local k = if left < n then left else n
				if value ~= 0 and px ~= nil then
					for _ = 1, k do
						writeu32(px, o, value)
						o += 4
					end
				else
					o += k * 4
				end
				left -= k
				n -= k
			end
		end
		if page ~= nil then
			setGlyphRegion(data, g, page)
		end
	end
	assert(
		(if mode == 0 then gp else lp) == buffer.len(b) and left == 0,
		"Fonts: bake for size " .. size .. " has the wrong length"
	)

	return Class.make(BitmapFont, data, pages, true)
end

-- ---------- the smooth font: Roblox's own text ----------

-- The original draws CJK, Hangul, kana and Arabic with droid_sans, a smooth font, and with the
-- system font setting (on by default for Chinese, Japanese, Korean and Arabic) all text. Roblox
-- cannot load a TTF, and baking droid_sans is out of reach: the four CJK languages use 1,000 to
-- 2,300 ideographs each, which at the sizes one zoom uses come to tens of megabytes of glyph
-- pixels per language. So that text is drawn by Roblox's own text renderer, which carries CJK,
-- Hangul, kana and Arabic fonts: a smooth font here is a size and nothing else, a word drawn
-- with it is one TextLabel (the presenter's), and its width comes from Fonts.measureText, which
-- the platform sets (TextService on Roblox). Without a platform (Lune) a fixed estimate stands
-- in, so layouts still come out the same from run to run: a full-width character (CJK,
-- Hangul, kana, the full-width forms) is one size wide, anything else half a size.
Fonts.systemFont = false
Fonts.measureText = nil :: ((text: string, size: number) -> number)?

local SmoothFont = {}
SmoothFont.__index = SmoothFont

local function fullWidth(c: number): boolean
	return (c >= 0x1100 and c <= 0x11FF)
		or (c >= 0x2E80 and c <= 0x9FFF)
		or (c >= 0xAC00 and c <= 0xD7AF)
		or (c >= 0xF900 and c <= 0xFAFF)
		or (c >= 0xFF00 and c <= 0xFF60)
		or (c >= 0xFFE0 and c <= 0xFFE6)
end

-- the width of a line of text at this size, in pixels
function SmoothFont:measure(text: string): number
	local measureText = Fonts.measureText
	if measureText ~= nil then
		return measureText(text, self.size)
	end
	local w = 0
	for _, c in utf8.codes(text) do
		w += if fullWidth(c) then self.size else self.size / 2
	end
	return math.ceil(w)
end

function SmoothFont:toString(): string
	return "droid_sans-" .. self.size
end

local smoothFonts: { [number]: any } = {}

local function smoothFont(size: number): any
	local font = smoothFonts[size]
	if font == nil then
		font = setmetatable({ smooth = true, size = size }, SmoothFont)
		smoothFonts[size] = font
	end
	return font
end

-- ---------- PlatformSupport.getFont ----------

-- DesktopPlatformSupport sends these to droid_sans: Hangul syllables, CJK unified ideographs, CJK
-- symbols and punctuation, halfwidth and fullwidth forms, hiragana, katakana, Arabic, Arabic
-- presentation forms B.
local SMOOTH = {
	{ 0xAC00, 0xD7AF },
	{ 0x4E00, 0x9FFF },
	{ 0x3000, 0x303F },
	{ 0xFF00, 0xFFEF },
	{ 0x3040, 0x309F },
	{ 0x30A0, 0x30FF },
	{ 0x0600, 0x06FF },
	{ 0xFE70, 0xFEFF },
}

local function smooth(text: string): boolean
	for _, c in utf8.codes(text) do
		if c >= 0x0600 then
			for _, r in SMOOTH do
				if c >= r[1] and c <= r[2] then
					return true
				end
			end
		end
	end
	return false
end
Fonts.isSmooth = smooth

-- PlatformSupport.getFont(size, text, flipped, border): the font for `size` device pixels (the
-- text size times the zoom), or nil where the original has none (a size FreeType cannot make,
-- below 1). Text the original gives droid_sans (getGeneratorForString's pattern, or every text
-- with the system font) gets the smooth font; the rest the baked pixel font, of which only
-- flipped fonts with a border are baked.
function Fonts.getFont(size: number, text: string, flipped: boolean, border: boolean): any
	if size < 1 then
		return nil
	end
	if Fonts.systemFont or smooth(text) then
		return smoothFont(size)
	end
	if not (flipped and border) then
		error("Fonts: only flipped fonts with a border are baked", 2)
	end
	local font = fonts[size]
	if font == nil then
		font = load(size)
		fonts[size] = font
	end
	return font
end

-- Reads every pixel size a zoom uses now, rather than on first use.
function Fonts.preload(zoom: number)
	for _, size in Fonts.zooms[zoom] do
		Fonts.getFont(size, "", true, true)
	end
end

-- PlatformSupport.resetGenerators: forgets every font made so far and releases its glyph pages, as
-- the original disposes its fonts and the PixmapPacker's pages, so the next getFont reads its size
-- again. The original resets when PixelScene.create changes the glyph page size (through
-- setupFontGenerators) and from WndSettings. A font kept past this has no page pixels left, as an
-- original font keeps only disposed textures.
function Fonts.reset()
	for _, font in fonts do
		for _, page in font.regions do
			page.pixels = nil
		end
	end
	table.clear(fonts)
end

-- ---------- BitmapText.Font: the 3x5 pixel font ----------

Fonts.LATIN_FULL =
	" !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~\u{7F}"

-- Pixmap.getPixel on a decoded PNG: RGBA8888, red in the top byte.
local function getPixel(bitmap: Png.Image, x: number, y: number): number
	if x < 0 or y < 0 or x >= bitmap.w or y >= bitmap.h then
		return 0
	end
	local o = (y * bitmap.w + x) * 4
	return readu8(bitmap.buf, o) * 16777216
		+ readu8(bitmap.buf, o + 1) * 65536
		+ readu8(bitmap.buf, o + 2) * 256
		+ readu8(bitmap.buf, o + 3)
end

local function colorNotMatch(bitmap: Png.Image, x: number, y: number, color: number): boolean
	local pixel = getPixel(bitmap, x, y)
	if pixel % 256 == 0 then
		return color ~= 0
	end
	return pixel ~= color
end

local function rect(left: number, top: number, right: number, bottom: number)
	return { left = left, top = top, right = right, bottom = bottom }
end

-- BitmapText.Font.splitBy: cuts a colour-marked bitmap into glyphs, `chars` in order, each glyph
-- ended by a column of `color`. Returns the frames (char code -> RectF fields in texture
-- coordinates, as floats) and lineHeight (= baseLine), the height of the first char's frame.
function Fonts.splitBy(bitmap: Png.Image, height: number, color: number, chars: string)
	color %= 4294967296 -- a Java int, compared as RGBA8888 bits
	local frames: { [number]: any } = {}
	local codes = {}
	for _, c in utf8.codes(chars) do
		table.insert(codes, c)
	end
	local length = #codes

	local width = bitmap.w
	local vHeight = f32(height / bitmap.h)

	local pos = 0
	local line = 0

	-- spaceMeasuring
	local stop = false
	while pos < width do
		for j = 0, height - 1 do
			if getPixel(bitmap, pos, j) ~= color then
				stop = true
				break
			end
		end
		if stop then
			break
		end
		pos += 1
	end
	frames[32] = rect(0, 0, f32(pos / width), f32(vHeight - f32(0.01)))

	local separator = pos

	for i = 1, length do
		local ch = codes[i]
		if ch == 32 then
			continue
		else
			local found

			repeat
				if separator >= width then
					line += height
					separator = 0
				end
				found = false
				for j = line, line + height - 1 do
					if colorNotMatch(bitmap, separator, j, color) then
						found = true
						break
					end
				end
				if not found then
					separator += 1
				end
			until found
			local start = separator

			repeat
				separator += 1
				if separator >= width then
					line += height
					separator, start = 0, 0
					if line + height >= bitmap.h then
						break
					end
				end
				found = true
				for j = line, line + height - 1 do
					if colorNotMatch(bitmap, separator, j, color) then
						found = false
						break
					end
				end
			until found

			frames[ch] = rect(
				f32(start / width),
				f32(line / bitmap.h),
				f32(separator / width),
				f32(f32(line / bitmap.h) + vHeight)
			)
			separator += 1
		end
	end

	-- TextureFilm.height(frame): frame.height() * texHeight
	local first = frames[codes[1]]
	local lineHeight = f32(f32(first.bottom - first.top) * bitmap.h)
	return frames, lineHeight
end

local pixelFont = nil

-- PixelScene's pixelFont: Font.colorMarked(TextureCache.get(Assets.Fonts.PIXELFONT), 0x00000000,
-- LATIN_FULL), the frames cut from fonts/pixel_font.png, with the decoded image. (PixelScene then
-- sets baseLine 6 and tracking -1 on it.)
function Fonts.pixelFont()
	if pixelFont == nil then
		local png = require(script.Parent.Parent.Assets.Png.fonts_pixel_font) :: { string }
		local image = Png.decode(Png.base64(table.concat(png)))
		local frames, lineHeight = Fonts.splitBy(image, image.h, 0x00000000, Fonts.LATIN_FULL)
		pixelFont = { image = image, frames = frames, lineHeight = lineHeight, baseLine = lineHeight }
	end
	return pixelFont
end

return Fonts
