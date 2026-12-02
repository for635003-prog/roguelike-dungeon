-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/FishingSpear.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MissileWeapon = J.MissileWeapon
local FishingSpear =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.FishingSpear", MissileWeapon)

function FishingSpear:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.FISHING_SPEAR or 0
	self._hitSound = J.Assets.Sounds.HIT_STAB
	self.hitSoundPitch = J.Jm.f32(1.1)

	self.tier = 2
end

function FishingSpear:proc(attacker: any, defender: any, damage: number): number
	if Class.isA(defender, J.Piranha) then
		damage = math.max(damage, J.Jm.idiv(defender.HP, 2))
	end
	return MissileWeapon.proc(self, attacker, defender, damage)
end

return FishingSpear
