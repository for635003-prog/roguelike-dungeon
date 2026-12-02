-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/connection/TunnelRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- paint(), the connection space and the door centre the subclasses build on. Checked against the
-- compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ConnectionRoom = J.ConnectionRoom
local TunnelRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.connection.TunnelRoom", ConnectionRoom)

function TunnelRoom:paint(level: any)
	local Painter, Point, Random, PathFinder = J.Painter, J.Point, J.Random, J.PathFinder
	local floor = level:tunnelTile()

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

		Painter.drawLine(level, start, mid, floor)
		Painter.drawLine(level, mid, finish, floor)
	end

	--fill in an extra diagonal tile at center randomly if we're a larger room with many connections
	--this makes the shape a bit more varied in these cases
	if self:width() >= 7 and self:height() >= 7 and self.connected:size() >= 4 and c:square() == 0 then
		local cell = level:pointToCell(Class.make(Point, c.left, c.top))
		local ofs = 2 * Random.Int(4)
		local CIRCLE8 = PathFinder.CIRCLE8
		--check that it doesn't create and extra tile of tunnel before doing so
		if level.map[cell + CIRCLE8[(ofs + 7) % 8]] == floor and level.map[cell + CIRCLE8[(ofs + 1) % 8]] == floor then
			Painter.set(level, cell + CIRCLE8[ofs], floor)
		end
	end

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.TUNNEL)
	end
end

--returns the space which all doors must connect to (usually 1 cell, but can be more)
--Note that, like rooms, this space is inclusive to its right and bottom sides
function TunnelRoom:getConnectionSpace(): any
	local c = self:getDoorCenter()
	return Class.make(J.Rect, c.x, c.y, c.x, c.y)
end

--returns a point equidistant from all doors this room has
function TunnelRoom:getDoorCenter(): any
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
	c.x = toInt(GameMath.gate(self.left + 1, c.x, self.right - 1))
	c.y = toInt(GameMath.gate(self.top + 1, c.y, self.bottom - 1))
	return c
end

return TunnelRoom
