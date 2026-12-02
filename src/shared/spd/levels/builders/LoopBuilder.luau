-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/builders/LoopBuilder.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Float arithmetic is rounded to float32 where the original's is; curveEquation is double, with
-- Math.pow as `^`. The builder keeps loopCenter between calls of build(), as the original does.
-- Checked against the compiled original by tests/spec/rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local f32 = Jm.f32
local abs, floor, fmod = math.abs, math.floor, math.fmod

local Builder = J.Builder
local RegularBuilder = J.RegularBuilder
local LoopBuilder = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.builders.LoopBuilder", RegularBuilder)

--A builder with one core loop as its primary element
function LoopBuilder:init()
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

	self.loopCenter = nil :: any
end

function LoopBuilder:setLoopShape(exponent: number, intensity: number, offset: number): any
	self.curveExponent = abs(exponent)
	self.curveIntensity = fmod(intensity, 1)
	self.curveOffset = fmod(offset, 0.5)
	return self
end

function LoopBuilder:targetAngle(percentAlong: number): number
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

function LoopBuilder:curveEquation(x: number): number
	return 4 ^ (2 * self.curveExponent) * ((fmod(x, 0.5) - 0.25) ^ (2 * self.curveExponent + 1))
		+ 0.25
		+ 0.5 * floor(2 * x)
end

function LoopBuilder:build(rooms: any): any
	local Random = J.Random
	local ConnectionRoom = J.ConnectionRoom

	self:setupRooms(rooms)

	if self.entrance == nil then
		return nil
	end

	self.entrance:setSize()
	self.entrance:setPos(0, 0)

	local startAngle = Random.Float(0, 360)

	self.mainPathRooms:add(0, self.entrance)
	if self.exit ~= nil then
		self.mainPathRooms:add((self.mainPathRooms:size() + 1) // 2, self.exit)
	end

	local loop = Class.make(J.ArrayList)
	local pathTunnels = JArray.clone(self.pathTunnelChances)
	for _, r in self.mainPathRooms do
		loop:add(r)

		local tunnels = Random.chances(pathTunnels)
		if tunnels == -1 then
			pathTunnels = JArray.clone(self.pathTunnelChances)
			tunnels = Random.chances(pathTunnels)
		end
		pathTunnels[tunnels] -= 1

		for _ = 0, tunnels - 1 do
			loop:add(ConnectionRoom.createRoom())
		end
	end

	local prev = self.entrance
	local targetAngle
	for i = 1, loop:size() - 1 do
		local r = loop:get(i)
		targetAngle = f32(startAngle + self:targetAngle(f32(i / loop:size())))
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
	while not prev:connect(self.entrance) do
		local c = ConnectionRoom.createRoom()
		if Builder.placeRoom(loop, prev, c, Builder.angleBetweenRooms(prev, self.entrance)) == -1 then
			return nil
		end
		loop:add(c)
		rooms:add(c)
		prev = c
	end

	if self.shop ~= nil then
		local angle
		local tries = 10
		repeat
			angle = Builder.placeRoom(loop, self.entrance, self.shop, Random.Float(360))
			tries -= 1
		until not (angle == -1 and tries >= 0)
		if angle == -1 then
			return nil
		end
	end

	local loopCenter = Class.make(J.PointF)
	self.loopCenter = loopCenter
	for _, r in loop do
		loopCenter.x = f32(loopCenter.x + (r.left + r.right) / 2)
		loopCenter.y = f32(loopCenter.y + (r.top + r.bottom) / 2)
	end
	loopCenter.x = f32(loopCenter.x / loop:size())
	loopCenter.y = f32(loopCenter.y / loop:size())

	local branchable = Class.make(J.ArrayList, loop)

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

function LoopBuilder:randomBranchAngle(r: any): number
	if self.loopCenter == nil then
		return RegularBuilder.randomBranchAngle(self, r)
	else
		local Random = J.Random
		--generate four angles randomly and return the one which points closer to the center
		local toCenter = Builder.angleBetweenPoints(
			Class.make(J.PointF, (r.left + r.right) / 2, (r.top + r.bottom) / 2),
			self.loopCenter
		)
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

return LoopBuilder
