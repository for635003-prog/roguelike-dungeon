-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/curses/Overgrowth.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Overgrowth = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.curses.Overgrowth", Glyph)

local BLACK: any = nil

function Overgrowth:proc(_armor: any, _attacker: any, defender: any, damage: number): number
	local procChance = f32(f32(1 / f32(20)) * self:procChanceMultiplier(defender))
	if J.Random.Float() < procChance then
		local Generator = J.Generator
		local p = Generator.randomUsingDefaults(Generator.Category.SEED):couch(defender.pos, nil)

		--momentarily revoke warden benefits, otherwise this curse would be incredibly powerful
		local HeroSubClass = J.HeroSubClass
		if Class.isA(defender, J.Hero) and defender.subClass == HeroSubClass.WARDEN then
			defender.subClass = HeroSubClass.NONE
			p:activate(defender)
			defender.subClass = HeroSubClass.WARDEN
		else
			p:activate(defender)
		end

		J.CellEmitter.get(defender.pos):burst(J.LeafParticle.LEVEL_SPECIFIC, 10)
	end

	return damage
end

function Overgrowth:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

function Overgrowth:curse(): boolean
	return true
end

return Overgrowth
