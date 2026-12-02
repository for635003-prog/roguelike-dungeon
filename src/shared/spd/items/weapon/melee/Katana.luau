-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Katana.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Katana = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Katana", MeleeWeapon)

function Katana:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.KATANA or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = f32(1.1)

	self.tier = 4
end

function Katana:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --20 base, down from 25
		+ lvl * (self.tier + 1) --scaling unchanged
end

function Katana:defenseFactor(_owner: any): number
	return 3 --3 extra defence
end

function Katana:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Katana:duelistAbility(hero: any, target: number?)
	--+(8+2*lvl) damage, roughly +67% damage
	local dmgBoost = self.augment:damageFactor(8 + Jm.round(f32(2 * self:buffedLvl())))
	J.Rapier.lungeAbility(hero, target, 1, dmgBoost, self)
end

function Katana:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 8 + Jm.round(f32(2 * self:buffedLvl())) else 8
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

function Katana:upgradeAbilityStat(level: number): string?
	local dmgBoost = 8 + Jm.round(f32(2 * level))
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

return Katana
