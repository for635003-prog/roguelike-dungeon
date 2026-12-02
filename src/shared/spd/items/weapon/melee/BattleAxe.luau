-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/BattleAxe.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local BattleAxe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.BattleAxe", MeleeWeapon)

function BattleAxe:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.BATTLE_AXE or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = f32(0.9)

	self.tier = 4
	self.ACC = f32(1.24) --24% boost to accuracy
end

function BattleAxe:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --20 base, down from 25
		+ lvl * (self.tier + 1) --scaling unchanged
end

function BattleAxe:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function BattleAxe:duelistAbility(hero: any, target: number?)
	--+(5+1.5*lvl) damage, roughly +40% base dmg, +50% scaling
	local dmgBoost = self.augment:damageFactor(5 + Jm.round(f32(1.5 * self:buffedLvl())))
	J.Mace.heavyBlowAbility(hero, target, 1, dmgBoost, self)
end

function BattleAxe:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 5 + Jm.round(f32(1.5 * self:buffedLvl())) else 5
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

function BattleAxe:upgradeAbilityStat(level: number): string?
	local dmgBoost = 5 + Jm.round(f32(1.5 * level))
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

return BattleAxe
