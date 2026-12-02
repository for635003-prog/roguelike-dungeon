-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GnollSapperSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local GnollSapperSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.GnollSapperSprite", MobSprite)

local Animation = J.MovieClip.Animation

function GnollSapperSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.GNOLL_SAPPER)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 15)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 0, 0, 0, 1, 0, 0, 1, 1)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, 4, 5, 6, 7)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 2, 3, 0)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 8, 9, 10)

	self:play(self._idle)
end

function GnollSapperSprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

return GnollSapperSprite
