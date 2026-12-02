-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/StudyRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes and size categories; paint(). Checked against the
-- compiled original by tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local StudyRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StudyRoom", StandardRoom)

function StudyRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 7)
end

function StudyRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 7)
end

function StudyRoom:sizeCatProbs(): any
	return JArray.of(2, 1, 0)
end

function StudyRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.BOOKSHELF)
	Painter.fill(level, self, 2, Terrain.EMPTY_SP)

	for _, door in self.connected:values() do
		Painter.drawInside(level, self, door, 2, Terrain.EMPTY_SP)
		door:set(J.Room.Door.Type.REGULAR)
	end

	--TODO add support for giant size as well?
	if self.sizeCat == StandardRoom.SizeCategory.LARGE then
		local pillarW = (self:width() - 7) // 2
		local pillarH = (self:height() - 7) // 2
		local left, top, right, bottom = self.left, self.top, self.right, self.bottom

		Painter.fill(level, left + 3, top + 3, pillarW, 1, Terrain.BOOKSHELF)
		Painter.fill(level, left + 3, top + 3, 1, pillarH, Terrain.BOOKSHELF)

		Painter.fill(level, left + 3, bottom - 2 - 1, pillarW, 1, Terrain.BOOKSHELF)
		Painter.fill(level, left + 3, bottom - 2 - pillarH, 1, pillarH, Terrain.BOOKSHELF)

		Painter.fill(level, right - 2 - pillarW, top + 3, pillarW, 1, Terrain.BOOKSHELF)
		Painter.fill(level, right - 2 - 1, top + 3, 1, pillarH, Terrain.BOOKSHELF)

		Painter.fill(level, right - 2 - pillarW, bottom - 2 - 1, pillarW, 1, Terrain.BOOKSHELF)
		Painter.fill(level, right - 2 - 1, bottom - 2 - pillarH, 1, pillarH, Terrain.BOOKSHELF)
	end

	local center = self:center()
	Painter.set(level, center, Terrain.PEDESTAL)

	local prize = if Random.Int(2) == 0 then level:findPrizeItem() else nil

	if prize ~= nil then
		level:drop(prize, (center.x + center.y * level:width()))
	else
		local Generator = J.Generator
		level:drop(
			Generator.random(Random.oneOf(Generator.Category.POTION, Generator.Category.SCROLL)),
			(center.x + center.y * level:width())
		)
	end
end

return StudyRoom
