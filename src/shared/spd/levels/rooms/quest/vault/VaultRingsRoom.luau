-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultRingsRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Random.shuffle(int[]) is Random.shuffle. Checked against the original's vault by
-- tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultRoom = J.VaultRoom
local VaultRingsRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultRingsRoom", VaultRoom)

function VaultRingsRoom:paint(level: any)
	local Painter, Terrain, Room, Point, Random = J.Painter, J.Terrain, J.Room, J.Point, J.Random
	local Char = J.Char
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	Painter.fill(level, left + 2, top + 2, 3, 3, Terrain.WALL)
	Painter.fill(level, right - 4, top + 2, 3, 3, Terrain.WALL)
	Painter.fill(level, left + 2, bottom - 4, 3, 3, Terrain.WALL)
	Painter.fill(level, right - 4, bottom - 4, 3, 3, Terrain.WALL)

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
	end

	local nextToEntry = false
	for r in self.connected do
		if r:isEntrance() then
			nextToEntry = true
		end
	end

	local enemy
	local valid
	local toReturn = Class.make(J.ArrayList)
	repeat
		valid = true
		enemy = level:createMob()
		--no space for large enemies
		if Char.hasProp(enemy, Char.Property.LARGE) then
			valid = false
		end
		--only T1 enemies next to entrance
		if nextToEntry and not (Class.isA(enemy, J.VaultSkeleton) or Class.isA(enemy, J.VaultDM100)) then
			valid = false
		end
		if not valid then
			toReturn:add(Class.of(enemy))
		end
	until valid
	repeat
		enemy.pos = level:pointToCell(self:random(1))
	until level.map[enemy.pos] ~= Terrain.WALL
	enemy.state = enemy.WANDERING
	level.mobs:add(enemy)

	local wanderPositions = JArray.of(
		level:pointToCell(Class.make(Point, left + 1, top + 1)),
		level:pointToCell(Class.make(Point, left + 1, top + 5)),
		level:pointToCell(Class.make(Point, left + 1, top + 9)),
		level:pointToCell(Class.make(Point, left + 5, top + 1)),
		level:pointToCell(Class.make(Point, left + 5, top + 5)),
		level:pointToCell(Class.make(Point, left + 5, top + 9)),
		level:pointToCell(Class.make(Point, left + 9, top + 1)),
		level:pointToCell(Class.make(Point, left + 9, top + 5)),
		level:pointToCell(Class.make(Point, left + 9, top + 9))
	)
	Random.shuffle(wanderPositions)
	enemy:setupStealthGameplayWanderPositions(wanderPositions, 0)

	for _, cls in toReturn do
		level:returnMob(cls)
	end
end

return VaultRingsRoom
