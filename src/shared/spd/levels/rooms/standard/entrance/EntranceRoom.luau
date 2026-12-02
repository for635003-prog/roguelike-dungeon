-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/entrance/EntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use (minimum sizes, that it is the entrance), createEntrance with the
-- original's class list and per-depth chances, paint(), placeEarlyGuidePages and the merge and trap
-- rules. The class list names subclasses, so it is made on the first createEntrance (see
-- StandardRoom). Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local EntranceRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.EntranceRoom", StandardRoom)

function EntranceRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 5)
end

function EntranceRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 5)
end

function EntranceRoom:isEntrance(): boolean
	return true
end

local rooms: any = nil
local function roomList(): any
	if rooms ~= nil then
		return rooms
	end
	rooms = Class.make(J.ArrayList)
	rooms:add(J.WaterBridgeEntranceRoom)
	rooms:add(J.RegionDecoPatchEntranceRoom)
	rooms:add(J.RingEntranceRoom)
	rooms:add(J.CircleBasinEntranceRoom)

	rooms:add(J.RegionDecoLineEntranceRoom)
	rooms:add(J.ChasmBridgeEntranceRoom)
	rooms:add(J.PillarsEntranceRoom)
	rooms:add(J.CellBlockEntranceRoom)

	rooms:add(J.CaveEntranceRoom)
	rooms:add(J.RegionDecoBridgeEntranceRoom)
	rooms:add(J.CavesFissureEntranceRoom)
	rooms:add(J.CircleWallEntranceRoom)

	rooms:add(J.HallwayEntranceRoom)
	rooms:add(J.StatuesEntranceRoom)
	rooms:add(J.LibraryHallEntranceRoom)
	rooms:add(J.LibraryRingEntranceRoom)

	rooms:add(J.RegionDecoPatchEntranceRoom)
	rooms:add(J.RuinsEntranceRoom)
	rooms:add(J.ChasmEntranceRoom)
	rooms:add(J.RitualEntranceRoom)
	return rooms
end

local chances = JArray.new(27)
do
	local of = JArray.of
	-- stylua: ignore start
	--first 2 floors only use simpler entrance rooms
	chances[1] =  of(4,3,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0)
	chances[2] =  chances[1]
	chances[3] =  of(4,3,2,1, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0)
	chances[4] = chances[3]
	chances[5] = chances[4]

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

function EntranceRoom.createEntrance(): any
	return J.Reflection.newInstance(roomList():get(J.Random.chances(chances[J.Dungeon.depth])))
end

function EntranceRoom:canMerge(l: any, other: any, p: any, mergeTerrain: number): boolean
	if J.Dungeon.depth <= 2 then
		return false
	else
		return StandardRoom.canMerge(self, l, other, p, mergeTerrain)
	end
end

function EntranceRoom:canPlaceTrap(p: any): boolean
	if J.Dungeon.depth == 1 then
		return false
	else
		return StandardRoom.canPlaceTrap(self, p)
	end
end

function EntranceRoom:paint(level: any)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	local entrance
	repeat
		entrance = level:pointToCell(self:random(2))
	until level:findMob(entrance) == nil
	Painter.set(level, entrance, Terrain.ENTRANCE)

	if J.Dungeon.depth == 1 then
		level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.SURFACE))
	else
		level.transitions:add(Class.make(LevelTransition, level, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
	end

	EntranceRoom.placeEarlyGuidePages(level, self)
end

function EntranceRoom.placeEarlyGuidePages(level: any, r: any)
	local Random, Dungeon, Document, Terrain, Point = J.Random, J.Dungeon, J.Document, J.Terrain, J.Point
	--use a separate generator here so meta progression doesn't affect levelgen
	Random.pushGenerator()

	--places the first guidebook page on floor 1
	if
		Dungeon.depth == 1
		and (not Document.ADVENTURERS_GUIDE:isPageRead(Document.GUIDE_INTRO) or J.SPDSettings.intro())
	then
		local pos
		repeat
			--can't be on bottom row of tiles
			pos = level:pointToCell(
				Class.make(Point, Random.IntRange(r.left + 1, r.right - 1), Random.IntRange(r.top + 1, r.bottom - 2))
			)
		until not (pos == level:entrance() or level.map[pos] == Terrain.REGION_DECO)
		level:drop(Class.make(J.Guidebook), pos)
		Document.ADVENTURERS_GUIDE:deletePage(Document.GUIDE_INTRO)
	end

	--places the third guidebook page on floor 2
	if Dungeon.depth == 2 and not Document.ADVENTURERS_GUIDE:isPageFound(Document.GUIDE_SEARCHING) then
		local pos
		repeat
			--can't be on bottom row of tiles
			pos = level:pointToCell(
				Class.make(Point, Random.IntRange(r.left + 1, r.right - 1), Random.IntRange(r.top + 1, r.bottom - 2))
			)
		until not (pos == level:entrance() or level.map[pos] == Terrain.REGION_DECO)
		local p = Class.make(J.GuidePage)
		p:page(Document.GUIDE_SEARCHING)
		level:drop(p, pos)
	end

	Random.popGenerator()
end

return EntranceRoom
