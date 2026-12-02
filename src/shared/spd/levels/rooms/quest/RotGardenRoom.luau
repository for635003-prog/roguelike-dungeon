-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/RotGardenRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The Wandmaker's rotberry quest room. The private statics validPlantPos and placePlant are
-- module locals. Checked against the levelgen fixtures and tests/spec/prison_rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local SpecialRoom = J.SpecialRoom
local RotGardenRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.RotGardenRoom", SpecialRoom)

function RotGardenRoom:minWidth(): number
	return 10
end

function RotGardenRoom:minHeight(): number
	return 10
end

local function validPlantPos(
	passable: any,
	newPassable: any,
	level: any,
	pos: number,
	heartPos: number,
	entryPos: number
): boolean
	local PathFinder, Terrain = J.PathFinder, J.Terrain
	if level.map[pos] ~= Terrain.HIGH_GRASS then
		return false
	end

	for _, i in PathFinder.NEIGHBOURS9 do
		if level:findMob(pos + i) ~= nil then
			return false
		end
	end

	newPassable[pos] = false

	--if lasher isn't near heart, we can just use cardinal directions
	if level:distance(pos, heartPos) > 2 then
		for _, i in PathFinder.NEIGHBOURS4 do
			newPassable[pos + i] = false
		end
	--if it is near, has to count as blocking all adjacent
	-- so that we can guarantee a safe tile to stay still in next to the heart
	else
		for _, i in PathFinder.NEIGHBOURS8 do
			newPassable[pos + i] = false
		end
	end

	PathFinder.buildDistanceMap(heartPos, newPassable)

	if PathFinder.distance[entryPos] == Jm.INT_MAX then
		JArray.copy(passable, 0, newPassable, 0, passable.length)
		return false
	else
		JArray.copy(newPassable, 0, passable, 0, passable.length)
		return true
	end
end

local function placePlant(level: any, pos: number, plant: any)
	plant.pos = pos
	level.mobs:add(plant)

	J.Painter.set(level, pos, J.Terrain.GRASS)
end

function RotGardenRoom:paint(level: any)
	local Painter, Terrain, Random, PathFinder = J.Painter, J.Terrain, J.Random, J.PathFinder

	local entrance = self:entrance()
	entrance:set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, J.Dungeon.depth))

	--define basic terrain, mostly high grass with some chaotically placed wall tiles
	Painter.fill(level, self, Terrain.WALL)
	Painter.set(level, entrance, Terrain.LOCKED_DOOR)

	local candidates = Class.make(J.ArrayList)
	local passable = JArray.new(level:length(), false)
	local entryPos = level:pointToCell(self:entrance())
	local openCells
	repeat
		Painter.fill(level, self, 1, Terrain.HIGH_GRASS)
		for _ = 0, 11 do
			Painter.set(level, self:random(1), Terrain.WALL)
		end
		for _ = 0, 7 do
			Painter.set(level, self:random(2), Terrain.WALL)
		end
		for _ = 0, 3 do
			Painter.set(level, self:random(3), Terrain.WALL)
		end
		Painter.drawInside(level, self, entrance, 3, Terrain.HIGH_GRASS)

		for i = 0, passable.length - 1 do
			passable[i] = level.map[i] ~= Terrain.WALL
		end

		--place the heart in a slightly random location sufficiently far from the entrance
		PathFinder.buildDistanceMap(entryPos, passable)
		candidates:clear()
		openCells = 0
		for _, p in self:getPoints() do
			local i = level:pointToCell(p)
			if PathFinder.distance[i] ~= Jm.INT_MAX then
				openCells += 1
				if PathFinder.distance[i] >= 7 then
					candidates:add(i)
				end
			else
				--fill in grass tiles that are enclosed
				if level.map[i] == Terrain.HIGH_GRASS then
					level.map[i] = Terrain.WALL
				end
			end
		end
		Random.shuffleList(candidates)
		local closestPos = 7
		while candidates:size() > 5 do
			for _, i in candidates:toArray() do
				if candidates:size() > 5 and PathFinder.distance[i] == closestPos then
					candidates:remove(i)
				end
			end
			closestPos += 1
		end

	--retry if there are no distanc candidates, or more than ~half the room is closed off
	until not (candidates:isEmpty() or openCells < 35)
	local heartPos = Random.element(candidates)
	placePlant(level, heartPos, Class.make(J.RotHeart))

	--place up to 6 lashers in such a way that there is always a safe path to the heart
	local newPassable = JArray.copyOf(passable, passable.length)
	local maxLashers = 6
	for _ = 1, maxLashers do
		local pos
		local tries = 50
		repeat
			pos = level:pointToCell(self:random())
			tries -= 1
		until not (tries > 0 and not validPlantPos(passable, newPassable, level, pos, heartPos, entryPos))
		if tries <= 0 then
			break
		end
		placePlant(level, pos, Class.make(J.RotLasher))
	end

	--look for open diagonals near the hard and create open cardinals near them.
	--This is important so that the heart can spread gas
	local CIRCLE8 = PathFinder.CIRCLE8
	for i = 0, CIRCLE8.length - 1, 2 do
		if level.map[heartPos + CIRCLE8[i]] ~= Terrain.WALL then
			Painter.set(level, heartPos + CIRCLE8[i + 1], Terrain.HIGH_GRASS)
		end
	end
end

return RotGardenRoom
