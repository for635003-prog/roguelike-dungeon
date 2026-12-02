-- The Java library emulation iterates in Java's order: the same operations as
-- tools/oracle/CollectionsOracle.java must give the lines in tests/fixtures/collections.txt.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local expected: { [string]: string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/collections.txt"), "[^\r\n]+") do
	local tag = string.match(line, "^(%S+)")
	expected[tag :: string] = line
end

local function same(tag: string, parts: { any })
	local got = tag
	for _, p in parts do
		got ..= " " .. tostring(p)
	end
	check(got == expected[tag], "\n got  " .. got .. "\n want " .. tostring(expected[tag]))
end

local function items(c: any): { any }
	local out = {}
	for _, x in c do
		table.insert(out, x)
	end
	return out
end

return {
	["HashSet of ints through resizes and removals"] = function()
		local a = Class.make(J.HashSet)
		for i = 0, 119 do
			a:add((i * 37 + 11) % 1500)
		end
		for i = 0, 119, 3 do
			a:remove((i * 37 + 11) % 1500)
		end
		a:add(-5)
		a:add(70000)
		same("HS1", items(a))
	end,
	["colliding keys resize the table"] = function()
		local c = Class.make(J.HashSet)
		for i = 0, 9 do
			c:add(i * 64)
		end
		same("HS2", items(c))
	end,
	["HashMap with string keys"] = function()
		local m = Class.make(J.HashMap)
		local names = {
			"rat",
			"albino",
			"gnoll",
			"crab",
			"snake",
			"slime",
			"swarm",
			"goo",
			"ghost",
			"warrior",
			"mage",
			"rogue",
			"huntress",
			"duelist",
			"cleric",
			"sewers",
			"prison",
		}
		for i, n in names do
			m:put(n, i - 1)
		end
		m:remove("goo")
		m:put("rat", 99)
		local parts = {}
		for _, k in m:keySet() do
			table.insert(parts, k .. "=" .. m:get(k))
		end
		same("HM3", parts)
	end,
	["a HashSet copied from a list"] = function()
		local list = Class.make(J.ArrayList)
		for i = 0, 29 do
			list:add((i * 101) % 997)
		end
		same("HS4", items(Class.make(J.HashSet, list)))
	end,
	["a HashMap copied from a map"] = function()
		local e = Class.make(J.HashMap)
		for i = 0, 19 do
			e:put(i * 53 - 200, i)
		end
		local f = Class.make(J.HashMap, e)
		f:put(12345, 1)
		same("HM5", items(f:keySet()))
	end,
	["SparseArray iterates as libGDX IntMap"] = function()
		local g = Class.make(J.SparseArray)
		for i = 0, 69 do
			g:put((i * 29 + 3) % 2000, i)
		end
		g:put(0, -1)
		for i = 0, 69, 4 do
			g:remove((i * 29 + 3) % 2000)
		end
		same("IM6", J.JArray.toList(g:keyArray()))
		check(g:get(0) == -1 and g:get(32) == 1 and g:get(3) == nil, "gets after removals")
	end,
	["ArrayList keeps Java semantics"] = function()
		local l = J.ArrayList.of(5, 6, 7, 6)
		l:add(1, 9)
		check(table.concat(l:toList(), ",") == "5,9,6,7,6", "insert at index")
		check(l:remove(6) and table.concat(l:toList(), ",") == "5,9,7,6", "remove(Object) takes the first")
		check(l:removeAt(0) == 5 and l:size() == 3, "removeAt")
		local seen = {}
		for i, x in l do
			table.insert(seen, i .. ":" .. x)
		end
		check(table.concat(seen, ",") == "0:9,1:7,2:6", "iteration gives 0-based index and element")
		local s = J.ArrayList.of({ k = 1, n = "a" }, { k = 0, n = "b" }, { k = 1, n = "c" }, { k = 0, n = "d" })
		s:sort(function(x, y)
			return x.k - y.k
		end)
		local names = {}
		for _, x in s do
			table.insert(names, x.n)
		end
		check(table.concat(names) == "bdac", "sort is stable")
	end,
	["Jm follows Java arithmetic and formatting"] = function()
		local Jm = J.Jm
		check(Jm.round(-2.5) == -2 and Jm.round(2.5) == 3, "Math.round rounds half up")
		check(Jm.toInt(-3.7) == -3 and Jm.idiv(-7, 2) == -3 and Jm.imod(-7, 2) == -1, "truncating int maths")
		check(Jm.i32(2147483648) == -2147483648, "int overflow")
		check(Jm.hashString("rat") == 112677 and Jm.hashString("") == 0, "String.hashCode")
		check(Jm.format("%d gold, %s!", 15, "rat") == "15 gold, rat!", "plain format")
		check(Jm.format("%2$s %1$s", "a", "b") == "b a", "argument indices")
		check(Jm.format("%.2f|%5d|%-4s|%03d", 1.005, 42, "x", 7) == "1.01|   42|x   |007", "flags and width")
		check(Jm.fstr(0.1) == "0.1" and Jm.fstr(5) == "5.0", "float to string")
	end,
}
