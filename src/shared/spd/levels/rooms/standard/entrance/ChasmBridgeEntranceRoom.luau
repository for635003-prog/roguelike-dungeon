-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/ChasmBridgeEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over ChasmBridgeRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ChasmBridgeRoom = J.ChasmBridgeRoom
local ChasmBridgeEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.ChasmBridgeEntranceRoom",
	ChasmBridgeRoom
)

function ChasmBridgeEntranceRoom:minWidth(): number
	return math.max(7, ChasmBridgeRoom.minWidth(self))
end

function ChasmBridgeEntranceRoom:minHeight(): number
	return math.max(7, ChasmBridgeRoom.minHeight(self))
end

function ChasmBridgeEntranceRoom:isEntrance(): boolean
	return true
end

function ChasmBridgeEntranceRoom:paint(level: any)
	ChasmBridgeRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local entrance
	repeat
		entrance = level:pointToCell(self:random(2))
	until not (self.spaceRect:inside(level:cellToPoint(entrance)) or level:findMob(entrance) ~= nil)

	for _, i in J.PathFinder.NEIGHBOURS8 do
		Painter.set(level, entrance + i, Terrain.EMPTY)
	end

	Painter.set(level, entrance, Terrain.ENTRANCE)
	level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
end

return ChasmBridgeEntranceRoom
