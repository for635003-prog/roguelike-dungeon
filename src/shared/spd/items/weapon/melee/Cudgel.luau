-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Cudgel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Cudgel = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Cudgel", MeleeWeapon)

function Cudgel:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.CUDGEL or 0
	self._hitSound = J.Assets.Sounds.HIT_CRUSH
	self.hitSoundPitch = f32(1.2)

	self.tier = 1
	self.ACC = f32(1.40) --40% boost to accuracy

	self.bones = false
end

function Cudgel:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --8 base, down from 10
		+ lvl * (self.tier + 1) --scaling unchanged
end

function Cudgel:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Cudgel:duelistAbility(hero: any, target: number?)
	--+(3+1.5*lvl) damage, roughly +67% base dmg, +100% scaling
	local dmgBoost = self.augment:damageFactor(3 + Jm.round(f32(1.5 * self:buffedLvl())))
	J.Mace.heavyBlowAbility(hero, target, 1, dmgBoost, self)
end

function Cudgel:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 3 + Jm.round(f32(1.5 * self:buffedLvl())) else 3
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

function Cudgel:upgradeAbilityStat(level: number): string?
	local dmgBoost = 3 + Jm.round(f32(1.5 * level))
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

return Cudgel
