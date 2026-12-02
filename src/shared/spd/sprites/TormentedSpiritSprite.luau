-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/TormentedSpiritSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local TormentedSpiritSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.TormentedSpiritSprite", MobSprite)

local Animation = J.MovieClip.Animation

function TormentedSpiritSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.WRAITH)

	local frames = Class.make(J.TextureFilm, self._texture, 14, 15)

	local c = 9

	self._idle = Class.make(Animation, 5, true)
	self._idle:frames(frames, c + 0, c + 1)

	self.run = Class.make(Animation, 10, true)
	self.run:frames(frames, c + 0, c + 1)

	self._attack = Class.make(Animation, 10, false)
	self._attack:frames(frames, c + 0, c + 2, c + 3)

	self._die = Class.make(Animation, 8, false)
	self._die:frames(frames, c + 0, c + 4, c + 5, c + 6, c + 7)

	self:play(self._idle)
end

function TormentedSpiritSprite:blood(): number
	return 0x88BB0000
end

return TormentedSpiritSprite
