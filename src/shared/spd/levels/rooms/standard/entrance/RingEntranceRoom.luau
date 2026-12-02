-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/RingEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use (size categories, that it is the entrance) and the centre RingRoom's
-- paint() puts the entrance on. Checked against the compiled original by tests/spec/rooms.spec.luau
-- and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local RingRoom = J.RingRoom
local RingEntranceRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.RingEntranceRoom", RingRoom)

function RingEntranceRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function RingEntranceRoom:isEntrance(): boolean
	return true
end

function RingEntranceRoom:centerDecoTiles(): number
	return J.Terrain.EMPTY_SP
end

function RingEntranceRoom:placeCenterDetail(level: any, pos: number)
	J.Painter.set(level, pos, J.Terrain.ENTRANCE_SP)
	local LevelTransition = J.LevelTransition
	level.transitions:add(Class.make(LevelTransition, level, pos, LevelTransition.Type.REGULAR_ENTRANCE))
end

return RingEntranceRoom
