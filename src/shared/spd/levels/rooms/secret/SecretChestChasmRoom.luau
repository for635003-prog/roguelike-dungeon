-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretChestChasmRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: sizes (so that it always takes 2 levitation potions) and paint(). Checked against the compiled original by tests/spec/rooms.spec.luau (sizes) and
-- tests/spec/room_paint_secret_boss.spec.luau (paint).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SecretRoom = J.SecretRoom
local SecretChestChasmRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretChestChasmRoom", SecretRoom)

--width and height are controlled here so that this room always requires 2 levitation potions

function SecretChestChasmRoom:minWidth(): number
	return 8
end

function SecretChestChasmRoom:maxWidth(): number
	return 9
end

function SecretChestChasmRoom:minHeight(): number
	return 8
end

function SecretChestChasmRoom:maxHeight(): number
	return 9
end

function SecretChestChasmRoom:paint(level: any)
	local Painter, Terrain, Generator, Point = J.Painter, J.Terrain, J.Generator, J.Point
	local LOCKED_CHEST = J.Heap.Type.LOCKED_CHEST
	local depth = J.Dungeon.depth

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.CHASM)

	local chests = 0

	local p = Class.make(Point, self.left + 3, self.top + 3)
	Painter.set(level, p, Terrain.EMPTY_SP)
	level:drop(Generator.randomUsingDefaults(), level:pointToCell(p)).type = LOCKED_CHEST
	if level.heaps:get(level:pointToCell(p)) ~= nil then
		chests += 1
	end

	p.x = self.right - 3
	Painter.set(level, p, Terrain.EMPTY_SP)
	level:drop(Generator.randomUsingDefaults(), level:pointToCell(p)).type = LOCKED_CHEST
	if level.heaps:get(level:pointToCell(p)) ~= nil then
		chests += 1
	end

	p.y = self.bottom - 3
	Painter.set(level, p, Terrain.EMPTY_SP)
	level:drop(Generator.randomUsingDefaults(), level:pointToCell(p)).type = LOCKED_CHEST
	if level.heaps:get(level:pointToCell(p)) ~= nil then
		chests += 1
	end

	p.x = self.left + 3
	Painter.set(level, p, Terrain.EMPTY_SP)
	level:drop(Generator.randomUsingDefaults(), level:pointToCell(p)).type = LOCKED_CHEST
	if level.heaps:get(level:pointToCell(p)) ~= nil then
		chests += 1
	end

	p = Class.make(Point, self.left + 1, self.top + 1)
	Painter.set(level, p, Terrain.EMPTY_SP)
	if chests > 0 then
		level:drop(Class.make(J.GoldenKey, depth), level:pointToCell(p))
		chests -= 1
	end

	p.x = self.right - 1
	Painter.set(level, p, Terrain.EMPTY_SP)
	if chests > 0 then
		level:drop(Class.make(J.GoldenKey, depth), level:pointToCell(p))
		chests -= 1
	end

	p.y = self.bottom - 1
	Painter.set(level, p, Terrain.EMPTY_SP)
	if chests > 0 then
		level:drop(Class.make(J.GoldenKey, depth), level:pointToCell(p))
		chests -= 1
	end

	p.x = self.left + 1
	Painter.set(level, p, Terrain.EMPTY_SP)
	if chests > 0 then
		level:drop(Class.make(J.GoldenKey, depth), level:pointToCell(p))
		chests -= 1
	end

	level:addItemToSpawn(Class.make(J.PotionOfLevitation))

	self:entrance():set(J.Room.Door.Type.HIDDEN)
end

return SecretChestChasmRoom
