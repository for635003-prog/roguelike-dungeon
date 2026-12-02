-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/CrabSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local CrabSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.CrabSprite", MobSprite)

local Animation = J.MovieClip.Animation

function CrabSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.CRAB)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 16)

	self._idle = Class.make(Animation, 5, true)
	self._idle:frames(frames, 0, 1, 0, 2)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 3, 4, 5, 6)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 7, 8, 9)

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 10, 11, 12, 13)

	self:play(self._idle)
end

function CrabSprite:blood(): number
	return 0xFFFFEA80
end

return CrabSprite
