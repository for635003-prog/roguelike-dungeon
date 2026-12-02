-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/RegionDecoBridgeExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the exit over RegionDecoBridgeRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RegionDecoBridgeRoom = J.RegionDecoBridgeRoom
local RegionDecoBridgeExitRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.RegionDecoBridgeExitRoom",
	RegionDecoBridgeRoom
)

function RegionDecoBridgeExitRoom:minWidth(): number
	return math.max(8, RegionDecoBridgeRoom.minWidth(self))
end

function RegionDecoBridgeExitRoom:minHeight(): number
	return math.max(8, RegionDecoBridgeRoom.minHeight(self))
end

function RegionDecoBridgeExitRoom:isExit(): boolean
	return true
end

function RegionDecoBridgeExitRoom:paint(level: any)
	RegionDecoBridgeRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local exit
	local valid
	repeat
		valid = true
		exit = level:pointToCell(self:random(2))
		if self.spaceRect:inside(level:cellToPoint(exit)) then
			valid = false
		else
			for _, i in J.PathFinder.NEIGHBOURS8 do
				if level.map[exit + i] == Terrain.REGION_DECO_ALT then
					valid = false
				end
			end
		end
	until valid
	Painter.set(level, exit, Terrain.EXIT)
	level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
end

function RegionDecoBridgeExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return RegionDecoBridgeRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return RegionDecoBridgeExitRoom
