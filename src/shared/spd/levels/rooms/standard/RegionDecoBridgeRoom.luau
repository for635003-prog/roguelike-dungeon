-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/RegionDecoBridgeRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: StandardBridgeRoom over region decoration. Checked against the compiled original
-- by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardBridgeRoom = J.StandardBridgeRoom
local RegionDecoBridgeRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.RegionDecoBridgeRoom", StandardBridgeRoom)

--can be large because the line breaks the space up
function RegionDecoBridgeRoom:sizeCatProbs(): any
	return JArray.of(2, 1, 0)
end

function RegionDecoBridgeRoom:maxBridgeWidth(_roomDimension: number): number
	return 1
end

function RegionDecoBridgeRoom:spaceTile(): number
	return J.Terrain.REGION_DECO_ALT
end

function RegionDecoBridgeRoom:bridgeTile(): number
	return J.Terrain.EMPTY_SP
end

return RegionDecoBridgeRoom
