-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/RegionDecoPatchEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use (minimum sizes, that it is the entrance), paint() and the merge and trap
-- rules. Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RegionDecoPatchRoom = J.RegionDecoPatchRoom
local RegionDecoPatchEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.RegionDecoPatchEntranceRoom",
	RegionDecoPatchRoom
)

function RegionDecoPatchEntranceRoom:minHeight(): number
	return math.max(7, RegionDecoPatchRoom.minHeight(self))
end

function RegionDecoPatchEntranceRoom:minWidth(): number
	return math.max(7, RegionDecoPatchRoom.minWidth(self))
end

function RegionDecoPatchEntranceRoom:isEntrance(): boolean
	return true
end

function RegionDecoPatchEntranceRoom:canMerge(l: any, other: any, p: any, mergeTerrain: number): boolean
	if J.Dungeon.depth <= 2 then
		return false
	else
		return RegionDecoPatchRoom.canMerge(self, l, other, p, mergeTerrain)
	end
end

function RegionDecoPatchEntranceRoom:canPlaceTrap(p: any): boolean
	if J.Dungeon.depth == 1 then
		return false
	else
		return RegionDecoPatchRoom.canPlaceTrap(self, p)
	end
end

function RegionDecoPatchEntranceRoom:paint(level: any)
	RegionDecoPatchRoom.paint(self, level)
	local Painter, Terrain, PathFinder, LevelTransition = J.Painter, J.Terrain, J.PathFinder, J.LevelTransition

	local entrance
	local tries = 30
	local valid
	repeat
		entrance = level:pointToCell(self:random(2))

		--need extra logic here as these rooms can spawn small and cramped in very rare cases
		local t = tries
		tries -= 1
		if t > 0 then
			valid = level.map[entrance] ~= Terrain.REGION_DECO and level:findMob(entrance) == nil
		else
			valid = false
			for _, i in PathFinder.NEIGHBOURS4 do
				if level.map[entrance + i] ~= Terrain.REGION_DECO then
					valid = true
				end
			end
			valid = valid and level:findMob(entrance) == nil
		end
	until valid
	Painter.set(level, entrance, Terrain.ENTRANCE)

	for _, i in PathFinder.NEIGHBOURS8 do
		Painter.set(level, entrance + i, Terrain.EMPTY)
	end

	if J.Dungeon.depth == 1 then
		level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.SURFACE))
	else
		level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
	end

	J.EntranceRoom.placeEarlyGuidePages(level, self)
end

return RegionDecoPatchEntranceRoom
