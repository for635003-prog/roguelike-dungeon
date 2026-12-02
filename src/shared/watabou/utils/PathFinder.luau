--!native
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/PathFinder.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Breadth-first searches over 0-based cells. The original's private statics are locals of this
-- module and its public ones (distance and the neighbour tables) fields of PathFinder, all made
-- once by setMapSize, so a search allocates nothing and callers read PathFinder.distance[cell]
-- directly. The arrays are JArrays except the private queue, a buffer of int32: a write past its
-- end throws as Java's does (the original's queue overflows on a map without a wall border, because
-- `from` is queued once per neighbour), and it is faster. Each search copies the statics it reads
-- into locals of the same names, which native code reads faster (about a fifth of a full search).
-- Every cell a search started inside the map queues is in [0, size), so `%` and the original's `%`
-- agree. find, getStep and getStepBack read distance[s + dir[i]] without a bounds check, as the
-- original does: an out-of-range read gives nil here and the comparison throws, where Java throws
-- ArrayIndexOutOfBoundsException. Nor is the cell a search starts from checked: a caller passing a
-- cell outside the map (`to`, or `from` where the search queues it) leaves a stray key. Java throws
-- at its write to distance[cell]; here the write makes a key outside 0..size-1, the search goes on
-- from that phantom cell, and the key outlives every later search, because resetDistance copies
-- cells 0..size-1 only. The original's callers check the cell first (Mob.getCloser checks
-- insideMap), so the port keeps the original's unchecked code. The private buildDistanceMap
-- overloads are buildDistanceMapFromTo and buildDistanceMapToGoals (docs/PORTING.md §9). Checked
-- cell by cell against the compiled original by tests/spec/pathfinder.spec.luau
-- (tools/oracle/PathFinderOracle.java).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local PathFinder = {}

-- Integer.MAX_VALUE: J.Jm.INT_MAX (docs/PORTING.md §5), copied here by setMapSize, since the top
-- level touches J only for superclasses (§3), and kept in a local because the searches read one
-- faster
local INT_MAX = 0

-- public static int[] distance (also kept here, where the searches read it)
local distance: any = nil
PathFinder.distance = nil :: any
local maxVal: any = nil

local goals: any = nil
local queue: buffer = buffer.create(0)
local queued: any = nil --currently only used in getStepBack, other can piggyback on distance

local size = 0
local width = 0

local dir: any = nil
local dirLR: any = nil

--performance-light shortcuts for some common pathfinder cases
--they are in array-access order for increased memory performance
PathFinder.NEIGHBOURS4 = nil :: any
PathFinder.NEIGHBOURS8 = nil :: any
PathFinder.NEIGHBOURS9 = nil :: any

--similar to their equivalent neighbour arrays, but the order is clockwise.
--Useful for some logic functions, but is slower due to lack of array-access order.
PathFinder.CIRCLE4 = nil :: any
PathFinder.CIRCLE8 = nil :: any

function PathFinder.setMapSize(mapWidth: number, height: number)
	local JArray = J.JArray
	INT_MAX = J.Jm.INT_MAX

	width = mapWidth
	size = mapWidth * height

	distance = JArray.new(size, 0)
	PathFinder.distance = distance
	goals = JArray.new(size, false)
	queue = buffer.create(size * 4)
	queued = JArray.new(size, false)

	maxVal = JArray.new(size, 0)
	JArray.fill(maxVal, INT_MAX)

	dir = JArray.of(-1, 1, -width, width, -width - 1, -width + 1, width - 1, width + 1)
	dirLR = JArray.of(-1 - width, -1, -1 + width, -width, width, 1 - width, 1, 1 + width)

	PathFinder.NEIGHBOURS4 = JArray.of(-width, -1, 1, width)
	PathFinder.NEIGHBOURS8 = JArray.of(-width - 1, -width, -width + 1, -1, 1, width - 1, width, width + 1)
	PathFinder.NEIGHBOURS9 = JArray.of(-width - 1, -width, -width + 1, -1, 0, 1, width - 1, width, width + 1)

	PathFinder.CIRCLE4 = JArray.of(-width, 1, width, -1)
	PathFinder.CIRCLE8 = JArray.of(-width - 1, -width, -width + 1, 1, width + 1, width, width - 1, -1)
end

-- System.arraycopy(maxVal, 0, distance, 0, maxVal.length). table.move copies cells 1.. at once
-- when they lie in both tables' array parts, as a JArray's do; cell 0, which a table keeps apart,
-- goes on its own. Over 0.. it would copy cell by cell, twenty times slower on 48x48.
local function resetDistance()
	table.move(maxVal, 1, maxVal.length - 1, 1, distance)
	distance[0] = maxVal[0]
end

-- the private overloads, defined below in the original's order
local buildDistanceMapFromTo: (from: number, to: number, passable: any) -> boolean
local buildDistanceMapToGoals: (from: number, to: any, passable: any) -> boolean
local buildEscapeDistanceMap: (cur: number, from: number, lookAhead: number, passable: any) -> number

function PathFinder.find(from: number, to: number, passable: any): any
	if not buildDistanceMapFromTo(from, to, passable) then
		return nil
	end

	local result = Class.make(PathFinder.Path)
	local s = from

	-- From the starting position we are moving downwards,
	-- until we reach the ending point
	repeat
		local minD = distance[s]
		local mins = s

		for i = 0, dir.length - 1 do
			local n = s + dir[i]

			local thisD = distance[n]
			if thisD < minD then
				minD = thisD
				mins = n
			end
		end
		s = mins
		result:add(s)
	until s == to

	return result
end

function PathFinder.getStep(from: number, to: number, passable: any): number
	if not buildDistanceMapFromTo(from, to, passable) then
		return -1
	end

	-- From the starting position we are making one step downwards
	local minD = distance[from]
	local best = from

	local step, stepD

	for i = 0, dir.length - 1 do
		step = from + dir[i]
		stepD = distance[step]
		if stepD < minD then
			minD = stepD
			best = step
		end
	end

	return best
end

function PathFinder.getStepBack(
	cur: number,
	from: number,
	lookahead: number,
	passable: any,
	canApproachFromPos: boolean
): number
	local d = buildEscapeDistanceMap(cur, from, lookahead, passable)
	if d == 0 then
		return -1
	end

	if not canApproachFromPos then
		--We can't approach the position we are retreating from
		--re-calculate based on this, and reduce the target distance if need-be
		local head = 0
		local tail = 0

		local newD = distance[cur]
		J.BArray.setFalse(queued)

		buffer.writei32(queue, tail * 4, cur)
		tail += 1
		queued[cur] = true

		while head < tail do
			local step = buffer.readi32(queue, head * 4)
			head += 1

			if distance[step] > newD then
				newD = distance[step]
			end

			local start = if step % width == 0 then 3 else 0
			local finish = if (step + 1) % width == 0 then 3 else 0
			for i = start, dirLR.length - finish - 1 do
				local n = step + dirLR[i]
				if n >= 0 and n < size and passable[n] then
					if distance[n] < distance[cur] then
						passable[n] = false
					elseif distance[n] >= distance[step] and not queued[n] then
						-- Add to queue
						buffer.writei32(queue, tail * 4, n)
						tail += 1
						queued[n] = true
					end
				end
			end
		end

		d = math.min(newD, d)
	end

	for i = 0, size - 1 do
		goals[i] = distance[i] == d
	end
	if not buildDistanceMapToGoals(cur, goals, passable) then
		return -1
	end

	local s = cur

	-- From the starting position we are making one step downwards
	local minD = distance[s]
	local mins = s

	for i = 0, dir.length - 1 do
		local n = s + dir[i]
		local thisD = distance[n]

		if thisD < minD then
			minD = thisD
			mins = n
		end
	end

	return mins
end

-- private static boolean buildDistanceMap( int from, int to, boolean[] passable )
function buildDistanceMapFromTo(from: number, to: number, passable: any): boolean
	if from == to then
		return false
	end

	resetDistance()
	-- selene: allow(shadowing)
	local distance, queue, dirLR, size, width = distance, queue, dirLR, size, width

	local pathFound = false

	local head = 0
	local tail = 0

	-- Add to queue
	buffer.writei32(queue, tail * 4, to)
	tail += 1
	distance[to] = 0

	while head < tail do
		-- Remove from queue
		local step: number = buffer.readi32(queue, head * 4)
		head += 1
		if step == from then
			pathFound = true
			break
		end
		local nextDistance: number = distance[step] + 1

		local start = if step % width == 0 then 3 else 0
		local finish = if (step + 1) % width == 0 then 3 else 0
		for i = start, dirLR.length - finish - 1 do
			local n: number = step + dirLR[i]
			if n == from or (n >= 0 and n < size and passable[n] and (distance[n] > nextDistance)) then
				-- Add to queue
				buffer.writei32(queue, tail * 4, n)
				tail += 1
				distance[n] = nextDistance
			end
		end
	end

	return pathFound
end

-- public static void buildDistanceMap( int to, boolean[] passable, int limit )
local function buildDistanceMapLimit(to: number, passable: any, limit: number)
	resetDistance()
	-- selene: allow(shadowing)
	local distance, queue, dirLR, size, width = distance, queue, dirLR, size, width

	local head = 0
	local tail = 0

	-- Add to queue
	buffer.writei32(queue, tail * 4, to)
	tail += 1
	distance[to] = 0

	while head < tail do
		-- Remove from queue
		local step: number = buffer.readi32(queue, head * 4)
		head += 1

		local nextDistance: number = distance[step] + 1
		if nextDistance > limit then
			return
		end

		local start = if step % width == 0 then 3 else 0
		local finish = if (step + 1) % width == 0 then 3 else 0
		for i = start, dirLR.length - finish - 1 do
			local n: number = step + dirLR[i]
			if n >= 0 and n < size and passable[n] and (distance[n] > nextDistance) then
				-- Add to queue
				buffer.writei32(queue, tail * 4, n)
				tail += 1
				distance[n] = nextDistance
			end
		end
	end
end

-- private static boolean buildDistanceMap( int from, boolean[] to, boolean[] passable )
function buildDistanceMapToGoals(from: number, to: any, passable: any): boolean
	if to[from] then
		return false
	end

	resetDistance()
	-- selene: allow(shadowing)
	local distance, queue, dirLR, size, width = distance, queue, dirLR, size, width

	local pathFound = false

	local head = 0
	local tail = 0

	-- Add to queue
	for i = 0, size - 1 do
		if to[i] then
			buffer.writei32(queue, tail * 4, i)
			tail += 1
			distance[i] = 0
		end
	end

	while head < tail do
		-- Remove from queue
		local step: number = buffer.readi32(queue, head * 4)
		head += 1
		if step == from then
			pathFound = true
			break
		end
		local nextDistance: number = distance[step] + 1

		local start = if step % width == 0 then 3 else 0
		local finish = if (step + 1) % width == 0 then 3 else 0
		for i = start, dirLR.length - finish - 1 do
			local n: number = step + dirLR[i]
			if n == from or (n >= 0 and n < size and passable[n] and (distance[n] > nextDistance)) then
				-- Add to queue
				buffer.writei32(queue, tail * 4, n)
				tail += 1
				distance[n] = nextDistance
			end
		end
	end

	return pathFound
end

--the lookahead is the target number of cells to retreat toward from our current position's
-- distance from the position we are escaping from. Returns the highest found distance, up to the lookahead
function buildEscapeDistanceMap(cur: number, from: number, lookAhead: number, passable: any): number
	resetDistance()
	-- selene: allow(shadowing)
	local distance, queue, dirLR, size, width = distance, queue, dirLR, size, width

	local destDist = INT_MAX

	local head = 0
	local tail = 0

	-- Add to queue
	buffer.writei32(queue, tail * 4, from)
	tail += 1
	distance[from] = 0

	local dist = 0

	while head < tail do
		-- Remove from queue
		local step: number = buffer.readi32(queue, head * 4)
		head += 1
		dist = distance[step]

		if dist > destDist then
			return destDist
		end

		if step == cur then
			destDist = dist + lookAhead
		end

		local nextDistance = dist + 1

		local start = if step % width == 0 then 3 else 0
		local finish = if (step + 1) % width == 0 then 3 else 0
		for i = start, dirLR.length - finish - 1 do
			local n: number = step + dirLR[i]
			if n >= 0 and n < size and passable[n] and distance[n] > nextDistance then
				-- Add to queue
				buffer.writei32(queue, tail * 4, n)
				tail += 1
				distance[n] = nextDistance
			end
		end
	end

	return dist
end

-- public static void buildDistanceMap( int to, boolean[] passable )
local function buildDistanceMapAll(to: number, passable: any)
	resetDistance()
	-- selene: allow(shadowing)
	local distance, queue, dirLR, size, width = distance, queue, dirLR, size, width

	local head = 0
	local tail = 0

	-- Add to queue
	buffer.writei32(queue, tail * 4, to)
	tail += 1
	distance[to] = 0

	while head < tail do
		-- Remove from queue
		local step: number = buffer.readi32(queue, head * 4)
		head += 1
		local nextDistance: number = distance[step] + 1

		local start = if step % width == 0 then 3 else 0
		local finish = if (step + 1) % width == 0 then 3 else 0
		for i = start, dirLR.length - finish - 1 do
			local n: number = step + dirLR[i]
			if n >= 0 and n < size and passable[n] and (distance[n] > nextDistance) then
				-- Add to queue
				buffer.writei32(queue, tail * 4, n)
				tail += 1
				distance[n] = nextDistance
			end
		end
	end
end

-- buildDistanceMap(to, passable) and buildDistanceMap(to, passable, limit): the public overloads,
-- told apart by the limit.
function PathFinder.buildDistanceMap(to: number, passable: any, limit: number?)
	if limit == nil then
		buildDistanceMapAll(to, passable)
	else
		buildDistanceMapLimit(to, passable, limit)
	end
end

-- the private overloads, for the specs
PathFinder._buildDistanceMapFromTo = buildDistanceMapFromTo
PathFinder._buildDistanceMapToGoals = buildDistanceMapToGoals
PathFinder._buildEscapeDistanceMap = buildEscapeDistanceMap

-- public static class Path extends LinkedList<Integer>
PathFinder.Path = Class.new("com.watabou.utils.PathFinder$Path", J.LinkedList)

return PathFinder
