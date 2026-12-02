-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Elastic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).
-- WandOfBlastWave is another package's and is reached through J.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Elastic = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Elastic", Enchantment)

local PINK: any = nil

function Elastic:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local level = math.max(0, weapon:buffedLvl())

	-- lvl 0 - 20%
	-- lvl 1 - 33%
	-- lvl 2 - 43%
	local procChance = f32(f32((level + 1) / (level + 5)) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		local Ballistica = J.Ballistica
		--trace a ballistica to our target (which will also extend past them
		local trajectory = Class.make(Ballistica, attacker.pos, defender.pos, Ballistica.STOP_TARGET)
		--trim it to just be the part that goes past them
		trajectory = Class.make(
			Ballistica,
			trajectory.collisionPos,
			trajectory.path:get(trajectory.path:size() - 1),
			Ballistica.PROJECTILE
		)
		--knock them back along that ballistica
		J.WandOfBlastWave.throwChar(
			defender,
			trajectory,
			Jm.round(f32(2 * powerMulti)),
			not (Class.isA(weapon, J.MissileWeapon) or Class.isA(weapon, J.SpiritBow)),
			true,
			self
		)
	end

	return damage
end

function Elastic:glowing(): any
	if PINK == nil then
		PINK = Class.make(J.ItemSprite.Glowing, 0xFF00FF)
	end
	return PINK
end

return Elastic
