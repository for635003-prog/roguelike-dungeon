-- The standard, entrance, exit and connection rooms paint what the original paints, against
-- tests/fixtures/room_paint.txt from tools/oracle/RoomPaintOracle.java (the original compiled
-- unchanged, run headless; bash tools/oracle/run-room-paint.sh). Each case is replayed here exactly
-- as the oracle builds it: Dungeon.depth, Random.pushGenerator(seed), Generator.fullReset(), a
-- 32x32 SewerLevel of walls (a Gold in itemsToSpawn for odd cases), the room made, forced to one
-- size category, sized and moved to (4, 4), its doors drawn by the same rule, then paint(level). The
-- map, the doors and their types, heaps (cell, type, class, quantity, level, cursed), mobs by cell
-- (with a mimic's items), traps, plants, transitions, custom tiles, blobs and the generator's next
-- Int() are compared. Then what the painters ask of the painted room: canPlaceWater, Grass, Trap,
-- Item and Character at every point of its bounds; canMerge at every edge point with an EmptyRoom
-- and a room of its own class, for EMPTY, CHASM and REGION_DECO; and merge() through the first door
-- with its own class and each partner that merge rules name (ChasmRoom, PlatformRoom, GrassyGraveRoom,
-- PlantsRoom, StripedRoom, HallwayRoom) standing in for the door's room, for EMPTY and CHASM.
-- "D<n>" cases (PerimeterRoom, WalkwayRoom, SewerPipeRoom) put two doors on opposite walls by a fixed
-- pattern instead of drawing them, so paths are routed along each wall, the ties included.
--
-- What the oracle reaches but this port cannot yet:
-- - A case whose fixture names a class not ported yet (an item Generator.random() drew from a
--   category being ported in parallel: weapons, armor, wands, rings, artifacts, trinkets) is skipped:
--   making that item draws from the generator, so nothing after it can match. A skipped case never
--   names a room class; every room class of the fixture is ported.
-- - BurningTrap and ExplosiveTrap are being ported in parallel. Until they land, the traps are left
--   out of the comparison (the trap objects draw nothing). The original's MinefieldRoom re-rolls a
--   mine cell that already holds a trap and lays no embers on one; without the trap objects the port
--   cannot see them, so for its cases level.traps answers get() for the cells painted TRAP or
--   SECRET_TRAP, which in this room are exactly the cells holding a mine.
-- - EntranceRoom.placeEarlyGuidePages uses an unseeded generator; both sides run with the intro
--   over and every guide page read, so it draws nothing. The guide pages are covered by the
--   level-generation fixtures (tests/fixtures/levels).
-- The custom tiles (the city rooms' Carpet) are compared like everything else since the tiles
-- package is ported (#90).
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local W, H = 32, 32

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local cases: { { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/room_paint.txt"), "[^\r\n]+") do
	local w = {}
	for t in string.gmatch(line, "%S+") do
		table.insert(w, t)
	end
	table.insert(cases, w)
end

local function list(t: { string }): string
	return if #t == 0 then "-" else table.concat(t, ",")
end

-- run-length coded, as the oracle's rle(): v or v*n, comma separated, "-" when empty
local function rle(vs: { number }): string
	if #vs == 0 then
		return "-"
	end
	local out = {}
	local i, n = 1, #vs
	while i <= n do
		local v = vs[i]
		local j = i
		while j <= n and vs[j] == v do
			j += 1
		end
		table.insert(out, if j - i > 1 then `{v}*{j - i}` else tostring(v))
		i = j
	end
	return table.concat(out, ",")
end

local function mapOf(l: any): string
	local vs = {}
	for i = 0, l:length() - 1 do
		table.insert(vs, l.map[i])
	end
	return rle(vs)
end

local function simple(x: any): string
	return Class.simpleName(Class.of(x) :: any)
end

-- the oracle's doors(): see RoomPaintOracle.java
local function doors(room: any, cls: any): string
	local Random, Room, Point = J.Random, J.Room, J.Point
	local n = 1 + Random.Int(4)
	n = math.max(n, room:minConnections(Room.ALL))
	n = math.min(n, room:maxConnections(Room.ALL))
	local perSide = { 0, 0, 0, 0 }
	local placed = {}
	local t = 0
	while t < 100 and #placed < n do
		t += 1
		local side = Random.Int(4)
		local p
		if side == 0 then
			p = Class.make(Point, room.left, Random.IntRange(room.top + 1, room.bottom - 1))
		elseif side == 1 then
			p = Class.make(Point, Random.IntRange(room.left + 1, room.right - 1), room.top)
		elseif side == 2 then
			p = Class.make(Point, room.right, Random.IntRange(room.top + 1, room.bottom - 1))
		else
			p = Class.make(Point, Random.IntRange(room.left + 1, room.right - 1), room.bottom)
		end
		if not room:canConnect(p) or perSide[side + 1] >= room:maxConnections(side + 1) then
			continue
		end
		local near = false
		for _, q in placed do
			if math.abs(q.x - p.x) <= 1 and math.abs(q.y - p.y) <= 1 then
				near = true
			end
		end
		if near then
			continue
		end
		local other = if Random.Int(3) == 0 then Class.instantiate(cls) else Class.make(J.EmptyRoom)
		if side == 0 then
			other:set(p.x - 6, p.y - 3, p.x, p.y + 3)
		elseif side == 1 then
			other:set(p.x - 3, p.y - 6, p.x + 3, p.y)
		elseif side == 2 then
			other:set(p.x, p.y - 3, p.x + 6, p.y + 3)
		else
			other:set(p.x - 3, p.y, p.x + 3, p.y + 6)
		end
		local door = Class.make(Room.Door, p)
		room.connected:put(other, door)
		other.connected:put(room, door)
		room.neigbours:add(other)
		other.neigbours:add(room)
		perSide[side + 1] += 1
		table.insert(placed, p)
	end
	local out = {}
	for r, d in room.connected do
		table.insert(out, `{d.x}:{d.y}:{simple(r)}`)
	end
	return list(out)
end

-- the oracle's fixedDoors(): two doors on opposite walls by pattern, each to an EmptyRoom
local function fixedDoors(room: any, pattern: number): string
	local Point, Room = J.Point, J.Room
	local l, t, r, b = room.left, room.top, room.right, room.bottom
	local off = if simple(room) == "SewerPipeRoom" then 3 else 2
	local ps
	if pattern == 0 then
		ps = { Class.make(Point, l + off, t), Class.make(Point, l + off, b) }
	elseif pattern == 1 then
		ps = { Class.make(Point, l + off, t), Class.make(Point, r - off, b) }
	elseif pattern == 2 then
		ps = { Class.make(Point, r - off, t), Class.make(Point, r - off, b) }
	else
		ps = { Class.make(Point, l, t + off), Class.make(Point, r, b - off) }
	end
	for _, p in ps do
		local vertical = p.x == l or p.x == r
		local onEdge = if vertical then (p.y > t and p.y < b) else (p.x > l and p.x < r)
		if not onEdge or not room:canConnect(p) then
			continue
		end
		local other = Class.make(J.EmptyRoom)
		if p.x == l then
			other:set(p.x - 6, p.y - 3, p.x, p.y + 3)
		elseif p.y == t then
			other:set(p.x - 3, p.y - 6, p.x + 3, p.y)
		elseif p.x == r then
			other:set(p.x, p.y - 3, p.x + 6, p.y + 3)
		else
			other:set(p.x - 3, p.y, p.x + 3, p.y + 6)
		end
		local door = Class.make(Room.Door, p)
		room.connected:put(other, door)
		other.connected:put(room, door)
		room.neigbours:add(other)
		other.neigbours:add(room)
	end
	local out = {}
	for o, d in room.connected do
		table.insert(out, `{d.x}:{d.y}:{simple(o)}`)
	end
	return list(out)
end

-- the oracle's placements(): canPlaceWater 1, Grass 2, Trap 4, Item 8, Character 16 at every point
-- of the bounds, rows top to bottom
local function placements(room: any, level: any): string
	local vs = {}
	for y = room.top, room.bottom do
		for x = room.left, room.right do
			local p = Class.make(J.Point, x, y)
			local v = 0
			if room:canPlaceWater(p) then
				v += 1
			end
			if room:canPlaceGrass(p) then
				v += 2
			end
			if room:canPlaceTrap(p) then
				v += 4
			end
			if room:canPlaceItem(p, level) then
				v += 8
			end
			if room:canPlaceCharacter(p, level) then
				v += 16
			end
			table.insert(vs, v)
		end
	end
	return rle(vs)
end

local function mergeTerrains(): { number }
	local T = J.Terrain
	return { T.EMPTY, T.CHASM, T.REGION_DECO }
end

-- the oracle's edge(): the edge points without the corners, top, bottom, left, right
local function edge(room: any): { any }
	local Point = J.Point
	local ps = {}
	for x = room.left + 1, room.right - 1 do
		table.insert(ps, Class.make(Point, x, room.top))
	end
	for x = room.left + 1, room.right - 1 do
		table.insert(ps, Class.make(Point, x, room.bottom))
	end
	for y = room.top + 1, room.bottom - 1 do
		table.insert(ps, Class.make(Point, room.left, y))
	end
	for y = room.top + 1, room.bottom - 1 do
		table.insert(ps, Class.make(Point, room.right, y))
	end
	return ps
end

-- the oracle's merging(): canMerge at every edge point, bit 3*i+j for other i (an EmptyRoom, a room
-- of the same class) and terrain j (EMPTY, CHASM, REGION_DECO)
local function merging(room: any, cls: any, level: any): string
	local others = { Class.make(J.EmptyRoom), Class.instantiate(cls) }
	local terrains = mergeTerrains()
	local vs = {}
	for _, p in edge(room) do
		local v = 0
		for i, other in others do
			for j, terrain in terrains do
				if room:canMerge(level, other, p, terrain) then
					v += bit32.lshift(1, 3 * (i - 1) + (j - 1))
				end
			end
		end
		table.insert(vs, v)
	end
	return rle(vs)
end

-- the oracle's merges(): merge() through the first door with a 3-cell rect across it, for the room's
-- own class and each partner standing in for the door's room, for EMPTY and CHASM; a token is the
-- rect's cells and the door's cell after the merge, with "+n" when n other cells changed
local function merges(room: any, cls: any, level: any): string
	if room.connected:isEmpty() then
		return "-"
	end
	local keys, doorList = {}, {}
	for k, d in room.connected do
		table.insert(keys, k)
		table.insert(doorList, d)
	end
	local door = doorList[1]
	local rect
	if door.x == room.left or door.x == room.right then
		rect = Class.make(J.Rect, door.x, door.y - 1, door.x + 1, door.y + 2)
	else
		rect = Class.make(J.Rect, door.x - 1, door.y, door.x + 2, door.y + 1)
	end
	local partners = { Class.instantiate(cls) }
	for _, name in
		{ "EmptyRoom", "ChasmRoom", "PlatformRoom", "GrassyGraveRoom", "PlantsRoom", "StripedRoom", "HallwayRoom" }
	do
		table.insert(partners, Class.instantiate(J[name]))
	end
	local n = level:length()
	local out = {}
	for _, partner in partners do
		for _, terrain in { J.Terrain.EMPTY, J.Terrain.CHASM } do
			local before = {}
			for c = 0, n - 1 do
				before[c] = level.map[c]
			end
			room.connected:clear()
			for i, k in keys do
				room.connected:put(if i == 1 then partner else k, doorList[i])
			end
			room:merge(level, partner, rect, terrain)
			local cells, inRect = {}, {}
			for y = rect.top, rect.bottom - 1 do
				for x = rect.left, rect.right - 1 do
					local c = level:pointToCell(Class.make(J.Point, x, y))
					table.insert(cells, c)
					inRect[c] = true
				end
			end
			local dc = level:pointToCell(door)
			local parts = {}
			for _, c in cells do
				table.insert(parts, tostring(level.map[c]))
			end
			table.insert(parts, tostring(level.map[dc]))
			local s = table.concat(parts, ".")
			local changed = 0
			for c = 0, n - 1 do
				if level.map[c] ~= before[c] and c ~= dc and not inRect[c] then
					changed += 1
				end
			end
			if changed > 0 then
				s ..= "+" .. changed
			end
			table.insert(out, s)
			for c = 0, n - 1 do
				level.map[c] = before[c]
			end
			room.connected:clear()
			for i, k in keys do
				room.connected:put(k, doorList[i])
			end
		end
	end
	return list(out)
end

local function item(it: any): string
	return `{simple(it)}/{it:quantity()}/{it:level()}/{if it.cursed then 1 else 0}`
end

-- what the port prints for one case, in the fixture's fields
local function paintCase(w: { string }): { string }
	local cls = J[w[2]]
	local o = tonumber(w[3]) :: number
	local seed = tonumber(w[4]) :: number
	local depth = tonumber(w[5]) :: number
	local k = (seed - 1) % 100
	-- "R"/"N" for drawn doors, "D<n>"/"N<n>" for the fixed pattern n
	local pattern = tonumber(string.sub(w[1], 2)) or -1
	local kind = if pattern < 0 then "R" else "D" .. pattern
	local nkind = if pattern < 0 then "N" else "N" .. pattern
	local head = { kind, w[2], w[3], w[4], w[5] }
	local Random = J.Random
	J.Dungeon.depth = depth
	Random.pushGenerator(seed)
	local ok, res = pcall(function(): { string }
		J.Generator.fullReset()

		local level = Class.make(J.SewerLevel)
		-- what Level.create resets before each build
		level.transitions = Class.make(J.ArrayList)
		level.mobs = Class.make(J.HashSet)
		level.heaps = Class.make(J.SparseArray)
		level.blobs = Class.make(J.HashMap)
		level.plants = Class.make(J.SparseArray)
		level.traps = Class.make(J.SparseArray)
		level.customTiles = Class.make(J.ArrayList)
		level.customWalls = Class.make(J.ArrayList)
		level:setSize(W, H)
		if k % 2 == 1 then
			level:addItemToSpawn(Class.make(J.Gold, 10 + k))
		end
		if w[2] == "MinefieldRoom" and not J.has("ExplosiveTrap") then
			-- a mine's cell answers as holding a trap; see the header
			local real = level.traps
			local Terrain = J.Terrain
			level.traps = setmetatable({
				get = function(_, cell: number): any
					local t = level.map[cell]
					if t == Terrain.TRAP or t == Terrain.SECRET_TRAP then
						return true
					end
					return real:get(cell)
				end,
			}, { __index = real })
		end

		local room = Class.instantiate(cls)
		if o >= 0 and not room:setSizeCat(o, o) then
			return { nkind, w[2], w[3], w[4], w[5], "sizeCat" }
		end
		if not room:setSize() then
			return { nkind, w[2], w[3], w[4], w[5], "size" }
		end
		room:setPos(4, 4)
		local ds = if pattern < 0 then doors(room, cls) else fixedDoors(room, pattern)
		if pattern >= 0 and room.connected:isEmpty() then
			return { nkind, w[2], w[3], w[4], w[5], "doors" }
		end

		room:paint(level)

		local out = table.clone(head)
		table.insert(out, `{room.left},{room.top},{room.right},{room.bottom}`)
		table.insert(out, ds)
		table.insert(out, mapOf(level))
		local types = {}
		for _, d in room.connected:values() do
			table.insert(types, d.type:name())
		end
		table.insert(out, list(types))
		local heaps = {}
		for _, cell in level.heaps:keyArray() do
			local h = level.heaps:get(cell)
			local s = `{cell}:{h.type:name()}`
			for _, it in h.items do
				s ..= ":" .. item(it)
			end
			table.insert(heaps, s)
		end
		table.insert(out, list(heaps))
		local ms = {}
		for _, m in level.mobs do
			table.insert(ms, m)
		end
		table.sort(ms, function(a, b)
			return a.pos < b.pos
		end)
		local mobs = {}
		for _, m in ms do
			local s = `{simple(m)}@{m.pos}`
			if Class.isA(m, J.Mimic) then
				for _, it in m.items do
					s ..= ":" .. item(it)
				end
			end
			table.insert(mobs, s)
		end
		table.insert(out, list(mobs))
		local traps = {}
		for _, cell in level.traps:keyArray() do
			local tr = level.traps:get(cell)
			table.insert(traps, `{cell}:{simple(tr)}:{if tr.visible then 1 else 0}:{if tr.active then 1 else 0}`)
		end
		table.insert(out, list(traps))
		local plants = {}
		for _, cell in level.plants:keyArray() do
			table.insert(plants, `{cell}:{simple(level.plants:get(cell))}`)
		end
		table.insert(out, list(plants))
		local trans = {}
		for _, tr in level.transitions do
			table.insert(trans, `{tr:cell()}:{tr.type:name()}`)
		end
		table.insert(out, list(trans))
		local tiles = {}
		for _, t in level.customTiles do
			table.insert(tiles, `{simple(t)}:{t.tileX}:{t.tileY}:{t.tileW}:{t.tileH}`)
		end
		for _, t in level.customWalls do
			table.insert(tiles, `wall.{simple(t)}:{t.tileX}:{t.tileY}:{t.tileW}:{t.tileH}`)
		end
		table.insert(out, list(tiles))
		local blobs = {}
		for _, b in level.blobs:values() do
			table.insert(blobs, `{simple(b)}:{b.volume}`)
		end
		table.sort(blobs)
		table.insert(out, list(blobs))
		table.insert(out, tostring(Random.Int()))
		-- what the painters ask of the painted room; nothing above draws after this point
		table.insert(out, placements(room, level))
		table.insert(out, merging(room, cls, level))
		table.insert(out, merges(room, cls, level))
		return out
	end)
	Random.popGenerator()
	if not ok then
		error(`{w[2]} cat {o} seed {seed}: {res}`, 0)
	end
	return res
end

local FIELDS = {
	"",
	"class",
	"size category",
	"seed",
	"depth",
	"bounds",
	"doors",
	"map",
	"door types",
	"heaps",
	"mobs",
	"traps",
	"plants",
	"transitions",
	"custom tiles",
	"blobs",
	"next Random.Int()",
	"canPlace* per point",
	"canMerge per edge point",
	"merge through the first door",
}

-- the classes a fixture field names: "Class/..." items, "Class@cell" mobs, "cell:Class..." entries
local function namedIn(field: string, out: { [string]: boolean })
	if field == "-" then
		return
	end
	for entry in string.gmatch(field, "[^,]+") do
		for part in string.gmatch(entry, "[^:]+") do
			local name = string.match(part, "^(%u[%w]*)[/@]") or string.match(part, "^(%u[%w]*)$")
			if name and string.find(name, "%l") then
				out[name] = true
			end
		end
	end
end

local function missing(field: string): { string }
	local names = {}
	namedIn(field, names)
	local out = {}
	for name in names do
		if not J.has(name) then
			table.insert(out, name)
		end
	end
	table.sort(out)
	return out
end

-- the fields of a fixture line to compare, or nil and the reason the case is skipped
local function comparable(w: { string }): ({ [number]: boolean }?, string?)
	local skip = {}
	if string.sub(w[1], 1, 1) == "N" then
		return skip, nil
	end
	for _, f in { 10, 11, 13, 16 } do
		local m = missing(w[f])
		if #m > 0 then
			return nil, table.concat(m, " ")
		end
	end
	if #missing(w[12]) > 0 then
		skip[12] = true
	end
	-- the custom tiles (Carpet) are always compared: the tiles package is ported (#90)
	check(#missing(w[15]) == 0, "a custom tile class is not ported: " .. table.concat(missing(w[15]), " "))
	return skip, nil
end

local byClass: { [string]: { { string } } } = {}
local order: { string } = {}
for _, w in cases do
	if byClass[w[2]] == nil then
		byClass[w[2]] = {}
		table.insert(order, w[2])
	end
	table.insert(byClass[w[2]], w)
end

local tests: { [string]: () -> () } = {}

tests["the fixture holds every room class, and each is ported"] = function()
	check(#order == 85, `85 room classes in the fixture, found {#order}`)
	for _, name in order do
		check(J.has(name), name .. " is not ported")
	end
end

-- the profile both sides paint under: the intro over, every guide page found and read
local function setup()
	J.SPDSettings.intro(false)
	local guide = J.Document.ADVENTURERS_GUIDE
	for _, page in guide:pageNames() do
		guide:findPage(page)
		guide:readPage(page)
	end
	J.Dungeon.hero = nil
	J.Dungeon.challenges = 0
end

for _, name in order do
	tests[name .. " paints as the original"] = function()
		if not J.has(name) then
			error(name .. " is not ported")
		end
		setup()
		local compared = 0
		for _, w in byClass[name] do
			local skip, why = comparable(w)
			if skip == nil then
				-- needs a class that is not ported yet; see the header
				local _ = why
				continue
			end
			local got = paintCase(w)
			check(got[1] == w[1], `{name} cat {w[3]} seed {w[4]}: {got[1]} {got[6] or ""} vs {w[1]} {w[6] or ""}`)
			for i = 2, #w do
				if not skip[i] then
					check(
						got[i] == w[i],
						`{name} cat {w[3]} seed {w[4]} depth {w[5]}: {FIELDS[i]}\n got  {got[i]}\n want {w[i]}`
					)
				end
			end
			compared += 1
		end
		check(compared > 0, name .. ": no case could be compared")
	end
end

return tests
