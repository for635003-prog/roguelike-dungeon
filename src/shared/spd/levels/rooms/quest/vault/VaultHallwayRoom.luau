-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultHallwayRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultLongRoom = J.VaultLongRoom
local VaultHallwayRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultHallwayRoom", VaultLongRoom)

function VaultHallwayRoom:paint(level: any)
	local Painter, Terrain, Room, Point, Random = J.Painter, J.Terrain, J.Room, J.Point, J.Random
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local w = level:width()

	Painter.fill(level, self, Terrain.WALL)

	if self:wide() then
		Painter.fill(level, left + 1, top + 4, self:width() - 2, 3, Terrain.EMPTY)
		Painter.fill(level, left + 6, top + 1, 1, self:height() - 2, Terrain.EMPTY)
		Painter.fill(level, right - 7, top + 1, 1, self:height() - 2, Terrain.EMPTY)
	else
		Painter.fill(level, left + 4, top + 1, 3, self:height() - 2, Terrain.EMPTY)
		Painter.fill(level, left + 1, top + 6, self:width() - 2, 1, Terrain.EMPTY)
		Painter.fill(level, left + 1, bottom - 7, self:width() - 2, 1, Terrain.EMPTY)
	end

	local c = self:center()

	local lootPositions = Class.make(J.ArrayList)

	if self:wide() then
		lootPositions:add(left + 2 + c.y * w)
		lootPositions:add(right - 2 + c.y * w)
	else
		lootPositions:add(c.x + (top + 2) * w)
		lootPositions:add(c.x + (bottom - 2) * w)
	end

	--place a single treasure item
	-- either in a side without doors or in center if doors are on both side
	for _, d in self.connected:values() do
		for _, i in lootPositions:toArray() do
			if level:distance(i, level:pointToCell(d)) <= 6 then
				lootPositions:remove(i)
			end
		end
	end

	if lootPositions:isEmpty() then
		lootPositions:add(level:pointToCell(c))
	end

	local i = level:findPrizeItem(J.EquipableItem)
	if i ~= nil then
		level:drop(i, lootPositions:get(0))
	end

	local nextToEntry = false
	for r in self.connected do
		if r:isEntrance() then
			nextToEntry = true
		end
	end

	local enemy
	local valid
	local toReturn = Class.make(J.ArrayList)
	repeat
		valid = true
		enemy = level:createMob()
		--only T1 enemies next to entrance
		if nextToEntry and not (Class.isA(enemy, J.VaultSkeleton) or Class.isA(enemy, J.VaultDM100)) then
			valid = false
		end
		if not valid then
			toReturn:add(Class.of(enemy))
		end
	until valid

	for _, cls in toReturn do
		level:returnMob(cls)
	end

	if self:wide() then
		enemy:setupStealthGameplayWanderPositions(
			JArray.of(
				level:pointToCell(Class.make(Point, left + 2, c.y)),
				level:pointToCell(Class.make(Point, right - 2, c.y))
			),
			Random.Int(2)
		)
	else
		enemy:setupStealthGameplayWanderPositions(
			JArray.of(
				level:pointToCell(Class.make(Point, c.x, top + 2)),
				level:pointToCell(Class.make(Point, c.x, bottom - 2))
			),
			Random.Int(2)
		)
	end
	enemy.pos = level:pointToCell(c)
	enemy.state = enemy.WANDERING
	level.mobs:add(enemy)

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
		if self:wide() then
			if door.x == left then
				Painter.drawLine(
					level,
					Class.make(Point, door.x + 1, door.y),
					Class.make(Point, left + 1, c.y),
					Terrain.EMPTY
				)
			elseif door.x == right then
				Painter.drawLine(
					level,
					Class.make(Point, door.x - 1, door.y),
					Class.make(Point, right - 1, c.y),
					Terrain.EMPTY
				)
			elseif door.x <= left + 3 or door.x >= right - 3 then
				Painter.drawInside(level, self, door, 5, Terrain.EMPTY)
			else
				local closestX
				if door.x < c.x or (door.x == c.x and Random.Int(2) == 0) then
					closestX = left + 6
				else
					closestX = right - 7
				end
				if door.y == top then
					Painter.drawLine(
						level,
						Class.make(Point, door.x, door.y + 1),
						Class.make(Point, closestX, door.y + 1),
						Terrain.EMPTY
					)
				else
					Painter.drawLine(
						level,
						Class.make(Point, door.x, door.y - 1),
						Class.make(Point, closestX, door.y - 1),
						Terrain.EMPTY
					)
				end
			end
		else
			if door.y == top then
				Painter.drawLine(
					level,
					Class.make(Point, door.x, door.y + 1),
					Class.make(Point, c.x, top + 1),
					Terrain.EMPTY
				)
			elseif door.y == bottom then
				Painter.drawLine(
					level,
					Class.make(Point, door.x, door.y - 1),
					Class.make(Point, c.x, bottom - 1),
					Terrain.EMPTY
				)
			elseif door.y <= top + 3 or door.y >= bottom - 3 then
				Painter.drawInside(level, self, door, 5, Terrain.EMPTY)
			else
				local closestY
				if door.y < c.y or (door.y == c.y and Random.Int(2) == 0) then
					closestY = top + 6
				else
					closestY = bottom - 7
				end
				if door.x == left then
					Painter.drawLine(
						level,
						Class.make(Point, door.x + 1, door.y),
						Class.make(Point, door.x + 1, closestY),
						Terrain.EMPTY
					)
				else
					Painter.drawLine(
						level,
						Class.make(Point, door.x - 1, door.y),
						Class.make(Point, door.x - 1, closestY),
						Terrain.EMPTY
					)
				end
			end
		end
	end
end

return VaultHallwayRoom
