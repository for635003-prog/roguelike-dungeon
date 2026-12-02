-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/RuinsEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over RuinsRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local RuinsRoom = J.RuinsRoom
local RuinsEntranceRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.RuinsEntranceRoom", RuinsRoom)

function RuinsEntranceRoom:minWidth(): number
	return math.max(7, RuinsRoom.minWidth(self))
end

function RuinsEntranceRoom:minHeight(): number
	return math.max(7, RuinsRoom.minHeight(self))
end

function RuinsEntranceRoom:sizeCatProbs(): any
	return JArray.of(2, 1, 0)
end

function RuinsEntranceRoom:isEntrance(): boolean
	return true
end

function RuinsEntranceRoom:paint(level: any)
	RuinsRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local entrance
	local tries = 30
	local valid
	repeat
		entrance = level:pointToCell(self:random(2))

		--need extra logic here as these rooms can spawn small and cramped in very rare cases
		local t = tries
		tries -= 1
		if t > 0 then
			valid = level.map[entrance] ~= Terrain.WALL and level:findMob(entrance) == nil
		else
			valid = false
			for _, i in J.PathFinder.NEIGHBOURS4 do
				if level.map[entrance + i] ~= Terrain.WALL and level.map[entrance + i] ~= Terrain.REGION_DECO then
					valid = true
				end
			end
			valid = valid and level:findMob(entrance) == nil
		end
	until valid
	Painter.set(level, entrance, Terrain.ENTRANCE)

	for _, i in J.PathFinder.NEIGHBOURS8 do
		Painter.set(level, entrance + i, Terrain.EMPTY)
	end

	level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
end

return RuinsEntranceRoom
