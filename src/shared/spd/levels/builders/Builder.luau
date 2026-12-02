-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/builders/Builder.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The protected statics are fields of the class, called as Builder.placeRoom(...). The original
-- mixes float and double here, and rooms sit around (0, 0) while they are placed, so coordinates go
-- negative: every float result is rounded to float32 where Java's is (docs/PORTING.md section 5),
-- Math.tan and Math.atan are math.tan and math.atan on the same doubles, and Math.round is
-- floor(x + 0.5). Checked against the compiled original by tests/spec/rooms.spec.luau
-- (tools/oracle/RoomsOracle.java, and the rooms mode of tools/oracle/levelgen).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32
local INT_MAX = Jm.INT_MAX
local abs, atan, tan, max, min, pi = math.abs, math.atan, math.tan, math.max, math.min, math.pi

local Builder = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.builders.Builder")

--If builders require additional parameters, they should
-- request them in their constructor or other methods

--builders take a list of rooms and returns them as a connected map
--returns null on failure
-- public abstract ArrayList<Room> build(ArrayList<Room> rooms);

function Builder.findNeighbours(rooms: any)
	local ra = rooms:toArray()
	for i = 0, ra.length - 2 do
		for j = i + 1, ra.length - 1 do
			ra[i]:addNeigbour(ra[j])
		end
	end
end

--returns a rectangle representing the maximum amount of free space from a specific start point
function Builder.findFreeSpace(start: any, collision: any, maxSize: number): any
	local space = Class.make(J.Rect, start.x - maxSize, start.y - maxSize, start.x + maxSize, start.y + maxSize)

	--shallow copy
	local colliding = Class.make(J.ArrayList, collision)
	repeat
		--remove empty rooms and any rooms we aren't currently overlapping
		local it = colliding:iterator()
		while it:hasNext() do
			local room = it:next()
			--if not colliding
			if
				room:isEmpty()
				or max(space.left, room.left) >= min(space.right, room.right)
				or max(space.top, room.top) >= min(space.bottom, room.bottom)
			then
				it:remove()
			end
		end

		--iterate through all rooms we are overlapping, and find the closest one to the start
		local closestRoom = nil
		local closestDiff = f32(INT_MAX)
		local inside
		local curDiff = Class.make(J.Point)
		for _, curRoom in colliding do
			curDiff.x, curDiff.y = 0, 0
			inside = true

			if start.x <= curRoom.left then
				inside = false
				curDiff.x = curRoom.left - start.x
			elseif start.x >= curRoom.right then
				inside = false
				curDiff.x = start.x - curRoom.right
			end

			if start.y <= curRoom.top then
				inside = false
				curDiff.y = curRoom.top - start.y
			elseif start.y >= curRoom.bottom then
				inside = false
				curDiff.y = start.y - curRoom.bottom
			end

			--start point is inside of room, return empty space
			if inside then
				space:set(start.x, start.y, start.x, start.y)
				return space
			end

			if curDiff:length() < closestDiff then
				closestDiff = curDiff:length()
				closestRoom = curRoom
			end
		end

		local wDiff, hDiff
		if closestRoom ~= nil then
			wDiff = INT_MAX
			if closestRoom.left >= start.x then
				wDiff = (space.right - closestRoom.left) * (space:height() + 1)
			elseif closestRoom.right <= start.x then
				wDiff = (closestRoom.right - space.left) * (space:height() + 1)
			end

			hDiff = INT_MAX
			if closestRoom.top >= start.y then
				hDiff = (space.bottom - closestRoom.top) * (space:width() + 1)
			elseif closestRoom.bottom <= start.y then
				hDiff = (closestRoom.bottom - space.top) * (space:width() + 1)
			end

			--reduce by as little as possible to resolve the collision
			if wDiff < hDiff or wDiff == hDiff and J.Random.Int(2) == 0 then
				if closestRoom.left >= start.x and closestRoom.left < space.right then
					space.right = closestRoom.left
				end
				if closestRoom.right <= start.x and closestRoom.right > space.left then
					space.left = closestRoom.right
				end
			else
				if closestRoom.top >= start.y and closestRoom.top < space.bottom then
					space.bottom = closestRoom.top
				end
				if closestRoom.bottom <= start.y and closestRoom.bottom > space.top then
					space.top = closestRoom.bottom
				end
			end
			colliding:remove(closestRoom)
		else
			colliding:clear()
		end

	--loop until we are no longer colliding with any rooms
	until colliding:isEmpty()

	return space
end

local A = 180 / pi

--returns the angle in degrees made by the centerpoints of 2 rooms, with 0 being straight up.
function Builder.angleBetweenRooms(from: any, to: any): number
	local PointF = J.PointF
	local fromCenter = Class.make(PointF, (from.left + from.right) / 2, (from.top + from.bottom) / 2)
	local toCenter = Class.make(PointF, (to.left + to.right) / 2, (to.top + to.bottom) / 2)
	return Builder.angleBetweenPoints(fromCenter, toCenter)
end

function Builder.angleBetweenPoints(from: any, to: any): number
	-- float / float, widened to double
	local m = f32(f32(to.y - from.y) / f32(to.x - from.x))

	local angle = f32(A * (atan(m) + pi / 2.0))
	if from.x > to.x then
		angle = f32(angle - 180)
	end
	return angle
end

--Attempts to place a room such that the angle between the center of the previous room
-- and it matches the given angle ([0-360), where 0 is straight up) as closely as possible.
--Note that getting an exactly correct angle is harder the closer that angle is to diagonal.
--Returns the exact angle between the centerpoints of the two rooms, or -1 if placement fails.
function Builder.placeRoom(collision: any, prev: any, next: any, angle: number): number
	local Room = J.Room
	local Point = J.Point

	--wrap angle around to always be [0-360)
	angle = math.fmod(angle, 360)
	if angle < 0 then
		angle = f32(angle + 360)
	end

	local prevCenter = Class.make(J.PointF, (prev.left + prev.right) / 2, (prev.top + prev.bottom) / 2)

	-- calculating using y = mx+b, straight line formula
	local m = tan(angle / A + pi / 2.0)
	local b = prevCenter.y - m * prevCenter.x

	--using the line equation, we find the point along the prev room where the line exists
	local start, direction
	if abs(m) >= 1 then
		if angle < 90 or angle > 270 then
			direction = Room.TOP
			start = Class.make(Point, Jm.round((prev.top - b) / m), prev.top)
		else
			direction = Room.BOTTOM
			start = Class.make(Point, Jm.round((prev.bottom - b) / m), prev.bottom)
		end
	else
		if angle < 180 then
			direction = Room.RIGHT
			start = Class.make(Point, prev.right, Jm.round(m * prev.right + b))
		else
			direction = Room.LEFT
			start = Class.make(Point, prev.left, Jm.round(m * prev.left + b))
		end
	end

	--cap it to a valid connection point for most rooms
	local GameMath = J.GameMath
	if direction == Room.TOP or direction == Room.BOTTOM then
		start.x = Jm.toInt(GameMath.gate(prev.left + 1, start.x, prev.right - 1))
	else
		start.y = Jm.toInt(GameMath.gate(prev.top + 1, start.y, prev.bottom - 1))
	end

	--space checking
	local space = Builder.findFreeSpace(start, collision, max(next:maxWidth(), next:maxHeight()))
	if not next:setSizeWithLimit(space:width() + 1, space:height() + 1) then
		return -1
	end

	--find the ideal center for this new room using the line equation and known dimensions
	local targetCenter = Class.make(J.PointF)
	if direction == Room.TOP then
		targetCenter.y = f32(prev.top - (next:height() - 1) / 2)
		targetCenter.x = f32((targetCenter.y - b) / m)
		next:setPos(Jm.round(f32(targetCenter.x - (next:width() - 1) / 2)), prev.top - (next:height() - 1))
	elseif direction == Room.BOTTOM then
		targetCenter.y = f32(prev.bottom + (next:height() - 1) / 2)
		targetCenter.x = f32((targetCenter.y - b) / m)
		next:setPos(Jm.round(f32(targetCenter.x - (next:width() - 1) / 2)), prev.bottom)
	elseif direction == Room.RIGHT then
		targetCenter.x = f32(prev.right + (next:width() - 1) / 2)
		targetCenter.y = f32(m * targetCenter.x + b)
		next:setPos(prev.right, Jm.round(f32(targetCenter.y - (next:height() - 1) / 2)))
	elseif direction == Room.LEFT then
		targetCenter.x = f32(prev.left - (next:width() - 1) / 2)
		targetCenter.y = f32(m * targetCenter.x + b)
		next:setPos(prev.left - (next:width() - 1), Jm.round(f32(targetCenter.y - (next:height() - 1) / 2)))
	end

	--perform connection bounds and target checking, move the room if necessary
	if direction == Room.TOP or direction == Room.BOTTOM then
		if next.right < prev.left + 2 then
			next:shift(prev.left + 2 - next.right, 0)
		elseif next.left > prev.right - 2 then
			next:shift(prev.right - 2 - next.left, 0)
		end

		if next.right > space.right then
			next:shift(space.right - next.right, 0)
		elseif next.left < space.left then
			next:shift(space.left - next.left, 0)
		end
	else
		if next.bottom < prev.top + 2 then
			next:shift(0, prev.top + 2 - next.bottom)
		elseif next.top > prev.bottom - 2 then
			next:shift(0, prev.bottom - 2 - next.top)
		end

		if next.bottom > space.bottom then
			next:shift(0, space.bottom - next.bottom)
		elseif next.top < space.top then
			next:shift(0, space.top - next.top)
		end
	end

	--attempt to connect, return the result angle if successful.
	if next:connect(prev) then
		return Builder.angleBetweenRooms(prev, next)
	else
		return -1
	end
end

return Builder
