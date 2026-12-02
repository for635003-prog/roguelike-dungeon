-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Mace.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The sprite's attack callback is a plain function (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Mace = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Mace", MeleeWeapon)

function Mace:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.MACE or 0
	self._hitSound = J.Assets.Sounds.HIT_CRUSH
	self.hitSoundPitch = 1

	self.tier = 3
	self.ACC = f32(1.28) --28% boost to accuracy
end

function Mace:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --16 base, down from 20
		+ lvl * (self.tier + 1) --scaling unchanged
end

function Mace:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Mace:duelistAbility(hero: any, target: number?)
	--+(5+1.5*lvl) damage, roughly +55% base dmg, +60% scaling
	local dmgBoost = self.augment:damageFactor(5 + Jm.round(f32(1.5 * self:buffedLvl())))
	Mace.heavyBlowAbility(hero, target, 1, dmgBoost, self)
end

function Mace:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 5 + Jm.round(f32(1.5 * self:buffedLvl())) else 5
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

function Mace:upgradeAbilityStat(level: number): string?
	local dmgBoost = 5 + Jm.round(f32(1.5 * level))
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

function Mace.heavyBlowAbility(hero: any, target: number?, dmgMulti: number, dmgBoost: number, wep: any)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	local enemy = J.Actor.findChar(target)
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

	--no bonus damage if attack isn't a surprise
	if Class.isA(enemy, J.Mob) and not enemy:surprisedBy(hero) then
		dmgMulti = math.min(1, dmgMulti)
		dmgBoost = 0
	end

	local finalDmgMulti = dmgMulti
	local finalDmgBoost = dmgBoost
	hero.sprite:attack(enemy.pos, function()
		wep:beforeAbilityUsed(hero, enemy)
		J.AttackIndicator.target(enemy)
		if hero:attack(enemy, finalDmgMulti, finalDmgBoost, J.Char.INFINITE_ACCURACY) then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
			if enemy:isAlive() then
				J.Buff.affect(enemy, J.Daze, J.Daze.DURATION)
			else
				wep.onAbilityKill(hero, enemy)
			end
		end
		J.Invisibility.dispel()
		hero:spendAndNext(hero:attackDelay())
		wep:afterAbilityUsed(hero)
	end)
end

return Mace
