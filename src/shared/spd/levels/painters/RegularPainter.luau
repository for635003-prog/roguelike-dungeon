-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/painters/RegularPainter.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Painter = J.Painter
local RegularPainter = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.painters.RegularPainter", Painter)

function RegularPainter:init()
	self.waterFill = 0
	self.waterSmoothness = 0
	self.grassFill = 0
	self.grassSmoothness = 0
	self.nTraps = 0
	self.trapClasses = nil
	self.trapChances = nil
end

function RegularPainter:setWater(fill: number, smoothness: number): any
	self.waterFill = fill
	self.waterSmoothness = smoothness
	return self
end

function RegularPainter:setGrass(fill: number, smoothness: number): any
	self.grassFill = fill
	self.grassSmoothness = smoothness
	return self
end

function RegularPainter:setTraps(num: number, classes: any, chances: any): any
	self.nTraps = num
	self.trapClasses = classes
	self.trapChances = chances
	return self
end

function RegularPainter:padding(level: any): number
	return if level.feeling == J.Level.Feeling.CHASM then 2 else 1
end

function RegularPainter:paint(level: any, rooms: any): boolean
	local Random = J.Random

	-- painter can be used without rooms
	if rooms ~= nil then
		local padding = self:padding(level)

		local leftMost, topMost = Jm.INT_MAX, Jm.INT_MAX

		for _, r in rooms do
			if r.left < leftMost then
				leftMost = r.left
			end
			if r.top < topMost then
				topMost = r.top
			end
		end

		leftMost -= padding
		topMost -= padding

		local rightMost, bottomMost = 0, 0

		for _, r in rooms do
			r:shift(-leftMost, -topMost)
			if r.right > rightMost then
				rightMost = r.right
			end
			if r.bottom > bottomMost then
				bottomMost = r.bottom
			end
		end

		rightMost += padding
		bottomMost += padding

		-- add 1 to account for 0 values
		level:setSize(rightMost + 1, bottomMost + 1)
	else
		-- check if the level's size was already initialized by something else
		if level:length() == 0 then
			return false
		end

		-- easier than checking for null everywhere
		rooms = Class.make(J.ArrayList)
	end

	-- Random.shuffle(List): Collections.shuffle
	Random.shuffleList(rooms)

	local SpecialRoom = J.SpecialRoom
	for _, r in rooms:toArray() do
		if r.connected:isEmpty() then
			J.Game.reportException(
				"RuntimeException: Painting a room with no connections! Room:"
					.. Class.simpleName(Class.of(r))
					.. " Seed:"
					.. Jm.str(J.Dungeon.seed)
					.. " Depth:"
					.. Jm.str(J.Dungeon.depth)
			)
			if Class.isA(r, SpecialRoom) then
				return false
			end
		end
		self:placeDoors(r)
		r:paint(level)
	end

	self:paintDoors(level, rooms)

	-- use a separate RNG here so that extra painting variance doesn't affect the rest of levelgen
	-- e.g. this minimizes mossy clump's effect on levelgen
	Random.pushGenerator(Random.Long())

	if self.waterFill > 0 then
		self:paintWater(level, rooms)
	end

	if self.grassFill > 0 then
		self:paintGrass(level, rooms)
	end

	if self.nTraps > 0 then
		self:paintTraps(level, rooms)
	end

	self:decorate(level, rooms)

	Random.popGenerator()

	return true
end

-- protected abstract void decorate(Level level, ArrayList<Room> rooms)
function RegularPainter:decorate(_level: any, _rooms: any)
	error("abstract method RegularPainter.decorate called on " .. tostring(Class.of(self)), 2)
end

function RegularPainter:placeDoors(r: any)
	local Random = J.Random
	for _, n in r.connected:keySet() do
		local door = r.connected:get(n)
		if door == nil then
			local i = r:intersect(n)
			local doorSpots = Class.make(J.ArrayList)
			for _, p in i:getPoints() do
				if r:canConnect(p) and n:canConnect(p) then
					doorSpots:add(p)
				end
			end
			if doorSpots:isEmpty() then
				J.ShatteredPixelDungeon.reportException(
					"RuntimeException: Could not place a door! r="
						.. Class.simpleName(Class.of(r))
						.. " n="
						.. Class.simpleName(Class.of(n))
				)
				continue
			end
			door = Class.make(J.Room.Door, Random.element(doorSpots))

			r.connected:put(n, door)
			n.connected:put(r, door)
		end
	end
end

function RegularPainter:hiddenDoorChance(l: any): number
	local Dungeon = J.Dungeon
	local hiddenDoorChance = 0
	if Dungeon.depth > 1 then
		-- chance for a hidden door scales from 2/20 on floor 2 to 20/20 on floor 20
		hiddenDoorChance = math.min(1, f32(Dungeon.depth / 20))
	end
	if l.feeling == J.Level.Feeling.SECRETS then
		-- pull the value of extra secret doors toward 50% on secrets level feel
		hiddenDoorChance = f32(f32(0.5 + hiddenDoorChance) / 2)
	end
	return hiddenDoorChance
end

function RegularPainter:paintDoors(l: any, rooms: any)
	local Random, Dungeon = J.Random, J.Dungeon
	local Terrain, Graph = J.Terrain, J.Graph
	local Door = J.Room.Door
	local DoorType = Door.Type
	local Feeling = J.Level.Feeling
	local NORMAL = J.StandardRoom.SizeCategory.NORMAL
	local ConnectionRoom = J.ConnectionRoom
	local INT_MAX = Jm.INT_MAX

	local hiddenDoorChance = self:hiddenDoorChance(l)

	-- keys are rooms (identity in Java too); only looked up
	local roomMerges = Class.make(J.HashMap)

	for _, r in rooms do
		for _, n in r.connected:keySet() do
			-- normal sized rooms can be merged at most once. Large and Giant rooms can be merged many times
			if roomMerges:get(r) == n or roomMerges:get(n) == r then
				continue
			elseif
				not roomMerges:containsKey(r)
				and not roomMerges:containsKey(n)
				and self:mergeRooms(l, r, n, r.connected:get(n), Terrain.EMPTY)
			then
				if r.sizeCat == NORMAL then
					roomMerges:put(r, n)
				end
				if n.sizeCat == NORMAL then
					roomMerges:put(n, r)
				end
				continue
			end

			local d = r.connected:get(n)
			local door = d.x + d.y * l:width()

			if d.type == DoorType.REGULAR then
				if Random.Float() < hiddenDoorChance then
					d.type = DoorType.HIDDEN
					-- all standard rooms must have an unbroken path to all other standard rooms
					if l.feeling ~= Feeling.SECRETS then
						Graph.buildDistanceMap(rooms, r)
						if n:distance() == INT_MAX then
							d.type = DoorType.UNLOCKED
						end
					-- on a secrets level, rooms just have to not be totally isolated
					else
						local roomsInGraph = 0
						Graph.buildDistanceMap(rooms, r)
						for _, rDest in rooms do
							if rDest:distance() ~= INT_MAX and not Class.isA(rDest, ConnectionRoom) then
								roomsInGraph += 1
							end
						end
						if roomsInGraph < 2 then
							d.type = DoorType.UNLOCKED
						else
							roomsInGraph = 0
							Graph.buildDistanceMap(rooms, n)
							for _, nDest in rooms do
								if nDest:distance() ~= INT_MAX and not Class.isA(nDest, ConnectionRoom) then
									roomsInGraph += 1
								end
							end
							if roomsInGraph < 2 then
								d.type = DoorType.UNLOCKED
							end
						end
					end
					Graph.buildDistanceMap(rooms, r)
					-- don't hide if it would make this room only accessible by hidden doors
					-- unless we're on a secrets depth
					if l.feeling ~= Feeling.SECRETS and n:distance() == INT_MAX then
						d.type = DoorType.UNLOCKED
					end
				else
					d.type = DoorType.UNLOCKED
				end
			end

			-- unlocked entrance doors on floor 1 are hidden during tutorial
			-- unlocked entrance doors on floor 2 are hidden if the player hasn't picked up 2nd guidebook page
			if d.type == DoorType.UNLOCKED and (r:isEntrance() or n:isEntrance()) then
				local Document = J.Document
				if
					(Dungeon.depth == 1 and J.SPDSettings.intro())
					or (Dungeon.depth == 2 and not Document.ADVENTURERS_GUIDE:isPageFound(Document.GUIDE_SEARCHING))
				then
					d.type = DoorType.HIDDEN
				end
			end

			local typ = d.type
			if typ == DoorType.EMPTY then
				l.map[door] = Terrain.EMPTY
			elseif typ == DoorType.TUNNEL then
				l.map[door] = l:tunnelTile()
			elseif typ == DoorType.WATER then
				l.map[door] = Terrain.WATER
			elseif typ == DoorType.UNLOCKED then
				l.map[door] = Terrain.DOOR
			elseif typ == DoorType.HIDDEN then
				l.map[door] = Terrain.SECRET_DOOR
			elseif typ == DoorType.BARRICADE then
				l.map[door] = Terrain.BARRICADE
			elseif typ == DoorType.LOCKED then
				l.map[door] = Terrain.LOCKED_DOOR
			elseif typ == DoorType.CRYSTAL then
				l.map[door] = Terrain.CRYSTAL_DOOR
			elseif typ == DoorType.WALL then
				l.map[door] = Terrain.WALL
			end
		end
	end
end

function RegularPainter:mergeRooms(l: any, r: any, n: any, start: any, mergeTerrain: number): boolean
	local Rect, Point = J.Rect, J.Point
	local intersect = r:intersect(n)
	if intersect.left == intersect.right then
		local merge = Class.make(Rect)
		merge.left = intersect.left
		merge.right = intersect.left
		local y = if start ~= nil then start.y else intersect:center().y
		merge.top = y
		merge.bottom = y

		local p = Class.make(Point, merge.left, merge.top)
		while merge.top > intersect.top and n:canMerge(l, r, p, mergeTerrain) and r:canMerge(l, n, p, mergeTerrain) do
			merge.top -= 1
			p.y -= 1
		end
		p.y = merge.bottom
		while
			merge.bottom < intersect.bottom
			and n:canMerge(l, r, p, mergeTerrain)
			and r:canMerge(l, n, p, mergeTerrain)
		do
			merge.bottom += 1
			p.y += 1
		end

		if merge:height() >= 3 then
			r:merge(l, n, Class.make(Rect, merge.left, merge.top + 1, merge.left + 1, merge.bottom), mergeTerrain)
			return true
		end
		return false
	elseif intersect.top == intersect.bottom then
		local merge = Class.make(Rect)
		local x = if start ~= nil then start.x else intersect:center().x
		merge.left = x
		merge.right = x
		merge.top = intersect.top
		merge.bottom = intersect.top

		local p = Class.make(Point, merge.left, merge.top)
		while merge.left > intersect.left and n:canMerge(l, r, p, mergeTerrain) and r:canMerge(l, n, p, mergeTerrain) do
			merge.left -= 1
			p.x -= 1
		end
		p.x = merge.right
		while
			merge.right < intersect.right
			and n:canMerge(l, r, p, mergeTerrain)
			and r:canMerge(l, n, p, mergeTerrain)
		do
			merge.right += 1
			p.x += 1
		end

		if merge:width() >= 3 then
			r:merge(l, n, Class.make(Rect, merge.left + 1, merge.top, merge.right, merge.top + 1), mergeTerrain)
			return true
		end
		return false
	end
	return false
end

function RegularPainter:paintWater(l: any, rooms: any)
	local Terrain = J.Terrain
	local lake = J.Patch.generate(l:width(), l:height(), self.waterFill, self.waterSmoothness, true)

	if not rooms:isEmpty() then
		for _, r in rooms do
			for _, p in r:waterPlaceablePoints() do
				local i = l:pointToCell(p)
				if lake[i] and l.map[i] == Terrain.EMPTY then
					l.map[i] = Terrain.WATER
				end
			end
		end
	else
		for i = 0, l:length() - 1 do
			if lake[i] and l.map[i] == Terrain.EMPTY then
				l.map[i] = Terrain.WATER
			end
		end
	end
end

function RegularPainter:paintGrass(l: any, rooms: any)
	local Random, Terrain = J.Random, J.Terrain
	local grass = J.Patch.generate(l:width(), l:height(), self.grassFill, self.grassSmoothness, true)

	local grassCells = Class.make(J.ArrayList)

	if not rooms:isEmpty() then
		for _, r in rooms do
			for _, p in r:grassPlaceablePoints() do
				local i = l:pointToCell(p)
				if grass[i] and l.map[i] == Terrain.EMPTY then
					grassCells:add(i)
				end
			end
		end
	else
		for i = 0, l:length() - 1 do
			if grass[i] and l.map[i] == Terrain.EMPTY then
				grassCells:add(i)
			end
		end
	end

	-- Adds chaos to grass height distribution. Ratio of high grass depends on fill and smoothing
	-- Full range is 8.3% to 75%, but most commonly (20% fill with 3 smoothing) is around 60%
	-- low smoothing, or very low fill, will begin to push the ratio down, normally to 50-30%
	local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
	for _, i in grassCells do
		if l.heaps:get(i) ~= nil or l:findMob(i) ~= nil then
			l.map[i] = Terrain.GRASS
			continue
		end

		local count = 1
		for _, n in NEIGHBOURS8 do
			if grass[i + n] then
				count += 1
			end
		end
		l.map[i] = if Random.Float() < f32(count / 12) then Terrain.HIGH_GRASS else Terrain.GRASS
	end
end

function RegularPainter:paintTraps(l: any, rooms: any)
	local Random, Terrain, PathFinder = J.Random, J.Terrain, J.PathFinder
	local validCells = Class.make(J.ArrayList)

	if not rooms:isEmpty() then
		for _, r in rooms do
			for _, p in r:trapPlaceablePoints() do
				local i = l:pointToCell(p)
				if l.map[i] == Terrain.EMPTY then
					validCells:add(i)
				end
			end
		end
	else
		for i = 0, l:length() - 1 do
			if l.map[i] == Terrain.EMPTY then
				validCells:add(i)
			end
		end
	end

	-- no more than one trap every 5 valid tiles.
	self.nTraps = math.min(self.nTraps, validCells:size() // 5)

	-- for traps that want to avoid being in enclosed spaces
	local validOpenSpace = Class.make(J.ArrayList)

	-- temporarily use the passable array for the next step
	local flags, PASSABLE = Terrain.flags, Terrain.PASSABLE
	for i = 0, l:length() - 1 do
		l.passable[i] = bit32.band(flags[l.map[i]], PASSABLE) ~= 0
	end

	-- basically an open space calculation
	local CIRCLE4 = PathFinder.CIRCLE4
	for _, i in validCells do
		if
			(l.passable[i + CIRCLE4[0]] or l.passable[i + CIRCLE4[2]])
			and (l.passable[i + CIRCLE4[1]] or l.passable[i + CIRCLE4[3]])
		then
			validOpenSpace:add(i)
		end
	end

	-- no more than one trap every 5 valid tiles.
	self.nTraps = math.min(self.nTraps, validCells:size() // 5)

	-- TrapMechanism.revealHiddenTrapChance(): the trinket's chance, 0 while no one holds it
	local revealedChance = J.TrapMechanism.revealHiddenTrapChance()
	local revealInc = 0

	-- 5x traps on traps level feeling, but the extra traps are all visible
	local count = if l.feeling == J.Level.Feeling.TRAPS then 5 * self.nTraps else self.nTraps
	for i = 0, count - 1 do
		local trap = J.Reflection.newInstance(self.trapClasses[Random.chances(self.trapChances)])

		local trapPos
		if trap.avoidsClosedSpaces and not validOpenSpace:isEmpty() then
			trapPos = Random.element(validOpenSpace)
		else
			trapPos = Random.element(validCells)
		end
		-- removes the integer object, not at the index
		validCells:remove(trapPos)
		validOpenSpace:remove(trapPos)

		-- open space traps cannot be adjacent
		for j = 0, CIRCLE4.length - 1 do
			validOpenSpace:remove(trapPos + CIRCLE4[j])
		end

		revealInc = f32(revealInc + revealedChance)
		if i >= self.nTraps or revealInc >= 1 then
			trap:reveal()
			revealInc = f32(revealInc - 1)
		else
			trap:hide()
		end

		l:setTrap(trap, trapPos)
		-- some traps will not be hidden
		l.map[trapPos] = if trap.visible then Terrain.TRAP else Terrain.SECRET_TRAP
	end
end

return RegularPainter
