-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/treasure/VaultManyScansRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultTreasureRoom = J.VaultTreasureRoom
local VaultManyScansRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.treasure.VaultManyScansRoom",
	VaultTreasureRoom
)

function VaultManyScansRoom:paint(level: any)
	local Painter, Terrain, Room, Random, PathFinder = J.Painter, J.Terrain, J.Room, J.Random, J.PathFinder
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY_SP)

	local corners = Class.make(J.ArrayList)
	local w = level:width()
	local c = self:center()
	corners:add(left + 1 + w * (top + 1))
	corners:add(c.x + w * (top + 1))
	corners:add(right - 1 + w * (top + 1))
	corners:add(left + 1 + w * c.y)
	--skip center
	corners:add(right - 1 + w * c.y)
	corners:add(left + 1 + w * (bottom - 1))
	corners:add(c.x + w * (bottom - 1))
	corners:add(right - 1 + w * (bottom - 1))

	local entrance = self:entrance()
	entrance:set(Room.Door.Type.REGULAR)

	for _, cell in corners do
		if level:trueDistance(cell, level:pointToCell(entrance)) >= 2 then
			local sentry = Class.make(J.VaultSentry)
			sentry.pos = cell
			sentry.scanLength = 7
			sentry.scanWidth = 70
			sentry.scanDirs = JArray.of(JArray.of(c.x + w * c.y))
			level.mobs:add(sentry)
		end
	end

	Painter.set(level, c, Terrain.PEDESTAL)
	local treasureItem = level:createEquipment(3)
	level:drop(treasureItem, c.x + w * c.y).type = J.Heap.Type.CHEST

	treasureItem = level:createConsumabe(3)
	level:drop(treasureItem, c.x + w * c.y + PathFinder.NEIGHBOURS8[Random.Int(PathFinder.NEIGHBOURS8.length)])
	level:drop(
		Class.make(J.DwarfToken),
		c.x + w * c.y + PathFinder.NEIGHBOURS8[Random.Int(PathFinder.NEIGHBOURS8.length)]
	)

	level:addItemToSpawn(Class.make(J.PotionOfInvisibility))
end

return VaultManyScansRoom
