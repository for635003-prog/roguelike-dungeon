-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/DungeonTerrainTilemap.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class; MiningLevel is called directly since the caves-quest package (#140). Checked against the compiled original by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local DungeonTilemap = J.DungeonTilemap
local DungeonTerrainTilemap =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonTerrainTilemap", DungeonTilemap)

-- static DungeonTerrainTilemap instance
DungeonTerrainTilemap.instance = nil :: any

function DungeonTerrainTilemap:init()
	local level = J.Dungeon.level
	DungeonTilemap.init(self, level:tilesTex())

	self:map(level.map, level:width())

	DungeonTerrainTilemap.instance = self
end

function DungeonTerrainTilemap:getTileVisual(pos: number, tile: number, flat: boolean): number
	local DungeonTileSheet, Terrain = J.DungeonTileSheet, J.Terrain
	local map, mapWidth = self._map, self.mapWidth

	local visual = DungeonTileSheet.directVisuals:get(tile, -1)
	if visual ~= -1 then
		if visual == DungeonTileSheet.FLOOR_DECO and Class.isA(J.Dungeon.level, J.MiningLevel) then
			for _, i in J.PathFinder.NEIGHBOURS4 do
				if map[pos + i] == Terrain.MINE_BOULDER then
					visual = DungeonTileSheet.MINE_FLOOR_DECO_HEAVY
					break
				end
			end
		end
		return DungeonTileSheet.getVisualWithAlts(visual, pos)
	end

	if tile == Terrain.WATER then
		local CIRCLE4 = J.PathFinder.CIRCLE4
		return DungeonTileSheet.stitchWaterTile(
			map[pos + CIRCLE4[0]],
			map[pos + CIRCLE4[1]],
			map[pos + CIRCLE4[2]],
			map[pos + CIRCLE4[3]]
		)
	elseif tile == Terrain.CHASM then
		return DungeonTileSheet.stitchChasmTile(if pos > mapWidth then map[pos - mapWidth] else -1)
	end

	if not flat then
		if DungeonTileSheet.doorTile(tile) then
			return DungeonTileSheet.getRaisedDoorTile(tile, map[pos - mapWidth])
		elseif DungeonTileSheet.wallStitcheable(tile) then
			return DungeonTileSheet.getRaisedWallTile(
				tile,
				pos,
				if (pos + 1) % mapWidth ~= 0 then map[pos + 1] else -1,
				if pos + mapWidth < self.size then map[pos + mapWidth] else -1,
				if pos % mapWidth ~= 0 then map[pos - 1] else -1
			)
		elseif tile == Terrain.STATUE then
			return DungeonTileSheet.RAISED_STATUE
		elseif tile == Terrain.STATUE_SP then
			return DungeonTileSheet.RAISED_STATUE_SP
		elseif tile == Terrain.REGION_DECO then
			return DungeonTileSheet.RAISED_REGION_DECO
		elseif tile == Terrain.REGION_DECO_ALT then
			return DungeonTileSheet.RAISED_REGION_DECO_ALT
		elseif tile == Terrain.MINE_CRYSTAL then
			return DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.RAISED_MINE_CRYSTAL_BLUE_1, pos)
		elseif tile == Terrain.MINE_BOULDER then
			return DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.RAISED_MINE_BOULDER, pos)
		elseif tile == Terrain.ALCHEMY then
			return DungeonTileSheet.RAISED_ALCHEMY_POT
		elseif tile == Terrain.BARRICADE then
			return DungeonTileSheet.RAISED_BARRICADE
		elseif tile == Terrain.HIGH_GRASS then
			return DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.RAISED_HIGH_GRASS, pos)
		elseif tile == Terrain.FURROWED_GRASS then
			return DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.RAISED_FURROWED_GRASS, pos)
		else
			return DungeonTileSheet.NULL_TILE
		end
	else
		return DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.directFlatVisuals:get(tile), pos)
	end
end

function DungeonTerrainTilemap.tile(pos: number, tile: number): any
	local instance = DungeonTerrainTilemap.instance
	local img = Class.make(J.Image, instance.texture)
	img:frame(instance.tileset:get(instance:getTileVisual(pos, tile, true)))
	return img
end

function DungeonTerrainTilemap:needsRender(pos: number): boolean
	return DungeonTilemap.needsRender(self, pos) and self.data[pos] ~= J.DungeonTileSheet.WATER
end

return DungeonTerrainTilemap
