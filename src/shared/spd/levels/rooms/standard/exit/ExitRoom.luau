-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/exit/ExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use (minimum sizes, that it is the exit), createExit with the original's
-- class list and per-depth chances, paint() and the character rule. The class list names
-- subclasses, so it is made on the first createExit (see StandardRoom). Checked against the compiled
-- original by tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local ExitRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.ExitRoom", StandardRoom)

function ExitRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 5)
end

function ExitRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 5)
end

function ExitRoom:isExit(): boolean
	return true
end

local rooms: any = nil
local function roomList(): any
	if rooms ~= nil then
		return rooms
	end
	rooms = Class.make(J.ArrayList)
	rooms:add(J.WaterBridgeExitRoom)
	rooms:add(J.RegionDecoPatchExitRoom)
	rooms:add(J.RingExitRoom)
	rooms:add(J.CircleBasinExitRoom)

	rooms:add(J.RegionDecoLineExitRoom)
	rooms:add(J.ChasmBridgeExitRoom)
	rooms:add(J.PillarsExitRoom)
	rooms:add(J.CellBlockExitRoom)

	rooms:add(J.CaveExitRoom)
	rooms:add(J.RegionDecoBridgeExitRoom)
	rooms:add(J.CavesFissureExitRoom)
	rooms:add(J.CircleWallExitRoom)

	rooms:add(J.HallwayExitRoom)
	rooms:add(J.StatuesExitRoom)
	rooms:add(J.LibraryHallExitRoom)
	rooms:add(J.LibraryRingExitRoom)

	rooms:add(J.RegionDecoPatchExitRoom)
	rooms:add(J.RuinsExitRoom)
	rooms:add(J.ChasmExitRoom)
	rooms:add(J.RitualExitRoom)
	return rooms
end

local chances = JArray.new(27)
do
	local of = JArray.of
	-- stylua: ignore start
	--floor 1 only uses simpler exit rooms
	chances[1] =  of(4,3,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0)
	chances[2] =  of(4,3,2,1, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0)
	chances[3] = chances[2]
	chances[4] = chances[2]
	chances[5] = chances[2]

	chances[6] = of(0,0,0,0,  4,3,2,1, 0,0,0,0, 0,0,0,0, 0,0,0,0)
	chances[7] = chances[6]
	chances[8] = chances[6]
	chances[9] = chances[6]
	chances[10] = chances[6]

	chances[11] = of(0,0,0,0, 0,0,0,0, 4,3,2,1, 0,0,0,0, 0,0,0,0)
	chances[12] = chances[11]
	chances[13] = chances[11]
	chances[14] = chances[11]
	chances[15] = chances[11]

	chances[16] = of(0,0,0,0, 0,0,0,0, 0,0,0,0, 4,3,2,1, 0,0,0,0)
	chances[17] = chances[16]
	chances[18] = chances[16]
	chances[19] = chances[16]
	chances[20] = chances[16]

	chances[21] = of(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, 4,3,2,1)
	chances[22] = chances[21]
	chances[23] = chances[21]
	chances[24] = chances[21]
	chances[25] = chances[21]
	chances[26] = chances[21]
	-- stylua: ignore end
end

function ExitRoom.createExit(): any
	return J.Reflection.newInstance(roomList():get(J.Random.chances(chances[J.Dungeon.depth])))
end

function ExitRoom:paint(level: any)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	local exit = level:pointToCell(self:random(2))
	Painter.set(level, exit, Terrain.EXIT)
	level.transitions:add(Class.make(LevelTransition, level, exit, LevelTransition.Type.REGULAR_EXIT))
end

function ExitRoom:canPlaceCharacter(p: any, l: any): boolean
	return StandardRoom.canPlaceCharacter(self, p, l) and l:pointToCell(p) ~= l:exit()
end

return ExitRoom
