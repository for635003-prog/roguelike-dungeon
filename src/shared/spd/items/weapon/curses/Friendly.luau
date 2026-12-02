-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/curses/Friendly.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Enchantment = J.Weapon.Enchantment
local Friendly = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Friendly", Enchantment)

local BLACK: any = nil

function Friendly:proc(_weapon: any, attacker: any, defender: any, damage: number): number
	local Charm = J.Charm
	if attacker:buff(Charm) ~= nil and attacker:buff(Charm).object == defender:id() then
		damage = 0
	end

	local procChance = f32(f32(1 / 10) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local Buff = J.Buff
		local Speck = J.Speck
		Buff.affect(attacker, Charm, Charm.DURATION).object = defender:id()
		attacker.sprite:centerEmitter():start(Speck.factory(Speck.HEART), f32(0.2), 5)

		local c = Buff.affect(defender, Charm, f32(Charm.DURATION / 2))
		c.ignoreNextHit = true
		c.object = attacker:id()
		defender.sprite:centerEmitter():start(Speck.factory(Speck.HEART), f32(0.2), 5)
	end

	return damage
end

function Friendly:curse(): boolean
	return true
end

function Friendly:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

return Friendly
