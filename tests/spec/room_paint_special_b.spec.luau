-- The special rooms of package B (ArmoryRoom to WeakFloorRoom) paint what the original paints, against
-- tests/fixtures/room_paint_special_b.txt from tools/oracle/RoomPaintSpecialBOracle.java (the
-- original compiled unchanged, run headless; bash tools/oracle/run-room-paint-special-b.sh). Each
-- room class is painted at every size it allows, its one door on two sides per size (every side,
-- repeated, for the classes with few sizes), each case under its own seed and a depth from 1 to 23.
-- Each case is replayed here exactly as the oracle builds it: Dungeon.depth, a fresh hero,
-- Random.pushGenerator(seed), Generator.fullReset(), Statistics.spawnersAlive = 0, the alchemy guide
-- with none, all but five or all but one of its pages found, a 32x32 SewerLevel of walls with
-- itemsToSpawn by case (nothing; a Gold; a TrinketCatalyst and a PotionOfStrength; a ScrollOfUpgrade,
-- a StoneOfIntuition, a PotionOfStrength and a Gold), the room forced to the size and moved to
-- (4, 4), the door drawn on the side to an EmptyRoom, then paint(level). Compared: the map, the door
-- and its type, heaps (cell, type, haunted, autoExplored, and per item its class, quantity, level,
-- cursed, cursedKnown and enchantment, glyph, wand charges, key depth or guide page), mobs by cell
-- (class, AI state, HP/HT, a mimic's items, a statue's weapon and armor), plants, custom tiles,
-- blobs (class, volume, every cell's amount, the sacrificial fire's prize), itemsToSpawn after the
-- paint, Statistics.spawnersAlive and the generator's next Int(). Then what the painters and builders
-- ask of the painted room: canPlaceWater, Grass, Trap, Item and Character at every point of its
-- bounds; canMerge at every edge point with an EmptyRoom and a room of its own class, for EMPTY,
-- CHASM and REGION_DECO; merge() through the door with its own class and an EmptyRoom standing in
-- for the door's room, for EMPTY and CHASM; and connect() of a fresh room at the same bounds to an
-- EmptyRoom, an EntranceRoom and an ExitRoom beside it.
--
-- DemonSpawnerRoom's spawner and Statistics.spawnersAlive are compared since DemonSpawner is ported
-- (#147); portedMobs still leaves out a mob whose class is not ported, should a case name one.
-- The custom tiles (DemonSpawnerRoom.CustomFloor, WeakFloorRoom.HiddenWell) are compared like
-- everything else since the tiles package is ported (#90).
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
for line in string.gmatch(fs.readFile("tests/fixtures/room_paint_special_b.txt"), "[^\r\n]+") do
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

-- the oracle's spawns(): itemsToSpawn by case
local function spawns(level: any, k: number)
	local m = k % 4
	if m == 1 then
		level:addItemToSpawn(Class.make(J.Gold, 10 + k))
	elseif m == 2 then
		level:addItemToSpawn(Class.make(J.TrinketCatalyst))
		level:addItemToSpawn(Class.make(J.PotionOfStrength))
	elseif m == 3 then
		level:addItemToSpawn(Class.make(J.ScrollOfUpgrade))
		level:addItemToSpawn(Class.make(J.StoneOfIntuition))
		level:addItemToSpawn(Class.make(J.PotionOfStrength))
		level:addItemToSpawn(Class.make(J.Gold, 5))
	end
end

-- the oracle's alchemyPages(): the first `found` pages of the alchemy guide found, the others not
local function alchemyPages(k: number)
	local guide = J.Document.ALCHEMY_GUIDE
	local pages = {}
	for _, page in guide:pageNames() do
		table.insert(pages, page)
	end
	local counts = { 0, #pages - 5, #pages - 1 }
	local found = counts[k % 3 + 1]
	for i, page in pages do
		guide:deletePage(page)
		if i - 1 < found then
			guide:findPage(page)
		end
	end
end

-- the oracle's door(): one door on the side (0 left, 1 top, 2 right, 3 bottom) to an EmptyRoom
local function door(room: any, side: number): string
	local Random, Room, Point = J.Random, J.Room, J.Point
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
	local d = Class.make(Room.Door, p)
	room.connected:put(other, d)
	other.connected:put(room, d)
	room.neigbours:add(other)
	other.neigbours:add(room)
	return `{p.x}:{p.y}:{simple(other)}`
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
	local T = J.Terrain
	local others = { Class.make(J.EmptyRoom), Class.instantiate(cls) }
	local terrains = { T.EMPTY, T.CHASM, T.REGION_DECO }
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

-- the oracle's merges(): merge() through the door with a 3-cell rect across it, for the room's own
-- class and an EmptyRoom standing in for the door's room, for EMPTY and CHASM; a token is the rect's
-- cells and the door's cell after the merge, with "+n" when n other cells changed
local function merges(room: any, cls: any, level: any): string
	if room.connected:isEmpty() then
		return "-"
	end
	local keys, doorList = {}, {}
	for k, d in room.connected do
		table.insert(keys, k)
		table.insert(doorList, d)
	end
	local d = doorList[1]
	local rect
	if d.x == room.left or d.x == room.right then
		rect = Class.make(J.Rect, d.x, d.y - 1, d.x + 1, d.y + 2)
	else
		rect = Class.make(J.Rect, d.x - 1, d.y, d.x + 2, d.y + 1)
	end
	local partners = { Class.instantiate(cls), Class.make(J.EmptyRoom) }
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
			local dc = level:pointToCell(d)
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

-- the oracle's connects(): connect() of a fresh room at the bounds to an EmptyRoom, an EntranceRoom
-- and an ExitRoom beside its right edge
local function connects(room: any, cls: any): string
	local others = { Class.make(J.EmptyRoom), Class.make(J.EntranceRoom), Class.make(J.ExitRoom) }
	local out = ""
	for _, o in others do
		local r = Class.instantiate(cls)
		r:set(room.left, room.top, room.right, room.bottom)
		o:set(room.right, room.top, room.right + 6, room.bottom)
		out ..= if r:connect(o) then "1" else "0"
	end
	return out
end

-- the oracle's item(): class/quantity/level/cursed/cursedKnown/extra
local function item(it: any): string
	local extra = "-"
	if Class.isA(it, J.Weapon) then
		extra = "e=" .. (if it.enchantment ~= nil then simple(it.enchantment) else "-")
	elseif Class.isA(it, J.Armor) then
		extra = "g=" .. (if it.glyph ~= nil then simple(it.glyph) else "-")
	elseif Class.isA(it, J.Wand) then
		extra = `c={it.curCharges}.{it.maxCharges}`
	elseif Class.isA(it, J.Key) then
		extra = `d={it.depth}`
	elseif Class.isA(it, J.DocumentPage) then
		extra = `p={it:page()}`
	end
	local b = function(v: boolean): number
		return if v then 1 else 0
	end
	return `{simple(it)}/{it:quantity()}/{it:level()}/{b(it.cursed)}/{b(it.cursedKnown)}/{extra}`
end

local function heapsOf(level: any): string
	local heaps = {}
	for _, cell in level.heaps:keyArray() do
		local h = level.heaps:get(cell)
		local s = `{cell}:{h.type:name()}:{if h.haunted then 1 else 0}:{if h.autoExplored then 1 else 0}`
		for _, it in h.items do
			s ..= ":" .. item(it)
		end
		table.insert(heaps, s)
	end
	return list(heaps)
end

local function mobsOf(level: any): string
	local ms = {}
	for _, m in level.mobs do
		table.insert(ms, m)
	end
	table.sort(ms, function(a, b)
		return a.pos < b.pos
	end)
	local mobs = {}
	for _, m in ms do
		local s = `{simple(m)}@{m.pos}:{if m.state ~= nil then simple(m.state) else "-"}:{m.HP}/{m.HT}`
		if Class.isA(m, J.Mimic) then
			for _, it in m.items do
				s ..= ":" .. item(it)
			end
		end
		if Class.isA(m, J.Statue) then
			s ..= ":w=" .. item(m._weapon)
		end
		if Class.isA(m, J.ArmoredStatue) then
			s ..= ":a=" .. item(m._armor)
		end
		table.insert(mobs, s)
	end
	return list(mobs)
end

local function blobsOf(level: any): string
	local blobs = {}
	for _, bl in level.blobs:values() do
		local cells = {}
		if bl.cur ~= nil then
			for c = 0, bl.cur.length - 1 do
				if bl.cur[c] ~= 0 then
					table.insert(cells, `{c}={bl.cur[c]}`)
				end
			end
		end
		local s = `{simple(bl)}:{bl.volume}:{if #cells == 0 then "-" else table.concat(cells, ";")}`
		if Class.isA(bl, J.SacrificialFire) then
			s ..= ":" .. (if bl.prize ~= nil then item(bl.prize) else "-")
		end
		table.insert(blobs, s)
	end
	table.sort(blobs)
	return list(blobs)
end

-- what the port prints for case k of its class, in the fixture's fields
local function paintCase(w: { string }, k: number): { string }
	local cls = J[w[2]]
	local width = tonumber(w[3]) :: number
	local height = tonumber(w[4]) :: number
	local side = tonumber(w[5]) :: number
	local seed = tonumber(w[6]) :: number
	local depth = tonumber(w[7]) :: number
	local head = { "R", w[2], w[3], w[4], w[5], w[6], w[7] }
	local Random = J.Random
	J.Dungeon.depth = depth
	-- a fresh hero, as Dungeon.init makes one before any level
	J.Dungeon.hero = Class.make(J.Hero)
	Random.pushGenerator(seed)
	local ok, res = pcall(function(): { string }
		J.Generator.fullReset()
		J.Statistics.spawnersAlive = 0
		alchemyPages(k)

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
		spawns(level, k)

		local room = Class.instantiate(cls)
		if not room:forceSize(width, height) then
			return { "N", w[2], w[3], w[4], w[5], w[6], w[7], "size" }
		end
		room:setPos(4, 4)
		local ds = door(room, side)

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
		table.insert(out, heapsOf(level))
		table.insert(out, mobsOf(level))
		local plants = {}
		for _, cell in level.plants:keyArray() do
			table.insert(plants, `{cell}:{simple(level.plants:get(cell))}`)
		end
		table.insert(out, list(plants))
		local tiles = {}
		for _, t in level.customTiles do
			table.insert(tiles, `{simple(t)}:{t.tileX}:{t.tileY}:{t.tileW}:{t.tileH}`)
		end
		for _, t in level.customWalls do
			table.insert(tiles, `wall.{simple(t)}:{t.tileX}:{t.tileY}:{t.tileW}:{t.tileH}`)
		end
		table.insert(out, list(tiles))
		table.insert(out, blobsOf(level))
		local spawn = {}
		for _, it in level.itemsToSpawn do
			table.insert(spawn, item(it))
		end
		table.insert(out, list(spawn))
		table.insert(out, `spawnersAlive={J.Statistics.spawnersAlive}`)
		table.insert(out, tostring(Random.Int()))
		-- what the painters and builders ask of the painted room; nothing above draws after this
		table.insert(out, placements(room, level))
		table.insert(out, merging(room, cls, level))
		table.insert(out, merges(room, cls, level))
		table.insert(out, connects(room, cls))
		return out
	end)
	Random.popGenerator()
	if not ok then
		error(`{w[2]} {width}x{height} side {side} seed {seed}: {res}`, 0)
	end
	return res
end

local FIELDS = {
	"",
	"class",
	"width",
	"height",
	"side",
	"seed",
	"depth",
	"bounds",
	"door",
	"map",
	"door type",
	"heaps",
	"mobs",
	"plants",
	"custom tiles",
	"blobs",
	"itemsToSpawn",
	"level fields",
	"next Random.Int()",
	"canPlace* per point",
	"canMerge per edge point",
	"merge through the door",
	"connect to Empty, Entrance, Exit",
}
local MOBS, TILES, FIELDS_AT = 13, 15, 18

-- the fixture's mobs field without the entries of mob classes not ported yet, and how many it drops
local function portedMobs(field: string): (string, number)
	if field == "-" then
		return field, 0
	end
	local kept, dropped = {}, 0
	for entry in string.gmatch(field, "[^,]+") do
		local name = string.match(entry, "^(%u[%w]*)@") :: string
		if J.has(name) then
			table.insert(kept, entry)
		else
			dropped += 1
		end
	end
	return list(kept), dropped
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

tests["the fixture holds the 17 room classes of the package, and each is ported"] = function()
	check(#order == 17, `17 room classes in the fixture, found {#order}`)
	for _, name in order do
		check(J.has(name), name .. " is not ported")
	end
end

-- the profile both sides paint under: the intro over, every adventurer's guide page found and read
local function setup()
	J.SPDSettings.intro(false)
	local guide = J.Document.ADVENTURERS_GUIDE
	for _, page in guide:pageNames() do
		guide:findPage(page)
		guide:readPage(page)
	end
	J.Dungeon.challenges = 0
end

for _, name in order do
	tests[name .. " paints as the original"] = function()
		setup()
		for k, w in byClass[name] do
			local got = paintCase(w, k - 1)
			local want = table.clone(w)
			local skip = {}
			local mobs, dropped = portedMobs(want[MOBS] or "-")
			if dropped > 0 then
				-- a mob whose class is not ported: not made, spawnersAlive not counted; see the header
				want[MOBS] = mobs
				skip[FIELDS_AT] = true
			end
			check(got[1] == want[1], `{name} {w[3]}x{w[4]} seed {w[6]}: {got[1]} vs {want[1]}`)
			for i = 2, #want do
				if not skip[i] then
					check(
						got[i] == want[i],
						`{name} {w[3]}x{w[4]} side {w[5]} seed {w[6]} depth {w[7]}: {FIELDS[i]}\n got  {got[i]}\n want {want[i]}`
					)
				end
			end
		end
		J.Dungeon.hero = nil
	end
end

-- The custom tile field the rooms are compared on holds the original's DemonSpawnerRoom floors and
-- hidden wells, so the comparison above covers them.
tests["the compared custom tiles include CustomFloor and HiddenWell"] = function()
	local seen = {}
	for _, w in cases do
		if w[1] == "R" and w[TILES] ~= nil then
			for name in string.gmatch(w[TILES], "(%u[%w]*):") do
				seen[name] = true
			end
		end
	end
	check(seen.CustomFloor and seen.HiddenWell, "the fixture's custom tiles name CustomFloor and HiddenWell")
	check(J.DemonSpawnerRoom.customFloor() ~= nil and J.WeakFloorRoom.hiddenWell() ~= nil, "both classes are made")
end

-- Notes.java: case DISTANT_WELL: return Messages.get(WeakFloorRoom.HiddenWell.class, "desc"); the
-- text is levels.properties' weakfloorroom$hiddenwell.desc. The oracle does not cover the journal, so
-- the original's text is written here as its messages file has it.
tests["the journal describes a distant well with the hidden well's text"] = function()
	local Notes = J.Notes
	local record = Class.make(Notes.LandmarkRecord, Notes.Landmark.DISTANT_WELL, 3)
	local want = "You can just make out a well in the depths below, perhaps there is something down there?"
	local got = record:desc()
	check(got == want, `DISTANT_WELL desc: {got}`)
end

-- The static nested CustomTilemap classes resolve by name as Java's reflection does, before any room
-- is painted, so that a saved custom tile is revived. With CustomTilemap ported both are made as
-- their room loads.
tests["the rooms' custom tile classes resolve by name"] = function()
	local prefix = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special."
	for _, n in { { "WeakFloorRoom", "HiddenWell" }, { "DemonSpawnerRoom", "CustomFloor" } } do
		local outer = J[n[1]]
		local byName = Class.byName(prefix .. n[1] .. "$" .. n[2])
		check(byName == rawget(outer, n[2]), `{n[1]}${n[2]} by name`)
		check((byName ~= nil) == J.has("CustomTilemap"), `{n[1]}${n[2]} made iff CustomTilemap is ported`)
	end
end

return tests
