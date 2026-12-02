-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/curses/Bulk.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Bulk = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.curses.Bulk", Glyph)

local BLACK: any = nil

function Bulk:proc(_armor: any, _attacker: any, _defender: any, damage: number): number
	--no proc effect, triggers in Char.speed()
	return damage
end

--more of a reduction really
function Bulk.speedBoost(owner: any, level: number): number
	local Terrain = J.Terrain
	-- the map is read only past the level check, as Java's || evaluates it
	if
		level == -1
		or (J.Dungeon.level.map[owner.pos] ~= Terrain.DOOR and J.Dungeon.level.map[owner.pos] ~= Terrain.OPEN_DOOR)
	then
		return 1
	else
		if owner.sprite ~= nil then
			owner.sprite:emitter():startDelayed(J.ShadowParticle.UP, f32(0.02), 5, f32(0.05))
		end
		return f32(f32(1 / f32(3)) * Glyph.genericProcChanceMultiplier(owner))
	end
end

function Bulk:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

function Bulk:curse(): boolean
	return true
end

return Bulk
