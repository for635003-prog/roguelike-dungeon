-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Thorns.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Thorns = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Thorns", Glyph)

local RED: any = nil

function Thorns:proc(armor: any, attacker: any, defender: any, damage: number): number
	local level = math.max(0, armor:buffedLvl())

	-- lvl 0 - 16.7%
	-- lvl 1 - 23.1%
	-- lvl 2 - 28.5%
	local procChance = f32(f32(f32(level + 2) / f32(level + 12)) * self:procChanceMultiplier(defender))
	if attacker.alignment ~= defender.alignment and J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		J.Buff.affect(attacker, J.Bleeding):set(Jm.round(f32((4 + level) * powerMulti)))
	end

	return damage
end

function Thorns:glowing(): any
	if RED == nil then
		RED = Class.make(J.ItemSprite.Glowing, 0x660022)
	end
	return RED
end

return Thorns
