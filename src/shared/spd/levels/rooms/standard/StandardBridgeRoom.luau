-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/StandardBridgeRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes; paint(), its merge rule and the item and character rules
-- over the space it paints. maxBridgeWidth() and spaceTile() are abstract, left to subclasses.
-- Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local StandardRoom = J.StandardRoom
local StandardBridgeRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StandardBridgeRoom", StandardRoom)

function StandardBridgeRoom:minWidth(): number
	return math.max(5, StandardRoom.minWidth(self))
end

function StandardBridgeRoom:minHeight(): number
	return math.max(5, StandardRoom.minHeight(self))
end

function StandardBridgeRoom:init()
	StandardRoom.init(self)
	--keep these so that subclasses can use them in their methods
	self.spaceRect = nil :: any
	self.bridgeRect = nil :: any
end

function StandardBridgeRoom:canMerge(l: any, _other: any, p: any, _mergeTerrain: number): boolean
	local cell = l:pointToCell(self:pointInside(p, 1))
	return l.map[cell] ~= self:spaceTile()
end

function StandardBridgeRoom:canPlaceItem(p: any, l: any): boolean
	return StandardRoom.canPlaceItem(self, p, l) and (self.spaceRect == nil or not self.spaceRect:inside(p))
end

function StandardBridgeRoom:canPlaceCharacter(p: any, l: any): boolean
	return StandardRoom.canPlaceCharacter(self, p, l) and (self.spaceRect == nil or not self.spaceRect:inside(p))
end

function StandardBridgeRoom:paint(level: any)
	local Painter, Terrain, Random, Point, Rect = J.Painter, J.Terrain, J.Random, J.Point, J.Rect
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	--prefer to place the bridge space to segment the most doors, or the most space in the room
	local doorsXY = 0
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
		if door.x == self.left or door.x == self.right then
			doorsXY += 1
		else
			doorsXY -= 1
		end
	end
	doorsXY += J.Jm.idiv(self:width() - self:height(), 2)

	if doorsXY > 0 or (doorsXY == 0 and Random.Int(2) == 0) then
		local spacePoints = Class.make(J.ArrayList)
		for _, door in self.connected:values() do
			if door.y == self.top or door.y == self.bottom then
				spacePoints:add(door)
			end
		end
		--add fake doors for very left/right
		spacePoints:add(Class.make(Point, self.left + 1, 0))
		spacePoints:add(Class.make(Point, self.right - 1, 0))

		J.Collections.sort(spacePoints, function(d1, d2)
			return d1.x - d2.x
		end)

		local spaceStart = -1
		local spaceEnd = -1
		for i = 0, spacePoints:size() - 2 do
			if spaceEnd - spaceStart < spacePoints:get(i + 1).x - spacePoints:get(i).x then
				spaceStart = spacePoints:get(i).x
				spaceEnd = spacePoints:get(i + 1).x
			end
		end

		while spaceEnd - spaceStart > self:maxBridgeWidth(self:width()) + 1 do
			if Random.Int(2) == 0 then
				spaceStart += 1
			else
				spaceEnd -= 1
			end
		end

		self.spaceRect = Class.make(Rect, spaceStart + 1, self.top + 1, spaceEnd, self.bottom)
		local bridgeY = Random.NormalIntRange(self.spaceRect.top + 1, self.spaceRect.bottom - 2)
		self.bridgeRect = Class.make(Rect, self.spaceRect.left, bridgeY, self.spaceRect.right, bridgeY + 1)
	else
		local spacePoints = Class.make(J.ArrayList)
		for _, door in self.connected:values() do
			if door.x == self.left or door.x == self.right then
				spacePoints:add(door)
			end
		end
		--add fake doors for very top/bottom
		spacePoints:add(Class.make(Point, 0, self.top + 1))
		spacePoints:add(Class.make(Point, 0, self.bottom - 1))

		J.Collections.sort(spacePoints, function(d1, d2)
			return d1.y - d2.y
		end)

		local spaceStart = -1
		local spaceEnd = -1
		for i = 0, spacePoints:size() - 2 do
			if spaceEnd - spaceStart < spacePoints:get(i + 1).y - spacePoints:get(i).y then
				spaceStart = spacePoints:get(i).y
				spaceEnd = spacePoints:get(i + 1).y
			end
		end

		while spaceEnd - spaceStart > self:maxBridgeWidth(self:height()) + 1 do
			if Random.Int(2) == 0 then
				spaceStart += 1
			else
				spaceEnd -= 1
			end
		end

		self.spaceRect = Class.make(Rect, self.left + 1, spaceStart + 1, self.right, spaceEnd)
		local bridgeX = Random.NormalIntRange(self.spaceRect.left + 1, self.spaceRect.right - 2)
		self.bridgeRect = Class.make(Rect, bridgeX, self.spaceRect.top, bridgeX + 1, self.spaceRect.bottom)
	end

	Painter.fill(level, self.spaceRect, self:spaceTile())
	Painter.fill(level, self.bridgeRect, self:bridgeTile())
end

-- protected abstract int maxBridgeWidth( int roomDimension ); protected abstract int spaceTile();

--defaults to special terrain
function StandardBridgeRoom:bridgeTile(): number
	return J.Terrain.EMPTY_SP
end

return StandardBridgeRoom
