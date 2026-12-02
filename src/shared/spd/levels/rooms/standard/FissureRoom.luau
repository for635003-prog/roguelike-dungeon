-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/FissureRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: size categories and minimum sizes; paint(). Checked against the
-- compiled original by tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local FissureRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.FissureRoom", StandardRoom)

function FissureRoom:sizeCatProbs(): any
	return JArray.of(6, 3, 1)
end

function FissureRoom:minHeight(): number
	return math.max(5, StandardRoom.minHeight(self))
end

function FissureRoom:minWidth(): number
	return math.max(5, StandardRoom.minWidth(self))
end

function FissureRoom:paint(level: any)
	local Painter, Terrain, Random, f32 = J.Painter, J.Terrain, J.Random, J.Jm.f32
	Painter.fill(level, self, Terrain.WALL)
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end
	Painter.fill(level, self, 1, Terrain.EMPTY)

	if self:square() <= 25 then
		--just fill in one tile if the room is tiny
		local p = self:center()
		Painter.set(level, p.x, p.y, Terrain.CHASM)
	else
		local smallestDim = math.min(self:width(), self:height())
		local floorW = J.Jm.toInt(math.sqrt(smallestDim))
		--chance for a tile at the edge of the floor to remain a floor tile
		local edgeFloorChance = math.fmod(f32(math.sqrt(smallestDim)), 1)
		--the wider the floor the more edge chances tend toward 50%
		edgeFloorChance = f32(f32(edgeFloorChance + f32((floorW - 1) * f32(0.5))) / floorW)

		for i = self.top + 2, self.bottom - 2 do
			for j = self.left + 2, self.right - 2 do
				local v = math.min(i - self.top, self.bottom - i)
				local h = math.min(j - self.left, self.right - j)
				if math.min(v, h) > floorW or (math.min(v, h) == floorW and Random.Float() > edgeFloorChance) then
					Painter.set(level, j, i, Terrain.CHASM)
				end
			end
		end
	end
end

return FissureRoom
