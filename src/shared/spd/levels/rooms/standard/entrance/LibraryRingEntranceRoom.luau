-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/LibraryRingEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the entrance over LibraryRingRoom's paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local LibraryRingRoom = J.LibraryRingRoom
local LibraryRingEntranceRoom = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.LibraryRingEntranceRoom",
	LibraryRingRoom
)

function LibraryRingEntranceRoom:minWidth(): number
	return math.max(13, LibraryRingRoom.minWidth(self))
end

function LibraryRingEntranceRoom:minHeight(): number
	return math.max(13, LibraryRingRoom.minHeight(self))
end

function LibraryRingEntranceRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function LibraryRingEntranceRoom:isEntrance(): boolean
	return true
end

function LibraryRingEntranceRoom:paint(level: any)
	LibraryRingRoom.paint(self, level)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	local Random = J.Random
	Painter.fill(level, self, 5, Terrain.EMPTY_SP)

	local p = self:center()
	Painter.set(level, p, Terrain.ENTRANCE_SP)
	level.transitions:add(
		Class.make(LevelTransition, level, level:pointToCell(p), LevelTransition.Type.REGULAR_ENTRANCE)
	)

	local Carpet = J.Carpet
	local carpet = Class.make(Carpet)
	carpet:setRect(self.left + 5, self.top + 5, self:width() - 10, self:height() - 10)
	carpet:overrideTile(level, p.x, p.y, Carpet.CITY_ENTRANCE)
	level.customTiles:add(carpet)

	local dirX, dirY = 0, 0
	if Random.Int(2) == 0 then
		dirX = if Random.Int(2) == 0 then 1 else -1
	else
		dirY = if Random.Int(2) == 0 then 1 else -1
	end

	p.x += dirX
	p.y += dirY
	while level.map[level:pointToCell(p)] ~= Terrain.EMPTY do
		Painter.set(level, p, Terrain.EMPTY_SP)
		p.x += dirX
		p.y += dirY
	end
end

return LibraryRingEntranceRoom
