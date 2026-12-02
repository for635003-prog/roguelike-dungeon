-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/builders/FigureEightBuilder.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Float arithmetic is rounded to float32 where the original's is; curveEquation is double, with
-- Math.pow as `^`. The builder keeps landmarkRoom, the loops and their centers between calls of
-- build(), as the original does: a retry keeps the landmark room the first call picked. Checked
-- against the compiled original by tests/spec/rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local f32 = Jm.f32
local abs, floor, fmod = math.abs, math.floor, math.fmod

local Builder = J.Builder
local RegularBuilder = J.RegularBuilder
local FigureEightBuilder =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.builders.FigureEightBuilder", RegularBuilder)

function FigureEightBuilder:init()
	RegularBuilder.init(self)

	--These methods allow for the adjusting of the shape of the loop
	--by default the loop is a perfect circle, but it can be adjusted

	--increasing the exponent will increase the the curvature, making the loop more oval shaped.
	self.curveExponent = 0

	--This is a percentage (range 0-1) of the intensity of the curve function
	-- 0 makes for a perfect linear curve (circle)
	-- 1 means the curve is completely determined by the curve exponent
	self.curveIntensity = 1

	--Adjusts the starting point along the loop.
	-- a common example, setting to 0.25 will make for a short fat oval instead of a long one.
	self.curveOffset = 0

	self.landmarkRoom = nil :: any

	self.firstLoop = nil :: any
	self.secondLoop = nil :: any
	self.firstLoopCenter = nil :: any
	self.secondLoopCenter = nil :: any
end

function FigureEightBuilder:setLoopShape(exponent: number, intensity: number, offset: number): any
	self.curveExponent = abs(exponent)
	self.curveIntensity = fmod(intensity, 1)
	self.curveOffset = fmod(offset, 0.5)
	return self
end

function FigureEightBuilder:targetAngle(percentAlong: number): number
	percentAlong = f32(percentAlong + self.curveOffset)
	return f32(
		360
			* f32(
				self.curveIntensity * self:curveEquation(percentAlong)
					+ f32(f32(1 - self.curveIntensity) * percentAlong)
					- self.curveOffset
			)
	)
end

function FigureEightBuilder:curveEquation(x: number): number
	return 4 ^ (2 * self.curveExponent) * ((fmod(x, 0.5) - 0.25) ^ (2 * self.curveExponent + 1))
		+ 0.25
		+ 0.5 * floor(2 * x)
end

function FigureEightBuilder:setLandmarkRoom(room: any): any
	self.landmarkRoom = room
	return self
end

function FigureEightBuilder:build(rooms: any): any
	local Random = J.Random
	local Room = J.Room
	local ConnectionRoom = J.ConnectionRoom

	self:setupRooms(rooms)

	if self.landmarkRoom == nil then
		--prefer large and giant standard rooms over others
		for _, r in self.mainPathRooms do
			local landmarkRoom = self.landmarkRoom
			if
				r:maxConnections(Room.ALL) >= 4
				and (
					landmarkRoom == nil
					or landmarkRoom:minWidth() * landmarkRoom:minHeight() < r:minWidth() * r:minHeight()
				)
			then
				self.landmarkRoom = r
			end
		end
		--add another room to the path to compensate
		if not self.multiConnections:isEmpty() then
			self.mainPathRooms:add(self.multiConnections:removeAt(0))
		end
	end
	local landmarkRoom = self.landmarkRoom
	self.mainPathRooms:remove(landmarkRoom)
	self.multiConnections:remove(landmarkRoom)

	local startAngle = Random.Float(0, 360)

	local roomsOnFirstLoop = self.mainPathRooms:size() // 2
	if self.mainPathRooms:size() % 2 == 1 then
		roomsOnFirstLoop += Random.Int(2)
	end

	local roomsToLoop = self.mainPathRooms:clone()

	local firstLoopTemp = Class.make(J.ArrayList)
	firstLoopTemp:add(landmarkRoom)
	for _ = 0, roomsOnFirstLoop - 1 do
		firstLoopTemp:add(roomsToLoop:removeAt(0))
	end
	firstLoopTemp:add((firstLoopTemp:size() + 1) // 2, self.entrance)

	local pathTunnels = JArray.clone(self.pathTunnelChances)

	local firstLoop = Class.make(J.ArrayList)
	self.firstLoop = firstLoop
	for _, r in firstLoopTemp do
		firstLoop:add(r)

		local tunnels = Random.chances(pathTunnels)
		if tunnels == -1 then
			pathTunnels = JArray.clone(self.pathTunnelChances)
			tunnels = Random.chances(pathTunnels)
		end
		pathTunnels[tunnels] -= 1

		for _ = 0, tunnels - 1 do
			firstLoop:add(ConnectionRoom.createRoom())
		end
	end
	local secondLoopTemp = Class.make(J.ArrayList)
	secondLoopTemp:add(landmarkRoom)
	secondLoopTemp:addAll(roomsToLoop)
	if self.exit ~= nil then
		secondLoopTemp:add((secondLoopTemp:size() + 1) // 2, self.exit)
	end

	local secondLoop = Class.make(J.ArrayList)
	self.secondLoop = secondLoop
	for _, r in secondLoopTemp do
		secondLoop:add(r)

		local tunnels = Random.chances(pathTunnels)
		if tunnels == -1 then
			pathTunnels = JArray.clone(self.pathTunnelChances)
			tunnels = Random.chances(pathTunnels)
		end
		pathTunnels[tunnels] -= 1

		for _ = 0, tunnels - 1 do
			secondLoop:add(ConnectionRoom.createRoom())
		end
	end

	landmarkRoom:setSize()
	landmarkRoom:setPos(0, 0)

	local prev = landmarkRoom
	local targetAngle
	for i = 1, firstLoop:size() - 1 do
		local r = firstLoop:get(i)
		targetAngle = f32(startAngle + self:targetAngle(f32(i / firstLoop:size())))
		if Builder.placeRoom(rooms, prev, r, targetAngle) ~= -1 then
			prev = r
			if not rooms:contains(prev) then
				rooms:add(prev)
			end
		else
			--FIXME this is lazy, there are ways to do this without relying on chance
			return nil
		end
	end

	--FIXME this is still fairly chance reliant
	-- should just write a general function for stitching two rooms together in builder
	while not prev:connect(landmarkRoom) do
		local c = ConnectionRoom.createRoom()
		if Builder.placeRoom(rooms, prev, c, Builder.angleBetweenRooms(prev, landmarkRoom)) == -1 then
			return nil
		end
		firstLoop:add(c)
		rooms:add(c)
		prev = c
	end

	prev = landmarkRoom
	startAngle = f32(startAngle + 180)
	for i = 1, secondLoop:size() - 1 do
		local r = secondLoop:get(i)
		targetAngle = f32(startAngle + self:targetAngle(f32(i / secondLoop:size())))
		if Builder.placeRoom(rooms, prev, r, targetAngle) ~= -1 then
			prev = r
			if not rooms:contains(prev) then
				rooms:add(prev)
			end
		else
			--FIXME this is lazy, there are ways to do this without relying on chance
			return nil
		end
	end

	--FIXME this is still fairly chance reliant
	-- should just write a general function for stitching two rooms together in builder
	while not prev:connect(landmarkRoom) do
		local c = ConnectionRoom.createRoom()
		if Builder.placeRoom(rooms, prev, c, Builder.angleBetweenRooms(prev, landmarkRoom)) == -1 then
			return nil
		end
		secondLoop:add(c)
		rooms:add(c)
		prev = c
	end

	if self.shop ~= nil then
		local angle
		local tries = 10
		repeat
			angle = Builder.placeRoom(rooms, self.entrance, self.shop, Random.Float(360))
			tries -= 1
		until not (angle == -1 and tries >= 0)
		if angle == -1 then
			return nil
		end
	end

	local firstLoopCenter = Class.make(J.PointF)
	self.firstLoopCenter = firstLoopCenter
	for _, r in firstLoop do
		firstLoopCenter.x = f32(firstLoopCenter.x + (r.left + r.right) / 2)
		firstLoopCenter.y = f32(firstLoopCenter.y + (r.top + r.bottom) / 2)
	end
	firstLoopCenter.x = f32(firstLoopCenter.x / firstLoop:size())
	firstLoopCenter.y = f32(firstLoopCenter.y / firstLoop:size())

	local secondLoopCenter = Class.make(J.PointF)
	self.secondLoopCenter = secondLoopCenter
	for _, r in secondLoop do
		secondLoopCenter.x = f32(secondLoopCenter.x + (r.left + r.right) / 2)
		secondLoopCenter.y = f32(secondLoopCenter.y + (r.top + r.bottom) / 2)
	end
	secondLoopCenter.x = f32(secondLoopCenter.x / secondLoop:size())
	secondLoopCenter.y = f32(secondLoopCenter.y / secondLoop:size())

	local branchable = Class.make(J.ArrayList, firstLoop)
	branchable:addAll(secondLoop)
	branchable:remove(landmarkRoom) --remove once so it isn't present twice

	local roomsToBranch = Class.make(J.ArrayList)
	roomsToBranch:addAll(self.multiConnections)
	roomsToBranch:addAll(self.singleConnections)
	self:weightRooms(branchable)
	if not self:createBranches(rooms, branchable, roomsToBranch, self.branchTunnelChances) then
		return nil
	end

	Builder.findNeighbours(rooms)

	for _, r in rooms do
		for _, n in r.neigbours do
			if not n.connected:containsKey(r) and Random.Float() < self.extraConnectionChance then
				r:connect(n)
			end
		end
	end

	return rooms
end

function FigureEightBuilder:randomBranchAngle(r: any): number
	local center
	if self.firstLoop:contains(r) then
		center = self.firstLoopCenter
	else
		center = self.secondLoopCenter
	end
	if center == nil then
		return RegularBuilder.randomBranchAngle(self, r)
	else
		local Random = J.Random
		--generate four angles randomly and return the one which points closer to the center
		local toCenter =
			Builder.angleBetweenPoints(Class.make(J.PointF, (r.left + r.right) / 2, (r.top + r.bottom) / 2), center)
		if toCenter < 0 then
			toCenter = f32(toCenter + 360)
		end

		local currAngle = Random.Float(360)
		for _ = 0, 3 do
			local newAngle = Random.Float(360)
			if abs(f32(toCenter - newAngle)) < abs(f32(toCenter - currAngle)) then
				currAngle = newAngle
			end
		end
		return currAngle
	end
end

return FigureEightBuilder
