-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/Graph.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Distances with prices over Graph.Node (Room). A node's getter and setter overloads are one method
-- each, told apart by the argument: node:distance() reads, node:distance(value) writes, and so do
-- price() and price(value). Java's `room != to` is identity, so it is rawequal here. Checked
-- against the compiled original by tests/spec/graph.spec.luau (tools/oracle/GraphOracle.java).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Graph = {}

function Graph.setPrice(nodes: any, value: number)
	for _, node in nodes do
		node:price(value)
	end
end

function Graph.buildDistanceMap(nodes: any, focus: any)
	for _, node in nodes do
		node:distance(J.Jm.INT_MAX)
	end

	local queue = Class.make(J.LinkedList)

	focus:distance(0)
	queue:add(focus)

	while not queue:isEmpty() do
		local node = queue:poll()
		local distance = node:distance()
		local price = node:price()

		for _, edge in node:edges() do
			if edge:distance() > distance + price then
				queue:add(edge)
				edge:distance(distance + price)
			end
		end
	end
end

function Graph.buildPath(_nodes: any, from: any, to: any): any
	local path = Class.make(J.ArrayList)

	local room = from
	while not rawequal(room, to) do
		local min = room:distance()
		local nextRoom = nil

		local edges = room:edges()

		for _, edge in edges do
			local distance = edge:distance()
			if distance < min then
				min = distance
				nextRoom = edge
			end
		end

		if nextRoom == nil then
			return nil
		end

		path:add(nextRoom)
		room = nextRoom
	end

	return path
end

-- public interface Node: distance(), distance(int value), price(), price(int value), edges()
Graph.Node = Class.interface("com.watabou.utils.Graph$Node")

return Graph
