-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GhostSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local GhostSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.GhostSprite", MobSprite)

local Animation = J.MovieClip.Animation

function GhostSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.GHOST)

	local frames = Class.make(J.TextureFilm, self._texture, 14, 15)

	self._idle = Class.make(Animation, 5, true)
	self._idle:frames(frames, 0, 1)

	self.run = Class.make(Animation, 10, true)
	self.run:frames(frames, 0, 1)

	self._attack = Class.make(Animation, 10, false)
	self._attack:frames(frames, 0, 2, 3)

	self._die = Class.make(Animation, 8, false)
	self._die:frames(frames, 0, 4, 5, 6, 7)

	self:play(self._idle)
end

function GhostSprite:blood(): number
	return 0xFFFFFF
end

function GhostSprite:draw()
	local Blending = J.Blending
	Blending.setLightMode()
	MobSprite.draw(self)
	Blending.setNormalMode()
end

function GhostSprite:die()
	MobSprite.die(self)
	local f32 = J.Jm.f32
	self:emitter():start(J.ShaftParticle.FACTORY, f32(0.3), 4)
	local Speck = J.Speck
	self:emitter():start(Speck.factory(Speck.LIGHT), f32(0.2), 3)
end

return GhostSprite
