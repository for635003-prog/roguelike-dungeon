-- LineBuilder, BranchesBuilder and GridBuilder build the original's rooms, and DeadEndLevel holds
-- the original's map, against tests/fixtures/builders.txt from tools/oracle/BuildersOracle.java
-- (the original compiled unchanged): bash tools/oracle/run-builders.sh > tests/fixtures/builders.txt
--
-- Each builder case runs as RegularLevel.build runs a builder: under the seed, the rooms are made,
-- shuffled and built again until the builder gives rooms; the rooms it gives (class, rectangle,
-- connections in the map's order, neighbours), the number of tries and the next Random.Int() must
-- match. line and branches build an EntranceRoom, an ExitRoom, EmptyRooms, a MagicWellRoom and a
-- LibraryRoom; grid builds an EntranceRoom, an ExitRoom and standard rooms of five classes, all of
-- the LARGE size category. DeadEndLevel's build() runs on the main branch and two side branches;
-- its createItems (Bones) is not reached by the oracle.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local B: { { string } } = {}
local D: { { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/builders.txt"), "[^\r\n]+") do
	local w = {}
	for t in string.gmatch(line, "%S+") do
		table.insert(w, t)
	end
	if w[1] == "B" then
		table.insert(B, w)
	elseif w[1] == "D" then
		table.insert(D, w)
	end
end

local function roomsOf(rooms: any): string
	if rooms == nil then
		return "null"
	end
	local out = {}
	for _, r in rooms do
		local c = {}
		for o in r.connected do
			table.insert(c, tostring(rooms:indexOf(o)))
		end
		local n = {}
		for _, o in r.neigbours do
			table.insert(n, tostring(rooms:indexOf(o)))
		end
		table.insert(
			out,
			string.format(
				"%s,%d,%d,%d,%d,%s,%s",
				Class.of(r).__name,
				r.left,
				r.top,
				r.right,
				r.bottom,
				if #c == 0 then "-" else table.concat(c, ";"),
				if #n == 0 then "-" else table.concat(n, ";")
			)
		)
	end
	return table.concat(out, "|")
end

local function standard(i: number): any
	local k = i % 5
	if k == 0 then
		return Class.make(J.EmptyRoom)
	elseif k == 1 then
		return Class.make(J.PlantsRoom)
	elseif k == 2 then
		return Class.make(J.StudyRoom)
	elseif k == 3 then
		return Class.make(J.StripedRoom)
	end
	return Class.make(J.CircleWallRoom)
end

local function build(kind: string, seed: number): (number, number, string)
	local Random = J.Random
	Random.pushGenerator(seed)
	local init = Class.make(J.ArrayList)
	local grid = kind == "grid"
	local standards = if grid then 6 + seed % 7 else 3 + seed % 5
	init:add(Class.make(J.EntranceRoom))
	init:add(Class.make(J.ExitRoom))
	for i = 0, standards - 1 do
		init:add(if grid then standard(i) else Class.make(J.EmptyRoom))
	end
	if grid then
		for _, r in init do
			r.sizeCat = J.StandardRoom.SizeCategory.LARGE
		end
	else
		init:add(Class.make(J.MagicWellRoom))
		init:add(Class.make(J.LibraryRoom))
	end
	Random.shuffleList(init)
	local b
	if kind == "line" then
		b = Class.make(J.LineBuilder)
	elseif kind == "branches" then
		b = Class.make(J.BranchesBuilder)
	else
		b = Class.make(J.GridBuilder)
	end
	local rooms
	local tries = 0
	repeat
		tries += 1
		for _, r in init do
			r.neigbours:clear()
			r.connected:clear()
		end
		rooms = b:build(init:clone())
	until not (rooms == nil and tries < 50)
	local nextInt = Random.Int()
	Random.popGenerator()
	return tries, nextInt, roomsOf(rooms)
end

local function runKind(kind: string)
	-- the oracle's depth: ConnectionRoom's chances are by depth
	J.Dungeon.depth = 7
	local n = 0
	for _, w in B do
		if w[2] == kind then
			n += 1
			local tries, nextInt, rooms = build(kind, tonumber(w[3]) :: number)
			local name = kind .. " seed " .. w[3]
			check(rooms == w[6], name .. ": rooms\n got  " .. rooms .. "\n want " .. w[6])
			check(tostring(tries) == w[4], name .. ": tries " .. tries .. ", want " .. w[4])
			check(tostring(nextInt) == w[5], name .. ": next draw " .. nextInt .. ", want " .. w[5])
		end
	end
	check(n >= 16, kind .. ": " .. n .. " cases")
end

return {
	["LineBuilder builds the original's rooms"] = function()
		runKind("line")
	end,

	["BranchesBuilder builds the original's rooms"] = function()
		runKind("branches")
	end,

	["GridBuilder builds the original's rooms"] = function()
		runKind("grid")
	end,

	["DeadEndLevel builds the original's map and transition"] = function()
		local Dungeon = J.Dungeon
		local depth0, branch0 = Dungeon.depth, Dungeon.branch
		check(#D == 3, "three dead ends")
		for _, w in D do
			Dungeon.branch = tonumber(w[2]) :: number
			Dungeon.depth = tonumber(w[3]) :: number
			local l = Class.make(J.DeadEndLevel)
			l.transitions = Class.make(J.ArrayList)
			check(l:build() == true, "build")
			local map = {}
			for i = 0, l:length() - 1 do
				table.insert(map, tostring(l.map[i]))
			end
			local t = {}
			for _, lt in l.transitions do
				table.insert(
					t,
					string.format(
						"%d,%s,%d,%d,%s",
						lt:cell(),
						lt.type:name(),
						lt.destDepth,
						lt.destBranch,
						if lt.destType == nil then "null" else lt.destType:name()
					)
				)
			end
			local name = "dead end " .. w[2] .. "/" .. w[3]
			check(tostring(l:width()) == w[4] and tostring(l:height()) == w[5], name .. ": size")
			check(table.concat(map, ",") == w[6], name .. ": map")
			check(table.concat(t, "|") == w[7], name .. ": transitions " .. table.concat(t, "|") .. ", want " .. w[7])
			check(tostring(l:randomRespawnCell(nil)) == w[8], name .. ": respawn cell")
			check(tostring(l.color1) == w[9] and tostring(l.color2) == w[10], name .. ": colours")
			check(l:tilesTex() == w[11] and l:waterTex() == w[12], name .. ": textures")
			check(l:createMob() == nil and l:addRespawner() == nil, name .. ": no mobs, no respawner")
		end
		Dungeon.depth, Dungeon.branch = depth0, branch0
	end,
}
