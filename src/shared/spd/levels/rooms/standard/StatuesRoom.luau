-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/StatuesRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, size categories and paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local StatuesRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StatuesRoom", StandardRoom)

function StatuesRoom:minWidth(): number
	return math.max(7, StandardRoom.minWidth(self))
end

function StatuesRoom:minHeight(): number
	return math.max(7, StandardRoom.minHeight(self))
end

function StatuesRoom:sizeCatProbs(): any
	return JArray.of(9, 3, 1)
end

function StatuesRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	local rows = (self:width() + 1) // 6
	local cols = (self:height() + 1) // 6

	local w = (self:width() - 4 - (rows - 1)) // rows
	local h = (self:height() - 4 - (cols - 1)) // cols

	local Wspacing = if rows % 2 == self:width() % 2 then 2 else 1
	local Hspacing = if cols % 2 == self:height() % 2 then 2 else 1

	local Carpet = J.Carpet

	for x = 0, rows - 1 do
		for y = 0, cols - 1 do
			local left = self.left + 2 + (x * (w + Wspacing))
			local top = self.top + 2 + (y * (h + Hspacing))

			Painter.fill(level, left, top, w, h, Terrain.CUSTOM_DECO_EMPTY)

			Painter.set(level, left, top, Terrain.STATUE)
			Painter.set(level, left + w - 1, top, Terrain.STATUE)
			Painter.set(level, left, top + h - 1, Terrain.STATUE)
			Painter.set(level, left + w - 1, top + h - 1, Terrain.STATUE)

			local carpet = Class.make(Carpet)
			carpet:setRect(left, top, w, h)
			carpet:overrideTile(0, 0, Carpet.CITY_STATUE_TL)
			carpet:overrideTile(carpet.tileW - 1, 0, Carpet.CITY_STATUE_TR)
			carpet:overrideTile(0, carpet.tileH - 1, Carpet.CITY_STATUE_BL)
			carpet:overrideTile(carpet.tileW - 1, carpet.tileH - 1, Carpet.CITY_STATUE_BR)
			level.customTiles:add(carpet)

			--place a flaming pedestal or entrance/exit in the center
			if w >= 5 and h >= 5 or ((self:isEntrance() or self:isExit()) and rows == 1 and cols == 1) then
				local cx = left + w // 2
				if w % 2 == 0 and Random.Int(2) == 0 then
					cx -= 1
				end
				local cy = top + h // 2
				if h % 2 == 0 and Random.Int(2) == 0 then
					cy -= 1
				end

				if self:isEntrance() and rows == 1 and cols == 1 then
					Painter.set(level, cx, cy, Terrain.ENTRANCE)
					if carpet then
						carpet:overrideTile(level, cx, cy, Carpet.CITY_ENTRANCE)
					end
				elseif self:isExit() and rows == 1 and cols == 1 then
					Painter.set(level, cx, cy, Terrain.EXIT)
					if carpet then
						carpet:overrideTile(level, cx, cy, Carpet.SKIP)
					end
				else
					Painter.set(level, cx, cy, Terrain.REGION_DECO)
					if carpet then
						carpet:overrideTile(level, cx, cy, Carpet.CITY_PEDESTAL)
					end
				end
			end
		end
	end
end

return StatuesRoom
