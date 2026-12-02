-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/StripedRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: size categories; paint() and its merge rule. Checked against the
-- compiled original by tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local StripedRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StripedRoom", StandardRoom)

function StripedRoom:sizeCatProbs(): any
	return JArray.of(2, 1, 0)
end

function StripedRoom:merge(l: any, other: any, merge: any, mergeTerrain: number)
	local Terrain = J.Terrain
	if Class.isA(other, StripedRoom) and mergeTerrain == Terrain.EMPTY then
		StandardRoom.merge(self, l, other, merge, Terrain.EMPTY_SP)
	else
		StandardRoom.merge(self, l, other, merge, mergeTerrain)
	end
end

function StripedRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	local SizeCategory = StandardRoom.SizeCategory
	Painter.fill(level, self, Terrain.WALL)
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	if self.sizeCat == SizeCategory.NORMAL then
		Painter.fill(level, self, 1, Terrain.EMPTY_SP)
		if self:width() > self:height() or (self:width() == self:height() and Random.Int(2) == 0) then
			for i = self.left + 2, self.right - 1, 2 do
				Painter.fill(level, i, self.top + 1, 1, self:height() - 2, Terrain.HIGH_GRASS)
			end
		else
			for i = self.top + 2, self.bottom - 1, 2 do
				Painter.fill(level, self.left + 1, i, self:width() - 2, 1, Terrain.HIGH_GRASS)
			end
		end
	elseif self.sizeCat == SizeCategory.LARGE then
		local layers = (math.min(self:width(), self:height()) - 1) // 2
		for i = 1, layers do
			Painter.fill(level, self, i, if i % 2 == 1 then Terrain.EMPTY_SP else Terrain.HIGH_GRASS)
		end
	end
end

return StripedRoom
