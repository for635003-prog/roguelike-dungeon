-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultQuadrantsRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local VaultRoom = J.VaultRoom
local VaultQuadrantsRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultQuadrantsRoom", VaultRoom)

function VaultQuadrantsRoom:paint(level: any)
	local Painter, Terrain, Room, Point, Random = J.Painter, J.Terrain, J.Room, J.Point, J.Random
	local VaultLevel = J.VaultLevel
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local c = self:center()
	Painter.drawInside(level, self, Class.make(Point, left, c.y), 3, Terrain.WALL)
	Painter.drawInside(level, self, Class.make(Point, right, c.y), 3, Terrain.WALL)
	Painter.drawInside(level, self, Class.make(Point, c.x, top), 3, Terrain.WALL)
	Painter.drawInside(level, self, Class.make(Point, c.x, bottom), 3, Terrain.WALL)

	Painter.set(level, c, Terrain.STATUE)

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
	end

	local spawnPositions = Class.make(J.ArrayList)
	spawnPositions:add(Class.make(Point, left + 2, top + 2))
	spawnPositions:add(Class.make(Point, right - 2, top + 2))
	spawnPositions:add(Class.make(Point, right - 2, bottom - 2))
	spawnPositions:add(Class.make(Point, left + 2, bottom - 2))

	for _, p in spawnPositions:toArray() do
		for _, door in self.connected:values() do
			if Point.distance(p, door) <= 3 then
				spawnPositions:remove(p)
			end
		end
	end

	if not spawnPositions:isEmpty() then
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

		local enemyCorner = Random.element(spawnPositions)
		enemy.pos = level:pointToCell(enemyCorner)
		enemy.state = enemy.WANDERING
		level.mobs:add(enemy)

		local tier = 1
		for _, cls in VaultLevel.T1Mobs do
			if cls == Class.of(enemy) then
				tier = 1
			end
		end
		for _, cls in VaultLevel.T2Mobs do
			if cls == Class.of(enemy) then
				tier = 2
			end
		end
		for _, cls in VaultLevel.T3Mobs do
			if cls == Class.of(enemy) then
				tier = 3
			end
		end
		--special case for elementals
		if Class.isA(enemy, J.Elemental) then
			tier = 3
		end

		local treasure = level:createEquipment(tier)
		local treasurePos = enemy.pos
		if enemyCorner.x < c.x then
			treasurePos -= 1
		else
			treasurePos += 1
		end
		if enemyCorner.y < c.y then
			treasurePos -= level:width()
		else
			treasurePos += level:width()
		end
		level:drop(treasure, treasurePos).type = J.Heap.Type.CHEST
	end
end

function VaultQuadrantsRoom:canConnect(p: any): boolean
	local c = self:center()
	return c.x ~= p.x and c.y ~= p.y and VaultRoom.canConnect(self, p)
end

return VaultQuadrantsRoom
