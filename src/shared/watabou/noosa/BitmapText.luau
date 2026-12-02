-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/BitmapText.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Text in a bitmap font, one quad per char (the 3x5 pixel font of StatusPane, ItemSlot,
-- BuffIndicator). `quads` holds the chars' quads exactly as Java builds them, in float. How it is
-- shown: where Java uploads them to its vertex buffer (draw() with `dirty` set), they are painted
-- into the text's own texture instead (QuadTexture: one pixel per font texel over the quads'
-- bounds, each char over the ones before it, as the font's tracking of -1 makes neighbours share
-- a column), and the text is drawn as one quad with its matrix and colour. A number changes
-- texture only when it changes.
--
-- Text is read as Java's chars (UTF-16 units, Fonts.toChars); a char is a one-character string
-- when it is a key of a Font (TextureFilm's keys). Fields that share their names with methods get
-- a leading underscore (docs/PORTING.md section 9): `_text`, `_font`; `width`/`height` are
-- Visual's `_width`/`_height`. The Font's cut of a colour-marked bitmap is Fonts.splitBy (the same
-- lines of the original, ported in src/shared/Gfx/Fonts.luau and checked there).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Visual = J.Visual
local BitmapText = Class.new("com.watabou.noosa.BitmapText", Visual)

-- the char a UTF-16 unit is, as a Font's key
local charCache: { [number]: string } = {}
local function char(unit: number): string
	local s = charCache[unit]
	if s == nil then
		s = utf8.char(unit)
		charCache[unit] = s
	end
	return s
end

-- new BitmapText(), new BitmapText(Font font), new BitmapText(String text, Font font)
function BitmapText:init(a: any?, b: any?)
	local text, font = "", nil
	if type(a) == "string" then
		text, font = a, b
	elseif a ~= nil then
		font = a
	elseif b ~= nil then
		-- new BitmapText(null, font)
		text, font = nil, b
	end

	Visual.init(self, 0, 0, 0, 0)

	self.vertices = J.JArray.new(16, 0)
	self.quads = nil

	self.realLength = 0

	self.dirty = true

	self._text = text
	self._font = font

	-- the painted text (the original's vertex buffer)
	self._canvas = J.QuadTexture.new()
end

function BitmapText:updateMatrix()
	-- "origin" field is ignored
	local Matrix = J.Matrix
	local matrix = self.matrix
	Matrix.setIdentity(matrix)
	Matrix.translate(matrix, self.x, self.y)
	Matrix.scale(matrix, self.scale.x, self.scale.y)
	Matrix.rotate(matrix, self.angle)
end

-- Where the original uploads the quads to its vertex buffer: paints the chars.
function BitmapText:_paint()
	local QuadTexture = J.QuadTexture
	local canvas = self._canvas
	local q = self.quads
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for i = 0, self.realLength - 1 do
		local o = i * 16
		x0 = math.min(x0, q[o], q[o + 8])
		x1 = math.max(x1, q[o], q[o + 8])
		y0 = math.min(y0, q[o + 1], q[o + 9])
		y1 = math.max(y1, q[o + 1], q[o + 9])
	end
	local texture = self._font.texture
	if self.realLength == 0 then
		x0, y0, x1, y1 = 0, 0, 0, 0
	end
	QuadTexture.start(canvas, x0, y0, x1, y1, texture.fModeMax == J.SmartTexture.LINEAR)
	local src = QuadTexture.ofTexture(texture)
	for i = 0, self.realLength - 1 do
		local o = i * 16
		QuadTexture.quad(canvas, src, q[o], q[o + 1], q[o + 8], q[o + 9], q[o + 2], q[o + 3], q[o + 10], q[o + 11])
	end
	QuadTexture.finish(canvas)
end

function BitmapText:draw()
	Visual.draw(self)

	if self.dirty then
		self:updateVertices()
		self:_paint()
	end

	local script = J.NoosaScript.get()

	self._font.texture:bind()

	script:camera(self:camera())

	script:model(self.matrix)
	script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)
	J.QuadTexture.draw(self._canvas, script)
end

function BitmapText:destroy()
	Visual.destroy(self)
	J.QuadTexture.release(self._canvas)
end

function BitmapText:updateVertices()
	self._width = 0
	self._height = 0

	if self._text == nil then
		self._text = ""
	end

	local units, length = J.Fonts.toChars(self._text)
	local font = self._font
	local vertices = self.vertices

	local quads = J.JArray.new(length * 16, 0)
	self.quads = quads
	self.realLength = 0

	for i = 0, length - 1 do
		local rect = font:get(char(units[i]))

		local w = font:width(rect)
		local h = font:height(rect)

		local width = self._width

		vertices[0] = width
		vertices[1] = 0

		vertices[2] = rect.left
		vertices[3] = rect.top

		vertices[4] = f32(width + w)
		vertices[5] = 0

		vertices[6] = rect.right
		vertices[7] = rect.top

		vertices[8] = f32(width + w)
		vertices[9] = h

		vertices[10] = rect.right
		vertices[11] = rect.bottom

		vertices[12] = width
		vertices[13] = h

		vertices[14] = rect.left
		vertices[15] = rect.bottom

		local o = self.realLength * 16
		for k = 0, 15 do
			quads[o + k] = vertices[k]
		end
		self.realLength += 1

		self._width = f32(width + f32(w + font.tracking))
		if h > self._height then
			self._height = h
		end
	end

	if length > 0 then
		self._width = f32(self._width - font.tracking)
	end

	self.dirty = false
end

function BitmapText:measure()
	self._width = 0
	self._height = 0

	if self._text == nil then
		self._text = ""
	end

	local units, length = J.Fonts.toChars(self._text)
	local font = self._font
	for i = 0, length - 1 do
		local rect = font:get(char(units[i]))

		local w = font:width(rect)
		local h = font:height(rect)

		self._width = f32(self._width + f32(w + font.tracking))
		if h > self._height then
			self._height = h
		end
	end

	if length > 0 then
		self._width = f32(self._width - font.tracking)
	end
end

function BitmapText:baseLine(): number
	return f32(self._font.baseLine * self.scale.y)
end

-- font() reads it; font(value) sets it
function BitmapText:font(value: any?): any
	if value == nil then
		return self._font
	end
	self._font = value
	return nil
end

-- text() reads it; text(str) sets it
function BitmapText:text(...: any): string?
	if select("#", ...) == 0 then
		return self._text
	end
	local str = ...
	if str == nil or str ~= self._text then
		self._text = str
		self.dirty = true
	end
	return nil
end

-- ---------- BitmapText.Font ----------

local TextureFilm = J.TextureFilm
local Font = Class.new("com.watabou.noosa.BitmapText$Font", TextureFilm)
BitmapText.Font = Font

Font.LATIN_FULL =
	" !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~\u{7F}"

-- new Font(SmartTexture tx), (tx, int width, String chars) and (tx, int width, int height,
-- String chars)
function Font:init(tx: any, a: any?, b: any?, c: any?)
	TextureFilm.init(self, tx)

	self.tracking = 0
	self.baseLine = 0

	self.lineHeight = 0

	self.texture = tx

	if a == nil then
		return
	end
	local width, height, chars
	if c == nil then
		width, height, chars = a, tx.height, b
	else
		width, height, chars = a, b, c
	end

	local uw = f32(width / tx.width)
	local vh = f32(height / tx.height)

	local left = 0
	local top = 0
	local bottom = vh

	local units, length = J.Fonts.toChars(chars)
	local RectF = J.RectF
	for i = 0, length - 1 do
		local l = left
		left = f32(left + uw)
		local rect = Class.make(RectF, l, top, left, bottom)
		self:add(char(units[i]), rect)
		if left >= 1 then
			left = 0
			top = bottom
			bottom = f32(bottom + vh)
		end
	end

	self.lineHeight = height
	self.baseLine = height
end

function Font:splitBy(bitmap: any, height: number, color: number, chars: string)
	local frames, lineHeight =
		J.Fonts.splitBy({ w = bitmap.width, h = bitmap.height, buf = bitmap.pixels }, height, color, chars)
	local RectF = J.RectF
	for code, r in frames do
		self:add(char(code), Class.make(RectF, r.left, r.top, r.right, r.bottom))
	end

	self.lineHeight = lineHeight
	self.baseLine = lineHeight
end

-- colorMarked(SmartTexture tex, int color, String chars) or (tex, int height, int color, chars)
function Font.colorMarked(tex: any, a: number, b: any, c: string?): any
	local font = Class.make(Font, tex)
	if c == nil then
		font:splitBy(tex._bitmap, tex.height, a, b)
	else
		font:splitBy(tex._bitmap, a, b, c)
	end
	return font
end

-- get(char ch): the char's frame, or '?' for a char the font lacks; other keys as TextureFilm's
function Font:get(ch: any): any
	if type(ch) ~= "string" then
		return TextureFilm.get(self, ch)
	end
	if self.frames[ch] ~= nil then
		return TextureFilm.get(self, ch)
	else
		return TextureFilm.get(self, "?")
	end
end

return BitmapText
