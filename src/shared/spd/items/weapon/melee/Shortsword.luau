-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Shortsword.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MeleeWeapon = J.MeleeWeapon
local Shortsword = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Shortsword", MeleeWeapon)

function Shortsword:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.SHORTSWORD or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = J.Jm.f32(1.1)

	self.tier = 2
end

function Shortsword:baseChargeUse(hero: any, _target: any): number
	if hero:buff(J.Sword.CleaveTracker) ~= nil then
		return 0
	else
		return 1
	end
end

function Shortsword:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Shortsword:duelistAbility(hero: any, target: number?)
	--+(4+lvl) damage, roughly +50% base dmg, +50% scaling
	local dmgBoost = self.augment:damageFactor(4 + self:buffedLvl())
	J.Sword.cleaveAbility(hero, target, 1, dmgBoost, self)
end

function Shortsword:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 4 + self:buffedLvl() else 4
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

function Shortsword:upgradeAbilityStat(level: number): string?
	local dmgBoost = 4 + level
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

return Shortsword
