-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/connection/ConnectionRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The class list of createRoom names subclasses, so it is made on the first createRoom (see
-- StandardRoom). Checked against the compiled original by tests/spec/rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local Room = J.Room
local ConnectionRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.connection.ConnectionRoom", Room)

function ConnectionRoom:minWidth(): number
	return 3
end
function ConnectionRoom:maxWidth(): number
	return 10
end

function ConnectionRoom:minHeight(): number
	return 3
end
function ConnectionRoom:maxHeight(): number
	return 10
end

function ConnectionRoom:minConnections(direction: number): number
	if direction == Room.ALL then
		return 2
	else
		return 0
	end
end

--FIXME this is a very messy way of handing variable connection rooms
local rooms: any = nil
local function roomList(): any
	if rooms ~= nil then
		return rooms
	end
	rooms = Class.make(J.ArrayList)
	rooms:add(J.TunnelRoom)
	rooms:add(J.BridgeRoom)

	rooms:add(J.PerimeterRoom)
	rooms:add(J.WalkwayRoom)

	rooms:add(J.RingTunnelRoom)
	rooms:add(J.RingBridgeRoom)
	return rooms
end

local chances = JArray.new(27)
do
	local of = JArray.of
	-- stylua: ignore start
	chances[1] =  of(20, 1,    0, 2,       2, 1)
	chances[2] = chances[1]
	chances[3] = chances[1]
	chances[4] = chances[1]
	chances[5] =  of(20, 0,    0, 0,       0, 0)

	chances[6] =  of(0, 0,     22, 3,      0, 0)
	chances[7] = chances[6]
	chances[8] = chances[6]
	chances[9] = chances[6]
	chances[10] = chances[6]

	chances[11] = of(12, 0,    0, 5,       5, 3)
	chances[12] = chances[11]
	chances[13] = chances[11]
	chances[14] = chances[11]
	chances[15] = chances[11]

	chances[16] = of(0, 0,     18, 3,      3, 1)
	chances[17] = chances[16]
	chances[18] = chances[16]
	chances[19] = chances[16]
	chances[20] = chances[16]

	chances[21] = chances[5]

	chances[22] = of(15, 4,    0, 2,       3, 2)
	chances[23] = chances[22]
	chances[24] = chances[22]
	chances[25] = chances[22]
	chances[26] = chances[22]
	-- stylua: ignore end
end

function ConnectionRoom.createRoom(): any
	return Class.instantiate(roomList():get(J.Random.chances(chances[J.Dungeon.depth])))
end

return ConnectionRoom
