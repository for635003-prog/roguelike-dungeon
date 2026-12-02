-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretGardenRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class; the private plantPos is a local. Checked against the compiled original by
-- tests/spec/room_paint_secret_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SecretRoom = J.SecretRoom
local SecretGardenRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretGardenRoom", SecretRoom)

-- private int plantPos(Level level)
local function plantPos(self: any, level: any): number
	local pos
	repeat
		pos = level:pointToCell(self:random())
	until not (level.plants:get(pos) ~= nil)
	return pos
end

function SecretGardenRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	local WandOfRegrowth = J.WandOfRegrowth

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.GRASS)

	local grass = J.Patch.generate(self:width() - 2, self:height() - 2, 0.5, 0, true)
	for i = self.top + 1, self.bottom - 1 do
		for j = self.left + 1, self.right - 1 do
			if grass[self:xyToPatchCoords(j, i)] then
				level.map[i * level:width() + j] = Terrain.HIGH_GRASS
			end
		end
	end

	self:entrance():set(J.Room.Door.Type.HIDDEN)

	level:plant(Class.make(J.Starflower.Seed), plantPos(self, level))
	level:plant(Class.make(WandOfRegrowth.Seedpod.Seed), plantPos(self, level))
	level:plant(Class.make(WandOfRegrowth.Dewcatcher.Seed), plantPos(self, level))

	if Random.Int(2) == 0 then
		level:plant(Class.make(WandOfRegrowth.Seedpod.Seed), plantPos(self, level))
	else
		level:plant(Class.make(WandOfRegrowth.Dewcatcher.Seed), plantPos(self, level))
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

function SecretGardenRoom:xyToPatchCoords(x: number, y: number): number
	return (x - self.left - 1) + ((y - self.top - 1) * (self:width() - 2))
end

return SecretGardenRoom
