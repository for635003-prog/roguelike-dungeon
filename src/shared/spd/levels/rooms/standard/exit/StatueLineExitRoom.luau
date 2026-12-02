-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/StatueLineExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the exit over StatueLineRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local StatueLineRoom = J.StatueLineRoom
local StatueLineExitRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.StatueLineExitRoom", StatueLineRoom)

function StatueLineExitRoom:minWidth(): number
	return math.max(7, StatueLineRoom.minWidth(self))
end

function StatueLineExitRoom:minHeight(): number
	return math.max(7, StatueLineRoom.minHeight(self))
end

function StatueLineExitRoom:isExit(): boolean
	return true
end

function StatueLineExitRoom:paint(level: any)
	StatueLineRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local exit
	repeat
		exit = level:pointToCell(self:random(3))
	until not (level:findMob(exit) ~= nil)

	Painter.set(level, exit, Terrain.EXIT)
	level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
end

function StatueLineExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return StatueLineRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return StatueLineExitRoom
