-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/CustomTilemap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The overloads pos(int), pos(int, Level) and pos(int tileX, int tileY) are one
-- method told apart by the arguments (a level as the second argument is the second form), as are
-- setRect(topLeft, bottomRight) and setRect(tileX, tileY, tileW, tileH). create()'s anonymous
-- Tilemap is a Tilemap whose updateMap and updateMapCell are set on the instance; they call this
-- tile's updateAll and updateCell, as Java's inner class does. Checked against the compiled original
-- by tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local CustomTilemap = Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.CustomTilemap")
Class.implements(CustomTilemap, J.Bundlable)

-- protected static final int SIZE = DungeonTilemap.SIZE
CustomTilemap.SIZE = 16

function CustomTilemap:init()
	self.tileX, self.tileY = 0, 0 --x and y coords for texture within a level
	self.tileW, self.tileH = 1, 1 --width and height in tiles

	self.texture = nil
	self.vis = nil
end

-- pos(int pos), pos(int pos, Level level) and pos(int tileX, int tileY)
function CustomTilemap:pos(a: number, b: any?)
	if b == nil then
		self:pos(a, J.Dungeon.level)
	elseif type(b) == "table" then
		local level = b
		self:pos(a % level:width(), a // level:width())
	else
		self.tileX = a
		self.tileY = b
	end
end

-- setRect(int topLeft, int bottomRight) and setRect(int tileX, int tileY, int tileW, int tileH)
function CustomTilemap:setRect(a: number, b: number, tileW: number?, tileH: number?)
	if tileW == nil then
		local topLeft, bottomRight = a, b
		local width = J.Dungeon.level:width()
		self:setRect(
			topLeft % width,
			topLeft // width,
			bottomRight % width - topLeft % width,
			bottomRight // width - topLeft // width
		)
		return
	end
	self.tileX = a
	self.tileY = b
	self.tileW = tileW
	self.tileH = tileH :: number
end

--utility method for getting data for a simple image
--assumes tileW and tileH have already been set
function CustomTilemap:mapSimpleImage(txX: number, txY: number, texW: number): any
	local data = J.JArray.new(self.tileW * self.tileH, 0)
	local texTileWidth = texW // CustomTilemap.SIZE
	local x, y = txX, txY
	for i = 0, data.length - 1 do
		data[i] = x + (texTileWidth * y)

		x += 1
		if (x - txX) == self.tileW then
			x = txX
			y += 1
		end
	end
	return data
end

function CustomTilemap:create(): any
	local Tilemap = J.Tilemap
	local SIZE = CustomTilemap.SIZE
	if self.vis ~= nil and self.vis.alive then
		self.vis:killAndErase()
	end
	local vis = Class.make(Tilemap, self.texture, Class.make(J.TextureFilm, self.texture, SIZE, SIZE))

	vis.updateMap = function(v: any)
		self:updateAll(v.data)
		Tilemap.updateMap(v)
	end

	vis.updateMapCell = function(v: any, cell: number)
		local width = J.Dungeon.level:width()
		-- cell is a level cell, so not negative
		local custX = cell % width - self.tileX
		local custY = cell // width - self.tileY
		if custX >= 0 and custY >= 0 and custX < self.tileW and custY < self.tileH then
			if self:updateCell(cell, v.data) then
				Tilemap.updateMap(v) --for now we update the whole map if something was changed
			end
		end
	end

	self.vis = vis
	vis.x = self.tileX * SIZE
	vis.y = self.tileY * SIZE
	return vis
end

function CustomTilemap:updateCell(_cell: number, _data: any): boolean
	return false --do nothing by default, returns true if something was changed
end

function CustomTilemap:updateAll(_data: any)
	--do nothing by default
end

--TODO we need broader support for being able to alter terrain on custom tilemaps, this is a bit of a bandaid for DK fight changes atm.
function CustomTilemap:allowWater(tileX: number, tileY: number): boolean
	return self:image(tileX, tileY) == nil
end

--x and y here are the coordinates tapped within the tile visual
function CustomTilemap:image(tileX: number, tileY: number): any
	if self.vis == nil then
		return nil
	else
		return self.vis:image(tileX, tileY)
	end
end

function CustomTilemap:name(_tileX: number, _tileY: number): string?
	return nil
end

function CustomTilemap:desc(_tileX: number, _tileY: number): string?
	return nil
end

local TILE_X = "tileX"
local TILE_Y = "tileY"

local TILE_W = "tileW"
local TILE_H = "tileH"

function CustomTilemap:restoreFromBundle(bundle: any)
	self.tileX = bundle:getInt(TILE_X)
	self.tileY = bundle:getInt(TILE_Y)

	self.tileW = bundle:getInt(TILE_W)
	self.tileH = bundle:getInt(TILE_H)
end

function CustomTilemap:storeInBundle(bundle: any)
	bundle:put(TILE_X, self.tileX)
	bundle:put(TILE_Y, self.tileY)

	bundle:put(TILE_W, self.tileW)
	bundle:put(TILE_H, self.tileH)
end

return CustomTilemap
