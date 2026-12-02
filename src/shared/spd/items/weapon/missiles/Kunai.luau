-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/Kunai.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local MissileWeapon = J.MissileWeapon
local Kunai = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Kunai", MissileWeapon)

function Kunai:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.KUNAI or 0
	self._hitSound = J.Assets.Sounds.HIT_STAB
	self.hitSoundPitch = f32(1.1)

	self.tier = 3
	self.baseUses = 8
end

-- max() and max(lvl)
function Kunai:max(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.max(self)
	end
	return 4 * self.tier --12 base, down from 15
		+ self.tier * lvl --scaling unchanged
end

function Kunai:damageRoll(owner: any): number
	local Hero = J.Hero
	if Class.isA(owner, Hero) then
		local hero = owner
		local enemy = hero:attackTarget()
		if Class.isA(enemy, J.Mob) and enemy:surprisedBy(hero) then
			--deals 60% toward max to max on surprise, instead of min to max.
			local diff = self:max() - self:min()
			local damage = self.augment:damageFactor(
				Hero.heroDamageIntRange(self:min() + Jm.round(f32(diff * f32(0.6))), self:max())
			)
			local exStr = hero:STR() - self:STRReq()
			if exStr > 0 then
				damage += Hero.heroDamageIntRange(0, exStr)
			end
			local Momentum = J.Momentum
			if owner:buff(Momentum) ~= nil and owner:buff(Momentum):freerunning() then
				damage =
					Jm.round(f32(damage * f32(1 + f32(f32(0.15) * owner:pointsInTalent(J.Talent.PROJECTILE_MOMENTUM)))))
			end
			return damage
		end
	end
	return MissileWeapon.damageRoll(self, owner)
end

return Kunai
