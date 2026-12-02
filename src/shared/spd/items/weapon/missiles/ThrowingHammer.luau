-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/ThrowingHammer.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MissileWeapon = J.MissileWeapon
local ThrowingHammer =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingHammer", MissileWeapon)

function ThrowingHammer:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.THROWING_HAMMER or 0
	self._hitSound = J.Assets.Sounds.HIT_CRUSH
	self.hitSoundPitch = J.Jm.f32(0.8)

	self.tier = 5
	self.baseUses = 12
	self.sticky = false
end

function ThrowingHammer:pickupDelay(): number
	return 0 --picked up instantly
end

-- max() and max(lvl)
function ThrowingHammer:max(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.max(self)
	end
	return 4 * self.tier --20 base, down from 25
		+ self.tier * lvl --scaling unchanged
end

return ThrowingHammer
