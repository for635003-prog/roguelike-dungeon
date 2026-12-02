-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Obfuscation.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Obfuscation = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Obfuscation", Glyph)

local GREY: any = nil

function Obfuscation:proc(_armor: any, _attacker: any, _defender: any, damage: number): number
	--no proc effect, triggered in Char.stealth()
	return damage
end

function Obfuscation.stealthBoost(owner: any, level: number): number
	if level == -1 then
		return 0
	else
		return f32(f32(1 + f32(level / f32(3))) * Glyph.genericProcChanceMultiplier(owner))
	end
end

function Obfuscation:glowing(): any
	if GREY == nil then
		GREY = Class.make(J.ItemSprite.Glowing, 0x888888)
	end
	return GREY
end

return Obfuscation
