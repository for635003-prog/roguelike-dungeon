-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/TreasuryRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint(). Checked against the compiled original by
-- tests/spec/room_paint_special_b.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local TreasuryRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.TreasuryRoom", SpecialRoom)

function TreasuryRoom:paint(level: any)
	local Painter, Terrain, Random, f32 = J.Painter, J.Terrain, J.Random, J.Jm.f32
	local Heap, Dungeon = J.Heap, J.Dungeon

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	Painter.set(level, self:center(), Terrain.STATUE)

	local heapType = if Random.Int(2) == 0 then Heap.Type.CHEST else Heap.Type.HEAP

	local n = Random.IntRange(2, 3)
	local mimicChance = f32(f32(1 / f32(5)) * J.MimicTooth.mimicChanceMultiplier())
	for _ = 0, n - 1 do
		local item = level:findPrizeItem(J.TrinketCatalyst)
		if item == nil then
			item = Class.make(J.Gold):random()
		end
		local pos
		repeat
			pos = level:pointToCell(self:random())
		until not (level.map[pos] ~= Terrain.EMPTY or level.heaps:get(pos) ~= nil or level:findMob(pos) ~= nil)
		if heapType == Heap.Type.CHEST and Dungeon.depth > 1 and Random.Float() < mimicChance then
			level.mobs:add(J.Mimic.spawnAt(pos, item))
		else
			level:drop(item, pos).type = heapType
		end
	end

	if heapType == Heap.Type.HEAP then
		for _ = 0, 5 do
			local pos
			repeat
				pos = level:pointToCell(self:random())
			until not (level.map[pos] ~= Terrain.EMPTY)
			level:drop(Class.make(J.Gold, Random.IntRange(5, 12)), pos)
		end
	end

	self:entrance():set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, Dungeon.depth))
end

return TreasuryRoom
