--!native
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/NoosaScript.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- In the original this is the one shader: it keeps a camera, a model matrix and a colour
-- (tex * M + A), and draws quads. Here the same calls record each quad, with that state, in the
-- frame's draw list; the presenter (src/client/Platform/Presenter.luau) turns the list into
-- ImageLabels in draw order (docs/DECISIONS.md A3). Drawing code above it is unchanged.

local J = require(script.Parent.Parent.Parent.J)

local NoosaScript = {}

-- multiplies rm, gm, bm (PixelScene sets it from the brightness setting)
NoosaScript.brightnessMulti = 1

-- the frame's draw list: records reused from frame to frame
NoosaScript.list = {}
NoosaScript.count = 0

local cam: any = nil
local m0, m1, m4, m5, m12, m13 = 1, 0, 0, 1, 0, 0
local rm, gm, bm, am, ra, ga, ba, aa = 1, 1, 1, 1, 0, 0, 0, 0

function NoosaScript.get()
	return NoosaScript
end

-- Starts a frame's draw list.
function NoosaScript.beginFrame()
	NoosaScript.count = 0
	cam = nil
end

function NoosaScript.resetCamera()
	cam = nil
end

-- camera(c): null means Camera.main
function NoosaScript.camera(_self: any, c: any)
	if c == nil then
		c = J.Camera.main
	end
	cam = c
end

-- uModel.valueM4(matrix)
function NoosaScript.model(_self: any, m: any)
	m0, m1, m4, m5, m12, m13 = m[0], m[1], m[4], m[5], m[12], m[13]
end

function NoosaScript.lighting(
	_self: any,
	r: number,
	g: number,
	b: number,
	a: number,
	aR: number,
	aG: number,
	aB: number,
	aA: number
)
	local k = NoosaScript.brightnessMulti
	rm, gm, bm, am = r * k, g * k, b * k, a
	ra, ga, ba, aa = aR, aG, aB, aA
end

local function record(
	tex: any,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	u0: number,
	v0: number,
	u1: number,
	v1: number
)
	local n = NoosaScript.count + 1
	NoosaScript.count = n
	local list = NoosaScript.list
	local c = list[n]
	if not c then
		c = {}
		list[n] = c
	end
	c.tex = tex
	c.text = nil
	c.x0, c.y0, c.x1, c.y1 = x0, y0, x1, y1
	c.u0, c.v0, c.u1, c.v1 = u0, v0, u1, v1
	c.a, c.b, c.c, c.d, c.tx, c.ty = m0, m1, m4, m5, m12, m13
	c.cam = cam
	c.rm, c.gm, c.bm, c.am = rm, gm, bm, am
	c.ra, c.ga, c.ba, c.aa = ra, ga, ba, aa
	c.light = J.Blending.light
end

-- drawQuad(texture, vertices): one quad of 16 floats, x y u v for each corner (top-left,
-- top-right, bottom-right, bottom-left), as Quad and Image lay them out.
function NoosaScript.drawQuad(_self: any, tex: any, v: any, offset: number?)
	local o = offset or 0
	record(tex, v[o], v[o + 1], v[o + 8], v[o + 9], v[o + 2], v[o + 3], v[o + 10], v[o + 11])
end

-- drawText(text, size, x0, y0, x1, y1): a line of text in Roblox's own font (RenderedText in the
-- smooth font, issue #143), `size` pixels of the model, in the box given, with the current camera,
-- model and lighting. Not in the original, which draws every glyph as a quad.
function NoosaScript.drawText(_self: any, text: string, size: number, x0: number, y0: number, x1: number, y1: number)
	record(nil, x0, y0, x1, y1, 0, 0, 1, 1)
	local c = NoosaScript.list[NoosaScript.count]
	c.text = text
	c.textSize = size
end

-- drawQuadSet(texture, vertices, size): `size` quads of 16 floats each.
function NoosaScript.drawQuadSet(self: any, tex: any, v: any, size: number)
	for i = 0, size - 1 do
		NoosaScript.drawQuad(self, tex, v, i * 16)
	end
end

return NoosaScript
