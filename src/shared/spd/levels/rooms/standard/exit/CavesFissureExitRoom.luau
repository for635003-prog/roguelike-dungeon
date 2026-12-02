-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/CavesFissureExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the exit over CavesFissureRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local CavesFissureRoom = J.CavesFissureRoom
local CavesFissureExitRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.CavesFissureExitRoom",
	CavesFissureRoom
)

function CavesFissureExitRoom:sizeCatProbs(): any
	return JArray.of(3, 1, 0)
end

function CavesFissureExitRoom:isExit(): boolean
	return true
end

function CavesFissureExitRoom:paint(level: any)
	CavesFissureRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local exit
	repeat
		exit = level:pointToCell(self:random(2))
	until not (level.map[exit] == Terrain.CHASM or level.map[exit] == Terrain.EMPTY_SP or level:findMob(exit) ~= nil)

	for _, i in J.PathFinder.NEIGHBOURS4 do
		if level.map[exit + i] == Terrain.CHASM then
			Painter.set(level, exit + i, Terrain.EMPTY)
		end
	end

	Painter.set(level, exit, Terrain.EXIT)
	level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
end

function CavesFissureExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return CavesFissureRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return CavesFissureExitRoom
