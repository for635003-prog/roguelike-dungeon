-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/YogSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local YogSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.YogSprite", MobSprite)

local Animation = J.MovieClip.Animation

function YogSprite:init()
	MobSprite.init(self)

	self.perspectiveRaise = f32(5 / 16)

	self:texture(J.Assets.Sprites.YOG)

	local frames = Class.make(J.TextureFilm, self._texture, 20, 19)

	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(frames, 0, 1, 2, 2, 1, 0, 3, 4, 4, 3, 0, 5, 6, 6, 5)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, 0)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 0)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, 0, 7, 8, 9)

	self:play(self._idle)
end

function YogSprite:link(ch: any)
	MobSprite.link(self, ch)
	self.renderShadow = false
end

function YogSprite:die()
	MobSprite.die(self)
	J.Splash.at(self:center(), self:blood(), 12)
end

return YogSprite
