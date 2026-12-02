-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/ThrowingClub.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MissileWeapon = J.MissileWeapon
local ThrowingClub =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingClub", MissileWeapon)

function ThrowingClub:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.THROWING_CLUB or 0
	self._hitSound = J.Assets.Sounds.HIT_CRUSH
	self.hitSoundPitch = J.Jm.f32(1.1)

	self.tier = 2
	self.baseUses = 12
	self.sticky = false
end

function ThrowingClub:pickupDelay(): number
	return 0 --picked up instantly
end

-- max() and max(lvl)
function ThrowingClub:max(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.max(self)
	end
	return 4 * self.tier --8 base, down from 10
		+ self.tier * lvl --scaling unchanged
end

return ThrowingClub
