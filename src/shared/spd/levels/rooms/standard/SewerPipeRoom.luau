-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/SewerPipeRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes, size categories, no doors next to corners; paint() and
-- its merge and water rules. Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local SewerPipeRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.SewerPipeRoom", StandardRoom)

function SewerPipeRoom:minWidth(): number
	return math.max(7, StandardRoom.minWidth(self))
end

function SewerPipeRoom:minHeight(): number
	return math.max(7, StandardRoom.minHeight(self))
end

function SewerPipeRoom:sizeCatProbs(): any
	return JArray.of(3, 2, 1)
end

function SewerPipeRoom:canConnect(p: any): boolean
	--refuses connections next to corners
	return StandardRoom.canConnect(self, p)
		and ((p.x > self.left + 1 and p.x < self.right - 1) or (p.y > self.top + 1 and p.y < self.bottom - 1))
end

function SewerPipeRoom:init()
	StandardRoom.init(self)
	self.corners = nil :: any
end

function SewerPipeRoom:canMerge(_l: any, _other: any, _p: any, _mergeTerrain: number): boolean
	return false
end

local function spaceBetween(a: number, b: number): number
	return math.abs(a - b) - 1
end

--gets the path distance between two points
local function distanceBetweenPoints(self: any, a: any, b: any): number
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	--on the same side
	if
		((a.x == left + 2 or a.x == right - 2) and a.y == b.y)
		or ((a.y == top + 2 or a.y == bottom - 2) and a.x == b.x)
	then
		return math.max(spaceBetween(a.x, b.x), spaceBetween(a.y, b.y))
	end

	--otherwise...
	--subtract 1 at the end to account for overlap
	return math.min(
		spaceBetween(left, a.x) + spaceBetween(left, b.x),
		spaceBetween(right, a.x) + spaceBetween(right, b.x)
	) + math.min(
		spaceBetween(top, a.y) + spaceBetween(top, b.y),
		spaceBetween(bottom, a.y) + spaceBetween(bottom, b.y)
	) - 1
end

--picks the smallest path to fill between two points
local function fillBetweenPoints(self: any, level: any, from: any, to: any, floor: number)
	local Painter, Point = J.Painter, J.Point
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	--doors are along the same side
	if
		((from.x == left + 2 or from.x == right - 2) and from.x == to.x)
		or ((from.y == top + 2 or from.y == bottom - 2) and from.y == to.y)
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
	if self.corners == nil then
		self.corners = J.JArray.new(4)
		self.corners[0] = Class.make(Point, left + 2, top + 2)
		self.corners[1] = Class.make(Point, right - 2, top + 2)
		self.corners[2] = Class.make(Point, right - 2, bottom - 2)
		self.corners[3] = Class.make(Point, left + 2, bottom - 2)
	end

	--doors on adjacent sides
	for _, c in self.corners do
		if (c.x == from.x or c.y == from.y) and (c.x == to.x or c.y == to.y) then
			Painter.drawLine(level, from, c, floor)
			Painter.drawLine(level, c, to, floor)
			return
		end
	end

	--doors on opposite sides
	local side
	if from.y == top + 2 or from.y == bottom - 2 then
		--connect along the left, or right side
		if
			spaceBetween(left, from.x) + spaceBetween(left, to.x)
			<= spaceBetween(right, from.x) + spaceBetween(right, to.x)
		then
			side = Class.make(Point, left + 2, top + self:height() // 2)
		else
			side = Class.make(Point, right - 2, top + self:height() // 2)
		end
	else
		--connect along the top, or bottom side
		if
			spaceBetween(top, from.y) + spaceBetween(top, to.y)
			<= spaceBetween(bottom, from.y) + spaceBetween(bottom, to.y)
		then
			side = Class.make(Point, left + self:width() // 2, top + 2)
		else
			side = Class.make(Point, left + self:width() // 2, bottom - 2)
		end
	end
	--treat this as two connections with adjacent sides
	fillBetweenPoints(self, level, from, side, floor)
	fillBetweenPoints(self, level, side, to, floor)
end

--FIXME this class is a total mess, lots of copy-pasta from tunnel and perimeter rooms here
function SewerPipeRoom:paint(level: any)
	local Painter, Terrain, Random, Point = J.Painter, J.Terrain, J.Random, J.Point
	local Door = J.Room.Door
	Painter.fill(level, self, Terrain.WALL)

	local c = self:getConnectionSpace()

	--connect via center with 1 door or 2 doors on standard size, otherwise use edges
	if
		self.connected:size() == 1
		or (self.connected:size() == 2 and self.sizeCat == StandardRoom.SizeCategory.NORMAL)
	then
		for _, door in self.connected:values() do
			local start
			local mid
			local finish

			start = Class.make(Point, door)
			if start.x == self.left then
				start.x += 2
			elseif start.y == self.top then
				start.y += 2
			elseif start.x == self.right then
				start.x -= 2
			elseif start.y == self.bottom then
				start.y -= 2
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

			Painter.drawLine(level, start, mid, Terrain.WATER)
			Painter.drawLine(level, mid, finish, Terrain.WATER)
		end
	else
		local doorPoints = Class.make(J.ArrayList, self.connected:values())

		--if we only have two doors, add a phantom 3rd door along an empty wall
		--This guarantees a minimum open space for larger pipe rooms
		if doorPoints:size() == 2 then
			local p = Class.make(Point)
			local valid
			repeat
				valid = true
				if Random.Int(2) == 0 then
					p.x = if Random.Int(2) == 0 then self.left else self.right
					p.y = Random.IntRange(self.top + 2, self.bottom - 2)
				else
					p.x = Random.IntRange(self.left + 2, self.right - 2)
					p.y = if Random.Int(2) == 0 then self.top else self.bottom
				end
				for _, door in self.connected:values() do
					if door.x == p.x or door.y == p.y then
						valid = false
					end
				end
			until valid
			doorPoints:add(p)
		end

		local pointsToFill = Class.make(J.ArrayList)
		for _, door in doorPoints do
			local p = Class.make(Point, door)
			if p.y == self.top then
				p.y += 2
			elseif p.y == self.bottom then
				p.y -= 2
			elseif p.x == self.left then
				p.x += 2
			else
				p.x -= 2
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
					local dist = distanceBetweenPoints(self, f, t)
					if dist < shortestDistance then
						from = f
						to = t
						shortestDistance = dist
					end
				end
			end
			fillBetweenPoints(self, level, from, to, Terrain.WATER)
			pointsFilled:add(to)
			pointsToFill:remove(to)
		end
	end

	local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
	for _, p in self:getPoints() do
		local cell = level:pointToCell(p)
		if level.map[cell] == Terrain.WATER then
			for _, i in NEIGHBOURS8 do
				if level.map[cell + i] == Terrain.WALL then
					Painter.set(level, cell + i, Terrain.EMPTY)
				end
			end
		end
	end

	for r in self.connected do
		if Class.isA(r, SewerPipeRoom) then
			local door = self.connected:get(r)
			Painter.fill(level, door.x - 1, door.y - 1, 3, 3, Terrain.EMPTY)
			if door.x == self.left or door.x == self.right then
				Painter.fill(level, door.x - 1, door.y, 3, 1, Terrain.WATER)
			else
				Painter.fill(level, door.x, door.y - 1, 1, 3, Terrain.WATER)
			end
			self.connected:get(r):set(Door.Type.WATER)
		else
			self.connected:get(r):set(Door.Type.REGULAR)
		end
	end
end

--returns the space which all doors must connect to (usually 1 cell, but can be more)
--Note that, like rooms, this space is inclusive to its right and bottom sides
function SewerPipeRoom:getConnectionSpace(): any
	local c = if self.connected:size() <= 1 then self:center() else self:getDoorCenter()
	return Class.make(J.Rect, c.x, c.y, c.x, c.y)
end

function SewerPipeRoom:canPlaceWater(_p: any): boolean
	return false
end

--returns a point equidistant from all doors this room has
function SewerPipeRoom:getDoorCenter(): any
	local Random, GameMath, f32, toInt = J.Random, J.GameMath, J.Jm.f32, J.Jm.toInt
	local doorCenter = Class.make(J.PointF, 0, 0)

	for _, door in self.connected:values() do
		doorCenter.x = f32(doorCenter.x + door.x)
		doorCenter.y = f32(doorCenter.y + door.y)
	end

	local c =
		Class.make(J.Point, toInt(doorCenter.x) // self.connected:size(), toInt(doorCenter.y) // self.connected:size())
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

return SewerPipeRoom
