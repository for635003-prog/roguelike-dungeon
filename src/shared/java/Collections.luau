-- java.util.Collections and java.util.Arrays statics the original uses (docs/PORTING.md §4).
-- Collections.shuffle(list) with no Random is shuffle below: it draws from Collections' own static
-- generator, never from the SPD generators. watabou's Random.shuffle(List) passes the generator
-- on top of the stack and is Random.shuffleList.

local Class = require(script.Parent.Parent.Class)
local ArrayList = require(script.Parent.ArrayList)
local JArray = require(script.Parent.JArray)
local Sort = require(script.Parent.Sort)
local Random = require(script.Parent.Parent.watabou.utils.Random)

local Collections = {}

-- sort(list) and sort(list, comparator): stable
function Collections.sort(list: any, cmp: ((any, any) -> number)?)
	list:sort(cmp)
end

function Collections.reverse(list: any)
	local a, n = list._a, list._n
	for i = 1, n // 2 do
		a[i], a[n + 1 - i] = a[n + 1 - i], a[i]
	end
end

function Collections.swap(list: any, i: number, j: number)
	local a = list._a
	a[i + 1], a[j + 1] = a[j + 1], a[i + 1]
end

-- Collections' private static Random r: made unseeded on the first shuffle(list), as Java's is.
-- An oracle that needs it fixed seeds Java's with reflection; a spec sets this field to the same
-- generator (docs/PORTING.md section 8).
Collections.r = nil :: any

-- shuffle(list): shuffle(list, r), from the end, swapping i-1 with r.nextInt(i)
function Collections.shuffle(list: any)
	local rnd = Collections.r
	if rnd == nil then
		rnd = Random.JRandom.unseeded()
		Collections.r = rnd
	end
	local a = list._a
	for i = list._n, 2, -1 do
		local j = rnd:nextInt(i) + 1
		a[i], a[j] = a[j], a[i]
	end
end

-- max(c) / max(c, comparator): the first greatest, as Java's
function Collections.max(c: any, cmp: ((any, any) -> number)?): any
	local f = cmp or Sort.natural
	local best, first = nil, true
	for _, x in c do
		if first or f(x, best) > 0 then
			best, first = x, false
		end
	end
	if first then
		error("NoSuchElementException", 2)
	end
	return best
end

function Collections.min(c: any, cmp: ((any, any) -> number)?): any
	local f = cmp or Sort.natural
	local best, first = nil, true
	for _, x in c do
		if first or f(x, best) < 0 then
			best, first = x, false
		end
	end
	if first then
		error("NoSuchElementException", 2)
	end
	return best
end

-- addAll(c, elements...)
function Collections.addAll(c: any, ...: any): boolean
	local changed = false
	for i = 1, select("#", ...) do
		if c:add((select(i, ...))) then
			changed = true
		end
	end
	return changed
end

function Collections.frequency(c: any, x: any): number
	local n = 0
	for _, y in c do
		if ArrayList.eq(x, y) then
			n += 1
		end
	end
	return n
end

function Collections.emptyList(): any
	return Class.make(ArrayList)
end

function Collections.singletonList(x: any): any
	return ArrayList.of(x)
end

function Collections.nCopies(n: number, x: any): any
	local l = Class.make(ArrayList)
	for _ = 1, n do
		l:add(x)
	end
	return l
end

-- unmodifiable views are the collection itself: the original never writes through them
function Collections.unmodifiableList(l: any): any
	return l
end
Collections.unmodifiableSet = Collections.unmodifiableList
Collections.unmodifiableMap = Collections.unmodifiableList
Collections.unmodifiableCollection = Collections.unmodifiableList

-- ---- java.util.Arrays ----

local Arrays = {}
Collections.Arrays = Arrays

-- asList(a, b, c) or asList(array)
function Arrays.asList(...: any): any
	local first = ...
	if select("#", ...) == 1 and JArray.isArray(first) then
		return Class.make(ArrayList, first)
	end
	return ArrayList.of(...)
end

Arrays.fill = JArray.fill
Arrays.copyOf = JArray.copyOf
Arrays.copyOfRange = JArray.copyOfRange

-- sort(array), sort(array, comparator), sort(array, from, to): stable
function Arrays.sort(a: any, x: any?, y: any?)
	local from, to, cmp = 0, a.length, nil
	if type(x) == "number" then
		from, to = x, y :: number
	else
		cmp = x
	end
	local list = {}
	for i = from, to - 1 do
		table.insert(list, a[i])
	end
	Sort.sort(list, cmp)
	for i = from, to - 1 do
		a[i] = list[i - from + 1]
	end
end

function Arrays.equals(a: any, b: any): boolean
	if a == b then
		return true
	end
	if a == nil or b == nil or a.length ~= b.length then
		return false
	end
	for i = 0, a.length - 1 do
		if not ArrayList.eq(a[i], b[i]) then
			return false
		end
	end
	return true
end

function Arrays.toString(a: any): string
	if a == nil then
		return "null"
	end
	local parts = {}
	for i = 0, a.length - 1 do
		local v = a[i]
		parts[i + 1] = if type(v) == "table" and v.toString then v:toString() else tostring(v)
	end
	return "[" .. table.concat(parts, ", ") .. "]"
end

return Collections
