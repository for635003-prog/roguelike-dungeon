-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/TextureFilm.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `frames` is Java's HashMap<Object, RectF> as a plain table: nothing iterates it, and its keys are
-- told apart the way Java's are by their type. A frame index (an Integer) is a number; a char (a
-- Character, BitmapText.Font's keys) is a one-character string, so 'A' and 65 stay different keys;
-- Java's null key (the whole texture) is TextureFilm.NULL_KEY. Arithmetic is float, as in Java.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local TextureFilm = Class.new("com.watabou.noosa.TextureFilm")

-- stands for Java's null key, which a Luau table cannot hold
TextureFilm.NULL_KEY = table.freeze({})

local FULL = nil :: any

local function keyOf(id: any): any
	if id == nil then
		return TextureFilm.NULL_KEY
	end
	return id
end

local function full(): any
	if FULL == nil then
		FULL = Class.make(J.RectF, 0, 0, 1, 1)
	end
	return FULL
end

-- the grid of the constructors: rows of `cols` frames of uw x vh, numbered row by row, shifted to
-- (shiftX, shiftY)
local function grid(
	self: any,
	width: number,
	height: number,
	cols: number,
	rows: number,
	shiftX: number?,
	shiftY: number?
)
	local RectF = J.RectF
	local uw = f32(width / self.texWidth)
	local vh = f32(height / self.texHeight)
	for i = 0, rows - 1 do
		for j = 0, cols - 1 do
			local rect = Class.make(RectF, f32(j * uw), f32(i * vh), f32((j + 1) * uw), f32((i + 1) * vh))
			if shiftX ~= nil then
				rect:shift(shiftX, shiftY :: number)
			end
			self:add(i * cols + j, rect)
		end
	end
end

-- new TextureFilm(Object tx), (SmartTexture texture, int width), (Object tx, int width, int height),
-- (TextureFilm atlas, Object key, int width, int height) and (int txWidth, int txHeight, int width,
-- int height)
function TextureFilm:init(a: any, b: any?, c: number?, d: number?)
	self.frames = {}
	self.texWidth = 0
	self.texHeight = 0

	if Class.isA(a, TextureFilm) then
		-- (TextureFilm atlas, Object key, int width, int height)
		local atlas = a
		self.texWidth = atlas.texWidth
		self.texHeight = atlas.texHeight

		local patch = atlas:get(b)

		local cols = J.Jm.toInt(f32(self:width(patch) / (c :: number)))
		local rows = J.Jm.toInt(f32(self:height(patch) / (d :: number)))
		grid(self, c :: number, d :: number, cols, rows, patch.left, patch.top)
	elseif type(a) == "number" then
		-- creates a film for a texture with known size without needing to reference it
		self.texWidth = a
		self.texHeight = b :: number
		grid(self, c :: number, d :: number, a // (c :: number), (b :: number) // (d :: number))
	elseif b == nil then
		-- (Object tx)
		local texture = J.TextureCache.get(a)

		self.texWidth = texture.width
		self.texHeight = texture.height

		self:add(nil, full())
	else
		-- (Object tx, int width, int height), and (SmartTexture texture, int width), which is
		-- this(texture, width, texture.height)
		local texture = J.TextureCache.get(a)
		local width, height = b :: number, c or texture.height

		self.texWidth = texture.width
		self.texHeight = texture.height

		grid(self, width, height, self.texWidth // width, self.texHeight // height)
	end
end

-- add(id, rect) or add(id, left, top, right, bottom) in texels
function TextureFilm:add(id: any, rect: any, top: number?, right: number?, bottom: number?)
	if type(rect) == "number" then
		self.frames[keyOf(id)] = Class.make(
			J.RectF,
			f32(rect / self.texWidth),
			f32((top :: number) / self.texHeight),
			f32((right :: number) / self.texWidth),
			f32((bottom :: number) / self.texHeight)
		)
		return
	end
	self.frames[keyOf(id)] = rect
end

function TextureFilm:get(id: any): any
	return self.frames[keyOf(id)]
end

-- width(Object id) or width(RectF frame)
function TextureFilm:width(frame: any): number
	if frame ~= nil and not Class.isA(frame, J.RectF) then
		frame = self:get(frame)
	end
	return f32(frame:width() * self.texWidth)
end

-- height(Object id) or height(RectF frame)
function TextureFilm:height(frame: any): number
	if frame ~= nil and not Class.isA(frame, J.RectF) then
		frame = self:get(frame)
	end
	return f32(frame:height() * self.texHeight)
end

return TextureFilm
