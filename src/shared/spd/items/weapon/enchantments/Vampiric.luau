-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Vampiric.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Vampiric = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Vampiric", Enchantment)

local RED: any = nil

function Vampiric:proc(_weapon: any, attacker: any, defender: any, damage: number): number
	--chance to heal scales from 5%-30% based on missing HP
	local missingPercent = f32((attacker.HT - attacker.HP) / attacker.HT)
	local healChance = f32(f32(0.05) + f32(f32(0.25) * missingPercent))

	healChance = f32(healChance * self:procChanceMultiplier(attacker))

	local Alignment = J.Char.Alignment
	if
		J.Random.Float() < healChance
		and attacker.alignment ~= defender.alignment
		and (defender.alignment ~= Alignment.NEUTRAL or Class.isA(defender, J.Mimic))
	then
		local powerMulti = math.max(1, healChance)

		--heals for 50% of damage dealt
		local healAmt = Jm.round(f32(f32(damage * f32(0.5)) * powerMulti))
		healAmt = math.min(healAmt, attacker.HT - attacker.HP)

		if healAmt > 0 and attacker:isAlive() then
			attacker.HP += healAmt
			attacker.sprite:showStatusWithIcon(
				J.CharSprite.POSITIVE,
				string.format("%d", healAmt),
				J.FloatingText.HEALING
			)
		end
	end

	return damage
end

function Vampiric:glowing(): any
	if RED == nil then
		RED = Class.make(J.ItemSprite.Glowing, 0x660022)
	end
	return RED
end

return Vampiric
