-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/CrystalVaultRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: a fixed size, paint() and its prizes. The size is checked by
-- tests/spec/rooms.spec.luau, paint() by tests/spec/room_paint_special_b.spec.luau, against the
-- compiled original.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local CrystalVaultRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.CrystalVaultRoom", SpecialRoom)

function CrystalVaultRoom:init()
	SpecialRoom.init(self)
	local Category = J.Generator.Category
	self.prizeClasses = J.ArrayList.of(Category.WAND, Category.RING, Category.ARTIFACT) :: any
end

--fixed size to improve presentation and provide space for crystal mimics
function CrystalVaultRoom:minHeight(): number
	return 7
end

function CrystalVaultRoom:maxHeight(): number
	return 7
end

function CrystalVaultRoom:minWidth(): number
	return 7
end

function CrystalVaultRoom:maxWidth(): number
	return 7
end

-- private Item prize()
local function prize(self: any): any
	local cat = self.prizeClasses:removeAt(0)
	self.prizeClasses:add(cat)
	-- selene: allow(shadowing)
	local prize
	repeat
		prize = J.Generator.random(cat)
	until not (prize == nil or J.Challenges.isItemBlocked(prize))
	return prize
end

function CrystalVaultRoom:paint(level: any)
	local Painter, Terrain, Random, f32 = J.Painter, J.Terrain, J.Random, J.Jm.f32
	local Heap, PathFinder = J.Heap, J.PathFinder

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY_SP)
	Painter.fill(level, self, 2, Terrain.EMPTY)

	local c = level:pointToCell(self:center())

	Random.shuffleList(self.prizeClasses)

	local i1, i2
	i1 = prize(self)
	i2 = prize(self)

	local i1Pos, i2Pos
	local doorPos = level:pointToCell(self:entrance())
	repeat
		local neighbourIdx = Random.Int(PathFinder.CIRCLE8.length)
		i1Pos = c + PathFinder.CIRCLE8[neighbourIdx]
		i2Pos = c + PathFinder.CIRCLE8[(neighbourIdx + 4) % 8]
	until not (level:adjacent(i1Pos, doorPos) or level:adjacent(i2Pos, doorPos))

	level:drop(i1, i1Pos).type = Heap.Type.CRYSTAL_CHEST

	local altChance = f32(f32(1 / f32(10)) * J.RatSkull.exoticChanceMultiplier())
	if altChance > f32(0.1) then
		altChance = f32(f32(altChance + f32(0.1)) / 2) --rat skull is 1/2 as effective here
	end
	altChance = f32(altChance * J.MimicTooth.mimicChanceMultiplier()) --mimic tooth has full effectiveness

	if Random.Float() < altChance then
		level.mobs:add(J.Mimic.spawnAt(i2Pos, J.CrystalMimic, i2))
	else
		level:drop(i2, i2Pos).type = Heap.Type.CRYSTAL_CHEST
	end

	Painter.set(level, i1Pos, Terrain.PEDESTAL)
	Painter.set(level, i2Pos, Terrain.PEDESTAL)

	level:addItemToSpawn(Class.make(J.CrystalKey, J.Dungeon.depth))

	self:entrance():set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, J.Dungeon.depth))
end

return CrystalVaultRoom
