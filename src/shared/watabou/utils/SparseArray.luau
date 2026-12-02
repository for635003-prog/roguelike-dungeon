--!native
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/SparseArray.java (v4.0.3), together with the libGDX
-- 1.14.2 IntMap it extends (Apache-2.0), whose iteration order the original depends on: key 0 kept
-- apart and walked first, then open addressing with Fibonacci hashing and linear probing, load
-- factor 0.8 from 51 entries, removal by backward shift.
-- GPL-3.0-or-later: see LICENSE.

local Class = require(script.Parent.Parent.Parent.Class)
local Long = require(script.Parent.Parent.Parent.java.Long)
local JArray = require(script.Parent.Parent.Parent.java.JArray)

local floor = math.floor
local CHI, CLO = 0x9E3779B9, 0x7F4A7C15

local SparseArray = Class.new("com.watabou.utils.SparseArray")

local function nextPowerOfTwo(v: number): number
	local n = 1
	while n < v do
		n *= 2
	end
	return n
end

local function tableSize(capacity: number, loadFactor: number): number
	return nextPowerOfTwo(math.max(2, math.ceil(capacity / loadFactor)))
end

-- new SparseArray() is IntMap(51, 0.8f)
function SparseArray:init(initialCapacity: number?)
	self._lf = 0.8
	self.size = 0
	self._zero = nil
	self._hasZero = false
	self:_alloc(tableSize(initialCapacity or 51, 0.8))
end

function SparseArray:_alloc(n: number)
	self._cap = n
	self._mask = n - 1
	self._bits = math.log(n, 2) // 1
	self._thr = floor(n * self._lf)
	self._keys = table.create(n, 0) -- [1..n] holds slot 0..n-1
	self._vals = table.create(n, false)
end

-- (int)(key * 0x9E3779B97F4A7C15L >>> shift): the top `bits` bits of the 64-bit product
function SparseArray:_place(key: number): number
	local hi, lo = Long.fromNumber(key)
	hi, lo = Long.mul(hi, lo, CHI, CLO)
	local _, r = Long.ushr(hi, lo, 64 - self._bits)
	return r
end

-- slot (0-based) of key, or -(slot + 1) of the free slot where it would go
function SparseArray:_locate(key: number): number
	local keys, mask = self._keys, self._mask
	local i = self:_place(key)
	while true do
		local other = keys[i + 1]
		if other == 0 then
			return -(i + 1)
		elseif other == key then
			return i
		end
		i = bit32.band(i + 1, mask)
	end
end

function SparseArray:_resize(newSize: number)
	local oldKeys, oldVals, oldCap = self._keys, self._vals, self._cap
	self:_alloc(newSize)
	if self.size > 0 then
		local keys, vals, mask = self._keys, self._vals, self._mask
		for i = 1, oldCap do
			local key = oldKeys[i]
			if key ~= 0 then
				local j = self:_place(key)
				while keys[j + 1] ~= 0 do
					j = bit32.band(j + 1, mask)
				end
				keys[j + 1] = key
				vals[j + 1] = oldVals[i]
			end
		end
	end
end

function SparseArray:put(key: number, value: any): any
	if key == 0 then
		local old = self._zero
		self._zero = value
		if not self._hasZero then
			self._hasZero = true
			self.size += 1
		end
		return old
	end
	local i = self:_locate(key)
	if i >= 0 then
		local old = self._vals[i + 1]
		self._vals[i + 1] = value
		return if old == false then nil else old
	end
	i = -(i + 1)
	self._keys[i + 1] = key
	self._vals[i + 1] = value
	self.size += 1
	if self.size >= self._thr then
		self:_resize(self._cap * 2)
	end
	return nil
end

-- get(key) and get(key, defaultValue)
function SparseArray:get(key: number, default: any?): any
	if key == 0 then
		return if self._hasZero then self._zero else default
	end
	local i = self:_locate(key)
	if i >= 0 then
		local v = self._vals[i + 1]
		if v == false then
			return nil
		end
		return v
	end
	return default
end

function SparseArray:containsKey(key: number): boolean
	if key == 0 then
		return self._hasZero
	end
	return self:_locate(key) >= 0
end

function SparseArray:remove(key: number): any
	if key == 0 then
		if not self._hasZero then
			return nil
		end
		self._hasZero = false
		local old = self._zero
		self._zero = nil
		self.size -= 1
		return old
	end
	local i = self:_locate(key)
	if i < 0 then
		return nil
	end
	local keys, vals, mask = self._keys, self._vals, self._mask
	local old = vals[i + 1]
	local nxt = bit32.band(i + 1, mask)
	while true do
		local k = keys[nxt + 1]
		if k == 0 then
			break
		end
		local placement = self:_place(k)
		if bit32.band(nxt - placement, mask) > bit32.band(i - placement, mask) then
			keys[i + 1] = k
			vals[i + 1] = vals[nxt + 1]
			i = nxt
		end
		nxt = bit32.band(nxt + 1, mask)
	end
	keys[i + 1] = 0
	vals[i + 1] = false
	self.size -= 1
	return if old == false then nil else old
end

function SparseArray:isEmpty(): boolean
	return self.size == 0
end

function SparseArray:notEmpty(): boolean
	return self.size > 0
end

function SparseArray:clear()
	if self.size == 0 then
		return
	end
	self.size = 0
	table.clear(self._keys)
	table.clear(self._vals)
	for i = 1, self._cap do
		self._keys[i] = 0
		self._vals[i] = false
	end
	self._zero = nil
	self._hasZero = false
end

-- Keys and values in IntMap's iteration order, as two 1-based lists.
function SparseArray:_entries(): ({ number }, { any })
	local ks, vs = {}, {}
	if self._hasZero then
		table.insert(ks, 0)
		table.insert(vs, self._zero)
	end
	local keys, vals = self._keys, self._vals
	for i = 1, self._cap do
		local k = keys[i]
		if k ~= 0 then
			table.insert(ks, k)
			local v = vals[i]
			table.insert(vs, if v == false then nil else v)
		end
	end
	return ks, vs
end

-- keyArray(): int[] of the keys
function SparseArray:keyArray(): any
	local ks = self:_entries()
	return JArray.from(ks)
end

-- valueList(): List of the values
function SparseArray:valueList(): any
	local ArrayList = require(script.Parent.Parent.Parent.java.ArrayList)
	local _, vs = self:_entries()
	local l = Class.make(ArrayList)
	for i = 1, #vs do
		l:add(vs[i])
	end
	return l
end

-- `for key, value in sparse do`: IntMap's entries() order.
function SparseArray:__iter()
	local ks, vs = self:_entries()
	local i = 0
	return function()
		i += 1
		if i <= #ks then
			return ks[i], vs[i]
		end
		return nil
	end
end

return SparseArray
