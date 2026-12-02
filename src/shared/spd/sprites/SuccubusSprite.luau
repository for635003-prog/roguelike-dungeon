-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SuccubusSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local SuccubusSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SuccubusSprite", MobSprite)

local Animation = J.MovieClip.Animation

function SuccubusSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.SUCCUBUS)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 15)

	self._idle = Class.make(Animation, 8, true)
	self._idle:frames(frames, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 2, 2, 2, 1)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 3, 4, 5, 6, 7, 8)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 9, 10, 11)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, 12)

	self:play(self._idle)
end

function SuccubusSprite:die()
	MobSprite.die(self)
	local Speck = J.Speck
	self:emitter():burst(Speck.factory(Speck.HEART), 6)
	self:emitter():burst(J.ShadowParticle.UP, 8)
end

return SuccubusSprite
