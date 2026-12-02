-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/HallwayRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, the merge rules, paint() and its connection space. Checked
-- against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local StandardRoom = J.StandardRoom
local HallwayRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.HallwayRoom", StandardRoom)

function HallwayRoom:minWidth(): number
	return math.max(5, StandardRoom.minWidth(self))
end

function HallwayRoom:minHeight(): number
	return math.max(5, StandardRoom.minHeight(self))
end

function HallwayRoom:canMerge(l: any, other: any, p: any, mergeTerrain: number): boolean
	return Class.isA(other, HallwayRoom) and StandardRoom.canMerge(self, l, other, p, mergeTerrain)
end

function HallwayRoom:merge(l: any, other: any, merge: any, mergeTerrain: number)
	StandardRoom.merge(self, l, other, merge, mergeTerrain)
	J.Painter.set(l, self.connected:get(other), J.Terrain.EMPTY_SP)
end

--FIXME lots of copy-pasta from tunnel rooms here
function HallwayRoom:paint(level: any)
	local Painter, Terrain, Random, Point = J.Painter, J.Terrain, J.Random, J.Point
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local c = self:getConnectionSpace()

	for _, door in self.connected:values() do
		local start
		local mid
		local finish

		start = Class.make(Point, door)
		if start.x == self.left then
			start.x += 1
		elseif start.y == self.top then
			start.y += 1
		elseif start.x == self.right then
			start.x -= 1
		elseif start.y == self.bottom then
			start.y -= 1
		end

		local rightShift
		local downShift

		if start.x < c.left then
			rightShift = c.left - start.x
		elseif start.x > c.right then
			rightShift = c.right - start.x
		else
			rightShift = 0
		end

		if start.y < c.top then
			downShift = c.top - start.y
		elseif start.y > c.bottom then
			downShift = c.bottom - start.y
		else
			downShift = 0
		end

		--always goes inward first
		if door.x == self.left or door.x == self.right then
			mid = Class.make(Point, start.x + rightShift, start.y)
			finish = Class.make(Point, mid.x, mid.y + downShift)
		else
			mid = Class.make(Point, start.x, start.y + downShift)
			finish = Class.make(Point, mid.x + rightShift, mid.y)
		end

		Painter.drawLine(level, start, mid, Terrain.EMPTY_SP)
		Painter.drawLine(level, mid, finish, Terrain.EMPTY_SP)
	end

	Painter.fill(level, c.left, c.top, 3, 3, Terrain.EMPTY_SP)

	local carpet = Class.make(J.Carpet)
	local Carpet = J.Carpet
	if carpet then
		carpet:setRect(c.left, c.top, 3, 3)
	end
	if self:isEntrance() then
		Painter.fill(level, c.left + 1, c.top + 1, 1, 1, Terrain.ENTRANCE_SP)
		if carpet then
			carpet:overrideTile(1, 1, Carpet.CITY_ENTRANCE)
		end
	elseif self:isExit() then
		Painter.fill(level, c.left + 1, c.top + 1, 1, 1, Terrain.EXIT)
		if carpet then
			carpet:overrideTile(1, 1, Carpet.SKIP)
		end
	elseif Random.Int(2) == 0 then
		Painter.fill(level, c.left + 1, c.top + 1, 1, 1, Terrain.STATUE_SP)
		if carpet then
			carpet:overrideTile(1, 1, Carpet.CITY_STATUE)
		end
	else
		Painter.fill(level, c.left + 1, c.top + 1, 1, 1, Terrain.REGION_DECO_ALT)
		if carpet then
			carpet:overrideTile(1, 1, Carpet.CITY_PEDESTAL)
		end
	end
	if carpet then
		level.customTiles:add(carpet)
	end

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end
end

--returns the space which all doors must connect to (usually 1 cell, but can be more)
--Note that, like rooms, this space is inclusive to its right and bottom sides
function HallwayRoom:getConnectionSpace(): any
	local GameMath, toInt = J.GameMath, J.Jm.toInt
	local c = self:center()
	c.x = toInt(GameMath.gate(self.left + 2, c.x, self.right - 2))
	c.y = toInt(GameMath.gate(self.top + 2, c.y, self.bottom - 2))
	return Class.make(J.Rect, c.x - 1, c.y - 1, c.x + 1, c.y + 1)
end

--returns a point equidistant from all doors this room has
function HallwayRoom:getDoorCenter(): any
	local Random, GameMath, f32, toInt = J.Random, J.GameMath, J.Jm.f32, J.Jm.toInt
	local doorCenter = Class.make(J.PointF, 0, 0)

	for _, door in self.connected:values() do
		doorCenter.x = f32(doorCenter.x + door.x)
		doorCenter.y = f32(doorCenter.y + door.y)
	end

	local n = self.connected:size()
	local c = Class.make(J.Point, J.Jm.idiv(toInt(doorCenter.x), n), J.Jm.idiv(toInt(doorCenter.y), n))
	if Random.Float() < math.fmod(doorCenter.x, 1) then
		c.x += 1
	end
	if Random.Float() < math.fmod(doorCenter.y, 1) then
		c.y += 1
	end
	c.x = toInt(GameMath.gate(self.left + 2, c.x, self.right - 2))
	c.y = toInt(GameMath.gate(self.top + 2, c.y, self.bottom - 2))
	return c
end

return HallwayRoom
