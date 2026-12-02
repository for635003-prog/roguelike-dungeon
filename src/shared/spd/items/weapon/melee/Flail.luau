-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Flail.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static spinBoost is a module local. The anonymous Actor of accuracyFactor is an Actor
-- with act assigned on it (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Flail = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Flail", MeleeWeapon)

function Flail:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.FLAIL or 0
	self._hitSound = J.Assets.Sounds.HIT_CRUSH
	self.hitSoundPitch = f32(0.8)

	self.tier = 4
	self.ACC = f32(0.8) --0.8x accuracy
	--also cannot surprise attack, see Hero.canSurpriseAttack
end

function Flail:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(7 * (self.tier + 1)) --35 base, up from 25
		+ lvl * Jm.round(f32(f32(1.6) * (self.tier + 1))) --+8 per level, up from +5
end

local spinBoost = 0

function Flail:damageRoll(owner: any): number
	local dmg = MeleeWeapon.damageRoll(self, owner) + spinBoost
	if spinBoost > 0 then
		J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
	end
	spinBoost = 0
	return dmg
end

function Flail:accuracyFactor(owner: any, target: any): number
	local spin = owner:buff(Flail.SpinAbilityTracker)
	if spin ~= nil and spinBoost == 0 then
		local Actor = J.Actor
		local a = Class.make(Actor)
		a._actPriority = Actor.VFX_PRIO
		a.act = function(this: any): boolean
			spinBoost = 0
			if Class.isA(owner, J.Hero) and not target:isAlive() then
				self.onAbilityKill(owner, target)
			end
			Actor.remove(this)
			return true
		end
		Actor.add(a)

		--we detach and calculate bonus here in case the attack misses (e.g. vs. monks)
		spin:detach()
		--+(8+2*lvl) damage per spin, roughly +40% base damage, +45% scaling
		-- so +120% base dmg, +135% scaling at 3 spins
		spinBoost = spin.spins * self.augment:damageFactor(8 + 2 * self:buffedLvl())
		return math.huge
	elseif spinBoost ~= 0 then
		return math.huge
	else
		return MeleeWeapon.accuracyFactor(self, owner, target)
	end
end

function Flail:baseChargeUse(_hero: any, _target: any): number
	if J.Dungeon.hero:buff(Flail.SpinAbilityTracker) ~= nil then
		return 0
	else
		return 1
	end
end

function Flail:duelistAbility(hero: any, _target: number?)
	local spin = hero:buff(Flail.SpinAbilityTracker)
	if spin ~= nil and spin.spins >= 3 then
		J.GLog.w(J.Messages.get(self, "spin_warn"))
		return
	end

	self:beforeAbilityUsed(hero, nil)
	local Buff = J.Buff
	if spin == nil then
		spin = Buff.affect(hero, Flail.SpinAbilityTracker, 3)
	end

	spin.spins += 1
	Buff.prolong(hero, Flail.SpinAbilityTracker, 3)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHAINS, 1, 1, f32(f32(0.9) + f32(f32(0.1) * spin.spins)))
	hero.sprite:operate(hero.pos)
	hero:spendAndNext(J.Actor.TICK)
	J.BuffIndicator.refreshHero()

	self:afterAbilityUsed(hero)
end

function Flail:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 8 + 2 * self:buffedLvl() else 8
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", self.augment:damageFactor(dmgBoost))
	else
		return J.Messages.get(self, "typical_ability_desc", self.augment:damageFactor(dmgBoost))
	end
end

function Flail:upgradeAbilityStat(level: number): string?
	return "+" .. string.format("%d", self.augment:damageFactor(8 + 2 * level))
end

-- ---------- SpinAbilityTracker ----------

local FlavourBuff = J.FlavourBuff
local SpinAbilityTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Flail$SpinAbilityTracker", FlavourBuff)
Flail.SpinAbilityTracker = SpinAbilityTracker

function SpinAbilityTracker:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE

	self.spins = 0
end

function SpinAbilityTracker:icon(): number
	return J.BuffIndicator.DUEL_SPIN
end

function SpinAbilityTracker:tintIcon(icon: any)
	if self.spins == 2 then
		icon:hardlight(1, 1, 0)
	elseif self.spins == 3 then
		icon:hardlight(1, 0, 0)
	else
		icon:hardlight(0, 1, 0)
	end
end

function SpinAbilityTracker:iconFadePercent(): number
	return math.max(0, f32((3 - self:visualcooldown()) / 3))
end

function SpinAbilityTracker:desc(): string
	return J.Messages.get(self, "desc", Jm.round(f32(f32(self.spins / 3) * 100)), self:dispTurns())
end

SpinAbilityTracker.SPINS = "spins"

function SpinAbilityTracker:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(SpinAbilityTracker.SPINS, self.spins)
end

function SpinAbilityTracker:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.spins = bundle:getInt(SpinAbilityTracker.SPINS)
end

return Flail
