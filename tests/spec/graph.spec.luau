-- The port of watabou Graph gives the original's distances and paths: every line of
-- tests/fixtures/graph.txt (printed by tools/oracle/GraphOracle.java from the compiled original, on
-- random room graphs) is replayed here on nodes built the same way.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Graph = L.shared("watabou/utils/Graph")

local INT_MAX = 2147483647

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function split(s: string, sep: string): { string }
	local out = {}
	local at = 1
	while true do
		local i, j = string.find(s, sep, at, true)
		if not i then
			table.insert(out, string.sub(s, at))
			return out
		end
		table.insert(out, string.sub(s, at, i - 1))
		at = (j :: number) + 1
	end
end

local function numbers(s: string): { number }
	local out = {}
	for w in string.gmatch(s, "%S+") do
		table.insert(out, tonumber(w) or w)
	end
	return out
end

-- a Graph.Node as Room is one: the values live apart from the methods of the same names
local Node = Class.new("spec.GraphSpecNode")
Class.implements(Node, Graph.Node)

function Node:init(id: number)
	self.id = id
	self._distance = 0
	self._price = 1
	self._edges = Class.make(J.ArrayList)
end

function Node:distance(value: number?): number?
	if value == nil then
		return self._distance
	end
	self._distance = value
	return nil
end

function Node:price(value: number?): number?
	if value == nil then
		return self._price
	end
	self._price = value
	return nil
end

function Node:edges(): any
	return self._edges
end

local function distances(nodes: any): string
	local out = {}
	for _, node in nodes do
		local d = node:distance()
		table.insert(out, if d == INT_MAX then "x" else tostring(d))
	end
	return table.concat(out, " ")
end

local function prices(nodes: any): string
	local out = {}
	for _, node in nodes do
		table.insert(out, tostring(node:price()))
	end
	return table.concat(out, " ")
end

return {
	["every call on the oracle's random graphs gives the original's distances and paths"] = function()
		local nodes: any = nil
		local lineNo = 0
		local count: { [string]: number } = {}
		for line in string.gmatch(fs.readFile("tests/fixtures/graph.txt"), "[^\r\n]+") do
			lineNo += 1
			local f = split(line, " | ")
			local a = numbers(f[1])
			local kind = a[1]
			local where = `line {lineNo} ({f[1]})`
			count[kind] = (count[kind] or 0) + 1
			if kind == "G" then
				local n = a[2]
				nodes = Class.make(J.ArrayList)
				for i = 0, n - 1 do
					nodes:add(Class.make(Node, i))
				end
				for i = 0, n - 1 do
					local spec = numbers(f[i + 2])
					local node = nodes:get(i)
					node._price = spec[1]
					for k = 2, #spec do
						node._edges:add(nodes:get(spec[k]))
					end
				end
			elseif kind == "D" then
				Graph.buildDistanceMap(nodes, nodes:get(a[2]))
				check(distances(nodes) == f[2], `{where}: {distances(nodes)}, the original has {f[2]}`)
			elseif kind == "U" then
				Graph.buildDistanceMap(nodes:subList(a[2], a[3]), nodes:get(a[4]))
				check(distances(nodes) == f[2], `{where}: {distances(nodes)}, the original has {f[2]}`)
			elseif kind == "C" then
				Graph.setPrice(nodes:subList(a[2], a[3]), a[4])
				check(prices(nodes) == f[2], `{where}: prices {prices(nodes)}, the original has {f[2]}`)
			elseif kind == "P" then
				local path = Graph.buildPath(nodes, nodes:get(a[2]), nodes:get(a[3]))
				local got = "null"
				if path ~= nil then
					local ids = { "path" }
					for _, node in path do
						table.insert(ids, tostring(node.id))
					end
					got = table.concat(ids, " ")
				end
				check(got == f[2], `{where}: {got}, the original gives {f[2]}`)
			else
				error(where .. ": unknown line")
			end
		end
		check(count.G == 48, `48 graphs, got {count.G}`)
		for _, kind in { "D", "U", "C", "P" } do
			check((count[kind] or 0) > 0, "the fixture has " .. kind .. " lines")
		end
	end,
	["buildPath compares rooms by identity, as Java's != does"] = function()
		-- two nodes that are equal by value but not the same object: the path must still end at `to`
		local Eq = Class.new("spec.GraphSpecEqNode", Node)
		Eq.__eq = function()
			return true
		end
		local a, b, c = Class.make(Eq, 0), Class.make(Eq, 1), Class.make(Eq, 2)
		a._edges:add(b)
		b._edges:add(a)
		b._edges:add(c)
		c._edges:add(b)
		local all = J.ArrayList.of(a, b, c)
		Graph.buildDistanceMap(all, c)
		check(distances(all) == "2 1 0", "distances " .. distances(all))
		local path = Graph.buildPath(all, a, c)
		check(path ~= nil and path:size() == 2 and rawequal(path:get(1), c), "the path walks to c")
		check(Class.isA(a, Graph.Node), "a node is a Graph.Node")
	end,
}
