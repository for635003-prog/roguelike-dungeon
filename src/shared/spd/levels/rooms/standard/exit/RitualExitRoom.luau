-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/RitualExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: size categories, the exit RitualRoom's paint() puts on its pedestal, and the
-- character rule. Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local RitualRoom = J.RitualRoom
local RitualExitRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.RitualExitRoom", RitualRoom)

function RitualExitRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function RitualExitRoom:isExit(): boolean
	return true
end

function RitualExitRoom:placeloot(level: any, p: any)
	J.Painter.set(level, p, J.Terrain.EXIT)
	local LevelTransition = J.LevelTransition
	level.transitions:add(Class.make(LevelTransition, level, level:pointToCell(p), LevelTransition.Type.REGULAR_EXIT))
end

function RitualExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return RitualRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return RitualExitRoom
