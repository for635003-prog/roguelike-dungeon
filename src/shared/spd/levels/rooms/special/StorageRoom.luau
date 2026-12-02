-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/StorageRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint() and its prize. Checked against the compiled original by
-- tests/spec/room_paint_special_b.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local StorageRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.StorageRoom", SpecialRoom)

local function prize(level: any): any
	local Random = J.Random
	if Random.Int(3) ~= 0 then
		-- selene: allow(shadowing)
		local prize = level:findPrizeItem()
		if prize ~= nil then
			return prize
		end
	end

	local Generator = J.Generator
	local Category = Generator.Category
	return Generator.random(Random.oneOf(Category.POTION, Category.SCROLL, Category.FOOD, Category.GOLD))
end

function StorageRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY_SP)

	local honeyPot = Random.Int(2) == 0

	local n = Random.IntRange(3, 4)
	for _ = 0, n - 1 do
		local pos
		repeat
			pos = level:pointToCell(self:random())
		until not (level.map[pos] ~= Terrain.EMPTY_SP or level.heaps:get(pos) ~= nil)
		if honeyPot then
			level:drop(Class.make(J.Honeypot), pos)
			honeyPot = false
		else
			level:drop(prize(level), pos)
		end
	end

	self:entrance():set(J.Room.Door.Type.BARRICADE)
	level:addItemToSpawn(Class.make(J.PotionOfLiquidFlame))
end

return StorageRoom
