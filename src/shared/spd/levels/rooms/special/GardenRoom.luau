-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/GardenRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint() and where it plants. Checked against the compiled original by
-- tests/spec/room_paint_special_b.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local GardenRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.GardenRoom", SpecialRoom)

-- private int plantPos(Level level)
local function plantPos(self: any, level: any): number
	local pos
	repeat
		pos = level:pointToCell(self:random())
	until not (level.plants:get(pos) ~= nil)
	return pos
end

function GardenRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.HIGH_GRASS)
	Painter.fill(level, self, 2, Terrain.GRASS)

	self:entrance():set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, J.Dungeon.depth))

	local bushes = Random.Int(3)
	if bushes == 0 then
		level:plant(Class.make(J.Sungrass.Seed), plantPos(self, level))
	elseif bushes == 1 then
		level:plant(Class.make(J.BlandfruitBush.Seed), plantPos(self, level))
	elseif Random.Int(5) == 0 then
		level:plant(Class.make(J.Sungrass.Seed), plantPos(self, level))
		level:plant(Class.make(J.BlandfruitBush.Seed), plantPos(self, level))
	end

	local Foliage = J.Foliage
	local light = level.blobs:get(Foliage)
	if light == nil then
		light = Class.make(Foliage)
	end
	for i = self.top + 1, self.bottom - 1 do
		for j = self.left + 1, self.right - 1 do
			light:seed_(level, j + level:width() * i, 1)
		end
	end
	level.blobs:put(Foliage, light)
end

return GardenRoom
