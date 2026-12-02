-- JArray.clone and copy against the plain loops they replaced (2304 cells, a 48x48 map):
--   lune run tests/bench/jarray
local L = require("../lib/load")
local JArray = L.shared("java/JArray")
local n = 2304
local a = JArray.new(n, 0)
for i = 0, n - 1 do
	a[i] = i
end
local function time(label, f)
	local t = os.clock()
	for _ = 1, 2000 do
		f()
	end
	print(string.format("%-12s %.2f us", label, (os.clock() - t) / 2000 * 1e6))
end
time("loop clone", function()
	local b = { length = n }
	for i = 0, n - 1 do
		b[i] = a[i]
	end
end)
time("clone", function()
	JArray.clone(a)
end)
local dst = JArray.new(n, 0)
time("copy 1..", function()
	JArray.copy(a, 1, dst, 1, n - 1)
end)
local b = JArray.clone(a)
for i = 0, n - 1 do
	assert(b[i] == i, "clone keeps every cell")
end
assert(b.length == n and b[n] == nil, "clone length")
local c = JArray.new(n, 0)
JArray.copy(a, 0, c, 0, n)
for i = 0, n - 1 do
	assert(c[i] == i, "copy from 0 keeps every cell")
end
local e = JArray.new(5, false)
assert(e[0] == false and e[4] == false and e[5] == nil and e.length == 5, "new with fill")
JArray.copy(a, 1, a, 2, 5) -- overlapping, forwards
assert(a[2] == 1 and a[6] == 5 and a[7] == 7, "overlapping copy")
print("ok")
