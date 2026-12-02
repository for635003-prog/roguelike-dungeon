-- java.util.HashSet and LinkedHashSet: the keys of a HashMap / LinkedHashMap, so they iterate in
-- the same order Java's do (see HashMap.luau). `for _, x in set do` walks the elements.

local Class = require(script.Parent.Parent.Class)
local HashMap = require(script.Parent.HashMap)
local JArray = require(script.Parent.JArray)

local floor = math.floor

local HashSet = Class.new("java.util.HashSet")

-- new HashSet(), new HashSet(initialCapacity), new HashSet(collection)
function HashSet:init(arg: any?)
	local mapClass = if self._linked then HashMap.Linked else HashMap
	if type(arg) == "table" then
		local n = 0
		if type(arg.size) == "function" then
			n = arg:size()
		elseif arg.length then
			n = arg.length
		end
		self._m = Class.make(mapClass, math.max(floor(n / 0.75) + 1, 16))
		self:addAll(arg)
	else
		self._m = Class.make(mapClass, arg)
	end
end

function HashSet.of(...: any): any
	local s = Class.make(HashSet)
	for i = 1, select("#", ...) do
		s:add((select(i, ...)))
	end
	return s
end

function HashSet:add(x: any): boolean
	if self._m:containsKey(x) then
		return false
	end
	self._m:put(x, true)
	return true
end

function HashSet:addAll(c: any): boolean
	local changed = false
	for _, x in c do
		if self:add(x) then
			changed = true
		end
	end
	return changed
end

function HashSet:remove(x: any): boolean
	if not self._m:containsKey(x) then
		return false
	end
	self._m:remove(x)
	return true
end

function HashSet:removeAll(c: any): boolean
	local changed = false
	for _, x in c do
		if self:remove(x) then
			changed = true
		end
	end
	return changed
end

function HashSet:retainAll(c: any): boolean
	local keep = {}
	for _, x in c do
		keep[x] = true
	end
	local changed = false
	for _, x in self:toList() do
		if not keep[x] then
			self._m:remove(x)
			changed = true
		end
	end
	return changed
end

function HashSet:removeIf(pred: (any) -> boolean): boolean
	local changed = false
	for _, x in self:toList() do
		if pred(x) then
			self._m:remove(x)
			changed = true
		end
	end
	return changed
end

function HashSet:contains(x: any): boolean
	return self._m:containsKey(x)
end

function HashSet:containsAll(c: any): boolean
	for _, x in c do
		if not self._m:containsKey(x) then
			return false
		end
	end
	return true
end

function HashSet:size(): number
	return self._m:size()
end

function HashSet:isEmpty(): boolean
	return self._m:size() == 0
end

function HashSet:clear()
	self._m:clear()
end

-- The elements in iteration order as a 1-based Luau list (a null element is a nil hole; the
-- count is the second result).
function HashSet:toList(): ({ any }, number)
	local out = {}
	local n = 0
	local outKey = HashMap.outKey
	for _, node in self._m:_nodes() do
		n += 1
		out[n] = outKey(node.k)
	end
	return out, n
end

function HashSet:toArray(): any
	local items, n = self:toList()
	return JArray.from(items, n)
end

function HashSet:clone(): any
	local s = Class.make(Class.of(self) :: any)
	s._m = self._m:clone()
	return s
end

function HashSet:iterator(): any
	return self._m:keyIterator()
end

function HashSet:__iter()
	local items, n = self:toList()
	local i = 0
	return function()
		i += 1
		if i <= n then
			return i - 1, items[i]
		end
		return nil
	end
end

local LinkedHashSet = Class.new("java.util.LinkedHashSet", HashSet)
LinkedHashSet._linked = true
HashSet.Linked = LinkedHashSet

return HashSet
