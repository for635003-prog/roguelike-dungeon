-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultCrossRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultRoom = J.VaultRoom
local VaultCrossRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultCrossRoom", VaultRoom)

function VaultCrossRoom:paint(level: any)
	local Painter, Terrain, Room = J.Painter, J.Terrain, J.Room

	Painter.fill(level, self, Terrain.WALL)

	Painter.fill(level, self, 4, 1, 4, 1, Terrain.EMPTY)
	Painter.fill(level, self, 1, 4, 1, 4, Terrain.EMPTY)

	Painter.set(level, self:center(), Terrain.PEDESTAL)

	local sentry = Class.make(J.VaultSentry)
	sentry.pos = level:pointToCell(self:center())

	sentry.scanLength = 4
	sentry.scanWidth = 90

	sentry.afterScanCooldown = 3

	sentry.scanDirs = JArray.of(
		JArray.of(sentry.pos - 1),
		JArray.of(sentry.pos - level:width()),
		JArray.of(sentry.pos + 1),
		JArray.of(sentry.pos + level:width())
	)

	level.mobs:add(sentry)

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
	end
end

function VaultCrossRoom:canConnect(p: any): boolean
	local c = self:center()
	return (math.abs(c.x - p.x) <= 1 or math.abs(c.y - p.y) <= 1) and VaultRoom.canConnect(self, p)
end

return VaultCrossRoom
