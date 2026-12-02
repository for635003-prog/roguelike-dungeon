-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/Point.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32
local sqrt = math.sqrt

local Point = Class.new("com.watabou.utils.Point")

-- Point(), Point(x, y), Point(Point p)
function Point:init(x: any?, y: number?)
	if type(x) == "table" then
		self.x = x.x
		self.y = x.y
	else
		self.x = x or 0
		self.y = y or 0
	end
end

-- set(x, y) and set(Point p)
function Point:set(x: any, y: number?): any
	if type(x) == "table" then
		self.x = x.x
		self.y = x.y
		return self
	end
	self.x = x
	self.y = y
	return self
end

function Point:clone(): any
	return Class.make(Point, self)
end

-- int *= float: the product is a float, truncated back to an int
function Point:scale(f: number): any
	self.x = Jm.toInt(f32(f32(self.x) * f))
	self.y = Jm.toInt(f32(f32(self.y) * f))
	return self
end

-- offset(dx, dy) and offset(Point d)
function Point:offset(dx: any, dy: number?): any
	if type(dx) == "table" then
		self.x += dx.x
		self.y += dx.y
		return self
	end
	self.x += dx
	self.y += dy
	return self
end

function Point:isZero(): boolean
	return self.x == 0 and self.y == 0
end

function Point:length(): number
	return f32(sqrt(self.x * self.x + self.y * self.y))
end

function Point.distance(a: any, b: any): number
	local dx = f32(a.x - b.x)
	local dy = f32(a.y - b.y)
	return f32(sqrt(f32(f32(dx * dx) + f32(dy * dy))))
end

function Point:equals(obj: any): boolean
	if Class.isA(obj, Point) then
		local p = obj
		return p.x == self.x and p.y == self.y
	else
		return false
	end
end

return Point
