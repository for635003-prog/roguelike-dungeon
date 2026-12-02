-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/curses/Sacrificial.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Enchantment = J.Weapon.Enchantment
local Sacrificial = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Sacrificial", Enchantment)

local BLACK: any = nil

function Sacrificial:proc(_weapon: any, attacker: any, _defender: any, damage: number): number
	local Random = J.Random
	local procChance = f32(f32(1 / 10) * self:procChanceMultiplier(attacker))
	if Random.Float() < procChance then
		local missingPercent = f32(attacker.HP / attacker.HT)
		-- (float)(Math.pow(missingPercent, 2) * attacker.HT) / 8f: the power and product in double
		local bleedAmt = f32(f32(missingPercent ^ 2 * attacker.HT) / 8)
		if Random.Float() < bleedAmt then
			J.Buff.affect(attacker, J.Bleeding):set(math.max(1, bleedAmt), Class.of(self))
		end
	end

	return damage
end

function Sacrificial:curse(): boolean
	return true
end

function Sacrificial:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

return Sacrificial
