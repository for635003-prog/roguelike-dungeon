-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GuardSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local GuardSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.GuardSprite", MobSprite)

local Animation = J.MovieClip.Animation

function GuardSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.GUARD)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 16)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 0, 0, 0, 1, 0, 0, 1, 1)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 2, 3, 4, 5, 6, 7)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 8, 9, 10)

	self._die = Class.make(Animation, 8, false)
	self._die:frames(frames, 11, 12, 13, 14)

	self:play(self._idle)
end

-- play(Animation anim); play(anim, force) is MovieClip's
function GuardSprite:play(anim: any, ...: any)
	if select("#", ...) > 0 then
		MobSprite.play(self, anim, ...)
		return
	end
	if anim == self._die then
		self:emitter():burst(J.ShadowParticle.UP, 4)
	end
	MobSprite.play(self, anim)
end

return GuardSprite
