-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/SegmentedRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, size categories and paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local SegmentedRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.SegmentedRoom", StandardRoom)

function SegmentedRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 7)
end

function SegmentedRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 7)
end

function SegmentedRoom:sizeCatProbs(): any
	return JArray.of(9, 3, 1)
end

local function createWalls(level: any, area: any)
	local Painter, Terrain, Random, Point, Rect = J.Painter, J.Terrain, J.Random, J.Point, J.Rect
	if math.max(area:width() + 1, area:height() + 1) < 5 or math.min(area:width() + 1, area:height() + 1) < 3 then
		return
	end

	local tries = 10

	--splitting top/bottom
	if area:width() > area:height() or (area:width() == area:height() and Random.Int(2) == 0) then
		repeat
			local splitX = Random.IntRange(area.left + 2, area.right - 2)

			if
				level.map[splitX + level:width() * (area.top - 1)] == Terrain.WALL
				and level.map[splitX + level:width() * (area.bottom + 1)] == Terrain.WALL
			then
				tries = 0

				Painter.drawLine(
					level,
					Class.make(Point, splitX, area.top),
					Class.make(Point, splitX, area.bottom),
					Terrain.WALL
				)

				local spaceTop = Random.IntRange(area.top, area.bottom - 1)
				Painter.set(level, splitX, spaceTop, Terrain.EMPTY)
				Painter.set(level, splitX, spaceTop + 1, Terrain.EMPTY)

				createWalls(level, Class.make(Rect, area.left, area.top, splitX - 1, area.bottom))
				createWalls(level, Class.make(Rect, splitX + 1, area.top, area.right, area.bottom))
			end
			tries -= 1
		until not (tries > 0)

	--splitting left/right
	else
		repeat
			local splitY = Random.IntRange(area.top + 2, area.bottom - 2)

			if
				level.map[area.left - 1 + level:width() * splitY] == Terrain.WALL
				and level.map[area.right + 1 + level:width() * splitY] == Terrain.WALL
			then
				tries = 0

				Painter.drawLine(
					level,
					Class.make(Point, area.left, splitY),
					Class.make(Point, area.right, splitY),
					Terrain.WALL
				)

				local spaceLeft = Random.IntRange(area.left, area.right - 1)
				Painter.set(level, spaceLeft, splitY, Terrain.EMPTY)
				Painter.set(level, spaceLeft + 1, splitY, Terrain.EMPTY)

				createWalls(level, Class.make(Rect, area.left, area.top, area.right, splitY - 1))
				createWalls(level, Class.make(Rect, area.left, splitY + 1, area.right, area.bottom))
			end
			tries -= 1
		until not (tries > 0)
	end
end

function SegmentedRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
		--set door areas to be empty to help with create walls logic
		Painter.set(level, door, Terrain.EMPTY)
	end

	createWalls(level, Class.make(J.Rect, self.left + 1, self.top + 1, self.right - 1, self.bottom - 1))
end

return SegmentedRoom
