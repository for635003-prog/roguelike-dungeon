-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Gloves.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Gloves = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Gloves", MeleeWeapon)

function Gloves:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.GLOVES or 0
	self._hitSound = J.Assets.Sounds.HIT
	self.hitSoundPitch = f32(1.3)

	self.tier = 1
	self.DLY = f32(0.5) --2x speed

	self.bones = false
end

function Gloves:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(f32(f32(2.5) * (self.tier + 1))) --5 base, down from 10
		+ lvl * Jm.round(f32(f32(0.5) * (self.tier + 1))) --+1 per level, down from +2
end

function Gloves:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Gloves:duelistAbility(hero: any, target: number?)
	--+(3+0.75*lvl) damage, roughly +100% base damage, +100% scaling
	local dmgBoost = self.augment:damageFactor(3 + self:buffedLvl())
	J.Sai.comboStrikeAbility(hero, target, 0, dmgBoost, self)
end

function Gloves:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 3 + self:buffedLvl() else 3
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", self.augment:damageFactor(dmgBoost))
	else
		return J.Messages.get(self, "typical_ability_desc", self.augment:damageFactor(dmgBoost))
	end
end

function Gloves:upgradeAbilityStat(level: number): string?
	return "+" .. string.format("%d", self.augment:damageFactor(3 + level))
end

return Gloves
