-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/StatueLineEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over StatueLineRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local StatueLineRoom = J.StatueLineRoom
local StatueLineEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.StatueLineEntranceRoom",
	StatueLineRoom
)

function StatueLineEntranceRoom:minWidth(): number
	return math.max(7, StatueLineRoom.minWidth(self))
end

function StatueLineEntranceRoom:minHeight(): number
	return math.max(7, StatueLineRoom.minHeight(self))
end

function StatueLineEntranceRoom:isEntrance(): boolean
	return true
end

function StatueLineEntranceRoom:paint(level: any)
	StatueLineRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local entrance
	repeat
		entrance = level:pointToCell(self:random(3))
	until not (level:findMob(entrance) ~= nil)

	Painter.set(level, entrance, Terrain.ENTRANCE)
	level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
end

return StatueLineEntranceRoom
