-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/StandardRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- setSizeCat(), setSizeCat(maxRoomValue) and setSizeCat(minOrdinal, maxOrdinal) are one method,
-- told apart by the argument count. The instance initializer's setSizeCat() runs in init, so every
-- standard room draws its size category when it is made, as in the original. The class list of
-- createRoom holds the 35 classes of the original in its order. The list is made on the first
-- createRoom rather than in __clinit: it names subclasses, and a subclass loaded first loads this
-- module while it is itself still loading, which J cannot resolve (the original's class literals
-- load nothing). The chance tables hold plain numbers and are made at the top level.
--
-- Checked against the compiled original by tests/spec/rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local Room = J.Room
local StandardRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StandardRoom", Room)

StandardRoom.SizeCategory = J.JEnum.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StandardRoom$SizeCategory",
	{
		{ "NORMAL", 4, 10, 1 },
		{ "LARGE", 10, 14, 2 },
		{ "GIANT", 14, 18, 3 },
	},
	function(self, min: number, max: number, val: number)
		self.minDim = min
		self.maxDim = max
		self.roomValue = val
	end
)
local SizeCategory = StandardRoom.SizeCategory

function StandardRoom:init()
	Room.init(self)
	self.sizeCat = nil :: any
	self:setSizeCat()
end

--Note that if a room wishes to allow itself to be forced to a certain size category,
--but would (effectively) never roll that size category, consider using Float.MIN_VALUE
function StandardRoom:sizeCatProbs(): any
	--always normal by default
	return JArray.of(1, 0, 0)
end

-- setSizeCat(), setSizeCat(int maxRoomValue) (assumes room value is always ordinal+1) and
-- setSizeCat(int minOrdinal, int maxOrdinal); returns false if size cannot be set
function StandardRoom:setSizeCat(a: number?, b: number?): boolean
	if a == nil then
		return self:setSizeCat(0, SizeCategory.values().length - 1)
	elseif b == nil then
		local maxRoomValue = a
		return self:setSizeCat(0, maxRoomValue - 1)
	end
	local minOrdinal, maxOrdinal = a, b
	local probs = self:sizeCatProbs()
	local categories = SizeCategory.values()

	if probs.length ~= categories.length then
		return false
	end

	for i = 0, minOrdinal - 1 do
		probs[i] = 0
	end
	for i = maxOrdinal + 1, categories.length - 1 do
		probs[i] = 0
	end

	local ordinal = J.Random.chances(probs)

	if ordinal ~= -1 then
		self.sizeCat = categories[ordinal]
		return true
	else
		return false
	end
end

function StandardRoom:minWidth(): number
	return self.sizeCat.minDim
end
function StandardRoom:maxWidth(): number
	return self.sizeCat.maxDim
end

function StandardRoom:minHeight(): number
	return self.sizeCat.minDim
end
function StandardRoom:maxHeight(): number
	return self.sizeCat.maxDim
end

--larger standard rooms generally count as multiple rooms for various counting/weighting purposes
--but there can be exceptions
function StandardRoom:sizeFactor(): number
	return self.sizeCat.roomValue
end

function StandardRoom:mobSpawnWeight(): number
	if self:isEntrance() then
		return 1 --entrance rooms don't have higher mob spawns even if they're larger
	end
	return self:sizeFactor()
end

function StandardRoom:connectionWeight(): number
	return self:sizeFactor() * self:sizeFactor()
end

function StandardRoom:canMerge(l: any, _other: any, p: any, _mergeTerrain: number): boolean
	local Terrain = J.Terrain
	local cell = l:pointToCell(self:pointInside(p, 1))
	return bit32.band(Terrain.flags[l.map[cell]], Terrain.SOLID) == 0
end

--FIXME this is a very messy way of handing variable standard rooms
local rooms: any = nil
local function roomList(): any
	if rooms ~= nil then
		return rooms
	end
	rooms = Class.make(J.ArrayList)
	rooms:add(J.SewerPipeRoom)
	rooms:add(J.RingRoom)
	rooms:add(J.WaterBridgeRoom)
	rooms:add(J.RegionDecoPatchRoom)
	rooms:add(J.CircleBasinRoom)

	rooms:add(J.RegionDecoLineRoom)
	rooms:add(J.SegmentedRoom)
	rooms:add(J.PillarsRoom)
	rooms:add(J.ChasmBridgeRoom)
	rooms:add(J.CellBlockRoom)

	rooms:add(J.CaveRoom)
	rooms:add(J.RegionDecoBridgeRoom)
	rooms:add(J.CavesFissureRoom)
	rooms:add(J.CirclePitRoom)
	rooms:add(J.CircleWallRoom)

	rooms:add(J.HallwayRoom)
	rooms:add(J.LibraryHallRoom)
	rooms:add(J.LibraryRingRoom)
	rooms:add(J.StatuesRoom)
	rooms:add(J.SegmentedLibraryRoom)

	rooms:add(J.RuinsRoom)
	rooms:add(J.RegionDecoPatchRoom)
	rooms:add(J.ChasmRoom)
	rooms:add(J.SkullsRoom)
	rooms:add(J.RitualRoom)

	rooms:add(J.PlantsRoom)
	rooms:add(J.AquariumRoom)
	rooms:add(J.PlatformRoom)
	rooms:add(J.BurnedRoom)
	rooms:add(J.FissureRoom)
	rooms:add(J.GrassyGraveRoom)
	rooms:add(J.StripedRoom)
	rooms:add(J.StudyRoom)
	rooms:add(J.SuspiciousChestRoom)
	rooms:add(J.MinefieldRoom)
	return rooms
end

-- the original aliases the arrays of a region's floors; nothing writes to them
local chances = JArray.new(27)
do
	local of = JArray.of
	-- stylua: ignore start
	chances[1] =  of(16,8,8,4,4,   0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0,  1,0,1,0,1,0,1,1,0,0)
	chances[2] =  of(16,8,8,4,4,   0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0,  1,1,1,1,1,1,1,1,1,1)
	chances[3] = chances[2]
	chances[4] = chances[3]
	chances[5] =  of(16,8,8,4,0,   0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0,  0,0,0,0,0,0,0,0,0,0)

	chances[6] =  of(0,0,0,0,0, 10,10,10,5,5, 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0,  1,1,1,1,1,1,1,1,1,1)
	chances[7] = chances[6]
	chances[8] = chances[6]
	chances[9] = chances[6]
	chances[10] = chances[6]

	chances[11] = of(0,0,0,0,0, 0,0,0,0,0, 16,8,8,4,4,   0,0,0,0,0, 0,0,0,0,0,  1,1,1,1,1,1,1,1,1,1)
	chances[12] = chances[11]
	chances[13] = chances[11]
	chances[14] = chances[11]
	chances[15] = chances[11]

	chances[16] = of(0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0, 10,10,10,5,5, 0,0,0,0,0,  1,1,1,1,1,1,1,1,1,1)
	chances[17] = chances[16]
	chances[18] = chances[16]
	chances[19] = chances[16]
	chances[20] = chances[16]

	chances[21] = of(0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0, 10,10,10,5,5,  1,1,1,1,1,1,1,1,1,1)
	chances[22] = chances[21]
	chances[23] = chances[21]
	chances[24] = chances[21]
	chances[25] = chances[21]
	chances[26] = chances[21]
	-- stylua: ignore end
end

function StandardRoom.createRoom(): any
	return J.Reflection.newInstance(roomList():get(J.Random.chances(chances[J.Dungeon.depth])))
end

return StandardRoom
