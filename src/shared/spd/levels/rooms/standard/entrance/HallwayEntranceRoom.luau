-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/HallwayEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over HallwayRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local HallwayRoom = J.HallwayRoom
local HallwayEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.HallwayEntranceRoom",
	HallwayRoom
)

function HallwayEntranceRoom:isEntrance(): boolean
	return true
end

function HallwayEntranceRoom:paint(level: any)
	HallwayRoom.paint(self, level)
	local Terrain, LevelTransition = J.Terrain, J.LevelTransition

	local entrance = -1
	for _, p in self:getPoints() do
		if level.map[level:pointToCell(p)] == Terrain.ENTRANCE_SP then
			entrance = level:pointToCell(p)
			break
		end
	end

	level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
end

return HallwayEntranceRoom
