-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/CavesFissureRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, size categories, paint() and its merge and placement rules. Float
-- arithmetic is float32 as in the original (the angles and steps feed comparisons and draws).
-- Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local CavesFissureRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.CavesFissureRoom", StandardRoom)

function CavesFissureRoom:minWidth(): number
	return math.max(7, StandardRoom.minWidth(self))
end

function CavesFissureRoom:minHeight(): number
	return math.max(7, StandardRoom.minHeight(self))
end

function CavesFissureRoom:sizeCatProbs(): any
	return JArray.of(9, 3, 1)
end

function CavesFissureRoom:canMerge(l: any, _other: any, p: any, mergeTerrain: number): boolean
	local Terrain = J.Terrain
	if mergeTerrain == Terrain.CHASM then
		return true
	else
		local cell = l:pointToCell(self:pointInside(p, 1))
		return l.map[cell] ~= Terrain.CHASM
	end
end

function CavesFissureRoom:canPlaceItem(p: any, l: any): boolean
	return StandardRoom.canPlaceItem(self, p, l) and l.map[l:pointToCell(p)] ~= J.Terrain.EMPTY_SP
end

function CavesFissureRoom:canPlaceCharacter(p: any, l: any): boolean
	return StandardRoom.canPlaceCharacter(self, p, l) and l.map[l:pointToCell(p)] ~= J.Terrain.EMPTY_SP
end

local A = 180 / math.pi

local function f32(x: number): number
	return J.Jm.f32(x)
end

function CavesFissureRoom.angleBetweenPoints(from: any, to: any): number
	local m = f32(f32(to.y - from.y) / f32(to.x - from.x))
	local angle = f32(A * (math.atan(m) + math.pi / 2.0))
	if from.x > to.x then
		angle = f32(angle - 180)
	end
	return angle
end

function CavesFissureRoom:xyToRoomCoords(x: number, y: number): number
	return (x - self.left - 1) + ((y - self.top - 1) * (self:width() - 2))
end

local function bridgeLine(level: any, cells: { number })
	local Terrain = J.Terrain
	local foundChasm = false
	for _, cell in cells do
		if level.map[cell] == Terrain.CHASM then
			foundChasm = true
			J.Painter.set(level, cell, Terrain.EMPTY_SP)
		elseif foundChasm then
			break
		end
	end
end

function CavesFissureRoom:buildBridge(level: any, fisssureAngle: number, center: any, centerMargin: number)
	local Random, toInt = J.Random, J.Jm.toInt
	local dX = f32(math.cos(fisssureAngle / A - math.pi / 2.0))
	local dY = f32(math.sin(fisssureAngle / A - math.pi / 2.0))

	local edgemargin = 2
	local w = level:width()

	--horizontal bridge
	if math.abs(dY) >= math.abs(dX) then
		local Y
		if dY > 0 then
			Y = Random.IntRange(toInt(center.y) + centerMargin, self.bottom - edgemargin)
		else
			Y = Random.IntRange(self.top + edgemargin, toInt(center.y) - centerMargin)
		end

		local cells = {}
		if dX <= 0 then
			for X = self.left + 1, self.right - 1 do
				table.insert(cells, X + Y * w)
			end
		else
			for X = self.right - 1, self.left + 1, -1 do
				table.insert(cells, X + Y * w)
			end
		end
		bridgeLine(level, cells)

	--vertical bridge
	else
		local X
		if dX > 0 then
			X = Random.IntRange(toInt(center.x) + centerMargin, self.right - edgemargin)
		else
			X = Random.IntRange(self.left + edgemargin, toInt(center.x) - centerMargin)
		end

		local cells = {}
		if dY <= 0 then
			for Y = self.top + 1, self.bottom - 1 do
				table.insert(cells, X + Y * w)
			end
		else
			for Y = self.bottom - 1, self.top + 1, -1 do
				table.insert(cells, X + Y * w)
			end
		end
		bridgeLine(level, cells)
	end
end

function CavesFissureRoom:paint(level: any)
	local Painter, Terrain, Random, PathFinder, Jm = J.Painter, J.Terrain, J.Random, J.PathFinder, J.Jm
	local toInt = Jm.toInt
	local SizeCategory = StandardRoom.SizeCategory
	local pathable = true
	PathFinder.setMapSize(self:width() - 2, self:height() - 2)
	repeat
		Painter.fill(level, self, Terrain.WALL)
		Painter.fill(level, self, 1, Terrain.EMPTY)
		for _, door in self.connected:values() do
			door:set(J.Room.Door.Type.REGULAR)
		end

		local center = Class.make(J.PointF, self:center())
		center.x = f32(center.x + 0.5)
		center.y = f32(center.y + 0.5)

		--find the angle of each door from our center point
		local doorAngles = Class.make(J.ArrayList)
		for _, d in self.connected:values() do
			local doorCenter = Class.make(J.PointF, f32(d.x + 0.5), f32(d.y + 0.5))
			local doorAngle = CavesFissureRoom.angleBetweenPoints(center, doorCenter)
			if doorAngle < 0 then
				doorAngle = f32(doorAngle + 360)
			end
			doorAngles:add(doorAngle)
		end

		--generate angles for 2-4 fissure lines, they can't be too close to doors or eachother
		local lineAngles = Class.make(J.ArrayList)
		local numLines = 1 + self:sizeFactor()
		for _ = 0, numLines - 1 do
			local tries = 100
			local valid
			repeat
				valid = true
				local lineAngle = Random.Float(0, 360)
				for _, doorAngle in doorAngles do
					local angleDiff = math.abs(f32(lineAngle - doorAngle))
					if angleDiff > 180 then
						angleDiff = f32(360 - angleDiff)
					end
					if angleDiff <= (if self.sizeCat == SizeCategory.NORMAL then 30 else 15) then
						valid = false
						break
					end
				end
				for _, existingLineAngle in lineAngles do
					local angleDiff = math.abs(f32(lineAngle - existingLineAngle))
					if angleDiff > 180 then
						angleDiff = f32(360 - angleDiff)
					end
					if angleDiff <= (if numLines == 2 then 120 else 60) then
						valid = false
						break
					end
				end
				if valid then
					lineAngles:add(lineAngle)
				end
				tries -= 1
			until not (not valid and tries > 0)
		end

		--just become an empty room if we can't make at least 2 lines
		if lineAngles:size() < 2 then
			PathFinder.setMapSize(level:width(), level:height())
			return
		end

		local w = level:width()
		--fill in each fissure
		for _, lineAngle in lineAngles do
			local dX = f32(math.cos(lineAngle / A - math.pi / 2.0))
			local dY = f32(math.sin(lineAngle / A - math.pi / 2.0))

			local horizontal
			if math.abs(dX) >= math.abs(dY) then
				horizontal = true
				dY = f32(dY / math.abs(dX))
				dX = f32(dX / math.abs(dX))
			else
				horizontal = false
				dX = f32(dX / math.abs(dY))
				dY = f32(dY / math.abs(dY))
			end

			local curr = Class.make(J.PointF, center)
			local cell = toInt(curr.x) + toInt(curr.y) * w
			Painter.set(level, cell, Terrain.CHASM)
			repeat
				if not horizontal then
					if
						level.map[cell - 1] == Terrain.EMPTY
						and ((math.fmod(curr.x, 1) <= 0.5) or self.sizeCat == SizeCategory.GIANT)
					then
						Painter.set(level, cell - 1, Terrain.CHASM)
					end
					if level.map[cell] == Terrain.EMPTY then
						Painter.set(level, cell, Terrain.CHASM)
					end
					if
						level.map[cell + 1] == Terrain.EMPTY
						and ((math.fmod(curr.x, 1) > 0.5) or self.sizeCat == SizeCategory.GIANT)
					then
						Painter.set(level, cell + 1, Terrain.CHASM)
					end
				else
					if
						level.map[cell - w] == Terrain.EMPTY
						and ((math.fmod(curr.y, 1) <= 0.5) or self.sizeCat == SizeCategory.GIANT)
					then
						Painter.set(level, cell - w, Terrain.CHASM)
					end
					if level.map[cell] == Terrain.EMPTY then
						Painter.set(level, cell, Terrain.CHASM)
					end
					if
						level.map[cell + w] == Terrain.EMPTY
						and ((math.fmod(curr.y, 1) > 0.5) or self.sizeCat == SizeCategory.GIANT)
					then
						Painter.set(level, cell + w, Terrain.CHASM)
					end
				end
				curr.x = f32(curr.x + dX)
				curr.y = f32(curr.y + dY)
				cell = toInt(curr.x) + toInt(curr.y) * w
			until not (level.map[cell] == Terrain.EMPTY or level.map[cell] == Terrain.CHASM)
		end

		--add chasm to the center in larger rooms
		if lineAngles:size() >= 3 then
			if self.sizeCat == SizeCategory.GIANT then
				Painter.fill(level, toInt(center.x) - 2, toInt(center.y) - 2, 5, 5, Terrain.CHASM)
			else
				Painter.fill(level, toInt(center.x) - 1, toInt(center.y) - 1, 3, 3, Terrain.CHASM)
			end
		end

		--draw bridges for the chasms
		if lineAngles:size() == 2 then
			self:buildBridge(level, Random.element(lineAngles), center, 1)
		else
			for _, angle in lineAngles do
				self:buildBridge(level, angle, center, self:sizeFactor())
			end
		end

		local doorPoint = 0
		for _, door in self.connected:values() do
			Painter.drawInside(level, self, door, 1, Terrain.EMPTY)
			if door.x == self.left then
				doorPoint = self:xyToRoomCoords(door.x + 1, door.y)
			elseif door.x == self.right then
				doorPoint = self:xyToRoomCoords(door.x - 1, door.y)
			elseif door.y == self.top then
				doorPoint = self:xyToRoomCoords(door.x, door.y + 1)
			elseif door.y == self.bottom then
				doorPoint = self:xyToRoomCoords(door.x, door.y - 1)
			end
		end

		--ensures that there is always a path to any non-chasm tile
		--TODO some copypasta from PatchRoom here, maybe standardize this as a static function in Room?
		pathable = true
		local passable = J.JArray.new(PathFinder.distance.length, false)
		for _, p in self:shrink():getPoints() do
			local i = self:xyToRoomCoords(p.x, p.y)
			passable[i] = level.map[level:pointToCell(p)] ~= Terrain.CHASM
		end
		PathFinder.buildDistanceMap(doorPoint, passable)
		for _, p in self:shrink():getPoints() do
			local i = self:xyToRoomCoords(p.x, p.y)
			if passable[i] and PathFinder.distance[i] == Jm.INT_MAX then
				pathable = false
				break
			end
		end
	until pathable

	PathFinder.setMapSize(level:width(), level:height())
end

return CavesFissureRoom
