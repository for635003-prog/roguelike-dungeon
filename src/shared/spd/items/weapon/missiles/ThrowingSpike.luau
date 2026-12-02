-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/ThrowingSpike.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MissileWeapon = J.MissileWeapon
local ThrowingSpike =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingSpike", MissileWeapon)

function ThrowingSpike:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.THROWING_SPIKE or 0
	self._hitSound = J.Assets.Sounds.HIT_STAB
	self.hitSoundPitch = J.Jm.f32(1.2)

	self.bones = false

	self.baseUses = 12
	self.tier = 1
end

return ThrowingSpike
