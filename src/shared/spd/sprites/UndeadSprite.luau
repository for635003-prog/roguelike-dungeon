-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/UndeadSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local UndeadSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.UndeadSprite", MobSprite)

local Animation = J.MovieClip.Animation

function UndeadSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.UNDEAD)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 16)

	self._idle = Class.make(Animation, 12, true)
	self._idle:frames(frames, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 4, 5, 6, 7, 8, 9)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, 14, 15, 16)

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 10, 11, 12, 13)

	self:play(self._idle)
end

function UndeadSprite:blood(): number
	return 0xFFcccccc
end

function UndeadSprite:die()
	MobSprite.die(self)
	if J.Dungeon.level.heroFOV[self.ch.pos] then
		local Speck = J.Speck
		self:emitter():burst(Speck.factory(Speck.BONE), 3)
	end
end

return UndeadSprite
