-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/RingRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes and size categories; paint() with the centre detail that
-- subclasses replace. Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local RingRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.RingRoom", StandardRoom)

function RingRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 7)
end

function RingRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 7)
end

function RingRoom:sizeCatProbs(): any
	return JArray.of(9, 3, 1)
end

function RingRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local minDim = math.min(self:width(), self:height())
	local passageWidth = math.floor(J.Jm.f32(J.Jm.f32(0.2) * (minDim + 3)))
	Painter.fill(level, self, passageWidth + 1, Terrain.WALL)

	if minDim >= 10 then
		Painter.fill(level, self, passageWidth + 2, self:centerDecoTiles())

		local center = self:center()
		local xDir, yDir = 0, 0

		--prefer to make the door further away if possible
		if Random.Int(2) == 0 then
			if center.x < (self.left + self.right) / 2 then
				xDir = 1
			elseif center.x > (self.left + self.right) / 2 then
				xDir = -1
			else
				xDir = if Random.Int(2) == 0 then 1 else -1
			end
		else
			if center.y < (self.top + self.bottom) / 2 then
				yDir = 1
			elseif center.y > (self.top + self.bottom) / 2 then
				yDir = -1
			else
				yDir = if Random.Int(2) == 0 then 1 else -1
			end
		end

		Painter.set(level, center, Terrain.EMPTY_SP)
		self:placeCenterDetail(level, level:pointToCell(center))
		center.x += xDir
		center.y += yDir
		while level.map[level:pointToCell(center)] ~= Terrain.WALL do
			Painter.set(level, center, Terrain.EMPTY_SP)
			center.x += xDir
			center.y += yDir
		end
		Painter.set(level, center, Terrain.DOOR)
	end

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end
end

function RingRoom:centerDecoTiles(): number
	return J.Terrain.REGION_DECO_ALT
end

function RingRoom:placeCenterDetail(level: any, pos: number)
	level:drop(level:findPrizeItem(), pos)
end

return RingRoom
