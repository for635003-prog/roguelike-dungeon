-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/CircleWallEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over CircleWallRoom's paint(); it lives in the exit package, as in
-- the original. Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local CircleWallRoom = J.CircleWallRoom
local CircleWallEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.CircleWallEntranceRoom",
	CircleWallRoom
)

function CircleWallEntranceRoom:minWidth(): number
	return math.max(11, CircleWallRoom.minWidth(self))
end

function CircleWallEntranceRoom:minHeight(): number
	return math.max(11, CircleWallRoom.minHeight(self))
end

function CircleWallEntranceRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function CircleWallEntranceRoom:isEntrance(): boolean
	return true
end

function CircleWallEntranceRoom:paint(level: any)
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

	Painter.set(level, p, Terrain.ENTRANCE)
	level.transitions:add(
		Class.make(LevelTransition, level, level:pointToCell(p), LevelTransition.Type.REGULAR_ENTRANCE)
	)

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

return CircleWallEntranceRoom
