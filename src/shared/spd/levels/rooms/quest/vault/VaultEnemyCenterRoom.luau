-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultEnemyCenterRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultRoom = J.VaultRoom
local VaultEnemyCenterRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultEnemyCenterRoom", VaultRoom)

function VaultEnemyCenterRoom:paint(level: any)
	local Painter, Terrain, Room, Point, Random = J.Painter, J.Terrain, J.Room, J.Point, J.Random
	local VaultLevel = J.VaultLevel
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	Painter.fill(level, self, 2, Terrain.WALL)
	Painter.fill(level, self, 3, Terrain.EMPTY)
	Painter.drawLine(level, Class.make(Point, left + 1, top + 3), Class.make(Point, right - 1, top + 3), Terrain.EMPTY)
	Painter.drawLine(
		level,
		Class.make(Point, left + 1, bottom - 3),
		Class.make(Point, right - 1, bottom - 3),
		Terrain.EMPTY
	)
	Painter.drawLine(
		level,
		Class.make(Point, left + 3, top + 1),
		Class.make(Point, left + 3, bottom - 1),
		Terrain.EMPTY
	)
	Painter.drawLine(
		level,
		Class.make(Point, right - 3, top + 1),
		Class.make(Point, right - 3, bottom - 1),
		Terrain.EMPTY
	)

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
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

	local wanderPositions
	local c = self:center()
	if Random.Int(2) == 0 then
		wanderPositions = JArray.of(
			level:pointToCell(Class.make(Point, c.x - 1, c.y - 1)),
			level:pointToCell(Class.make(Point, c.x + 1, c.y - 1)),
			level:pointToCell(Class.make(Point, c.x + 1, c.y + 1)),
			level:pointToCell(Class.make(Point, c.x - 1, c.y + 1))
		)
	else
		wanderPositions = JArray.of(
			level:pointToCell(Class.make(Point, c.x - 1, c.y - 1)),
			level:pointToCell(Class.make(Point, c.x - 1, c.y + 1)),
			level:pointToCell(Class.make(Point, c.x + 1, c.y + 1)),
			level:pointToCell(Class.make(Point, c.x + 1, c.y - 1))
		)
	end
	local idx = Random.Int(4)
	enemy.pos = wanderPositions[idx]
	enemy:setupStealthGameplayWanderPositions(wanderPositions, idx)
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
	level:drop(treasure, level:pointToCell(c)).type = J.Heap.Type.CHEST
end

--no random items in the center
function VaultEnemyCenterRoom:canPlaceItem(p: any, l: any): boolean
	local c = self:center()
	if math.abs(c.x - p.x) <= 2 then
		return false
	end
	if math.abs(c.y - p.y) <= 2 then
		return false
	end
	return VaultRoom.canPlaceItem(self, p, l)
end

return VaultEnemyCenterRoom
