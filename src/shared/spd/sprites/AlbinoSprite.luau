-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/AlbinoSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local AlbinoSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.AlbinoSprite", MobSprite)

local Animation = J.MovieClip.Animation

function AlbinoSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.RAT)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 15)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 16, 16, 16, 17)

	self.run = Class.make(Animation, 10, true)
	self.run:frames(frames, 22, 23, 24, 25, 26)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, 18, 19, 20, 21)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, 27, 28, 29, 30)

	self:play(self._idle)
end

return AlbinoSprite
