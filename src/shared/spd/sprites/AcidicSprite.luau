-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/AcidicSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local ScorpioSprite = J.ScorpioSprite
local AcidicSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.AcidicSprite", ScorpioSprite)

local Animation = J.MovieClip.Animation

function AcidicSprite:init()
	ScorpioSprite.init(self)

	self:texture(J.Assets.Sprites.SCORPIO)

	local frames = Class.make(J.TextureFilm, self._texture, 17, 17)

	self._idle = Class.make(Animation, 12, true)
	self._idle:frames(frames, 15, 15, 15, 15, 15, 15, 15, 15, 16, 17, 16, 17, 16, 17)

	self.run = Class.make(Animation, 4, true)
	self.run:frames(frames, 20, 21)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, 15, 18, 19)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 15, 22, 23, 24, 25)

	self:play(self._idle)
end

function AcidicSprite:blood(): number
	return 0xFF66FF22
end

return AcidicSprite
