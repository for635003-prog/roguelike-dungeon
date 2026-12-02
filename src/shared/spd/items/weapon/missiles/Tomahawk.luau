-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/Tomahawk.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- minBleed()/minBleed(lvl) and maxBleed()/maxBleed(lvl) are one method each: no level is the
-- no-argument method's (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local MissileWeapon = J.MissileWeapon
local Tomahawk = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Tomahawk", MissileWeapon)

local function levelDamageBonus(hero: any): number
	return J.RingOfSharpshooting.levelDamageBonus(hero)
end

function Tomahawk:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.TOMAHAWK or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = f32(0.9)

	self.tier = 4
	self.baseUses = 5
end

-- min() and min(lvl)
function Tomahawk:min(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.min(self)
	end
	return Jm.round(f32(f32(1.5) * self.tier)) --6 base, down from 8
		+ lvl --scaling unchanged
end

-- max() and max(lvl)
function Tomahawk:max(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.max(self)
	end
	return Jm.round(f32(4 * self.tier)) --16 base, down from 20
		+ (self.tier - 1) * lvl --3 scaling, down from 4
end

-- minBleed() and minBleed(lvl)
function Tomahawk:minBleed(lvl: number?): number
	if lvl == nil then
		return self:minBleed(self:buffedLvl() + levelDamageBonus(J.Dungeon.hero))
	end
	return f32(3 + f32(lvl / 2))
end

-- maxBleed() and maxBleed(lvl)
function Tomahawk:maxBleed(lvl: number?): number
	if lvl == nil then
		return self:maxBleed(self:buffedLvl() + levelDamageBonus(J.Dungeon.hero))
	end
	return 6 + lvl
end

function Tomahawk:proc(attacker: any, defender: any, damage: number): number
	--33% damage roll as bleed, but ignores armor and str bonus
	--currently 2-5.3, plus 0.33-1 per level
	--increasing to 40% results in: 2.4-6.4, plus 0.4-1.2 per level
	--maybe standardize that to 3-6 plus 0.5-1 per level
	J.Buff
		.affect(defender, J.Bleeding)
		:set(self.augment:damageFactorFloat(J.Random.NormalFloat(self:minBleed(), self:maxBleed())))
	return MissileWeapon.proc(self, attacker, defender, damage)
end

function Tomahawk:statsInfo(): string
	local Messages = J.Messages
	if self:isIdentified() then
		return Messages.get(
			self,
			"stats_desc",
			Jm.round(self.augment:damageFactorFloat(self:minBleed())),
			Jm.round(self.augment:damageFactorFloat(self:maxBleed()))
		)
	else
		return Messages.get(
			self,
			"typical_stats_desc",
			Jm.round(self.augment:damageFactorFloat(self:minBleed(0))),
			Jm.round(self.augment:damageFactorFloat(self:maxBleed(0)))
		)
	end
end

return Tomahawk
