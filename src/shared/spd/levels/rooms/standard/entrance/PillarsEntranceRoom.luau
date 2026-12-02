-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/PillarsEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over PillarsRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local PillarsRoom = J.PillarsRoom
local PillarsEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.PillarsEntranceRoom",
	PillarsRoom
)

function PillarsEntranceRoom:sizeCatProbs(): any
	return JArray.of(3, 1, 0)
end

function PillarsEntranceRoom:isEntrance(): boolean
	return true
end

function PillarsEntranceRoom:paint(level: any)
	PillarsRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local entrance
	local valid
	repeat
		entrance = level:pointToCell(self:random(2))
		valid = true
		for _, i in J.PathFinder.NEIGHBOURS4 do
			if i == -level:width() then
				continue
			end
			if level.map[entrance + i] == Terrain.WALL then
				valid = false
			end
		end
	until not (level:findMob(entrance) ~= nil or level.map[entrance] == Terrain.WALL or not valid)
	Painter.set(level, entrance, Terrain.ENTRANCE)
	level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
end

return PillarsEntranceRoom
