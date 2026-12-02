-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/DungeonTilemap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its field `map` (the level's terrain) shares its name with the method map(), so
-- the field is `_map` (docs/PORTING.md section 9); `data` is the tile visuals, as in Tilemap.
-- discover()'s anonymous AlphaTweener is an AlphaTweener whose onComplete is set on the instance.
-- Checked against the compiled original by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Tilemap = J.Tilemap
local DungeonTilemap = Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonTilemap", Tilemap)

DungeonTilemap.SIZE = 16

-- new DungeonTilemap(String tex)
function DungeonTilemap:init(tex: any)
	Tilemap.init(self, tex, Class.make(J.TextureFilm, tex, DungeonTilemap.SIZE, DungeonTilemap.SIZE))
	self._map = nil
end

--we need to retain two arrays, map is the dungeon tilemap which we can reference.
-- Data is our own internal image representation of the tiles, which may differ.
function DungeonTilemap:map(data: any, cols: number)
	self._map = data
	Tilemap.map(self, J.JArray.new(data.length, 0), cols)
end

function DungeonTilemap:updateMap()
	local data, map = self.data, self._map
	for i = 0, data.length - 1 do
		data[i] = self:getTileVisual(i, map[i], false)
	end
	Tilemap.updateMap(self)
end

function DungeonTilemap:updateMapCell(cell: number)
	local data, map = self.data, self._map
	--update in a 3x3 grid to account for neighbours which might also be affected
	if J.Dungeon.level:insideMap(cell) then
		for _, i in J.PathFinder.NEIGHBOURS9 do
			data[cell + i] = self:getTileVisual(cell + i, map[cell + i], false)
		end
		Tilemap.updateMapCell(self, cell - self.mapWidth - 1)
		Tilemap.updateMapCell(self, cell + self.mapWidth + 1)

	--unless we're at the level's edge, then just do the one tile.
	else
		data[cell] = self:getTileVisual(cell, map[cell], false)
		Tilemap.updateMapCell(self, cell)
	end
end

-- protected abstract int getTileVisual(int pos, int tile, boolean flat)
function DungeonTilemap:getTileVisual(_pos: number, _tile: number, _flat: boolean): number
	error("DungeonTilemap.getTileVisual is abstract", 2)
end

-- screenToTile(x, y) and screenToTile(x, y, wallAssist)
function DungeonTilemap:screenToTile(x: number, y: number, wallAssist: boolean?): number
	local SIZE = DungeonTilemap.SIZE
	local level = J.Dungeon.level
	local p = self:camera():screenToCamera(x, y):offset(self:point():negate()):invScale(SIZE)

	--snap to the edges of the tilemap
	p.x = J.GameMath.gate(0, p.x, f32(level:width() - f32(0.001)))
	p.y = J.GameMath.gate(0, p.y, f32(level:height() - f32(0.001)))

	local cell = Jm.toInt(p.x) + Jm.toInt(p.y) * level:width()

	--wall assist is used to make raised perspective tapping a bit easier.
	-- If the pressed tile is a wall tile, the tap can be 'bumped' down into a none-wall tile.
	-- currently this happens if the bottom 1/4 of the wall tile is pressed.
	if wallAssist and self._map ~= nil and self:isWallAssistable(cell) then
		if
			cell + self.mapWidth < self.size
			and math.fmod(p.y, 1) >= 0.75
			and not self:isWallAssistable(cell + self.mapWidth)
		then
			cell += self.mapWidth
		end
	end

	return cell
end

-- private boolean isWallAssistable(int cell)
function DungeonTilemap:isWallAssistable(cell: number): boolean
	local map = self._map
	if map == nil or cell >= self.size then
		return false
	end

	if J.DungeonTileSheet.wallStitcheable(map[cell]) then
		return true
	end

	--caves region deco is very wall-like, so it counts
	local depth = J.Dungeon.depth
	local Terrain = J.Terrain
	if depth >= 10 and depth <= 15 and (map[cell] == Terrain.REGION_DECO or map[cell] == Terrain.REGION_DECO_ALT) then
		return true
	end

	return false
end

function DungeonTilemap:overlapsPoint(_x: number, _y: number): boolean
	return true
end

function DungeonTilemap:discover(pos: number, oldValue: number)
	local visual = self:getTileVisual(pos, oldValue, false)
	if visual < 0 then
		return
	end

	local tile = Class.make(J.Image, self.texture)
	tile:frame(self.tileset:get(self:getTileVisual(pos, oldValue, false)))
	tile:point(DungeonTilemap.tileToWorld(pos))

	self.parent:add(tile)

	local tweener = Class.make(J.AlphaTweener, tile, 0, 0.6)
	tweener.onComplete = function(t: any)
		tile:killAndErase()
		t:killAndErase()
	end
	self.parent:add(tweener)
end

function DungeonTilemap.tileToWorld(pos: number): any
	local width = J.Dungeon.level:width()
	return Class.make(J.PointF, pos % width, pos // width):scale(DungeonTilemap.SIZE)
end

function DungeonTilemap.tileCenterToWorld(pos: number): any
	local width = J.Dungeon.level:width()
	local SIZE = DungeonTilemap.SIZE
	return Class.make(J.PointF, f32((pos % width + 0.5) * SIZE), f32((pos // width + 0.5) * SIZE))
end

function DungeonTilemap.raisedTileCenterToWorld(pos: number): any
	local width = J.Dungeon.level:width()
	local SIZE = DungeonTilemap.SIZE
	return Class.make(J.PointF, f32((pos % width + 0.5) * SIZE), f32(f32(pos // width + f32(0.1)) * SIZE))
end

function DungeonTilemap.worldToTile(x: number, y: number, width: number): number
	local SIZE = DungeonTilemap.SIZE
	return Jm.toInt(f32(x / SIZE)) + (Jm.toInt(f32(y / SIZE)) * width)
end

function DungeonTilemap:overlapsScreenPoint(_x: number, _y: number): boolean
	return true
end

return DungeonTilemap
