-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/features/Maze.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- boolean[][] is a JArray of JArrays, maze[x][y]. The five generate overloads are one function,
-- told apart by the arguments: generate(int width, int height) by a number, generate(boolean[][])
-- by an array, generate(Rect, int[] terrain, int width, int filledTerrainType) by the terrain,
-- and generate(Room) from generate(Rect) by the object's class, as every caller of the original
-- passes a room as a Room. generate(int, int) and generate(Rect) start from a maze with no filled
-- cell, where the search for a wall point never ends, in the original as here; nothing calls them.
-- allowDiagonals is the original's public static, a field of Maze.
-- Checked against the compiled original by tests/spec/level_core.spec.luau
-- (tools/oracle/LevelCoreOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local Maze = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.features.Maze")

Maze.EMPTY = false
Maze.FILLED = true

Maze.allowDiagonals = false

local function checkValidMove(maze: any, x: number, y: number, mov: any): boolean
	local sideX = 1 - math.abs(mov[0])
	local sideY = 1 - math.abs(mov[1])

	x += mov[0]
	y += mov[1]

	if x <= 0 or x >= maze.length - 1 or y <= 0 or y >= maze[0].length - 1 then
		return false
	elseif maze[x][y] or maze[x + sideX][y + sideY] or maze[x - sideX][y - sideY] then
		return false
	end

	x += mov[0]
	y += mov[1]

	if x <= 0 or x >= maze.length - 1 or y <= 0 or y >= maze[0].length - 1 then
		return false
	elseif maze[x][y] then
		return false
	elseif not Maze.allowDiagonals and (maze[x + sideX][y + sideY] or maze[x - sideX][y - sideY]) then
		return false
	end

	return true
end

local function decideDirection(maze: any, x: number, y: number): any
	local Random = J.Random

	--attempts to move up
	if
		Random.Int(4) == 0 --1 in 4 chance
		and checkValidMove(maze, x, y, JArray.of(0, -1))
	then
		return JArray.of(0, -1)
	end

	--attempts to move right
	if
		Random.Int(3) == 0 --1 in 3 chance
		and checkValidMove(maze, x, y, JArray.of(1, 0))
	then
		return JArray.of(1, 0)
	end

	--attempts to move down
	if
		Random.Int(2) == 0 --1 in 2 chance
		and checkValidMove(maze, x, y, JArray.of(0, 1))
	then
		return JArray.of(0, 1)
	end

	--attempts to move left
	if checkValidMove(maze, x, y, JArray.of(-1, 0)) then
		return JArray.of(-1, 0)
	end

	return nil
end

-- generate(boolean[][] maze)
local function generateMaze(maze: any): any
	local Random = J.Random
	local fails = 0
	local x, y, moves
	local mov
	while fails < 2500 do
		--find a random wall point
		repeat
			x = Random.Int(maze.length)
			y = Random.Int(maze[0].length)
		until maze[x][y]

		--decide on how we're going to move
		mov = decideDirection(maze, x, y)
		if mov == nil then
			fails += 1
		else
			fails = 0
			moves = 0
			repeat
				x += mov[0]
				y += mov[1]
				maze[x][y] = Maze.FILLED
				moves += 1
			until not (Random.Int(moves) == 0 and checkValidMove(maze, x, y, mov))
		end
	end

	return maze
end

-- generate(Room r), generate(Rect r), generate(Rect r, int[] terrain, int width,
-- int filledTerrainType), generate(int width, int height) and generate(boolean[][] maze)
function Maze.generate(r: any, terrain: any?, width: number?, filledTerrainType: number?): any
	if type(r) == "number" then
		-- generate(int width, int height)
		return generateMaze(JArray.new2(r, terrain :: any, false))
	elseif JArray.isArray(r) then
		return generateMaze(r)
	elseif terrain ~= nil then
		-- generate(Rect r, int[] terrain, int width, int filledTerrainType)
		local maze = JArray.new2(r:width(), r:height(), false)
		for x = 0, maze.length - 1 do
			for y = 0, maze[0].length - 1 do
				if terrain[x + r.left + (y + r.top) * (width :: number)] == filledTerrainType then
					maze[x][y] = Maze.FILLED
				end
			end
		end

		return generateMaze(maze)
	elseif Class.isA(r, J.Room) then
		-- generate(Room r)
		local maze = JArray.new2(r:width(), r:height(), false)

		for x = 0, maze.length - 1 do
			for y = 0, maze[0].length - 1 do
				if x == 0 or x == maze.length - 1 or y == 0 or y == maze[0].length - 1 then
					maze[x][y] = Maze.FILLED
				end
			end
		end

		--set spaces where there are doors
		for _, d in r.connected:values() do
			maze[d.x - r.left][d.y - r.top] = Maze.EMPTY
		end

		return generateMaze(maze)
	else
		-- generate(Rect r)
		return generateMaze(JArray.new2(r:width() + 1, r:height() + 1, false))
	end
end

return Maze
