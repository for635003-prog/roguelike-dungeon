-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/HallwayExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the exit over HallwayRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local HallwayRoom = J.HallwayRoom
local HallwayExitRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.HallwayExitRoom", HallwayRoom)

function HallwayExitRoom:isExit(): boolean
	return true
end

function HallwayExitRoom:paint(level: any)
	HallwayRoom.paint(self, level)
	local Terrain, LevelTransition = J.Terrain, J.LevelTransition

	local exit = -1
	for _, p in self:getPoints() do
		if level.map[level:pointToCell(p)] == Terrain.EXIT then
			exit = level:pointToCell(p)
			break
		end
	end

	level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
end

function HallwayExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return HallwayRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return HallwayExitRoom
