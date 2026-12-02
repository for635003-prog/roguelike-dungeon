-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/BanditSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local BanditSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.BanditSprite", MobSprite)

local Animation = J.MovieClip.Animation

function BanditSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.THIEF)
	local film = Class.make(J.TextureFilm, self._texture, 12, 13)

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(film, 21, 21, 21, 22, 21, 21, 21, 21, 22)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(film, 21, 21, 23, 24, 24, 25)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(film, 25, 27, 28, 29, 30)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(film, 31, 32, 33)

	self:idle()
end

return BanditSprite
