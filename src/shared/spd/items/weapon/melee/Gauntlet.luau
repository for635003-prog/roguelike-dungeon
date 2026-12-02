-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Gauntlet.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Gauntlet = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Gauntlet", MeleeWeapon)

function Gauntlet:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.GAUNTLETS or 0
	self._hitSound = J.Assets.Sounds.HIT_CRUSH
	self.hitSoundPitch = f32(1.2)

	self.tier = 5
	self.DLY = f32(0.5) --2x speed
end

function Gauntlet:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(f32(f32(2.5) * (self.tier + 1))) --15 base, down from 30
		+ lvl * Jm.round(f32(f32(0.5) * (self.tier + 1))) --+3 per level, down from +6
end

function Gauntlet:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Gauntlet:duelistAbility(hero: any, target: number?)
	--+(5+lvl) damage, roughly +50% base damage, +50% scaling
	local dmgBoost = self.augment:damageFactor(5 + self:buffedLvl())
	J.Sai.comboStrikeAbility(hero, target, 0, dmgBoost, self)
end

function Gauntlet:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 5 + self:buffedLvl() else 5
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", self.augment:damageFactor(dmgBoost))
	else
		return J.Messages.get(self, "typical_ability_desc", self.augment:damageFactor(dmgBoost))
	end
end

function Gauntlet:upgradeAbilityStat(level: number): string?
	return "+" .. string.format("%d", self.augment:damageFactor(5 + level))
end

return Gauntlet
