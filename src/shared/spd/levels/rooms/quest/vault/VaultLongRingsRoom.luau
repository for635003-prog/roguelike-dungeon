-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultLongRingsRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. canConnect(Room) is canConnectRoom (Room's naming, docs/PORTING.md section 9);
-- the private randomWander is a module local. Checked against the original's vault by
-- tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultLongRoom = J.VaultLongRoom
local VaultLongRingsRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultLongRingsRoom", VaultLongRoom)

-- private int randomWander(Level level, int previous)
local function randomWander(self: any, level: any, previous: number): number
	local Terrain = J.Terrain
	local pos
	repeat
		pos = level:pointToCell(self:random(1))
	until not (
			level.map[pos] == Terrain.WALL
			or level.map[pos] == Terrain.WALL_DECO
			or level:distance(pos, previous) < 6
		)
	return pos
end

function VaultLongRingsRoom:paint(level: any)
	local Painter, Terrain, Room = J.Painter, J.Terrain, J.Room

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	Painter.fill(level, self, 4, Terrain.WALL)

	if self:wide() then
		Painter.fill(level, self, 8, 4, 8, 4, Terrain.EMPTY)
	else
		Painter.fill(level, self, 4, 8, 4, 8, Terrain.EMPTY)
	end

	local c = self:center()
	local i = level:findPrizeItem(J.EquipableItem)
	if i ~= nil then
		level:drop(i, level:pointToCell(c))
	end

	--two enemies
	for _ = 0, 1 do
		local enemy = level:createMob()
		local wanderPositions = JArray.new(20, 0)
		wanderPositions[0] = randomWander(self, level, -1)

		for idx = 1, wanderPositions.length - 1 do
			wanderPositions[idx] = randomWander(self, level, wanderPositions[idx - 1])
		end

		enemy.pos = wanderPositions[0]
		enemy:setupStealthGameplayWanderPositions(wanderPositions, 0)
		enemy.state = enemy.WANDERING
		level.mobs:add(enemy)
	end

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
	end
end

function VaultLongRingsRoom:canConnectRoom(r: any): boolean
	--more difficult rooms can't be adjacent to the entrance
	return VaultLongRoom.canConnectRoom(self, r) and not Class.isA(r, J.VaultEntranceRoom)
end

return VaultLongRingsRoom
