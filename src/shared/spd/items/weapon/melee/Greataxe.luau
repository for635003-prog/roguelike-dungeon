-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Greataxe.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Greataxe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Greataxe", MeleeWeapon)

function Greataxe:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.GREATAXE or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = 1

	self.tier = 5
end

function Greataxe:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 5 * (self.tier + 4) --45 base, up from 30
		+ lvl * (self.tier + 1) --scaling unchanged
end

function Greataxe:STRReq(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.STRReq(self)
	end
	local req = J.Weapon.STRReq_(self.tier + 1, lvl) --20 base strength req, up from 18
	if self.masteryPotionBonus then
		req -= 2
	end
	return req
end

function Greataxe:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Greataxe:duelistAbility(hero: any, target: number?)
	local GLog = J.GLog
	local Messages = J.Messages
	if f32(hero.HP / hero.HT) >= f32(0.5) then
		GLog.w(Messages.get(self, "ability_cant_use"))
		return
	end

	if target == nil then
		return
	end

	local enemy = J.Actor.findChar(target)
	if enemy == nil or enemy == hero or hero:isCharmedBy(enemy) or not J.Dungeon.level.heroFOV[target] then
		GLog.w(Messages.get(self, "ability_no_target"))
		return
	end

	hero.belongings.abilityWeapon = self
	if not hero:canAttack(enemy) then
		GLog.w(Messages.get(self, "ability_target_range"))
		hero.belongings.abilityWeapon = nil
		return
	end
	hero.belongings.abilityWeapon = nil

	hero.sprite:attack(enemy.pos, function()
		self:beforeAbilityUsed(hero, enemy)
		J.AttackIndicator.target(enemy)

		--+(15+(2*lvl)) damage, roughly +60% base damage, +55% scaling
		local dmgBoost = self.augment:damageFactor(15 + 2 * self:buffedLvl())

		if hero:attack(enemy, 1, dmgBoost, J.Char.INFINITE_ACCURACY) then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
		end

		J.Invisibility.dispel()
		if not enemy:isAlive() then
			hero:next()
			self.onAbilityKill(hero, enemy)
		else
			hero:spendAndNext(hero:attackDelay())
		end
		self:afterAbilityUsed(hero)
	end)
end

function Greataxe:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 15 + 2 * self:buffedLvl() else 15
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

function Greataxe:upgradeAbilityStat(level: number): string?
	local dmgBoost = 15 + 2 * level
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

return Greataxe
