-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GhoulSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `crumple` shares its name with the method crumple(), so it is `_crumple`
-- (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local GhoulSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.GhoulSprite", MobSprite)

local Animation = J.MovieClip.Animation

function GhoulSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.GHOUL)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 14)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 0, 0, 0, 1)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, 2, 3, 4, 5, 6, 7)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 0, 8, 9)

	self._crumple = Class.make(Animation, 15, false)
	self._crumple:frames(frames, 0, 10, 11, 12)

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, 0, 10, 11, 12, 13)

	self:play(self._idle)
end

function GhoulSprite:crumple()
	self:hideEmo()
	self:processStateRemoval(J.CharSprite.State.PARALYSED)
	self:play(self._crumple)
end

function GhoulSprite:die()
	if self.curAnim == self._crumple then
		--causes the sprite to not rise then fall again when dying.
		local frames = self._die._frames
		frames[2] = frames[3]
		frames[1] = frames[2]
		frames[0] = frames[1]
	end
	MobSprite.die(self)
end

return GhoulSprite
