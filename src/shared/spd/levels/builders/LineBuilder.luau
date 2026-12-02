-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/builders/LineBuilder.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Float arithmetic is rounded to float32 where the original's is. Checked against
-- the compiled original by tests/spec/city_boss.spec.luau (LastShopLevel's rooms over seeds).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local f32 = J.Jm.f32

local Builder = J.Builder
local RegularBuilder = J.RegularBuilder
local LineBuilder = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.builders.LineBuilder", RegularBuilder)

--A simple builder which utilizes a line as its core feature.
function LineBuilder:build(rooms: any): any
	local Random = J.Random
	local ConnectionRoom = J.ConnectionRoom

	self:setupRooms(rooms)

	if self.entrance == nil then
		return nil
	end

	local direction = Random.Float(0, 360)
	local branchable = Class.make(J.ArrayList)

	self.entrance:setSize()
	self.entrance:setPos(0, 0)

	self.mainPathRooms:add(0, self.entrance)
	if self.exit ~= nil then
		self.mainPathRooms:add(self.exit)
	end

	if self.shop ~= nil then
		Builder.placeRoom(rooms, self.entrance, self.shop, f32(direction + 180))
	end

	local prev = self.entrance

	local pathTunnels = JArray.clone(self.pathTunnelChances)
	for i = 1, self.mainPathRooms:size() - 1 do
		local r = self.mainPathRooms:get(i)

		local tunnels = Random.chances(pathTunnels)
		if tunnels == -1 then
			pathTunnels = JArray.clone(self.pathTunnelChances)
			tunnels = Random.chances(pathTunnels)
		end
		pathTunnels[tunnels] -= 1

		for _ = 0, tunnels - 1 do
			local t = ConnectionRoom.createRoom()
			Builder.placeRoom(rooms, prev, t, f32(direction + Random.Float(-self.pathVariance, self.pathVariance)))
			branchable:add(t)
			rooms:add(t)
			prev = t
		end

		Builder.placeRoom(rooms, prev, r, f32(direction + Random.Float(-self.pathVariance, self.pathVariance)))
		branchable:add(r)
		prev = r
	end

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

return LineBuilder
