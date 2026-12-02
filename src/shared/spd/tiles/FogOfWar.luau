-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/FogOfWar.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Colours are Java's ARGB ints held unsigned (0xFF000000 rather than Java's
-- negative int); they are only compared for equality and turned into the pixmap's RGBA as Java
-- turns them. The texture is the pixmap the presenter uploads again when it changes (docs/DECISIONS
-- A3); its LINEAR filter is what blurs the 2 px per tile fog over the map. The overloads
-- updateFog(), updateFog(Rect) and updateFog(cell, radius) are one method told apart by the
-- arguments, and the varargs getCellFog(int...) is one function: a single cell is the one-cell
-- method. Fields keep the original's names; Visual's `width`/`height` are `_width`/`_height`.
-- Checked against the compiled original by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Image = J.Image
local FogOfWar = Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.FogOfWar", Image)

local bor, lshift, rshift = bit32.bor, bit32.lshift, bit32.rshift

--first index is visibility type, second is brightness level
-- stylua: ignore
FogOfWar.FOG_COLORS = J.JArray.of(
	J.JArray.of(
		--visible
		0x00000000, --default and reduced brightness
		0x00000000, --+1  brightness
		0x00000000 --+2  brightness
	),
	J.JArray.of(
		--visited
		0x99000000,
		0x77000000,
		0x55000000
	),
	J.JArray.of(
		--mapped
		0x99193366,
		0x77193366,
		0x55193366
	),
	J.JArray.of(
		--invisible
		0xFF000000,
		0xFF000000,
		0xFF000000
	)
)

local VISIBLE = 0x00000000
local INVISIBLE = 0xFF000000

--these two can be adjusted by brightness level
FogOfWar.VISITED = 0x99000000
FogOfWar.MAPPED = 0x99193366

--should be divisible by 2
local PIX_PER_TILE = 2

--[[
TODO currently the center of each fox pixel is aligned with the inside of a cell
might be possible to create a better fog effect by aligning them with edges of a cell,
similar to the existing fog effect in vanilla (although probably with more precision)
the advantage here is that it may be possible to totally eliminate the tile blocking map
]]

-- new FogOfWar(int mapWidth, int mapHeight)
function FogOfWar:init(mapWidth: number, mapHeight: number)
	Image.init(self)

	self.mapWidth = mapWidth
	self.mapHeight = mapHeight
	self.mapLength = mapHeight * mapWidth

	self.pWidth = mapWidth * PIX_PER_TILE
	self.pHeight = mapHeight * PIX_PER_TILE

	self.width2 = 1
	while self.width2 < self.pWidth do
		self.width2 = lshift(self.width2, 1)
	end

	self.height2 = 1
	while self.height2 < self.pHeight do
		self.height2 = lshift(self.height2, 1)
	end

	-- float size = DungeonTilemap.SIZE / PIX_PER_TILE: an int division, 8
	local size = J.DungeonTilemap.SIZE // PIX_PER_TILE
	self._width = self.width2 * size
	self._height = self.height2 * size

	local key = "FogOfWar" .. self.width2 .. "x" .. self.height2
	self:texture(J.TextureCache.create(key, self.width2, self.height2))

	--sets contents to all black
	self._texture._bitmap:setColor(0x000000FF)
	self._texture._bitmap:fill()

	self._texture:bind()

	self.scale:set(size, size)

	self.toUpdate = Class.make(J.ArrayList)
	self.toUpdate:add(Class.make(J.Rect, 0, 0, mapWidth, mapHeight))
	self.updating = nil

	self.visible_ = nil
	self.visited = nil
	self.mapped = nil
end

-- updateFog(), updateFog(Rect update) and updateFog(int cell, int radius)
function FogOfWar:updateFog(a: any?, radius: number?)
	local Rect = J.Rect
	local toUpdate = self.toUpdate
	if a == nil then
		toUpdate:clear()
		toUpdate:add(Class.make(Rect, 0, 0, self.mapWidth, self.mapHeight))
		return
	end

	if radius ~= nil then
		local cell, mapWidth = a, self.mapWidth
		-- cell is a level cell, so not negative
		local update = Class.make(
			Rect,
			(cell % mapWidth) - radius,
			(cell // mapWidth) - radius,
			(cell % mapWidth) - radius + 1 + 2 * radius,
			(cell // mapWidth) - radius + 1 + 2 * radius
		)
		update.left = math.max(0, update.left)
		update.top = math.max(0, update.top)
		update.right = math.min(mapWidth, update.right)
		update.bottom = math.min(self.mapHeight, update.bottom)
		if update:isEmpty() then
			return
		end
		self:updateFog(update)
		return
	end

	local update = a
	-- toUpdate.toArray(new Rect[0]): a copy, as the loop changes the list
	local rects = {}
	for _, r in toUpdate do
		table.insert(rects, r)
	end
	for _, r in rects do
		if not r:intersect(update):isEmpty() then
			toUpdate:remove(r)
			toUpdate:add(r:union(update))
			return
		end
	end
	toUpdate:add(update)
end

function FogOfWar:updateFogArea(x: number, y: number, w: number, h: number)
	self:updateFog(Class.make(J.Rect, x, y, x + w, y + h))
end

-- private synchronized void moveToUpdating()
function FogOfWar:moveToUpdating()
	self.updating = self.toUpdate
	self.toUpdate = Class.make(J.ArrayList)
end

-- private void updateTexture(boolean[] visible, boolean[] visited, boolean[] mapped). The field
-- `visible` would hide Gizmo's `visible` flag, so it is `visible_`.
function FogOfWar:updateTexture(visible: any, visited: any, mapped: any)
	self.visible_ = visible
	self.visited = visited
	self.mapped = mapped

	self:moveToUpdating()

	local brightness = J.SPDSettings.brightness()
	if brightness <= 0 then
		FogOfWar.VISITED = 0x99000000
		FogOfWar.MAPPED = 0x99193366
	elseif brightness >= 1 then
		--fog of war is lightening if brightness is increased, to improve visibility
		FogOfWar.VISITED = 0x77000000
		FogOfWar.MAPPED = 0x77193388
	end

	local mapWidth, mapHeight, mapLength = self.mapWidth, self.mapHeight, self.mapLength

	local fullUpdate = false
	if self.updating:size() == 1 then
		local update = self.updating:get(0)
		if update:height() == mapHeight and update:width() == mapWidth then
			fullUpdate = true
		end
	end

	local fog = self._texture._bitmap
	fog:setBlending(false) -- Pixmap.Blending.None

	local level = J.Dungeon.level
	local length = level:length()
	local discoverable = level.discoverable

	local cell

	for _, update in self.updating do
		for i = update.top, update.bottom - 1 do
			cell = mapWidth * i + update.left
			for j = update.left, update.right - 1 do
				if cell >= length then
					continue --do nothing
				end

				if not discoverable[cell] or (not visible[cell] and not visited[cell] and not mapped[cell]) then
					--we skip filling cells here if it isn't a full update
					-- because they must already be dark
					if fullUpdate then
						self:fillCell(fog, j, i, INVISIBLE)
					end
					cell += 1
					continue
				end

				--wall tiles
				if self:wall(cell) then
					--always dark if nothing is beneath them
					if cell + mapWidth >= mapLength then
						self:fillCell(fog, j, i, INVISIBLE)

					--internal wall tiles, need to check both the left and right side,
					-- to account for only one half of them being seen
					elseif self:wall(cell + mapWidth) then
						--left side
						if cell % mapWidth ~= 0 then
							--picks the darkest fog between current tile, left, and below-left(if left is a wall).
							if self:wall(cell - 1) then
								--if below-left is also a wall, then we should be dark no matter what.
								if self:wall(cell + mapWidth - 1) then
									self:fillLeft(fog, j, i, INVISIBLE)
								else
									self:fillLeft(fog, j, i, self:getCellFog(cell, cell + mapWidth - 1, cell - 1))
								end
							else
								self:fillLeft(fog, j, i, self:getCellFog(cell, cell - 1))
							end
						else
							self:fillLeft(fog, j, i, INVISIBLE)
						end

						--right side
						if (cell + 1) % mapWidth ~= 0 then
							--picks the darkest fog between current tile, right, and below-right(if right is a wall).
							if self:wall(cell + 1) then
								--if below-right is also a wall, then we should be dark no matter what.
								if self:wall(cell + mapWidth + 1) then
									self:fillRight(fog, j, i, INVISIBLE)
								else
									self:fillRight(fog, j, i, self:getCellFog(cell, cell + mapWidth + 1, cell + 1))
								end
							else
								self:fillRight(fog, j, i, self:getCellFog(cell, cell + 1))
							end
						else
							self:fillRight(fog, j, i, INVISIBLE)
						end

					--camera-facing wall tiles
					--darkest between themselves and the tile below them
					else
						self:fillCell(fog, j, i, self:getCellFog(cell, cell + mapWidth))
					end

				--other tiles, just their direct value
				else
					self:fillCell(fog, j, i, self:getCellFog(cell))
				end

				cell += 1
			end
		end
	end

	self._texture:bitmap(fog)
end

-- private boolean wall(int cell)
function FogOfWar:wall(cell: number): boolean
	return J.DungeonTileSheet.wallStitcheable(J.Dungeon.level.map[cell])
end

-- getCellFog(int... cells): if multiple cells are referenced, we pick the darkest value between
-- them; getCellFog(int cell): one cell's own value
function FogOfWar:getCellFog(...: number): number
	if select("#", ...) == 1 then
		local cell = ...
		if self.visible_[cell] then
			return VISIBLE
		elseif self.visited[cell] then
			return FogOfWar.VISITED
		elseif self.mapped[cell] then
			return FogOfWar.MAPPED
		else
			return INVISIBLE
		end
	end

	local result = VISIBLE
	for i = 1, select("#", ...) do
		local cell = select(i, ...)
		local value = self:getCellFog(cell)
		if value == INVISIBLE then
			return INVISIBLE --just return it right away
		end
		if value == FogOfWar.MAPPED then
			result = FogOfWar.MAPPED
		elseif value == FogOfWar.VISITED and result == VISIBLE then
			result = FogOfWar.VISITED
		end
	end
	return result
end

-- (color << 8) | (color >>> 24): Java's ARGB to the pixmap's RGBA
local function rgba(color: number): number
	return bor(lshift(color, 8), rshift(color, 24))
end

function FogOfWar:fillLeft(fog: any, x: number, y: number, color: number)
	fog:setColor(rgba(color))
	fog:fillRectangle(x * PIX_PER_TILE, y * PIX_PER_TILE, PIX_PER_TILE // 2, PIX_PER_TILE)
end

function FogOfWar:fillRight(fog: any, x: number, y: number, color: number)
	fog:setColor(rgba(color))
	fog:fillRectangle(x * PIX_PER_TILE + PIX_PER_TILE // 2, y * PIX_PER_TILE, PIX_PER_TILE // 2, PIX_PER_TILE)
end

function FogOfWar:fillCell(fog: any, x: number, y: number, color: number)
	fog:setColor(rgba(color))
	fog:fillRectangle(x * PIX_PER_TILE, y * PIX_PER_TILE, PIX_PER_TILE, PIX_PER_TILE)
end

function FogOfWar:draw()
	if not self.toUpdate:isEmpty() then
		local level = J.Dungeon.level
		self:updateTexture(level.heroFOV, level.visited, level.mapped)
	end

	Image.draw(self)
end

function FogOfWar:destroy()
	Image.destroy(self)
	if self._texture ~= nil then
		J.TextureCache.remove(FogOfWar)
	end
end

return FogOfWar
