-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/WallBlockingTilemap.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. updateArea(cell, radius) and updateArea(x, y, w, h) are one function told apart
-- by the number of arguments. Checked against the compiled original by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Tilemap = J.Tilemap
local WallBlockingTilemap = Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.WallBlockingTilemap", Tilemap)

WallBlockingTilemap.SIZE = 16

local CLEARED = -2
local BLOCK_NONE = -1
local _BLOCK_RIGHT = 0
local _BLOCK_LEFT = 1
local BLOCK_ALL = 2
local BLOCK_BELOW = 3

function WallBlockingTilemap:init()
	local WALL_BLOCKING = J.Assets.Environment.WALL_BLOCKING
	Tilemap.init(
		self,
		WALL_BLOCKING,
		Class.make(J.TextureFilm, WALL_BLOCKING, WallBlockingTilemap.SIZE, WallBlockingTilemap.SIZE)
	)
	self.curr = 0
	local level = J.Dungeon.level
	self:map(J.JArray.new(level:length(), 0), level:width())
end

function WallBlockingTilemap:updateMap()
	local level = J.Dungeon.level
	local data, mapWidth = self.data, self.mapWidth
	for cell = 0, data.length - 1 do
		--force all top/bottom row, and none-discoverable cells to cleared
		if not level.discoverable[cell] or (cell - mapWidth) <= 0 or (cell + mapWidth) >= self.size then
			data[cell] = CLEARED
		else
			self:updateMapCell(cell)
		end
	end

	Tilemap.updateMap(self)
end

function WallBlockingTilemap:updateMapCell(cell: number)
	local mapWidth = self.mapWidth

	--FIXME this is to address the wall blocking looking odd on the new yog floor.
	-- The true solution is to improve the fog of war so the blockers aren't necessary.
	if Class.isA(J.Dungeon.level, J.HallsBossLevel) then
		self.data[cell] = CLEARED
		Tilemap.updateMapCell(self, cell)
		return
	end

	local function wall(c: number): boolean
		return self:wall(c)
	end
	local function fogHidden(c: number): boolean
		return self:fogHidden(c)
	end
	local function shelf(c: number): boolean
		return self:shelf(c)
	end

	--non-wall tiles
	if not wall(cell) then
		--clear empty floor tiles and cells which are visible
		if not fogHidden(cell) or not wall(cell + mapWidth) then
			self.curr = CLEARED

		--block wall overhang if:
		--- There are cells 2x below
		--- The cell below is a wall and visible
		--- All of left, below-left, right, below-right is either a wall or hidden
		elseif
			not fogHidden(cell + mapWidth)
			and (fogHidden(cell - 1) or wall(cell - 1))
			and (fogHidden(cell + 1) or wall(cell + 1))
			and (fogHidden(cell - 1 + mapWidth) or wall(cell - 1 + mapWidth))
			and (fogHidden(cell + 1 + mapWidth) or wall(cell + 1 + mapWidth))
		then
			self.curr = BLOCK_BELOW
		else
			self.curr = BLOCK_NONE
		end

	--wall tiles
	else
		--camera-facing wall tiles
		if not wall(cell + mapWidth) then
			--Block a camera-facing wall if:
			--- the cell above, above-left, or above-right is not a wall, visible, and has a wall below
			--- none of the remaining 5 neighbour cells are both not a wall and visible

			--if all 3 above are wall we can shortcut and just clear the cell
			--unless one or more is a shelf, or we can mine, then we have to just block none
			if wall(cell - 1 - mapWidth) and wall(cell - mapWidth) and wall(cell + 1 - mapWidth) then
				if
					shelf(cell - 1 - mapWidth)
					or shelf(cell - mapWidth)
					or shelf(cell + 1 - mapWidth)
					or Class.isA(J.Dungeon.level, J.MiningLevel)
				then
					self.curr = BLOCK_NONE
				else
					self.curr = CLEARED
				end
			elseif
				(not wall(cell - 1 - mapWidth) and not fogHidden(cell - 1 - mapWidth) and wall(cell - 1))
				or (not wall(cell - mapWidth) and not fogHidden(cell - mapWidth))
				or (not wall(cell + 1 - mapWidth) and not fogHidden(cell + 1 - mapWidth) and wall(cell + 1))
			then
				if
					not fogHidden(cell + mapWidth)
					or (not wall(cell - 1) and not fogHidden(cell - 1))
					or (not wall(cell - 1 + mapWidth) and not fogHidden(cell - 1 + mapWidth))
					or (not wall(cell + 1) and not fogHidden(cell + 1))
					or (not wall(cell + 1 + mapWidth) and not fogHidden(cell + 1 + mapWidth))
				then
					self.curr = CLEARED
				else
					self.curr = BLOCK_ALL
				end
			else
				self.curr = BLOCK_NONE
			end

		--internal wall tiles
		else
			--Block the side of an internal wall if:
			--- any cells above, the one directly below, or the cell itself is visible
			--and all of the following are NOT true:
			--- the cell has no neighbours on that side
			--- the top-side neighbour is visible and the side neighbour isn't a wall.
			--- the side neighbour is both not a wall and visible
			--- the bottom-side neighbour is both not a wall and visible

			self.curr = BLOCK_NONE

			if
				not fogHidden(cell - mapWidth)
				or not fogHidden(cell - mapWidth - 1)
				or not fogHidden(cell - mapWidth + 1)
				or not fogHidden(cell)
				or not fogHidden(cell + mapWidth)
			then
				--right side
				-- selene: allow(empty_if)
				if
					((cell + 1) % mapWidth == 0)
					or (not wall(cell + 1) and not fogHidden(cell + 1 - mapWidth))
					or (not wall(cell + 1) and not fogHidden(cell + 1))
					or (not wall(cell + 1 + mapWidth) and not fogHidden(cell + 1 + mapWidth))
				then
					--do nothing
				else
					self.curr += 1
				end

				--left side
				-- selene: allow(empty_if)
				if
					(cell % mapWidth == 0)
					or (not wall(cell - 1) and not fogHidden(cell - 1 - mapWidth))
					or (not wall(cell - 1) and not fogHidden(cell - 1))
					or (not wall(cell - 1 + mapWidth) and not fogHidden(cell - 1 + mapWidth))
				then
					--do nothing
				else
					self.curr += 2
				end

				if self.curr == BLOCK_NONE then
					self.curr = CLEARED
				end
			end
		end
	end

	if self.data[cell] ~= self.curr then
		self.data[cell] = self.curr
		Tilemap.updateMapCell(self, cell)
	end
end

-- private boolean fogHidden(int cell)
function WallBlockingTilemap:fogHidden(cell: number): boolean
	local level = J.Dungeon.level
	local mapWidth = self.mapWidth
	if not level.visited[cell] and not level.mapped[cell] then
		return true
	elseif
		self:wall(cell)
		and cell + mapWidth < self.size
		and not self:wall(cell + mapWidth)
		and not level.visited[cell + mapWidth]
		and not level.mapped[cell + mapWidth]
	then
		return true
	end
	return false
end

-- private boolean wall(int cell)
function WallBlockingTilemap:wall(cell: number): boolean
	return J.DungeonTileSheet.wallStitcheable(J.Dungeon.level.map[cell])
end

-- private boolean shelf(int cell)
function WallBlockingTilemap:shelf(cell: number): boolean
	return J.Dungeon.level.map[cell] == J.Terrain.BOOKSHELF
end

-- private boolean door(int cell)
function WallBlockingTilemap:door(cell: number): boolean
	return J.DungeonTileSheet.doorTile(J.Dungeon.level.map[cell])
end

-- updateArea(int cell, int radius) and updateArea(int x, int y, int w, int h)
function WallBlockingTilemap:updateArea(a: number, b: number, w: number?, h: number?)
	local mapWidth = self.mapWidth
	if w == nil then
		local cell, radius = a, b
		local l = cell % mapWidth - radius
		local t = cell // mapWidth - radius
		local r = cell % mapWidth - radius + 1 + 2 * radius
		local bottom = cell // mapWidth - radius + 1 + 2 * radius
		self:updateArea(
			math.max(0, l),
			math.max(0, t),
			math.min(mapWidth - 1, r - l),
			math.min(self.mapHeight - 1, bottom - t)
		)
		return
	end

	local x, y = a, b
	local cell
	for i = x, x + (w :: number) do
		for j = y, y + (h :: number) do
			cell = i + j * mapWidth
			if cell < self.data.length and self.data[cell] ~= CLEARED then
				self:updateMapCell(cell)
			end
		end
	end
end

return WallBlockingTilemap
