-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GnollTricksterSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local GnollTricksterSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.GnollTricksterSprite", MobSprite)

local Animation = J.MovieClip.Animation

function GnollTricksterSprite:init()
	MobSprite.init(self)
	self.cast = nil

	self:texture(J.Assets.Sprites.GNOLL)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 15)

	local c = 42

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 0 + c, 0 + c, 0 + c, 1 + c, 0 + c, 0 + c, 1 + c, 1 + c)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, 4 + c, 5 + c, 6 + c, 7 + c)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 2 + c, 3 + c, 0 + c)

	self.cast = self._attack:clone()

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 8 + c, 9 + c, 10 + c)

	self:play(self._idle)
end

-- attack(int cell); attack(cell, callback) is CharSprite's
function GnollTricksterSprite:attack(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.attack(self, cell, ...)
		return
	end
	if not J.Dungeon.level:adjacent(cell, self.ch.pos) then
		self.parent:recycle(J.MissileSprite):reset(self, cell, Class.make(J.ParalyticDart), function()
			self.ch:onAttackComplete()
		end)

		self:play(self.cast)
		self:turnTo(self.ch.pos, cell)
	else
		MobSprite.attack(self, cell)
	end
end

return GnollTricksterSprite
