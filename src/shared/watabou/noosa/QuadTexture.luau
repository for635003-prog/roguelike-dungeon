--!native
-- Roguelike Dungeon: part of the noosa port with no Java original (docs/DECISIONS.md A3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A texture of its own for a shape the original draws as many quads at once (a Tilemap, a
-- NinePatch, a BitmapText or RenderedText word): the quads are drawn into pixmaps here when the
-- shape changes, and the shape is shown as one quad per pixmap, so the presenter places a handful
-- of labels instead of one per tile or glyph. A pixmap pixel is one model unit (a texel of a
-- tilemap, a game pixel of a nine-patch, a device pixel of rendered text), and the result is the
-- shape's draw onto a clear surface:
-- - a pixel belongs to a quad when its sample point lies in it, half-open as GL's pixel-centre rule
--   has it: the pixel's centre, or for the last pixel of a box that ends inside it, the centre of
--   the part inside the box;
-- - it samples the source there as GL does: NEAREST is floor(u * width), LINEAR is bilinear on
--   straight alpha; CLAMP clamps and REPEAT wraps each axis;
-- - quads drawn later go over earlier ones (straight alpha "source over", the original's
--   SRC_ALPHA, ONE_MINUS_SRC_ALPHA), so the pixmap drawn over the screen gives what the quads drawn
--   one by one give, as long as the shape's alpha multiplier is 1.
-- The box is cut into tiles of at most `tile` pixels a side (an EditableImage holds at most 1024),
-- each its own Pixmap and SmartTexture; a tile is made when something is first drawn into it, and
-- only the tiles a change touched get a new pixmap version, which is what makes the presenter
-- upload them again.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local QuadTexture = {}

-- the largest side an EditableImage takes
QuadTexture.MAX = 1024

local NEAREST, LINEAR, REPEAT = 0x2600, 0x2601, 0x2901

local readu32, writeu32, fill, copy = buffer.readu32, buffer.writeu32, buffer.fill, buffer.copy
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local rshift, band = bit32.rshift, bit32.band

-- a box side of `w` model units, in whole pixels (float noise below 1e-4 does not add a pixel)
local function pixels(w: number): number
	return max(0, ceil(w - 1e-4))
end

-- where pixel `p` of a side of length `w` samples, from the side's start
local function sampleAt(p: number, w: number): number
	if p + 1 <= w then
		return p + 0.5
	end
	return (p + w) / 2
end
QuadTexture.sampleAt = sampleAt

-- the first and last pixel whose sample lies in [qa, qb), from the side's start
local function span(qa: number, qb: number, w: number, n: number): (number, number)
	local first = max(0, ceil(qa - 0.5) - 1)
	while first < n and sampleAt(first, w) < qa do
		first += 1
	end
	local last = min(n - 1, ceil(qb))
	while last >= first and sampleAt(last, w) >= qb do
		last -= 1
	end
	return first, last
end

-- new(tile?): an empty canvas; tiles of at most `tile` pixels a side (QuadTexture.MAX by default)
function QuadTexture.new(tile: number?): any
	return {
		tile = min(tile or QuadTexture.MAX, QuadTexture.MAX),
		tiles = {},
		x0 = 0,
		y0 = 0,
		w = 0,
		h = 0,
		pw = 0,
		ph = 0,
		cols = 0,
		rows = 0,
		filter = NEAREST,
	}
end

-- start(st, x0, y0, x1, y1, linear): a clear canvas over the model box [x0, x1] x [y0, y1], whose
-- tiles filter linearly when `linear` (as the shape's own texture does). A box of the same size
-- keeps its tiles, cleared.
function QuadTexture.start(st: any, x0: number, y0: number, x1: number, y1: number, linear: boolean?)
	local w, h = max(0, x1 - x0), max(0, y1 - y0)
	local pw, ph = pixels(w), pixels(h)
	local filter = if linear then LINEAR else NEAREST
	if pw ~= st.pw or ph ~= st.ph or w ~= st.w or h ~= st.h or filter ~= st.filter then
		for _, t in st.tiles do
			t.texture:delete()
		end
		table.clear(st.tiles)
	else
		for _, t in st.tiles do
			fill(t.pixmap.pixels, 0, 0)
			t.dirty = true
		end
	end
	st.x0, st.y0, st.w, st.h, st.pw, st.ph = x0, y0, w, h, pw, ph
	st.cols = ceil(pw / st.tile)
	st.rows = ceil(ph / st.tile)
	st.filter = filter
	-- the tiles' quads move with the box
	for _, t in st.tiles do
		QuadTexture._place(st, t)
	end
end

function QuadTexture._place(st: any, t: any)
	local T = st.tile
	local v = t.vertices
	local tx0 = t.i * T
	local ty0 = t.j * T
	local tx1 = min(tx0 + T, st.w)
	local ty1 = min(ty0 + T, st.h)
	local u1 = (tx1 - tx0) / t.pixmap.width
	local v1 = (ty1 - ty0) / t.pixmap.height
	local ax0, ay0, ax1, ay1 = st.x0 + tx0, st.y0 + ty0, st.x0 + tx1, st.y0 + ty1
	v[0], v[1], v[2], v[3] = ax0, ay0, 0, 0
	v[4], v[5], v[6], v[7] = ax1, ay0, u1, 0
	v[8], v[9], v[10], v[11] = ax1, ay1, u1, v1
	v[12], v[13], v[14], v[15] = ax0, ay1, 0, v1
end

-- the tile at column i, row j, made if `make`
local function tileAt(st: any, i: number, j: number, make: boolean): any
	local k = j * st.cols + i
	local t = st.tiles[k]
	if t == nil and make then
		local T = st.tile
		local pw = min(T, st.pw - i * T)
		local ph = min(T, st.ph - j * T)
		local pixmap = J.Pixmap.new(pw, ph)
		local texture = Class.make(J.SmartTexture, pixmap)
		texture:filter(st.filter, st.filter)
		t = { i = i, j = j, pixmap = pixmap, texture = texture, vertices = J.JArray.new(16, 0), dirty = true }
		QuadTexture._place(st, t)
		st.tiles[k] = t
	end
	return t
end

-- the pixel rectangle (inclusive) whose samples lie in the model rect, or nil when it is empty
local function area(st: any, x0: number, y0: number, x1: number, y1: number): (number?, number, number, number)
	local qa, qb = min(x0, x1) - st.x0, max(x0, x1) - st.x0
	local ra, rb = min(y0, y1) - st.y0, max(y0, y1) - st.y0
	if qb <= qa or rb <= ra or st.pw == 0 or st.ph == 0 then
		return nil, 0, 0, 0
	end
	local xa, xb = span(qa, qb, st.w, st.pw)
	local ya, yb = span(ra, rb, st.h, st.ph)
	if xb < xa or yb < ya then
		return nil, 0, 0, 0
	end
	return xa, xb, ya, yb
end

-- clear(st, x0, y0, x1, y1): makes the pixels whose samples lie in the model rect clear
function QuadTexture.clear(st: any, x0: number, y0: number, x1: number, y1: number)
	local xa, xb, ya, yb = area(st, x0, y0, x1, y1)
	if xa == nil then
		return
	end
	local T = st.tile
	for j = ya // T, yb // T do
		for i = xa // T, xb // T do
			local t = tileAt(st, i, j, false)
			if t == nil then
				continue
			end
			local p = t.pixmap
			local px0, py0 = i * T, j * T
			local a, b = max(xa, px0) - px0, min(xb, px0 + p.width - 1) - px0
			for y = max(ya, py0) - py0, min(yb, py0 + p.height - 1) - py0 do
				fill(p.pixels, (y * p.width + a) * 4, 0, (b - a + 1) * 4)
			end
			t.dirty = true
		end
	end
end

-- a source for quad(): a SmartTexture's pixmap with its filter and wrap modes
function QuadTexture.ofTexture(tex: any): any
	local bitmap = tex._bitmap
	return {
		pixels = bitmap.pixels,
		width = bitmap.width,
		height = bitmap.height,
		linear = tex.fModeMax == LINEAR,
		repeatH = tex.wModeH == REPEAT,
		repeatV = tex.wModeV == REPEAT,
	}
end

-- texel index of coordinate `u` along a side of `n` texels, NEAREST
local function nearest(u: number, n: number, wrap: boolean): number
	local i = floor(u * n)
	if wrap then
		return i % n
	end
	return if i < 0 then 0 elseif i >= n then n - 1 else i
end

local function clampIndex(i: number, n: number, wrap: boolean): number
	if wrap then
		return i % n
	end
	return if i < 0 then 0 elseif i >= n then n - 1 else i
end

-- per column (or row): the texel, or for LINEAR the two texels and the weight of the second
local colA: { number } = {}
local colB: { number } = {}
local colF: { number } = {}
local rowA: { number } = {}
local rowB: { number } = {}
local rowF: { number } = {}

local function mapSide(
	a: { number },
	b: { number },
	fr: { number },
	from: number,
	to: number,
	start: number,
	w: number,
	q0: number,
	q1: number,
	t0: number,
	t1: number,
	n: number,
	linear: boolean,
	wrap: boolean
)
	local d = q1 - q0
	for p = from, to do
		local s = start + sampleAt(p, w)
		local u = t0 + (s - q0) / d * (t1 - t0)
		if linear then
			local x = u * n - 0.5
			local i = floor(x)
			a[p] = clampIndex(i, n, wrap)
			b[p] = clampIndex(i + 1, n, wrap)
			fr[p] = x - i
		else
			a[p] = nearest(u, n, wrap)
		end
	end
end

-- straight-alpha "source over" of RGBA word s onto d (bytes R, G, B, A, read little-endian)
local function over(s: number, d: number): number
	local a = rshift(s, 24)
	if a == 0 then
		return d
	end
	local da = rshift(d, 24)
	if a == 255 or da == 0 then
		return s
	end
	local k = da * (255 - a) / 255
	local outA = a + k
	local r = floor((band(s, 255) * a + band(d, 255) * k) / outA + 0.5)
	local g = floor((band(rshift(s, 8), 255) * a + band(rshift(d, 8), 255) * k) / outA + 0.5)
	local bl = floor((band(rshift(s, 16), 255) * a + band(rshift(d, 16), 255) * k) / outA + 0.5)
	return r + g * 256 + bl * 65536 + floor(outA + 0.5) * 16777216
end
QuadTexture.over = over

local function lerp(x: number, y: number, f: number): number
	return x + (y - x) * f
end

-- bilinear sample of four RGBA words, per channel
local function bilinear(p00: number, p10: number, p01: number, p11: number, fx: number, fy: number): number
	local out = 0
	local mul = 1
	for _ = 1, 4 do
		local c00, c10, c01, c11 = band(p00, 255), band(p10, 255), band(p01, 255), band(p11, 255)
		local c = lerp(lerp(c00, c10, fx), lerp(c01, c11, fx), fy)
		out += floor(c + 0.5) * mul
		mul *= 256
		p00, p10, p01, p11 = rshift(p00, 8), rshift(p10, 8), rshift(p01, 8), rshift(p11, 8)
	end
	return out
end

-- quad(st, src, x0, y0, x1, y1, u0, v0, u1, v1, copyMode?): draws one axis-aligned quad from the
-- source (QuadTexture.ofTexture, or any { pixels, width, height, linear?, repeatH?, repeatV? })
-- over what the canvas holds. With copyMode the source's texels replace the pixels (for quads
-- drawn onto pixels known to be clear, which then keep a clear texel's colour as the source has
-- it).
function QuadTexture.quad(
	st: any,
	src: any,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	u0: number,
	v0: number,
	u1: number,
	v1: number,
	copyMode: boolean?
)
	local xa, xb, ya, yb = area(st, x0, y0, x1, y1)
	if xa == nil then
		return
	end
	local sw, sh = src.width, src.height
	local linear = src.linear == true
	mapSide(colA, colB, colF, xa, xb, 0, st.w, x0 - st.x0, x1 - st.x0, u0, u1, sw, linear, src.repeatH == true)
	mapSide(rowA, rowB, rowF, ya, yb, 0, st.h, y0 - st.y0, y1 - st.y0, v0, v1, sh, linear, src.repeatV == true)
	local spix = src.pixels
	local T = st.tile
	for j = ya // T, yb // T do
		for i = xa // T, xb // T do
			local t = tileAt(st, i, j, true)
			local p = t.pixmap
			local dpix, dw = p.pixels, p.width
			local px0, py0 = i * T, j * T
			local ca, cb = max(xa, px0), min(xb, px0 + dw - 1)
			-- a run of consecutive texels copies as one block
			local run = copyMode and not linear and colA[cb] - colA[ca] == cb - ca
			if run then
				for c = ca + 1, cb do
					if colA[c] ~= colA[c - 1] + 1 then
						run = false
						break
					end
				end
			end
			for y = max(ya, py0), min(yb, py0 + p.height - 1) do
				local drow = (y - py0) * dw - px0
				if linear then
					local r0, r1, fy = rowA[y] * sw, rowB[y] * sw, rowF[y]
					for x = ca, cb do
						local a, b, fx = colA[x], colB[x], colF[x]
						local s = bilinear(
							readu32(spix, (r0 + a) * 4),
							readu32(spix, (r0 + b) * 4),
							readu32(spix, (r1 + a) * 4),
							readu32(spix, (r1 + b) * 4),
							fx,
							fy
						)
						local o = (drow + x) * 4
						writeu32(dpix, o, if copyMode then s else over(s, readu32(dpix, o)))
					end
				else
					local srow = rowA[y] * sw
					if run then
						copy(dpix, (drow + ca) * 4, spix, (srow + colA[ca]) * 4, (cb - ca + 1) * 4)
					elseif copyMode then
						for x = ca, cb do
							writeu32(dpix, (drow + x) * 4, readu32(spix, (srow + colA[x]) * 4))
						end
					else
						for x = ca, cb do
							local o = (drow + x) * 4
							writeu32(dpix, o, over(readu32(spix, (srow + colA[x]) * 4), readu32(dpix, o)))
						end
					end
				end
			end
			t.dirty = true
		end
	end
end

-- finish(st): a new pixmap version for every tile drawn into since the last finish
function QuadTexture.finish(st: any)
	for _, t in st.tiles do
		if t.dirty then
			t.dirty = false
			t.pixmap.version += 1
		end
	end
end

-- draw(st, script): one quad per tile, with the script's current camera, model and lighting
function QuadTexture.draw(st: any, script: any)
	for k = 0, st.cols * st.rows - 1 do
		local t = st.tiles[k]
		if t ~= nil then
			script:drawQuad(t.texture, t.vertices)
		end
	end
end

-- How many tiles hold pixels.
function QuadTexture.count(st: any): number
	local n = 0
	for _ in st.tiles do
		n += 1
	end
	return n
end

-- The canvas's pixel (x, y) of the whole box as an RGBA word (0 where no tile is made), for tests.
function QuadTexture.pixel(st: any, x: number, y: number): number
	local T = st.tile
	local t = st.tiles[(y // T) * st.cols + x // T]
	if t == nil then
		return 0
	end
	local p = t.pixmap
	return readu32(p.pixels, ((y - t.j * T) * p.width + x - t.i * T) * 4)
end

-- Drops every tile, releasing their textures.
function QuadTexture.release(st: any)
	for _, t in st.tiles do
		t.texture:delete()
	end
	table.clear(st.tiles)
	st.pw, st.ph, st.w, st.h, st.cols, st.rows = 0, 0, 0, 0, 0, 0
end

return QuadTexture
