-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/StatueRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint(). Checked against the compiled original by
-- tests/spec/room_paint_special_b.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local StatueRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.StatueRoom", SpecialRoom)

function StatueRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local c = self:center()
	local cx = c.x
	local cy = c.y

	local door = self:entrance()

	door:set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, J.Dungeon.depth))

	if door.x == left then
		Painter.fill(level, right - 1, top + 1, 1, self:height() - 2, Terrain.STATUE)
		cx = right - 2
	elseif door.x == right then
		Painter.fill(level, left + 1, top + 1, 1, self:height() - 2, Terrain.STATUE)
		cx = left + 2
	elseif door.y == top then
		Painter.fill(level, left + 1, bottom - 1, self:width() - 2, 1, Terrain.STATUE)
		cy = bottom - 2
	elseif door.y == bottom then
		Painter.fill(level, left + 1, top + 1, self:width() - 2, 1, Terrain.STATUE)
		cy = top + 2
	end

	local statue = J.Statue.random()
	statue.pos = cx + cy * level:width()
	level.mobs:add(statue)
end

return StatueRoom
