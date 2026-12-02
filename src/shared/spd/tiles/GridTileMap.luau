-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/GridTileMap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local DungeonTilemap = J.DungeonTilemap
local GridTileMap = Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.GridTileMap", DungeonTilemap)

function GridTileMap:init()
	DungeonTilemap.init(self, J.Assets.Environment.VISUAL_GRID)

	-- private int gridSetting = -1, before the constructor's body
	self.gridSetting = -1

	local level = J.Dungeon.level
	self:map(level.map, level:width())
end

function GridTileMap:updateMap()
	self.gridSetting = J.SPDSettings.visualGrid()
	DungeonTilemap.updateMap(self)
end

function GridTileMap:getTileVisual(pos: number, tile: number, _flat: boolean): number
	local DungeonTileSheet, Terrain = J.DungeonTileSheet, J.Terrain
	local mapWidth, gridSetting = self.mapWidth, self.gridSetting
	if gridSetting == -1 or (pos % mapWidth) % 2 ~= (pos // mapWidth) % 2 then
		return -1
	elseif DungeonTileSheet.floorTile(tile) or tile == Terrain.HIGH_GRASS or tile == Terrain.FURROWED_GRASS then
		return gridSetting
	elseif DungeonTileSheet.doorTile(tile) then
		if DungeonTileSheet.wallStitcheable(self._map[pos - mapWidth]) then
			return 12 + gridSetting
		elseif tile == Terrain.OPEN_DOOR then
			return 8 + gridSetting
		else
			return 4 + gridSetting
		end
	else
		return -1
	end
end

return GridTileMap
