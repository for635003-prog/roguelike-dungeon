-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/connection/WalkwayRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- paint() and its merge rule. Checked against the compiled original by
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local PerimeterRoom = J.PerimeterRoom
local WalkwayRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.connection.WalkwayRoom", PerimeterRoom)

function WalkwayRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	if math.min(self:width(), self:height()) > 3 then
		Painter.fill(level, self, 1, Terrain.CHASM)
	end

	PerimeterRoom.paint(self, level)

	for _, r in self.neigbours do
		if Class.isA(r, J.BridgeRoom) or Class.isA(r, J.RingBridgeRoom) or Class.isA(r, J.WalkwayRoom) then
			local i = self:intersect(r)
			if i:width() ~= 0 then
				i.left += 1
				i.right -= 1
			else
				i.top += 1
				i.bottom -= 1
			end
			Painter.fill(level, i.left, i.top, i:width() + 1, i:height() + 1, Terrain.CHASM)
		end
	end
end

function WalkwayRoom:canMerge(_l: any, _other: any, _p: any, mergeTerrain: number): boolean
	return mergeTerrain == J.Terrain.CHASM
end

return WalkwayRoom
