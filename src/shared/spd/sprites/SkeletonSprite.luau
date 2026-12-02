-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SkeletonSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local SkeletonSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SkeletonSprite", MobSprite)

local Animation = J.MovieClip.Animation

function SkeletonSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.SKELETON)

	local frames = Class.make(J.TextureFilm, self._texture, 12, self:texHeight())

	local c = self:texOffset()

	self._idle = Class.make(Animation, 12, true)
	self._idle:frames(
		frames,
		0 + c,
		0 + c,
		0 + c,
		0 + c,
		0 + c,
		0 + c,
		0 + c,
		0 + c,
		0 + c,
		0 + c,
		0 + c,
		0 + c,
		0 + c,
		1 + c,
		2 + c,
		3 + c
	)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 4 + c, 5 + c, 6 + c, 7 + c, 8 + c, 9 + c)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, 14 + c, 15 + c, 16 + c)

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 10 + c, 11 + c, 12 + c, 13 + c)

	self:play(self._idle)
end

function SkeletonSprite:blood(): number
	return 0xFFcccccc
end

function SkeletonSprite:texOffset(): number
	return 0
end

function SkeletonSprite:texHeight(): number
	return 15
end

function SkeletonSprite:die()
	MobSprite.die(self)
	if J.Dungeon.level.heroFOV[self.ch.pos] then
		local Speck = J.Speck
		self:emitter():burst(Speck.factory(Speck.BONE), 6)
	end
end

-- ---------- SkeletonSprite.Vault ----------

local Vault = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SkeletonSprite$Vault", SkeletonSprite)
SkeletonSprite.Vault = Vault

function Vault:texOffset(): number
	return 21
end

function Vault:texHeight(): number
	return 16 --1px taller due to beard
end

return SkeletonSprite
