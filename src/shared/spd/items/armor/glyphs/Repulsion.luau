-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Repulsion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Repulsion = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Repulsion", Glyph)

local WHITE: any = nil

function Repulsion:proc(armor: any, attacker: any, defender: any, damage: number): number
	local level = math.max(0, armor:buffedLvl())

	-- lvl 0 - 20%
	-- lvl 1 - 33%
	-- lvl 2 - 43%
	local procChance = f32(f32(f32(level + 1) / f32(level + 5)) * self:procChanceMultiplier(defender))
	if J.Dungeon.level:adjacent(attacker.pos, defender.pos) and J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		local oppositeHero = attacker.pos + (attacker.pos - defender.pos)
		local Ballistica = J.Ballistica
		local trajectory = Class.make(Ballistica, attacker.pos, oppositeHero, Ballistica.MAGIC_BOLT)
		local WandOfBlastWave = J.WandOfBlastWave
		WandOfBlastWave.throwChar(attacker, trajectory, Jm.round(f32(2 * powerMulti)), true, true, self)
	end

	return damage
end

function Repulsion:glowing(): any
	if WHITE == nil then
		WHITE = Class.make(J.ItemSprite.Glowing, 0xFFFFFF)
	end
	return WHITE
end

return Repulsion
