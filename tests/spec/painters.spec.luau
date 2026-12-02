-- The painters give the original's maps: Painter's primitives on blank maps, and SewerPainter over
-- a whole level with no rooms (water, grass, traps and decoration on its own generator), against
-- tests/fixtures/painters.txt from tools/oracle/PaintersOracle.java (the original compiled
-- unchanged).
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local P: { [string]: { string } } = {}
local S: { { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/painters.txt"), "[^\r\n]+") do
	local w = {}
	for t in string.gmatch(line, "%S+") do
		table.insert(w, t)
	end
	if w[1] == "P" then
		P[w[2]] = w
	elseif w[1] == "S" then
		table.insert(S, w)
	end
end

local function mapOf(l: any): string
	local out = table.create(l:length())
	for i = 0, l:length() - 1 do
		out[i + 1] = tostring(l.map[i])
	end
	return table.concat(out, ",")
end

local function blank(w: number, h: number): any
	local l = Class.make(J.SewerLevel)
	l:setSize(w, h)
	return l
end

local function same(name: string, l: any)
	local want = P[name]
	check(want ~= nil, "no fixture line for " .. name)
	check(tonumber(want[3]) == l:width() and tonumber(want[4]) == l:height(), name .. ": size")
	check(mapOf(l) == want[5], name .. ": map\n got  " .. mapOf(l) .. "\n want " .. want[5])
end

return {
	["Painter's fill, set, drawLine, fillEllipse, fillDiamond match the original"] = function()
		local Painter, Terrain, Rect, Point = J.Painter, J.Terrain, J.Rect, J.Point
		local l
		l = blank(9, 7)
		Painter.fill(l, 1, 2, 5, 3, Terrain.EMPTY)
		same("fill_xywh", l)
		l = blank(9, 7)
		Painter.fill(l, Class.make(Rect, 1, 1, 8, 6), Terrain.WATER)
		same("fill_rect", l)
		l = blank(9, 7)
		Painter.fill(l, Class.make(Rect, 0, 0, 9, 7), 1, Terrain.EMPTY)
		same("fill_m", l)
		l = blank(9, 7)
		Painter.fill(l, Class.make(Rect, 0, 0, 9, 7), 1, 2, 3, 1, Terrain.GRASS)
		same("fill_ltrb", l)
		l = blank(9, 7)
		Painter.set(l, 10, Terrain.DOOR)
		Painter.set(l, 2, 3, Terrain.TRAP)
		Painter.set(l, Class.make(Point, 8, 6), Terrain.STATUE)
		same("set", l)
		local lines = {
			{ 0, 0, 8, 6 },
			{ 8, 6, 0, 0 },
			{ 1, 5, 7, 2 },
			{ 4, 0, 4, 6 },
			{ 0, 3, 8, 3 },
			{ 2, 6, 5, 0 },
			{ 7, 1, 1, 4 },
			{ 0, 6, 3, 0 },
			{ 6, 0, 0, 1 },
		}
		for i, c in lines do
			l = blank(9, 7)
			Painter.drawLine(l, Class.make(Point, c[1], c[2]), Class.make(Point, c[3], c[4]), Terrain.EMPTY_SP)
			same("line" .. (i - 1), l)
		end
		for w = 1, 11 do
			for h = 1, 9, 2 do
				l = blank(13, 11)
				Painter.fillEllipse(l, 1, 1, w, h, Terrain.WATER)
				same("ellipse_" .. w .. "x" .. h, l)
				l = blank(13, 11)
				Painter.fillDiamond(l, 1, 1, w, h, Terrain.EMPTY)
				same("diamond_" .. w .. "x" .. h, l)
			end
		end
		l = blank(13, 11)
		Painter.fillEllipse(l, Class.make(Rect, 1, 1, 12, 10), Terrain.WATER)
		same("ellipse_rect", l)
		l = blank(13, 11)
		Painter.fillEllipse(l, Class.make(Rect, 0, 0, 13, 11), 2, Terrain.WATER)
		same("ellipse_m", l)
		l = blank(13, 11)
		Painter.fillDiamond(l, Class.make(Rect, 1, 1, 12, 10), Terrain.EMPTY)
		same("diamond_rect", l)
		l = blank(13, 11)
		Painter.fillDiamond(l, Class.make(Rect, 0, 0, 13, 11), 2, Terrain.EMPTY)
		same("diamond_m", l)
	end,
	["SewerPainter paints water, grass, traps and decoration as the original"] = function()
		local Random, Terrain, JArray, Jm = J.Random, J.Terrain, J.JArray, J.Jm
		local Feeling = J.Level.Feeling
		check(#S == 7, "seven painter cases")
		for k, w in S do
			local seed = tonumber(w[2]) :: number
			local depth = tonumber(w[3]) :: number
			J.Dungeon.depth = depth
			Random.pushGenerator(seed)
			local width = 18 + Random.Int(14)
			local height = 14 + Random.Int(12)
			local lv = Class.make(J.SewerLevel)
			lv.feeling = Feeling.valueOf(w[4])
			-- what Level.create resets before each build
			lv.mobs = Class.make(J.HashSet)
			lv.heaps = Class.make(J.SparseArray)
			lv.blobs = Class.make(J.HashMap)
			lv.plants = Class.make(J.SparseArray)
			lv.traps = Class.make(J.SparseArray)
			lv:setSize(width, height)
			for i = 0, lv:length() - 1 do
				local x, y = i % width, i // width
				local border = x == 0 or y == 0 or x == width - 1 or y == height - 1
				local r = Random.Int(10)
				lv.map[i] = if border
					then Terrain.WALL
					elseif r < 6 then Terrain.EMPTY
					elseif r < 8 then Terrain.WALL
					elseif r < 9 then Terrain.WATER
					else Terrain.EMPTY_SP
			end
			check(tonumber(w[6]) == width and tonumber(w[7]) == height, `case {k}: size`)
			check(mapOf(lv) == w[8], `case {k}: the map before painting`)
			local nTraps = 2 + Random.Int(3)
			check(tonumber(w[5]) == nTraps, `case {k}: trap count`)
			local classes = if depth == 1
				then JArray.of(J.WornDartTrap)
				else JArray.of(J.ChillingTrap, J.WornDartTrap, J.GatewayTrap)
			local chances = if depth == 1 then JArray.of(1) else JArray.of(4, 4, 1)
			local water = if lv.feeling == Feeling.WATER then Jm.f32(0.85) else Jm.f32(0.30)
			local grass = if lv.feeling == Feeling.GRASS then Jm.f32(0.80) else Jm.f32(0.20)
			local painted = Class.make(J.SewerPainter)
				:setWater(water, 5)
				:setGrass(grass, 4)
				:setTraps(nTraps, classes, chances)
				:paint(lv, nil)
			check(painted == true, `case {k}: paint returns true`)
			check(mapOf(lv) == w[9], `case {k}: the painted map\n got  {mapOf(lv)}\n want {w[9]}`)
			local traps = {}
			for _, cell in lv.traps:keyArray() do
				local t = lv.traps:get(cell)
				table.insert(traps, `{cell}:{Class.simpleName(Class.of(t))}:{if t.visible then 1 else 0}`)
			end
			local got = if #traps == 0 then "-" else table.concat(traps, ",")
			check(got == w[10], `case {k}: traps {got} vs {w[10]}`)
			check(tostring(Random.Int()) == w[11], `case {k}: the generator ends where the original's does`)
			Random.popGenerator()
		end
	end,
}
