--!native
-- java.util.HashMap and LinkedHashMap (docs/PORTING.md §4).
--
-- A HashMap iterates in Java's order: entries sit in buckets by (h ^ h >>> 16) & (capacity - 1),
-- each bucket in insertion order, the table doubling past 0.75 load or when a bucket under 64
-- slots grows past 8 entries, exactly as OpenJDK's HashMap does. That needs Java's hashCode, which
-- exists for numbers (Integer, Long, Float), strings and booleans. Other keys (objects, classes,
-- enums) hash by identity in Java, so their order there is arbitrary; here they keep insertion
-- order. A LinkedHashMap always keeps insertion order. `for k, v in map do` walks the entries.

local Class = require(script.Parent.Parent.Class)
local Jm = require(script.Parent.Jm)
local Long = require(script.Parent.Long)

local band, bxor, rshift = bit32.band, bit32.bxor, bit32.rshift
local floor = math.floor
local TWO32 = 4294967296

local HashMap = Class.new("java.util.HashMap")

-- Java's HashMap holds one null key (hashed as 0); a Luau table cannot, so it is kept as this.
local NULL = table.freeze({})
HashMap.NULL = NULL
local function inKey(k: any): any
	if k == nil then
		return NULL
	end
	return k
end
local function outKey(k: any): any
	if k == NULL then
		return nil
	end
	return k
end
HashMap.outKey = outKey

-- Java's hashCode for keys that have one, as an unsigned 32-bit value; nil for identity keys.
local f32buf = buffer.create(8)
local function javaHash(k: any): number?
	if k == NULL then
		return 0
	end
	local t = type(k)
	if t == "number" then
		if k == floor(k) then
			if k >= -2147483648 and k <= 2147483647 then
				return k % TWO32
			end
			-- Long.hashCode: (int)(v ^ (v >>> 32))
			local lo = k % TWO32
			local hi = floor(k / TWO32) % TWO32
			return bxor(lo, hi)
		end
		-- Float.hashCode: floatToIntBits
		buffer.writef32(f32buf, 0, k)
		return buffer.readu32(f32buf, 0)
	elseif t == "string" then
		return Jm.hashString(k) % TWO32
	elseif t == "boolean" then
		return if k then 1231 else 1237
	elseif Long.isBox(k) then
		-- interned, so equal values are the same key; Long.hashCode orders them
		return Long.hashCode(k)
	end
	return nil
end
HashMap.javaHash = javaHash

local function spread(h: number): number
	return bxor(h, rshift(h, 16))
end

-- the next power of two at or above c
local function tableSizeFor(c: number): number
	local n = 1
	while n < c do
		n *= 2
	end
	return n
end

-- new HashMap(), new HashMap(initialCapacity), new HashMap(map)
function HashMap:init(arg: any?)
	self._size = 0
	self._cap = 0 -- 0: no table yet
	self._thr = 0 -- before the table exists: the initial capacity, or 0 for the default
	self._buckets = nil -- [0..cap-1] -> { node } (hashable keys)
	self._direct = {} -- key -> node (identity keys, and every key of a linked map)
	self._head = nil -- insertion-order list of every node
	self._tail = nil
	self._hashed = nil -- true once the first key decided it: Java's order applies
	if type(arg) == "number" then
		self._thr = tableSizeFor(math.max(arg, 1))
	elseif type(arg) == "table" then
		self:putAll(arg)
	end
end

local function resize(self: any)
	local oldCap = self._cap
	local newCap, newThr
	if oldCap > 0 then
		newCap = oldCap * 2
		newThr = if oldCap >= 16 then self._thr * 2 else 0
	elseif self._thr > 0 then
		newCap = self._thr
		newThr = 0
	else
		newCap, newThr = 16, 12
	end
	if newThr == 0 then
		newThr = floor(newCap * 0.75)
	end
	local buckets = {}
	local old = self._buckets
	if old then
		for j = 0, oldCap - 1 do
			local b = old[j]
			if b then
				for _, node in b do
					local idx = band(node.h, newCap - 1)
					local nb = buckets[idx]
					if nb then
						table.insert(nb, node)
					else
						buckets[idx] = { node }
					end
				end
			end
		end
	end
	self._buckets = buckets
	self._cap = newCap
	self._thr = newThr
end

local function link(self: any, node: any)
	local tail = self._tail
	node.before = tail
	if tail then
		tail.after = node
	else
		self._head = node
	end
	self._tail = node
end

local function unlink(self: any, node: any)
	local b, a = node.before, node.after
	if b then
		b.after = a
	else
		self._head = a
	end
	if a then
		a.before = b
	else
		self._tail = b
	end
	node.before, node.after = nil, nil
end

local function findNode(self: any, k: any): any
	if self._hashed then
		local h = javaHash(k)
		if h == nil then
			return self._direct[k]
		end
		local buckets = self._buckets
		if not buckets then
			return nil
		end
		local b = buckets[band(spread(h), self._cap - 1)]
		if b then
			for _, node in b do
				if node.k == k then
					return node
				end
			end
		end
		return nil
	end
	if k == nil then
		return nil
	end
	return self._direct[k]
end

function HashMap:put(k: any, v: any): any
	k = inKey(k)
	if self._hashed == nil then
		self._hashed = not self._linked and javaHash(k) ~= nil
	end
	local h = if self._hashed then javaHash(k) else nil
	if h == nil then
		-- identity key (or a linked map): insertion order
		local node = self._direct[k]
		if node then
			local old = node.v
			node.v = v
			return old
		end
		node = { k = k, v = v }
		self._direct[k] = node
		link(self, node)
		self._size += 1
		return nil
	end
	local hs = spread(h)
	if self._cap == 0 then
		resize(self)
	end
	local idx = band(hs, self._cap - 1)
	local b = self._buckets[idx]
	if b then
		for _, node in b do
			if node.k == k then
				local old = node.v
				node.v = v
				return old
			end
		end
		local node = { k = k, v = v, h = hs }
		local before = #b
		table.insert(b, node)
		link(self, node)
		-- a long bucket: Java treeifies, which below 64 slots means a resize
		if before >= 8 and self._cap < 64 then
			resize(self)
		end
	else
		local node = { k = k, v = v, h = hs }
		self._buckets[idx] = { node }
		link(self, node)
	end
	self._size += 1
	if self._size > self._thr then
		resize(self)
	end
	return nil
end

function HashMap:get(k: any): any
	local node = findNode(self, inKey(k))
	return if node then node.v else nil
end

function HashMap:getOrDefault(k: any, default: any): any
	local node = findNode(self, inKey(k))
	return if node then node.v else default
end

function HashMap:containsKey(k: any): boolean
	return findNode(self, inKey(k)) ~= nil
end

-- Java's containsValue compares with value.equals(v): a Point finds a Door at the same cell
-- (CavesPainter.decorate)
function HashMap:containsValue(v: any): boolean
	local node = self._head
	local byEquals = Class.of(v) ~= nil and v.equals ~= nil
	while node do
		if node.v == v or (byEquals and type(node.v) == "table" and v:equals(node.v)) then
			return true
		end
		node = node.after
	end
	return false
end

function HashMap:remove(k: any): any
	k = inKey(k)
	local node = findNode(self, k)
	if not node then
		return nil
	end
	if node.h then
		local b = self._buckets[band(node.h, self._cap - 1)]
		local i = table.find(b, node)
		table.remove(b, i)
		if #b == 0 then
			self._buckets[band(node.h, self._cap - 1)] = nil
		end
	else
		self._direct[k] = nil
	end
	unlink(self, node)
	self._size -= 1
	return node.v
end

function HashMap:size(): number
	return self._size
end

function HashMap:isEmpty(): boolean
	return self._size == 0
end

-- clear() keeps the table's capacity, as Java's does.
function HashMap:clear()
	if self._buckets then
		table.clear(self._buckets)
	end
	table.clear(self._direct)
	self._head, self._tail = nil, nil
	self._size = 0
end

-- The nodes in iteration order, as a 1-based list.
function HashMap:_nodes(): { any }
	local out = table.create(self._size)
	if self._hashed and self._buckets then
		for j = 0, self._cap - 1 do
			local b = self._buckets[j]
			if b then
				for _, node in b do
					table.insert(out, node)
				end
			end
		end
		-- identity keys that slipped into a hashed map go last, in insertion order
		if #out < self._size then
			local node = self._head
			while node do
				if not node.h then
					table.insert(out, node)
				end
				node = node.after
			end
		end
	else
		local node = self._head
		while node do
			table.insert(out, node)
			node = node.after
		end
	end
	return out
end

-- putAll(map): Java sizes the table for the incoming entries first.
function HashMap:putAll(m: any)
	local s = if type(m.size) == "function" then m:size() else 0
	if s > 0 then
		if self._cap == 0 then
			local t = floor(s / 0.75 + 1)
			if t > self._thr then
				self._thr = tableSizeFor(t)
			end
		else
			while s > self._thr do
				resize(self)
			end
		end
	end
	for k, v in m do
		self:put(k, v)
	end
end

local function nodeList(self: any)
	return HashMap._nodes(self)
end

-- keySet(), values(), entrySet(): snapshots in iteration order (Java's are live views; the
-- original only reads them).
function HashMap:keySet(): any
	local ArrayList = require(script.Parent.ArrayList)
	local l = Class.make(ArrayList)
	for _, node in nodeList(self) do
		l:add(outKey(node.k))
	end
	return l
end

function HashMap:values(): any
	local ArrayList = require(script.Parent.ArrayList)
	local l = Class.make(ArrayList)
	for _, node in nodeList(self) do
		l:add(node.v)
	end
	return l
end

local Entry = {}
Entry.__index = Entry
function Entry:getKey()
	return outKey(self.k)
end
function Entry:getValue()
	return self.v
end
function Entry:setValue(v)
	local old = self.v
	self.v = v
	return old
end

function HashMap:entrySet(): any
	local ArrayList = require(script.Parent.ArrayList)
	local l = Class.make(ArrayList)
	for _, node in nodeList(self) do
		l:add(setmetatable(node, Entry))
	end
	return l
end

-- An iterator over the keys with hasNext/next/remove (map.keySet().iterator()).
function HashMap:keyIterator(): any
	local map = self
	local nodes = nodeList(self)
	local i, last = 0, nil
	return {
		hasNext = function(_)
			return i < #nodes
		end,
		next = function(_)
			i += 1
			last = nodes[i]
			return outKey(last.k)
		end,
		remove = function(_)
			map:remove(outKey(last.k))
		end,
	}
end

function HashMap:__iter()
	local nodes = nodeList(self)
	local i = 0
	return function()
		i += 1
		local node = nodes[i]
		if node then
			-- a null key comes out as nil, which would end a for loop: it is the only key that
			-- iterates as the NULL marker (compare with HashMap.NULL, or use keySet/entrySet)
			return node.k, node.v
		end
		return nil
	end
end

function HashMap:clone(): any
	local m = Class.make(Class.of(self) :: any)
	m:putAll(self)
	return m
end

-- LinkedHashMap: insertion order whatever the keys.
local LinkedHashMap = Class.new("java.util.LinkedHashMap", HashMap)
LinkedHashMap._linked = true
HashMap.Linked = LinkedHashMap

return HashMap
