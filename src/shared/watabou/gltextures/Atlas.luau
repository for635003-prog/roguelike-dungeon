-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/gltextures/Atlas.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class; nothing in the original makes one. The overloads add(key, l, t, r, b) and
-- add(key, rect), grid(width), grid(width, height) and grid(left, top, width, height, cols), and
-- get(int) and get(Object) are one function each, told apart by their arguments (a number given to
-- get is an index, as Java's get(int) takes an int before get(Object)). namedFrames is a HashMap.
-- Floats are f32. Checked against the compiled original by tests/spec/atlas.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Atlas = Class.new("com.watabou.gltextures.Atlas")

function Atlas:init(tx: any)
	self.uvLeft = 0
	self.uvTop = 0
	self.uvWidth = 0
	self.uvHeight = 0
	self.cols = 0

	self.tx = tx
	tx.atlas = self

	self.namedFrames = Class.make(J.HashMap)
end

-- add(key, left, top, right, bottom) and add(key, rect)
function Atlas:add(key: any, left: any, top: number?, right: number?, bottom: number?)
	if type(left) == "number" then
		self:add(key, Atlas.uvRect(self.tx, left, top :: number, right :: number, bottom :: number))
		return
	end
	self.namedFrames:put(key, left)
end

-- grid(width), grid(width, height) and grid(left, top, width, height, cols)
function Atlas:grid(a: number, b: number?, width: number?, height: number?, cols: number?)
	if b == nil then
		self:grid(a, self.tx.height)
		return
	elseif width == nil then
		self:grid(0, 0, a, b, Jm.idiv(self.tx.width, a))
		return
	end
	local left, top = a, b :: number
	local tx = self.tx
	self.uvLeft = f32(left / tx.width)
	self.uvTop = f32(top / tx.height)
	self.uvWidth = f32((width :: number) / tx.width)
	self.uvHeight = f32((height :: number) / tx.height)
	self.cols = cols :: number
end

-- get(int index) and get(Object key)
function Atlas:get(key: any): any
	if type(key) == "number" then
		local index = key
		local x = math.fmod(index, self.cols)
		local y = Jm.idiv(index, self.cols)
		local l = f32(self.uvLeft + f32(x * self.uvWidth))
		local t = f32(self.uvTop + f32(y * self.uvHeight))
		return Class.make(J.RectF, l, t, f32(l + self.uvWidth), f32(t + self.uvHeight))
	end
	return self.namedFrames:get(key)
end

function Atlas:width(rect: any): number
	return f32(rect:width() * self.tx.width)
end

function Atlas:height(rect: any): number
	return f32(rect:height() * self.tx.height)
end

function Atlas.uvRect(tx: any, left: number, top: number, right: number, bottom: number): any
	return Class.make(
		J.RectF,
		f32(left / tx.width),
		f32(top / tx.height),
		f32(right / tx.width),
		f32(bottom / tx.height)
	)
end

return Atlas
