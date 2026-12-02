-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/treasure/VaultBookcaseTreasureRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local VaultTreasureRoom = J.VaultTreasureRoom
local VaultBookcaseTreasureRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.treasure.VaultBookcaseTreasureRoom",
	VaultTreasureRoom
)

function VaultBookcaseTreasureRoom:paint(level: any)
	local Painter, Terrain, Room, Random, PathFinder = J.Painter, J.Terrain, J.Room, J.Random, J.PathFinder
	local GameMath = J.GameMath
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local w = level:width()

	Painter.fill(level, self, Terrain.WALL)

	local entrance = self:entrance()
	entrance:set(Room.Door.Type.REGULAR)

	local firstItem
	local secondItem

	if entrance.x == left or entrance.x == right then
		local bookTop = Jm.toInt(GameMath.gate(top + 1, entrance.y - 2, bottom - 5))
		Painter.fill(level, left + 1, bookTop, 9, 5, Terrain.BOOKSHELF)
		Painter.fill(level, left + 2, bookTop + 1, 3, 3, Terrain.EMPTY_SP)
		Painter.fill(level, left + 6, bookTop + 1, 3, 3, Terrain.EMPTY_SP)
		if entrance.x == left then
			firstItem = (left + 3) + w * (bookTop + 2)
			secondItem = (right - 3) + w * (bookTop + 2)
		else
			firstItem = (right - 3) + w * (bookTop + 2)
			secondItem = (left + 3) + w * (bookTop + 2)
		end
	else
		local bookLeft = Jm.toInt(GameMath.gate(left + 1, entrance.x - 2, right - 5))
		Painter.fill(level, bookLeft, top + 1, 5, 9, Terrain.BOOKSHELF)
		Painter.fill(level, bookLeft + 1, top + 2, 3, 3, Terrain.EMPTY_SP)
		Painter.fill(level, bookLeft + 1, top + 6, 3, 3, Terrain.EMPTY_SP)
		if entrance.y == top then
			firstItem = (bookLeft + 2) + w * (top + 3)
			secondItem = (bookLeft + 2) + w * (bottom - 3)
		else
			firstItem = (bookLeft + 2) + w * (bottom - 3)
			secondItem = (bookLeft + 2) + w * (top + 3)
		end
	end

	Painter.set(level, firstItem, Terrain.PEDESTAL)
	Painter.set(level, secondItem, Terrain.PEDESTAL)

	local treasureItem = level:findPrizeItem()
	if treasureItem ~= nil then
		level:drop(treasureItem, firstItem)
	end

	treasureItem = level:createEquipment(2)
	level:drop(treasureItem, secondItem).type = J.Heap.Type.CHEST

	treasureItem = level:findT3SolveItem()
	if treasureItem == nil then
		treasureItem = level:createConsumabe(2)
	end
	level:drop(treasureItem, secondItem + PathFinder.NEIGHBOURS8[Random.Int(PathFinder.NEIGHBOURS8.length)])

	treasureItem = Class.make(J.DwarfToken)
	level:drop(treasureItem, secondItem + PathFinder.NEIGHBOURS8[Random.Int(PathFinder.NEIGHBOURS8.length)])

	level:addItemToSpawn(Class.make(J.PotionOfLiquidFlame))

	Painter.drawInside(level, self, entrance, 2, Terrain.EMPTY_SP)
end

return VaultBookcaseTreasureRoom
