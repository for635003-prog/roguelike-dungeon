-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/LibraryRingRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, size categories, even sizes for giant rooms and paint(). Checked
-- against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local LibraryRingRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.LibraryRingRoom", StandardRoom)

function LibraryRingRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 9)
end

function LibraryRingRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 9)
end

function LibraryRingRoom:sizeCatProbs(): any
	return JArray.of(4, 2, 1)
end

--cannot roll odd numbers if it is giant
function LibraryRingRoom:resize(w: number, h: number): any
	StandardRoom.resize(self, w, h)
	if self.sizeCat == StandardRoom.SizeCategory.GIANT then
		if self:width() % 2 == 1 then
			self.right -= 1
		end
		if self:height() % 2 == 1 then
			self.bottom -= 1
		end
	end
	return self
end

function LibraryRingRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.BOOKSHELF)
	Painter.fill(level, self, 2, Terrain.EMPTY)

	Painter.fill(level, self, 4, Terrain.BOOKSHELF)

	if self.sizeCat == StandardRoom.SizeCategory.GIANT then
		--always round down
		local c = Class.make(J.Point, J.Jm.idiv(self.left + self.right, 2), J.Jm.idiv(self.top + self.bottom, 2))
		Painter.fill(level, c.x - 4, c.y, 10, 2, Terrain.EMPTY)
		Painter.fill(level, c.x, c.y - 4, 2, 10, Terrain.EMPTY)
	end

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
		Painter.drawInside(level, self, door, 2, Terrain.EMPTY)
	end
end

return LibraryRingRoom
