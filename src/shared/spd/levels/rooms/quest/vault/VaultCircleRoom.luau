-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultCircleRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class (the original's commented-out third pattern stays a comment). Checked against
-- the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local f32 = J.Jm.f32

local VaultRoom = J.VaultRoom
local VaultCircleRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultCircleRoom", VaultRoom)

function VaultCircleRoom:paint(level: any)
	local Painter, Terrain, Room = J.Painter, J.Terrain, J.Room

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 2, Terrain.EMPTY)

	Painter.fill(level, self, 4, 1, 4, 1, Terrain.EMPTY)
	Painter.fill(level, self, 1, 4, 1, 4, Terrain.EMPTY)

	Painter.set(level, self:center(), Terrain.PEDESTAL)

	local sentry = Class.make(J.VaultSentry)
	sentry.pos = level:pointToCell(self:center())
	sentry.afterScanCooldown = 2

	sentry.scanLength = f32(4.49)

	local w = level:width()
	local pos = sentry.pos

	local roll = J.Random.Int(3)
	if roll == 0 then
		sentry.scanWidth = 90

		sentry.scanDirs = JArray.of(
			JArray.of(pos - 1),
			JArray.of(pos - 1 - w),
			JArray.of(pos - w),
			JArray.of(pos + 1 - w),
			JArray.of(pos + 1),
			JArray.of(pos + 1 + w),
			JArray.of(pos + w),
			JArray.of(pos + w - 1)
		)
	elseif roll == 1 or roll == 2 then
		sentry.scanWidth = 45
		sentry.scanDirs = JArray.of(
			JArray.of(pos - 2, pos + 2),
			JArray.of(pos - 2 - w, pos + 2 + w),
			JArray.of(pos - 2 - 2 * w, pos + 2 + 2 * w),
			JArray.of(pos - 1 - 2 * w, pos + 1 + 2 * w),
			JArray.of(pos - 2 * w, pos + 2 * w),
			JArray.of(pos + 1 - 2 * w, pos - 1 + 2 * w),
			JArray.of(pos + 2 - 2 * w, pos - 2 + 2 * w),
			JArray.of(pos + 2 - w, pos - 2 + w)
		)
		--removed, too difficult
		--[[case 3:
			sentry.scanWidth = 22.5f;

			sentry.scanDirs = new int[][]{
					new int[]{sentry.pos-3, sentry.pos-3*w, sentry.pos+3, sentry.pos+3*w},
					new int[]{sentry.pos-3-1*w, sentry.pos+1-3*w, sentry.pos+3+1*w, sentry.pos-1+3*w},
					new int[]{sentry.pos-3-2*w, sentry.pos+2-3*w, sentry.pos+3+2*w, sentry.pos-2+3*w},
					new int[]{sentry.pos-3-3*w, sentry.pos+3-3*w, sentry.pos+3+3*w, sentry.pos-3+3*w},
					new int[]{sentry.pos-2-3*w, sentry.pos+3-2*w, sentry.pos+2+3*w, sentry.pos-3+2*w},
					new int[]{sentry.pos-1-3*w, sentry.pos+3-1*w, sentry.pos+1+3*w, sentry.pos-3+1*w},
			};
			break;]]
	end

	level.mobs:add(sentry)

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
		Painter.drawInside(level, self, door, 4, Terrain.EMPTY)
	end
end

function VaultCircleRoom:canPlaceCharacter(_p: any, _l: any): boolean
	return false
end

return VaultCircleRoom
