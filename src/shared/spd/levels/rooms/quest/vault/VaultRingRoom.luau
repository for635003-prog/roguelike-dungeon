-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultRingRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultRoom = J.VaultRoom
local VaultRingRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultRingRoom", VaultRoom)

function VaultRingRoom:paint(level: any)
	local Painter, Terrain, Room, Point, Random = J.Painter, J.Terrain, J.Room, J.Point, J.Random
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	Painter.fill(level, self, 4, Terrain.WALL)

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
		--only T1 enemies next to entrance
		if nextToEntry and not (Class.isA(enemy, J.VaultSkeleton) or Class.isA(enemy, J.VaultDM100)) then
			valid = false
		end
		if not valid then
			toReturn:add(Class.of(enemy))
		end
	until valid

	local wanderPositions
	if Random.Int(2) == 0 then
		wanderPositions = JArray.of(
			level:pointToCell(Class.make(Point, left + 2, top + 2)),
			level:pointToCell(Class.make(Point, right - 2, top + 2)),
			level:pointToCell(Class.make(Point, right - 2, bottom - 2)),
			level:pointToCell(Class.make(Point, left + 2, bottom - 2))
		)
	else
		wanderPositions = JArray.of(
			level:pointToCell(Class.make(Point, left + 2, bottom - 2)),
			level:pointToCell(Class.make(Point, right - 2, bottom - 2)),
			level:pointToCell(Class.make(Point, right - 2, top + 2)),
			level:pointToCell(Class.make(Point, left + 2, top + 2))
		)
	end

	local idx = Random.Int(4)
	enemy.pos = wanderPositions[idx]
	enemy:setupStealthGameplayWanderPositions(wanderPositions, idx)
	enemy.state = enemy.WANDERING
	level.mobs:add(enemy)

	for _, cls in toReturn do
		level:returnMob(cls)
	end
end

return VaultRingRoom
