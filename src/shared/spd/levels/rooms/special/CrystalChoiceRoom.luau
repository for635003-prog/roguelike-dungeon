-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/CrystalChoiceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes and paint(). The sizes are checked by tests/spec/rooms.spec.luau,
-- paint() by tests/spec/room_paint_special_b.spec.luau, against the compiled original.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local CrystalChoiceRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.CrystalChoiceRoom", SpecialRoom)

function CrystalChoiceRoom:minWidth(): number
	return 7
end

function CrystalChoiceRoom:minHeight(): number
	return 7
end

function CrystalChoiceRoom:paint(level: any)
	local Painter, Terrain, Random, Point = J.Painter, J.Terrain, J.Random, J.Point
	local Generator, Dungeon = J.Generator, J.Dungeon
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)

	local entrance = self:entrance()

	local entry = Class.make(J.EmptyRoom)
	local room1 = Class.make(J.EmptyRoom)
	local room2 = Class.make(J.EmptyRoom)

	if entrance.x == left then
		entry:set(left + 1, top + 1, left + 2, bottom - 1)

		room1:set(entry.right + 2, top + 1, right - 1, self:center().y - 1)
		room2:set(entry.right + 2, room1.bottom + 2, right - 1, bottom - 1)

		Painter.set(
			level,
			Class.make(Point, entry.right + 1, (room1.top + room1.bottom + 1) // 2),
			Terrain.CRYSTAL_DOOR
		)
		Painter.set(level, Class.make(Point, entry.right + 1, (room2.top + room2.bottom) // 2), Terrain.CRYSTAL_DOOR)
	elseif entrance.y == top then
		entry:set(left + 1, top + 1, right - 1, top + 2)

		room1:set(left + 1, entry.bottom + 2, self:center().x - 1, bottom - 1)
		room2:set(room1.right + 2, entry.bottom + 2, right - 1, bottom - 1)

		Painter.set(
			level,
			Class.make(Point, (room1.left + room1.right + 1) // 2, entry.bottom + 1),
			Terrain.CRYSTAL_DOOR
		)
		Painter.set(level, Class.make(Point, (room2.left + room2.right) // 2, entry.bottom + 1), Terrain.CRYSTAL_DOOR)
	elseif entrance.x == right then
		entry:set(right - 2, top + 1, right - 1, bottom - 1)
		Painter.drawLine(
			level,
			Class.make(Point, right - 1, top + 1),
			Class.make(Point, right - 1, bottom - 1),
			Terrain.EMPTY
		)

		room1:set(left + 1, top + 1, entry.left - 2, self:center().y - 1)
		room2:set(left + 1, room1.bottom + 2, entry.left - 2, bottom - 1)

		Painter.set(level, Class.make(Point, entry.left - 1, (room1.top + room1.bottom + 1) // 2), Terrain.CRYSTAL_DOOR)
		Painter.set(level, Class.make(Point, entry.left - 1, (room2.top + room2.bottom) // 2), Terrain.CRYSTAL_DOOR)
	elseif entrance.y == bottom then
		entry:set(left + 1, bottom - 2, right - 1, bottom - 1)

		room1:set(left + 1, top + 1, self:center().x - 1, entry.top - 2)
		room2:set(room1.right + 2, top + 1, right - 1, entry.top - 2)

		Painter.set(level, Class.make(Point, (room1.left + room1.right + 1) // 2, entry.top - 1), Terrain.CRYSTAL_DOOR)
		Painter.set(level, Class.make(Point, (room2.left + room2.right) // 2, entry.top - 1), Terrain.CRYSTAL_DOOR)
	end

	Painter.fill(level, entry, Terrain.EMPTY)
	Painter.fill(level, room1, Terrain.EMPTY_SP)
	Painter.fill(level, room2, Terrain.EMPTY_SP)

	if Random.Int(2) == 0 then
		local tmp = room1
		room1 = room2
		room2 = tmp
	end

	local n = Random.NormalIntRange(3, 4)
	for _ = 0, n - 1 do
		local reward = Generator.random(Random.oneOf(Generator.Category.POTION, Generator.Category.SCROLL))
		local pos
		repeat
			if room1:square() >= 16 then
				pos = level:pointToCell(room1:random(1))
			else
				pos = level:pointToCell(room1:random(0))
			end
		until not (level.heaps:get(pos) ~= nil)
		level:drop(reward, pos)
	end

	local hidden =
		Generator.random(Random.oneOf(Generator.Category.WAND, Generator.Category.RING, Generator.Category.ARTIFACT))
	local chest = level:drop(hidden, level:pointToCell(room2:center()))
	chest.type = J.Heap.Type.CHEST
	--opening the chest is optional, so it doesn't count for exploration bonus
	chest.autoExplored = true

	level:addItemToSpawn(Class.make(J.CrystalKey, Dungeon.depth))

	self:entrance():set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, Dungeon.depth))
end

return CrystalChoiceRoom
