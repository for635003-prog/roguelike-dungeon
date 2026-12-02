-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/ChasmBridgeExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the exit over ChasmBridgeRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ChasmBridgeRoom = J.ChasmBridgeRoom
local ChasmBridgeExitRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.ChasmBridgeExitRoom",
	ChasmBridgeRoom
)

function ChasmBridgeExitRoom:minWidth(): number
	return math.max(7, ChasmBridgeRoom.minWidth(self))
end

function ChasmBridgeExitRoom:minHeight(): number
	return math.max(7, ChasmBridgeRoom.minHeight(self))
end

function ChasmBridgeExitRoom:isExit(): boolean
	return true
end

function ChasmBridgeExitRoom:paint(level: any)
	ChasmBridgeRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local exit
	repeat
		exit = level:pointToCell(self:random(2))
	until not (self.spaceRect:inside(level:cellToPoint(exit)) or level:findMob(exit) ~= nil)

	for _, i in J.PathFinder.NEIGHBOURS8 do
		Painter.set(level, exit + i, Terrain.EMPTY)
	end

	Painter.set(level, exit, Terrain.EXIT)
	level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
end

function ChasmBridgeExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return ChasmBridgeRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return ChasmBridgeExitRoom
