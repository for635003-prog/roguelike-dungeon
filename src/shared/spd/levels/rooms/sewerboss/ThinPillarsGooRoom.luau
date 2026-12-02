-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/sewerboss/ThinPillarsGooRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by
-- tests/spec/room_paint_secret_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local GooBossRoom = J.GooBossRoom
local ThinPillarsGooRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.ThinPillarsGooRoom", GooBossRoom)

function ThinPillarsGooRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local width, height = self:width(), self:height()

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.WATER)

	local pillarW = (if width == 14 then 4 else 2) + width % 2
	local pillarH = (if height == 14 then 4 else 2) + height % 2

	if height < 12 then
		Painter.fill(level, left + (width - pillarW) // 2, top + 2, pillarW, 1, Terrain.WALL)
		Painter.fill(level, left + (width - pillarW) // 2, bottom - 2, pillarW, 1, Terrain.WALL)
	else
		Painter.fill(level, left + (width - pillarW) // 2, top + 3, pillarW, 1, Terrain.WALL)
		Painter.fill(level, left + (width - pillarW) // 2, bottom - 3, pillarW, 1, Terrain.WALL)
	end

	if width < 12 then
		Painter.fill(level, left + 2, top + (height - pillarH) // 2, 1, pillarH, Terrain.WALL)
		Painter.fill(level, right - 2, top + (height - pillarH) // 2, 1, pillarH, Terrain.WALL)
	else
		Painter.fill(level, left + 3, top + (height - pillarH) // 2, 1, pillarH, Terrain.WALL)
		Painter.fill(level, right - 3, top + (height - pillarH) // 2, 1, pillarH, Terrain.WALL)
	end

	J.PerimeterRoom.fillPerimiterPaths(level, self, Terrain.EMPTY_SP)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	self:setupGooNest(level)

	local boss = Class.make(J.Goo)
	boss.pos = level:pointToCell(self:center())
	level.mobs:add(boss)
end

return ThinPillarsGooRoom
