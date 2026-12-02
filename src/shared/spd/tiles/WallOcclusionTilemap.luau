-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/WallOcclusionTilemap.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local DungeonTilemap = J.DungeonTilemap
local WallOcclusionTilemap =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.WallOcclusionTilemap", DungeonTilemap)

WallOcclusionTilemap.SIZE = 16

--direct values
local CLEARED = 0
local EMPTY = 0
local DOOR_VERT = 6 --per-region variants in each row down
local DOOR_HORIZ = 7 --per-region variants in each row down

--modifiers, added together to form tile
local WALL_ABOVE = 40
local WALL_LEFT_BELOW = 1
local WALL_LEFT = 2
local WALL_LEFT_ABOVE = 3
local WALL_LEFT_BOTH = 4 --both above and below
local WALL_RIGHT_BELOW = 8
local WALL_RIGHT = 16
local WALL_RIGHT_ABOVE = 24
local WALL_RIGHT_BOTH = 32 --both above and below

function WallOcclusionTilemap:init()
	DungeonTilemap.init(self, J.Assets.Environment.OCCLUSION_SHADOWS)
	local level = J.Dungeon.level
	self:map(level.map, level:width())
end

function WallOcclusionTilemap:getTileVisual(pos: number, tile: number, _flat: boolean): number
	local level = J.Dungeon.level
	if not level:insideMap(pos) or not level.discoverable[pos] then
		return CLEARED
	end

	local DungeonTileSheet = J.DungeonTileSheet
	local mapWidth = self.mapWidth

	local curr = EMPTY
	if DungeonTileSheet.doorTile(tile) then
		-- Dungeon.depth is at least 1
		local region = (J.Dungeon.depth - 1) % 5 + 1
		if self:wall(pos - 1) and self:wall(pos + 1) then
			curr = DOOR_HORIZ + 8 * region
		else
			curr = DOOR_VERT + 8 * region
		end
	elseif not DungeonTileSheet.wallStitcheable(tile) and not level.pit[pos] then
		--branch for above wall
		--we specifically skip this for alchemy pots to preserve their passthrough to water layer
		if self:wall(pos - mapWidth) and self._map[pos] ~= J.Terrain.ALCHEMY then
			curr += WALL_ABOVE

			--left
			if self:wall(pos - 1) then
				curr += WALL_LEFT
			elseif self:wall(pos + mapWidth - 1) then
				curr += WALL_LEFT_BELOW
			end

			--right
			if self:wall(pos + 1) then
				curr += WALL_RIGHT
			elseif self:wall(pos + mapWidth + 1) then
				curr += WALL_RIGHT_BELOW
			end

		--more cases for no wall above
		else
			--left
			if self:wall(pos - 1) then
				curr += WALL_LEFT
			elseif self:wall(pos + mapWidth - 1) then
				if self:wall(pos - mapWidth - 1) then
					curr += WALL_LEFT_BOTH
				else
					curr += WALL_LEFT_BELOW
				end
			elseif self:wall(pos - mapWidth - 1) then
				curr += WALL_LEFT_ABOVE
			end

			--right
			if self:wall(pos + 1) then
				curr += WALL_RIGHT
			elseif self:wall(pos + mapWidth + 1) then
				if self:wall(pos - mapWidth + 1) then
					curr += WALL_RIGHT_BOTH
				else
					curr += WALL_RIGHT_BELOW
				end
			elseif self:wall(pos - mapWidth + 1) then
				curr += WALL_RIGHT_ABOVE
			end
		end
	else
		curr = EMPTY
	end
	return curr
end

-- private boolean wall(int cell)
function WallOcclusionTilemap:wall(cell: number): boolean
	return J.DungeonTileSheet.wallStitcheable(self._map[cell])
end

-- private boolean door(int cell)
function WallOcclusionTilemap:door(cell: number): boolean
	return J.DungeonTileSheet.doorTile(self._map[cell])
end

return WallOcclusionTilemap
