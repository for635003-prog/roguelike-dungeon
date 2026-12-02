-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/Tilemap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- How it is shown: the original keeps one quad per cell in a vertex buffer and draws them all every
-- frame. Here `quads` is built exactly as Java builds it (a 0-based array of size * 16 floats, a
-- zero quad for a cell that is not drawn), and where Java uploads the rebuilt cells to its vertex
-- buffer, draw() paints just those cells into the tilemap's own texture (QuadTexture: a pixmap per
-- tile of at most TILE x TILE texels, one texel per model unit, cells cleared and copied from the
-- tileset). The map is then drawn as one quad per tile, with the tilemap's matrix, colour and
-- camera field (nil is Camera.main, as Java's `script.camera(camera)`). A 32 x 32 sewer floor of
-- 16 px cells is 2 x 2 tiles where Java draws 1024 quads; changing a cell uploads one 256 x 256 tile
-- (256 KB) instead of the whole map. Fields keep the original's names; `width`/`height` are
-- Visual's `_width`/`_height`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Visual = J.Visual
local Tilemap = Class.new("com.watabou.noosa.Tilemap", Visual)

-- the side of the texture tiles, in texels
Tilemap.TILE = 256

-- new Tilemap(Object tx, TextureFilm tileset)
function Tilemap:init(tx: any, tileset: any)
	Visual.init(self, 0, 0, 0, 0)

	self.texture = J.TextureCache.get(tx)
	self.tileset = tileset

	self.data = nil
	self.mapWidth = 0
	self.mapHeight = 0
	self.size = 0

	local r = tileset:get(0)
	self.cellW = tileset:width(r)
	self.cellH = tileset:height(r)

	self.vertices = J.JArray.new(16, 0)
	self.quads = nil

	self.updated = Class.make(J.Rect)
	self.fullUpdate = false
	self.updating = nil
	self.topLeftUpdating = 0
	self.bottomRightUpdating = 0

	-- the texture the cells are painted into, and whether it was made (the original's vertex buffer)
	self._canvas = J.QuadTexture.new(Tilemap.TILE)
	self._buffer = false
end

function Tilemap:map(data: any, cols: number)
	self.data = data

	self.mapWidth = cols
	self.mapHeight = data.length // cols
	self.size = self.mapWidth * self.mapHeight

	self._width = f32(self.cellW * self.mapWidth)
	self._height = f32(self.cellH * self.mapHeight)

	self.quads = J.JArray.new(self.size * 16, 0)

	self:updateMap()
end

function Tilemap:image(x: number, y: number): any
	if not self:needsRender(x + self.mapWidth * y) then
		return nil
	else
		local img = Class.make(J.Image, self.texture)
		local frame = self.tileset:get(self.data[x + self.mapWidth * y])
		if frame == nil then
			-- Image.frame(null) throws in Java; frame() with nothing is Image's getter here
			J.Jm.throw("NullPointerException", "no frame for tile " .. tostring(self.data[x + self.mapWidth * y]))
		end
		img:frame(frame)
		return img
	end
end

-- forces a full update, including new buffer
function Tilemap:updateMap()
	self.updated:set(0, 0, self.mapWidth, self.mapHeight)
	self.fullUpdate = true
end

function Tilemap:updateMapCell(cell: number)
	-- Java's int % and / (a subclass can pass a cell left of or above the map)
	self.updated:union(math.fmod(cell, self.mapWidth), J.Jm.idiv(cell, self.mapWidth))
end

function Tilemap:moveToUpdating()
	self.updating = Class.make(J.Rect, self.updated)
	self.updated:setEmpty()
end

function Tilemap:updateVertices()
	self:moveToUpdating()

	local updating = self.updating
	local cellW, cellH = self.cellW, self.cellH
	local vertices, quads, data, tileset = self.vertices, self.quads, self.data, self.tileset

	local y1 = f32(cellH * updating.top)
	local y2 = f32(y1 + cellH)

	for i = updating.top, updating.bottom - 1 do
		local x1 = f32(cellW * updating.left)
		local x2 = f32(x1 + cellW)

		local pos = i * self.mapWidth + updating.left

		for _ = updating.left, updating.right - 1 do
			if self.topLeftUpdating == -1 then
				self.topLeftUpdating = pos
			end

			self.bottomRightUpdating = pos + 1

			local uv = tileset:get(data[pos])

			if self:needsRender(pos) and uv ~= nil then
				vertices[0] = x1
				vertices[1] = y1

				vertices[2] = uv.left
				vertices[3] = uv.top

				vertices[4] = x2
				vertices[5] = y1

				vertices[6] = uv.right
				vertices[7] = uv.top

				vertices[8] = x2
				vertices[9] = y2

				vertices[10] = uv.right
				vertices[11] = uv.bottom

				vertices[12] = x1
				vertices[13] = y2

				vertices[14] = uv.left
				vertices[15] = uv.bottom
			else
				-- If we don't need to draw this tile simply set the quad to size 0 at 0, 0.
				-- This does result in the quad being drawn, but we are skipping all
				-- pixel-filling. This is better than fully skipping rendering as we
				-- don't need to manage a buffer of drawable tiles with insertions/deletions.
				J.JArray.fill(vertices, 0)
			end

			local o = pos * 16
			for k = 0, 15 do
				quads[o + k] = vertices[k]
			end

			pos += 1
			x1 = x2
			x2 = f32(x2 + cellW)
		end

		y1 = y2
		y2 = f32(y2 + cellH)
	end
end

-- Where the original uploads the rebuilt quads to its vertex buffer: paints the cells of
-- `updating` into the canvas, each cleared and then copied from its quad.
function Tilemap:_paint()
	local canvas = self._canvas
	local w, h = self._width, self._height
	if canvas.w ~= w or canvas.h ~= h or canvas.x0 ~= 0 or canvas.y0 ~= 0 then
		J.QuadTexture.start(canvas, 0, 0, w, h, self.texture.fModeMax == J.SmartTexture.LINEAR)
	end
	local QuadTexture = J.QuadTexture
	local src = QuadTexture.ofTexture(self.texture)
	local quads, updating = self.quads, self.updating
	local cellW, cellH = self.cellW, self.cellH
	for i = updating.top, updating.bottom - 1 do
		for j = updating.left, updating.right - 1 do
			local o = (i * self.mapWidth + j) * 16
			QuadTexture.clear(canvas, f32(cellW * j), f32(cellH * i), f32(cellW * (j + 1)), f32(cellH * (i + 1)))
			QuadTexture.quad(
				canvas,
				src,
				quads[o],
				quads[o + 1],
				quads[o + 8],
				quads[o + 9],
				quads[o + 2],
				quads[o + 3],
				quads[o + 10],
				quads[o + 11],
				true
			)
		end
	end
	QuadTexture.finish(canvas)
end

function Tilemap:draw()
	Visual.draw(self)

	if not self.updated:isEmpty() then
		self:updateVertices()
		self:_paint()
		if not self._buffer then
			self._buffer = true
		elseif self.fullUpdate then
			self.fullUpdate = false
		end
		self.topLeftUpdating = -1
		self.updating:setEmpty()
	end

	local script = J.NoosaScript.get()

	self.texture:bind()

	script:model(self.matrix)
	script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)

	script:camera(self._camera)

	J.QuadTexture.draw(self._canvas, script)
end

function Tilemap:destroy()
	Visual.destroy(self)
	J.QuadTexture.release(self._canvas)
end

function Tilemap:needsRender(pos: number): boolean
	return self.data[pos] >= 0
end

return Tilemap
