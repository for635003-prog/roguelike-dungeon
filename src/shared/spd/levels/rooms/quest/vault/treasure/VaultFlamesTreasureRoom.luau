-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/treasure/VaultFlamesTreasureRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultTreasureRoom = J.VaultTreasureRoom
local VaultFlamesTreasureRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.treasure.VaultFlamesTreasureRoom",
	VaultTreasureRoom
)

function VaultFlamesTreasureRoom:paint(level: any)
	local Painter, Terrain, Room, Random = J.Painter, J.Terrain, J.Room, J.Random
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local w = level:width()

	Painter.fill(level, self, Terrain.WALL)

	Painter.fillEllipse(level, self, 2, Terrain.EMPTY)

	local c = self:center()

	local cc = level:pointToCell(c)
	local treasurePositions = JArray.of(cc - 3 * w, cc + 3, cc + 3 * w, cc - 3, cc - 3 * w, cc + 3)

	local treasureIdx
	if self:entrance().x == left then
		treasureIdx = 1
	elseif self:entrance().y == top then
		treasureIdx = 2
	elseif self:entrance().x == right then
		treasureIdx = 3
	else
		treasureIdx = 4
	end
	Painter.set(level, treasurePositions[treasureIdx - 1], Terrain.PEDESTAL)
	Painter.set(level, treasurePositions[treasureIdx], Terrain.PEDESTAL)
	Painter.set(level, treasurePositions[treasureIdx + 1], Terrain.PEDESTAL)

	local treasureItem = level:createEquipment(2)
	level:drop(treasureItem, treasurePositions[treasureIdx]).type = J.Heap.Type.CHEST

	for x = left + 2, right - 2 do
		for y = top + 2, bottom - 2 do
			local cell = x + w * y
			if level.map[cell] == Terrain.EMPTY then
				J.VaultLevel.VaultFlameTrap.setupTrap(level, x + w * y, 1, 1, 1)
			end
		end
	end

	if math.abs(c.x - self:entrance().x) <= 1 or math.abs(c.y - self:entrance().y) <= 1 then
		Painter.drawInside(level, self, self:entrance(), 1, Terrain.EMPTY)
	else
		Painter.drawInside(level, self, self:entrance(), 2, Terrain.EMPTY)
	end

	treasureItem = level:findT3SolveItem()
	if treasureItem == nil then
		treasureItem = level:createConsumabe(2)
	end
	if Random.Int(2) == 0 then
		level:drop(treasureItem, treasurePositions[treasureIdx - 1])
		level:drop(Class.make(J.DwarfToken), treasurePositions[treasureIdx + 1])
	else
		level:drop(Class.make(J.DwarfToken), treasurePositions[treasureIdx - 1])
		level:drop(treasureItem, treasurePositions[treasureIdx + 1])
	end

	level:addItemToSpawn(Class.make(J.PotionOfPurity))

	self:entrance():set(Room.Door.Type.REGULAR)
end

function VaultFlamesTreasureRoom:canPlaceGrass(_p: any): boolean
	return false --no grass to obstruct vision
end

function VaultFlamesTreasureRoom:canConnect(p: any): boolean
	local c = self:center()
	return (math.abs(c.x - p.x) <= 2 or math.abs(c.y - p.y) <= 2) and VaultTreasureRoom.canConnect(self, p)
end

return VaultFlamesTreasureRoom
