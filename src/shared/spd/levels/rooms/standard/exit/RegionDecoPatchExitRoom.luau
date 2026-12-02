-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/RegionDecoPatchExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use (minimum sizes, that it is the exit), paint() and the character rule.
-- Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RegionDecoPatchRoom = J.RegionDecoPatchRoom
local RegionDecoPatchExitRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.RegionDecoPatchExitRoom",
	RegionDecoPatchRoom
)

function RegionDecoPatchExitRoom:minHeight(): number
	return math.max(7, RegionDecoPatchRoom.minHeight(self))
end

function RegionDecoPatchExitRoom:minWidth(): number
	return math.max(7, RegionDecoPatchRoom.minWidth(self))
end

function RegionDecoPatchExitRoom:isExit(): boolean
	return true
end

function RegionDecoPatchExitRoom:paint(level: any)
	RegionDecoPatchRoom.paint(self, level)
	local Painter, Terrain, PathFinder, LevelTransition = J.Painter, J.Terrain, J.PathFinder, J.LevelTransition

	local exit
	local tries = 30
	local valid
	repeat
		exit = level:pointToCell(self:random(2))

		--need extra logic here as these rooms can spawn small and cramped in very rare cases
		local t = tries
		tries -= 1
		if t > 0 then
			valid = level.map[exit] ~= Terrain.REGION_DECO and level:findMob(exit) == nil
		else
			valid = false
			for _, i in PathFinder.NEIGHBOURS4 do
				if level.map[exit + i] ~= Terrain.REGION_DECO then
					valid = true
				end
			end
			valid = valid and level:findMob(exit) == nil
		end
	until valid
	Painter.set(level, exit, Terrain.EXIT)

	for _, i in PathFinder.NEIGHBOURS8 do
		Painter.set(level, exit + i, Terrain.EMPTY)
	end

	level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
end

function RegionDecoPatchExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return RegionDecoPatchRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return RegionDecoPatchExitRoom
