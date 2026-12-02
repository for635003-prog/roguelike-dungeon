-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/WaterBridgeExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use (minimum sizes, that it is the exit), paint() and the character rule.
-- Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local WaterBridgeRoom = J.WaterBridgeRoom
local WaterBridgeExitRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.WaterBridgeExitRoom",
	WaterBridgeRoom
)

function WaterBridgeExitRoom:minWidth(): number
	return math.max(7, WaterBridgeRoom.minWidth(self))
end

function WaterBridgeExitRoom:minHeight(): number
	return math.max(7, WaterBridgeRoom.minHeight(self))
end

function WaterBridgeExitRoom:isExit(): boolean
	return true
end

function WaterBridgeExitRoom:paint(level: any)
	WaterBridgeRoom.paint(self, level)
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

function WaterBridgeExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return WaterBridgeRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return WaterBridgeExitRoom
