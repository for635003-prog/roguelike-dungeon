-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/CavesFissureEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over CavesFissureRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local CavesFissureRoom = J.CavesFissureRoom
local CavesFissureEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.CavesFissureEntranceRoom",
	CavesFissureRoom
)

function CavesFissureEntranceRoom:sizeCatProbs(): any
	return JArray.of(3, 1, 0)
end

function CavesFissureEntranceRoom:isEntrance(): boolean
	return true
end

function CavesFissureEntranceRoom:paint(level: any)
	CavesFissureRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local entrance
	repeat
		entrance = level:pointToCell(self:random(2))
	until not (
			level.map[entrance] == Terrain.CHASM
			or level.map[entrance] == Terrain.EMPTY_SP
			or level:findMob(entrance) ~= nil
		)

	for _, i in J.PathFinder.NEIGHBOURS4 do
		if level.map[entrance + i] == Terrain.CHASM then
			Painter.set(level, entrance + i, Terrain.EMPTY)
		end
	end

	Painter.set(level, entrance, Terrain.ENTRANCE)
	level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
end

return CavesFissureEntranceRoom
