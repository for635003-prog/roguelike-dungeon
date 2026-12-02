-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/EarthGuardianSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local EarthGuardianSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.EarthGuardianSprite", MobSprite)

local Animation = J.MovieClip.Animation

function EarthGuardianSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.GUARDIAN)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 15)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 0, 0, 0, 0, 0, 1, 1)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 2, 3, 4, 5, 6, 7)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 8, 9, 10)

	self._die = Class.make(Animation, 5, false)
	self._die:frames(frames, 11, 12, 13, 14, 15, 15)

	self:play(self._idle)
end

function EarthGuardianSprite:blood(): number
	return 0xFF966400
end

return EarthGuardianSprite
