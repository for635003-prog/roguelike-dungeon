-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/ArmoryRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint() and its prize. The private static `prizeCats` is a module local.
-- Checked against the compiled original by tests/spec/room_paint_special_b.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local SpecialRoom = J.SpecialRoom
local ArmoryRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.ArmoryRoom", SpecialRoom)

--only a max of 1 prize from each category can be dropped at a time
local prizeCats: any = nil

local function prize(_level: any): any
	local Random, Generator = J.Random, J.Generator
	local index = Random.chances(prizeCats)
	prizeCats[index] = 0
	if index == 0 then
		return Class.make(J.Bomb):random()
	elseif index == 1 then
		return Generator.randomWeapon()
	elseif index == 2 then
		return Generator.randomArmor()
	else
		return Generator.randomMissile()
	end
end

function ArmoryRoom:paint(level: any)
	local Painter, Terrain, Random, Point = J.Painter, J.Terrain, J.Random, J.Point
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local entrance = self:entrance()
	local statue = nil
	if entrance.x == left then
		statue = Class.make(Point, right - 1, if Random.Int(2) == 0 then top + 1 else bottom - 1)
	elseif entrance.x == right then
		statue = Class.make(Point, left + 1, if Random.Int(2) == 0 then top + 1 else bottom - 1)
	elseif entrance.y == top then
		statue = Class.make(Point, if Random.Int(2) == 0 then left + 1 else right - 1, bottom - 1)
	elseif entrance.y == bottom then
		statue = Class.make(Point, if Random.Int(2) == 0 then left + 1 else right - 1, top + 1)
	end
	if statue ~= nil then
		Painter.set(level, statue, Terrain.STATUE)
	end

	local n = Random.IntRange(2, 3)
	prizeCats = JArray.of(1, 1, 1, 1)
	for _ = 0, n - 1 do
		local pos
		repeat
			pos = level:pointToCell(self:random())
		until not (level.map[pos] ~= Terrain.EMPTY or level.heaps:get(pos) ~= nil)
		level:drop(prize(level), pos)
	end
	local cata = level:findPrizeItem(J.TrinketCatalyst)
	if cata ~= nil then
		local pos
		repeat
			pos = level:pointToCell(self:random())
		until not (level.map[pos] ~= Terrain.EMPTY or level.heaps:get(pos) ~= nil)
		level:drop(cata, pos)
	end

	entrance:set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, J.Dungeon.depth))
end

return ArmoryRoom
