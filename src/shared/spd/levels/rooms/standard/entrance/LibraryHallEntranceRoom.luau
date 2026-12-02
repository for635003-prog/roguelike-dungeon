-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/LibraryHallEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over LibraryHallRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local LibraryHallRoom = J.LibraryHallRoom
local LibraryHallEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.LibraryHallEntranceRoom",
	LibraryHallRoom
)

function LibraryHallEntranceRoom:isEntrance(): boolean
	return true
end

function LibraryHallEntranceRoom:paint(level: any)
	LibraryHallRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	while true do
		local p = self:random(2)
		if level.map[level:pointToCell(p)] == Terrain.REGION_DECO then
			local entrance = level:pointToCell(p)
			Painter.set(level, entrance, Terrain.ENTRANCE)
			level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
			return
		end
	end
end

return LibraryHallEntranceRoom
