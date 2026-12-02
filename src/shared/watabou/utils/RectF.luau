-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/RectF.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A float rectangle, right and bottom exclusive; every result is rounded to float32
-- (docs/PORTING.md §5).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32
local max, min = math.max, math.min

local RectF = Class.new("com.watabou.utils.RectF")

-- RectF(), RectF(RectF rect), RectF(Rect rect), RectF(left, top, right, bottom)
function RectF:init(left: any?, top: number?, right: number?, bottom: number?)
	if type(left) == "table" then
		local rect = left
		left, top, right, bottom = rect.left, rect.top, rect.right, rect.bottom
	end
	self.left = f32(left or 0)
	self.top = f32(top or 0)
	self.right = f32(right or 0)
	self.bottom = f32(bottom or 0)
end

function RectF:width(): number
	return f32(self.right - self.left)
end

function RectF:height(): number
	return f32(self.bottom - self.top)
end

function RectF:square(): number
	return f32(self:width() * self:height())
end

-- set(left, top, right, bottom) and set(Rect rect)
function RectF:set(left: any, top: number?, right: number?, bottom: number?): any
	if type(left) == "table" then
		local rect = left
		return self:set(rect.left, rect.top, rect.right, rect.bottom)
	end
	self.left = f32(left)
	self.top = f32(top :: number)
	self.right = f32(right :: number)
	self.bottom = f32(bottom :: number)
	return self
end

function RectF:setPos(x: number, y: number): any
	return self:set(x, y, f32(x + f32(self.right - self.left)), f32(y + f32(self.bottom - self.top)))
end

function RectF:shift(x: number, y: number): any
	return self:set(f32(self.left + x), f32(self.top + y), f32(self.right + x), f32(self.bottom + y))
end

function RectF:resize(w: number, h: number): any
	return self:set(self.left, self.top, f32(self.left + w), f32(self.top + h))
end

function RectF:isEmpty(): boolean
	return self.right <= self.left or self.bottom <= self.top
end

function RectF:setEmpty(): any
	self.left, self.right, self.top, self.bottom = 0, 0, 0, 0
	return self
end

function RectF:intersect(other: any): any
	local result = Class.make(RectF)
	result.left = max(self.left, other.left)
	result.right = min(self.right, other.right)
	result.top = max(self.top, other.top)
	result.bottom = min(self.bottom, other.bottom)
	return result
end

-- union(RectF other) returns a new rect; union(x, y) and union(Point p) grow this one.
function RectF:union(x: any, y: any): any
	if type(x) == "table" then
		if Class.isA(x, J.Point) then
			local p = x
			return self:union(p.x, p.y)
		end
		local other = x
		local result = Class.make(RectF)
		result.left = min(self.left, other.left)
		result.right = max(self.right, other.right)
		result.top = min(self.top, other.top)
		result.bottom = max(self.bottom, other.bottom)
		return result
	end
	if self:isEmpty() then
		return self:set(x, y, f32(x + 1), f32(y + 1))
	else
		if x < self.left then
			self.left = f32(x)
		elseif x >= self.right then
			self.right = f32(x + 1)
		end
		if y < self.top then
			self.top = f32(y)
		elseif y >= self.bottom then
			self.bottom = f32(y + 1)
		end
		return self
	end
end

function RectF:inside(p: any): boolean
	return p.x >= self.left and p.x < self.right and p.y >= self.top and p.y < self.bottom
end

-- shrink(d) and shrink(), which is shrink(1)
function RectF:shrink(d: number?): any
	if d == nil then
		return self:shrink(1)
	end
	return Class.make(RectF, f32(self.left + d), f32(self.top + d), f32(self.right - d), f32(self.bottom - d))
end

function RectF:scale(d: number): any
	return Class.make(RectF, f32(self.left * d), f32(self.top * d), f32(self.right * d), f32(self.bottom * d))
end

return RectF
