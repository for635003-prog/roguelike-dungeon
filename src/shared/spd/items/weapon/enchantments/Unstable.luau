-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Unstable.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite). The static
-- randomEnchants names sibling classes, so it is filled on first use, as Enchantment's tables are
-- (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local Enchantment = J.Weapon.Enchantment
local Unstable = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Unstable", Enchantment)

local GREY: any = nil

local randomEnchants: any = nil
local function enchants(): any
	if randomEnchants == nil then
		randomEnchants = JArray.of(
			J.Blazing,
			J.Blocking,
			J.Blooming,
			J.Chilling,
			J.Corrupting,
			J.Crystal,
			J.Elastic,
			J.Eldritch,
			J.Grim,
			J.Kinetic,
			J.Lucky,
			--projecting not included, no on-hit effect
			J.Shocking,
			--no unstable either, can't proc itself
			J.Vampiric,
			J.Venomous,
			J.Vorpal
		)
	end
	return randomEnchants
end

function Unstable:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local Kinetic = J.Kinetic
	local conservedDamage = 0
	if attacker:buff(Kinetic.ConservedDamage) ~= nil then
		conservedDamage = attacker:buff(Kinetic.ConservedDamage):damageBonus()
		attacker:buff(Kinetic.ConservedDamage):detach()
	end

	damage = J.Item
		.newInstance(J.Random.oneOf(table.unpack(enchants(), 0, enchants().length - 1)))
		:proc(weapon, attacker, defender, damage)

	return damage + conservedDamage
end

function Unstable:glowing(): any
	if GREY == nil then
		GREY = Class.make(J.ItemSprite.Glowing, 0x999999)
	end
	return GREY
end

return Unstable
