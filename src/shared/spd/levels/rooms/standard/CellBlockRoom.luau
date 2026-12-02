-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/CellBlockRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: size categories and paint(). The original's nullable Boolean topBottomDoors is
-- nil, true or false. Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local CellBlockRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.CellBlockRoom", StandardRoom)

function CellBlockRoom:sizeCatProbs(): any
	return JArray.of(0, 3, 1)
end

function CellBlockRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)
	Painter.fill(level, self, 3, Terrain.WALL)

	-- a Room, so its width() and height() count both edges
	local internal = Class.make(J.EmptyRoom)
	internal:set(self.left + 3, self.top + 3, self.right - 3, self.bottom - 3)

	local rows = (internal:width() - 1) // 3
	local cols = (internal:height() - 1) // 3

	if internal:height() == 11 then
		cols -= 1
	end
	if internal:width() == 11 then
		rows -= 1
	end

	local w = (internal:width() - 2 - (rows - 1)) // rows
	local h = (internal:height() - 2 - (cols - 1)) // cols

	local Wspacing = if (rows * w + (rows + 1)) == internal:width() then 1 else 2
	local Hspacing = if (cols * h + (cols + 1)) == internal:height() then 1 else 2

	local topBottomDoors: boolean? = rows > cols or (rows == cols and Random.Int(2) == 0)
	if rows == 1 or cols == 1 then
		topBottomDoors = not topBottomDoors
	end
	if rows == 1 and cols == 1 then
		topBottomDoors = nil
	end

	local openRooms = rows * cols
	if openRooms == 9 then
		openRooms -= 1
	end

	--if we're an entrance or exit, one room must be open
	local guaranteeOpenRoom = self:isEntrance() or self:isExit()

	for x = 0, rows - 1 do
		for y = 0, cols - 1 do
			--no center room
			if rows == 3 and cols == 3 and x == 1 and y == 1 then
				continue
			end

			local left = internal.left + 1 + (x * (w + Wspacing))
			local top = internal.top + 1 + (y * (h + Hspacing))

			if Random.Int(w * h) == 0 and (not guaranteeOpenRoom or openRooms > 1) then
				Painter.fill(level, left, top, w, h, Terrain.REGION_DECO)
				openRooms -= 1
			else
				Painter.fill(level, left, top, w, h, Terrain.EMPTY_SP)
			end

			if topBottomDoors == nil then
				local side = Random.Int(4)
				if side == 0 then
					Painter.set(level, internal.left, internal.top + internal:height() // 2, Terrain.DOOR)
				elseif side == 1 then
					Painter.set(level, internal.left + internal:width() // 2, internal.top, Terrain.DOOR)
				elseif side == 2 then
					Painter.set(level, internal.right, internal.top + internal:height() // 2, Terrain.DOOR)
				elseif side == 3 then
					Painter.set(level, internal.left + internal:width() // 2, internal.bottom, Terrain.DOOR)
				end
			elseif topBottomDoors then
				if y == 0 then
					Painter.set(level, left + w // 2, top - 1, Terrain.DOOR)
				elseif y == cols - 1 then
					Painter.set(level, left + w // 2 - 1, top + h, Terrain.DOOR)
				elseif x == 0 then
					Painter.set(level, left - 1, top + h // 2 - 1, Terrain.DOOR)
				elseif x == rows - 1 then
					Painter.set(level, left + w, top + h // 2, Terrain.DOOR)
				end
			elseif not topBottomDoors then
				if x == 0 then
					Painter.set(level, left - 1, top + h // 2 - 1, Terrain.DOOR)
				elseif x == rows - 1 then
					Painter.set(level, left + w, top + h // 2, Terrain.DOOR)
				elseif y == 0 then
					Painter.set(level, left + w // 2, top - 1, Terrain.DOOR)
				elseif y == cols - 1 then
					Painter.set(level, left + w // 2 - 1, top + h, Terrain.DOOR)
				end
			end
		end
	end

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end
end

return CellBlockRoom
