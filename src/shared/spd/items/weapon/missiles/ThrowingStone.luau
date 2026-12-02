-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/ThrowingStone.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MissileWeapon = J.MissileWeapon
local ThrowingStone =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingStone", MissileWeapon)

function ThrowingStone:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.THROWING_STONE or 0
	self._hitSound = J.Assets.Sounds.HIT
	self.hitSoundPitch = J.Jm.f32(1.1)

	self.bones = false

	self.tier = 1
	self.baseUses = 5
	self.sticky = false
end

function ThrowingStone:value(): number
	return J.Jm.round(J.Jm.f32(MissileWeapon.value(self) / 2)) --half normal value
end

return ThrowingStone
