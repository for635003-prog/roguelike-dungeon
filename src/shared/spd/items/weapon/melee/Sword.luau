-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Sword.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The sprite's attack callback is a plain function (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MeleeWeapon = J.MeleeWeapon
local Sword = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sword", MeleeWeapon)

function Sword:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.SWORD or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = 1

	self.tier = 3
end

function Sword:baseChargeUse(hero: any, _target: any): number
	if hero:buff(Sword.CleaveTracker) ~= nil then
		return 0
	else
		return 1
	end
end

function Sword:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Sword:duelistAbility(hero: any, target: number?)
	--+(5+lvl) damage, roughly +45% base dmg, +40% scaling
	local dmgBoost = self.augment:damageFactor(5 + self:buffedLvl())
	Sword.cleaveAbility(hero, target, 1, dmgBoost, self)
end

function Sword:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 5 + self:buffedLvl() else 5
	local Messages = J.Messages
	if self.levelKnown then
		return Messages.get(
			self,
			"ability_desc",
			self.augment:damageFactor(self:min() + dmgBoost),
			self.augment:damageFactor(self:max() + dmgBoost)
		)
	else
		return Messages.get(self, "typical_ability_desc", self:min(0) + dmgBoost, self:max(0) + dmgBoost)
	end
end

function Sword:upgradeAbilityStat(level: number): string?
	local dmgBoost = 5 + level
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

function Sword.cleaveAbility(hero: any, target: number?, dmgMulti: number, dmgBoost: number, wep: any)
	if target == nil then
		return
	end

	local Actor = J.Actor
	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	local enemy = Actor.findChar(target)
	if enemy == nil or enemy == hero or hero:isCharmedBy(enemy) or not Dungeon.level.heroFOV[target] then
		GLog.w(Messages.get(wep, "ability_no_target"))
		return
	end

	hero.belongings.abilityWeapon = wep
	if not hero:canAttack(enemy) then
		GLog.w(Messages.get(wep, "ability_target_range"))
		hero.belongings.abilityWeapon = nil
		return
	end
	hero.belongings.abilityWeapon = nil

	hero.sprite:attack(enemy.pos, function()
		wep:beforeAbilityUsed(hero, enemy)
		J.AttackIndicator.target(enemy)
		if hero:attack(enemy, dmgMulti, dmgBoost, J.Char.INFINITE_ACCURACY) then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
		end

		J.Invisibility.dispel()

		local Buff = J.Buff
		if not enemy:isAlive() then
			hero:next()
			wep.onAbilityKill(hero, enemy)
			if hero:buff(Sword.CleaveTracker) ~= nil then
				hero:buff(Sword.CleaveTracker):detach()
			else
				Buff.prolong(hero, Sword.CleaveTracker, 4) --1 less as attack was instant
			end
		else
			hero:spendAndNext(hero:attackDelay())
			if hero:buff(Sword.CleaveTracker) ~= nil then
				hero:buff(Sword.CleaveTracker):detach()
			end
		end
		wep:afterAbilityUsed(hero)
	end)
end

-- ---------- CleaveTracker ----------

local FlavourBuff = J.FlavourBuff
local CleaveTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sword$CleaveTracker", FlavourBuff)
Sword.CleaveTracker = CleaveTracker

function CleaveTracker:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function CleaveTracker:icon(): number
	return J.BuffIndicator.DUEL_CLEAVE
end

function CleaveTracker:iconFadePercent(): number
	return math.max(0, J.Jm.f32((5 - self:visualcooldown()) / 5))
end

return Sword
