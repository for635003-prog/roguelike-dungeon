-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/WarScythe.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local WarScythe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WarScythe", MeleeWeapon)

function WarScythe:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.WAR_SCYTHE or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = f32(0.9)

	self.tier = 5
	self.ACC = f32(0.8) --20% penalty to accuracy
end

function WarScythe:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(f32(f32(6.67) * (self.tier + 1))) --40 base, up from 30
		+ lvl * (self.tier + 1) --scaling unchanged
end

function WarScythe:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function WarScythe:duelistAbility(hero: any, target: number?)
	--replaces damage with 30+4.5*lvl bleed, roughly 133% avg base dmg, 129% avg scaling
	local bleedAmt = self.augment:damageFactor(Jm.round(f32(30 + f32(4.5 * self:buffedLvl()))))
	J.Sickle.harvestAbility(hero, target, 0, bleedAmt, self)
end

function WarScythe:abilityInfo(): string
	local bleedAmt = if self.levelKnown then Jm.round(f32(30 + f32(4.5 * self:buffedLvl()))) else 30
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", self.augment:damageFactor(bleedAmt))
	else
		return J.Messages.get(self, "typical_ability_desc", bleedAmt)
	end
end

function WarScythe:upgradeAbilityStat(level: number): string?
	return string.format("%d", self.augment:damageFactor(Jm.round(f32(30 + f32(4.5 * level)))))
end

return WarScythe
