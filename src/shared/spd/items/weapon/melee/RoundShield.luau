-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/RoundShield.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- DRMax() and DRMax(lvl) are one method: no level is buffedLvl() (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local RoundShield = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.RoundShield", MeleeWeapon)

function RoundShield:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.ROUND_SHIELD or 0
	self._hitSound = J.Assets.Sounds.HIT
	self.hitSoundPitch = 1

	self.tier = 3
end

function RoundShield:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(f32(3 * (self.tier + 1))) --12 base, down from 20
		+ lvl * (self.tier - 1) --+2 per level, down from +4
end

function RoundShield:defenseFactor(_owner: any): number
	return self:DRMax()
end

-- DRMax(), and DRMax(lvl): 4 extra defence, plus 1 per level
function RoundShield:DRMax(lvl: number?): number
	if lvl == nil then
		return self:DRMax(self:buffedLvl())
	end
	return 4 + lvl
end

function RoundShield:statsInfo(): string
	if self:isIdentified() then
		return J.Messages.get(self, "stats_desc", 4 + self:buffedLvl())
	else
		return J.Messages.get(self, "typical_stats_desc", 4)
	end
end

function RoundShield:duelistAbility(hero: any, _target: number?)
	RoundShield.guardAbility(hero, 5 + self:buffedLvl(), self)
end

function RoundShield:abilityInfo(): string
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", 5 + self:buffedLvl())
	else
		return J.Messages.get(self, "typical_ability_desc", 5)
	end
end

function RoundShield:upgradeAbilityStat(level: number): string?
	return string.format("%d", 5 + level)
end

function RoundShield.guardAbility(hero: any, duration: number, wep: any)
	wep:beforeAbilityUsed(hero, nil)
	J.Buff.prolong(hero, RoundShield.GuardTracker, duration).hasBlocked = false
	hero.sprite:operate(hero.pos)
	hero:spendAndNext(J.Actor.TICK)
	wep:afterAbilityUsed(hero)
end

-- ---------- GuardTracker ----------

local FlavourBuff = J.FlavourBuff
local GuardTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.RoundShield$GuardTracker", FlavourBuff)
RoundShield.GuardTracker = GuardTracker

function GuardTracker:init()
	FlavourBuff.init(self)
	self.announced = true
	self.type = J.Buff.buffType.POSITIVE

	self.hasBlocked = false
end

function GuardTracker:icon(): number
	return J.BuffIndicator.DUEL_GUARD
end

function GuardTracker:tintIcon(icon: any)
	if self.hasBlocked then
		icon:tint(0x651f66, f32(0.5))
	else
		icon:resetColor()
	end
end

function GuardTracker:iconFadePercent(): number
	return math.max(0, f32((5 - self:visualcooldown()) / 5))
end

local BLOCKED = "blocked"

function GuardTracker:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(BLOCKED, self.hasBlocked)
end

function GuardTracker:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.hasBlocked = bundle:getBoolean(BLOCKED)
end

return RoundShield
