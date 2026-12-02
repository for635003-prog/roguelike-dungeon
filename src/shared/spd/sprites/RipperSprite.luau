-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/RipperSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local RipperSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.RipperSprite", MobSprite)

local Animation = J.MovieClip.Animation

function RipperSprite:init()
	MobSprite.init(self)

	self.alt = J.Random.Int(2) == 0

	self:texture(J.Assets.Sprites.RIPPER)

	local frames = Class.make(J.TextureFilm, self._texture, 15, 14)

	self._idle = Class.make(Animation, 4, true)
	self._idle:frames(frames, 1, 0, 1, 2)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 3, 4, 5, 6, 7, 8)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 0, 9, 10, 9)

	self.stab = Class.make(Animation, 12, false)
	self.stab:frames(frames, 0, 9, 11, 9)

	self.prep = Class.make(Animation, 1, true)
	self.prep:frames(frames, 9)

	self.leap = Class.make(Animation, 1, true)
	self.leap:frames(frames, 12)

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, 1, 13, 14, 15, 16)

	self:play(self._idle)
end

function RipperSprite:leapPrep(cell: number)
	self:turnTo(self.ch.pos, cell)
	self:play(self.prep)
end

-- jump(from, to, height, duration, callback); jump(from, to, callback) is CharSprite's, which calls
-- this one
function RipperSprite:jump(from: number, to: number, a: any, duration: number?, callback: any?)
	if duration == nil then
		MobSprite.jump(self, from, to, a)
		return
	end
	MobSprite.jump(self, from, to, a, duration, callback)
	self:play(self.leap)
end

-- attack(int cell); attack(cell, callback) is CharSprite's
function RipperSprite:attack(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.attack(self, cell, ...)
		return
	end
	MobSprite.attack(self, cell)
	if self.alt then
		self:play(self.stab)
	end
	self.alt = not self.alt
end

function RipperSprite:onComplete(anim: any)
	MobSprite.onComplete(self, if anim == self.stab then self._attack else anim)
end

return RipperSprite
