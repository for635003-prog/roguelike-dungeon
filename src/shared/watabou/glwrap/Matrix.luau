--!native
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/glwrap/Matrix.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Column-major 4x4 matrices as float[16] (0-based JArrays). noosa only ever uses the 2D affine part
-- (m0, m1, m4, m5, m12, m13); the presenter reads those.

local JArray = require(script.Parent.Parent.Parent.java.JArray)

local Matrix = {}

Matrix.G2RAD = 0.01745329251994329576923690768489

function Matrix.clone(m: any): any
	return JArray.clone(m)
end

function Matrix.copy(src: any, dst: any)
	for i = 0, src.length - 1 do
		dst[i] = src[i]
	end
end

local identity = JArray.of(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)

function Matrix.setIdentity(m: any)
	for i = 0, 15 do
		m[i] = identity[i]
	end
end

function Matrix.rotate(m: any, a: number)
	a *= Matrix.G2RAD
	local sin = math.sin(a)
	local cos = math.cos(a)
	local m0, m1, m4, m5 = m[0], m[1], m[4], m[5]
	m[0] = m0 * cos + m4 * sin
	m[1] = m1 * cos + m5 * sin
	m[4] = -m0 * sin + m4 * cos
	m[5] = -m1 * sin + m5 * cos
end

function Matrix.skewX(m: any, a: number)
	local t = math.tan(a * Matrix.G2RAD)
	m[4] += -m[0] * t
	m[5] += -m[1] * t
end

function Matrix.skewY(m: any, a: number)
	local t = math.tan(a * Matrix.G2RAD)
	m[0] += m[4] * t
	m[1] += m[5] * t
end

function Matrix.scale(m: any, x: number, y: number)
	m[0] *= x
	m[1] *= x
	m[2] *= x
	m[3] *= x
	m[4] *= y
	m[5] *= y
	m[6] *= y
	m[7] *= y
end

function Matrix.translate(m: any, x: number, y: number)
	m[12] += m[0] * x + m[4] * y
	m[13] += m[1] * x + m[5] * y
end

function Matrix.multiply(left: any, right: any, result: any)
	local r = table.create(16)
	for col = 0, 3 do
		local b0, b1, b2, b3 = right[col * 4], right[col * 4 + 1], right[col * 4 + 2], right[col * 4 + 3]
		for row = 0, 3 do
			r[col * 4 + row + 1] = left[row] * b0 + left[4 + row] * b1 + left[8 + row] * b2 + left[12 + row] * b3
		end
	end
	for i = 0, 15 do
		result[i] = r[i + 1]
	end
end

return Matrix
