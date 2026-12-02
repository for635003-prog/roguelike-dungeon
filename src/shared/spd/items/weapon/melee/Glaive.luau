-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Glaive.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Glaive = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Glaive", MeleeWeapon)

function Glaive:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.GLAIVE or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = f32(0.8)

	self.tier = 5
	self.DLY = f32(1.5) --0.67x speed
	self.RCH = 2 --extra reach
end

function Glaive:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(f32(f32(6.67) * (self.tier + 1))) --40 base, up from 30
		+ lvl * Jm.round(f32(f32(1.33) * (self.tier + 1))) --+8 per level, up from +6
end

function Glaive:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Glaive:duelistAbility(hero: any, target: number?)
	--+(12+2.5*lvl) damage, roughly +55% base damage, +55% scaling
	local dmgBoost = self.augment:damageFactor(12 + Jm.round(f32(2.5 * self:buffedLvl())))
	J.Spear.spikeAbility(hero, target, 1, dmgBoost, self)
end

function Glaive:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 12 + Jm.round(f32(2.5 * self:buffedLvl())) else 12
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

function Glaive:upgradeAbilityStat(level: number): string?
	local dmgBoost = 12 + Jm.round(f32(2.5 * level))
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

return Glaive
