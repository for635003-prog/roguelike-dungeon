-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/RitualEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: size categories and the entrance RitualRoom's paint() puts on its pedestal.
-- Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local RitualRoom = J.RitualRoom
local RitualEntranceRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.RitualEntranceRoom", RitualRoom)

function RitualEntranceRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function RitualEntranceRoom:isEntrance(): boolean
	return true
end

function RitualEntranceRoom:placeloot(level: any, p: any)
	J.Painter.set(level, p, J.Terrain.ENTRANCE)
	local LevelTransition = J.LevelTransition
	level.transitions:add(
		Class.make(LevelTransition, level, level:pointToCell(p), LevelTransition.Type.REGULAR_ENTRANCE)
	)
end

return RitualEntranceRoom
