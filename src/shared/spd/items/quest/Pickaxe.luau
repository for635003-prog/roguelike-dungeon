-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/Pickaxe.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- STRReq(lvl) is the one STRReq of docs/PORTING.md section 9: no level is the weapon's own, as
-- MeleeWeapon's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MeleeWeapon = J.MeleeWeapon
local Pickaxe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.Pickaxe", MeleeWeapon)

function Pickaxe:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.PICKAXE or 0

	self.levelKnown = true

	self.unique = true
	self.bones = false

	self.tier = 2
end

function Pickaxe:STRReq(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.STRReq(self)
	end
	return MeleeWeapon.STRReq(self, lvl) + 2 --tier 3 strength requirement with tier 2 damage stats
end

function Pickaxe:actions(hero: any): any
	local actions = MeleeWeapon.actions(self, hero)
	if Class.isA(J.Dungeon.level, J.MiningLevel) then
		actions:remove(J.Item.AC_DROP)
		actions:remove(J.Item.AC_THROW)
	end
	return actions
end

function Pickaxe:keptThroughLostInventory(): boolean
	--pickaxe is always kept when it's needed for the mining level
	return MeleeWeapon.keptThroughLostInventory(self) or Class.isA(J.Dungeon.level, J.MiningLevel)
end

function Pickaxe:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Pickaxe:duelistAbility(hero: any, target: number?)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local GLog, Messages = J.GLog, J.Messages
	local enemy = J.Actor.findChar(target)
	if enemy == nil or enemy == hero or hero:isCharmedBy(enemy) or not Dungeon.level.heroFOV[target] then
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
		local Char = J.Char
		local damageBoost = 0
		if
			Char.hasProp(enemy, Char.Property.INORGANIC)
			or Class.isA(enemy, J.Swarm)
			or Class.isA(enemy, J.Bee)
			or Class.isA(enemy, J.Crab)
			or Class.isA(enemy, J.Spinner)
			or Class.isA(enemy, J.Scorpio)
		then
			--+(8+2*lvl) damage, equivalent to +100% damage
			damageBoost = self.augment:damageFactor(8 + 2 * self:buffedLvl())
		end
		self:beforeAbilityUsed(hero, enemy)
		J.AttackIndicator.target(enemy)
		if hero:attack(enemy, 1, damageBoost, Char.INFINITE_ACCURACY) then
			if enemy:isAlive() then
				J.Buff.affect(enemy, J.Vulnerable, 3)
			else
				self.onAbilityKill(hero, enemy)
			end
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
		end
		J.Invisibility.dispel()
		hero:spendAndNext(hero:attackDelay())
		self:afterAbilityUsed(hero)
	end)
end

function Pickaxe:abilityInfo(): string
	local dmgBoost = 8 + 2 * self:buffedLvl()
	return J.Messages.get(
		self,
		"ability_desc",
		self.augment:damageFactor(self:min() + dmgBoost),
		self.augment:damageFactor(self:max() + dmgBoost)
	)
end

function Pickaxe:upgradeAbilityStat(level: number): string?
	local dmgBoost = 8 + 2 * level
	return string.format(
		"%d-%d",
		self.augment:damageFactor(self:min(level) + dmgBoost),
		self.augment:damageFactor(self:max(level) + dmgBoost)
	)
end

return Pickaxe
