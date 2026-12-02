-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/CirclePitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, size categories and paint(). Checked against the compiled original
-- by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local CirclePitRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.CirclePitRoom", StandardRoom)

function CirclePitRoom:minWidth(): number
	return math.max(8, StandardRoom.minWidth(self))
end

function CirclePitRoom:minHeight(): number
	return math.max(8, StandardRoom.minHeight(self))
end

function CirclePitRoom:sizeCatProbs(): any
	return JArray.of(4, 2, 1)
end

function CirclePitRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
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

	--50/100% chance based on size
	if self.sizeCat ~= StandardRoom.SizeCategory.NORMAL and Random.Int(4 - self:sizeFactor()) == 0 then
		while true do
			--draw line from center (plus or minus one in each DIR) to side
			local center = self:center()
			center.x += Random.IntRange(-1, 1)
			center.y += Random.IntRange(-1, 1)
			local edge = Class.make(J.Point, center)
			local side = Random.Int(4)
			if side == 0 then
				edge.x = self.left
			elseif side == 1 then
				edge.y = self.top
			elseif side == 2 then
				edge.x = self.right
			elseif side == 3 then
				edge.y = self.bottom
			end

			local valid = true
			for _, door in self.connected:values() do
				if door:equals(edge) then
					valid = false
				end
			end

			if valid then
				Painter.drawLine(level, edge, center, Terrain.REGION_DECO_ALT)
				Painter.drawInside(level, self, edge, 1, Terrain.EMPTY_SP)
				Painter.set(level, edge, Terrain.WALL)
				--TODO pick a random cell to make empty_sp?
			end
			break
		end
	end
end

return CirclePitRoom
