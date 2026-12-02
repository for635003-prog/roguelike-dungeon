-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/StatueLineRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes and paint(). The original's boxed side constants N, E, S, W are the
-- numbers 0 to 3. Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local StatueLineRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StatueLineRoom", StandardRoom)

function StatueLineRoom:minWidth(): number
	return math.max(5, StandardRoom.minWidth(self))
end

function StatueLineRoom:minHeight(): number
	return math.max(5, StandardRoom.minHeight(self))
end

local N = 0
local E = 1
local S = 2
local W = 3

function StatueLineRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local sidePreferences = JArray.of(1, 1, 1, 1)

	--try to place the deco objects along a wall without doors
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
		if door.y == self.top then
			sidePreferences[N] -= 2
		end
		if door.y == self.top + 1 then
			sidePreferences[N] -= 1
		end
		if door.y == self.bottom then
			sidePreferences[S] -= 2
		end
		if door.y == self.bottom - 1 then
			sidePreferences[S] -= 1
		end
		if door.x == self.left then
			sidePreferences[W] -= 2
		end
		if door.x == self.left + 1 then
			sidePreferences[W] -= 1
		end
		if door.x == self.right then
			sidePreferences[E] -= 2
		end
		if door.x == self.right - 1 then
			sidePreferences[E] -= 1
		end
	end

	--if there are no walls with no doors, prefer fewer doors (corner doors count for half)
	local chosenSide = Random.chances(sidePreferences)
	while chosenSide == -1 do
		sidePreferences[N] += 1
		sidePreferences[E] += 1
		sidePreferences[S] += 1
		sidePreferences[W] += 1
		chosenSide = Random.chances(sidePreferences)
	end

	self:fillAlongSide(chosenSide, level)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
		Painter.drawInside(level, self, door, 1, Terrain.EMPTY)
	end
end

function StatueLineRoom:decoTerrain(): number
	return J.Terrain.STATUE
end

function StatueLineRoom:fillAlongSide(side: number, level: any)
	local Painter, Point = J.Painter, J.Point
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	if side == 0 then --N
		Painter.drawLine(
			level,
			Class.make(Point, left + 1, top + 1),
			Class.make(Point, right - 1, top + 1),
			self:decoTerrain()
		)
	elseif side == 1 then --E
		Painter.drawLine(
			level,
			Class.make(Point, right - 1, top + 1),
			Class.make(Point, right - 1, bottom - 1),
			self:decoTerrain()
		)
	elseif side == 2 then --S
		Painter.drawLine(
			level,
			Class.make(Point, left + 1, bottom - 1),
			Class.make(Point, right - 1, bottom - 1),
			self:decoTerrain()
		)
	elseif side == 3 then --W
		Painter.drawLine(
			level,
			Class.make(Point, left + 1, top + 1),
			Class.make(Point, left + 1, bottom - 1),
			self:decoTerrain()
		)
	end
end

return StatueLineRoom
