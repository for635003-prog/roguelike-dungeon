-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Dirk.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Dirk = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dirk", MeleeWeapon)

function Dirk:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.DIRK or 0
	self._hitSound = J.Assets.Sounds.HIT_STAB
	self.hitSoundPitch = 1

	self.tier = 2
end

function Dirk:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --12 base, down from 15
		+ lvl * (self.tier + 1) --scaling unchanged
end

function Dirk:damageRoll(owner: any): number
	if Class.isA(owner, J.Hero) then
		local hero = owner
		local enemy = hero:attackTarget()
		if Class.isA(enemy, J.Mob) and enemy:surprisedBy(hero) then
			--deals 67% toward max to max on surprise, instead of min to max.
			local diff = self:max() - self:min()
			local Hero = J.Hero
			local damage = self.augment:damageFactor(
				Hero.heroDamageIntRange(self:min() + Jm.round(f32(diff * f32(0.67))), self:max())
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

function Dirk:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Dirk:useTargeting(): boolean
	return false
end

function Dirk:duelistAbility(hero: any, target: number?)
	J.Dagger.sneakAbility(hero, target, 4, 2 + self:buffedLvl(), self)
end

function Dirk:abilityInfo(): string
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", 2 + self:buffedLvl())
	else
		return J.Messages.get(self, "typical_ability_desc", 2)
	end
end

function Dirk:upgradeAbilityStat(level: number): string?
	return string.format("%d", 2 + level)
end

return Dirk
