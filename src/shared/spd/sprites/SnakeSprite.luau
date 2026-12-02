-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SnakeSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local SnakeSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SnakeSprite", MobSprite)

local Animation = J.MovieClip.Animation

function SnakeSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.SNAKE)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 11)

	--many frames here as we want the rising/falling to be slow but the tongue to be fast
	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(frames, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 3, 2, 1, 1)

	self.run = Class.make(Animation, 8, true)
	self.run:frames(frames, 4, 5, 6, 7)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, 8, 9, 10, 9, 0)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, 11, 12, 13)

	self:play(self._idle)
end

return SnakeSprite
