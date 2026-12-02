-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/RotLasherSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local RotLasherSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.RotLasherSprite", MobSprite)

local Animation = J.MovieClip.Animation

function RotLasherSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.ROT_LASH)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 16)

	self._idle = Class.make(Animation, 0, true)
	self._idle:frames(frames, 0)

	self.run = Class.make(Animation, 0, true)
	self.run:frames(frames, 0)

	self._attack = Class.make(Animation, 24, false)
	self._attack:frames(frames, 0, 1, 2, 2, 1)

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 3, 4, 5, 6)

	self:play(self._idle)
end

function RotLasherSprite:blood(): number
	return 0xFF88CC44
end

return RotLasherSprite
