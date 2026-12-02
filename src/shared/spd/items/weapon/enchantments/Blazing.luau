-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Blazing.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Blazing = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blazing", Enchantment)

local ORANGE: any = nil

function Blazing:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local Random = J.Random
	local level = math.max(0, weapon:buffedLvl())

	-- lvl 0 - 33%
	-- lvl 1 - 50%
	-- lvl 2 - 60%
	local procChance = f32(f32((level + 1) / (level + 3)) * self:procChanceMultiplier(attacker))
	if Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		local Burning = J.Burning
		if defender:buff(Burning) == nil then
			J.Buff.affect(defender, Burning):reignite(defender, 8)
			powerMulti = f32(powerMulti - 1)
		end

		if powerMulti > 0 then
			local burnDamage = Random.NormalIntRange(1, 3 + Jm.idiv(J.Dungeon.scalingDepth(), 4))
			burnDamage = Jm.round(f32(f32(burnDamage * f32(0.67)) * powerMulti))
			if burnDamage > 0 then
				defender:damage(burnDamage, self)
			end
		end

		defender.sprite:emitter():burst(J.FlameParticle.FACTORY, level + 1)
	end

	return damage
end

function Blazing:glowing(): any
	if ORANGE == nil then
		ORANGE = Class.make(J.ItemSprite.Glowing, 0xFF4400)
	end
	return ORANGE
end

return Blazing
