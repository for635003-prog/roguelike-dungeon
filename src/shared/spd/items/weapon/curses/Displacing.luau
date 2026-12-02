-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/curses/Displacing.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Enchantment = J.Weapon.Enchantment
local Displacing = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Displacing", Enchantment)

local BLACK: any = nil

function Displacing:proc(_weapon: any, attacker: any, defender: any, damage: number): number
	local procChance = f32(f32(1 / 12) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance and not defender:properties():contains(J.Char.Property.IMMOVABLE) then
		local oldpos = defender.pos
		if J.ScrollOfTeleportation.teleportChar(defender) then
			if J.Dungeon.level.heroFOV[oldpos] then
				local Speck = J.Speck
				J.CellEmitter.get(oldpos):start(Speck.factory(Speck.LIGHT), f32(0.2), 3)
			end

			if Class.isA(defender, J.Mob) and defender.state == defender.HUNTING then
				defender.state = defender.WANDERING
			end
		end
	end

	return damage
end

function Displacing:curse(): boolean
	return true
end

function Displacing:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

return Displacing
