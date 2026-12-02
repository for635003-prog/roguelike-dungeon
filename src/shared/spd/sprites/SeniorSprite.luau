-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SeniorSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local SeniorSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SeniorSprite", MobSprite)

local Animation = J.MovieClip.Animation

function SeniorSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.MONK)

	local frames = Class.make(J.TextureFilm, self._texture, 15, 14)

	self._idle = Class.make(Animation, 6, true)
	self._idle:frames(frames, 18, 17, 18, 19)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 28, 29, 30, 31, 32, 33)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 20, 21, 20, 21)

	self.kick = Class.make(Animation, 10, false)
	self.kick:frames(frames, 22, 23, 22)

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, 18, 24, 25, 25, 26, 27)

	self:play(self._idle)
end

-- attack(int cell); attack(cell, callback) is CharSprite's
function SeniorSprite:attack(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.attack(self, cell, ...)
		return
	end
	MobSprite.attack(self, cell)
	if J.Random.Float() < f32(0.3) then
		self:play(self.kick)
	end
end

function SeniorSprite:onComplete(anim: any)
	MobSprite.onComplete(self, if anim == self.kick then self._attack else anim)
end

return SeniorSprite
