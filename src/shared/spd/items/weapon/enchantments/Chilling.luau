-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Chilling.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Chilling = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Chilling", Enchantment)

local TEAL: any = nil

function Chilling:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local level = math.max(0, weapon:buffedLvl())

	-- lvl 0 - 25%
	-- lvl 1 - 40%
	-- lvl 2 - 50%
	local procChance = f32(f32((level + 1) / (level + 4)) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		--adds 3 turns of chill per proc, with a cap of 6 turns
		local durationToAdd = f32(3 * powerMulti)
		local Chill = J.Chill
		local existing = defender:buff(Chill)
		if existing ~= nil then
			durationToAdd = math.min(durationToAdd, f32(f32(6 * powerMulti) - existing:cooldown()))
		end

		if durationToAdd > 0 then
			J.Buff.affect(defender, Chill, durationToAdd)
		end
		J.Splash.at(defender.sprite:center(), Jm.i32(0xFFB2D6FF), 5)
	end

	return damage
end

function Chilling:glowing(): any
	if TEAL == nil then
		TEAL = Class.make(J.ItemSprite.Glowing, 0x00FFFF)
	end
	return TEAL
end

return Chilling
