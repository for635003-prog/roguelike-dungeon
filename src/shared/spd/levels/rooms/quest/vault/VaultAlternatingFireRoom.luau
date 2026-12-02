-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultAlternatingFireRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. canPlaceItem keeps the original's precedence (`a && b || c || d || e`). Checked
-- against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local VaultRoom = J.VaultRoom
local VaultAlternatingFireRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultAlternatingFireRoom", VaultRoom)

function VaultAlternatingFireRoom:paint(level: any)
	local Painter, Terrain, Room = J.Painter, J.Terrain, J.Room

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
	end

	local c = self:center()
	Painter.set(level, c, Terrain.PEDESTAL)

	local i = level:createEquipment(0)
	if i ~= nil then
		level:drop(i, level:pointToCell(c))
	end

	local cell
	local alternate = false
	for x = self.left + 2, self.right - 2 do
		for y = self.top + 2, self.bottom - 2 do
			cell = x + y * level:width()

			if level.map[cell] ~= Terrain.PEDESTAL then
				J.VaultLevel.VaultFlameTrap.setupTrap(level, cell, if alternate then 1 else 0, 2, 1)
			end
			alternate = not alternate
		end
	end
end

function VaultAlternatingFireRoom:canPlaceItem(p: any, l: any): boolean
	return VaultRoom.canPlaceItem(self, p, l) and p.x == self.left + 1
		or p.y == self.top + 1
		or p.x == self.right - 1
		or p.y == self.bottom - 1
end

function VaultAlternatingFireRoom:canPlaceCharacter(_p: any, _l: any): boolean
	return false
end

return VaultAlternatingFireRoom
