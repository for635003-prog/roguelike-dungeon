-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Camouflage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Camouflage = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Camouflage", Glyph)

local GREEN: any = nil

function Camouflage:proc(_armor: any, _attacker: any, _defender: any, damage: number): number
	--no proc effect, triggers in HighGrass.trample
	return damage
end

function Camouflage.activate(ch: any, level: number)
	if level == -1 then
		return
	end
	J.Buff.prolong(ch, J.Invisibility, Jm.round(f32(f32(3 + f32(level / 2)) * Glyph.genericProcChanceMultiplier(ch))))
	if J.Dungeon.level.heroFOV[ch.pos] then
		J.Sample.INSTANCE:play(J.Assets.Sounds.MELD)
	end
end

function Camouflage:glowing(): any
	if GREEN == nil then
		GREEN = Class.make(J.ItemSprite.Glowing, 0x448822)
	end
	return GREEN
end

return Camouflage
