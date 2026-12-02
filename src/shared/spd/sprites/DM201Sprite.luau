-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/DM201Sprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local DM201Sprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.DM201Sprite", MobSprite)

local Animation = J.MovieClip.Animation

function DM201Sprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.DM200)

	local frames = Class.make(J.TextureFilm, self._texture, 21, 18)

	local c = 12

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, c + 0, c + 1)

	self.run = self._idle:clone()

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, c + 4, c + 5, c + 6)

	self._zap = Class.make(Animation, 15, false)
	self._zap:frames(frames, c + 7, c + 8, c + 8, c + 7)

	self._die = Class.make(Animation, 8, false)
	self._die:frames(frames, c + 9, c + 10, c + 11)

	self:play(self._idle)
end

function DM201Sprite:blood(): number
	return 0xFFFFFF88
end

function DM201Sprite:place(cell: number)
	if self.parent ~= nil then
		self.parent:bringToFront(self)
	end
	MobSprite.place(self, cell)
end

function DM201Sprite:die()
	local Speck = J.Speck
	self:emitter():burst(Speck.factory(Speck.WOOL), 8)
	MobSprite.die(self)
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function DM201Sprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)

	local MagicMissile = J.MagicMissile
	local Sample = J.Sample
	MagicMissile.boltFromChar(self.parent, MagicMissile.CORROSION, self, cell, function()
		Sample.INSTANCE:play(J.Assets.Sounds.GAS)
		self.ch:onZapComplete()
	end)
	Sample.INSTANCE:play(J.Assets.Sounds.MISS, 1, f32(1.5))
	J.GLog.w(J.Messages.get(J.DM201, "vent"))
end

function DM201Sprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

return DM201Sprite
