-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/connection/MazeConnectionRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- paint(), and the builders' connection limit. Checked against the compiled original by
-- tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ConnectionRoom = J.ConnectionRoom
local MazeConnectionRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.connection.MazeConnectionRoom", ConnectionRoom)

function MazeConnectionRoom:maxConnections(_direction: number): number
	return 2
end

function MazeConnectionRoom:paint(level: any)
	local Painter, Terrain, Maze = J.Painter, J.Terrain, J.Maze
	Painter.fill(level, self, 1, Terrain.EMPTY)

	--true = space, false = wall
	Maze.allowDiagonals = false
	local maze = Maze.generate(self)

	--if we're a small maze, ensure we generated a pattern with a filled center
	-- this increases the likelihood of things looking mazey
	while
		self:width() >= 5
		and self:height() >= 5
		and (self:width() <= 7 or self:height() <= 7)
		and maze[self:width() // 2][self:height() // 2] == Maze.EMPTY
	do
		maze = Maze.generate(self)
	end

	Painter.fill(level, self, 1, Terrain.EMPTY)
	for x = 0, maze.length - 1 do
		for y = 0, maze[0].length - 1 do
			if maze[x][y] == Maze.FILLED then
				Painter.fill(level, x + self.left, y + self.top, 1, 1, Terrain.WALL)
			end
		end
	end

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.HIDDEN)
	end
end

return MazeConnectionRoom
