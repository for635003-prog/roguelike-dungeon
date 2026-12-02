-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/PoolRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, paint() and its prize. The sizes are checked by
-- tests/spec/rooms.spec.luau, paint() by tests/spec/room_paint_special_b.spec.luau, against the
-- compiled original.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local PoolRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.PoolRoom", SpecialRoom)

local NPIRANHAS = 3

function PoolRoom:minWidth(): number
	return 6
end

function PoolRoom:minHeight(): number
	return 6
end

local function prize(level: any): any
	local Random, Generator, Dungeon = J.Random, J.Generator, J.Dungeon

	-- selene: allow(shadowing)
	local prize
	--33% chance for prize item
	if Random.Int(3) == 0 then
		prize = level:findPrizeItem()
		if prize ~= nil then
			return prize
		end
	end

	--1 floor set higher in probability, never cursed
	local roll = Random.Int(5)
	if roll == 2 then
		prize = Generator.randomMissile(Dungeon.depth // 5 + 1)
		if prize:hasCurseEnchant() then
			prize:enchant(nil)
		end
	elseif roll == 3 or roll == 4 then
		prize = Generator.randomArmor(Dungeon.depth // 5 + 1)
		if prize:hasCurseGlyph() then
			prize:inscribe(nil)
		end
	else
		prize = Generator.randomWeapon(Dungeon.depth // 5 + 1)
		if prize:hasCurseEnchant() then
			prize:enchant(nil)
		end
	end
	prize.cursed = false
	prize.cursedKnown = true

	--33% chance for an extra update.
	if Random.Int(3) == 0 then
		prize:upgrade()
	end

	return prize
end

function PoolRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.WATER)

	local door = self:entrance()
	door:set(J.Room.Door.Type.REGULAR)

	local x = -1
	local y = -1
	if door.x == left then
		x = right - 1
		y = top + self:height() // 2
		Painter.fill(level, left + 1, top + 1, 1, self:height() - 2, Terrain.EMPTY_SP)
	elseif door.x == right then
		x = left + 1
		y = top + self:height() // 2
		Painter.fill(level, right - 1, top + 1, 1, self:height() - 2, Terrain.EMPTY_SP)
	elseif door.y == top then
		x = left + self:width() // 2
		y = bottom - 1
		Painter.fill(level, left + 1, top + 1, self:width() - 2, 1, Terrain.EMPTY_SP)
	elseif door.y == bottom then
		x = left + self:width() // 2
		y = top + 1
		Painter.fill(level, left + 1, bottom - 1, self:width() - 2, 1, Terrain.EMPTY_SP)
	end

	local pos = x + y * level:width()
	level:drop(prize(level), pos).type = J.Heap.Type.CHEST
	Painter.set(level, pos, Terrain.PEDESTAL)

	level:addItemToSpawn(Class.make(J.PotionOfInvisibility))

	for _ = 0, NPIRANHAS - 1 do
		local piranha = J.Piranha.random()
		repeat
			piranha.pos = level:pointToCell(self:random())
		until not (level.map[piranha.pos] ~= Terrain.WATER or level:findMob(piranha.pos) ~= nil)
		level.mobs:add(piranha)
	end
end

return PoolRoom
