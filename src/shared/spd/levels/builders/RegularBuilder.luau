-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/builders/RegularBuilder.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's Random.shuffle(List) is Random.shuffleList (Collections.shuffle). Checked against the
-- compiled original by tests/spec/rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local f32 = Jm.f32

local Builder = J.Builder
local RegularBuilder = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.builders.RegularBuilder", Builder)

--Introduces the concept of a main path, and branches
-- with tunnels padding rooms placed in them
function RegularBuilder:init()
	-- *** Parameter values for level building logic ***
	-- note that implementations do not have to use al of these variables

	self.pathVariance = 45

	--path length is the percentage of pathable rooms that are on the main path
	self.pathLength = f32(0.25)
	--The chance weights for extra rooms to be added to the path
	self.pathLenJitterChances = JArray.of(0, 0, 0, 1)
	--default is 25% of multi connection rooms, plus 3

	self.pathTunnelChances = JArray.of(2, 2, 1)
	self.branchTunnelChances = JArray.of(1, 1, 0)

	--each adjacency is processed twice, so this gives a ~50% chance to connect two adjacent rooms
	self.extraConnectionChance = f32(0.30)

	-- *** Room Setup ***

	self.entrance = nil :: any
	self.exit = nil :: any
	self.shop = nil :: any

	self.mainPathRooms = Class.make(J.ArrayList)

	self.multiConnections = Class.make(J.ArrayList)
	self.singleConnections = Class.make(J.ArrayList)
end

function RegularBuilder:setPathVariance(var: number): any
	self.pathVariance = var
	return self
end

function RegularBuilder:setPathLength(len: number, jitter: any): any
	self.pathLength = len
	self.pathLenJitterChances = jitter
	return self
end

function RegularBuilder:setTunnelLength(path: any, branch: any): any
	self.pathTunnelChances = path
	self.branchTunnelChances = branch
	return self
end

function RegularBuilder:setExtraConnectionChance(chance: number): any
	self.extraConnectionChance = chance
	return self
end

function RegularBuilder:setupRooms(rooms: any)
	local Room = J.Room
	local Random = J.Random
	for _, r in rooms do
		r:setEmpty()
	end

	self.entrance, self.exit, self.shop = nil, nil, nil
	self.mainPathRooms:clear()
	self.singleConnections:clear()
	self.multiConnections:clear()
	local ShopRoom = J.ShopRoom
	for _, r in rooms do
		if r:isEntrance() then
			self.entrance = r
		elseif r:isExit() then
			self.exit = r
		elseif Class.isA(r, ShopRoom) and r:maxConnections(Room.ALL) == 1 then
			self.shop = r
		elseif r:maxConnections(Room.ALL) > 1 then
			self.multiConnections:add(r)
		elseif r:maxConnections(Room.ALL) == 1 then
			self.singleConnections:add(r)
		end
	end

	--this weights larger rooms to be much more likely to appear in the main loop, by placing them earlier in the multiconnections list
	self:weightRooms(self.multiConnections)
	Random.shuffleList(self.multiConnections)
	self.multiConnections = Class.make(J.ArrayList, Class.make(J.LinkedHashSet, self.multiConnections))
	--shuffle one more time to ensure that the actual ordering of the path doesn't put big rooms early
	Random.shuffleList(self.multiConnections)

	local roomsOnMainPath = Jm.toInt(f32(self.multiConnections:size() * self.pathLength))
		+ Random.chances(self.pathLenJitterChances)

	local StandardRoom = J.StandardRoom
	while roomsOnMainPath > 0 and not self.multiConnections:isEmpty() do
		local r = self.multiConnections:removeAt(0)
		if Class.isA(r, StandardRoom) then
			roomsOnMainPath -= r:sizeFactor()
		else
			roomsOnMainPath -= 1
		end
		self.mainPathRooms:add(r)
	end
end

-- *** Branch Placement ***

function RegularBuilder:weightRooms(rooms: any)
	local StandardRoom = J.StandardRoom
	for _, r in rooms:toArray() do
		if Class.isA(r, StandardRoom) then
			for _ = 1, r:connectionWeight() - 1 do
				rooms:add(r)
			end
		end
	end
end

--places the rooms in roomsToBranch into branches from rooms in branchable.
--note that the three arrays should be separate, they may contain the same rooms however
function RegularBuilder:createBranches(rooms: any, branchable: any, roomsToBranch: any, connChances: any): boolean
	local Random = J.Random
	local Room = J.Room
	local SecretRoom = J.SecretRoom
	local ConnectionRoom = J.ConnectionRoom
	local StandardRoom = J.StandardRoom

	local i = 0
	local angle: number
	local tries: number
	local curr: any
	local connectingRoomsThisBranch = Class.make(J.ArrayList)
	local failedBranchAttempts = 0
	local connectionChances = JArray.clone(connChances)
	while i < roomsToBranch:size() do
		if failedBranchAttempts > 100 then
			return false
		end

		local r = roomsToBranch:get(i)

		connectingRoomsThisBranch:clear()

		repeat
			curr = Random.element(branchable)
		until not (Class.isA(r, SecretRoom) and Class.isA(curr, ConnectionRoom))

		local connectingRooms = Random.chances(connectionChances)
		if connectingRooms == -1 then
			connectionChances = JArray.clone(connChances)
			connectingRooms = Random.chances(connectionChances)
		end
		connectionChances[connectingRooms] -= 1

		for _ = 0, connectingRooms - 1 do
			local t = if Class.isA(r, SecretRoom) then Class.make(J.MazeConnectionRoom) else ConnectionRoom.createRoom()
			tries = 3

			repeat
				angle = Builder.placeRoom(rooms, curr, t, self:randomBranchAngle(curr))
				tries -= 1
			until not (angle == -1 and tries > 0)

			if angle == -1 then
				t:clearConnections()
				for _, c in connectingRoomsThisBranch do
					c:clearConnections()
					rooms:remove(c)
				end
				connectingRoomsThisBranch:clear()
				break
			else
				connectingRoomsThisBranch:add(t)
				rooms:add(t)
			end

			curr = t
		end

		if connectingRoomsThisBranch:size() ~= connectingRooms then
			failedBranchAttempts += 1
			continue
		end

		tries = 10

		repeat
			angle = Builder.placeRoom(rooms, curr, r, self:randomBranchAngle(curr))
			tries -= 1
		until not (angle == -1 and tries > 0)

		if angle == -1 then
			r:clearConnections()
			for _, t in connectingRoomsThisBranch do
				t:clearConnections()
				rooms:remove(t)
			end
			connectingRoomsThisBranch:clear()
			failedBranchAttempts += 1
			continue
		end

		for j = 0, connectingRoomsThisBranch:size() - 1 do
			if Random.Int(3) <= 1 then
				branchable:add(connectingRoomsThisBranch:get(j))
			end
		end
		if r:maxConnections(Room.ALL) > 1 and Random.Int(3) == 0 then
			if Class.isA(r, StandardRoom) then
				for _ = 0, r:connectionWeight() - 1 do
					branchable:add(r)
				end
			else
				branchable:add(r)
			end
		end

		i += 1
	end

	return true
end

function RegularBuilder:randomBranchAngle(_r: any): number
	return J.Random.Float(360)
end

return RegularBuilder
