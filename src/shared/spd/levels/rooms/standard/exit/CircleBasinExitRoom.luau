-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/CircleBasinExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use (size categories, that it is the exit), paint() and the character rule.
-- Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local CircleBasinRoom = J.CircleBasinRoom
local CircleBasinExitRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.CircleBasinExitRoom",
	CircleBasinRoom
)

function CircleBasinExitRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function CircleBasinExitRoom:isExit(): boolean
	return true
end

function CircleBasinExitRoom:paint(level: any)
	CircleBasinRoom.paint(self, level)

	local exit = level:pointToCell(self:center())
	J.Painter.set(level, exit, J.Terrain.EXIT)
	local LevelTransition = J.LevelTransition
	level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
end

function CircleBasinExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return CircleBasinRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return CircleBasinExitRoom
