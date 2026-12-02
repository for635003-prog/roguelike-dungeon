-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/StatuesEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over StatuesRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StatuesRoom = J.StatuesRoom
local StatuesEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.StatuesEntranceRoom",
	StatuesRoom
)

function StatuesEntranceRoom:sizeCatProbs(): any
	return JArray.of(3, 1, 0)
end

function StatuesEntranceRoom:isEntrance(): boolean
	return true
end

function StatuesEntranceRoom:paint(level: any)
	StatuesRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local entrance = -1
	if self:width() >= 11 or self:height() >= 11 then
		local c = self:center()
		entrance = level:pointToCell(c)

		local carpetRect = Class.make(J.Rect, c.x - 1, c.y - 1, c.x + 1, c.y + 1)
		if self:width() % 2 == 0 then
			if c.x < (self.left + self.right) / 2 then
				carpetRect.right += 1
			else
				carpetRect.left -= 1
			end
		end
		if self:height() % 2 == 0 then
			if c.y < (self.top + self.bottom) / 2 then
				carpetRect.bottom += 1
			else
				carpetRect.top -= 1
			end
		end

		for _, p in carpetRect:getPoints() do
			if level.map[level:pointToCell(p)] ~= Terrain.STATUE then
				Painter.set(level, p, Terrain.EMPTY_DECO)
			end
		end

		local Carpet = J.Carpet
		local carpet = Class.make(Carpet)
		carpet:setRect(carpetRect.left, carpetRect.top, carpetRect:width() + 1, carpetRect:height() + 1)
		carpet:overrideTile(entrance, level, Carpet.CITY_ENTRANCE)
		level.customTiles:add(0, carpet) --so other carpets are on top of it
	else
		--already have an entrance placed in this case
		for _, p in self:getPoints() do
			if level.map[level:pointToCell(p)] == Terrain.ENTRANCE then
				entrance = level:pointToCell(p)
				break
			end
		end
	end

	Painter.set(level, entrance, Terrain.ENTRANCE)
	level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
end

return StatuesEntranceRoom
