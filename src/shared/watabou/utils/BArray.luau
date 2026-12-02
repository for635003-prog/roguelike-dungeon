--!native
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/BArray.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Operations over boolean[] (and int[] terrain maps), as 0-based JArrays. `and`, `or` and `not`
-- are Luau keywords, so those three are and_, or_ and not_ (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local BArray = Class.new("com.watabou.utils.BArray")

local falseArray: any = nil

--This is MUCH faster than making a new boolean[] or using Arrays.fill;
function BArray.setFalse(toBeFalse: any)
	if falseArray == nil or falseArray.length < toBeFalse.length then
		falseArray = JArray.new(toBeFalse.length, false)
	end

	-- System.arraycopy(falseArray, 0, toBeFalse, 0, toBeFalse.length): table.move copies a JArray's
	-- [0] as well
	table.move(falseArray, 0 :: number, toBeFalse.length - 1, 0 :: number, toBeFalse)
end

-- and(boolean[] a, boolean[] b, boolean[] result)
function BArray.and_(a: any, b: any, result: any): any
	local length = a.length

	if result == nil then
		result = JArray.new(length, false)
	end

	for i = 0, length - 1 do
		result[i] = a[i] and b[i]
	end

	return result
end

-- or(a, b, result) and or(a, b, offset, length, result)
function BArray.or_(a: any, b: any, offset: any?, length: number?, result: any): any
	if type(offset) ~= "number" then
		return BArray.or_(a, b, 0, a.length, offset)
	end

	if result == nil then
		result = JArray.new(length, false)
	end

	for i = offset, offset + (length :: number) - 1 do
		result[i] = a[i] or b[i]
	end

	return result
end

-- not(boolean[] a, boolean[] result)
function BArray.not_(a: any, result: any): any
	local length = a.length

	if result == nil then
		result = JArray.new(length, false)
	end

	for i = 0, length - 1 do
		result[i] = not a[i]
	end

	return result
end

function BArray.is(a: any, result: any, v1: number): any
	local length = a.length

	if result == nil then
		result = JArray.new(length, false)
	end

	for i = 0, length - 1 do
		result[i] = a[i] == v1
	end

	return result
end

-- int... v: the values as arguments, or as one int array
local function varargs(...: any): any
	local first = ...
	if select("#", ...) == 1 and JArray.isArray(first) then
		return first
	end
	return JArray.of(...)
end

function BArray.isOneOf(a: any, result: any, ...: number): any
	local v = varargs(...)
	local length = a.length
	local nv = v.length

	if result == nil then
		result = JArray.new(length, false)
	end

	for i = 0, length - 1 do
		result[i] = false
		for j = 0, nv - 1 do
			if a[i] == v[j] then
				result[i] = true
				break
			end
		end
	end

	return result
end

function BArray.isNot(a: any, result: any, v1: number): any
	local length = a.length

	if result == nil then
		result = JArray.new(length, false)
	end

	for i = 0, length - 1 do
		result[i] = a[i] ~= v1
	end

	return result
end

function BArray.isNotOneOf(a: any, result: any, ...: number): any
	local v = varargs(...)
	local length = a.length
	local nv = v.length

	if result == nil then
		result = JArray.new(length, false)
	end

	for i = 0, length - 1 do
		result[i] = true
		for j = 0, nv - 1 do
			if a[i] == v[j] then
				result[i] = false
				break
			end
		end
	end

	return result
end

return BArray
