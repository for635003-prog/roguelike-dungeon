-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Scimitar.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Scimitar = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Scimitar", MeleeWeapon)

function Scimitar:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.SCIMITAR or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = f32(1.2)

	self.tier = 3
	self.DLY = f32(0.8) --1.25x speed
end

function Scimitar:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --16 base, down from 20
		+ lvl * (self.tier + 1) --scaling unchanged
end

function Scimitar:duelistAbility(hero: any, _target: number?)
	self:beforeAbilityUsed(hero, nil)
	--1 turn less as using the ability is instant
	J.Buff.prolong(hero, Scimitar.SwordDance, 3 + self:buffedLvl())
	hero.sprite:operate(hero.pos)
	hero:next()
	self:afterAbilityUsed(hero)
end

function Scimitar:abilityInfo(): string
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", 4 + self:buffedLvl())
	else
		return J.Messages.get(self, "typical_ability_desc", 4)
	end
end

function Scimitar:upgradeAbilityStat(level: number): string?
	return string.format("%d", 4 + level)
end

-- ---------- SwordDance ----------

local FlavourBuff = J.FlavourBuff
local SwordDance =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Scimitar$SwordDance", FlavourBuff)
Scimitar.SwordDance = SwordDance

function SwordDance:init()
	FlavourBuff.init(self)
	self.announced = true
	self.type = J.Buff.buffType.POSITIVE
end

function SwordDance:icon(): number
	return J.BuffIndicator.DUEL_DANCE
end

function SwordDance:iconFadePercent(): number
	return math.max(0, f32((4 - self:visualcooldown()) / 4))
end

return Scimitar
