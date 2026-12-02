--!native
-- Roguelike Dungeon: part of the noosa port with no Java original (docs/DECISIONS.md A3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A texture of its own for the triangle fans the original draws with NoosaScript.drawElements
-- (Flare's rays, CircleArc's sweep): Roblox GUI draws quads, not triangles, so the fan is
-- rasterised here into a pixmap over its bounding square, and shown as one quad of that square
-- under the visual's matrix and colour. Each pixel takes the fan at its centre: the triangle it
-- lies in gives (u, v) by barycentric interpolation, as GL interpolates them, and the source
-- texture is sampled there as GL samples it (LINEAR: bilinear on straight alpha, clamped; NEAREST:
-- the texel under it). Outside every triangle the pixel is clear. A fan is painted again only when
-- its geometry changes (CircleArc's sweep), which bumps the pixmap's version for the presenter.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local FanTexture = {}

-- texels per model unit: a flare of radius 32 is a 128 x 128 texture
local RES = 2
-- an EditableImage side
local MAX = 1024

local floor, max, min = math.floor, math.max, math.min
local readu8, writeu32 = buffer.readu8, buffer.writeu32

-- A fan over the square [-radius, radius]: its pixmap, texture and the quad that shows it.
function FanTexture.new(radius: number): any
	local r = math.abs(radius)
	local side = math.clamp(math.ceil(2 * r * RES), 1, MAX)
	local pixmap = J.Pixmap.new(side, side)
	local SmartTexture = J.SmartTexture
	local tex = Class.make(SmartTexture, pixmap)
	tex:filter(SmartTexture.LINEAR, SmartTexture.LINEAR)
	local quad = J.JArray.new(16, 0)
	-- x y u v of the corners: top-left, top-right, bottom-right, bottom-left
	quad[0], quad[1], quad[2], quad[3] = -r, -r, 0, 0
	quad[4], quad[5], quad[6], quad[7] = r, -r, 1, 0
	quad[8], quad[9], quad[10], quad[11] = r, r, 1, 1
	quad[12], quad[13], quad[14], quad[15] = -r, r, 0, 1
	return { radius = r, side = side, pixmap = pixmap, texture = tex, quad = quad }
end

-- the source's colour at (u, v) as 0..255 channels
local function sample(src: any, u: number, v: number): (number, number, number, number)
	local bitmap = src._bitmap
	local w, h = bitmap.width, bitmap.height
	local px = bitmap.pixels
	if src.fModeMax ~= J.SmartTexture.LINEAR then
		local x = math.clamp(floor(u * w), 0, w - 1)
		local y = math.clamp(floor(v * h), 0, h - 1)
		local o = (y * w + x) * 4
		return readu8(px, o), readu8(px, o + 1), readu8(px, o + 2), readu8(px, o + 3)
	end
	local sx, sy = u * w - 0.5, v * h - 0.5
	local x0, y0 = floor(sx), floor(sy)
	local tx, ty = sx - x0, sy - y0
	local x1, y1 = min(w - 1, max(0, x0 + 1)), min(h - 1, max(0, y0 + 1))
	x0, y0 = min(w - 1, max(0, x0)), min(h - 1, max(0, y0))
	local o00, o10 = (y0 * w + x0) * 4, (y0 * w + x1) * 4
	local o01, o11 = (y1 * w + x0) * 4, (y1 * w + x1) * 4
	local function ch(k: number): number
		local a = readu8(px, o00 + k) * (1 - tx) + readu8(px, o10 + k) * tx
		local b = readu8(px, o01 + k) * (1 - tx) + readu8(px, o11 + k) * tx
		return a * (1 - ty) + b * ty
	end
	return ch(0), ch(1), ch(2), ch(3)
end

-- Paints the triangles `indices[0 .. count-1]` of `vertices` (x, y, u, v per vertex, as the
-- original's FloatBuffer holds them) sampling `source` (a SmartTexture).
function FanTexture.paint(fan: any, vertices: any, indices: any, count: number, source: any)
	local side, r = fan.side, fan.radius
	local pixmap = fan.pixmap
	local px = pixmap.pixels
	buffer.fill(px, 0, 0)
	local scale = (2 * r) / side

	for t = 0, count - 3, 3 do
		local i0, i1, i2 = indices[t] * 4, indices[t + 1] * 4, indices[t + 2] * 4
		local ax, ay, au, av = vertices[i0], vertices[i0 + 1], vertices[i0 + 2], vertices[i0 + 3]
		local bx, by, bu, bv = vertices[i1], vertices[i1 + 1], vertices[i1 + 2], vertices[i1 + 3]
		local cx, cy, cu, cv = vertices[i2], vertices[i2 + 1], vertices[i2 + 2], vertices[i2 + 3]
		local det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
		if det ~= 0 then
			-- the triangle's pixels: its bounding box in texels
			local minX = max(0, floor((min(ax, bx, cx) + r) / scale))
			local maxX = min(side - 1, floor((max(ax, bx, cx) + r) / scale))
			local minY = max(0, floor((min(ay, by, cy) + r) / scale))
			local maxY = min(side - 1, floor((max(ay, by, cy) + r) / scale))
			for y = minY, maxY do
				local my = (y + 0.5) * scale - r
				for x = minX, maxX do
					local mx = (x + 0.5) * scale - r
					local l0 = ((by - cy) * (mx - cx) + (cx - bx) * (my - cy)) / det
					local l1 = ((cy - ay) * (mx - cx) + (ax - cx) * (my - cy)) / det
					local l2 = 1 - l0 - l1
					if l0 >= 0 and l1 >= 0 and l2 >= 0 then
						local cr, cg, cb, ca = sample(source, l0 * au + l1 * bu + l2 * cu, l0 * av + l1 * bv + l2 * cv)
						writeu32(
							px,
							(y * side + x) * 4,
							floor(cr + 0.5)
								+ floor(cg + 0.5) * 256
								+ floor(cb + 0.5) * 65536
								+ floor(ca + 0.5) * 16777216
						)
					end
				end
			end
		end
	end
	pixmap.version += 1
end

return FanTexture
