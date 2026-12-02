-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/ChasmRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: size categories, minimum sizes, its patch settings, paint() and its merge rule.
-- Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local PatchRoom = J.PatchRoom
local ChasmRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.ChasmRoom", PatchRoom)

function ChasmRoom:sizeCatProbs(): any
	return JArray.of(4, 2, 1)
end

function ChasmRoom:minHeight(): number
	return math.max(5, PatchRoom.minHeight(self))
end

function ChasmRoom:minWidth(): number
	return math.max(5, PatchRoom.minWidth(self))
end

function ChasmRoom:fill(): number
	--fill scales from ~30% at 4x4, to ~60% at 18x18
	-- normal   ~30% to ~40%
	-- large    ~40% to ~50%
	-- giant    ~50% to ~60%
	local scale = math.min(self:width() * self:height(), 18 * 18)
	local f32 = J.Jm.f32
	return f32(f32(0.30) + f32(scale / f32(1024)))
end

function ChasmRoom:clustering(): number
	return 1
end

function ChasmRoom:ensurePath(): boolean
	return self.connected:size() > 0
end

function ChasmRoom:cleanEdges(): boolean
	return true
end

function ChasmRoom:merge(l: any, other: any, merge: any, mergeTerrain: number)
	local Terrain = J.Terrain
	if mergeTerrain == Terrain.EMPTY and (Class.isA(other, ChasmRoom) or Class.isA(other, J.PlatformRoom)) then
		PatchRoom.merge(self, l, other, merge, Terrain.CHASM)
		J.Painter.set(l, self.connected:get(other), Terrain.EMPTY)
	else
		PatchRoom.merge(self, l, other, merge, mergeTerrain)
	end
end

function ChasmRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	self:setupPatch(level)
	self:fillPatch(level, Terrain.CHASM)
end

return ChasmRoom
