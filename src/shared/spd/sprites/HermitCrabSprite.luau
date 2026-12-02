-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/HermitCrabSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local HermitCrabSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.HermitCrabSprite", MobSprite)

local Animation = J.MovieClip.Animation

function HermitCrabSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.CRAB)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 16)

	local c = 16

	self._idle = Class.make(Animation, 5, true)
	self._idle:frames(frames, 0 + c, 1 + c, 0 + c, 2 + c)

	self.run = Class.make(Animation, 10, true) --slower run animation
	self.run:frames(frames, 3 + c, 4 + c, 5 + c, 6 + c)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 7 + c, 8 + c, 9 + c)

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 10 + c, 11 + c, 12 + c, 13 + c)

	self:play(self._idle)
end

function HermitCrabSprite:blood(): number
	return 0xFFFFEA80
end

return HermitCrabSprite
