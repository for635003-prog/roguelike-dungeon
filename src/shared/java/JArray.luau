-- Java arrays (docs/PORTING.md §4): 0-based tables with a `length` field, so `a[i]`, `a.length`
-- and `a[i] = v` port unchanged. `for _, x in a do` walks a[0]..a[length-1] in order, nils
-- included, as Java's for-each does.

local JArray = {}

local mt = {}
mt.__index = nil
mt.__iter = function(a)
	local i, n = -1, a.length
	return function()
		i += 1
		if i < n then
			return i, a[i]
		end
		return nil
	end
end
JArray.mt = mt

-- new T[n] filled with `fill` (Java's defaults are 0, false and null: pass them).
function JArray.new(n: number, fill: any?): any
	-- table.create puts cells 1..n-1 in the array part from the start (fast reads and block copies)
	local a: any
	if fill ~= nil then
		a = table.create(n, fill)
		a[n] = nil
		if n > 0 then
			a[0] = fill
		end
	else
		a = table.create(n)
	end
	a.length = n
	return setmetatable(a, mt)
end

-- new T[w][h]: an array of arrays.
function JArray.new2(w: number, h: number, fill: any?): any
	local a = JArray.new(w)
	for i = 0, w - 1 do
		a[i] = JArray.new(h, fill)
	end
	return a
end

-- An array literal: new int[]{1, 2, 3}.
function JArray.of(...: any): any
	local n = select("#", ...)
	local a: any = { length = n }
	for i = 1, n do
		a[i - 1] = (select(i, ...))
	end
	return setmetatable(a, mt)
end

-- An array from a 1-based Luau list.
function JArray.from(list: { any }, n: number?): any
	local len = n or #list
	local a: any = { length = len }
	for i = 1, len do
		a[i - 1] = list[i]
	end
	return setmetatable(a, mt)
end

function JArray.isArray(x: any): boolean
	return type(x) == "table" and getmetatable(x) == mt
end

-- a.clone()
function JArray.clone(a: any): any
	local n = a.length
	-- cells 1..n-1 sit in the table's array part: one table.move copies them in a block, which is
	-- about 20x faster than a loop over 0..n-1 for map-sized arrays; cell 0 goes on its own
	local b: any = table.move(a, 1, n - 1, 1, table.create(n))
	b[0] = a[0]
	b.length = n
	return setmetatable(b, mt)
end

-- System.arraycopy(src, srcPos, dst, dstPos, n), overlap-safe.
function JArray.copy(src: any, srcPos: number, dst: any, dstPos: number, n: number)
	if n <= 0 then
		return
	end
	if srcPos >= 1 and dstPos >= 1 then
		-- table.move copies overlapping ranges correctly, and fast in the array part
		table.move(src, srcPos, srcPos + n - 1, dstPos, dst)
		return
	end
	if src == dst and srcPos < dstPos then
		for i = n - 1, 0, -1 do
			dst[dstPos + i] = src[srcPos + i]
		end
	else
		for i = 0, n - 1 do
			dst[dstPos + i] = src[srcPos + i]
		end
	end
end

-- Arrays.fill(a, v) and Arrays.fill(a, from, to, v)
function JArray.fill(a: any, v: any, from: number?, to: number?)
	for i = from or 0, (to or a.length) - 1 do
		a[i] = v
	end
end

-- Arrays.copyOf(a, n)
function JArray.copyOf(a: any, n: number, fill: any?): any
	local b = JArray.new(n, fill)
	for i = 0, math.min(n, a.length) - 1 do
		b[i] = a[i]
	end
	return b
end

-- Arrays.copyOfRange(a, from, to)
function JArray.copyOfRange(a: any, from: number, to: number): any
	local b = JArray.new(to - from)
	for i = from, to - 1 do
		b[i - from] = a[i]
	end
	return b
end

-- The elements as a 1-based Luau list.
function JArray.toList(a: any): { any }
	local out = table.create(a.length)
	for i = 0, a.length - 1 do
		out[i + 1] = a[i]
	end
	return out
end

return JArray
