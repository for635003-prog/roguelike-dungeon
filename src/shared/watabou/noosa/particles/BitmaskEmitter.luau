-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/particles/BitmaskEmitter.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class; nothing in the original makes one. The private fields map, mapW and mapH keep
-- their names; the target image's texture is Image's `_texture` and the texture's pixmap
-- SmartTexture's `_bitmap` (docs/PORTING.md section 9), whose getPixel gives libGDX's RGBA8888, so
-- `& 0x000000FF` is the alpha. Floats are f32 and (int) casts truncate, as Java's. Checked by
-- tests/spec/bitmask_emitter.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Emitter = J.Emitter
local BitmaskEmitter = Class.new("com.watabou.noosa.particles.BitmaskEmitter", Emitter)

-- DON'T USE WITH COMPLETELY TRANSPARENT IMAGES!!!

function BitmaskEmitter:init(target: any)
	Emitter.init(self)

	self.target = target

	self.map = target._texture
	self.mapW = self.map._bitmap:getWidth()
	self.mapH = self.map._bitmap:getHeight()
end

function BitmaskEmitter:emit(index: number)
	local Random = J.Random
	local target = self.target
	local frame = target:frame()
	local ofsX = f32(frame.left * self.mapW)
	local ofsY = f32(frame.top * self.mapH)

	local x, y
	repeat
		x = f32(Random.Float(frame:width()) * self.mapW)
		y = f32(Random.Float(frame:height()) * self.mapH)
	until bit32.band(self.map._bitmap:getPixel(Jm.toInt(f32(x + ofsX)), Jm.toInt(f32(y + ofsY))), 0x000000FF) ~= 0

	self.factory:emit(self, index, f32(target.x + f32(x * target.scale.x)), f32(target.y + f32(y * target.scale.y)))
end

return BitmaskEmitter
