-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/curses/Polarized.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Polarized = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Polarized", Enchantment)

local BLACK: any = nil

function Polarized:proc(_weapon: any, attacker: any, _defender: any, damage: number): number
	local procChance = f32(f32(1 / 2) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		return Jm.round(f32(f32(1.5) * damage))
	else
		return 0
	end
end

function Polarized:curse(): boolean
	return true
end

function Polarized:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

return Polarized
