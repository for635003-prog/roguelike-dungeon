-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/sewerboss/SewerBossEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes and paint(). Checked against the compiled original by
-- tests/spec/rooms.spec.luau (sizes) and tests/spec/room_paint_secret_boss.spec.luau (paint).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local EntranceRoom = J.EntranceRoom
local SewerBossEntranceRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.SewerBossEntranceRoom", EntranceRoom)

function SewerBossEntranceRoom:minWidth(): number
	return math.max(EntranceRoom.minWidth(self), 7)
end

function SewerBossEntranceRoom:minHeight(): number
	return math.max(EntranceRoom.minHeight(self), 7)
end

function SewerBossEntranceRoom:paint(level: any)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition
	local Room = J.Room
	local left, top = self.left, self.top

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	Painter.fill(level, left + 1, top + 1, self:width() - 2, 1, Terrain.WALL_DECO)
	Painter.fill(level, left + 1, top + 2, self:width() - 2, 1, Terrain.WATER)

	local entrance
	repeat
		entrance = level:pointToCell(self:random(3))
	until not (level:findMob(entrance) ~= nil)
	Painter.set(level, entrance, Terrain.ENTRANCE)
	level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)

		if door.y == top or door.y == top + 1 then
			Painter.drawInside(level, self, door, 1, Terrain.WATER)
		end
	end
end

return SewerBossEntranceRoom
