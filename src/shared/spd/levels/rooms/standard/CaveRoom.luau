-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/CaveRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: size categories, minimum sizes, its patch settings and paint(). Checked against
-- the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local PatchRoom = J.PatchRoom
local CaveRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.CaveRoom", PatchRoom)

function CaveRoom:sizeCatProbs(): any
	return JArray.of(4, 2, 1)
end

function CaveRoom:minHeight(): number
	return math.max(5, PatchRoom.minHeight(self))
end

function CaveRoom:minWidth(): number
	return math.max(5, PatchRoom.minWidth(self))
end

function CaveRoom:fill(): number
	--fill scales from ~30% at 4x4, to ~60% at 18x18
	-- normal   ~30% to ~40%
	-- large    ~40% to ~50%
	-- giant    ~50% to ~60%
	local scale = math.min(self:width() * self:height(), 18 * 18)
	local f32 = J.Jm.f32
	return f32(f32(0.30) + f32(scale / f32(1024)))
end

function CaveRoom:clustering(): number
	return 3
end

function CaveRoom:ensurePath(): boolean
	return self.connected:size() > 0
end

function CaveRoom:cleanEdges(): boolean
	return true
end

function CaveRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	self:setupPatch(level)
	self:fillPatch(level, Terrain.WALL)
end

return CaveRoom
