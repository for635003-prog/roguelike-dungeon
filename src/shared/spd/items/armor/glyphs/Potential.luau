-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Potential.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Potential = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Potential", Glyph)

local WHITE: any = nil

function Potential:proc(armor: any, _attacker: any, defender: any, damage: number): number
	local level = math.max(0, armor:buffedLvl())

	-- lvl 0 - 16.7%
	-- lvl 1 - 28.6%
	-- lvl 2 - 37.5%
	local procChance = f32(f32(f32(level + 1) / f32(level + 6)) * self:procChanceMultiplier(defender))
	if J.Random.Float() < procChance and Class.isA(defender, J.Hero) then
		local powerMulti = math.max(1, procChance)

		local wands = defender.belongings:charge(powerMulti)
		if wands > 0 then
			defender.sprite:centerEmitter():burst(J.EnergyParticle.FACTORY, 10)
		end
	end

	return damage
end

function Potential:glowing(): any
	if WHITE == nil then
		WHITE = Class.make(J.ItemSprite.Glowing, 0xFFFFFF, f32(0.6))
	end
	return WHITE
end

return Potential
