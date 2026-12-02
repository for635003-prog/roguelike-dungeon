-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/gltextures/SmartTexture.java and the parts of
-- glwrap/Texture.java it relies on (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's field `bitmap` shares its name with the method bitmap(Pixmap), so the field is
-- `_bitmap` (docs/PORTING.md section 9).
--
-- A texture is its Pixmap plus the filter and wrap modes. There is no GL: the presenter uploads
-- the pixmap into an EditableImage when it first draws the texture, and again when the pixmap's
-- version changes (FogOfWar and other textures drawn into at run time).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local SmartTexture = Class.new("com.watabou.gltextures.SmartTexture")

-- glwrap.Texture's modes
SmartTexture.NEAREST = 0x2600
SmartTexture.LINEAR = 0x2601
SmartTexture.REPEAT = 0x2901
SmartTexture.MIRROR = 0x8370
SmartTexture.CLAMP = 0x812F

-- new SmartTexture(bitmap) and new SmartTexture(bitmap, filtering, wrapping, premultiplied)
function SmartTexture:init(bitmap: any, filtering: number?, wrapping: number?, premultiplied: boolean?)
	self.id = -1
	self._bitmap = bitmap
	self.width = bitmap:getWidth()
	self.height = bitmap:getHeight()
	local f = filtering or SmartTexture.NEAREST
	local w = wrapping or SmartTexture.CLAMP
	self.fModeMin, self.fModeMax = f, f
	self.wModeH, self.wModeV = w, w
	self.premultiplied = premultiplied or false
	-- the Atlas made over this texture, if any (Atlas sets it)
	self.atlas = nil
	-- the presenter's handle for this texture's EditableImage; nil until first drawn
	self.gpu = nil
end

function SmartTexture:filter(minMode: number, maxMode: number)
	self.fModeMin = minMode
	self.fModeMax = maxMode
end

function SmartTexture:wrap(s: number, t: number)
	self.wModeH = s
	self.wModeV = t
end

function SmartTexture:bitmap(bitmap: any)
	self._bitmap = bitmap
	self.width = bitmap:getWidth()
	self.height = bitmap:getHeight()
	-- a new pixmap: the presenter sees it and uploads it again
end

-- getPixel: the colour as Java's ARGB int
function SmartTexture:getPixel(x: number, y: number): number
	local color = self._bitmap:getPixel(x, y)
	local argb = bit32.bor(bit32.lshift(color, 24), bit32.rshift(color, 8))
	return J.Jm.i32(argb)
end

function SmartTexture:bind() end

function SmartTexture:reload()
	local gpu = self.gpu
	if gpu ~= nil and gpu.destroy ~= nil then
		gpu.destroy()
	end
	self.gpu = nil
end

function SmartTexture:delete()
	if self._bitmap then
		self._bitmap:dispose()
	end
	self._bitmap = nil
	-- the presenter's EditableImages are destroyed with it
	local gpu = self.gpu
	if gpu ~= nil and gpu.destroy ~= nil then
		gpu.destroy()
	end
	self.gpu = nil
	self.deleted = true
end

function SmartTexture:uvRect(left: number, top: number, right: number, bottom: number): any
	return Class.make(J.RectF, left / self.width, top / self.height, right / self.width, bottom / self.height)
end

function SmartTexture:uvRectBySize(left: number, top: number, width: number, height: number): any
	return self:uvRect(left, top, left + width, top + height)
end

return SmartTexture
