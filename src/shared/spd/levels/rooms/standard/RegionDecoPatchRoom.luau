-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/RegionDecoPatchRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes; paint() over its patch. Checked against the compiled
-- original by tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local PatchRoom = J.PatchRoom
local RegionDecoPatchRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.RegionDecoPatchRoom", PatchRoom)

function RegionDecoPatchRoom:minHeight(): number
	return math.max(5, PatchRoom.minHeight(self))
end

function RegionDecoPatchRoom:minWidth(): number
	return math.max(5, PatchRoom.minWidth(self))
end

function RegionDecoPatchRoom:fill(): number
	--fill scales from ~20% at 4x4, to ~30% at 10x10
	local scale = math.min(self:width() * self:height(), 10 * 10)
	local f32 = J.Jm.f32
	return f32(f32(0.20) + f32(scale / f32(1024)))
end

function RegionDecoPatchRoom:clustering(): number
	return 1
end

function RegionDecoPatchRoom:ensurePath(): boolean
	return self.connected:size() > 0
end

function RegionDecoPatchRoom:cleanEdges(): boolean
	return true
end

function RegionDecoPatchRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	self:setupPatch(level)
	self:fillPatch(level, Terrain.REGION_DECO)
end

return RegionDecoPatchRoom
