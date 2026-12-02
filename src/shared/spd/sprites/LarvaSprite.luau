-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/LarvaSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local LarvaSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.LarvaSprite", MobSprite)

local Animation = J.MovieClip.Animation

function LarvaSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.LARVA)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 8)

	self._idle = Class.make(Animation, 5, true)
	self._idle:frames(frames, 4, 4, 4, 4, 4, 5, 5)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, 0, 1, 2, 3)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, 6, 5, 7)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, 8)

	self:play(self._idle)
end

function LarvaSprite:blood(): number
	return 0xbbcc66
end

function LarvaSprite:die()
	J.Splash.at(self:center(), self:blood(), 10)
	MobSprite.die(self)
end

return LarvaSprite
