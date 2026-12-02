-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/ImpSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local ImpSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ImpSprite", MobSprite)

local Animation = J.MovieClip.Animation

function ImpSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.IMP)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 14)

	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(
		frames,
		0,
		1,
		2,
		3,
		0,
		1,
		2,
		3,
		0,
		0,
		0,
		4,
		4,
		4,
		4,
		4,
		4,
		4,
		4,
		4,
		4,
		0,
		1,
		2,
		3,
		0,
		1,
		2,
		3,
		0,
		1,
		3,
		0,
		0,
		0,
		4,
		4,
		4,
		4,
		4,
		4,
		4,
		4,
		0,
		0,
		0,
		4,
		4,
		4,
		4,
		4,
		4,
		4,
		4
	)

	self.run = Class.make(Animation, 20, true)
	self.run:frames(frames, 0)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, 0)

	self:play(self._idle)
end

function ImpSprite:onComplete(anim: any)
	if anim == self._die then
		local Speck = J.Speck
		self:emitter():burst(Speck.factory(Speck.WOOL), 15)
		self:killAndErase()
	else
		MobSprite.onComplete(self, anim)
	end
end

return ImpSprite
