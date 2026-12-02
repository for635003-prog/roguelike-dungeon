-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/RuinsRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: size categories, its patch settings, paint() and its merge rule. Checked against
-- the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local PatchRoom = J.PatchRoom
local RuinsRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.RuinsRoom", PatchRoom)

function RuinsRoom:sizeCatProbs(): any
	return JArray.of(4, 2, 1)
end

function RuinsRoom:canMerge(_l: any, _other: any, _p: any, _mergeTerrain: number): boolean
	return true
end

function RuinsRoom:fill(): number
	--fill scales from ~30% at 4x4, to ~60% at 18x18
	-- normal   ~30% to ~40%
	-- large    ~40% to ~50%
	-- giant    ~50% to ~60%
	local scale = math.min(self:width() * self:height(), 18 * 18)
	local f32 = J.Jm.f32
	return f32(f32(0.30) + f32(scale / f32(1024)))
end

function RuinsRoom:clustering(): number
	return 0
end

function RuinsRoom:ensurePath(): boolean
	return self.connected:size() > 0
end

function RuinsRoom:cleanEdges(): boolean
	return true
end

function RuinsRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	self:setupPatch(level)

	local patch = self.patch
	local top, bottom, left, right = self.top, self.bottom, self.left, self.right
	for i = top + 1, bottom - 1 do
		for j = left + 1, right - 1 do
			if patch[self:xyToPatchCoords(j, i)] then
				--isolated bits of wall are turned into rubble
				local wall
				if i > top + 1 and i < bottom - 1 and j > left + 1 and j < right - 1 then
					local adjacent = 0
					if patch[self:xyToPatchCoords(j - 1, i)] then
						adjacent += 1
					end
					if patch[self:xyToPatchCoords(j + 1, i)] then
						adjacent += 1
					end
					if patch[self:xyToPatchCoords(j, i - 1)] then
						adjacent += 1
					end
					if patch[self:xyToPatchCoords(j, i + 1)] then
						adjacent += 1
					end
					wall = Random.Int(2) < adjacent
				else
					wall = true
				end
				local cell = i * level:width() + j
				level.map[cell] = if wall then Terrain.WALL else Terrain.REGION_DECO
			end
		end
	end
end

return RuinsRoom
