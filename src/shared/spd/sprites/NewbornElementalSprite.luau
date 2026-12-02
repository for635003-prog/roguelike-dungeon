-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/NewbornElementalSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local NewbornElementalSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.NewbornElementalSprite", MobSprite)

local Animation = J.MovieClip.Animation

function NewbornElementalSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.ELEMENTAL)

	local ofs = 21

	local frames = Class.make(J.TextureFilm, self._texture, 12, 14)

	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(frames, ofs + 0, ofs + 1, ofs + 2)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, ofs + 0, ofs + 1, ofs + 3)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, ofs + 4, ofs + 5, ofs + 6)

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, ofs + 7, ofs + 8, ofs + 9, ofs + 10, ofs + 11, ofs + 12, ofs + 13, ofs + 12)

	self:play(self._idle)
end

function NewbornElementalSprite:blood(): number
	return 0xFFFF7D13
end

function NewbornElementalSprite:link(ch: any)
	MobSprite.link(self, ch)
	self:add(J.CharSprite.State.BURNING)
end

function NewbornElementalSprite:die()
	MobSprite.die(self)
	self:processStateRemoval(J.CharSprite.State.BURNING)
end

return NewbornElementalSprite
