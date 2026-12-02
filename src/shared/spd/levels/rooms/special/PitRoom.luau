-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/PitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: sizes, paint(), its prizes and the canPlace* rules. The sizes are checked by
-- tests/spec/rooms.spec.luau, the rest by tests/spec/room_paint_special_b.spec.luau, against the
-- compiled original.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local PitRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.PitRoom", SpecialRoom)

--increase min size slightly to prevent tiny 3x3 wraith fights
function PitRoom:minWidth(): number
	return 6
end

function PitRoom:minHeight(): number
	return 6
end

--reduce max size to ensure well is visible in normal circumstances
function PitRoom:maxWidth(): number
	return 9
end

function PitRoom:maxHeight(): number
	return 9
end

local function prize(_level: any): any
	local Generator = J.Generator
	local Category = Generator.Category
	return Generator.random(J.Random.oneOf(Category.POTION, Category.SCROLL, Category.FOOD, Category.GOLD))
end

function PitRoom:paint(level: any)
	local Painter, Terrain, Random, Point = J.Painter, J.Terrain, J.Random, J.Point
	local Generator, Heap = J.Generator, J.Heap
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local entrance = self:entrance()
	entrance:set(J.Room.Door.Type.CRYSTAL)

	local well = nil
	if entrance.x == left then
		well = Class.make(Point, right - 1, if Random.Int(2) == 0 then top + 1 else bottom - 1)
	elseif entrance.x == right then
		well = Class.make(Point, left + 1, if Random.Int(2) == 0 then top + 1 else bottom - 1)
	elseif entrance.y == top then
		well = Class.make(Point, if Random.Int(2) == 0 then left + 1 else right - 1, bottom - 1)
	elseif entrance.y == bottom then
		well = Class.make(Point, if Random.Int(2) == 0 then left + 1 else right - 1, top + 1)
	end
	Painter.set(level, well, Terrain.EMPTY_WELL)

	local remains = level:pointToCell(self:center())

	local mainLoot = nil
	repeat
		local roll = Random.Int(3)
		if roll == 0 then
			mainLoot = Generator.random(Generator.Category.RING)
		elseif roll == 1 then
			mainLoot = Generator.random(Generator.Category.ARTIFACT)
		elseif roll == 2 then
			local Category = Generator.Category
			mainLoot = Generator.random(
				Random.oneOf(Category.WEAPON, Category.WEAPON, Category.MISSILE, Category.ARMOR, Category.ARMOR)
			)
		end
	until not (mainLoot == nil or J.Challenges.isItemBlocked(mainLoot))
	level:drop(mainLoot, remains):setHauntedIfCursed().type = Heap.Type.SKELETON

	local n = Random.IntRange(1, 2)
	for _ = 0, n - 1 do
		level:drop(prize(level), remains):setHauntedIfCursed()
	end

	level:drop(Class.make(J.CrystalKey, J.Dungeon.depth), remains)
end

function PitRoom:canPlaceTrap(_p: any): boolean
	--the player is already weak after landing, and will likely need to kite the ghost.
	--having traps here just seems unfair
	return false
end

function PitRoom:canPlaceGrass(_p: any): boolean
	return false --We want the player to be able to see the well through the door
end

return PitRoom
