-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/ThrowingSpear.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MissileWeapon = J.MissileWeapon
local ThrowingSpear =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingSpear", MissileWeapon)

function ThrowingSpear:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.THROWING_SPEAR or 0
	self._hitSound = J.Assets.Sounds.HIT_STAB
	self.hitSoundPitch = 1

	self.tier = 3
end

return ThrowingSpear
