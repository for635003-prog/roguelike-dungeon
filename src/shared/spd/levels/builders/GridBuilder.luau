-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/builders/GridBuilder.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The private getIdx(Point) and getIdx(int, int) are the locals getIdxPoint and
-- getIdx. Float arithmetic is rounded to float32 where the original's is; the distance is double
-- (Math.sqrt, Math.pow) cast to float. Checked against the compiled original by
-- tests/spec/builders.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local abs, max, min, sqrt, fmod = math.abs, math.max, math.min, math.sqrt, math.fmod

local Builder = J.Builder
local GridBuilder = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.builders.GridBuilder", Builder)

--a builder with static room sizes aligned to a grid
--placement of rooms is largely random, but with size limits to ensure compactness

--TODO this shouldn't be static, could be a parameter
GridBuilder.ROOM_SIZE = 11

-- private int getIdx(Point p): never called in the original
local function getIdxPoint(p: any): number
	return p.x + 1000 * p.y + 100
end
local _ = getIdxPoint

-- private int getIdx(int x, int y)
local function getIdx(x: number, y: number): number
	return (x + 100) + 1000 * (y + 100)
end

function GridBuilder:init()
	--each adjacency is processed twice, so this gives a ~80% chance to connect two adjacent rooms
	self.extraConnectionChance = f32(0.55)
end

-- the room's size as Java's chain of forceSize calls decides it: cellWidth, cellHeight
local function forceGridSize(r: any, ROOM_SIZE: number): (number, number)
	--TODO this works on rigid multiples atm, would be nicer to buffer rooms that don't work on that
	if not r:forceSize(ROOM_SIZE, ROOM_SIZE) then
		--TODO tries larger width first, perhaps randomize that?
		if not r:forceSize(2 * ROOM_SIZE - 1, 2 * ROOM_SIZE - 1) then
			if not r:forceSize(ROOM_SIZE, 2 * ROOM_SIZE - 1) then
				if not r:forceSize(2 * ROOM_SIZE - 1, ROOM_SIZE) then
					Jm.throw("RuntimeException", "rigid room sizes for now!")
				else
					return 2, 1
				end
			else
				return 1, 2
			end
		else
			return 2, 2
		end
	end
	return 1, 1
end

function GridBuilder:build(rooms: any): any
	local Random = J.Random
	local Room = J.Room
	local ROOM_SIZE = GridBuilder.ROOM_SIZE

	for _, r in rooms do
		r:setEmpty()
	end

	local entrance = nil
	local exit = nil

	for _, r in rooms do
		if r:isEntrance() then
			entrance = r
		elseif r:isExit() then
			exit = r
		end
	end

	if not entrance:forceSize(ROOM_SIZE, ROOM_SIZE) then
		Jm.throw("RuntimeException", "rigid room sizes for now!")
	end
	entrance:setPos(0, 0)

	local toPlace = Class.make(J.ArrayList)

	--we try to interleave things so we get though a few normal rooms for every special room
	local multis = Class.make(J.ArrayList)
	local singles = Class.make(J.ArrayList)
	for _, r in rooms do
		if r:maxConnections(Room.ALL) == 1 then
			singles:add(r)
		else
			multis:add(r)
		end
	end

	--we set a boundary based on the total number of rooms
	-- (atm this assumes all rooms are 1x1, but very large rooms are allowed to
	-- 'poke' out of the boundary and also are handled by the extra multiplier)
	local maxWidth, maxHeight = 0, 0
	while (maxWidth * maxHeight) < f32(rooms:size() * f32(1.25)) do
		if maxWidth < maxHeight or (maxWidth == maxHeight and Random.Int(2) == 0) then
			maxWidth += 1
		else
			maxHeight += 1
		end
	end

	local placed = Class.make(J.ArrayList)

	if not multis:isEmpty() then
		toPlace:add(multis:removeAt(0))
	end
	if not multis:isEmpty() then
		toPlace:add(multis:removeAt(0))
	end
	while not multis:isEmpty() or not singles:isEmpty() do
		if not multis:isEmpty() then
			toPlace:add(multis:removeAt(0))
		end
		if not multis:isEmpty() then
			toPlace:add(multis:removeAt(0))
		end
		if not multis:isEmpty() then
			toPlace:add(multis:removeAt(0))
		end
		if not singles:isEmpty() then
			toPlace:add(singles:removeAt(0))
		end
	end

	toPlace:remove(entrance)
	local entryX
	local entryY
	--always place entrance along the perimeter
	--yes this intentionally makes corners a bit more likely)
	local side = Random.Int(4)
	if side == 1 then
		entryX = Random.Int(0, maxWidth)
		entryY = 0
	elseif side == 2 then
		entryX = maxWidth - 1
		entryY = Random.Int(0, maxHeight)
	elseif side == 3 then
		entryX = Random.Int(0, maxWidth)
		entryY = maxHeight - 1
	else
		entryX = 0
		entryY = Random.Int(0, maxHeight)
	end
	entrance:setPos(entryX * (ROOM_SIZE - 1), entryY * (ROOM_SIZE - 1))
	placed:add(entrance)

	--move the exit to the back
	if exit ~= nil then
		toPlace:remove(exit)
		toPlace:add(exit)
	end

	local aimCenter = Class.make(J.PointF, f32(maxWidth / 2), f32(maxHeight / 2))

	--use a sparse array to track room positions, with a mapping of x + 1000*y = cell
	-- and an index offset of 100,100 (x=y=100) to ensure we aren't dealing with negative indexes
	--this effectively puts a limit of -99 < x < 999 and -99 < y < inf. on level sizes in rooms
	local gridCells = Class.make(J.SparseArray)
	gridCells:put(getIdx(entryX, entryY), entrance)
	local roomPlacementFailures = 0
	while not toPlace:isEmpty() do
		local r = toPlace:removeAt(0)
		local cellWidth, cellHeight = forceGridSize(r, ROOM_SIZE)
		local tries = 0
		repeat
			r.neigbours:clear()
			tries += 1
			if tries > 100 then
				--can't place for now, put it back into the list
				toPlace:add(min(2, toPlace:size()), r)

				--if we're consistently failing to place a room, then restart
				roomPlacementFailures += 1
				if roomPlacementFailures > 100 then
					return nil
				end
				break
			end

			local n
			local nIdx
			--first two placed rooms always connect to the entrance.
			if placed:size() < 3 then
				n = entrance
				nIdx = getIdx(entryX, entryY)
			else
				local keys = gridCells:keyArray()
				nIdx = keys[Random.Int(keys.length)]
				n = gridCells:get(nIdx, nil)
			end
			local rIdx = nIdx
			local xDiff = f32(aimCenter.x - (fmod(rIdx, 1000) - 100))
			local yDiff = f32(aimCenter.y - (Jm.idiv(rIdx, 1000) - 100))
			local dist = f32(sqrt(xDiff ^ 2 + yDiff ^ 2))
			--farther out from the center = more likely to pull to center
			-- 67-100% chance to pull to center at 0-4 tiles of distance
			--also always go toward center on first room placement
			if Random.Float(12) < f32(8 + dist) or (placed:size() == 1) then
				if abs(xDiff) >= abs(yDiff) then
					if xDiff > 0 then
						--move right
						rIdx += 1
					else
						--move left
						rIdx -= 1
					end
				else
					if yDiff > 0 then
						--move down
						rIdx += 1000
					else
						--move up
						rIdx -= 1000
					end
				end
			else
				local dir = Random.Int(4)
				if dir == 0 then
					rIdx += 1
				elseif dir == 1 then
					rIdx -= 1000
				elseif dir == 2 then
					rIdx -= 1
				elseif dir == 3 then
					rIdx += 1000
				end
			end
			---100 to cancel offsets
			local x = fmod(rIdx, 1000) - 100
			local y = Jm.idiv(rIdx, 1000) - 100
			local valid

			--invalid if starting cell is outside max area
			--invalid if starting cell is inside another room
			-- (two branches of the original with the same body, joined for selene)
			if (x < 0 or x >= maxHeight or y < 0 or y >= maxHeight) or gridCells:containsKey(rIdx) then
				valid = false

			--more complex check for larger rooms, need to check all cells they occupy
			elseif cellWidth > 1 or cellHeight > 1 then
				local space = self:findFreeGridSpace(Class.make(J.Point, x, y), gridCells, cellWidth, cellHeight)

				--1x2 or 2x1 rooms have to fit entirely, larger ones are allowed to stick out a bit
				if cellWidth * cellHeight <= 2 then
					space.left = max(0, space.left)
					space.top = max(0, space.top)
					space.right = min(maxWidth - 1, space.right)
					space.bottom = min(maxHeight - 1, space.bottom)
				end

				--add 1 to width/height as it's inclusive
				local excessWidth = (space:width() + 1) - cellWidth
				local excessHeight = (space:height() + 1) - cellHeight
				valid = excessWidth >= 0 and excessHeight >= 0
				if valid then
					--randomly place the room within available space.
					-- We could do more with this probably, e.g. preferred DIR
					x = space.left + Random.Int(excessWidth + 1)
					y = space.top + Random.Int(excessHeight + 1)
					rIdx = getIdx(x, y)
				end
			else
				valid = true
			end

			--two of the same kind of room cannot share a side
			--the more regular layouts of grid rooms makes this look very repetative
			if valid then
				r:setPos(x * (ROOM_SIZE - 1), y * (ROOM_SIZE - 1))
				for _, other in placed do
					if Class.of(other) == Class.of(r) then
						local i = r:intersect(other)
						if i:width() > 0 or i:height() > 0 then
							valid = false
						end
					end
				end
			end

			if valid then
				if r:connect(n) then
					placed:add(r)
					for i = 0, cellWidth - 1 do
						for j = 0, cellHeight - 1 do
							gridCells:put(rIdx + i + j * 1000, r)
						end
					end
				end
			end
		until placed:contains(r)
	end

	Builder.findNeighbours(rooms)

	for _, r in rooms do
		for _, n in r.neigbours do
			if not n.connected:containsKey(r) and Random.Float() < self.extraConnectionChance then
				r:connect(n)
			end
		end
	end

	return rooms
end

--same as Builder.findFreeSpace, but using grid coordination and collision
--assumes the starting cell is open
function GridBuilder:findFreeGridSpace(start: any, collision: any, maxWidth: number, maxHeight: number): any
	local space = Class.make(J.Rect, start.x, start.y, start.x, start.y)

	--expand one at a time in each direction, so as to prioritize a more square shape
	local expanded = true
	while expanded do
		expanded = false
		--left
		if space.left > start.x - (maxWidth - 1) then
			local valid = true
			for y = space.top, space.bottom do
				if collision:containsKey(getIdx(space.left - 1, y)) then
					valid = false
					break
				end
			end
			if valid then
				space.left -= 1
				expanded = true
			end
		end
		--top
		if space.top > start.y - (maxHeight - 1) then
			local valid = true
			for x = space.left, space.right do
				if collision:containsKey(getIdx(x, space.top - 1)) then
					valid = false
					break
				end
			end
			if valid then
				space.top -= 1
				expanded = true
			end
		end
		--right
		if space.right < start.x + (maxWidth - 1) then
			local valid = true
			for y = space.top, space.bottom do
				if collision:containsKey(getIdx(space.right + 1, y)) then
					valid = false
					break
				end
			end
			if valid then
				space.right += 1
				expanded = true
			end
		end
		--bottom
		if space.bottom < start.y + (maxHeight - 1) then
			local valid = true
			for x = space.left, space.right do
				if collision:containsKey(getIdx(x, space.bottom + 1)) then
					valid = false
					break
				end
			end
			if valid then
				space.bottom += 1
				expanded = true
			end
		end
	end

	return space
end

return GridBuilder
