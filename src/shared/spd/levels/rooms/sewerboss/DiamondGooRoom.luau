-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/sewerboss/DiamondGooRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint() and its canPlaceWater rule. Checked against the compiled original by
-- tests/spec/room_paint_secret_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local GooBossRoom = J.GooBossRoom
local DiamondGooRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.DiamondGooRoom", GooBossRoom)

function DiamondGooRoom:paint(level: any)
	local Painter, Terrain, Point = J.Painter, J.Terrain, J.Point
	local left, top = self.left, self.top
	local width, height = self:width(), self:height()

	Painter.fill(level, self, Terrain.WALL)

	Painter.fillDiamond(level, self, 1, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
		local dir
		if door.x == left then
			dir = Class.make(Point, 1, 0)
		elseif door.y == top then
			dir = Class.make(Point, 0, 1)
		elseif door.x == self.right then
			dir = Class.make(Point, -1, 0)
		else
			dir = Class.make(Point, 0, -1)
		end

		local curr = Class.make(Point, door)
		repeat
			Painter.set(level, curr, Terrain.EMPTY_SP)
			curr.x += dir.x
			curr.y += dir.y
		until not (level.map[level:pointToCell(curr)] == Terrain.WALL)
	end

	Painter.fill(level, left + width // 2 - 1, top + height // 2 - 2, 2 + width % 2, 4 + height % 2, Terrain.WATER)
	Painter.fill(level, left + width // 2 - 2, top + height // 2 - 1, 4 + width % 2, 2 + height % 2, Terrain.WATER)

	self:setupGooNest(level)

	local boss = Class.make(J.Goo)
	boss.pos = level:pointToCell(self:center())
	level.mobs:add(boss)
end

function DiamondGooRoom:canPlaceWater(_p: any): boolean
	return false
end

return DiamondGooRoom
