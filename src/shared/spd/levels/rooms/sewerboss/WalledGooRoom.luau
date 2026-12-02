-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/sewerboss/WalledGooRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint() and its canPlaceWater rule. Checked against the compiled original by
-- tests/spec/room_paint_secret_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local GooBossRoom = J.GooBossRoom
local WalledGooRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.WalledGooRoom", GooBossRoom)

function WalledGooRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local width, height = self:width(), self:height()

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY_SP)
	Painter.fill(level, self, 2, Terrain.EMPTY)

	local pillarW = (width - 6) // 2
	local pillarH = (height - 6) // 2

	Painter.fill(level, left + 2, top + 2, pillarW, 1, Terrain.WALL)
	Painter.fill(level, left + 2, top + 2, 1, pillarH, Terrain.WALL)

	Painter.fill(level, left + 2, bottom - 2, pillarW, 1, Terrain.WALL)
	Painter.fill(level, left + 2, bottom - 1 - pillarH, 1, pillarH, Terrain.WALL)

	Painter.fill(level, right - 1 - pillarW, top + 2, pillarW, 1, Terrain.WALL)
	Painter.fill(level, right - 2, top + 2, 1, pillarH, Terrain.WALL)

	Painter.fill(level, right - 1 - pillarW, bottom - 2, pillarW, 1, Terrain.WALL)
	Painter.fill(level, right - 2, bottom - 1 - pillarH, 1, pillarH, Terrain.WALL)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	Painter.fill(level, left + width // 2 - 1, top + height // 2 - 2, 2 + width % 2, 4 + height % 2, Terrain.WATER)
	Painter.fill(level, left + width // 2 - 2, top + height // 2 - 1, 4 + width % 2, 2 + height % 2, Terrain.WATER)

	self:setupGooNest(level)

	local boss = Class.make(J.Goo)
	boss.pos = level:pointToCell(self:center())
	level.mobs:add(boss)
end

function WalledGooRoom:canPlaceWater(_p: any): boolean
	return false
end

return WalledGooRoom
