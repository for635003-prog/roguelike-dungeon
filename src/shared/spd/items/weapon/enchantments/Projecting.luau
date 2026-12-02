-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Projecting.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Enchantment = J.Weapon.Enchantment
local Projecting =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Projecting", Enchantment)

local PURPLE: any = nil

function Projecting:proc(_weapon: any, _attacker: any, _defender: any, damage: number): number
	--Does nothing as a proc, instead increases weapon range.
	--See weapon.reachFactor, and MissileWeapon.throwPos;
	return damage
end

function Projecting:glowing(): any
	if PURPLE == nil then
		PURPLE = Class.make(J.ItemSprite.Glowing, 0x8844CC)
	end
	return PURPLE
end

return Projecting
