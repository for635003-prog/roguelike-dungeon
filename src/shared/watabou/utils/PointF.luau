-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/PointF.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- x and y are Java floats: every result is rounded to float32 (docs/PORTING.md §5), so ConeAOE,
-- which aims its rays with these, finds the original's cells.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32
local sqrt, cos, sin, atan2 = math.sqrt, math.cos, math.sin, math.atan2

local PointF = Class.new("com.watabou.utils.PointF")

PointF.PI = f32(3.1415926)
PointF.PI2 = f32(PointF.PI * 2)
PointF.G2R = f32(PointF.PI / 180)

-- PointF(), PointF(x, y), PointF(PointF p), PointF(Point p)
function PointF:init(x: any?, y: number?)
	if type(x) == "table" then
		self.x = f32(x.x)
		self.y = f32(x.y)
	else
		self.x = f32(x or 0)
		self.y = f32(y or 0)
	end
end

function PointF:clone(): any
	return Class.make(PointF, self)
end

function PointF:scale(f: number): any
	self.x = f32(self.x * f)
	self.y = f32(self.y * f)
	return self
end

function PointF:invScale(f: number): any
	self.x = f32(self.x / f)
	self.y = f32(self.y / f)
	return self
end

-- set(x, y), set(PointF p) and set(float v)
function PointF:set(x: any, y: number?): any
	if type(x) == "table" then
		self.x = x.x
		self.y = x.y
		return self
	elseif y == nil then
		self.x = f32(x)
		self.y = f32(x)
		return self
	end
	self.x = f32(x)
	self.y = f32(y)
	return self
end

function PointF:polar(a: number, l: number): any
	self.x = f32(l * f32(cos(a)))
	self.y = f32(l * f32(sin(a)))
	return self
end

-- offset(dx, dy) and offset(PointF p)
function PointF:offset(dx: any, dy: number?): any
	if type(dx) == "table" then
		self.x = f32(self.x + dx.x)
		self.y = f32(self.y + dx.y)
		return self
	end
	self.x = f32(self.x + dx)
	self.y = f32(self.y + dy)
	return self
end

function PointF:negate(): any
	self.x = -self.x
	self.y = -self.y
	return self
end

function PointF:normalize(): any
	local l = self:length()
	self.x = f32(self.x / l)
	self.y = f32(self.y / l)
	return self
end

function PointF:floor(): any
	return Class.make(J.Point, Jm.toInt(self.x), Jm.toInt(self.y))
end

function PointF:isZero(): boolean
	return self.x == 0 and self.y == 0
end

function PointF:length(): number
	local x, y = self.x, self.y
	return f32(sqrt(f32(f32(x * x) + f32(y * y))))
end

function PointF.sum(a: any, b: any): any
	return Class.make(PointF, f32(a.x + b.x), f32(a.y + b.y))
end

function PointF.diff(a: any, b: any): any
	return Class.make(PointF, f32(a.x - b.x), f32(a.y - b.y))
end

function PointF.inter(a: any, b: any, d: number): any
	return Class.make(PointF, f32(a.x + f32(f32(b.x - a.x) * d)), f32(a.y + f32(f32(b.y - a.y) * d)))
end

function PointF.distance(a: any, b: any): number
	local dx = f32(a.x - b.x)
	local dy = f32(a.y - b.y)
	return f32(sqrt(f32(f32(dx * dx) + f32(dy * dy))))
end

-- angle(float x, float y), angle(PointF start, PointF end) and angle(Point start, Point end)
function PointF.angle(start: any, finish: any): number
	if type(start) == "number" then
		local x, y = start, finish
		return f32(atan2(y, x))
	elseif Class.isA(start, J.Point) then
		-- int coordinates: the differences are ints
		return f32(atan2(finish.y - start.y, finish.x - start.x))
	end
	return f32(atan2(f32(finish.y - start.y), f32(finish.x - start.x)))
end

function PointF:equals(o: any): boolean
	if rawequal(self, o) then
		return true
	end
	return Class.isA(o, PointF) and (o.x == self.x and o.y == self.y)
end

return PointF
