-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/CircleBasinRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes, size categories and odd sizes only; paint(). Checked
-- against the compiled original by tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local PatchRoom = J.PatchRoom
local CircleBasinRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.CircleBasinRoom", PatchRoom)

function CircleBasinRoom:minWidth(): number
	return self.sizeCat.minDim + 1
end
function CircleBasinRoom:minHeight(): number
	return self.sizeCat.minDim + 1
end

function CircleBasinRoom:sizeCatProbs(): any
	return JArray.of(0, 3, 1)
end

--cannot roll even numbers
function CircleBasinRoom:resize(w: number, h: number): any
	PatchRoom.resize(self, w, h)
	if math.fmod(self:width(), 2) == 0 then
		self.right -= 1
	end
	if math.fmod(self:height(), 2) == 0 then
		self.bottom -= 1
	end
	return self
end

function CircleBasinRoom:fill(): number
	return J.Jm.f32(0.5)
end

function CircleBasinRoom:clustering(): number
	return 5
end

function CircleBasinRoom:ensurePath(): boolean
	return false
end

function CircleBasinRoom:cleanEdges(): boolean
	return false
end

function CircleBasinRoom:paint(level: any)
	local Painter, Terrain, Point = J.Painter, J.Terrain, J.Point
	Painter.fill(level, self, Terrain.WALL)
	Painter.fillEllipse(level, self, 1, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
		if door.x == self.left or door.x == self.right then
			Painter.drawInside(level, self, door, self:width() // 2, Terrain.EMPTY)
		else
			Painter.drawInside(level, self, door, self:height() // 2, Terrain.EMPTY)
		end
	end

	Painter.fillEllipse(level, self, 3, Terrain.CHASM)

	local start = Class.make(Point, self.left + self:width() // 2, self.top + 3)
	local finish = Class.make(Point, self.left + self:width() // 2, self.bottom - 3)
	Painter.drawLine(level, start, finish, Terrain.EMPTY_SP)

	start:set(self.left + 3, self.top + self:height() // 2)
	finish:set(self.right - 3, self.top + self:height() // 2)
	Painter.drawLine(level, start, finish, Terrain.EMPTY_SP)

	if self:width() > 11 or self:height() > 11 then
		local center = self:center()
		Painter.fill(level, center.x - 1, center.y - 1, 3, 3, Terrain.EMPTY_SP)
		Painter.set(level, center, Terrain.WALL)
	end

	self:setupPatch(level)

	for i = self.top + 1, self.bottom - 1 do
		for j = self.left + 1, self.right - 1 do
			local cell = i * level:width() + j
			if level.map[cell] == Terrain.EMPTY and self.patch[self:xyToPatchCoords(j, i)] then
				level.map[cell] = Terrain.WATER
				if level.map[cell - level:width()] == Terrain.WALL then
					level.map[cell - level:width()] = Terrain.WALL_DECO
				end
			end
		end
	end
end

return CircleBasinRoom
