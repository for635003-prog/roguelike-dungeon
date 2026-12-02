-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Venomous.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Venomous = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Venomous", Enchantment)

local PURPLE: any = nil

function Venomous:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local level = math.max(0, weapon:buffedLvl())

	-- flat 25% proc chance, effect scales with level
	local procChance = f32(f32(1 / 4) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		--delays the poison's damage by 3 turns if the enemy had no poison on them already
		local Poison = J.Poison
		local poison = defender:buff(Poison)
		if poison == nil then
			poison = J.Buff.affect(defender, Poison)
			poison:delay(3)
			poison = defender:buff(Poison)
		end
		if poison ~= nil then
			poison:extend(f32(powerMulti * f32(f32(level / 2) + 3)))
		end
		J.CellEmitter.center(defender.pos):burst(J.PoisonParticle.SPLASH, 5)
	end

	return damage
end

function Venomous:glowing(): any
	if PURPLE == nil then
		PURPLE = Class.make(J.ItemSprite.Glowing, 0x4400AA)
	end
	return PURPLE
end

return Venomous
