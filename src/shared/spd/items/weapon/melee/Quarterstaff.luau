-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Quarterstaff.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Quarterstaff = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Quarterstaff", MeleeWeapon)

function Quarterstaff:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.QUARTERSTAFF or 0
	self._hitSound = J.Assets.Sounds.HIT_CRUSH
	self.hitSoundPitch = 1

	self.tier = 2
end

function Quarterstaff:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --12 base, down from 15
		+ lvl * (self.tier + 1) --scaling unchanged
end

function Quarterstaff:defenseFactor(_owner: any): number
	return 2 --2 extra defence
end

function Quarterstaff:duelistAbility(hero: any, _target: number?)
	self:beforeAbilityUsed(hero, nil)
	--1 turn less as using the ability is instant
	J.Buff.prolong(hero, Quarterstaff.DefensiveStance, 3 + self:buffedLvl())
	hero.sprite:operate(hero.pos)
	hero:next()
	self:afterAbilityUsed(hero)
end

function Quarterstaff:abilityInfo(): string
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", 4 + self:buffedLvl())
	else
		return J.Messages.get(self, "typical_ability_desc", 4)
	end
end

function Quarterstaff:upgradeAbilityStat(level: number): string?
	return string.format("%d", 4 + level)
end

-- ---------- DefensiveStance ----------

local FlavourBuff = J.FlavourBuff
local DefensiveStance =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Quarterstaff$DefensiveStance", FlavourBuff)
Quarterstaff.DefensiveStance = DefensiveStance

function DefensiveStance:init()
	FlavourBuff.init(self)
	self.announced = true
	self.type = J.Buff.buffType.POSITIVE
end

function DefensiveStance:icon(): number
	return J.BuffIndicator.DUEL_EVASIVE
end

function DefensiveStance:iconFadePercent(): number
	return math.max(0, f32((4 - self:visualcooldown()) / 4))
end

return Quarterstaff
