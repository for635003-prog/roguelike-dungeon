-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/WarlockSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local WarlockSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.WarlockSprite", MobSprite)

local Animation = J.MovieClip.Animation

function WarlockSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.WARLOCK)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 15)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 0, 0, 0, 1, 0, 0, 1, 1)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 0, 2, 3, 4)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 0, 5, 6)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, 0, 7, 8, 8, 9, 10)

	self:play(self._idle)
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function WarlockSprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)

	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(self.parent, MagicMissile.SHADOW, self, cell, function()
		self.ch:onZapComplete()
	end)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function WarlockSprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

return WarlockSprite
