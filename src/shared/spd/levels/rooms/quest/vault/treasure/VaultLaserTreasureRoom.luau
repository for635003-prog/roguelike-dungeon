-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/treasure/VaultLaserTreasureRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Each of the original's laser blocks is one call of the local addLaser. Checked
-- against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local VaultTreasureRoom = J.VaultTreasureRoom
local VaultLaserTreasureRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.treasure.VaultLaserTreasureRoom",
	VaultTreasureRoom
)

-- a VaultLaser at pos firing at pos + dir, on a pedestal
local function addLaser(level: any, pos: number, dir: number, curCooldown: number, afterShotCooldown: number)
	local sentry = Class.make(J.VaultLaser)
	sentry.pos = pos
	sentry.laserDirs = JArray.of(sentry.pos + dir)
	sentry.curCooldown = curCooldown
	sentry.afterShotCooldown = afterShotCooldown
	sentry.giveWarning = false
	J.Painter.set(level, sentry.pos, J.Terrain.PEDESTAL)
	level.mobs:add(sentry)
end

function VaultLaserTreasureRoom:paint(level: any)
	local Painter, Terrain, Room, Rect, Random = J.Painter, J.Terrain, J.Room, J.Rect, J.Random
	local GameMath = J.GameMath
	local INT_MAX = Jm.INT_MAX
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local w = level:width()

	Painter.fill(level, self, Terrain.WALL)

	local entrance = self:entrance()
	entrance:set(Room.Door.Type.REGULAR)

	local itemPlace

	if entrance.x == left or entrance.x == right then
		local areaTop = Jm.toInt(GameMath.gate(top + 2, entrance.y - 2, bottom - 6))
		Painter.fill(level, left + 1, areaTop, 9, 5, Terrain.EMPTY)
		if entrance.x == left then
			itemPlace = Class.make(Rect, right - 1, areaTop, right - 1, areaTop + 4)
			for x = right - 2, left + 2, -1 do
				addLaser(level, x + w * (areaTop - 1), w, right - x, 3)

				--second row is only visual, to avoid double damage
				addLaser(level, x + w * (areaTop + 5), -w, INT_MAX, INT_MAX)
			end
		else
			itemPlace = Class.make(Rect, left + 1, areaTop, left + 1, areaTop + 4)
			for x = left + 2, right - 2 do
				addLaser(level, x + w * (areaTop - 1), w, x - left, 3)

				--second row is only visual, to avoid double damage
				addLaser(level, x + w * (areaTop + 5), -w, INT_MAX, INT_MAX)
			end
		end
	else
		local areaLeft = Jm.toInt(GameMath.gate(left + 2, entrance.x - 2, right - 6))
		Painter.fill(level, areaLeft, top + 1, 5, 9, Terrain.EMPTY)
		if entrance.y == top then
			itemPlace = Class.make(Rect, areaLeft, bottom - 1, areaLeft + 4, bottom - 1)
			for y = bottom - 2, top + 2, -1 do
				addLaser(level, areaLeft - 1 + w * y, 1, bottom - y, 3)

				--second row is only visual, to avoid double damage
				addLaser(level, areaLeft + 5 + w * y, -1, INT_MAX, INT_MAX)
			end
		else
			itemPlace = Class.make(Rect, areaLeft, top + 1, areaLeft + 4, top + 1)
			for y = top + 2, bottom - 2 do
				addLaser(level, areaLeft - 1 + w * y, 1, y - top, 3)

				--second row is only visual, to avoid double damage
				addLaser(level, areaLeft + 5 + w * y, -1, INT_MAX, INT_MAX)
			end
		end
	end

	Painter.drawInside(level, self, entrance, 1, Terrain.EMPTY)

	Painter.fill(level, itemPlace.left, itemPlace.top, itemPlace:width() + 1, itemPlace:height() + 1, Terrain.EMPTY_SP)
	local treasurePos = level:pointToCell(Random.element(itemPlace:getPoints()))
	local treasureItem = level:createEquipment(1)
	level:drop(treasureItem, treasurePos).type = J.Heap.Type.CHEST

	treasureItem = level:findT2SolveItem()
	if treasureItem == nil then
		treasureItem = level:createConsumabe(1)
	end
	repeat
		treasurePos = level:pointToCell(Random.element(itemPlace:getPoints()))
	until level.heaps:get(treasurePos) == nil
	level:drop(treasureItem, treasurePos)

	repeat
		treasurePos = level:pointToCell(Random.element(itemPlace:getPoints()))
	until level.heaps:get(treasurePos) == nil
	level:drop(Class.make(J.DwarfToken), treasurePos)
end

return VaultLaserTreasureRoom
