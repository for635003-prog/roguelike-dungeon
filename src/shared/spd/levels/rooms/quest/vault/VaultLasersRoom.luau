-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultLasersRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultRoom = J.VaultRoom
local VaultLasersRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultLasersRoom", VaultRoom)

function VaultLasersRoom:paint(level: any)
	local Painter, Terrain, Room, Random = J.Painter, J.Terrain, J.Room, J.Random
	local VaultLaser = J.VaultLaser
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local w = level:width()

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 2, Terrain.EMPTY)

	for _, door in self.connected:values() do
		Painter.drawInside(level, self, door, 2, Terrain.EMPTY)
		door:set(Room.Door.Type.REGULAR)
	end

	for x = left + 2, right - 2 do
		if level.map[x + (top + 1) * w] == Terrain.WALL and level.map[x + (bottom - 1) * w] == Terrain.WALL then
			local laser = Class.make(VaultLaser)
			if Random.Int(2) == 0 then
				local cell = x + w * (top + 1)
				Painter.set(level, cell, Terrain.PEDESTAL)
				laser.laserDirs = JArray.of(cell + w)
				laser.pos = cell
			else
				local cell = x + w * (bottom - 1)
				Painter.set(level, cell, Terrain.PEDESTAL)
				laser.laserDirs = JArray.of(cell - w)
				laser.pos = cell
			end
			laser.afterShotCooldown = Random.IntRange(7, 9)
			laser.curCooldown = Random.IntRange(1, laser.afterShotCooldown)
			level.mobs:add(laser)
		end
	end

	for y = top + 2, bottom - 2 do
		if level.map[left + 1 + y * w] == Terrain.WALL and level.map[right - 1 + y * w] == Terrain.WALL then
			local laser = Class.make(VaultLaser)
			if Random.Int(2) == 0 then
				local cell = left + 1 + w * y
				Painter.set(level, cell, Terrain.PEDESTAL)
				laser.laserDirs = JArray.of(cell + 1)
				laser.pos = cell
			else
				local cell = right - 1 + w * y
				Painter.set(level, cell, Terrain.PEDESTAL)
				laser.laserDirs = JArray.of(cell - 1)
				laser.pos = cell
			end
			laser.afterShotCooldown = Random.IntRange(7, 9)
			laser.curCooldown = Random.IntRange(1, laser.afterShotCooldown)
			level.mobs:add(laser)
		end
	end
end

function VaultLasersRoom:canPlaceCharacter(_p: any, _l: any): boolean
	return false
end

return VaultLasersRoom
