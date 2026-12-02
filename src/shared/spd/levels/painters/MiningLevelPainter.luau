-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/painters/MiningLevelPainter.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the full dumps of tools/oracle/levelgen (the mining level) by
-- tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local CavesPainter = J.CavesPainter
local MiningLevelPainter =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.painters.MiningLevelPainter", CavesPainter)

function MiningLevelPainter:init()
	CavesPainter.init(self)
	self.goldToAdd = 0
end

function MiningLevelPainter:padding(_level: any): number
	return 3
end

function MiningLevelPainter:setGold(amount: number): any
	self.goldToAdd = amount
	return self
end

function MiningLevelPainter:generateGold(level: any, rooms: any)
	local Terrain, Random, PathFinder = J.Terrain, J.Random, J.PathFinder
	--we start by counting all the gold purposefully made by rooms
	for i = 0, level:length() - 1 do
		if level.map[i] == Terrain.WALL_DECO then
			self.goldToAdd -= 1
		end
	end
	for _, h in level.heaps:valueList() do
		for _, i in h.items do
			if Class.isA(i, J.DarkGold) then
				self.goldToAdd -= i:quantity()
			end
		end
	end

	local map = level.map
	repeat
		-- Random.shuffle(List): Collections.shuffle
		Random.shuffleList(rooms)
		for _, r in rooms do
			if Class.isA(r, J.MineSecretRoom) then
				continue
			end

			local goldPosCandidates = Class.make(J.ArrayList)
			for _, p in r:getPoints() do
				local i = level:pointToCell(p)

				if level:insideMap(i) and self.goldToAdd > 0 and map[i] == Terrain.WALL then
					for _, j in PathFinder.NEIGHBOURS4 do
						if level:insideMap(i + j) and map[i + j] ~= Terrain.WALL then
							local o = level:cellToPoint(i + j)
							if r:inside(o) then
								goldPosCandidates:add(i)
								break
							end
						end
					end
				end
			end

			if self.goldToAdd > 0 and not goldPosCandidates:isEmpty() then
				local pos = Random.element(goldPosCandidates)

				map[pos] = Terrain.WALL_DECO
				self.goldToAdd -= 1

				if self.goldToAdd > 0 then
					local i = PathFinder.NEIGHBOURS4[Random.Int(4)]
					if level:insideMap(pos + i) and map[pos + i] == Terrain.WALL then
						map[pos + i] = Terrain.WALL_DECO
						self.goldToAdd -= 1
					end
					if Random.Int(2) == 0 then
						i = PathFinder.NEIGHBOURS4[Random.Int(4)]
						if level:insideMap(pos + i) and map[pos + i] == Terrain.WALL then
							map[pos + i] = Terrain.WALL_DECO
							self.goldToAdd -= 1
						end
					end
				end
			end
		end
	until not (self.goldToAdd > 0)
end

function MiningLevelPainter:paintDoors(l: any, rooms: any)
	local Terrain, Random = J.Terrain, J.Random
	local Door = J.Room.Door
	local roomMerges = Class.make(J.HashMap)

	local hiddenDoorChance = Jm.f32(0.90)

	--wall doors will still be wall
	--hidden doors become wall tiles a bit later in painting
	--everything else usually becomes empty, but can be wall sometimes
	for _, r in rooms do
		for _, n in r.connected:keySet() do
			local d = r.connected:get(n)
			local door = d.x + d.y * l:width()

			if d.type == Door.Type.WALL or d.type == Door.Type.HIDDEN then
				l.map[door] = Terrain.WALL
			else
				--some of these are randomly hidden, using the same rules as regular levels
				if Random.Float() < hiddenDoorChance then
					d.type = Door.Type.HIDDEN
					J.Graph.buildDistanceMap(rooms, r)
					if n:distance() == Jm.INT_MAX then
						l.map[door] = Terrain.EMPTY
						d.type = Door.Type.EMPTY
					else
						l.map[door] = Terrain.WALL
					end
				else
					l.map[door] = Terrain.EMPTY
					d.type = Door.Type.EMPTY
				end
			end

			--if the door is empty, always merge the rooms
			if l.map[door] == Terrain.EMPTY then
				if roomMerges:get(r) == n or roomMerges:get(n) == r then
					continue
				elseif self:mergeRooms(l, r, n, r.connected:get(n), Terrain.EMPTY) then
					roomMerges:put(r, n)
					roomMerges:put(n, r)
				end
			end
		end
	end
end

function MiningLevelPainter:decorate(level: any, rooms: any)
	CavesPainter.decorate(self, level, rooms)

	local Terrain = J.Terrain
	--no chasms allowed, replace with ground!
	for i = 0, level:length() - 1 do
		if level.map[i] == Terrain.CHASM then
			level.map[i] = Terrain.EMPTY
		end
	end
end

return MiningLevelPainter
