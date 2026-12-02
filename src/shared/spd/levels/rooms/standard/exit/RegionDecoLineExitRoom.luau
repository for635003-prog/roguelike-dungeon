-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/RegionDecoLineExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the statue line drawn in region decoration. Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local StatueLineExitRoom = J.StatueLineExitRoom
local RegionDecoLineExitRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.RegionDecoLineExitRoom",
	StatueLineExitRoom
)

function RegionDecoLineExitRoom:decoTerrain(): number
	return J.Terrain.REGION_DECO
end

return RegionDecoLineExitRoom
