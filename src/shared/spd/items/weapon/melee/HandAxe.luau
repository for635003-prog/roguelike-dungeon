-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/HandAxe.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local HandAxe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.HandAxe", MeleeWeapon)

function HandAxe:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.HAND_AXE or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = 1

	self.tier = 2
	self.ACC = f32(1.32) --32% boost to accuracy
end

function HandAxe:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --12 base, down from 15
		+ lvl * (self.tier + 1) --scaling unchanged
end

function HandAxe:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function HandAxe:duelistAbility(hero: any, target: number?)
	--+(4+1.5*lvl) damage, roughly +55% base dmg, +75% scaling
	local dmgBoost = self.augment:damageFactor(4 + Jm.round(f32(1.5 * self:buffedLvl())))
	J.Mace.heavyBlowAbility(hero, target, 1, dmgBoost, self)
end

function HandAxe:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 4 + Jm.round(f32(1.5 * self:buffedLvl())) else 4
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

function HandAxe:upgradeAbilityStat(level: number): string?
	local dmgBoost = 4 + Jm.round(f32(1.5 * level))
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

return HandAxe
