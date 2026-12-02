-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/SkullsRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, size categories and paint(). Checked against the compiled original
-- by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local SkullsRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.SkullsRoom", StandardRoom)

function SkullsRoom:minWidth(): number
	return math.max(7, StandardRoom.minWidth(self))
end

function SkullsRoom:minHeight(): number
	return math.max(7, StandardRoom.minHeight(self))
end

function SkullsRoom:sizeCatProbs(): any
	return JArray.of(0, 3, 1)
end

function SkullsRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	Painter.fill(level, self, Terrain.WALL)
	Painter.fillEllipse(level, self, 2, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
		if door.x == self.left or door.x == self.right then
			Painter.drawInside(level, self, door, self:width() // 2, Terrain.EMPTY)
		else
			Painter.drawInside(level, self, door, self:height() // 2, Terrain.EMPTY)
		end
	end

	Painter.fillEllipse(level, self, 4, Terrain.STATUE)
	Painter.fillEllipse(level, self, 6, Terrain.WALL)
end

return SkullsRoom
