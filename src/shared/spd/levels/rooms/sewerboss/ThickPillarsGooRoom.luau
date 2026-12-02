-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/sewerboss/ThickPillarsGooRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by
-- tests/spec/room_paint_secret_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local GooBossRoom = J.GooBossRoom
local ThickPillarsGooRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.ThickPillarsGooRoom", GooBossRoom)

function ThickPillarsGooRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.WATER)

	local pillarW = (self:width() - 8) // 2
	local pillarH = (self:height() - 8) // 2

	Painter.fill(level, left + 2, top + 2, pillarW + 1, pillarH + 1, Terrain.WALL)
	Painter.fill(level, left + 2, bottom - 2 - pillarH, pillarW + 1, pillarH + 1, Terrain.WALL)
	Painter.fill(level, right - 2 - pillarW, top + 2, pillarW + 1, pillarH + 1, Terrain.WALL)
	Painter.fill(level, right - 2 - pillarW, bottom - 2 - pillarH, pillarW + 1, pillarH + 1, Terrain.WALL)

	J.PerimeterRoom.fillPerimiterPaths(level, self, Terrain.EMPTY_SP)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	self:setupGooNest(level)

	local boss = Class.make(J.Goo)
	boss.pos = level:pointToCell(self:center())
	level.mobs:add(boss)
end

return ThickPillarsGooRoom
