-- java.util.ArrayList, with the Deque methods too: ArrayDeque and LinkedList are this class
-- (docs/PORTING.md §4). Indices are 0-based as in Java. `for _, x in list do` walks it in order.
-- Elements compare with == or, for objects that define it, equals (Java's contains/indexOf/remove).

local Class = require(script.Parent.Parent.Class)
local JArray = require(script.Parent.JArray)
local Sort = require(script.Parent.Sort)

local ArrayList = Class.new("java.util.ArrayList")

local function eq(a: any, b: any): boolean
	if a == b then
		return true
	end
	return type(a) == "table" and type(b) == "table" and a.equals ~= nil and a:equals(b)
end
ArrayList.eq = eq

-- Insert and remove that shift by the list's own size: elements may be nil (Java lists hold
-- nulls, and noosa's Group leaves null holes), and table.insert/remove go by #, which holes break.
local function insertAt(self: any, pos: number, x: any)
	local a = self._a
	for i = self._n, pos, -1 do
		a[i + 1] = a[i]
	end
	a[pos] = x
	self._n += 1
end

local function removeAt(self: any, pos: number): any
	local a, n = self._a, self._n
	local x = a[pos]
	for i = pos, n - 1 do
		a[i] = a[i + 1]
	end
	a[n] = nil
	self._n = n - 1
	return x
end

-- new ArrayList(), new ArrayList(capacity), new ArrayList(collection)
function ArrayList:init(from: any?)
	self._a = {}
	self._n = 0
	if type(from) == "table" then
		self:addAll(from)
	end
end

-- An ArrayList of the arguments (Arrays.asList, List.of).
function ArrayList.of(...: any): any
	local l = Class.make(ArrayList)
	local n = select("#", ...)
	for i = 1, n do
		l._a[i] = (select(i, ...))
	end
	l._n = n
	return l
end

function ArrayList:size(): number
	return self._n
end

function ArrayList:isEmpty(): boolean
	return self._n == 0
end

function ArrayList:get(i: number): any
	if i < 0 or i >= self._n then
		error(string.format("IndexOutOfBoundsException: index %d, size %d", i, self._n), 2)
	end
	return self._a[i + 1]
end

function ArrayList:set(i: number, x: any): any
	if i < 0 or i >= self._n then
		error(string.format("IndexOutOfBoundsException: index %d, size %d", i, self._n), 2)
	end
	local old = self._a[i + 1]
	self._a[i + 1] = x
	return old
end

-- add(x) appends; add(i, x) inserts at i: Java's add(E) and add(int, E) are told apart by the
-- number of arguments.
function ArrayList.add(self: any, ...: any): boolean
	local n = select("#", ...)
	if n == 1 then
		local x = ...
		self._n += 1
		self._a[self._n] = x
		return true
	end
	local i, x = ...
	if i < 0 or i > self._n then
		error(string.format("IndexOutOfBoundsException: index %d, size %d", i, self._n), 2)
	end
	insertAt(self, i + 1, x)
	return true
end

-- addAll(collection) appends; addAll(i, collection) inserts at i.
function ArrayList.addAll(self: any, a: any, b: any?): boolean
	local at, c
	if b ~= nil then
		at, c = a, b
	else
		c = a
	end
	local items = {}
	for _, x in c do
		table.insert(items, x)
	end
	if at == nil then
		for _, x in items do
			self._n += 1
			self._a[self._n] = x
		end
	else
		for k, x in items do
			insertAt(self, at + k, x)
		end
	end
	return #items > 0
end

function ArrayList:indexOf(x: any): number
	for i = 1, self._n do
		if eq(x, self._a[i]) then
			return i - 1
		end
	end
	return -1
end

function ArrayList:lastIndexOf(x: any): number
	for i = self._n, 1, -1 do
		if eq(x, self._a[i]) then
			return i - 1
		end
	end
	return -1
end

function ArrayList:contains(x: any): boolean
	return self:indexOf(x) ~= -1
end

-- remove(Object): the first element equal to x. For Java's remove(int index) use removeAt.
function ArrayList:remove(x: any): boolean
	local i = self:indexOf(x)
	if i == -1 then
		return false
	end
	removeAt(self, i + 1)
	return true
end

-- remove(int index)
function ArrayList:removeAt(i: number): any
	if i < 0 or i >= self._n then
		error(string.format("IndexOutOfBoundsException: index %d, size %d", i, self._n), 2)
	end
	return removeAt(self, i + 1)
end

function ArrayList:clear()
	table.clear(self._a)
	self._n = 0
end

function ArrayList:removeAll(c: any): boolean
	local changed = false
	local keep, kn = {}, 0
	for i = 1, self._n do
		local x = self._a[i]
		local found = false
		for _, y in c do
			if eq(x, y) then
				found = true
				break
			end
		end
		if found then
			changed = true
		else
			kn += 1
			keep[kn] = x
		end
	end
	self._a, self._n = keep, kn
	return changed
end

function ArrayList:retainAll(c: any): boolean
	local changed = false
	local keep, kn = {}, 0
	for i = 1, self._n do
		local x = self._a[i]
		local found = false
		for _, y in c do
			if eq(x, y) then
				found = true
				break
			end
		end
		if found then
			kn += 1
			keep[kn] = x
		else
			changed = true
		end
	end
	self._a, self._n = keep, kn
	return changed
end

function ArrayList:containsAll(c: any): boolean
	for _, y in c do
		if not self:contains(y) then
			return false
		end
	end
	return true
end

function ArrayList:removeIf(pred: (any) -> boolean): boolean
	local keep, kn = {}, 0
	for i = 1, self._n do
		local x = self._a[i]
		if not pred(x) then
			kn += 1
			keep[kn] = x
		end
	end
	local changed = kn ~= self._n
	self._a, self._n = keep, kn
	return changed
end

-- list.sort(comparator), stable; nil comparator is natural order.
function ArrayList:sort(cmp: ((any, any) -> number)?)
	Sort.sort(self._a, cmp, 1, self._n)
end

-- A copy of [from, to). Java's subList is a view; the original only reads them.
function ArrayList:subList(from: number, to: number): any
	local l = Class.make(ArrayList)
	for i = from + 1, to do
		l._n += 1
		l._a[l._n] = self._a[i]
	end
	return l
end

function ArrayList:clone(): any
	local l = Class.make(ArrayList)
	l._a = table.move(self._a, 1, self._n, 1, table.create(self._n))
	l._n = self._n
	return l
end

function ArrayList:toArray(): any
	return JArray.from(self._a, self._n)
end

-- The elements as a 1-based Luau list (a copy).
function ArrayList:toList(): { any }
	return table.move(self._a, 1, self._n, 1, table.create(self._n))
end

function ArrayList:equals(other: any): boolean
	if not Class.isA(other, ArrayList) or other._n ~= self._n then
		return false
	end
	for i = 1, self._n do
		if not eq(self._a[i], other._a[i]) then
			return false
		end
	end
	return true
end

-- Iterator with hasNext/next/remove.
function ArrayList:iterator(): any
	local list = self
	local i = 0 -- index of the next element, 1-based
	local last = 0
	return {
		hasNext = function(_)
			return i < list._n
		end,
		next = function(_)
			i += 1
			last = i
			return list._a[i]
		end,
		remove = function(_)
			removeAt(list, last)
			i -= 1
			last = 0
		end,
	}
end

function ArrayList:__iter()
	local a, i, n = self._a, 0, self._n
	return function()
		i += 1
		if i <= n then
			return i - 1, a[i]
		end
		return nil
	end
end

-- ---- Deque / Queue / Stack (ArrayDeque, LinkedList) ----

function ArrayList:addFirst(x: any)
	insertAt(self, 1, x)
end

function ArrayList:addLast(x: any)
	self._n += 1
	self._a[self._n] = x
end

function ArrayList:offer(x: any): boolean
	self:addLast(x)
	return true
end
ArrayList.offerLast = ArrayList.offer

function ArrayList:offerFirst(x: any): boolean
	self:addFirst(x)
	return true
end

ArrayList.push = ArrayList.addFirst

function ArrayList:peekFirst(): any
	return self._a[1]
end
ArrayList.peek = ArrayList.peekFirst

function ArrayList:peekLast(): any
	return if self._n > 0 then self._a[self._n] else nil
end

function ArrayList:pollFirst(): any
	if self._n == 0 then
		return nil
	end
	return removeAt(self, 1)
end
ArrayList.poll = ArrayList.pollFirst

function ArrayList:pollLast(): any
	if self._n == 0 then
		return nil
	end
	local x = self._a[self._n]
	self._a[self._n] = nil
	self._n -= 1
	return x
end

function ArrayList:getFirst(): any
	if self._n == 0 then
		error("NoSuchElementException", 2)
	end
	return self._a[1]
end
ArrayList.element = ArrayList.getFirst

function ArrayList:getLast(): any
	if self._n == 0 then
		error("NoSuchElementException", 2)
	end
	return self._a[self._n]
end

function ArrayList:removeFirst(): any
	if self._n == 0 then
		error("NoSuchElementException", 2)
	end
	return self:pollFirst()
end
ArrayList.pop = ArrayList.removeFirst

function ArrayList:removeLast(): any
	if self._n == 0 then
		error("NoSuchElementException", 2)
	end
	return self:pollLast()
end

function ArrayList:toString(): string
	local parts = {}
	for i = 1, self._n do
		local x = self._a[i]
		parts[i] = if type(x) == "table" and x.toString then x:toString() else tostring(x)
	end
	return "[" .. table.concat(parts, ", ") .. "]"
end

return ArrayList
