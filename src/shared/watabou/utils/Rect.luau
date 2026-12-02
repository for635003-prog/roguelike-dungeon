-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/Rect.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- An int rectangle, right and bottom exclusive. Rooms extend it, and center() draws from Random,
-- so it is part of the level-generation stream.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local max, min, fmod = math.max, math.min, math.fmod

local Rect = Class.new("com.watabou.utils.Rect")

-- Rect(), Rect(Rect rect), Rect(left, top, right, bottom)
function Rect:init(left: any?, top: number?, right: number?, bottom: number?)
	if type(left) == "table" then
		local rect = left
		left, top, right, bottom = rect.left, rect.top, rect.right, rect.bottom
	end
	self.left = left or 0
	self.top = top or 0
	self.right = right or 0
	self.bottom = bottom or 0
end

function Rect:width(): number
	return self.right - self.left
end

function Rect:height(): number
	return self.bottom - self.top
end

function Rect:square(): number
	return self:width() * self:height()
end

-- set(left, top, right, bottom) and set(Rect rect)
function Rect:set(left: any, top: number?, right: number?, bottom: number?): any
	if type(left) == "table" then
		local rect = left
		return self:set(rect.left, rect.top, rect.right, rect.bottom)
	end
	self.left = left
	self.top = top
	self.right = right
	self.bottom = bottom
	return self
end

function Rect:setPos(x: number, y: number): any
	return self:set(x, y, x + (self.right - self.left), y + (self.bottom - self.top))
end

function Rect:shift(x: number, y: number): any
	return self:set(self.left + x, self.top + y, self.right + x, self.bottom + y)
end

function Rect:resize(w: number, h: number): any
	return self:set(self.left, self.top, self.left + w, self.top + h)
end

function Rect:isEmpty(): boolean
	return self.right <= self.left or self.bottom <= self.top
end

function Rect:setEmpty(): any
	self.left, self.right, self.top, self.bottom = 0, 0, 0, 0
	return self
end

function Rect:intersect(other: any): any
	local result = Class.make(Rect)
	result.left = max(self.left, other.left)
	result.right = min(self.right, other.right)
	result.top = max(self.top, other.top)
	result.bottom = min(self.bottom, other.bottom)
	return result
end

-- union(Rect other) returns a new rect; union(x, y) and union(Point p) grow this one to hold the
-- cell.
function Rect:union(x: any, y: any): any
	if type(x) == "table" then
		if Class.isA(x, J.Point) then
			local p = x
			return self:union(p.x, p.y)
		end
		local other = x
		local result = Class.make(Rect)
		result.left = min(self.left, other.left)
		result.right = max(self.right, other.right)
		result.top = min(self.top, other.top)
		result.bottom = max(self.bottom, other.bottom)
		return result
	end
	if self:isEmpty() then
		return self:set(x, y, x + 1, y + 1)
	else
		if x < self.left then
			self.left = x
		elseif x >= self.right then
			self.right = x + 1
		end
		if y < self.top then
			self.top = y
		elseif y >= self.bottom then
			self.bottom = y + 1
		end
		return self
	end
end

function Rect:inside(p: any): boolean
	return p.x >= self.left and p.x < self.right and p.y >= self.top and p.y < self.bottom
end

-- Draws Random.Int(2) for an even width, then for an even height, in that order.
function Rect:center(): any
	local Random = J.Random
	local x = Jm.idiv(self.left + self.right, 2) + (if fmod(self.right - self.left, 2) == 0 then Random.Int(2) else 0)
	local y = Jm.idiv(self.top + self.bottom, 2) + (if fmod(self.bottom - self.top, 2) == 0 then Random.Int(2) else 0)
	return Class.make(J.Point, x, y)
end

-- shrink(d) and shrink(), which is shrink(1)
function Rect:shrink(d: number?): any
	if d == nil then
		return self:shrink(1)
	end
	return Class.make(Rect, self.left + d, self.top + d, self.right - d, self.bottom - d)
end

function Rect:scale(d: number): any
	return Class.make(Rect, self.left * d, self.top * d, self.right * d, self.bottom * d)
end

-- Every cell from (left, top) to (right, bottom), both inclusive, column by column.
function Rect:getPoints(): any
	local Point = J.Point
	local points = Class.make(J.ArrayList)
	for i = self.left, self.right do
		for j = self.top, self.bottom do
			points:add(Class.make(Point, i, j))
		end
	end
	return points
end

return Rect
