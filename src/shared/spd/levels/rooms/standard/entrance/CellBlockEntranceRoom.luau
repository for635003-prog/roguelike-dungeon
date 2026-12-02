-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/CellBlockEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over CellBlockRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local CellBlockRoom = J.CellBlockRoom
local CellBlockEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.CellBlockEntranceRoom",
	CellBlockRoom
)

function CellBlockEntranceRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function CellBlockEntranceRoom:isEntrance(): boolean
	return true
end

function CellBlockEntranceRoom:paint(level: any)
	CellBlockRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	while true do
		local p = self:random(3)
		if level.map[level:pointToCell(p)] == Terrain.EMPTY_SP then
			local valid = true
			for _, i in J.PathFinder.NEIGHBOURS8 do
				if level.map[level:pointToCell(p) + i] == Terrain.DOOR then
					valid = false
				end
			end
			if valid then
				local entrance = level:pointToCell(p)
				Painter.set(level, entrance, Terrain.ENTRANCE_SP)
				level.transitions:add(
					Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE)
				)
				return
			end
		end
	end
end

return CellBlockEntranceRoom
