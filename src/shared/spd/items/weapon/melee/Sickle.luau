-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Sickle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The sprite's attack callback is a plain function (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Sickle = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sickle", MeleeWeapon)

function Sickle:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.SICKLE or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = 1

	self.tier = 2
	self.ACC = f32(0.68) --32% penalty to accuracy
end

function Sickle:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(f32(f32(6.67) * (self.tier + 1))) --20 base, up from 15
		+ lvl * (self.tier + 1) --scaling unchanged
end

function Sickle:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Sickle:duelistAbility(hero: any, target: number?)
	--replaces damage with 15+2.5*lvl bleed, roughly 138% avg base dmg, 125% avg scaling
	local bleedAmt = self.augment:damageFactor(Jm.round(f32(15 + f32(2.5 * self:buffedLvl()))))
	Sickle.harvestAbility(hero, target, 0, bleedAmt, self)
end

function Sickle:abilityInfo(): string
	local bleedAmt = if self.levelKnown then Jm.round(f32(15 + f32(2.5 * self:buffedLvl()))) else 15
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", self.augment:damageFactor(bleedAmt))
	else
		return J.Messages.get(self, "typical_ability_desc", bleedAmt)
	end
end

function Sickle:upgradeAbilityStat(level: number): string?
	return string.format("%d", self.augment:damageFactor(Jm.round(f32(15 + f32(2.5 * level)))))
end

function Sickle.harvestAbility(hero: any, target: number?, bleedMulti: number, bleedBoost: number, wep: any)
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

	hero.sprite:attack(enemy.pos, function()
		wep:beforeAbilityUsed(hero, enemy)
		J.AttackIndicator.target(enemy)
		J.Buff.affect(hero, Sickle.HarvestBleedTracker, 0)
		if hero:attack(enemy, bleedMulti, bleedBoost, J.Char.INFINITE_ACCURACY) then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
		end

		J.Invisibility.dispel()
		hero:spendAndNext(hero:attackDelay())
		if not enemy:isAlive() then
			wep.onAbilityKill(hero, enemy)
		end
		wep:afterAbilityUsed(hero)
	end)
end

-- ---------- HarvestBleedTracker ----------

local FlavourBuff = J.FlavourBuff
Sickle.HarvestBleedTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sickle$HarvestBleedTracker", FlavourBuff)

return Sickle
