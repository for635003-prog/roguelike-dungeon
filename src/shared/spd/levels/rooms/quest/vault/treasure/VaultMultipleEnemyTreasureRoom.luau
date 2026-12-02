-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/treasure/VaultMultipleEnemyTreasureRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local VaultTreasureRoom = J.VaultTreasureRoom
local VaultMultipleEnemyTreasureRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.treasure.VaultMultipleEnemyTreasureRoom",
	VaultTreasureRoom
)

function VaultMultipleEnemyTreasureRoom:paint(level: any)
	local Painter, Terrain, Room, Random, PathFinder = J.Painter, J.Terrain, J.Room, J.Random, J.PathFinder
	local GameMath, VaultGhoul = J.GameMath, J.VaultGhoul
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local w = level:width()

	Painter.fill(level, self, Terrain.WALL)

	local entrance = self:entrance()
	entrance:set(Room.Door.Type.REGULAR)

	local c = self:center()

	local treasurePos

	if entrance.x == left or entrance.x == right then
		local areaTop = Jm.toInt(GameMath.gate(top + 1, entrance.y - 2, bottom - 5))
		Painter.fill(level, left + 1, areaTop + 1, 9, 3, Terrain.EMPTY_SP)
		Painter.fill(level, left + 4, areaTop, 3, 5, Terrain.EMPTY_SP)

		local ghoul = Class.make(VaultGhoul)
		ghoul.maxLvl = 0 --no token
		ghoul.pos = c.x + areaTop * w
		level.mobs:add(ghoul)

		ghoul = Class.make(VaultGhoul)
		ghoul.maxLvl = 0 --no token
		ghoul.pos = c.x + (areaTop + 4) * w
		level.mobs:add(ghoul)

		ghoul = Class.make(VaultGhoul)
		if entrance.x == left then
			ghoul.pos = c.x + 1 + (areaTop + 2) * w
			treasurePos = ghoul.pos + 2
		else
			ghoul.pos = c.x - 1 + (areaTop + 2) * w
			treasurePos = ghoul.pos - 2
		end
		level.mobs:add(ghoul)
	else
		local areaLeft = Jm.toInt(GameMath.gate(left + 1, entrance.x - 2, right - 5))
		Painter.fill(level, areaLeft + 1, top + 1, 3, 9, Terrain.EMPTY_SP)
		Painter.fill(level, areaLeft, top + 4, 5, 3, Terrain.EMPTY_SP)

		local ghoul = Class.make(VaultGhoul)
		ghoul.maxLvl = 0 --no token
		ghoul.pos = areaLeft + c.y * w
		level.mobs:add(ghoul)

		ghoul = Class.make(VaultGhoul)
		ghoul.maxLvl = 0 --no token
		ghoul.pos = areaLeft + 4 + c.y * w
		level.mobs:add(ghoul)

		ghoul = Class.make(VaultGhoul)
		if entrance.y == top then
			ghoul.pos = areaLeft + 2 + (c.y + 1) * w
			treasurePos = ghoul.pos + 2 * w
		else
			ghoul.pos = areaLeft + 2 + (c.y - 1) * w
			treasurePos = ghoul.pos - 2 * w
		end
		level.mobs:add(ghoul)
	end

	Painter.set(level, treasurePos, Terrain.PEDESTAL)

	local treasureItem = level:createEquipment(3)
	level:drop(treasureItem, treasurePos).type = J.Heap.Type.CHEST

	local i
	repeat
		i = PathFinder.NEIGHBOURS8[Random.Int(PathFinder.NEIGHBOURS8.length)]
	until level.map[treasurePos + i] ~= Terrain.WALL

	treasureItem = level:createConsumabe(3)
	level:drop(treasureItem, treasurePos + i)
end

function VaultMultipleEnemyTreasureRoom:canConnect(p: any): boolean
	local c = self:center()
	return (math.abs(c.x - p.x) <= 3 or math.abs(c.y - p.y) <= 3) and VaultTreasureRoom.canConnect(self, p)
end

return VaultMultipleEnemyTreasureRoom
