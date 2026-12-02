-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/treasure/VaultFlamePathRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The final int fields LEFT, UP, RIGHT and DOWN (constants) are module locals.
-- Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local VaultTreasureRoom = J.VaultTreasureRoom
local VaultFlamePathRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.treasure.VaultFlamePathRoom",
	VaultTreasureRoom
)

--direction the flames are moving in
local LEFT = 0
local UP = 1
local RIGHT = 2
local DOWN = 3

function VaultFlamePathRoom:paint(level: any)
	local Painter, Terrain, Room, Rect, Random = J.Painter, J.Terrain, J.Room, J.Rect, J.Random
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local w = level:width()

	Painter.fill(level, self, Terrain.WALL)

	local entrance = self:entrance()
	entrance:set(Room.Door.Type.REGULAR)

	local c = self:center()

	local leftSide = Class.make(Rect, left + 1, top + 1, left + 3, bottom - 1)
	local topSide = Class.make(Rect, left + 1, top + 1, right - 1, top + 3)
	local rightSide = Class.make(Rect, right - 3, top + 1, right - 1, bottom - 1)
	local bottomSide = Class.make(Rect, left + 1, bottom - 3, right - 1, bottom - 1)

	local treasure = nil
	if entrance.x == left then
		if entrance.y < c.y then
			self:fillGroup(level, bottomSide, RIGHT)
			self:fillGroup(level, rightSide, UP)
			self:fillGroup(level, topSide, LEFT)
			Painter.set(level, (left + 1) + w * (top + 6), Terrain.EMPTY_SP)
		else
			self:fillGroup(level, topSide, RIGHT)
			self:fillGroup(level, rightSide, DOWN)
			self:fillGroup(level, bottomSide, LEFT)
			Painter.set(level, (left + 1) + w * (top + 4), Terrain.EMPTY_SP)
		end
		treasure = Class.make(Rect, left + 1, top + 5, left + 5, top + 5)
	elseif entrance.y == top then
		if entrance.x < c.x then
			self:fillGroup(level, rightSide, DOWN)
			self:fillGroup(level, bottomSide, LEFT)
			self:fillGroup(level, leftSide, UP)
			Painter.set(level, (left + 6) + w * (top + 1), Terrain.EMPTY_SP)
		else
			self:fillGroup(level, leftSide, DOWN)
			self:fillGroup(level, bottomSide, RIGHT)
			self:fillGroup(level, rightSide, UP)
			Painter.set(level, (left + 4) + w * (top + 1), Terrain.EMPTY_SP)
		end
		treasure = Class.make(Rect, left + 5, top + 1, left + 5, top + 5)
	elseif entrance.x == right then
		if entrance.y < c.y then
			self:fillGroup(level, bottomSide, LEFT)
			self:fillGroup(level, leftSide, UP)
			self:fillGroup(level, topSide, RIGHT)
			Painter.set(level, (right - 1) + w * (top + 6), Terrain.EMPTY_SP)
		else
			self:fillGroup(level, topSide, LEFT)
			self:fillGroup(level, leftSide, DOWN)
			self:fillGroup(level, bottomSide, RIGHT)
			Painter.set(level, (right - 1) + w * (top + 4), Terrain.EMPTY_SP)
		end
		treasure = Class.make(Rect, right - 5, top + 5, right - 1, top + 5)
	elseif entrance.y == bottom then
		if entrance.x < c.x then
			self:fillGroup(level, rightSide, UP)
			self:fillGroup(level, topSide, LEFT)
			self:fillGroup(level, leftSide, DOWN)
			Painter.set(level, (left + 6) + w * (bottom - 1), Terrain.EMPTY_SP)
		else
			self:fillGroup(level, leftSide, UP)
			self:fillGroup(level, topSide, RIGHT)
			self:fillGroup(level, rightSide, DOWN)
			Painter.set(level, (left + 4) + w * (bottom - 1), Terrain.EMPTY_SP)
		end
		treasure = Class.make(Rect, left + 5, bottom - 5, left + 5, bottom - 1)
	end

	Painter.fill(level, treasure.left, treasure.top, treasure:width() + 1, treasure:height() + 1, Terrain.EMPTY_SP)
	local treasurePos = level:pointToCell(Random.element(treasure:getPoints()))
	local treasureItem = level:createEquipment(1)
	level:drop(treasureItem, treasurePos).type = J.Heap.Type.CHEST

	treasureItem = level:findT2SolveItem()
	if treasureItem == nil then
		treasureItem = level:createConsumabe(1)
	end
	repeat
		treasurePos = level:pointToCell(Random.element(treasure:getPoints()))
	until level.heaps:get(treasurePos) == nil
	level:drop(treasureItem, treasurePos)

	repeat
		treasurePos = level:pointToCell(Random.element(treasure:getPoints()))
	until level.heaps:get(treasurePos) == nil
	level:drop(Class.make(J.DwarfToken), treasurePos)
end

-- a fresh offset (0 to 4) no earlier row or column of the group has
local function newOffset(priorOffsets: any): number
	local ofs
	repeat
		ofs = J.Random.Int(5)
	until not priorOffsets:contains(ofs)
	return ofs
end

function VaultFlamePathRoom:fillGroup(level: any, space: any, dir: number)
	local setupTrap = J.VaultLevel.VaultFlameTrap.setupTrap
	local w = level:width()
	local priorOffsets = Class.make(J.ArrayList)
	local ofs
	local delay
	if dir == LEFT then
		for y = space.top, space.bottom do
			ofs = newOffset(priorOffsets)
			delay = 0
			for x = space.right, space.left, -1 do
				setupTrap(level, x + w * y, delay + ofs, 5, 2)
				delay += 1
			end
			priorOffsets:add(ofs)
		end
	elseif dir == RIGHT then
		for y = space.top, space.bottom do
			ofs = newOffset(priorOffsets)
			delay = 0
			for x = space.left, space.right do
				setupTrap(level, x + w * y, delay + ofs, 5, 2)
				delay += 1
			end
			priorOffsets:add(ofs)
		end
	elseif dir == UP then
		for x = space.left, space.right do
			ofs = newOffset(priorOffsets)
			delay = 0
			for y = space.bottom, space.top, -1 do
				setupTrap(level, x + w * y, delay + ofs, 5, 2)
				delay += 1
			end
			priorOffsets:add(ofs)
		end
	elseif dir == DOWN then
		for x = space.left, space.right do
			ofs = newOffset(priorOffsets)
			delay = 0
			for y = space.top, space.bottom do
				setupTrap(level, x + w * y, delay + ofs, 5, 2)
				delay += 1
			end
			priorOffsets:add(ofs)
		end
	end
end

function VaultFlamePathRoom:canConnect(p: any): boolean
	local c = self:center()
	return (math.abs(c.x - p.x) > 1 and math.abs(c.y - p.y) > 1) and VaultTreasureRoom.canConnect(self, p)
end

return VaultFlamePathRoom
