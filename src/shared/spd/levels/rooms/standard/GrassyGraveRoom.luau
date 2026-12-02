-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/GrassyGraveRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- paint() and its merge rule. Checked against the compiled original by
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local StandardRoom = J.StandardRoom
local GrassyGraveRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.GrassyGraveRoom", StandardRoom)

function GrassyGraveRoom:merge(l: any, other: any, merge: any, mergeTerrain: number)
	local Terrain = J.Terrain
	if mergeTerrain == Terrain.EMPTY and (Class.isA(other, GrassyGraveRoom) or Class.isA(other, J.PlantsRoom)) then
		StandardRoom.merge(self, l, other, merge, Terrain.GRASS)
	else
		StandardRoom.merge(self, l, other, merge, mergeTerrain)
	end
end

function GrassyGraveRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	Painter.fill(level, self, Terrain.WALL)
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	Painter.fill(level, self, 1, Terrain.GRASS)

	local w = self:width() - 2
	local h = self:height() - 2
	local nGraves = math.max(w, h) // 2

	local index = Random.Int(nGraves)

	local shift = Random.Int(2)
	for i = 0, nGraves - 1 do
		local pos = if w > h
			then self.left + 1 + shift + i * 2 + (self.top + 2 + Random.Int(h - 2)) * level:width()
			else (self.left + 2 + Random.Int(w - 2)) + (self.top + 1 + shift + i * 2) * level:width()
		local item = if i == index then J.Generator.random() else Class.make(J.Gold):random()
		level:drop(item, pos).type = J.Heap.Type.TOMB
	end
end

return GrassyGraveRoom
