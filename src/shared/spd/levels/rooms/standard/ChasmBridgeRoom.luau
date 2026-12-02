-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/ChasmBridgeRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: StandardBridgeRoom over a chasm. Checked against the compiled original by
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local StandardBridgeRoom = J.StandardBridgeRoom
local ChasmBridgeRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.ChasmBridgeRoom", StandardBridgeRoom)

function ChasmBridgeRoom:maxBridgeWidth(roomDimension: number): number
	return if roomDimension >= 7 then 2 else 1
end

function ChasmBridgeRoom:spaceTile(): number
	return J.Terrain.CHASM
end

return ChasmBridgeRoom
