-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SlimeSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local SlimeSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SlimeSprite", MobSprite)

local Animation = J.MovieClip.Animation

function SlimeSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.SLIME)

	local frames = Class.make(J.TextureFilm, self._texture, 14, 12)

	self._idle = Class.make(Animation, 3, true)
	self._idle:frames(frames, 0, 1, 1, 0)

	self.run = Class.make(Animation, 10, true)
	self.run:frames(frames, 0, 2, 3, 3, 2, 0)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, 2, 3, 4, 6, 5)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, 0, 5, 6, 7)

	self:play(self._idle)
end

function SlimeSprite:blood(): number
	return 0xFF88CC44
end

return SlimeSprite
