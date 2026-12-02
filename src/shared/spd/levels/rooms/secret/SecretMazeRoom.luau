-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretMazeRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: sizes and paint(). Checked against the compiled original by
-- tests/spec/rooms.spec.luau (sizes) and tests/spec/room_paint_secret_boss.spec.luau (paint).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local SecretRoom = J.SecretRoom
local SecretMazeRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretMazeRoom", SecretRoom)

function SecretMazeRoom:minWidth(): number
	return 14
end

function SecretMazeRoom:maxWidth(): number
	return 18
end

function SecretMazeRoom:minHeight(): number
	return 14
end

function SecretMazeRoom:maxHeight(): number
	return 18
end

function SecretMazeRoom:paint(level: any)
	local Painter, Terrain, Maze, PathFinder, Random, Generator =
		J.Painter, J.Terrain, J.Maze, J.PathFinder, J.Random, J.Generator
	local left, top = self.left, self.top
	local width = self:width()

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	--true = space, false = wall
	Maze.allowDiagonals = false
	local maze = Maze.generate(self)
	local passable = JArray.new(width * self:height(), false)

	Painter.fill(level, self, 1, Terrain.EMPTY)
	for x = 0, maze.length - 1 do
		for y = 0, maze[0].length - 1 do
			if maze[x][y] == Maze.FILLED then
				Painter.fill(level, x + left, y + top, 1, 1, Terrain.WALL)
			end
			passable[x + width * y] = maze[x][y] == Maze.EMPTY
		end
	end

	PathFinder.setMapSize(width, self:height())
	local entrance = self:entrance()
	local entrancePos = (entrance.x - left) + width * (entrance.y - top)

	PathFinder.buildDistanceMap(entrancePos, passable)

	local bestDist = 0
	local bestDistP = Class.make(J.Point)
	local distance = PathFinder.distance
	for i = 0, distance.length - 1 do
		if distance[i] ~= Jm.INT_MAX and distance[i] > bestDist then
			bestDist = distance[i]
			bestDistP.x = (i % width) + left
			bestDistP.y = (i // width) + top
		end
	end

	local prize
	--1 floor set higher in probability, never cursed
	--1 floor set higher in probability, never cursed
	if Random.Int(2) == 0 then
		prize = Generator.randomWeapon((J.Dungeon.depth // 5) + 1, true)
		if prize:hasCurseEnchant() then
			prize:enchant(nil)
		end
	else
		prize = Generator.randomArmor((J.Dungeon.depth // 5) + 1)
		if prize:hasCurseGlyph() then
			prize:inscribe(nil)
		end
	end
	prize.cursed = false
	prize.cursedKnown = true

	--33% chance for an extra update.
	if Random.Int(3) == 0 then
		prize:upgrade()
	end

	level:drop(prize, level:pointToCell(bestDistP)).type = J.Heap.Type.CHEST

	PathFinder.setMapSize(level:width(), level:height())

	self:entrance():set(J.Room.Door.Type.HIDDEN)
end

return SecretMazeRoom
