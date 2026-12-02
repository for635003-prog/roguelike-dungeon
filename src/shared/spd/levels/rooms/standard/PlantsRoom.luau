-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/PlantsRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes and size categories; paint(), its merge rule and the
-- item and character rules over its plants. Checked against the compiled original by
-- tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local PlantsRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.PlantsRoom", StandardRoom)

function PlantsRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 5)
end

function PlantsRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 5)
end

function PlantsRoom:sizeCatProbs(): any
	return JArray.of(3, 1, 0)
end

function PlantsRoom:merge(l: any, other: any, merge: any, mergeTerrain: number)
	local Terrain = J.Terrain
	if mergeTerrain == Terrain.EMPTY and (Class.isA(other, PlantsRoom) or Class.isA(other, J.GrassyGraveRoom)) then
		StandardRoom.merge(self, l, other, merge, Terrain.GRASS)
	else
		StandardRoom.merge(self, l, other, merge, mergeTerrain)
	end
end

local function randomSeed(): any
	local result
	repeat
		result = J.Generator.randomUsingDefaults(J.Generator.Category.SEED)
	until not Class.isA(result, J.Firebloom.Seed)
	return result
end

function PlantsRoom:paint(level: any)
	local Painter, Terrain, Random, Point = J.Painter, J.Terrain, J.Random, J.Point
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.GRASS)
	Painter.fill(level, self, 2, Terrain.HIGH_GRASS)

	if math.min(self:width(), self:height()) >= 7 then
		Painter.fill(level, self, 3, Terrain.GRASS)
	end

	local center = self:center()
	local function at(x: number, y: number): number
		return level:pointToCell(Class.make(Point, x, y))
	end

	--place at least 2 plants for rooms with at least 9 in one dimensions
	if math.max(self:width(), self:height()) >= 9 then
		--place 4 plants for very large rooms
		if math.min(self:width(), self:height()) >= 11 then
			Painter.drawLine(
				level,
				Class.make(Point, self.left + 2, center.y),
				Class.make(Point, self.right - 2, center.y),
				Terrain.HIGH_GRASS
			)
			Painter.drawLine(
				level,
				Class.make(Point, center.x, self.top + 2),
				Class.make(Point, center.x, self.bottom - 2),
				Terrain.HIGH_GRASS
			)
			level:plant(randomSeed(), at(center.x - 1, center.y - 1))
			level:plant(randomSeed(), at(center.x + 1, center.y - 1))
			level:plant(randomSeed(), at(center.x - 1, center.y + 1))
			level:plant(randomSeed(), at(center.x + 1, center.y + 1))

		--place 2 plants otherwise
		--left/right
		elseif self:width() > self:height() or (self:width() == self:height() and Random.Int(2) == 0) then
			Painter.drawLine(
				level,
				Class.make(Point, center.x, self.top + 2),
				Class.make(Point, center.x, self.bottom - 2),
				Terrain.HIGH_GRASS
			)
			level:plant(randomSeed(), at(center.x - 1, center.y))
			level:plant(randomSeed(), at(center.x + 1, center.y))

		--top/bottom
		else
			Painter.drawLine(
				level,
				Class.make(Point, self.left + 2, center.y),
				Class.make(Point, self.right - 2, center.y),
				Terrain.HIGH_GRASS
			)
			level:plant(randomSeed(), at(center.x, center.y - 1))
			level:plant(randomSeed(), at(center.x, center.y + 1))
		end

	--place just one plant for smaller sized rooms
	else
		level:plant(randomSeed(), level:pointToCell(center))
	end

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end
end

function PlantsRoom:canPlaceItem(p: any, l: any): boolean
	return StandardRoom.canPlaceItem(self, p, l) and l.plants:get(l:pointToCell(p)) == nil
end

function PlantsRoom:canPlaceCharacter(p: any, l: any): boolean
	return StandardRoom.canPlaceCharacter(self, p, l) and l.plants:get(l:pointToCell(p)) == nil
end

return PlantsRoom
