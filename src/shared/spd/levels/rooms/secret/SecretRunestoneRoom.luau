-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretRunestoneRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint() and its canPlace* rules. Checked against the compiled original by
-- tests/spec/room_paint_secret_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SecretRoom = J.SecretRoom
local SecretRunestoneRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretRunestoneRoom", SecretRoom)

function SecretRunestoneRoom:paint(level: any)
	local Painter, Terrain, Point, Generator = J.Painter, J.Terrain, J.Point, J.Generator
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local entrance = self:entrance()
	local center = self:center()

	if entrance.x == left or entrance.x == right then
		Painter.drawLine(
			level,
			Class.make(Point, center.x, top + 1),
			Class.make(Point, center.x, bottom - 1),
			Terrain.BOOKSHELF
		)
		if entrance.x == left then
			Painter.fill(level, center.x + 1, top + 1, right - center.x - 1, self:height() - 2, Terrain.EMPTY_SP)
		else
			Painter.fill(level, left + 1, top + 1, center.x - left - 1, self:height() - 2, Terrain.EMPTY_SP)
		end
	else
		Painter.drawLine(
			level,
			Class.make(Point, left + 1, center.y),
			Class.make(Point, right - 1, center.y),
			Terrain.BOOKSHELF
		)
		if entrance.y == top then
			Painter.fill(level, left + 1, center.y + 1, self:width() - 2, bottom - center.y - 1, Terrain.EMPTY_SP)
		else
			Painter.fill(level, left + 1, top + 1, self:width() - 2, center.y - top - 1, Terrain.EMPTY_SP)
		end
	end

	level:addItemToSpawn(Class.make(J.PotionOfLiquidFlame))

	local dropPos

	repeat
		dropPos = level:pointToCell(self:random())
	until not (level.map[dropPos] ~= Terrain.EMPTY)
	level:drop(Generator.randomUsingDefaults(Generator.Category.STONE), dropPos)

	repeat
		dropPos = level:pointToCell(self:random())
	until not (level.map[dropPos] ~= Terrain.EMPTY or level.heaps:get(dropPos) ~= nil)
	level:drop(Generator.randomUsingDefaults(Generator.Category.STONE), dropPos)

	repeat
		dropPos = level:pointToCell(self:random())
	until not (level.map[dropPos] ~= Terrain.EMPTY_SP)
	level:drop(Class.make(J.StoneOfEnchantment), dropPos)

	entrance:set(J.Room.Door.Type.HIDDEN)
end

function SecretRunestoneRoom:canPlaceWater(_p: any): boolean
	return false
end

function SecretRunestoneRoom:canPlaceGrass(_p: any): boolean
	return false
end

function SecretRunestoneRoom:canPlaceCharacter(p: any, l: any): boolean
	return SecretRoom.canPlaceCharacter(self, p, l) and l.map[l:pointToCell(p)] ~= J.Terrain.EMPTY_SP
end

return SecretRunestoneRoom
