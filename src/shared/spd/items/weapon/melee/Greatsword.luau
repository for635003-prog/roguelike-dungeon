-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Greatsword.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MeleeWeapon = J.MeleeWeapon
local Greatsword = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Greatsword", MeleeWeapon)

function Greatsword:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.GREATSWORD or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = 1

	self.tier = 5
end

function Greatsword:baseChargeUse(hero: any, _target: any): number
	if hero:buff(J.Sword.CleaveTracker) ~= nil then
		return 0
	else
		return 1
	end
end

function Greatsword:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Greatsword:duelistAbility(hero: any, target: number?)
	--+(7+lvl) damage, roughly +40% base dmg, +30% scaling
	local dmgBoost = self.augment:damageFactor(7 + self:buffedLvl())
	J.Sword.cleaveAbility(hero, target, 1, dmgBoost, self)
end

function Greatsword:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 7 + self:buffedLvl() else 7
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

function Greatsword:upgradeAbilityStat(level: number): string?
	local dmgBoost = 7 + level
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

return Greatsword
