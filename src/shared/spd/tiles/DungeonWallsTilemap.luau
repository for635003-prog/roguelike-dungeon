-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/DungeonWallsTilemap.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local DungeonTilemap = J.DungeonTilemap
local DungeonWallsTilemap =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonWallsTilemap", DungeonTilemap)

-- public static HashSet<Integer> skipCells (made in __clinit)
DungeonWallsTilemap.skipCells = nil :: any

function DungeonWallsTilemap.__clinit()
	DungeonWallsTilemap.skipCells = Class.make(J.HashSet)
end

function DungeonWallsTilemap:init()
	local level = J.Dungeon.level
	DungeonTilemap.init(self, level:tilesTex())
	DungeonWallsTilemap.skipCells:clear()
	self:map(level.map, level:width())
end

function DungeonWallsTilemap:getTileVisual(pos: number, tile: number, flat: boolean): number
	if flat then
		return -1
	end

	local DungeonTileSheet, Terrain = J.DungeonTileSheet, J.Terrain
	local map, mapWidth, size = self._map, self.mapWidth, self.size

	if DungeonTileSheet.wallStitcheable(tile) then
		if pos + mapWidth < size and not DungeonTileSheet.wallStitcheable(map[pos + mapWidth]) then
			if map[pos + mapWidth] == Terrain.DOOR then
				return DungeonTileSheet.DOOR_SIDEWAYS
			elseif map[pos + mapWidth] == Terrain.LOCKED_DOOR then
				return DungeonTileSheet.DOOR_SIDEWAYS_LOCKED
			elseif map[pos + mapWidth] == Terrain.HERO_LKD_DR then
				return DungeonTileSheet.DOOR_SIDEWAYS_LOCKED
			elseif map[pos + mapWidth] == Terrain.CRYSTAL_DOOR then
				return DungeonTileSheet.DOOR_SIDEWAYS_CRYSTAL
			elseif map[pos + mapWidth] == Terrain.OPEN_DOOR then
				return DungeonTileSheet.NULL_TILE
			end
		else
			return DungeonTileSheet.stitchInternalWallTile(
				tile,
				if (pos + 1) % mapWidth ~= 0 then map[pos + 1] else -1,
				if (pos + 1) % mapWidth ~= 0 and pos + mapWidth < size then map[pos + 1 + mapWidth] else -1,
				if pos + mapWidth < size then map[pos + mapWidth] else -1,
				if pos % mapWidth ~= 0 and pos + mapWidth < size then map[pos - 1 + mapWidth] else -1,
				if pos % mapWidth ~= 0 then map[pos - 1] else -1
			)
		end
	end

	if DungeonWallsTilemap.skipCells:contains(pos) then
		return -1
	end

	local level = J.Dungeon.level
	local below = map[pos + mapWidth]
	if map[pos] == Terrain.LOCKED_EXIT or map[pos] == Terrain.UNLOCKED_EXIT then
		return DungeonTileSheet.EXIT_UNDERHANG
	elseif pos + mapWidth < size and DungeonTileSheet.wallStitcheable(map[pos + mapWidth]) then
		return DungeonTileSheet.stitchWallOverhangTile(
			tile,
			if (pos + 1) % mapWidth ~= 0 then map[pos + 1 + mapWidth] else -1,
			map[pos + mapWidth],
			if pos % mapWidth ~= 0 then map[pos - 1 + mapWidth] else -1
		)
	elseif level:insideMap(pos) and below == Terrain.DOOR then
		return DungeonTileSheet.DOOR_OVERHANG
	elseif level:insideMap(pos) and below == Terrain.LOCKED_DOOR then
		return DungeonTileSheet.DOOR_OVERHANG
	elseif level:insideMap(pos) and below == Terrain.HERO_LKD_DR then
		return DungeonTileSheet.DOOR_OVERHANG
	elseif level:insideMap(pos) and below == Terrain.OPEN_DOOR then
		return DungeonTileSheet.DOOR_OVERHANG_OPEN
	elseif level:insideMap(pos) and below == Terrain.CRYSTAL_DOOR then
		return DungeonTileSheet.DOOR_OVERHANG_CRYSTAL
	elseif pos + mapWidth < size and below == Terrain.STATUE then
		return DungeonTileSheet.STATUE_OVERHANG
	elseif pos + mapWidth < size and below == Terrain.STATUE_SP then
		return DungeonTileSheet.STATUE_SP_OVERHANG
	elseif pos + mapWidth < size and below == Terrain.REGION_DECO then
		return DungeonTileSheet.REGION_DECO_OVERHANG
	elseif pos + mapWidth < size and below == Terrain.REGION_DECO_ALT then
		return DungeonTileSheet.REGION_DECO_ALT_OVERHANG
	elseif pos + mapWidth < size and below == Terrain.MINE_CRYSTAL then
		return DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.MINE_CRYSTAL_OVERHANG_BLUE, pos + mapWidth)
	elseif pos + mapWidth < size and below == Terrain.MINE_BOULDER then
		return DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.MINE_BOULDER_OVERHANG, pos + mapWidth)
	elseif pos + mapWidth < size and below == Terrain.ALCHEMY then
		return DungeonTileSheet.ALCHEMY_POT_OVERHANG
	elseif pos + mapWidth < size and below == Terrain.BARRICADE then
		return DungeonTileSheet.BARRICADE_OVERHANG
	elseif pos + mapWidth < size and below == Terrain.HIGH_GRASS then
		return DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.HIGH_GRASS_OVERHANG, pos + mapWidth)
	elseif pos + mapWidth < size and below == Terrain.FURROWED_GRASS then
		return DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.FURROWED_OVERHANG, pos + mapWidth)
	end

	return -1
end

function DungeonWallsTilemap:overlapsPoint(_x: number, _y: number): boolean
	return true
end

function DungeonWallsTilemap:overlapsScreenPoint(_x: number, _y: number): boolean
	return true
end

return DungeonWallsTilemap
