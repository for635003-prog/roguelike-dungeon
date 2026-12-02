-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/CaveExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the exit over CaveRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local CaveRoom = J.CaveRoom
local CaveExitRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.CaveExitRoom", CaveRoom)

function CaveExitRoom:minWidth(): number
	return math.max(7, CaveRoom.minWidth(self))
end

function CaveExitRoom:minHeight(): number
	return math.max(7, CaveRoom.minHeight(self))
end

function CaveExitRoom:sizeCatProbs(): any
	return JArray.of(2, 1, 0)
end

function CaveExitRoom:isExit(): boolean
	return true
end

function CaveExitRoom:paint(level: any)
	CaveRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local exit
	local tries = 30
	local valid
	repeat
		exit = level:pointToCell(self:random(2))

		--need extra logic here as these rooms can spawn small and cramped in very rare cases
		local t = tries
		tries -= 1
		if t > 0 then
			valid = level.map[exit] ~= Terrain.WALL and level:findMob(exit) == nil
		else
			valid = false
			for _, i in J.PathFinder.NEIGHBOURS4 do
				if level.map[exit + i] ~= Terrain.WALL then
					valid = true
				end
			end
			valid = valid and level:findMob(exit) == nil
		end
	until valid
	Painter.set(level, exit, Terrain.EXIT)

	for _, i in J.PathFinder.NEIGHBOURS8 do
		Painter.set(level, exit + i, Terrain.EMPTY)
	end

	level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
end

function CaveExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return CaveRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return CaveExitRoom
