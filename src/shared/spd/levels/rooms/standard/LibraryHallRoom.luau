-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/LibraryHallRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, size categories and paint(). The layout weights are float32 as in
-- the original. Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local LibraryHallRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.LibraryHallRoom", StandardRoom)

function LibraryHallRoom:minWidth(): number
	return math.max(7, StandardRoom.minWidth(self))
end

function LibraryHallRoom:minHeight(): number
	return math.max(7, StandardRoom.minHeight(self))
end

function LibraryHallRoom:sizeCatProbs(): any
	--TODO this room could probably have a giant variant?
	-- possible with three lines of bookcases instead of 2, and/or will holes in the middle
	return JArray.of(2, 1, 0)
end

function LibraryHallRoom:paint(level: any)
	local Painter, Terrain, Random, Point, f32 = J.Painter, J.Terrain, J.Random, J.Point, J.Jm.f32
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local width, height = self:width(), self:height()

	--we decide which way to lay out the room based on a few factors:
	local topBottomBooks = 0
	local leftRightBooks = 0

	--primarily we decide based on whether it is taller or wider
	if width > height then
		topBottomBooks = f32(topBottomBooks + (width - height))
	elseif height > width then
		leftRightBooks = f32(leftRightBooks + (height - width))
	end

	--but if one dimension is odd and the other's even, favor the odd one
	if width % 2 == 0 and height % 2 ~= 0 then
		topBottomBooks = f32(topBottomBooks + 2)
	elseif width % 2 ~= 0 and height % 2 == 0 then
		leftRightBooks = f32(leftRightBooks + 2)
	end

	--lastly, if all else is equal, prefer to leave the sides with the most doors open
	for _, door in self.connected:values() do
		if door.x == left or door.x == right then
			topBottomBooks = f32(topBottomBooks + f32(0.1))
		else
			leftRightBooks = f32(leftRightBooks + f32(0.1))
		end
	end

	local layingOutLeftToRight = topBottomBooks > leftRightBooks
		or (topBottomBooks == leftRightBooks and Random.Int(2) == 0)

	local majorDim = if layingOutLeftToRight then height else width
	local minorDim = if layingOutLeftToRight then width else height

	--if room is sufficiently small/big, place row of bookcases along edges
	if majorDim >= 11 or majorDim < 9 then
		if layingOutLeftToRight then
			Painter.drawLine(
				level,
				Class.make(Point, left + 1, top + 1),
				Class.make(Point, right - 1, top + 1),
				Terrain.BOOKSHELF
			)
			Painter.drawLine(
				level,
				Class.make(Point, left + 1, bottom - 1),
				Class.make(Point, right - 1, bottom - 1),
				Terrain.BOOKSHELF
			)
		else
			Painter.drawLine(
				level,
				Class.make(Point, left + 1, top + 1),
				Class.make(Point, left + 1, bottom - 1),
				Terrain.BOOKSHELF
			)
			Painter.drawLine(
				level,
				Class.make(Point, right - 1, top + 1),
				Class.make(Point, right - 1, bottom - 1),
				Terrain.BOOKSHELF
			)
		end
	end

	local center = self:center()

	--if room is sufficiently big, place rows inset as well
	local lengthInset = 2
	if majorDim >= 9 then
		if minorDim >= 13 then
			lengthInset += 1
		end
		if layingOutLeftToRight then
			Painter.drawLine(
				level,
				Class.make(Point, left + lengthInset, center.y - 2),
				Class.make(Point, right - lengthInset, center.y - 2),
				Terrain.BOOKSHELF
			)
			Painter.drawLine(
				level,
				Class.make(Point, left + lengthInset, center.y + 2),
				Class.make(Point, right - lengthInset, center.y + 2),
				Terrain.BOOKSHELF
			)
		else
			Painter.drawLine(
				level,
				Class.make(Point, center.x - 2, top + lengthInset),
				Class.make(Point, center.x - 2, bottom - lengthInset),
				Terrain.BOOKSHELF
			)
			Painter.drawLine(
				level,
				Class.make(Point, center.x + 2, top + lengthInset),
				Class.make(Point, center.x + 2, bottom - lengthInset),
				Terrain.BOOKSHELF
			)
		end
	end

	if minorDim % 2 == 1 and minorDim < 9 then
		Painter.set(level, center, Terrain.REGION_DECO)
	else
		local pedestalInset = 2
		if minorDim >= 10 then
			pedestalInset += 1
			if minorDim >= 13 then
				pedestalInset += 1
			end
		end
		if layingOutLeftToRight then
			Painter.set(level, left + pedestalInset, center.y, Terrain.REGION_DECO)
			Painter.set(level, right - pedestalInset, center.y, Terrain.REGION_DECO)
		else
			Painter.set(level, center.x, top + pedestalInset, Terrain.REGION_DECO)
			Painter.set(level, center.x, bottom - pedestalInset, Terrain.REGION_DECO)
		end
	end

	--ensure doors can still be accessed
	for _, door in self.connected:values() do
		Painter.drawInside(level, self, door, 1, Terrain.EMPTY)
		door:set(J.Room.Door.Type.REGULAR)
	end
end

return LibraryHallRoom
