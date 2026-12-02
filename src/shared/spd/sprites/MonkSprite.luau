-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/MonkSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local MonkSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.MonkSprite", MobSprite)

local Animation = J.MovieClip.Animation

function MonkSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.MONK)

	local frames = Class.make(J.TextureFilm, self._texture, 15, 14)

	self._idle = Class.make(Animation, 6, true)
	self._idle:frames(frames, 1, 0, 1, 2)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 11, 12, 13, 14, 15, 16)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 3, 4, 3, 4)

	self.kick = Class.make(Animation, 10, false)
	self.kick:frames(frames, 5, 6, 5)

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, 1, 7, 8, 8, 9, 10)

	self:play(self._idle)
end

-- attack(int cell); attack(cell, callback) is CharSprite's
function MonkSprite:attack(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.attack(self, cell, ...)
		return
	end
	MobSprite.attack(self, cell)
	if J.Random.Float() < f32(0.5) then
		self:play(self.kick)
	end
end

function MonkSprite:onComplete(anim: any)
	MobSprite.onComplete(self, if anim == self.kick then self._attack else anim)
end

return MonkSprite
