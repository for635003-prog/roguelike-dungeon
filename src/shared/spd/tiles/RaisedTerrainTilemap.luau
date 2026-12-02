-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/RaisedTerrainTilemap.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local DungeonTilemap = J.DungeonTilemap
local RaisedTerrainTilemap =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.RaisedTerrainTilemap", DungeonTilemap)

function RaisedTerrainTilemap:init()
	DungeonTilemap.init(self, J.Assets.Environment.RAISED_TERRAIN)
	RaisedTerrainTilemap.skipCells:clear()
	local level = J.Dungeon.level
	self:map(level.map, level:width())
end

-- public static HashSet<Integer> skipCells (made in __clinit)
RaisedTerrainTilemap.skipCells = nil :: any

function RaisedTerrainTilemap.__clinit()
	RaisedTerrainTilemap.skipCells = Class.make(J.HashSet)
end

function RaisedTerrainTilemap:getTileVisual(pos: number, tile: number, flat: boolean): number
	if flat then
		return -1
	end

	if RaisedTerrainTilemap.skipCells:contains(pos) then
		return -1
	end

	local DungeonTileSheet, Terrain = J.DungeonTileSheet, J.Terrain

	-- Dungeon.depth is at least 1
	local region = (J.Dungeon.depth - 1) // 5
	local regionOffset = region * 8

	if tile == Terrain.HIGH_GRASS then
		if
			DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.RAISED_HIGH_GRASS, pos)
			== DungeonTileSheet.RAISED_HIGH_GRASS_ALT
		then
			return regionOffset + 2
		else
			return regionOffset
		end
	elseif tile == Terrain.FURROWED_GRASS then
		if
			DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.RAISED_FURROWED_GRASS, pos)
			== DungeonTileSheet.RAISED_FURROWED_ALT
		then
			return regionOffset + 1 + 2
		else
			return regionOffset + 1
		end
	elseif DungeonTileSheet.doorTile(tile) and self:wall(pos - 1) and self:wall(pos + 1) then
		return regionOffset + 4
	end

	return -1
end

-- private boolean wall(int cell)
function RaisedTerrainTilemap:wall(cell: number): boolean
	return J.DungeonTileSheet.wallStitcheable(self._map[cell])
end

return RaisedTerrainTilemap
