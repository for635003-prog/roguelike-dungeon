-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/WaterBridgeRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- paint() is StandardBridgeRoom's with water for the space. Checked against the compiled original by
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local StandardBridgeRoom = J.StandardBridgeRoom
local WaterBridgeRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.WaterBridgeRoom", StandardBridgeRoom)

function WaterBridgeRoom:maxBridgeWidth(roomDimension: number): number
	return if roomDimension >= 8 then 3 else 2
end

function WaterBridgeRoom:spaceTile(): number
	return J.Terrain.WATER
end

function WaterBridgeRoom:canPlaceWater(_p: any): boolean
	return false
end

return WaterBridgeRoom
