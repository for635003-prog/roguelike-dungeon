-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/connection/PerimeterRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- paint() and the static fillPerimiterPaths other rooms call. The original's static `corners` cache
-- is a module local, reset at the start of each fillPerimiterPaths as the original resets it.
-- Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ConnectionRoom = J.ConnectionRoom
local PerimeterRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.connection.PerimeterRoom", ConnectionRoom)

function PerimeterRoom:paint(level: any)
	local floor = level:tunnelTile()

	PerimeterRoom.fillPerimiterPaths(level, self, floor)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.TUNNEL)
	end
end

local corners: any = nil

local function spaceBetween(a: number, b: number): number
	return math.abs(a - b) - 1
end

--gets the path distance between two points
local function distanceBetweenPoints(r: any, a: any, b: any): number
	--on the same side
	if
		((a.x == r.left + 1 or a.x == r.right - 1) and a.y == b.y)
		or ((a.y == r.top + 1 or a.y == r.bottom - 1) and a.x == b.x)
	then
		return math.max(spaceBetween(a.x, b.x), spaceBetween(a.y, b.y))
	end

	--otherwise...
	--subtract 1 at the end to account for overlap
	return math.min(
		spaceBetween(r.left, a.x) + spaceBetween(r.left, b.x),
		spaceBetween(r.right, a.x) + spaceBetween(r.right, b.x)
	) + math.min(
		spaceBetween(r.top, a.y) + spaceBetween(r.top, b.y),
		spaceBetween(r.bottom, a.y) + spaceBetween(r.bottom, b.y)
	) - 1
end

--picks the smallest path to fill between two points
local function fillBetweenPoints(level: any, r: any, from: any, to: any, floor: number)
	local Painter, Point = J.Painter, J.Point

	--doors are along the same side
	if
		((from.x == r.left + 1 or from.x == r.right - 1) and from.x == to.x)
		or ((from.y == r.top + 1 or from.y == r.bottom - 1) and from.y == to.y)
	then
		Painter.fill(
			level,
			math.min(from.x, to.x),
			math.min(from.y, to.y),
			spaceBetween(from.x, to.x) + 2,
			spaceBetween(from.y, to.y) + 2,
			floor
		)
		return
	end

	--set up corners
	if corners == nil then
		corners = J.JArray.new(4)
		corners[0] = Class.make(Point, r.left + 1, r.top + 1)
		corners[1] = Class.make(Point, r.right - 1, r.top + 1)
		corners[2] = Class.make(Point, r.right - 1, r.bottom - 1)
		corners[3] = Class.make(Point, r.left + 1, r.bottom - 1)
	end

	--doors on adjacent sides
	for _, c in corners do
		if (c.x == from.x or c.y == from.y) and (c.x == to.x or c.y == to.y) then
			Painter.drawLine(level, from, c, floor)
			Painter.drawLine(level, c, to, floor)
			return
		end
	end

	--doors on opposite sides
	local side
	if from.y == r.top + 1 or from.y == r.bottom - 1 then
		--connect along the left, or right side
		if
			spaceBetween(r.left, from.x) + spaceBetween(r.left, to.x)
			<= spaceBetween(r.right, from.x) + spaceBetween(r.right, to.x)
		then
			side = Class.make(Point, r.left + 1, r.top + r:height() // 2)
		else
			side = Class.make(Point, r.right - 1, r.top + r:height() // 2)
		end
	else
		--connect along the top, or bottom side
		if
			spaceBetween(r.top, from.y) + spaceBetween(r.top, to.y)
			<= spaceBetween(r.bottom, from.y) + spaceBetween(r.bottom, to.y)
		then
			side = Class.make(Point, r.left + r:width() // 2, r.top + 1)
		else
			side = Class.make(Point, r.left + r:width() // 2, r.bottom - 1)
		end
	end
	--treat this as two connections with adjacent sides
	fillBetweenPoints(level, r, from, side, floor)
	fillBetweenPoints(level, r, side, to, floor)
end

function PerimeterRoom.fillPerimiterPaths(l: any, r: any, floor: number)
	corners = nil

	local Point = J.Point
	local pointsToFill = Class.make(J.ArrayList)
	for _, door in r.connected:values() do
		local p = Class.make(Point, door)
		if p.y == r.top then
			p.y += 1
		elseif p.y == r.bottom then
			p.y -= 1
		elseif p.x == r.left then
			p.x += 1
		else
			p.x -= 1
		end
		pointsToFill:add(p)
	end

	local pointsFilled = Class.make(J.ArrayList)
	pointsFilled:add(pointsToFill:removeAt(0))

	local from, to = nil, nil
	local shortestDistance
	while not pointsToFill:isEmpty() do
		shortestDistance = J.Jm.INT_MAX
		for _, f in pointsFilled do
			for _, t in pointsToFill do
				local dist = distanceBetweenPoints(r, f, t)
				if dist < shortestDistance then
					from = f
					to = t
					shortestDistance = dist
				end
			end
		end
		fillBetweenPoints(l, r, from, to, floor)
		pointsFilled:add(to)
		pointsToFill:remove(to)
	end
end

return PerimeterRoom
