-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/SuspiciousChestRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes; paint(). Checked against the compiled original by
-- tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local StandardRoom = J.StandardRoom
local SuspiciousChestRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.SuspiciousChestRoom", StandardRoom)

function SuspiciousChestRoom:minWidth(): number
	return math.max(5, StandardRoom.minWidth(self))
end

function SuspiciousChestRoom:minHeight(): number
	return math.max(5, StandardRoom.minHeight(self))
end

function SuspiciousChestRoom:paint(level: any)
	local Painter, Terrain, Random, f32 = J.Painter, J.Terrain, J.Random, J.Jm.f32
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	local i = level:findPrizeItem()

	if i == nil then
		i = Class.make(J.Gold):random()
	end

	local center = level:pointToCell(self:center())

	Painter.set(level, center, Terrain.PEDESTAL)

	local multiplier = J.MimicTooth.mimicChanceMultiplier()
	local mimicChance = f32(f32(1 / f32(3)) * multiplier)
	if Random.Float() < mimicChance then
		level.mobs:add(J.Mimic.spawnAt(center, i))
	else
		level:drop(i, center).type = J.Heap.Type.CHEST
	end
end

return SuspiciousChestRoom
