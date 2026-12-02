-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/treasure/VaultSingleEnemyTreasureRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Random.oneOf(T2Mobs) takes the array's elements, as the varargs call does.
-- Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultTreasureRoom = J.VaultTreasureRoom
local VaultSingleEnemyTreasureRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.treasure.VaultSingleEnemyTreasureRoom",
	VaultTreasureRoom
)

function VaultSingleEnemyTreasureRoom:paint(level: any)
	local Painter, Terrain, Room, Random, PathFinder = J.Painter, J.Terrain, J.Room, J.Random, J.PathFinder
	local w = level:width()

	Painter.fill(level, self, Terrain.WALL)

	Painter.fillEllipse(level, self, 3, Terrain.EMPTY)

	Painter.drawInside(level, self, self:entrance(), 3, Terrain.EMPTY)

	local enemy = J.Reflection.newInstance(Random.oneOf(table.unpack(JArray.toList(J.VaultLevel.T2Mobs))))
	enemy.pos = level:pointToCell(self:center())
	level.mobs:add(enemy)

	local treasurePos
	if self:entrance().x == self.left then
		treasurePos = enemy.pos + 2
		enemy.pos += 1
	elseif self:entrance().y == self.top then
		treasurePos = enemy.pos + 2 * w
		enemy.pos += w
	elseif self:entrance().x == self.right then
		treasurePos = enemy.pos - 2
		enemy.pos -= 1
	else
		treasurePos = enemy.pos - 2 * w
		enemy.pos -= w
	end

	local treasureItem = level:createEquipment(2)
	level:drop(treasureItem, treasurePos).type = J.Heap.Type.CHEST

	local i
	repeat
		i = PathFinder.NEIGHBOURS4[Random.Int(PathFinder.NEIGHBOURS4.length)]
	until not (level.map[treasurePos + i] == Terrain.WALL or treasurePos + i == enemy.pos)

	treasureItem = level:createConsumabe(2)
	level:drop(treasureItem, treasurePos + i)

	self:entrance():set(Room.Door.Type.REGULAR)
end

function VaultSingleEnemyTreasureRoom:canPlaceGrass(_p: any): boolean
	return false --no grass to obstruct vision
end

function VaultSingleEnemyTreasureRoom:canConnect(p: any): boolean
	local c = self:center()
	return (math.abs(c.x - p.x) <= 2 or math.abs(c.y - p.y) <= 2) and VaultTreasureRoom.canConnect(self, p)
end

return VaultSingleEnemyTreasureRoom
