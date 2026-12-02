-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/ColorMath.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Colours are Java ints. A colour with alpha bits (0xFF112233) may come as Luau's positive literal
-- or as the negative int Java holds; both are read as the same 32 bits, and every result is the
-- signed int Java returns, the colour handed back when p <= 0 or p >= 1 included. `>>` is
-- arithmetic, so the red channel keeps the alpha bits, as in the original.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local JArray = J.JArray

local f32, toInt, i32 = Jm.f32, Jm.toInt, Jm.i32
local floor = math.floor

local ColorMath = Class.new("com.watabou.utils.ColorMath")

-- interpolate(int A, int B, float p). The varargs overload is interpolateColors.
function ColorMath.interpolate(A: number, B: number, p: number): number
	if p <= 0 then
		return i32(A)
	elseif p >= 1 then
		return i32(B)
	end

	A, B = i32(A), i32(B)

	local ra = floor(A / 65536) -- A >> 16
	local ga = floor(A / 256) % 256 -- (A >> 8) & 0xFF
	local ba = A % 256 -- A & 0xFF

	local rb = floor(B / 65536)
	local gb = floor(B / 256) % 256
	local bb = B % 256

	local p1 = f32(1 - p)

	local r = toInt(f32(f32(p1 * ra) + f32(p * rb)))
	local g = toInt(f32(f32(p1 * ga) + f32(p * gb)))
	local b = toInt(f32(f32(p1 * ba) + f32(p * bb)))

	-- (r << 16) + (g << 8) + b, wrapping as int arithmetic does
	return i32(r * 65536 + g * 256 + b)
end

-- interpolate(float p, int... colors): the colours as arguments or as one int array.
function ColorMath.interpolateColors(p: number, ...: any): number
	local first = ...
	local colors = if select("#", ...) == 1 and JArray.isArray(first) then first else JArray.of(...)
	if p <= 0 then
		return i32(colors[0])
	elseif p >= 1 then
		return i32(colors[colors.length - 1])
	end
	local segment = toInt(f32((colors.length - 1) * p))
	return ColorMath.interpolate(colors[segment], colors[segment + 1], math.fmod(f32(p * (colors.length - 1)), 1))
end

function ColorMath.random(a: number, b: number): number
	return ColorMath.interpolate(a, b, J.Random.Float())
end

return ColorMath
