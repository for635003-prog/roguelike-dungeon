-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/WornShortsword.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MeleeWeapon = J.MeleeWeapon
local WornShortsword =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword", MeleeWeapon)

function WornShortsword:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.WORN_SHORTSWORD or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = J.Jm.f32(1.1)

	self.tier = 1

	self.bones = false
end

function WornShortsword:baseChargeUse(hero: any, _target: any): number
	local Sword = J.Sword
	local CleaveTracker = Sword.CleaveTracker
	if hero:buff(CleaveTracker) ~= nil then
		return 0
	else
		return 1
	end
end

function WornShortsword:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function WornShortsword:duelistAbility(hero: any, target: number?)
	--+(3+lvl) damage, roughly +55% base dmg, +67% scaling
	local dmgBoost = self.augment:damageFactor(3 + self:buffedLvl())
	J.Sword.cleaveAbility(hero, target, 1, dmgBoost, self)
end

function WornShortsword:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 3 + self:buffedLvl() else 3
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

function WornShortsword:upgradeAbilityStat(level: number): string?
	local dmgBoost = 3 + level
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

return WornShortsword
