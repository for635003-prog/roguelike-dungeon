-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/treasure/VaultCircleScanTreasureRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local f32 = J.Jm.f32

local VaultTreasureRoom = J.VaultTreasureRoom
local VaultCircleScanTreasureRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.treasure.VaultCircleScanTreasureRoom",
	VaultTreasureRoom
)

function VaultCircleScanTreasureRoom:paint(level: any)
	local Painter, Terrain, Room, Rect, Random = J.Painter, J.Terrain, J.Room, J.Rect, J.Random
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)

	Painter.fill(level, self, 2, Terrain.EMPTY)

	Painter.fill(level, self, 4, 1, 4, 1, Terrain.EMPTY)
	Painter.fill(level, self, 1, 4, 1, 4, Terrain.EMPTY)

	local entrance = self:entrance()
	entrance:set(Room.Door.Type.REGULAR)
	Painter.drawInside(level, self, entrance, 3, Terrain.EMPTY)

	local c = self:center()

	local clockwise = true

	--place sentry in center
	Painter.set(level, c, Terrain.PEDESTAL)

	local treasure = nil
	local function fillTreasureWall()
		Painter.fill(level, treasure.left, treasure.top, treasure:width() + 1, treasure:height() + 1, Terrain.WALL)
	end
	if entrance.x == left then
		Painter.set(level, c.x + 2, c.y, Terrain.WALL)
		Painter.set(level, c.x + 1, c.y, Terrain.STATUE)
		Painter.set(level, c.x - 1, c.y, Terrain.STATUE)
		treasure = Class.make(Rect, left + 1, c.y - 1, c.x - 2, c.y + 1)
		fillTreasureWall()
		treasure.right -= 1
		if entrance.y < c.y then
			clockwise = false
			treasure.top += 1
		else
			clockwise = true
			treasure.bottom -= 1
		end
	elseif entrance.y == top then
		Painter.set(level, c.x, c.y + 2, Terrain.WALL)
		Painter.set(level, c.x, c.y + 1, Terrain.STATUE)
		Painter.set(level, c.x, c.y - 1, Terrain.STATUE)
		treasure = Class.make(Rect, c.x - 1, top + 1, c.x + 1, top + 3)
		fillTreasureWall()
		treasure.bottom -= 1
		if entrance.x < c.x then
			clockwise = true
			treasure.left += 1
		else
			clockwise = false
			treasure.right -= 1
		end
	elseif entrance.x == right then
		Painter.set(level, c.x - 2, c.y, Terrain.WALL)
		Painter.set(level, c.x - 1, c.y, Terrain.STATUE)
		Painter.set(level, c.x + 1, c.y, Terrain.STATUE)
		treasure = Class.make(Rect, right - 3, c.y - 1, right - 1, c.y + 1)
		fillTreasureWall()
		treasure.left += 1
		if entrance.y < c.y then
			clockwise = true
			treasure.top += 1
		else
			clockwise = false
			treasure.bottom -= 1
		end
	elseif entrance.y == bottom then
		Painter.set(level, c.x, c.y - 2, Terrain.WALL)
		Painter.set(level, c.x, c.y - 1, Terrain.STATUE)
		Painter.set(level, c.x, c.y + 1, Terrain.STATUE)
		treasure = Class.make(Rect, c.x - 1, bottom - 3, c.x + 1, bottom - 1)
		fillTreasureWall()
		treasure.top += 1
		if entrance.x < c.x then
			clockwise = false
			treasure.left += 1
		else
			clockwise = true
			treasure.right -= 1
		end
	end
	Painter.fill(level, treasure.left, treasure.top, treasure:width() + 1, treasure:height() + 1, Terrain.EMPTY_SP)

	local sentry = Class.make(J.VaultSentry)
	sentry.pos = level:pointToCell(c)
	sentry.scanLength = f32(4.49)
	local w = level:width()
	local pos = sentry.pos
	sentry.scanWidth = 45
	sentry.scanDirs = JArray.of(
		JArray.of(pos - 2),
		JArray.of(pos - 2 - w),
		JArray.of(pos - 2 - 2 * w),
		JArray.of(pos - 1 - 2 * w),
		JArray.of(pos - 2 * w),
		JArray.of(pos + 1 - 2 * w),
		JArray.of(pos + 2 - 2 * w),
		JArray.of(pos + 2 - w),
		JArray.of(pos + 2),
		JArray.of(pos + 2 + w),
		JArray.of(pos + 2 + 2 * w),
		JArray.of(pos + 1 + 2 * w),
		JArray.of(pos + 2 * w),
		JArray.of(pos - 1 + 2 * w),
		JArray.of(pos - 2 + 2 * w),
		JArray.of(pos - 2 + w)
	)

	if not clockwise then
		local reverse = JArray.new(sentry.scanDirs.length, nil)
		for i = 0, sentry.scanDirs.length - 1 do
			reverse[i] = sentry.scanDirs[sentry.scanDirs.length - i - 1]
		end
		sentry.scanDirs = reverse
	end

	level.mobs:add(sentry)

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

function VaultCircleScanTreasureRoom:canPlaceGrass(_p: any): boolean
	return false --no grass to obstruct vision
end

function VaultCircleScanTreasureRoom:canConnect(p: any): boolean
	local c = self:center()
	return (math.abs(c.x - p.x) > 1 and math.abs(c.y - p.y) > 1) and VaultTreasureRoom.canConnect(self, p)
end

return VaultCircleScanTreasureRoom
