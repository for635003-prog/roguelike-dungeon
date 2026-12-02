-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/PiranhaSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local PiranhaSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.PiranhaSprite", MobSprite)

local Animation = J.MovieClip.Animation

function PiranhaSprite:init()
	MobSprite.init(self)

	self.renderShadow = false
	self.perspectiveRaise = J.Jm.f32(0.2)

	self:texture(J.Assets.Sprites.PIRANHA)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 16)

	self._idle = Class.make(Animation, 8, true)
	self._idle:frames(frames, 0, 1, 2, 1)

	self.run = Class.make(Animation, 20, true)
	self.run:frames(frames, 0, 1, 2, 1)

	self._attack = Class.make(Animation, 20, false)
	self._attack:frames(frames, 3, 4, 5, 6, 7, 8, 9, 10, 11)

	self._die = Class.make(Animation, 4, false)
	self._die:frames(frames, 12, 13, 14)

	self:play(self._idle)
end

function PiranhaSprite:link(ch: any)
	MobSprite.link(self, ch)
	self.renderShadow = false
end

function PiranhaSprite:onComplete(anim: any)
	MobSprite.onComplete(self, anim)

	if anim == self._attack then
		J.GameScene.ripple(self.ch.pos)
	end
end

return PiranhaSprite
