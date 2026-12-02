-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/MirrorSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- updateArmor() and updateArmor(int tier) are one method: no tier reads the MirrorImage's armTier.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local MirrorSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.MirrorSprite", MobSprite)

local Animation = J.MovieClip.Animation

local FRAME_WIDTH = 12
local FRAME_HEIGHT = 15

function MirrorSprite:init()
	MobSprite.init(self)

	local Dungeon = J.Dungeon
	self:texture(
		if Dungeon.hero ~= nil then Dungeon.hero.heroClass:spritesheet() else J.HeroClass.WARRIOR:spritesheet()
	)
	self:updateArmor(0)
	self:idle()
end

function MirrorSprite:link(ch: any)
	MobSprite.link(self, ch)
	self:updateArmor()
end

function MirrorSprite:bloodBurstA(_from: any, _damage: number)
	--do nothing
end

-- updateArmor() and updateArmor(int tier)
function MirrorSprite:updateArmor(tier: number?)
	if tier == nil then
		self:updateArmor(self.ch.armTier)
		return
	end
	local film = Class.make(J.TextureFilm, J.HeroSprite.tiers(), tier, FRAME_WIDTH, FRAME_HEIGHT)

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(film, 0, 0, 0, 1, 0, 0, 1, 1)

	self.run = Class.make(Animation, 20, true)
	self.run:frames(film, 2, 3, 4, 5, 6, 7)

	self._die = Class.make(Animation, 20, false)
	self._die:frames(film, 0)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(film, 13, 14, 15, 0)

	self:idle()
end

return MirrorSprite
