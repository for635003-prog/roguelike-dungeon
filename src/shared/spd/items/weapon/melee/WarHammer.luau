-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/WarHammer.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local WarHammer = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WarHammer", MeleeWeapon)

function WarHammer:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.WAR_HAMMER or 0
	self._hitSound = J.Assets.Sounds.HIT_CRUSH
	self.hitSoundPitch = 1

	self.tier = 5
	self.ACC = f32(1.20) --20% boost to accuracy
end

function WarHammer:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --24 base, down from 30
		+ lvl * (self.tier + 1) --scaling unchanged
end

function WarHammer:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function WarHammer:duelistAbility(hero: any, target: number?)
	--+(6+1.5*lvl) damage, roughly +40% base dmg, +45% scaling
	local dmgBoost = self.augment:damageFactor(6 + Jm.round(f32(1.5 * self:buffedLvl())))
	J.Mace.heavyBlowAbility(hero, target, 1, dmgBoost, self)
end

function WarHammer:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 6 + Jm.round(f32(1.5 * self:buffedLvl())) else 6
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

function WarHammer:upgradeAbilityStat(level: number): string?
	local dmgBoost = 6 + Jm.round(f32(1.5 * level))
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

return WarHammer
