-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/curses/AntiEntropy.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local AntiEntropy = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.curses.AntiEntropy", Glyph)

local BLACK: any = nil

function AntiEntropy:proc(_armor: any, _attacker: any, defender: any, damage: number): number
	local procChance = f32(f32(1 / f32(8)) * self:procChanceMultiplier(defender))
	if J.Random.Float() < procChance then
		for _, i in J.PathFinder.NEIGHBOURS8 do
			J.Freezing.affect(defender.pos + i)
		end

		if not J.Dungeon.level.water[defender.pos] then
			J.Buff.affect(defender, J.Burning):reignite(defender, 4)
		end
		defender.sprite:emitter():burst(J.FlameParticle.FACTORY, 5)
	end

	return damage
end

function AntiEntropy:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

function AntiEntropy:curse(): boolean
	return true
end

return AntiEntropy
