-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/Bolas.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MissileWeapon = J.MissileWeapon
local Bolas = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Bolas", MissileWeapon)

function Bolas:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.BOLAS or 0
	self._hitSound = J.Assets.Sounds.HIT
	self.hitSoundPitch = 1

	self.tier = 3
	self.baseUses = 5
end

-- min() and min(lvl)
function Bolas:min(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.min(self)
	end
	return 2 * (self.tier - 1) --4 base, down from 6
		+ 0 * lvl --0 scaling, down from 1
end

-- max() and max(lvl)
function Bolas:max(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.max(self)
	end
	return 3 * self.tier --9 base, down from 15
		+ (self.tier - 1) * lvl --2 scaling, down from 3
end

function Bolas:proc(attacker: any, defender: any, damage: number): number
	local Cripple = J.Cripple
	J.Buff.prolong(defender, Cripple, Cripple.DURATION / 2)
	return MissileWeapon.proc(self, attacker, defender, damage)
end

return Bolas
