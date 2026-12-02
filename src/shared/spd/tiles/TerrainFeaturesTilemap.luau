-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/TerrainFeaturesTilemap.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The private static `instance` is a field of the class. growPlant()'s anonymous
-- ScaleTweener is a ScaleTweener whose onComplete is set on the instance; it updates the outer
-- tilemap's cell, as Java's `updateMapCell(pos)` there does. Checked against the compiled original
-- by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local DungeonTilemap = J.DungeonTilemap
local TerrainFeaturesTilemap =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.TerrainFeaturesTilemap", DungeonTilemap)

-- private static TerrainFeaturesTilemap instance
TerrainFeaturesTilemap.instance = nil :: any

-- new TerrainFeaturesTilemap(SparseArray<Plant> plants, SparseArray<Trap> traps)
function TerrainFeaturesTilemap:init(plants: any, traps: any)
	DungeonTilemap.init(self, J.Assets.Environment.TERRAIN_FEATURES)

	self.plants = plants
	self.traps = traps

	local level = J.Dungeon.level
	if level ~= nil then
		self:map(level.map, level:width())
	end

	TerrainFeaturesTilemap.instance = self
end

function TerrainFeaturesTilemap:getTileVisual(pos: number, tile: number, _flat: boolean): number
	local traps, plants = self.traps, self.plants
	if traps:get(pos) ~= nil then
		local trap = traps:get(pos)
		if not trap.visible then
			return -1
		else
			return (if trap.active then trap.color else J.Trap.BLACK) + (trap.shape * 16)
		end
	end

	if plants:get(pos) ~= nil then
		return plants:get(pos).image + 7 * 16
	end

	local DungeonTileSheet, Terrain = J.DungeonTileSheet, J.Terrain
	local Dungeon = J.Dungeon

	-- Dungeon.depth is at least 1
	local stage = (Dungeon.depth - 1) // 5
	if Dungeon.depth == 21 and Class.isA(Dungeon.level, J.LastShopLevel) then
		stage -= 1
	end
	stage = math.min(stage, 4)
	if tile == Terrain.HIGH_GRASS then
		if
			DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.RAISED_HIGH_GRASS, pos)
			== DungeonTileSheet.RAISED_HIGH_GRASS_ALT
		then
			return 128 + 16 * stage + 1
		else
			return 128 + 16 * stage
		end
	elseif tile == Terrain.FURROWED_GRASS then
		if
			DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.RAISED_FURROWED_GRASS, pos)
			== DungeonTileSheet.RAISED_FURROWED_ALT
		then
			return 130 + 16 * stage + 1
		else
			return 130 + 16 * stage
		end
	elseif tile == Terrain.GRASS then
		if DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.GRASS, pos) == DungeonTileSheet.GRASS_ALT then
			return 132 + 16 * stage + 1
		else
			return 132 + 16 * stage
		end
	elseif tile == Terrain.BARRICADE then
		return 134 + 16 * stage
	elseif tile == Terrain.ALCHEMY then
		return 135 + 16 * stage
	elseif tile == Terrain.STATUE or tile == Terrain.STATUE_SP then
		return 136 + 16 * stage
	elseif tile == Terrain.REGION_DECO then
		return 137 + 16 * stage
	elseif tile == Terrain.REGION_DECO_ALT then
		return 138 + 16 * stage
	elseif DungeonTileSheet.doorTile(tile) and self:wall(pos - 1) and self:wall(pos + 1) then
		if tile == Terrain.DOOR then
			return 139 + 16 * stage
		elseif tile == Terrain.LOCKED_DOOR or tile == Terrain.HERO_LKD_DR then
			return 140 + 16 * stage
		elseif tile == Terrain.CRYSTAL_DOOR then
			return 141 + 16 * stage
		else
			return -1
		end
	elseif tile == Terrain.EMBERS then
		if DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.EMBERS, pos) == DungeonTileSheet.EMBERS_ALT then
			return 208 + 1
		else
			return 208
		end
	elseif tile == Terrain.MINE_CRYSTAL then
		local vis = DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.RAISED_MINE_CRYSTAL_BLUE_1, pos)
		if vis == DungeonTileSheet.RAISED_MINE_CRYSTAL_RED_2 then
			return 210 + 5
		elseif vis == DungeonTileSheet.RAISED_MINE_CRYSTAL_RED_1 then
			return 210 + 4
		elseif vis == DungeonTileSheet.RAISED_MINE_CRYSTAL_GREEN_2 then
			return 210 + 3
		elseif vis == DungeonTileSheet.RAISED_MINE_CRYSTAL_GREEN_1 then
			return 210 + 2
		elseif vis == DungeonTileSheet.RAISED_MINE_CRYSTAL_BLUE_2 then
			return 210 + 1
		else
			return 210 + 0
		end
	elseif tile == Terrain.MINE_BOULDER then
		local vis = DungeonTileSheet.getVisualWithAlts(DungeonTileSheet.RAISED_MINE_BOULDER, pos)
		if vis == DungeonTileSheet.RAISED_MINE_BOULDER_ALT_2 then
			return 216 + 2
		elseif vis == DungeonTileSheet.RAISED_MINE_BOULDER_ALT then
			return 216 + 1
		else
			return 216
		end
	end

	return -1
end

-- private boolean wall(int cell)
function TerrainFeaturesTilemap:wall(cell: number): boolean
	return J.DungeonTileSheet.wallStitcheable(self._map[cell])
end

function TerrainFeaturesTilemap.getTrapVisual(trap: any): any
	if TerrainFeaturesTilemap.instance == nil then
		TerrainFeaturesTilemap.instance = Class.make(TerrainFeaturesTilemap, nil, nil)
	end
	local instance = TerrainFeaturesTilemap.instance

	local uv = instance.tileset:get((if trap.active then trap.color else J.Trap.BLACK) + (trap.shape * 16))
	if uv == nil then
		return nil
	end

	local img = Class.make(J.Image, instance.texture)
	img:frame(uv)
	return img
end

function TerrainFeaturesTilemap.getPlantVisual(plant: any): any
	if TerrainFeaturesTilemap.instance == nil then
		TerrainFeaturesTilemap.instance = Class.make(TerrainFeaturesTilemap, nil, nil)
	end
	local instance = TerrainFeaturesTilemap.instance

	local uv = instance.tileset:get(plant.image + 7 * 16)
	if uv == nil then
		return nil
	end

	local img = Class.make(J.Image, instance.texture)
	img:frame(uv)
	return img
end

function TerrainFeaturesTilemap.tile(pos: number, tile: number): any
	local instance = TerrainFeaturesTilemap.instance
	local uv = instance.tileset:get(instance:getTileVisual(pos, tile, true))
	if uv == nil then
		return nil
	end

	local img = Class.make(J.Image, instance.texture)
	img:frame(uv)
	return img
end

function TerrainFeaturesTilemap:growPlant(pos: number)
	local plant = TerrainFeaturesTilemap.tile(pos, self._map[pos])
	if plant == nil then
		return
	end

	plant.origin:set(8, 12)
	plant.scale:set(0)
	plant:point(DungeonTilemap.tileToWorld(pos))

	self.parent:add(plant)

	local tweener = Class.make(J.ScaleTweener, plant, Class.make(J.PointF, 1, 1), 0.2)
	tweener.onComplete = function(t: any)
		plant:killAndErase()
		t:killAndErase()
		self:updateMapCell(pos)
	end
	self.parent:add(tweener)
end

return TerrainFeaturesTilemap
