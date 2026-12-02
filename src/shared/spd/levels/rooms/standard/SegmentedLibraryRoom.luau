-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/SegmentedLibraryRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: size categories and paint(). Checked against the compiled original by
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local SegmentedLibraryRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.SegmentedLibraryRoom", StandardRoom)

function SegmentedLibraryRoom:sizeCatProbs(): any
	return JArray.of(0, 3, 1)
end

local function createWalls(level: any, area: any)
	local Painter, Terrain, Random, Point, Rect = J.Painter, J.Terrain, J.Random, J.Point, J.Rect
	if math.max(area:width() + 1, area:height() + 1) >= 4 and math.min(area:width() + 1, area:height() + 1) >= 3 then
		local tries = 10

		--splitting top/bottom
		if area:width() > area:height() or (area:width() == area:height() and Random.Int(2) == 0) then
			repeat
				local splitX = Random.IntRange(area.left + 2, area.right - 2)

				if
					level.map[splitX + level:width() * (area.top - 1)] == Terrain.BOOKSHELF
					and level.map[splitX + level:width() * (area.bottom + 1)] == Terrain.BOOKSHELF
				then
					Painter.drawLine(
						level,
						Class.make(Point, splitX, area.top),
						Class.make(Point, splitX, area.bottom),
						Terrain.BOOKSHELF
					)

					local spaceTop = Random.IntRange(area.top, area.bottom - 1)
					Painter.set(level, splitX, spaceTop, Terrain.EMPTY_SP)
					--Painter.set(level, splitX, spaceTop+1, Terrain.EMPTY);

					createWalls(level, Class.make(Rect, area.left, area.top, splitX - 1, area.bottom))
					createWalls(level, Class.make(Rect, splitX + 1, area.top, area.right, area.bottom))
					return
				end
				tries -= 1
			until not (tries > 0)

		--splitting left/right
		else
			repeat
				local splitY = Random.IntRange(area.top + 2, area.bottom - 2)

				if
					level.map[area.left - 1 + level:width() * splitY] == Terrain.BOOKSHELF
					and level.map[area.right + 1 + level:width() * splitY] == Terrain.BOOKSHELF
				then
					Painter.drawLine(
						level,
						Class.make(Point, area.left, splitY),
						Class.make(Point, area.right, splitY),
						Terrain.BOOKSHELF
					)

					local spaceLeft = Random.IntRange(area.left, area.right - 1)
					Painter.set(level, spaceLeft, splitY, Terrain.EMPTY_SP)
					--Painter.set(level, spaceLeft+1, splitY, Terrain.EMPTY);

					createWalls(level, Class.make(Rect, area.left, area.top, area.right, splitY - 1))
					createWalls(level, Class.make(Rect, area.left, splitY + 1, area.right, area.bottom))
					return
				end
				tries -= 1
			until not (tries > 0)
		end
	end

	--try to place a carpet if we didn't segment this area for any reason
	if area:width() + 1 >= 2 and area:height() + 1 >= 2 then
		local carpet = Class.make(J.Carpet)
		if carpet then
			carpet:setRect(area.left, area.top, area:width() + 1, area:height() + 1)
			level.customTiles:add(carpet)
		end
	end
end

function SegmentedLibraryRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.BOOKSHELF)
	Painter.fill(level, self, 2, Terrain.EMPTY_SP)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
		--set door areas to be empty to help with create walls logic
		Painter.drawInside(level, self, door, 2, Terrain.EMPTY_SP)
	end

	createWalls(level, Class.make(J.Rect, self.left + 2, self.top + 2, self.right - 2, self.bottom - 2))

	local w = level:width()
	for x = self.left + 1, self.right - 3 do
		local y = self.top + 1
		while y < self.bottom - 2 do
			local cell = x + y * w
			if
				level.map[cell] == Terrain.EMPTY_SP
				and (level.map[cell - 1] == Terrain.BOOKSHELF or level.map[cell - 1 + w] == Terrain.BOOKSHELF)
			then
				local width, height = 1, 1
				while level.map[cell + width] == Terrain.EMPTY_SP and level.map[cell + width + w] == Terrain.EMPTY_SP do
					width += 1
				end
				while
					level.map[cell + (height * w)] == Terrain.EMPTY_SP
					and level.map[cell + (height * w) + 1] == Terrain.EMPTY_SP
				do
					height += 1
				end
				if width > 1 and height > 1 then
					local carpet = Class.make(J.Carpet)
					if carpet then
						carpet:setRect(x, y, width, height)
					end
					--level.customTiles.add(carpet);
					y += height - 1
				end
			end
			y += 1
		end
	end
end

return SegmentedLibraryRoom
