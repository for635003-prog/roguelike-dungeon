--!native
-- The part of libGDX's Pixmap the original uses: an RGBA8888 image in memory. Colours are ints in
-- Pixmap's own RGBA order (0xRRGGBBAA); the pixel bytes are R, G, B, A, which is also the byte
-- order of EditableImage:WritePixelsBuffer, so a texture uploads its buffer as it is. Images of
-- the original's PNG files are decoded from the baked modules (src/shared/Assets).

local Png = require(script.Parent.Png)

local Pixmap = {}
Pixmap.__index = Pixmap

local band, rshift, lshift, bor = bit32.band, bit32.rshift, bit32.lshift, bit32.bor

-- new Pixmap(width, height): fully transparent
function Pixmap.new(width: number, height: number): any
	return setmetatable({
		width = width,
		height = height,
		pixels = buffer.create(width * height * 4),
		color = 0,
		blending = true, -- Pixmap.Blending.SourceOver
		version = 0, -- bumped on every change, so a texture knows when to upload again
	}, Pixmap)
end

-- A Pixmap of one of the original's PNG files ("sprites/rat.png").
local cache: { [string]: { w: number, h: number, buf: buffer } } = {}
function Pixmap.fromAsset(path: string): any
	local img = cache[path]
	if not img then
		local Index = require(script.Parent.Parent.Assets.Index)
		local name = Index[path]
		if not name then
			error("no such asset: " .. path, 2)
		end
		local chunks = require((script.Parent.Parent.Assets.Png :: any)[name])
		local raw = Png.base64(table.concat(chunks))
		img = Png.decode(raw)
		cache[path] = img
	end
	local p = Pixmap.new(img.w, img.h)
	buffer.copy(p.pixels, 0, img.buf, 0, img.w * img.h * 4)
	return p
end

function Pixmap:getWidth(): number
	return self.width
end

function Pixmap:getHeight(): number
	return self.height
end

-- getPixel: 0xRRGGBBAA as an unsigned number
function Pixmap:getPixel(x: number, y: number): number
	if x < 0 or y < 0 or x >= self.width or y >= self.height then
		return 0
	end
	local o = (y * self.width + x) * 4
	local p = self.pixels
	return bor(
		lshift(buffer.readu8(p, o), 24),
		lshift(buffer.readu8(p, o + 1), 16),
		lshift(buffer.readu8(p, o + 2), 8),
		buffer.readu8(p, o + 3)
	)
end

function Pixmap:setColor(rgba: number)
	self.color = rgba % 4294967296
end

function Pixmap:setBlending(sourceOver: boolean)
	self.blending = sourceOver
end

local function put(self: any, x: number, y: number, rgba: number)
	if x < 0 or y < 0 or x >= self.width or y >= self.height then
		return
	end
	local o = (y * self.width + x) * 4
	local p = self.pixels
	local r, g, b, a = rshift(rgba, 24), band(rshift(rgba, 16), 255), band(rshift(rgba, 8), 255), band(rgba, 255)
	if self.blending and a < 255 then
		-- source over, straight alpha, in gdx2d's integer arithmetic (gdx2d.c blend())
		if a == 0 then
			return
		end
		local da = buffer.readu8(p, o + 3)
		da -= (da * a) // 255
		local outA = da + a
		r = (buffer.readu8(p, o) * da + r * a) // outA
		g = (buffer.readu8(p, o + 1) * da + g * a) // outA
		b = (buffer.readu8(p, o + 2) * da + b * a) // outA
		a = outA
	end
	buffer.writeu8(p, o, r)
	buffer.writeu8(p, o + 1, g)
	buffer.writeu8(p, o + 2, b)
	buffer.writeu8(p, o + 3, a)
end

function Pixmap:drawPixel(x: number, y: number, rgba: number?)
	put(self, x, y, if rgba ~= nil then rgba % 4294967296 else self.color)
	self.version += 1
end

-- fill(): the whole pixmap with the colour, no blending
function Pixmap:fill()
	local c = self.color
	local r, g, b, a = rshift(c, 24), band(rshift(c, 16), 255), band(rshift(c, 8), 255), band(c, 255)
	local p = self.pixels
	local n = self.width * self.height
	local word = r + g * 256 + b * 65536 + a * 16777216
	for i = 0, n - 1 do
		buffer.writeu32(p, i * 4, word)
	end
	self.version += 1
end

function Pixmap:fillRectangle(x: number, y: number, w: number, h: number)
	local c = self.color
	for yy = math.max(0, y), math.min(self.height, y + h) - 1 do
		for xx = math.max(0, x), math.min(self.width, x + w) - 1 do
			put(self, xx, yy, c)
		end
	end
	self.version += 1
end

-- one row of fillCircle: x1..x2 at y, clipped, blended as every pixel is (gdx2d's hline)
local function hline(self: any, x1: number, x2: number, y: number, c: number)
	if x1 > x2 then
		x1, x2 = x2, x1
	end
	for x = math.max(0, x1), math.min(self.width - 1, x2) do
		put(self, x, y, c)
	end
end

-- fillCircle(x, y, radius): libGDX's gdx2d_fill_circle, row for row. Rows its octants share are
-- drawn twice, which a blending colour shows, as it does in the original (Halo's rings).
function Pixmap:fillCircle(x0: number, y0: number, radius: number)
	local c = self.color
	local f = 1 - radius
	local ddFx = 1
	local ddFy = -2 * radius
	local px = 0
	local py = radius

	hline(self, x0, x0, y0 + radius, c)
	hline(self, x0, x0, y0 - radius, c)
	hline(self, x0 - radius, x0 + radius, y0, c)

	while px < py do
		if f >= 0 then
			py -= 1
			ddFy += 2
			f += ddFy
		end
		px += 1
		ddFx += 2
		f += ddFx
		hline(self, x0 - px, x0 + px, y0 + py, c)
		hline(self, x0 - px, x0 + px, y0 - py, c)
		hline(self, x0 - py, x0 + py, y0 + px, c)
		hline(self, x0 - py, x0 + py, y0 - px, c)
	end
	self.version += 1
end

function Pixmap:dispose()
	self.pixels = buffer.create(0)
end

return Pixmap
