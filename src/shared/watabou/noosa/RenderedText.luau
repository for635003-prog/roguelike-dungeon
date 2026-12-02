-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/RenderedText.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- One word of FreeType text, from the fonts the original's getFont makes, baked
-- (src/shared/Gfx/Fonts.luau: Game.platform.getFont is Fonts.getFont here). measure() is Java's,
-- with libGDX's GlyphLayout from Fonts. How it is shown: the original lays the word out and hands
-- every glyph quad to NoosaScript through its TextRenderBatch on every draw. Here the same
-- font.draw(batch, text, 0, 0) runs once per text, size or font, into a batch that keeps the quads
-- (`_glyphs`, in TextRenderBatch's corner order), and they are painted into the word's own texture
-- (QuadTexture: one pixel per font pixel over the quads' bounds, each glyph over the ones before
-- it, as the glyphs' borders overlap); draw() then shows that texture as one quad with the word's
-- matrix and colour. A word is one label, not one per glyph.
--
-- Text in the smooth font (Fonts: CJK, Hangul, kana, Arabic, or any text with the system font) is
-- not painted: its width comes from the font's measure (Roblox's TextService), and draw() hands
-- the presenter the text itself (NoosaScript.drawText), which shows it as a TextLabel (issue #143).
--
-- Left out: the overlay pass (renderOverlapping draws the border and the fill separately, only for
-- Arabic, which is in the smooth font: Roblox's text draws its own border), and the check that throws when
-- text is measured on the actor thread (there is one thread). Fields that share their names with
-- methods get a leading underscore (docs/PORTING.md section 9): `_text`, `_size`,
-- `_renderOverlapping`; `width`/`height` are Visual's `_width`/`_height`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Image = J.Image
local RenderedText = Class.new("com.watabou.noosa.RenderedText", Image)

-- new RenderedText(), (int size), (String text, int size), (String text, int size, boolean
-- renderOverlapping)
function RenderedText:init(a: any?, b: number?, c: boolean?)
	Image.init(self)

	self.font = nil
	self.overlayFont = nil
	self._size = 0
	self._text = nil

	self._renderOverlapping = false

	self.renderedHeight = 0

	-- the glyph quads of the last layout, and the painted word
	self._glyphs = {}
	self._glyphCount = 0
	self._canvas = J.QuadTexture.new()
	self._painted = false

	if type(a) == "number" then
		self._size = a
	elseif b ~= nil then
		self._text = a
		self._size = b
		if c ~= nil then
			self._renderOverlapping = c
		end
		self:measure()
	end
end

-- text(String) sets it and measures; text() reads it
function RenderedText:text(...: any): string?
	if select("#", ...) == 0 then
		return self._text
	end
	self._text = ...
	self:measure()
	return nil
end

function RenderedText:size(size: number)
	self._size = size
	self:measure()
end

function RenderedText:renderOverlapping(value: boolean)
	self._renderOverlapping = value
	self:measure()
end

local alreadyReported: { number } = {}

-- the first `n` UTF-16 units of `text`
local function substring(text: string, n: number): string
	local units, count = J.Fonts.toChars(text)
	local out = {}
	local i = 0
	while i < math.min(n, count) do
		local c = units[i]
		if c >= 0xD800 and c < 0xDC00 and i + 1 < math.min(n, count) then
			local d = units[i + 1]
			table.insert(out, utf8.char(0x10000 + (c - 0xD800) * 0x400 + (d - 0xDC00)))
			i += 2
		else
			table.insert(out, utf8.char(c))
			i += 1
		end
	end
	return table.concat(out)
end

function RenderedText:measure()
	local text = self._text
	if text == nil or text == "" then
		self._text = ""
		self._width, self._height = 0, 0
		self.visible = false
		self._painted = false
		return
	else
		self.visible = true
	end

	local Fonts = J.Fonts
	self.font = Fonts.getFont(self._size, text, true, true)

	if self.font ~= nil and self.font.smooth then
		-- Roblox's text: its width as TextService gives it, the height forced as below
		self.overlayFont = nil
		self._width = self.font:measure(text)
		self._height = Jm.round(f32(self._size * f32(0.75)))
		self.renderedHeight = self._height
		self._painted = false
		return
	end

	if self._renderOverlapping then
		self.overlayFont = Fonts.getFont(self._size, text, true, false)
	end

	local font = self.font
	if font ~= nil then
		local glyphs = Class.make(Fonts.GlyphLayout, font, text)

		local units, n = Fonts.toChars(text)
		for k = 0, n - 1 do
			local c = units[k]
			local g = font:getData():getGlyph(c)
			if g == nil or g.id ~= c then
				local toException = text
				if n > 30 then
					toException = substring(text, 30) .. "..."
				end
				-- reduces logspam
				if not table.find(alreadyReported, c) then
					J.Game.reportException(
						"font file "
							.. font:toString()
							.. " could not render "
							.. utf8.char(c)
							.. " from string: "
							.. toException
					)
					table.insert(alreadyReported, c)
				end
			end
		end

		-- We use the xadvance of the last glyph in some cases to fix issues
		-- with fullwidth punctuation marks in some asian scripts
		local lastGlyph = font:getData():getGlyph(units[n - 1])
		if lastGlyph ~= nil and lastGlyph.xadvance > f32(lastGlyph.width * f32(1.5)) then
			self._width = f32(f32(glyphs.width - lastGlyph.width) + lastGlyph.xadvance)
		else
			self._width = glyphs.width
		end

		-- this is identical to l.height in most cases, but we force this for consistency.
		self._height = Jm.round(f32(self._size * f32(0.75)))
		self.renderedHeight = glyphs.height
	end
	self._painted = false
end

function RenderedText:updateMatrix()
	Image.updateMatrix(self)
	-- sometimes the font is rendered oddly, so we offset here to put it in the correct spot
	if self.renderedHeight ~= self._height then
		J.Matrix.translate(self.matrix, 0, Jm.round(f32(self._height - self.renderedHeight)))
	end
end

-- TextRenderBatch, keeping the quads: each libGDX sprite (x, y, colour, u, v for four corners) as
-- the noosa quad it hands NoosaScript, with its page
function RenderedText:_batch(): any
	local text = self
	local batch = self._batchObj
	if batch == nil then
		batch = {}
		function batch.draw(_, page: any, spriteVertices: any, offset: number, count: number)
			local glyphs = text._glyphs
			for i = offset, offset + count - 1, 20 do
				text._glyphCount += 1
				local q = glyphs[text._glyphCount]
				if q == nil then
					q = {}
					glyphs[text._glyphCount] = q
				end
				q.page = page
				q[0] = spriteVertices[i + 0]
				q[1] = spriteVertices[i + 1]

				q[2] = spriteVertices[i + 3]
				q[3] = spriteVertices[i + 4]

				q[4] = spriteVertices[i + 5]
				q[5] = spriteVertices[i + 6]

				q[6] = spriteVertices[i + 8]
				q[7] = spriteVertices[i + 9]

				q[8] = spriteVertices[i + 10]
				q[9] = spriteVertices[i + 11]

				q[10] = spriteVertices[i + 13]
				q[11] = spriteVertices[i + 14]

				q[12] = spriteVertices[i + 15]
				q[13] = spriteVertices[i + 16]

				q[14] = spriteVertices[i + 18]
				q[15] = spriteVertices[i + 19]
			end
		end
		self._batchObj = batch
	end
	return batch
end

-- Lays the word out as draw() does in the original and paints its glyphs.
function RenderedText:_paint()
	local QuadTexture = J.QuadTexture
	self._glyphCount = 0
	self.font:draw(self:_batch(), self._text, 0, 0)
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	local glyphs = self._glyphs
	for i = 1, self._glyphCount do
		local q = glyphs[i]
		x0 = math.min(x0, q[0], q[8])
		x1 = math.max(x1, q[0], q[8])
		y0 = math.min(y0, q[1], q[9])
		y1 = math.max(y1, q[1], q[9])
	end
	if self._glyphCount == 0 then
		x0, y0, x1, y1 = 0, 0, 0, 0
	end
	local canvas = self._canvas
	QuadTexture.start(canvas, x0, y0, x1, y1, false)
	for i = 1, self._glyphCount do
		local q = glyphs[i]
		local page = q.page
		-- a font kept past Fonts.reset has no pixels left, as the original's textures are disposed
		if page.pixels ~= nil then
			QuadTexture.quad(canvas, page, q[0], q[1], q[8], q[9], q[2], q[3], q[10], q[11])
		end
	end
	QuadTexture.finish(canvas)
	self._painted = true
end

function RenderedText:draw()
	if self.font ~= nil and self.font.smooth then
		self:updateMatrix()
		local script = J.NoosaScript.get()
		script:camera(self:camera())
		script:model(self.matrix)
		script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)
		-- a line box one size tall, centred on the forced height
		local pad = (self._size - self._height) / 2
		script:drawText(self._text, self._size, 0, -pad, self._width, self._height + pad)
	elseif self.font ~= nil then
		self:updateMatrix()
		if not self._painted then
			self:_paint()
		end

		local script = J.NoosaScript.get()

		script:camera(self:camera())

		script:model(self.matrix)
		script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)

		J.QuadTexture.draw(self._canvas, script)
	end
end

function RenderedText:destroy()
	Image.destroy(self)
	J.QuadTexture.release(self._canvas)
	self._painted = false
end

return RenderedText
