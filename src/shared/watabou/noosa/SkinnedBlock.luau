-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/SkinnedBlock.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- An Image whose texture repeats (GameScene's water, the title's arcs, the inset bars). The quad
-- and its texture coordinates are Java's, in float. How it is shown: Roblox GUI has no REPEAT wrap,
-- so draw() (which Java inherits from Image) draws the quad from a texture of its own holding the
-- source repeated (QuadTexture over one period more than the quad shows, painted once per size
-- and source), and only the window into it moves with the offset: scrolling water costs no
-- repaint. An axis on which the source is one texel wide (a solid colour) needs no repeat, and a
-- window within one period draws from the source itself. The repeated texture is cut into
-- quads of at most QuadTexture.MAX texels a side.
--
-- Java's fields `offsetX`/`offsetY` share their names with methods, so they are `_offsetX` and
-- `_offsetY`; the method scale(x, y) shares its name with Visual's field `scale`, so it is
-- `scale_` (docs/PORTING.md section 9); `width`/`height` are Visual's `_width`/`_height`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local SkinnedBlock = Class.new("com.watabou.noosa.SkinnedBlock", Image)

-- new SkinnedBlock(float width, float height, Object tx)
function SkinnedBlock:init(width: number, height: number, tx: any)
	Image.init(self, tx)

	self.autoAdjust = false

	self._texture:wrap(J.SmartTexture.REPEAT, J.SmartTexture.REPEAT)

	-- the repeated source and the quads drawn from it
	self._repeat = nil
	self._parts = {}

	self:size(width, height)
end

-- frame(RectF) resets the offsets and scale; the other forms are Image's
function SkinnedBlock:frame(frame: any?, ...: any): any
	if frame == nil or type(frame) == "number" then
		return Image.frame(self, frame, ...)
	end
	self.scaleX = 1
	self.scaleY = 1

	self._offsetX = 0
	self._offsetY = 0

	return Image.frame(self, Class.make(J.RectF, 0, 0, 1, 1))
end

function SkinnedBlock:updateFrame()
	local texture = self._texture
	if self.autoAdjust then
		while self._offsetX > texture.width do
			self._offsetX = f32(self._offsetX - texture.width)
		end
		while self._offsetX < -texture.width do
			self._offsetX = f32(self._offsetX + texture.width)
		end
		while self._offsetY > texture.height do
			self._offsetY = f32(self._offsetY - texture.height)
		end
		while self._offsetY < -texture.height do
			self._offsetY = f32(self._offsetY + texture.height)
		end
	end

	local tw = f32(1 / texture.width)
	local th = f32(1 / texture.height)

	local u0 = f32(self._offsetX * tw)
	local v0 = f32(self._offsetY * th)
	local u1 = f32(u0 + f32(f32(self._width * tw) / self.scaleX))
	local v1 = f32(v0 + f32(f32(self._height * th) / self.scaleY))

	local vertices = self.vertices
	vertices[2] = u0
	vertices[3] = v0

	vertices[6] = u1
	vertices[7] = v0

	vertices[10] = u1
	vertices[11] = v1

	vertices[14] = u0
	vertices[15] = v1

	self.dirty = true
end

function SkinnedBlock:offsetTo(x: number, y: number)
	self._offsetX = f32(x)
	self._offsetY = f32(y)
	self:updateFrame()
end

function SkinnedBlock:offset(x: number, y: number)
	self._offsetX = f32(self._offsetX + x)
	self._offsetY = f32(self._offsetY + y)
	self:updateFrame()
end

function SkinnedBlock:offsetX(): number
	return self._offsetX
end

function SkinnedBlock:offsetY(): number
	return self._offsetY
end

-- scale(float x, float y): the texture's scale in the block (Java's scale(), renamed for Visual's
-- field `scale`)
function SkinnedBlock:scale_(x: number, y: number)
	self.scaleX = f32(x)
	self.scaleY = f32(y)
	self:updateFrame()
end

function SkinnedBlock:size(w: number, h: number)
	self._width = f32(w)
	self._height = f32(h)
	self:updateFrame()
	self:updateVertices()
end

-- ---------- showing REPEAT ----------

-- One axis of the quad: the pieces it is cut into, each { m0, m1, t0, t1 } with model coordinates
-- and texture coordinates, and the texels the repeated texture needs along it. `n` is the
-- source's size in texels, `c0`/`c1` the quad's texture coordinates, `m0`/`m1` its model ones.
local function axis(n: number, m0: number, m1: number, c0: number, c1: number): ({ { number } }, number, boolean)
	local lo, hi = math.min(c0, c1), math.max(c0, c1)
	if n == 1 then
		-- a source one texel wide repeats nothing
		return { { m0, m1, if c0 <= c1 then 0 else 1, if c0 <= c1 then 1 else 0 } }, 1, false
	end
	local base = math.floor(lo)
	if math.ceil(hi) - base <= 1 then
		-- within one period: the source itself
		return { { m0, m1, c0 - base, c1 - base } }, n, false
	end
	-- the repeated texture holds whole periods: enough for one piece of at most MAX texels
	local span = (hi - lo) * n
	local periods = math.max(1, (J.QuadTexture.MAX - n) // n)
	-- (float noise in the coordinates must not add a period, or the texture would be painted again)
	local size = math.min(periods, math.ceil(span / n - 1e-4)) * n + n
	local step = size - n -- texels one piece shows at most
	local pieces = {}
	local count = math.max(1, math.ceil(span / step - 1e-6))
	for k = 0, count - 1 do
		-- texel range of this piece, from lo
		local a = math.min(span, k * step)
		local b = math.min(span, (k + 1) * step)
		local start = (lo - base) * n + a -- texels from the period boundary below lo
		local phase = start - math.floor(start / n) * n
		local t0, t1 = phase / size, (phase + (b - a)) / size
		local f0, f1 = a / span, b / span
		-- model coordinates of the piece, in the direction c0 -> c1
		local p0, p1
		if c0 <= c1 then
			p0, p1 = m0 + (m1 - m0) * f0, m0 + (m1 - m0) * f1
			table.insert(pieces, { p0, p1, t0, t1 })
		else
			p0, p1 = m1 + (m0 - m1) * f0, m1 + (m0 - m1) * f1
			table.insert(pieces, { p1, p0, t1, t0 })
		end
	end
	return pieces, size, true
end

function SkinnedBlock:draw()
	if self._texture == nil then
		return
	end

	J.Visual.draw(self)

	self.dirty = false

	local script = J.NoosaScript.get()

	self._texture:bind()

	script:camera(self:camera())

	script:model(self.matrix)
	script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)

	local texture = self._texture
	local v = self.vertices
	local xs, sw, repeatX = axis(texture.width, v[0], v[8], v[2], v[10])
	local ys, sh, repeatY = axis(texture.height, v[1], v[9], v[3], v[11])
	local tex = texture
	if repeatX or repeatY then
		tex = self:_repeated(sw, sh)
	end
	local quad = self._quad or J.JArray.new(16, 0)
	self._quad = quad
	for _, py in ys do
		for _, px in xs do
			quad[0], quad[1], quad[2], quad[3] = px[1], py[1], px[3], py[3]
			quad[4], quad[5], quad[6], quad[7] = px[2], py[1], px[4], py[3]
			quad[8], quad[9], quad[10], quad[11] = px[2], py[2], px[4], py[4]
			quad[12], quad[13], quad[14], quad[15] = px[1], py[2], px[3], py[4]
			script:drawQuad(tex, quad)
		end
	end
end

-- the source repeated over w x h texels (whole periods), painted again only when the size or the
-- source changes
function SkinnedBlock:_repeated(w: number, h: number): any
	local texture = self._texture
	local bitmap = texture._bitmap
	local r = self._repeat
	if r == nil or r.w ~= w or r.h ~= h or r.bitmap ~= bitmap or r.version ~= bitmap.version then
		local QuadTexture = J.QuadTexture
		local canvas = if r ~= nil then r.canvas else QuadTexture.new()
		QuadTexture.start(canvas, 0, 0, w, h, texture.fModeMax == J.SmartTexture.LINEAR)
		local src = QuadTexture.ofTexture(texture)
		local tw, th = texture.width, texture.height
		for y = 0, h - 1, th do
			for x = 0, w - 1, tw do
				QuadTexture.quad(canvas, src, x, y, x + tw, y + th, 0, 0, 1, 1, true)
			end
		end
		QuadTexture.finish(canvas)
		r = { w = w, h = h, bitmap = bitmap, version = bitmap.version, canvas = canvas }
		self._repeat = r
	end
	return r.canvas.tiles[0].texture
end

function SkinnedBlock:destroy()
	Image.destroy(self)
	if self._repeat ~= nil then
		J.QuadTexture.release(self._repeat.canvas)
		self._repeat = nil
	end
end

return SkinnedBlock
