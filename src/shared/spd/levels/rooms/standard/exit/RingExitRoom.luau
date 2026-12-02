-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/RingExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use (size categories, that it is the exit), the centre RingRoom's paint()
-- puts the exit on, and the character rule. Checked against the compiled original by
-- tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local RingRoom = J.RingRoom
local RingExitRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.RingExitRoom", RingRoom)

function RingExitRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function RingExitRoom:isExit(): boolean
	return true
end

function RingExitRoom:centerDecoTiles(): number
	return J.Terrain.EMPTY_SP
end

function RingExitRoom:placeCenterDetail(level: any, pos: number)
	J.Painter.set(level, pos, J.Terrain.EXIT)
	local LevelTransition = J.LevelTransition
	level.transitions:add(Class.make(LevelTransition, level, pos, LevelTransition.Type.REGULAR_EXIT))
end

function RingExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return RingRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return RingExitRoom
