-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/LibraryHallExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the exit over LibraryHallRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local LibraryHallRoom = J.LibraryHallRoom
local LibraryHallExitRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.LibraryHallExitRoom",
	LibraryHallRoom
)

function LibraryHallExitRoom:isExit(): boolean
	return true
end

function LibraryHallExitRoom:paint(level: any)
	LibraryHallRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	while true do
		local p = self:random(2)
		if level.map[level:pointToCell(p)] == Terrain.REGION_DECO then
			local exit = level:pointToCell(p)
			Painter.set(level, exit, Terrain.EXIT)
			level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
			return
		end
	end
end

function LibraryHallExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return LibraryHallRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return LibraryHallExitRoom
