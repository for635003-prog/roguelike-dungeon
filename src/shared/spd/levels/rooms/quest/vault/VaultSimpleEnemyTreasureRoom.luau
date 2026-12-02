-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultSimpleEnemyTreasureRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local VaultRoom = J.VaultRoom
local VaultSimpleEnemyTreasureRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultSimpleEnemyTreasureRoom",
	VaultRoom
)

function VaultSimpleEnemyTreasureRoom:paint(level: any)
	local Painter, Terrain, Room, Point, Random = J.Painter, J.Terrain, J.Room, J.Point, J.Random
	local VaultLevel = J.VaultLevel
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local enemyPos = 0
	local treasurePos = 0
	local roll = Random.Int(4)
	if roll == 0 then
		Painter.fill(level, left + 2, top + 2, 6, 6, Terrain.WALL)
		Painter.fill(level, left + 3, top + 3, 4, 4, Terrain.EMPTY_SP)
		Painter.fill(level, left + 4, top + 7, 2, 1, Terrain.EMPTY_SP)
		Painter.fill(level, left + 7, top + 4, 1, 2, Terrain.EMPTY_SP)
		enemyPos = level:pointToCell(Class.make(Point, left + 4, top + 4))
		treasurePos = level:pointToCell(Class.make(Point, left + 3, top + 3))
	elseif roll == 1 then
		Painter.fill(level, left + 3, top + 2, 6, 6, Terrain.WALL)
		Painter.fill(level, left + 4, top + 3, 4, 4, Terrain.EMPTY_SP)
		Painter.fill(level, left + 5, top + 7, 2, 1, Terrain.EMPTY_SP)
		Painter.fill(level, left + 3, top + 4, 1, 2, Terrain.EMPTY_SP)
		enemyPos = level:pointToCell(Class.make(Point, right - 4, top + 4))
		treasurePos = level:pointToCell(Class.make(Point, right - 3, top + 3))
	elseif roll == 2 then
		Painter.fill(level, left + 3, top + 3, 6, 6, Terrain.WALL)
		Painter.fill(level, left + 4, top + 4, 4, 4, Terrain.EMPTY_SP)
		Painter.fill(level, left + 5, top + 3, 2, 1, Terrain.EMPTY_SP)
		Painter.fill(level, left + 3, top + 5, 1, 2, Terrain.EMPTY_SP)
		enemyPos = level:pointToCell(Class.make(Point, right - 4, bottom - 4))
		treasurePos = level:pointToCell(Class.make(Point, right - 3, bottom - 3))
	elseif roll == 3 then
		Painter.fill(level, left + 2, top + 3, 6, 6, Terrain.WALL)
		Painter.fill(level, left + 3, top + 4, 4, 4, Terrain.EMPTY_SP)
		Painter.fill(level, left + 4, top + 3, 2, 1, Terrain.EMPTY_SP)
		Painter.fill(level, left + 7, top + 5, 1, 2, Terrain.EMPTY_SP)
		enemyPos = level:pointToCell(Class.make(Point, left + 4, bottom - 4))
		treasurePos = level:pointToCell(Class.make(Point, left + 3, bottom - 3))
	end

	--no T1 mobs, only T2+
	local enemy
	local toReturn = Class.make(J.ArrayList)
	local valid = true
	repeat
		enemy = level:createMob()
		valid = true
		for _, cls in VaultLevel.T1Mobs do
			if cls == Class.of(enemy) then
				valid = false
				toReturn:add(Class.of(enemy))
			end
		end
	until valid
	for _, cls in toReturn do
		level:returnMob(cls)
	end

	local tier = 2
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
	level:drop(treasure, treasurePos).type = J.Heap.Type.CHEST

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
	end

	enemy.pos = enemyPos
	level.mobs:add(enemy)
end

--no random items in the center
function VaultSimpleEnemyTreasureRoom:canPlaceItem(p: any, l: any): boolean
	local c = self:center()
	if math.abs(c.x - p.x) <= 2 then
		return false
	end
	if math.abs(c.y - p.y) <= 2 then
		return false
	end
	return VaultRoom.canPlaceItem(self, p, l)
end

return VaultSimpleEnemyTreasureRoom
