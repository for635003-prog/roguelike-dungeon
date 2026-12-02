-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/AquariumRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes and size categories; paint() with its piranhas and the
-- item and character rules it sets. Checked against the compiled original by
-- tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local AquariumRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.AquariumRoom", StandardRoom)

function AquariumRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 7)
end

function AquariumRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 7)
end

function AquariumRoom:sizeCatProbs(): any
	return JArray.of(3, 1, 0)
end

function AquariumRoom:canPlaceItem(p: any, l: any): boolean
	return StandardRoom.canPlaceItem(self, p, l) and l.map[l:pointToCell(p)] ~= J.Terrain.WATER
end

function AquariumRoom:canPlaceCharacter(p: any, l: any): boolean
	return StandardRoom.canPlaceCharacter(self, p, l) and l.map[l:pointToCell(p)] ~= J.Terrain.WATER
end

function AquariumRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)
	Painter.fill(level, self, 2, Terrain.EMPTY_SP)
	Painter.fill(level, self, 3, Terrain.WATER)

	local minDim = math.min(self:width(), self:height())
	local numFish = (minDim - 4) // 3 --1-3 fish, depending on room size

	for _ = 0, numFish - 1 do
		local piranha = J.Piranha.random()
		repeat
			piranha.pos = level:pointToCell(self:random(3))
		until not (level.map[piranha.pos] ~= Terrain.WATER or level:findMob(piranha.pos) ~= nil)
		level.mobs:add(piranha)
	end

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end
end

return AquariumRoom
