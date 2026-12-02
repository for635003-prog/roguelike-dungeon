-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/builders/BranchesBuilder.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Float arithmetic is rounded to float32 where the original's is. No level of the
-- original uses it; checked against the compiled original by tests/spec/builders.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local f32 = J.Jm.f32

local abs, max = math.abs, math.max

local Builder = J.Builder
local RegularBuilder = J.RegularBuilder
local BranchesBuilder =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.builders.BranchesBuilder", RegularBuilder)

--A builder that creates only branches, very simple and very random
function BranchesBuilder:build(rooms: any): any
	local Random = J.Random
	local ConnectionRoom = J.ConnectionRoom

	self:setupRooms(rooms)

	if self.entrance == nil then
		return nil
	end

	local branchable = Class.make(J.ArrayList)

	self.entrance:setSize()
	self.entrance:setPos(0, 0)
	branchable:add(self.entrance)

	if self.shop ~= nil then
		Builder.placeRoom(branchable, self.entrance, self.shop, Random.Float(360))
	end

	--we place up to 2 or 3 main path rooms first so that levelgen has a starting point for branches
	local mainBranchRooms = max(Random.Int(2, 3), self.mainPathRooms:size())
	local pathTunnels = JArray.clone(self.pathTunnelChances)
	for _ = 1, mainBranchRooms - 1 do
		local prev = self.entrance
		local r = self.mainPathRooms:get(0)

		local tunnels = Random.chances(pathTunnels)
		if tunnels == -1 then
			pathTunnels = JArray.clone(self.pathTunnelChances)
			tunnels = Random.chances(pathTunnels)
		end
		pathTunnels[tunnels] -= 1

		for _ = 0, tunnels - 1 do
			local t = ConnectionRoom.createRoom()
			local result
			repeat
				result = Builder.placeRoom(rooms, prev, t, Random.Float(360))
			until result ~= -1
			branchable:add(t)
			rooms:add(t)
			prev = t
		end

		local result
		repeat
			result = Builder.placeRoom(rooms, prev, r, Random.Float(360))
		until result ~= -1
		branchable:add(r)
		self.mainPathRooms:remove(r)
	end

	local roomsToBranch = Class.make(J.ArrayList)
	roomsToBranch:addAll(self.mainPathRooms)
	roomsToBranch:addAll(self.multiConnections)
	if self.exit ~= nil then
		roomsToBranch:add(self.exit)
	end
	roomsToBranch:addAll(self.singleConnections)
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

function BranchesBuilder:randomBranchAngle(r: any): number
	local Random = J.Random
	local entranceCenter = Class.make(J.PointF, self.entrance:center())
	--generate four angles randomly and return the one which points closer to the entrance
	local toCenter = Builder.angleBetweenPoints(
		Class.make(J.PointF, f32((r.left + r.right) / 2), f32((r.top + r.bottom) / 2)),
		entranceCenter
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

return BranchesBuilder
