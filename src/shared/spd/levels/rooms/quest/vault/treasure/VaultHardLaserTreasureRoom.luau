-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/treasure/VaultHardLaserTreasureRoom.java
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
local VaultHardLaserTreasureRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.treasure.VaultHardLaserTreasureRoom",
	VaultTreasureRoom
)

-- a VaultLaser at pos firing at pos + dir, on a pedestal
local function addLaser(
	level: any,
	pos: number,
	dir: number,
	curCooldown: number,
	afterShotCooldown: number,
	shots: number
)
	local sentry = Class.make(J.VaultLaser)
	sentry.pos = pos
	sentry.laserDirs = JArray.of(sentry.pos + dir)
	sentry.curCooldown = curCooldown
	sentry.afterShotCooldown = afterShotCooldown
	sentry.shotsAfterCooldown = shots
	sentry.giveWarning = false
	J.Painter.set(level, sentry.pos, J.Terrain.PEDESTAL)
	level.mobs:add(sentry)
end

function VaultHardLaserTreasureRoom:paint(level: any)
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
		local areaTop = Jm.toInt(GameMath.gate(top + 1, entrance.y - 2, bottom - 5))
		Painter.fill(level, left + 1, areaTop, 9, 5, Terrain.EMPTY_SP)
		if entrance.x == left then
			itemPlace = Class.make(Rect, right - 1, areaTop, right - 1, areaTop + 4)
			for x = right - 2, left + 2, -1 do
				addLaser(level, x + w * areaTop, w, right - x, 2, 6)

				--second row is only visual, to avoid double damage
				addLaser(level, x + w * (areaTop + 4), -w, INT_MAX, INT_MAX, 0)
			end
		else
			itemPlace = Class.make(Rect, left + 1, areaTop, left + 1, areaTop + 4)
			for x = left + 2, right - 2 do
				addLaser(level, x + w * areaTop, w, x - left, 2, 6)

				--second row is only visual, to avoid double damage
				addLaser(level, x + w * (areaTop + 4), -w, INT_MAX, INT_MAX, 0)
			end
		end
	else
		local areaLeft = Jm.toInt(GameMath.gate(left + 1, entrance.x - 2, right - 5))
		Painter.fill(level, areaLeft, top + 1, 5, 9, Terrain.EMPTY_SP)
		if entrance.y == top then
			itemPlace = Class.make(Rect, areaLeft, bottom - 1, areaLeft + 4, bottom - 1)
			for y = bottom - 2, top + 2, -1 do
				addLaser(level, areaLeft + w * y, 1, bottom - y, 2, 6)

				--second row is only visual, to avoid double damage
				addLaser(level, areaLeft + 4 + w * y, -1, INT_MAX, INT_MAX, 0)
			end
		else
			itemPlace = Class.make(Rect, areaLeft, top + 1, areaLeft + 4, top + 1)
			for y = top + 2, bottom - 2 do
				addLaser(level, areaLeft + w * y, 1, y - top, 2, 6)

				--second row is only visual, to avoid double damage
				addLaser(level, areaLeft + 4 + w * y, -1, INT_MAX, INT_MAX, 0)
			end
		end
	end

	Painter.fill(level, itemPlace.left, itemPlace.top, itemPlace:width() + 1, itemPlace:height() + 1, Terrain.EMPTY_SP)
	local treasurePos = level:pointToCell(Random.element(itemPlace:getPoints()))
	local treasureItem = level:createEquipment(3)
	level:drop(treasureItem, treasurePos).type = J.Heap.Type.CHEST

	treasureItem = level:createConsumabe(3)
	repeat
		treasurePos = level:pointToCell(Random.element(itemPlace:getPoints()))
	until level.heaps:get(treasurePos) == nil
	level:drop(treasureItem, treasurePos)

	repeat
		treasurePos = level:pointToCell(Random.element(itemPlace:getPoints()))
	until level.heaps:get(treasurePos) == nil
	level:drop(Class.make(J.DwarfToken), treasurePos)

	level:addItemToSpawn(Class.make(J.StoneOfBlink))
end

return VaultHardLaserTreasureRoom
