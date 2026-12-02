-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/curses/Pressurized.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite). GeyserTrap
-- is the traps package's and is reached through J when the curse procs.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Enchantment = J.Weapon.Enchantment
local Pressurized = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Pressurized", Enchantment)

local BLACK: any = nil

function Pressurized:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local procChance = f32(f32(1 / 8) * self:procChanceMultiplier(attacker))

	if J.Random.Float() < procChance then
		local geyser = Class.make(J.GeyserTrap)

		geyser.pos = defender.pos
		if Class.isA(weapon, J.MeleeWeapon) then
			local Ballistica = J.Ballistica
			local aim = Class.make(Ballistica, attacker.pos, defender.pos, Ballistica.STOP_TARGET)
			if aim.path:size() > aim.dist + 1 then
				geyser.centerKnockBackDirection = aim.path:get(aim.dist + 1)
			end
		end
		geyser.source = self

		geyser:activate()
	end

	return damage
end

function Pressurized:curse(): boolean
	return true
end

function Pressurized:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

return Pressurized
