-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/curses/Corrosion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The buff Corrosion shares this class's simple name: this one is reached as
-- J.get("spd/items/armor/curses/Corrosion").

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Corrosion = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.curses.Corrosion", Glyph)

local BLACK: any = nil

function Corrosion:proc(_armor: any, _attacker: any, defender: any, damage: number): number
	local procChance = f32(f32(1 / f32(10)) * self:procChanceMultiplier(defender))
	if J.Random.Float() < procChance then
		local pos = defender.pos
		local Actor = J.Actor
		local Ooze = J.Ooze
		for _, i in J.PathFinder.NEIGHBOURS9 do
			J.Splash.at(pos + i, 0x000000, 5)
			if Actor.findChar(pos + i) ~= nil then
				J.Buff.affect(Actor.findChar(pos + i), Ooze):set(f32(Ooze.DURATION / 2))
			end
		end
	end

	return damage
end

function Corrosion:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

function Corrosion:curse(): boolean
	return true
end

return Corrosion
