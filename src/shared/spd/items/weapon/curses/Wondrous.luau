-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/curses/Wondrous.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).
-- WondrousResin.positiveCurseEffectChance() is 0 while no trinket can be held (its value with no
-- trinket, docs/PORTING.md section 9); the draw is still made. CursedWand is the wands package's
-- and is reached through J.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Enchantment = J.Weapon.Enchantment
local Wondrous = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Wondrous", Enchantment)

local BLACK: any = nil

local function positiveCurseEffectChance(): number
	return J.WondrousResin.positiveCurseEffectChance()
end

function Wondrous:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local Random = J.Random
	local procChance = f32(f32(1 / 8) * self:procChanceMultiplier(attacker))

	if Random.Float() < procChance then
		local positiveOnly = Random.Float() < positiveCurseEffectChance()

		local Ballistica = J.Ballistica
		local aim = Class.make(Ballistica, attacker.pos, defender.pos, Ballistica.STOP_TARGET)
		defender.sprite:emitter():burst(J.RainbowParticle.BURST, 25)
		J.CursedWand.randomValidEffect(weapon, attacker, aim, positiveOnly):effect(weapon, attacker, aim, positiveOnly)
	end

	return damage
end

function Wondrous:curse(): boolean
	return true
end

function Wondrous:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

return Wondrous
