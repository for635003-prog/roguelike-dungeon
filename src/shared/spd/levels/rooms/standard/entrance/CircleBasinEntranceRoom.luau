-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/CircleBasinEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use (size categories, that it is the entrance) and paint(). Checked against
-- the compiled original by tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local CircleBasinRoom = J.CircleBasinRoom
local CircleBasinEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.CircleBasinEntranceRoom",
	CircleBasinRoom
)

function CircleBasinEntranceRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function CircleBasinEntranceRoom:isEntrance(): boolean
	return true
end

function CircleBasinEntranceRoom:paint(level: any)
	CircleBasinRoom.paint(self, level)

	local entrance = level:pointToCell(self:center())
	J.Painter.set(level, entrance, J.Terrain.ENTRANCE_SP)
	local LevelTransition = J.LevelTransition
	level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
end

return CircleBasinEntranceRoom
