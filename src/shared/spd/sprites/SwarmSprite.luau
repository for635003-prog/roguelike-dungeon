-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SwarmSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local SwarmSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SwarmSprite", MobSprite)

local Animation = J.MovieClip.Animation

function SwarmSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.SWARM)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 16)

	self._idle = Class.make(Animation, 15, true)
	self._idle:frames(frames, 0, 1, 2, 3, 4, 5)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 0, 1, 2, 3, 4, 5)

	self._attack = Class.make(Animation, 20, false)
	self._attack:frames(frames, 6, 7, 8, 9)

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, 10, 11, 12, 13, 14)

	self:play(self._idle)
end

function SwarmSprite:blood(): number
	return 0xFF8BA077
end

return SwarmSprite
