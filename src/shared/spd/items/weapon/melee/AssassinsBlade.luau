-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/AssassinsBlade.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local AssassinsBlade =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.AssassinsBlade", MeleeWeapon)

function AssassinsBlade:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.ASSASSINS_BLADE or 0
	self._hitSound = J.Assets.Sounds.HIT_STAB
	self.hitSoundPitch = f32(0.9)

	self.tier = 4
end

function AssassinsBlade:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --20 base, down from 25
		+ lvl * (self.tier + 1) --scaling unchanged
end

function AssassinsBlade:damageRoll(owner: any): number
	if Class.isA(owner, J.Hero) then
		local hero = owner
		local enemy = hero:attackTarget()
		if Class.isA(enemy, J.Mob) and enemy:surprisedBy(hero) then
			--deals 50% toward max to max on surprise, instead of min to max.
			local diff = self:max() - self:min()
			local Hero = J.Hero
			local damage = self.augment:damageFactor(
				Hero.heroDamageIntRange(self:min() + Jm.round(f32(diff * f32(0.50))), self:max())
			)
			local exStr = hero:STR() - self:STRReq()
			if exStr > 0 then
				damage += Hero.heroDamageIntRange(0, exStr)
			end
			return damage
		end
	end
	return MeleeWeapon.damageRoll(self, owner)
end

function AssassinsBlade:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function AssassinsBlade:useTargeting(): boolean
	return false
end

function AssassinsBlade:duelistAbility(hero: any, target: number?)
	J.Dagger.sneakAbility(hero, target, 3, 2 + self:buffedLvl(), self)
end

function AssassinsBlade:abilityInfo(): string
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", 2 + self:buffedLvl())
	else
		return J.Messages.get(self, "typical_ability_desc", 2)
	end
end

function AssassinsBlade:upgradeAbilityStat(level: number): string?
	return string.format("%d", 2 + level)
end

return AssassinsBlade
