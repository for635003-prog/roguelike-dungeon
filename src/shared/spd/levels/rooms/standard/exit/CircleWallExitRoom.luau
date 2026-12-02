-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/CircleWallExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the exit over CircleWallRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local CircleWallRoom = J.CircleWallRoom
local CircleWallExitRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.CircleWallExitRoom", CircleWallRoom)

function CircleWallExitRoom:minWidth(): number
	return math.max(11, CircleWallRoom.minWidth(self))
end

function CircleWallExitRoom:minHeight(): number
	return math.max(11, CircleWallRoom.minHeight(self))
end

function CircleWallExitRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function CircleWallExitRoom:isExit(): boolean
	return true
end

function CircleWallExitRoom:paint(level: any)
	CircleWallRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local Random = J.Random
	local p = self:center()
	local cell = level:pointToCell(p)
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if level.map[cell + 2 * i] == Terrain.WALL then
			Painter.set(level, cell + i, Terrain.EMPTY)
		end
	end

	Painter.set(level, p, Terrain.EXIT)
	level.transitions:add(Class.make(LevelTransition, level, level:pointToCell(p), LevelTransition.Type.REGULAR_EXIT))

	local xDir, yDir = 0, 0
	if Random.Int(2) == 0 then
		xDir = if Random.Int(2) == 0 then 1 else -1
	else
		yDir = if Random.Int(2) == 0 then 1 else -1
	end

	p.x += 2 * xDir
	p.y += 2 * yDir
	while level.map[level:pointToCell(p)] == Terrain.WALL do
		Painter.set(level, p, Terrain.EMPTY)
		p.x += xDir
		p.y += yDir
	end
end

function CircleWallExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return CircleWallRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return CircleWallExitRoom
