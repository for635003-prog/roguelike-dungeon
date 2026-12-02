-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/DungeonTileSheet.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its static blocks fill the tables from Terrain, so they run in __clinit
-- (docs/PORTING.md section 3). The private static `wallStitcheable` and `doorTiles` arrays are
-- module locals, as the public methods of the same names take them. MiningLevel (#140) and Blacksmith
-- are called directly. directFlatVisuals.get of a terrain with no flat
-- visual is null in Java, and unboxing it throws; getVisualWithAlts throws the same here. Checked
-- against the compiled original by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local JArray = J.JArray
local f32 = Jm.f32

local DungeonTileSheet = Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonTileSheet")

local WIDTH = 16

local function xy(x: number, y: number): number
	x -= 1
	y -= 1
	return x + WIDTH * y
end

--used in cases like map-edge decision making.
DungeonTileSheet.NULL_TILE = -1

--**********************************************************************
-- * Floor Tiles
-- **********************************************************************

local GROUND = xy(1, 1) --24 slots
DungeonTileSheet.FLOOR = GROUND + 0
DungeonTileSheet.FLOOR_DECO = GROUND + 1
DungeonTileSheet.GRASS = GROUND + 2
DungeonTileSheet.EMBERS = GROUND + 3
DungeonTileSheet.FLOOR_SP = GROUND + 4

DungeonTileSheet.MINE_FLOOR_DECO_HEAVY = GROUND + 5

DungeonTileSheet.FLOOR_ALT_1 = GROUND + 6
DungeonTileSheet.FLOOR_DECO_ALT = GROUND + 7
DungeonTileSheet.GRASS_ALT = GROUND + 8
DungeonTileSheet.EMBERS_ALT = GROUND + 9
DungeonTileSheet.FLOOR_SP_ALT = GROUND + 10

DungeonTileSheet.MINE_FLOOR_DECO_HEAVY_ALT = GROUND + 11

DungeonTileSheet.FLOOR_ALT_2 = GROUND + 12

DungeonTileSheet.ENTRANCE = GROUND + 16
DungeonTileSheet.EXIT = GROUND + 17
DungeonTileSheet.WELL = GROUND + 18
DungeonTileSheet.EMPTY_WELL = GROUND + 19
DungeonTileSheet.PEDESTAL = GROUND + 20

DungeonTileSheet.ENTRANCE_SP = GROUND + 22

DungeonTileSheet.CHASM = xy(9, 2) --8 slots
--chasm stitching visuals...
DungeonTileSheet.CHASM_FLOOR = DungeonTileSheet.CHASM + 1
DungeonTileSheet.CHASM_FLOOR_SP = DungeonTileSheet.CHASM + 2
DungeonTileSheet.CHASM_WALL = DungeonTileSheet.CHASM + 3
DungeonTileSheet.CHASM_WATER = DungeonTileSheet.CHASM + 4

--tiles that can stitch with chasms (from above), and which visual represents the stitching
DungeonTileSheet.chasmStitcheable = nil :: any

function DungeonTileSheet.stitchChasmTile(above: number): number
	--alt region deco has different visuals per region, but most commonly FLOOR_SP
	if above == J.Terrain.REGION_DECO_ALT then
		local depth = J.Dungeon.depth
		if depth <= 5 then
			return DungeonTileSheet.CHASM_FLOOR_SP
		end
		if depth <= 10 then
			return DungeonTileSheet.CHASM
		end
		if depth <= 20 then
			return DungeonTileSheet.CHASM_FLOOR_SP
		else
			return DungeonTileSheet.CHASM_FLOOR
		end
	end
	return DungeonTileSheet.chasmStitcheable:get(above, DungeonTileSheet.CHASM)
end

--**********************************************************************
-- * Water Tiles
-- **********************************************************************

DungeonTileSheet.WATER = xy(1, 3) --16 slots
--next 15 slots are all water stitching with ground.

--These tiles can stitch with water (the static HashSet `waterStitcheable`, filled in __clinit;
-- the method of the same name keeps the name, so the set is `_waterStitcheable`)
DungeonTileSheet._waterStitcheable = nil :: any

function DungeonTileSheet.waterStitcheable(tile: number): boolean
	--alt region deco has different visuals per region, is stitcheable in demon halls
	if tile == J.Terrain.REGION_DECO_ALT then
		if J.Dungeon.depth <= 20 then
			return false
		else
			return true
		end
	end
	return DungeonTileSheet._waterStitcheable:contains(tile)
end

--+1 for ground above, +2 for ground right, +4 for ground below, +8 for ground left.
function DungeonTileSheet.stitchWaterTile(top: number, right: number, bottom: number, left: number): number
	local result = DungeonTileSheet.WATER
	if DungeonTileSheet.waterStitcheable(top) then
		result += 1
	end
	if DungeonTileSheet.waterStitcheable(right) then
		result += 2
	end
	if DungeonTileSheet.waterStitcheable(bottom) then
		result += 4
	end
	if DungeonTileSheet.waterStitcheable(left) then
		result += 8
	end
	return result
end

function DungeonTileSheet.floorTile(tile: number): boolean
	return tile == J.Terrain.WATER
		or DungeonTileSheet.directVisuals:get(tile, DungeonTileSheet.CHASM) < DungeonTileSheet.CHASM
end

--**********************************************************************
-- Flat Tiles
-- **********************************************************************

local FLAT_WALLS = xy(1, 4) --16 slots
DungeonTileSheet.FLAT_WALL = FLAT_WALLS + 0
DungeonTileSheet.FLAT_WALL_DECO = FLAT_WALLS + 1
DungeonTileSheet.FLAT_BOOKSHELF = FLAT_WALLS + 2

DungeonTileSheet.FLAT_WALL_ALT = FLAT_WALLS + 4
DungeonTileSheet.FLAT_WALL_DECO_ALT = FLAT_WALLS + 5
DungeonTileSheet.FLAT_BOOKSHELF_ALT = FLAT_WALLS + 6

DungeonTileSheet.FLAT_DOOR = FLAT_WALLS + 8
DungeonTileSheet.FLAT_DOOR_OPEN = FLAT_WALLS + 9
DungeonTileSheet.FLAT_DOOR_LOCKED = FLAT_WALLS + 10
DungeonTileSheet.FLAT_DOOR_CRYSTAL = FLAT_WALLS + 11
DungeonTileSheet.UNLOCKED_EXIT = FLAT_WALLS + 12
DungeonTileSheet.LOCKED_EXIT = FLAT_WALLS + 13

DungeonTileSheet.FLAT_OTHER = xy(1, 5) --16 slots
local FLAT_OTHER = DungeonTileSheet.FLAT_OTHER
DungeonTileSheet.FLAT_ALCHEMY_POT = FLAT_OTHER + 0
DungeonTileSheet.FLAT_BARRICADE = FLAT_OTHER + 1
DungeonTileSheet.FLAT_HIGH_GRASS = FLAT_OTHER + 2
DungeonTileSheet.FLAT_FURROWED_GRASS = FLAT_OTHER + 3

DungeonTileSheet.FLAT_HIGH_GRASS_ALT = FLAT_OTHER + 5
DungeonTileSheet.FLAT_FURROWED_ALT = FLAT_OTHER + 6

DungeonTileSheet.FLAT_STATUE = FLAT_OTHER + 8
DungeonTileSheet.FLAT_STATUE_SP = FLAT_OTHER + 9
DungeonTileSheet.FLAT_REGION_DECO = FLAT_OTHER + 10
DungeonTileSheet.FLAT_REGION_DECO_ALT = FLAT_OTHER + 11

DungeonTileSheet.FLAT_MINE_CRYSTAL = FLAT_OTHER + 12
DungeonTileSheet.FLAT_MINE_CRYSTAL_ALT = FLAT_OTHER + 13
DungeonTileSheet.FLAT_MINE_CRYSTAL_ALT_2 = FLAT_OTHER + 14
DungeonTileSheet.FLAT_MINE_BOULDER = FLAT_OTHER + 12
DungeonTileSheet.FLAT_MINE_BOULDER_ALT = FLAT_OTHER + 13
DungeonTileSheet.FLAT_MINE_BOULDER_ALT_2 = FLAT_OTHER + 14

--**********************************************************************
-- * Raised Tiles, Lower Layer
-- **********************************************************************

local RAISED_WALLS = xy(1, 6) --32 slots
--+1 for open to the right, +2 for open to the left
DungeonTileSheet.RAISED_WALL = RAISED_WALLS + 0
DungeonTileSheet.RAISED_WALL_DECO = RAISED_WALLS + 4
--wall that appears behind a top/bottom doorway
DungeonTileSheet.RAISED_WALL_DOOR = RAISED_WALLS + 8
DungeonTileSheet.RAISED_WALL_BOOKSHELF = RAISED_WALLS + 12

DungeonTileSheet.RAISED_WALL_ALT = RAISED_WALLS + 16
DungeonTileSheet.RAISED_WALL_DECO_ALT = RAISED_WALLS + 20
DungeonTileSheet.RAISED_WALL_BOOKSHELF_ALT = RAISED_WALLS + 28

--we use an array instead of a collection because the small element count
-- makes array traversal much faster than something like HashSet.contains.

--These tiles count as wall for the purposes of wall stitching (filled in __clinit)
local wallStitcheable: any = nil

function DungeonTileSheet.wallStitcheable(tile: number): boolean
	for _, i in wallStitcheable do
		if tile == i then
			return true
		end
	end
	return false
end

function DungeonTileSheet.getRaisedWallTile(
	tile: number,
	pos: number,
	right: number,
	below: number,
	left: number
): number
	local Terrain = J.Terrain
	local result

	if below == -1 or DungeonTileSheet.wallStitcheable(below) then
		return -1
	elseif DungeonTileSheet.doorTile(below) then
		result = DungeonTileSheet.RAISED_WALL_DOOR
	elseif tile == Terrain.WALL or tile == Terrain.SECRET_DOOR then
		result = DungeonTileSheet.RAISED_WALL
	elseif tile == Terrain.WALL_DECO then
		result = DungeonTileSheet.RAISED_WALL_DECO
	elseif tile == Terrain.BOOKSHELF then
		result = DungeonTileSheet.RAISED_WALL_BOOKSHELF
	else
		return -1
	end

	result = DungeonTileSheet.getVisualWithAlts(result, pos)

	if not DungeonTileSheet.wallStitcheable(right) then
		result += 1
	end
	if not DungeonTileSheet.wallStitcheable(left) then
		result += 2
	end
	return result
end

local RAISED_DOORS = xy(1, 8) --8 slots
DungeonTileSheet.RAISED_DOOR = RAISED_DOORS + 0
DungeonTileSheet.RAISED_DOOR_OPEN = RAISED_DOORS + 1
DungeonTileSheet.RAISED_DOOR_LOCKED = RAISED_DOORS + 2
DungeonTileSheet.RAISED_DOOR_CRYSTAL = RAISED_DOORS + 3
--floor tile that appears on a top/bottom doorway
DungeonTileSheet.RAISED_DOOR_SIDEWAYS = RAISED_DOORS + 4

function DungeonTileSheet.getRaisedDoorTile(tile: number, below: number): number
	local Terrain = J.Terrain
	if DungeonTileSheet.wallStitcheable(below) then
		return DungeonTileSheet.RAISED_DOOR_SIDEWAYS
	elseif tile == Terrain.DOOR then
		return DungeonTileSheet.RAISED_DOOR
	elseif tile == Terrain.OPEN_DOOR then
		return DungeonTileSheet.RAISED_DOOR_OPEN
	elseif tile == Terrain.LOCKED_DOOR then
		return DungeonTileSheet.RAISED_DOOR_LOCKED
	elseif tile == Terrain.HERO_LKD_DR then
		return DungeonTileSheet.RAISED_DOOR_LOCKED
	elseif tile == Terrain.CRYSTAL_DOOR then
		return DungeonTileSheet.RAISED_DOOR_CRYSTAL
	else
		return -1
	end
end

-- private static int[] doorTiles (filled in __clinit)
local doorTiles: any = nil

function DungeonTileSheet.doorTile(tile: number): boolean
	for _, i in doorTiles do
		if tile == i then
			return true
		end
	end
	return false
end

local RAISED_OTHER = xy(9, 8) --24 slots
DungeonTileSheet.RAISED_ALCHEMY_POT = RAISED_OTHER + 0
DungeonTileSheet.RAISED_BARRICADE = RAISED_OTHER + 1
DungeonTileSheet.RAISED_HIGH_GRASS = RAISED_OTHER + 2
DungeonTileSheet.RAISED_FURROWED_GRASS = RAISED_OTHER + 3

DungeonTileSheet.RAISED_HIGH_GRASS_ALT = RAISED_OTHER + 5
DungeonTileSheet.RAISED_FURROWED_ALT = RAISED_OTHER + 6

DungeonTileSheet.RAISED_STATUE = RAISED_OTHER + 8
DungeonTileSheet.RAISED_STATUE_SP = RAISED_OTHER + 9
DungeonTileSheet.RAISED_REGION_DECO = RAISED_OTHER + 10
DungeonTileSheet.RAISED_REGION_DECO_ALT = RAISED_OTHER + 11

DungeonTileSheet.RAISED_MINE_CRYSTAL_BLUE_1 = RAISED_OTHER + 12 --blue1 is the default
DungeonTileSheet.RAISED_MINE_CRYSTAL_BLUE_2 = RAISED_OTHER + 13
DungeonTileSheet.RAISED_MINE_CRYSTAL_GREEN_1 = RAISED_OTHER + 14
DungeonTileSheet.RAISED_MINE_CRYSTAL_GREEN_2 = RAISED_OTHER + 15
DungeonTileSheet.RAISED_MINE_CRYSTAL_RED_1 = RAISED_OTHER + 16
DungeonTileSheet.RAISED_MINE_CRYSTAL_RED_2 = RAISED_OTHER + 17

DungeonTileSheet.RAISED_MINE_BOULDER = RAISED_OTHER + 12
DungeonTileSheet.RAISED_MINE_BOULDER_ALT = RAISED_OTHER + 13
DungeonTileSheet.RAISED_MINE_BOULDER_ALT_2 = RAISED_OTHER + 14

--**********************************************************************
-- * Raised Tiles, Upper Layer
-- **********************************************************************

--+1 for open right, +2 for open right-below, +4 for open left-below, +8 for open left.
DungeonTileSheet.WALLS_INTERNAL = xy(1, 10) --48 slots
local WALL_INTERNAL = DungeonTileSheet.WALLS_INTERNAL + 0
local WALL_INTERNAL_DECO = DungeonTileSheet.WALLS_INTERNAL + 16
local WALL_INTERNAL_WOODEN = DungeonTileSheet.WALLS_INTERNAL + 32

function DungeonTileSheet.stitchInternalWallTile(
	tile: number,
	right: number,
	rightBelow: number,
	below: number,
	leftBelow: number,
	left: number
): number
	local Terrain = J.Terrain
	local result

	if tile == Terrain.BOOKSHELF or below == Terrain.BOOKSHELF then
		result = WALL_INTERNAL_WOODEN
	--TODO currently this line on triggers on mining floors, do we want to make it universal?
	elseif J.Dungeon.branch == 1 and tile == Terrain.WALL_DECO then
		result = WALL_INTERNAL_DECO
	else
		result = WALL_INTERNAL
	end

	if not DungeonTileSheet.wallStitcheable(right) then
		result += 1
	end
	if not DungeonTileSheet.wallStitcheable(rightBelow) then
		result += 2
	end
	if not DungeonTileSheet.wallStitcheable(leftBelow) then
		result += 4
	end
	if not DungeonTileSheet.wallStitcheable(left) then
		result += 8
	end
	return result
end

--+1 for open to the down-right, +2 for open to the down-left
local WALLS_OVERHANG = xy(1, 13) --32 slots
DungeonTileSheet.WALL_OVERHANG = WALLS_OVERHANG + 0
DungeonTileSheet.WALL_OVERHANG_DECO = WALLS_OVERHANG + 4
DungeonTileSheet.WALL_OVERHANG_WOODEN = WALLS_OVERHANG + 8
DungeonTileSheet.DOOR_SIDEWAYS_OVERHANG = WALLS_OVERHANG + 16
DungeonTileSheet.DOOR_SIDEWAYS_OVERHANG_CLOSED = WALLS_OVERHANG + 20
DungeonTileSheet.DOOR_SIDEWAYS_OVERHANG_LOCKED = WALLS_OVERHANG + 24
DungeonTileSheet.DOOR_SIDEWAYS_OVERHANG_CRYSTAL = WALLS_OVERHANG + 28

function DungeonTileSheet.stitchWallOverhangTile(
	tile: number,
	rightBelow: number,
	below: number,
	leftBelow: number
): number
	local Terrain = J.Terrain
	local visual
	-- selene: allow(if_same_then_else)
	if tile == Terrain.OPEN_DOOR then
		visual = DungeonTileSheet.DOOR_SIDEWAYS_OVERHANG
	elseif tile == Terrain.DOOR then
		visual = DungeonTileSheet.DOOR_SIDEWAYS_OVERHANG_CLOSED
	elseif tile == Terrain.LOCKED_DOOR then
		visual = DungeonTileSheet.DOOR_SIDEWAYS_OVERHANG_LOCKED
	elseif tile == Terrain.HERO_LKD_DR then
		visual = DungeonTileSheet.DOOR_SIDEWAYS_OVERHANG_LOCKED
	elseif tile == Terrain.CRYSTAL_DOOR then
		visual = DungeonTileSheet.DOOR_SIDEWAYS_OVERHANG_CRYSTAL
	--TODO currently this line on triggers on mining floors, do we want to make it universal?
	elseif J.Dungeon.branch == 1 and below == Terrain.WALL_DECO then
		visual = DungeonTileSheet.WALL_OVERHANG_DECO
	elseif below == Terrain.BOOKSHELF then
		visual = DungeonTileSheet.WALL_OVERHANG_WOODEN
	else
		visual = DungeonTileSheet.WALL_OVERHANG
	end

	if not DungeonTileSheet.wallStitcheable(rightBelow) then
		visual += 1
	end
	if not DungeonTileSheet.wallStitcheable(leftBelow) then
		visual += 2
	end

	return visual
end

DungeonTileSheet.DOOR_OVERHANG = xy(1, 15) --8 slots
DungeonTileSheet.DOOR_OVERHANG_OPEN = DungeonTileSheet.DOOR_OVERHANG + 1
DungeonTileSheet.DOOR_OVERHANG_CRYSTAL = DungeonTileSheet.DOOR_OVERHANG + 2
DungeonTileSheet.DOOR_SIDEWAYS = DungeonTileSheet.DOOR_OVERHANG + 3
DungeonTileSheet.DOOR_SIDEWAYS_LOCKED = DungeonTileSheet.DOOR_OVERHANG + 4
DungeonTileSheet.DOOR_SIDEWAYS_CRYSTAL = DungeonTileSheet.DOOR_OVERHANG + 5
--exit visuals are rendered flat atm, so they actually underhang
DungeonTileSheet.EXIT_UNDERHANG = DungeonTileSheet.DOOR_OVERHANG + 6

local OTHER_OVERHANG = xy(9, 15) --24 slots
DungeonTileSheet.ALCHEMY_POT_OVERHANG = OTHER_OVERHANG + 0
DungeonTileSheet.BARRICADE_OVERHANG = OTHER_OVERHANG + 1
DungeonTileSheet.HIGH_GRASS_OVERHANG = OTHER_OVERHANG + 2
DungeonTileSheet.FURROWED_OVERHANG = OTHER_OVERHANG + 3

DungeonTileSheet.HIGH_GRASS_OVERHANG_ALT = OTHER_OVERHANG + 5
DungeonTileSheet.FURROWED_OVERHANG_ALT = OTHER_OVERHANG + 6

DungeonTileSheet.STATUE_OVERHANG = OTHER_OVERHANG + 8
DungeonTileSheet.STATUE_SP_OVERHANG = OTHER_OVERHANG + 9
DungeonTileSheet.REGION_DECO_OVERHANG = OTHER_OVERHANG + 10
DungeonTileSheet.REGION_DECO_ALT_OVERHANG = OTHER_OVERHANG + 11

DungeonTileSheet.MINE_CRYSTAL_OVERHANG_BLUE = OTHER_OVERHANG + 12
DungeonTileSheet.MINE_CRYSTAL_OVERHANG_GREEN = OTHER_OVERHANG + 13
DungeonTileSheet.MINE_CRYSTAL_OVERHANG_RED = OTHER_OVERHANG + 14
DungeonTileSheet.MINE_BOULDER_OVERHANG = OTHER_OVERHANG + 12
DungeonTileSheet.MINE_BOULDER_OVERHANG_ALT = OTHER_OVERHANG + 13
DungeonTileSheet.MINE_BOULDER_OVERHANG_ALT_2 = OTHER_OVERHANG + 14

--**********************************************************************
-- * Logic for the selection of tile visuals
-- **********************************************************************

--These visuals always directly represent a game tile with no stitching required (filled in __clinit)
DungeonTileSheet.directVisuals = nil :: any

--These visuals directly represent game tiles (no stitching) when terrain is being shown as flat
DungeonTileSheet.directFlatVisuals = nil :: any

--**********************************************************************
-- * Logic for the selection of alternate tile visuals
-- **********************************************************************

-- public static byte[] tileVariance
DungeonTileSheet.tileVariance = nil :: any

-- setupVariance(int size, long seed): the seed is a Long.box or a number
function DungeonTileSheet.setupVariance(size: number, seed: any)
	local Random = J.Random
	Random.pushGenerator(seed)

	local tileVariance = JArray.new(size, 0)
	DungeonTileSheet.tileVariance = tileVariance
	for i = 0, tileVariance.length - 1 do
		-- (byte) of 0..99 keeps the value
		tileVariance[i] = Random.Int(100)
	end

	Random.popGenerator()
	DungeonTileSheet.updateAltVariants()
end

-- private static class tileAlt: the chances are floats, the alts the visuals in the same order
local function tileAlt(chances: { number }, ...: number): any
	local c = JArray.new(#chances, 0)
	for i, v in chances do
		c[i - 1] = f32(v)
	end
	return { chances = c, alts = JArray.of(...) }
end

-- private static SparseArray<tileAlt> tileAltVisuals (filled in __clinit)
local tileAltVisuals: any = nil

function DungeonTileSheet.updateAltVariants()
	if Class.isA(J.Dungeon.level, J.MiningLevel) then
		local Quest = J.Blacksmith.Quest
		local S = DungeonTileSheet
		if Quest.Type() == Quest.CRYSTAL then
			tileAltVisuals:put(
				S.FLAT_MINE_CRYSTAL,
				tileAlt({ 66.7, 33.3 }, S.FLAT_MINE_CRYSTAL_ALT, S.FLAT_MINE_CRYSTAL_ALT_2)
			)
			tileAltVisuals:put(
				S.RAISED_MINE_CRYSTAL_BLUE_1,
				tileAlt(
					{ 83.3, 66.7, 50, 33.3, 16.7 },
					S.RAISED_MINE_CRYSTAL_BLUE_2,
					S.RAISED_MINE_CRYSTAL_GREEN_1,
					S.RAISED_MINE_CRYSTAL_GREEN_2,
					S.RAISED_MINE_CRYSTAL_RED_1,
					S.RAISED_MINE_CRYSTAL_RED_2
				)
			)
			tileAltVisuals:put(
				S.MINE_CRYSTAL_OVERHANG_BLUE,
				tileAlt({ 66.7, 33.3 }, S.MINE_CRYSTAL_OVERHANG_GREEN, S.MINE_CRYSTAL_OVERHANG_RED)
			)
		elseif Quest.Type() == Quest.GNOLL then
			tileAltVisuals:put(S.MINE_FLOOR_DECO_HEAVY, tileAlt({ 50 }, S.MINE_FLOOR_DECO_HEAVY_ALT))
			tileAltVisuals:put(
				S.FLAT_MINE_BOULDER,
				tileAlt({ 66.7, 33.3 }, S.FLAT_MINE_BOULDER_ALT, S.FLAT_MINE_BOULDER_ALT_2)
			)
			tileAltVisuals:put(
				S.RAISED_MINE_BOULDER,
				tileAlt({ 66.7, 33.3 }, S.RAISED_MINE_BOULDER_ALT, S.RAISED_MINE_BOULDER_ALT_2)
			)
			tileAltVisuals:put(
				S.MINE_BOULDER_OVERHANG,
				tileAlt({ 66.7, 33.3 }, S.MINE_BOULDER_OVERHANG_ALT, S.MINE_BOULDER_OVERHANG_ALT_2)
			)
		end
	end
end

--alt visual priority is back to front, so put lowest chance ones last
--e.g. a 67% and a 33% chance work out to 33% chance each with a 33% chance of no alt
-- (a null visual, from directFlatVisuals.get of a terrain with no flat visual, throws, as Java's
-- unboxing of it does)
function DungeonTileSheet.getVisualWithAlts(visual: number?, pos: number): number
	if visual == nil then
		Jm.throw("NullPointerException", "getVisualWithAlts of a null visual")
	end
	local v = visual :: number
	if tileAltVisuals:containsKey(v) then
		local alts = tileAltVisuals:get(v)
		for i = 0, alts.chances.length - 1 do
			if DungeonTileSheet.tileVariance[pos] < alts.chances[i] then
				v = alts.alts[i]
			end
		end
	end
	return v
end

-- the static blocks, in source order
function DungeonTileSheet.__clinit()
	local Terrain = J.Terrain
	local SparseArray = J.SparseArray
	local S = DungeonTileSheet

	local chasmStitcheable = Class.make(SparseArray)
	S.chasmStitcheable = chasmStitcheable
	--floor
	chasmStitcheable:put(Terrain.EMPTY, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.GRASS, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.EMBERS, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.EMPTY_WELL, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.HIGH_GRASS, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.FURROWED_GRASS, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.EMPTY_DECO, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.CUSTOM_DECO, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.EMPTY_WELL, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.WELL, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.STATUE, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.REGION_DECO, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.SECRET_TRAP, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.INACTIVE_TRAP, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.TRAP, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.BOOKSHELF, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.BARRICADE, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.PEDESTAL, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.CUSTOM_DECO_EMPTY, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.MINE_BOULDER, S.CHASM_FLOOR)
	chasmStitcheable:put(Terrain.MINE_CRYSTAL, S.CHASM_FLOOR)

	--special floor
	chasmStitcheable:put(Terrain.EMPTY_SP, S.CHASM_FLOOR_SP)
	chasmStitcheable:put(Terrain.STATUE_SP, S.CHASM_FLOOR_SP)

	--wall
	chasmStitcheable:put(Terrain.WALL, S.CHASM_WALL)
	chasmStitcheable:put(Terrain.DOOR, S.CHASM_WALL)
	chasmStitcheable:put(Terrain.OPEN_DOOR, S.CHASM_WALL)
	chasmStitcheable:put(Terrain.LOCKED_DOOR, S.CHASM_WALL)
	chasmStitcheable:put(Terrain.HERO_LKD_DR, S.CHASM_WALL)
	chasmStitcheable:put(Terrain.SECRET_DOOR, S.CHASM_WALL)
	chasmStitcheable:put(Terrain.WALL_DECO, S.CHASM_WALL)

	--water
	chasmStitcheable:put(Terrain.WATER, S.CHASM_WATER)

	local water = Class.make(J.HashSet)
	for _, t in
		{
			Terrain.EMPTY,
			Terrain.GRASS,
			Terrain.EMPTY_WELL,
			Terrain.ENTRANCE,
			Terrain.EXIT,
			Terrain.EMBERS,
			Terrain.BARRICADE,
			Terrain.HIGH_GRASS,
			Terrain.FURROWED_GRASS,
			Terrain.SECRET_TRAP,
			Terrain.TRAP,
			Terrain.INACTIVE_TRAP,
			Terrain.EMPTY_DECO,
			Terrain.CUSTOM_DECO,
			Terrain.WELL,
			Terrain.STATUE,
			Terrain.REGION_DECO,
			Terrain.ALCHEMY,
			Terrain.CUSTOM_DECO_EMPTY,
			Terrain.MINE_CRYSTAL,
			Terrain.MINE_BOULDER,
			Terrain.DOOR,
			Terrain.OPEN_DOOR,
			Terrain.LOCKED_DOOR,
			Terrain.HERO_LKD_DR,
			Terrain.CRYSTAL_DOOR,
		}
	do
		water:add(t)
	end
	S._waterStitcheable = water

	wallStitcheable = JArray.of(
		Terrain.WALL,
		Terrain.WALL_DECO,
		Terrain.SECRET_DOOR,
		Terrain.LOCKED_EXIT,
		Terrain.UNLOCKED_EXIT,
		Terrain.BOOKSHELF,
		S.NULL_TILE
	)

	doorTiles =
		JArray.of(Terrain.DOOR, Terrain.LOCKED_DOOR, Terrain.HERO_LKD_DR, Terrain.CRYSTAL_DOOR, Terrain.OPEN_DOOR)

	local directVisuals = Class.make(SparseArray)
	S.directVisuals = directVisuals
	directVisuals:put(Terrain.EMPTY, S.FLOOR)
	directVisuals:put(Terrain.GRASS, S.GRASS)
	directVisuals:put(Terrain.EMPTY_WELL, S.EMPTY_WELL)
	directVisuals:put(Terrain.ENTRANCE, S.ENTRANCE)
	directVisuals:put(Terrain.EXIT, S.EXIT)
	directVisuals:put(Terrain.EMBERS, S.EMBERS)
	directVisuals:put(Terrain.PEDESTAL, S.PEDESTAL)
	directVisuals:put(Terrain.EMPTY_SP, S.FLOOR_SP)
	directVisuals:put(Terrain.ENTRANCE_SP, S.ENTRANCE_SP)

	directVisuals:put(Terrain.SECRET_TRAP, directVisuals:get(Terrain.EMPTY))
	directVisuals:put(Terrain.TRAP, directVisuals:get(Terrain.EMPTY))
	directVisuals:put(Terrain.INACTIVE_TRAP, directVisuals:get(Terrain.EMPTY))
	directVisuals:put(Terrain.CUSTOM_DECO, directVisuals:get(Terrain.EMPTY))
	directVisuals:put(Terrain.CUSTOM_DECO_EMPTY, directVisuals:get(Terrain.EMPTY))
	directVisuals:put(Terrain.CUSTOM_DECO_WTR, S.WATER)

	directVisuals:put(Terrain.EMPTY_DECO, S.FLOOR_DECO)
	directVisuals:put(Terrain.EMPTY_DECO, S.FLOOR_DECO)
	directVisuals:put(Terrain.LOCKED_EXIT, S.LOCKED_EXIT)
	directVisuals:put(Terrain.UNLOCKED_EXIT, S.UNLOCKED_EXIT)
	directVisuals:put(Terrain.WELL, S.WELL)

	local directFlatVisuals = Class.make(SparseArray)
	S.directFlatVisuals = directFlatVisuals
	directFlatVisuals:put(Terrain.WALL, S.FLAT_WALL)
	directFlatVisuals:put(Terrain.DOOR, S.FLAT_DOOR)
	directFlatVisuals:put(Terrain.OPEN_DOOR, S.FLAT_DOOR_OPEN)
	directFlatVisuals:put(Terrain.LOCKED_DOOR, S.FLAT_DOOR_LOCKED)
	directFlatVisuals:put(Terrain.HERO_LKD_DR, S.FLAT_DOOR_LOCKED)
	directFlatVisuals:put(Terrain.CRYSTAL_DOOR, S.FLAT_DOOR_CRYSTAL)
	directFlatVisuals:put(Terrain.WALL_DECO, S.FLAT_WALL_DECO)
	directFlatVisuals:put(Terrain.BOOKSHELF, S.FLAT_BOOKSHELF)
	directFlatVisuals:put(Terrain.ALCHEMY, S.FLAT_ALCHEMY_POT)
	directFlatVisuals:put(Terrain.BARRICADE, S.FLAT_BARRICADE)
	directFlatVisuals:put(Terrain.HIGH_GRASS, S.FLAT_HIGH_GRASS)
	directFlatVisuals:put(Terrain.FURROWED_GRASS, S.FLAT_FURROWED_GRASS)

	directFlatVisuals:put(Terrain.STATUE, S.FLAT_STATUE)
	directFlatVisuals:put(Terrain.STATUE_SP, S.FLAT_STATUE_SP)
	directFlatVisuals:put(Terrain.REGION_DECO, S.FLAT_REGION_DECO)
	directFlatVisuals:put(Terrain.REGION_DECO_ALT, S.FLAT_REGION_DECO_ALT)

	directFlatVisuals:put(Terrain.MINE_CRYSTAL, S.FLAT_MINE_CRYSTAL)
	directFlatVisuals:put(Terrain.MINE_BOULDER, S.FLAT_MINE_BOULDER)

	directFlatVisuals:put(Terrain.SECRET_DOOR, directFlatVisuals:get(Terrain.WALL))

	tileAltVisuals = Class.make(SparseArray)
	tileAltVisuals:put(S.FLOOR, tileAlt({ 52.5, 5 }, S.FLOOR_ALT_1, S.FLOOR_ALT_2))
	tileAltVisuals:put(S.GRASS, tileAlt({ 50 }, S.GRASS_ALT))
	tileAltVisuals:put(S.FLAT_WALL, tileAlt({ 50 }, S.FLAT_WALL_ALT))
	tileAltVisuals:put(S.EMBERS, tileAlt({ 50 }, S.EMBERS_ALT))
	tileAltVisuals:put(S.FLAT_WALL_DECO, tileAlt({ 50 }, S.FLAT_WALL_DECO_ALT))
	tileAltVisuals:put(S.FLOOR_SP, tileAlt({ 50 }, S.FLOOR_SP_ALT))
	tileAltVisuals:put(S.FLOOR_DECO, tileAlt({ 50 }, S.FLOOR_DECO_ALT))
	tileAltVisuals:put(S.GRASS, tileAlt({ 50 }, S.GRASS_ALT))

	tileAltVisuals:put(S.FLAT_BOOKSHELF, tileAlt({ 50 }, S.FLAT_BOOKSHELF_ALT))
	tileAltVisuals:put(S.FLAT_HIGH_GRASS, tileAlt({ 50 }, S.FLAT_HIGH_GRASS_ALT))
	tileAltVisuals:put(S.FLAT_FURROWED_GRASS, tileAlt({ 50 }, S.FLAT_FURROWED_ALT))

	tileAltVisuals:put(S.RAISED_WALL, tileAlt({ 50 }, S.RAISED_WALL_ALT))
	tileAltVisuals:put(S.RAISED_WALL_DECO, tileAlt({ 50 }, S.RAISED_WALL_DECO_ALT))
	tileAltVisuals:put(S.RAISED_WALL_BOOKSHELF, tileAlt({ 50 }, S.RAISED_WALL_BOOKSHELF_ALT))

	tileAltVisuals:put(S.RAISED_HIGH_GRASS, tileAlt({ 50 }, S.RAISED_HIGH_GRASS_ALT))
	tileAltVisuals:put(S.RAISED_FURROWED_GRASS, tileAlt({ 50 }, S.RAISED_FURROWED_ALT))
	tileAltVisuals:put(S.HIGH_GRASS_OVERHANG, tileAlt({ 50 }, S.HIGH_GRASS_OVERHANG_ALT))
	tileAltVisuals:put(S.FURROWED_OVERHANG, tileAlt({ 50 }, S.FURROWED_OVERHANG_ALT))
end

return DungeonTileSheet
