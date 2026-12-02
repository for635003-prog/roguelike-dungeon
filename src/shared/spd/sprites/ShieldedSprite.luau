-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/ShieldedSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local ShieldedSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ShieldedSprite", MobSprite)

local Animation = J.MovieClip.Animation

function ShieldedSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.BRUTE)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 16)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 21, 21, 21, 22, 21, 21, 22, 22)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, 25, 26, 27, 28)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 23, 24)

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 29, 30, 31)

	self:play(self._idle)
end

return ShieldedSprite
