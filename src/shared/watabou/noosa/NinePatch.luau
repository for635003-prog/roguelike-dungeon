-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/NinePatch.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- How it is shown: `quads` holds the nine quads exactly as Java fills them (9 * 16 floats). Where
-- Java uploads them to its vertex buffer (draw() with `dirty` set), they are painted into the
-- patch's own texture instead (QuadTexture: one pixel per model unit over the quads' bounds, each
-- slice sampled from the patch's texture as GL samples it, later slices over earlier ones), and
-- the patch is drawn as one quad with its matrix and colour. A window's chrome is one label, and it
-- is painted again only when its size or flips change. A linear texture (ShadowBox's shadow) keeps
-- its filter, so the presenter scales the small painted shadow smoothly; its pixels are sampled once
-- per model unit, not once per device pixel as on the GPU.
--
-- Fields that share their names with methods get a leading underscore (docs/PORTING.md section 9):
-- `_marginLeft`, `_marginRight`, `_marginTop`, `_marginBottom`, `_flipHorizontal`,
-- `_flipVertical`; `width`/`height` are Visual's `_width`/`_height`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Visual = J.Visual
local NinePatch = Class.new("com.watabou.noosa.NinePatch", Visual)

-- glwrap.Quad.fill
local function fill(
	v: any,
	x1: number,
	x2: number,
	y1: number,
	y2: number,
	u1: number,
	u2: number,
	v1: number,
	v2: number
)
	v[0] = x1
	v[1] = y1
	v[2] = u1
	v[3] = v1

	v[4] = x2
	v[5] = y1
	v[6] = u2
	v[7] = v1

	v[8] = x2
	v[9] = y2
	v[10] = u2
	v[11] = v2

	v[12] = x1
	v[13] = y2
	v[14] = u1
	v[15] = v2
end

-- new NinePatch(tx, margin), (tx, left, top, right, bottom), (tx, x, y, w, h, margin) and
-- (tx, x, y, w, h, left, top, right, bottom)
function NinePatch:init(tx: any, ...: number)
	local n = select("#", ...)
	local x, y, w, h, left, top, right, bottom
	if n == 1 then
		local margin = ...
		x, y, w, h, left, top, right, bottom = 0, 0, 0, 0, margin, margin, margin, margin
	elseif n == 4 then
		x, y, w, h = 0, 0, 0, 0
		left, top, right, bottom = ...
	elseif n == 5 then
		local margin
		x, y, w, h, margin = ...
		left, top, right, bottom = margin, margin, margin, margin
	else
		x, y, w, h, left, top, right, bottom = ...
	end

	Visual.init(self, 0, 0, 0, 0)

	self.texture = J.TextureCache.get(tx)
	w = if w == 0 then self.texture.width else w
	h = if h == 0 then self.texture.height else h

	self.nWidth = w
	self._width = w
	self.nHeight = h
	self._height = h

	self.vertices = J.JArray.new(16, 0)
	self.quads = J.JArray.new(9 * 16, 0)

	self._marginLeft = left
	self._marginRight = right
	self._marginTop = top
	self._marginBottom = bottom

	self._flipHorizontal = false
	self._flipVertical = false

	self.dirty = false

	self.outterF = self.texture:uvRect(x, y, x + w, y + h)
	self.innerF = self.texture:uvRect(x + left, y + top, x + w - right, y + h - bottom)

	-- the painted patch (the original's vertex buffer)
	self._canvas = J.QuadTexture.new()

	self:updateVertices()
end

function NinePatch:updateVertices()
	local vertices, quads = self.vertices, self.quads
	local width, height = self._width, self._height
	local marginLeft, marginTop = self._marginLeft, self._marginTop
	local outterF, innerF = self.outterF, self.innerF

	local right = f32(width - self._marginRight)
	local bottom = f32(height - self._marginBottom)

	local outleft = if self._flipHorizontal then outterF.right else outterF.left
	local outright = if self._flipHorizontal then outterF.left else outterF.right
	local outtop = if self._flipVertical then outterF.bottom else outterF.top
	local outbottom = if self._flipVertical then outterF.top else outterF.bottom

	local inleft = if self._flipHorizontal then innerF.right else innerF.left
	local inright = if self._flipHorizontal then innerF.left else innerF.right
	local intop = if self._flipVertical then innerF.bottom else innerF.top
	local inbottom = if self._flipVertical then innerF.top else innerF.bottom

	local at = 0
	local function put()
		for k = 0, 15 do
			quads[at + k] = vertices[k]
		end
		at += 16
	end

	fill(vertices, 0, marginLeft, 0, marginTop, outleft, inleft, outtop, intop)
	put()
	fill(vertices, marginLeft, right, 0, marginTop, inleft, inright, outtop, intop)
	put()
	fill(vertices, right, width, 0, marginTop, inright, outright, outtop, intop)
	put()

	fill(vertices, 0, marginLeft, marginTop, bottom, outleft, inleft, intop, inbottom)
	put()
	fill(vertices, marginLeft, right, marginTop, bottom, inleft, inright, intop, inbottom)
	put()
	fill(vertices, right, width, marginTop, bottom, inright, outright, intop, inbottom)
	put()

	fill(vertices, 0, marginLeft, bottom, height, outleft, inleft, inbottom, outbottom)
	put()
	fill(vertices, marginLeft, right, bottom, height, inleft, inright, inbottom, outbottom)
	put()
	fill(vertices, right, width, bottom, height, inright, outright, inbottom, outbottom)
	put()

	self.dirty = true
end

function NinePatch:marginLeft(): number
	return self._marginLeft
end

function NinePatch:marginRight(): number
	return self._marginRight
end

function NinePatch:marginTop(): number
	return self._marginTop
end

function NinePatch:marginBottom(): number
	return self._marginBottom
end

function NinePatch:marginHor(): number
	return self._marginLeft + self._marginRight
end

function NinePatch:marginVer(): number
	return self._marginTop + self._marginBottom
end

function NinePatch:innerWidth(): number
	return f32(f32(self._width - self._marginLeft) - self._marginRight)
end

function NinePatch:innerHeight(): number
	return f32(f32(self._height - self._marginTop) - self._marginBottom)
end

function NinePatch:innerRight(): number
	return f32(self._width - self._marginRight)
end

function NinePatch:innerBottom(): number
	return f32(self._height - self._marginBottom)
end

function NinePatch:flipHorizontal(value: boolean)
	if self._flipHorizontal ~= value then
		self._flipHorizontal = value
		self:updateVertices()
	end
end

function NinePatch:flipVertical(value: boolean)
	if self._flipVertical ~= value then
		self._flipVertical = value
		self:updateVertices()
	end
end

function NinePatch:size(width: number, height: number)
	self._width = f32(width)
	self._height = f32(height)
	self:updateVertices()
end

-- Where the original uploads the quads to its vertex buffer: paints the nine slices.
function NinePatch:_paint()
	local QuadTexture = J.QuadTexture
	local q = self.quads
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for i = 0, 8 do
		local o = i * 16
		x0 = math.min(x0, q[o], q[o + 8])
		x1 = math.max(x1, q[o], q[o + 8])
		y0 = math.min(y0, q[o + 1], q[o + 9])
		y1 = math.max(y1, q[o + 1], q[o + 9])
	end
	local canvas = self._canvas
	QuadTexture.start(canvas, x0, y0, x1, y1, self.texture.fModeMax == J.SmartTexture.LINEAR)
	local src = QuadTexture.ofTexture(self.texture)
	for i = 0, 8 do
		local o = i * 16
		QuadTexture.quad(canvas, src, q[o], q[o + 1], q[o + 8], q[o + 9], q[o + 2], q[o + 3], q[o + 10], q[o + 11])
	end
	QuadTexture.finish(canvas)
end

function NinePatch:draw()
	Visual.draw(self)

	-- the texture's filter can change after the patch was made (ShadowBox makes it linear)
	if self.dirty or self._canvas.filter ~= self.texture.fModeMax then
		self:_paint()
		self.dirty = false
	end

	local script = J.NoosaScript.get()

	self.texture:bind()

	script:camera(self:camera())

	script:model(self.matrix)
	script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)

	J.QuadTexture.draw(self._canvas, script)
end

function NinePatch:destroy()
	Visual.destroy(self)
	J.QuadTexture.release(self._canvas)
end

return NinePatch
