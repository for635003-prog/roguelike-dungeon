-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/WaterBridgeEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use (minimum sizes, that it is the entrance), paint() and the merge and trap
-- rules. Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local WaterBridgeRoom = J.WaterBridgeRoom
local WaterBridgeEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.WaterBridgeEntranceRoom",
	WaterBridgeRoom
)

function WaterBridgeEntranceRoom:minWidth(): number
	return math.max(7, WaterBridgeRoom.minWidth(self))
end

function WaterBridgeEntranceRoom:minHeight(): number
	return math.max(7, WaterBridgeRoom.minHeight(self))
end

function WaterBridgeEntranceRoom:isEntrance(): boolean
	return true
end

function WaterBridgeEntranceRoom:canMerge(l: any, other: any, p: any, mergeTerrain: number): boolean
	if J.Dungeon.depth <= 2 then
		return false
	else
		return WaterBridgeRoom.canMerge(self, l, other, p, mergeTerrain)
	end
end

function WaterBridgeEntranceRoom:canPlaceTrap(p: any): boolean
	if J.Dungeon.depth == 1 then
		return false
	else
		return WaterBridgeRoom.canPlaceTrap(self, p)
	end
end

function WaterBridgeEntranceRoom:paint(level: any)
	WaterBridgeRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local entrance
	repeat
		entrance = level:pointToCell(self:random(2))
	until not (self.spaceRect:inside(level:cellToPoint(entrance)) or level:findMob(entrance) ~= nil)

	for _, i in J.PathFinder.NEIGHBOURS8 do
		Painter.set(level, entrance + i, Terrain.EMPTY)
	end

	Painter.set(level, entrance, Terrain.ENTRANCE)

	if J.Dungeon.depth == 1 then
		level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.SURFACE))
	else
		level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
	end

	J.EntranceRoom.placeEarlyGuidePages(level, self)
end

return WaterBridgeEntranceRoom
