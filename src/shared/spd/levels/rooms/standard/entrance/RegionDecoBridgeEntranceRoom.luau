-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/RegionDecoBridgeEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over RegionDecoBridgeRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RegionDecoBridgeRoom = J.RegionDecoBridgeRoom
local RegionDecoBridgeEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.RegionDecoBridgeEntranceRoom",
	RegionDecoBridgeRoom
)

function RegionDecoBridgeEntranceRoom:minWidth(): number
	return math.max(8, RegionDecoBridgeRoom.minWidth(self))
end

function RegionDecoBridgeEntranceRoom:minHeight(): number
	return math.max(8, RegionDecoBridgeRoom.minHeight(self))
end

function RegionDecoBridgeEntranceRoom:isEntrance(): boolean
	return true
end

function RegionDecoBridgeEntranceRoom:paint(level: any)
	RegionDecoBridgeRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local entrance
	local valid
	repeat
		valid = true
		entrance = level:pointToCell(self:random(2))
		if self.spaceRect:inside(level:cellToPoint(entrance)) then
			valid = false
		else
			for _, i in J.PathFinder.NEIGHBOURS8 do
				if level.map[entrance + i] == Terrain.REGION_DECO_ALT then
					valid = false
				end
			end
		end
	until valid
	Painter.set(level, entrance, Terrain.ENTRANCE)
	level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
end

return RegionDecoBridgeEntranceRoom
