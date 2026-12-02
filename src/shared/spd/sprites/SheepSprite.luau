-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SheepSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local SheepSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SheepSprite", MobSprite)

local Animation = J.MovieClip.Animation

function SheepSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.SHEEP)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 15)

	self._idle = Class.make(Animation, 8, true)
	self._idle:frames(frames, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 0)

	self.run = self._idle:clone()
	self._attack = self._idle:clone()

	self._die = Class.make(Animation, 20, false)
	self._die:frames(frames, 0)

	self:play(self._idle)
	self.curFrame = J.Random.Int(self.curAnim._frames.length)
end

return SheepSprite
