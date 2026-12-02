-- The special rooms of pack A (ShopRoom, SentryRoom, CrystalPathRoom, MagicalFireRoom, ToxicGasRoom,
-- TrapsRoom) and ImpShopRoom paint what the original paints, against
-- tests/fixtures/special_rooms_a.txt from tools/oracle/SpecialRoomsAOracle.java (the original
-- compiled unchanged, run headless; bash tools/oracle/run-special-rooms-a.sh). Each case is replayed
-- here exactly as the oracle builds it: Dungeon.depth, Random.pushGenerator(seed),
-- Generator.fullReset(), LimitedDrops.reset(), Actor.clear(), a new Warrior whose backpack and bag
-- drops follow the case's variant, a 32x32 SewerLevel of walls with the variant's itemsToSpawn, the
-- room made and sized (forceSize(w, h) for every size from 5x5 to 10x10, or setSize() for "R"
-- cases), moved to (4, 4), its door put on one side ("S<side>") or drawn as RoomPaintOracle draws
-- them ("R"), then paint(level). Compared: the map, the doors and their types, heaps (cell, type,
-- haunted, autoExplored, and each item's class, quantity, level, cursed, cursedKnown, levelKnown and
-- its enchantment or glyph and augment, a wand's charges, a key's depth), mobs by cell with their
-- state (and a sentry's charge delays and room), traps, plants, transitions, custom tiles, blobs
-- (volume, area and every cell's amount), the level's flag arrays, its itemsToSpawn and the
-- generator's next Int(); then canPlace* at every point, canMerge at every edge point and merge()
-- through the first door, as tests/spec/room_paint.spec.luau compares them.
--
-- How the headless runs differ from the game, and what neither reaches:
-- - The shopkeepers are compared with every other mob (#110). ImpShopRoom.spawnShop asks
--   ShatteredPixelDungeon.scene(): the oracle's Game.instance is an uninitialised
--   ShatteredPixelDungeon with no scene, and so is the spec's while the cases run.
-- - SentryRoom.Sentry's act() and onZapComplete() need the hero in a scene and SentrySprite; the
--   oracle covers what painting sets: its cell, state, charge delays and room.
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
for line in string.gmatch(fs.readFile("tests/fixtures/special_rooms_a.txt"), "[^\r\n]+") do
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

local function simple(x: any): string
	return Class.simpleName(Class.of(x) :: any)
end

local function connect(room: any, p: any, side: number)
	local other = Class.make(J.EmptyRoom)
	if side == 0 then
		other:set(p.x - 6, p.y - 3, p.x, p.y + 3)
	elseif side == 1 then
		other:set(p.x - 3, p.y - 6, p.x + 3, p.y)
	elseif side == 2 then
		other:set(p.x, p.y - 3, p.x + 6, p.y + 3)
	else
		other:set(p.x - 3, p.y, p.x + 3, p.y + 6)
	end
	local door = Class.make(J.Room.Door, p)
	room.connected:put(other, door)
	other.connected:put(room, door)
	room.neigbours:add(other)
	other.neigbours:add(room)
	return other
end

local function doorsOf(room: any): string
	local out = {}
	for r, d in room.connected do
		table.insert(out, `{d.x}:{d.y}:{simple(r)}`)
	end
	return list(out)
end

-- RoomPaintOracle's doors(): 1-4 doors drawn on the edges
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
	return doorsOf(room)
end

-- the oracle's sideDoor(): one door at the first point from the middle of the side outward that
-- canConnect allows; side 4 is no door
local function sideDoor(room: any, side: number): string
	if side < 4 then
		local vertical = side == 0 or side == 2
		local lo = if vertical then room.top + 1 else room.left + 1
		local hi = if vertical then room.bottom - 1 else room.right - 1
		local mid = (lo + hi) // 2
		for d = 0, hi - lo + 1 do
			local p = nil
			for s = 0, 1 do
				if p ~= nil then
					break
				end
				local at = if s == 0 then mid + d else mid - d
				if (s == 1 and d == 0) or at < lo or at > hi then
					continue
				end
				local q
				if side == 0 then
					q = Class.make(J.Point, room.left, at)
				elseif side == 1 then
					q = Class.make(J.Point, at, room.top)
				elseif side == 2 then
					q = Class.make(J.Point, room.right, at)
				else
					q = Class.make(J.Point, at, room.bottom)
				end
				if room:canConnect(q) then
					p = q
				end
			end
			if p ~= nil then
				connect(room, p, side)
				break
			end
		end
	end
	return doorsOf(room)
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

local function rleOf(n: number, f: (number) -> number): string
	local vs = {}
	for i = 0, n - 1 do
		table.insert(vs, f(i))
	end
	return rle(vs)
end

-- the oracle's item(): class/quantity/level/cursed/cursedKnown/levelKnown/extra
local function item(it: any): string
	local extra = "-"
	if Class.isA(it, J.Weapon) then
		extra = `{if it.enchantment == nil then "none" else simple(it.enchantment)}.{it.augment:name()}`
	elseif Class.isA(it, J.Armor) then
		extra = `{if it.glyph == nil then "none" else simple(it.glyph)}.{it.augment:name()}`
	elseif Class.isA(it, J.Wand) then
		extra = tostring(it.curCharges)
	elseif Class.isA(it, J.Key) then
		extra = tostring(it.depth)
	end
	local function b(v: boolean): number
		return if v then 1 else 0
	end
	return `{simple(it)}/{it:quantity()}/{it:level()}/{b(it.cursed)}/{b(it.cursedKnown)}/{b(it.levelKnown)}/{extra}`
end

local function heaps(level: any): string
	local out = {}
	for _, cell in level.heaps:keyArray() do
		local h = level.heaps:get(cell)
		local s = `{cell}:{h.type:name()}:{if h.haunted then 1 else 0}:{if h.autoExplored then 1 else 0}`
		for _, it in h.items do
			s ..= ":" .. item(it)
		end
		table.insert(out, s)
	end
	return list(out)
end

local function mobs(level: any): string
	local Jm = J.Jm
	local ms = {}
	for _, m in level.mobs do
		table.insert(ms, m)
	end
	table.sort(ms, function(a, b)
		return a.pos < b.pos
	end)
	local out = {}
	for _, m in ms do
		local s = `{simple(m)}@{m.pos}:{if m.state == nil then "null" else simple(m.state)}`
		if Class.isA(m, J.SentryRoom.Sentry) then
			local r = m.room
			s ..= `:{Jm.fstr(m.initialChargeDelay)}:{Jm.fstr(m.curChargeDelay)}:{r.left}.{r.top}.{r.right}.{r.bottom}`
		end
		table.insert(out, s)
	end
	return list(out)
end

local function blobs(level: any): string
	local out = {}
	for _, bl in level.blobs:values() do
		local a = bl.area
		local cells = {}
		if bl.cur ~= nil then
			for c = 0, bl.cur.length - 1 do
				if bl.cur[c] ~= 0 then
					table.insert(cells, `{c}={bl.cur[c]}`)
				end
			end
		end
		local cs = if #cells == 0 then "-" else table.concat(cells, ";")
		table.insert(out, `{simple(bl)}:{bl.volume}:{a.left}.{a.top}.{a.right}.{a.bottom}:{cs}`)
	end
	table.sort(out)
	return list(out)
end

-- passable 1, losBlocking 2, flamable 4, secret 8, solid 16, avoid 32, water 64, pit 128
local function flags(l: any): string
	return rleOf(l:length(), function(i: number): number
		local v = 0
		for bit, arr in { l.passable, l.losBlocking, l.flamable, l.secret, l.solid, l.avoid, l.water, l.pit } do
			if arr[i] then
				v += 2 ^ (bit - 1)
			end
		end
		return v
	end)
end

-- the oracle's hero(v)
local function hero(v: number)
	local Dungeon = J.Dungeon
	local LimitedDrops = Dungeon.LimitedDrops
	J.Actor.clear()
	local h = Class.make(J.Hero)
	h.heroClass = J.HeroClass.WARRIOR
	Dungeon.hero = h
	local items = h.belongings.backpack.items
	if v == 1 then
		for _ = 1, 3 do
			items:add(Class.make(J.PotionOfHealing))
		end
	elseif v == 2 then
		LimitedDrops.VELVET_POUCH:drop()
		for _ = 1, 2 do
			items:add(Class.make(J.ScrollOfIdentify))
		end
		local g = Class.make(J.TimekeepersHourglass)
		g:identify(false)
		items:add(g)
	elseif v == 3 then
		LimitedDrops.VELVET_POUCH:drop()
		LimitedDrops.SCROLL_HOLDER:drop()
		LimitedDrops.POTION_BANDOLIER:drop()
		LimitedDrops.MAGICAL_HOLSTER:drop()
		local g = Class.make(J.TimekeepersHourglass)
		g:identify(false)
		g.sandBags = 2
		items:add(g)
	end
end

-- the oracle's level(v)
local function level(v: number): any
	local l = Class.make(J.SewerLevel)
	l.transitions = Class.make(J.ArrayList)
	l.mobs = Class.make(J.HashSet)
	l.heaps = Class.make(J.SparseArray)
	l.blobs = Class.make(J.HashMap)
	l.plants = Class.make(J.SparseArray)
	l.traps = Class.make(J.SparseArray)
	l.customTiles = Class.make(J.ArrayList)
	l.customWalls = Class.make(J.ArrayList)
	l:setSize(W, H)
	if v == 1 then
		l:addItemToSpawn(Class.make(J.Gold, 17))
	elseif v == 2 then
		l:addItemToSpawn(Class.make(J.TrinketCatalyst))
		l:addItemToSpawn(Class.make(J.Gold, 23))
	end
	return l
end

-- what the port prints for one case, in the fixture's fields
local function paintCase(w: { string }): { string }
	local kind = string.sub(w[1], 1, 1) == "N" and string.sub(w[1], 2) or w[1]
	local cls = J[w[2]]
	local side = if kind == "R" then -1 else tonumber(string.sub(kind, 2)) :: number
	local rw, rh = tonumber(w[3]), tonumber(w[4])
	local seed = tonumber(w[5]) :: number
	local depth = tonumber(w[6]) :: number
	local variant = tonumber(w[7]) :: number
	local head = { kind, w[2], w[3], w[4], w[5], w[6], w[7] }
	local function refused(why: string): { string }
		local out = table.clone(head)
		out[1] = "N" .. kind
		table.insert(out, why)
		return out
	end
	local Random, Dungeon, Painter, Terrain = J.Random, J.Dungeon, J.Painter, J.Terrain
	Dungeon.depth = depth
	Random.pushGenerator(seed)
	local ok, res = pcall(function(): { string }
		J.Generator.fullReset()
		Dungeon.LimitedDrops.reset()
		hero(variant)
		local lv = level(variant)

		local room = Class.instantiate(cls)
		if side < 0 then
			if not room:setSize() then
				return refused("size")
			end
		elseif not room:forceSize(rw, rh) then
			return refused("size")
		end
		room:setPos(4, 4)
		local ds = if side < 0 then doors(room, cls) else sideDoor(room, side)
		if room.connected:isEmpty() and side ~= 4 then
			return refused("doors")
		end

		room:paint(lv)
		if Class.isA(room, J.ImpShopRoom) then
			Painter.fill(lv, room, Terrain.WALL)
			Painter.fill(lv, room, 1, Terrain.EMPTY_SP)
			if variant % 2 == 1 then
				Painter.set(lv, room.left + 3, room.top + 5, Terrain.PEDESTAL)
			end
			if variant >= 2 then
				lv:drop(Class.make(J.Gold, 5), lv:pointToCell(Class.make(J.Point, room.left + 2, room.top + 2)))
			end
			room:spawnShop(lv)
		end

		local out = table.clone(head)
		table.insert(out, `{room.left},{room.top},{room.right},{room.bottom}`)
		table.insert(out, ds)
		table.insert(
			out,
			rleOf(lv:length(), function(i)
				return lv.map[i]
			end)
		)
		local types = {}
		for _, d in room.connected:values() do
			table.insert(types, d.type:name())
		end
		table.insert(out, list(types))
		table.insert(out, heaps(lv))
		table.insert(out, mobs(lv))
		local traps = {}
		for _, cell in lv.traps:keyArray() do
			local tr = lv.traps:get(cell)
			table.insert(traps, `{cell}:{simple(tr)}:{if tr.visible then 1 else 0}:{if tr.active then 1 else 0}`)
		end
		table.insert(out, list(traps))
		local plants = {}
		for _, cell in lv.plants:keyArray() do
			table.insert(plants, `{cell}:{simple(lv.plants:get(cell))}`)
		end
		table.insert(out, list(plants))
		local trans = {}
		for _, tr in lv.transitions do
			table.insert(trans, `{tr:cell()}:{tr.type:name()}`)
		end
		table.insert(out, list(trans))
		local tiles = {}
		for _, t in lv.customTiles do
			table.insert(tiles, `{simple(t)}:{t.tileX}:{t.tileY}:{t.tileW}:{t.tileH}`)
		end
		for _, t in lv.customWalls do
			table.insert(tiles, `wall.{simple(t)}:{t.tileX}:{t.tileY}:{t.tileW}:{t.tileH}`)
		end
		table.insert(out, list(tiles))
		table.insert(out, blobs(lv))
		table.insert(out, flags(lv))
		local spawn = {}
		for _, it in lv.itemsToSpawn do
			table.insert(spawn, item(it))
		end
		table.insert(out, list(spawn))
		table.insert(out, tostring(Random.Int()))
		-- what the painters ask of the painted room; nothing above draws after this point
		table.insert(out, placements(room, lv))
		table.insert(out, merging(room, cls, lv))
		table.insert(out, merges(room, cls, lv))
		return out
	end)
	Random.popGenerator()
	Dungeon.hero = nil
	if not ok then
		error(`{w[2]} {w[3]}x{w[4]} seed {seed}: {res}`, 0)
	end
	return res
end

local FIELDS = {
	"",
	"class",
	"width",
	"height",
	"seed",
	"depth",
	"variant",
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
	"flags",
	"itemsToSpawn",
	"next Random.Int()",
	"canPlace* per point",
	"canMerge per edge point",
	"merge through the first door",
}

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

tests["the fixture holds the seven rooms of the package"] = function()
	check(#order == 7, `7 room classes in the fixture, found {#order}`)
	for _, name in order do
		check(J.has(name), name .. " is not ported")
	end
end

-- the profile both sides paint under: the intro over, every guide page found and read
local function setup()
	-- a Game with no scene, as the oracle's (see the header)
	J.Game.instance = { _scene = nil }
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
		setup()
		local compared = 0
		for _, w in byClass[name] do
			local got = paintCase(w)
			local where = `{name} {w[1]} {w[3]}x{w[4]} seed {w[5]} depth {w[6]} variant {w[7]}`
			check(got[1] == w[1], `{where}: {got[1]} {got[8] or ""} vs {w[1]} {w[8] or ""}`)
			for i = 2, #w do
				local want = w[i]
				check(got[i] == want, `{where}: {FIELDS[i] or i}\n got  {got[i]}\n want {want}`)
			end
			if string.sub(w[1], 1, 1) ~= "N" then
				compared += 1
			end
		end
		check(compared > 0, name .. ": no case could be compared")
	end
end

return tests
