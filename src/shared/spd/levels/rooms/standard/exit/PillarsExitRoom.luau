-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/PillarsExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the exit over PillarsRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local PillarsRoom = J.PillarsRoom
local PillarsExitRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.PillarsExitRoom", PillarsRoom)

function PillarsExitRoom:sizeCatProbs(): any
	return JArray.of(3, 1, 0)
end

function PillarsExitRoom:isExit(): boolean
	return true
end

function PillarsExitRoom:paint(level: any)
	PillarsRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local exit
	local valid
	repeat
		exit = level:pointToCell(self:random(2))
		valid = true
		for _, i in J.PathFinder.NEIGHBOURS4 do
			if i == -level:width() then
				continue
			end
			if level.map[exit + i] == Terrain.WALL then
				valid = false
			end
		end
	until not (level:findMob(exit) ~= nil or level.map[exit] == Terrain.WALL or not valid)
	Painter.set(level, exit, Terrain.EXIT)
	level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
end

function PillarsExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return PillarsRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return PillarsExitRoom
