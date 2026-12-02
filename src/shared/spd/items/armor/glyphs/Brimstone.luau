-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Brimstone.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Glyph = J.Armor.Glyph
local Brimstone = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Brimstone", Glyph)

local ORANGE: any = nil

function Brimstone:proc(_armor: any, _attacker: any, _defender: any, damage: number): number
	--no proc effect, triggers in Char.isImmune
	return damage
end

function Brimstone:glowing(): any
	if ORANGE == nil then
		ORANGE = Class.make(J.ItemSprite.Glowing, 0xFF4400)
	end
	return ORANGE
end

return Brimstone
