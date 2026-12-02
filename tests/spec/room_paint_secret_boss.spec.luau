-- The secret rooms (RatKingRoom and SecretArtilleryRoom to SecretWellRoom) and the sewer boss rooms
-- (the four Goo arenas, SewerBossEntranceRoom, SewerBossExitRoom) paint what the original paints,
-- against tests/fixtures/room_paint_secret_boss.txt from tools/oracle/RoomPaintSecretBossOracle.java
-- (the original compiled unchanged, run headless; bash tools/oracle/run-room-paint-secret-boss.sh).
-- Each room class is painted at every size it allows: a secret room with its one door on two sides
-- per size (every side, repeated, for the classes with few sizes), a boss room with 1-4 doors drawn
-- as tools/oracle/RoomPaintOracle.java draws them, under three or more seeds per size; each case
-- under its own seed and a depth from 1 to 23. Each case is replayed here exactly as the oracle
-- builds it: Dungeon.depth, a fresh hero, Maze.allowDiagonals = true, Random.pushGenerator(seed),
-- Generator.fullReset(), a 32x32 SewerLevel of walls with a Gold in itemsToSpawn for odd cases, the
-- room forced to the size and moved to (4, 4), the doors drawn to EmptyRooms, PathFinder's map size
-- set to 7x7, then paint(level). Compared: the map, the doors and their types, heaps (cell, type,
-- haunted, autoExplored, and per item its class, quantity, level, cursed, cursedKnown and
-- enchantment, glyph, wand charges or key depth), mobs by cell (class, AI state, HP/HT, a bee's pot
-- cell and holder), traps (class, visible, active), plants, level transitions (cell, type, bounds),
-- custom tiles, terrain and walls, blobs (class, volume, every cell's amount), itemsToSpawn after the
-- paint, the static fields painting sets (PathFinder's map size, Maze.allowDiagonals) and the
-- generator's next Int(). Then what the painters and builders ask of the painted room:
-- canPlaceWater, Grass, Trap, Item and Character at every point of its bounds; canMerge at every
-- edge point with an EmptyRoom and a room of its own class, for EMPTY, CHASM and REGION_DECO;
-- merge() through the first door with its own class and an EmptyRoom standing in for the door's
-- room, for EMPTY and CHASM; and connect() of a fresh room at the same bounds to an EmptyRoom, an
-- EntranceRoom, an ExitRoom and a SewerBossEntranceRoom beside it. SecretSummoningRoom is painted
-- again at every size with a TrapMechanism of level 0-3 in the hero's backpack (layout
-- "<side>m<level>"), so that some of its traps are revealed (revealHiddenTrapChance 0.1f-0.4f).
--
-- What the oracle reaches but this port cannot yet, or no run of the original repeats:
-- - The custom tiles (RatKingRoom's Carpet, RatKingRoomDeco, RatKingStatues and StatueOverhang,
--   GooBossRoom.GooNest, SewerBossExitRoom's SewerExit and SewerExitOverhang) are compared like
--   everything else since the tiles package is ported (#90); every class the field names must
--   resolve, the nested ones through their room's accessor (RatKingRoom.ratKingRoomDeco() and the
--   like).
-- - SecretLaboratoryRoom and SecretLibraryRoom pick their potion and scroll classes from a HashMap
--   keyed by Class, which Java walks in identity-hash order and no run repeats (docs/PORTING.md
--   section 8). Their draws match; the class each draw names cannot, so in those two rooms the
--   class of every potion and scroll in a heap is masked on both sides. Everything else of the
--   rooms (the energy crystals, cells, quantities, the next draw) is compared, and what does not
--   hang on the order is checked on both sides: 2-3 classes, pairwise distinct, each a key of the
--   room's chances; and over 1500 paints each class is picked as often as its weight says.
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
for line in string.gmatch(fs.readFile("tests/fixtures/room_paint_secret_boss.txt"), "[^\r\n]+") do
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

-- the oracle's link(): a door at p to an EmptyRoom set beside the edge
local function link(room: any, p: any)
	local other = Class.make(J.EmptyRoom)
	if p.x == room.left then
		other:set(p.x - 6, p.y - 3, p.x, p.y + 3)
	elseif p.y == room.top then
		other:set(p.x - 3, p.y - 6, p.x + 3, p.y)
	elseif p.x == room.right then
		other:set(p.x, p.y - 3, p.x + 6, p.y + 3)
	else
		other:set(p.x - 3, p.y, p.x + 3, p.y + 6)
	end
	local d = Class.make(J.Room.Door, p)
	room.connected:put(other, d)
	other.connected:put(room, d)
	room.neigbours:add(other)
	other.neigbours:add(room)
end

-- the oracle's onSide(): a point on the side (0 left, 1 top, 2 right, 3 bottom), off the corners
local function onSide(room: any, side: number): any
	local Random, Point = J.Random, J.Point
	if side == 0 then
		return Class.make(Point, room.left, Random.IntRange(room.top + 1, room.bottom - 1))
	elseif side == 1 then
		return Class.make(Point, Random.IntRange(room.left + 1, room.right - 1), room.top)
	elseif side == 2 then
		return Class.make(Point, room.right, Random.IntRange(room.top + 1, room.bottom - 1))
	else
		return Class.make(Point, Random.IntRange(room.left + 1, room.right - 1), room.bottom)
	end
end

local function doorList(room: any): string
	local out = {}
	for r, d in room.connected do
		table.insert(out, `{d.x}:{d.y}:{simple(r)}`)
	end
	return list(out)
end

-- the oracle's door(): one door on the side, drawn again while canConnect(p) refuses it
local function door(room: any, side: number): string
	local p
	repeat
		p = onSide(room, side)
	until room:canConnect(p)
	link(room, p)
	return doorList(room)
end

-- the oracle's doors(): 1-4 doors away from the corners and from each other, 100 tries
local function doors(room: any): string
	local Random, Room = J.Random, J.Room
	local n = 1 + Random.Int(4)
	n = math.max(n, room:minConnections(Room.ALL))
	n = math.min(n, room:maxConnections(Room.ALL))
	local perSide = { 0, 0, 0, 0 }
	local placed = {}
	local t = 0
	while t < 100 and #placed < n do
		local side = Random.Int(4)
		local p = onSide(room, side)
		if room:canConnect(p) and perSide[side + 1] < room:maxConnections(side + 1) then
			local near = false
			for _, q in placed do
				if math.abs(q.x - p.x) <= 1 and math.abs(q.y - p.y) <= 1 then
					near = true
				end
			end
			if not near then
				link(room, p)
				perSide[side + 1] += 1
				table.insert(placed, p)
			end
		end
		t += 1
	end
	return doorList(room)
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

-- the oracle's merges(): merge() through the first door with a 3-cell rect across it, for the room's own
-- class and an EmptyRoom standing in for the door's room, for EMPTY and CHASM; a token is the rect's
-- cells and the door's cell after the merge, with "+n" when n other cells changed
local function merges(room: any, cls: any, level: any): string
	if room.connected:isEmpty() then
		return "-"
	end
	local keys, doorsAt = {}, {}
	for k, d in room.connected do
		table.insert(keys, k)
		table.insert(doorsAt, d)
	end
	local d = doorsAt[1]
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
				room.connected:put(if i == 1 then partner else k, doorsAt[i])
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
				room.connected:put(k, doorsAt[i])
			end
		end
	end
	return list(out)
end

-- the oracle's connects(): connect() of a fresh room at the bounds to an EmptyRoom, an EntranceRoom,
-- an ExitRoom and a SewerBossEntranceRoom beside its right edge
local function connects(room: any, cls: any): string
	local others = {
		Class.make(J.EmptyRoom),
		Class.make(J.EntranceRoom),
		Class.make(J.ExitRoom),
		Class.make(J.SewerBossEntranceRoom),
	}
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
		if Class.isA(m, J.Bee) then
			s ..= `:pot={m:potPos()}.{m:potHolderID()}`
		end
		table.insert(mobs, s)
	end
	return list(mobs)
end

local function trapsOf(level: any): string
	local traps = {}
	for _, cell in level.traps:keyArray() do
		local t = level.traps:get(cell)
		table.insert(traps, `{cell}:{simple(t)}:{if t.visible then 1 else 0}:{if t.active then 1 else 0}`)
	end
	return list(traps)
end

local function transitionsOf(level: any): string
	local trans = {}
	for _, t in level.transitions do
		table.insert(trans, `{t:cell()}:{t.type:name()}:{t.left}.{t.top}.{t.right}.{t.bottom}`)
	end
	return list(trans)
end

local function tilesOf(level: any): string
	local tiles = {}
	for _, t in level.customTiles do
		table.insert(tiles, `{simple(t)}:{t.tileX}:{t.tileY}:{t.tileW}:{t.tileH}`)
	end
	for _, t in level.customTerrain do
		table.insert(tiles, `terrain.{simple(t)}:{t.tileX}:{t.tileY}:{t.tileW}:{t.tileH}`)
	end
	for _, t in level.customWalls do
		table.insert(tiles, `wall.{simple(t)}:{t.tileX}:{t.tileY}:{t.tileW}:{t.tileH}`)
	end
	return list(tiles)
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
		table.insert(blobs, `{simple(bl)}:{bl.volume}:{if #cells == 0 then "-" else table.concat(cells, ";")}`)
	end
	table.sort(blobs)
	return list(blobs)
end

-- a 32x32 SewerLevel of walls, with what Level.create resets before each build
local function newLevel(): any
	local level = Class.make(J.SewerLevel)
	level.transitions = Class.make(J.ArrayList)
	level.mobs = Class.make(J.HashSet)
	level.heaps = Class.make(J.SparseArray)
	level.blobs = Class.make(J.HashMap)
	level.plants = Class.make(J.SparseArray)
	level.traps = Class.make(J.SparseArray)
	level.customTiles = Class.make(J.ArrayList)
	level.customTerrain = Class.make(J.ArrayList)
	level.customWalls = Class.make(J.ArrayList)
	level:setSize(W, H)
	return level
end

-- what the port prints for case k of its class, in the fixture's fields
local function paintCase(w: { string }, k: number): { string }
	local cls = J[w[2]]
	local width = tonumber(w[3]) :: number
	local height = tonumber(w[4]) :: number
	-- "<side>m<level>": one door on the side, a TrapMechanism of that level in the hero's backpack
	local side, mechLevel = string.match(w[5], "^(%d+)m(%d+)$")
	local layout = tonumber(side or w[5]) :: number
	local mech = if mechLevel ~= nil then tonumber(mechLevel) :: number else -1
	local seed = tonumber(w[6]) :: number
	local depth = tonumber(w[7]) :: number
	local head = { "R", w[2], w[3], w[4], w[5], w[6], w[7] }
	local Random, PathFinder, Maze = J.Random, J.PathFinder, J.Maze
	J.Dungeon.depth = depth
	-- a fresh hero, as Dungeon.init makes one before any level
	J.Dungeon.hero = Class.make(J.Hero)
	if mech >= 0 then
		local t = Class.make(J.TrapMechanism)
		t:level(mech)
		J.Dungeon.hero.belongings.backpack.items:add(t)
	end
	Maze.allowDiagonals = true
	Random.pushGenerator(seed)
	local ok, res = pcall(function(): { string }
		J.Generator.fullReset()

		local level = newLevel()
		if k % 2 == 1 then
			level:addItemToSpawn(Class.make(J.Gold, 10 + k))
		end

		local room = Class.instantiate(cls)
		if not room:forceSize(width, height) then
			return { "N", w[2], w[3], w[4], w[5], w[6], w[7], "size" }
		end
		room:setPos(4, 4)
		local ds = if layout < 4 then door(room, layout) else doors(room)

		-- a map size no room uses, so that SecretMazeRoom's reset to the level's shows
		PathFinder.setMapSize(7, 7)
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
		table.insert(out, trapsOf(level))
		local plants = {}
		for _, cell in level.plants:keyArray() do
			table.insert(plants, `{cell}:{simple(level.plants:get(cell))}`)
		end
		table.insert(out, list(plants))
		table.insert(out, transitionsOf(level))
		table.insert(out, tilesOf(level))
		table.insert(out, blobsOf(level))
		local spawn = {}
		for _, it in level.itemsToSpawn do
			table.insert(spawn, item(it))
		end
		table.insert(out, list(spawn))
		local pf = if PathFinder.distance == nil then -1 else PathFinder.distance.length
		table.insert(out, `pf={pf}:diag={if Maze.allowDiagonals then 1 else 0}`)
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
		error(`{w[2]} {width}x{height} layout {layout} seed {seed}: {res}`, 0)
	end
	return res
end

local FIELDS = {
	"",
	"class",
	"width",
	"height",
	"layout",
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
	"itemsToSpawn",
	"static fields",
	"next Random.Int()",
	"canPlace* per point",
	"canMerge per edge point",
	"merge through the door",
	"connect to Empty, Entrance, Exit, SewerBossEntrance",
}
local HEAPS, TILES = 12, 17

-- the rooms whose potion and scroll classes Java picks in identity-hash order (see the header)
local IDENTITY_ORDERED = { SecretLaboratoryRoom = true, SecretLibraryRoom = true }

-- a heaps field with the class of every potion and scroll masked
local function maskConsumables(field: string): string
	return (string.gsub(field, ":Potion%w*/", ":?/"):gsub(":Scroll%w*/", ":?/"))
end

-- the custom tile classes nested in a room, by simple name: the outer room and the accessor that
-- makes the class (nil while CustomTilemap is not ported). J.has indexes module files only, so it
-- never finds a nested class.
local NESTED_TILES: { [string]: { string } } = {
	RatKingRoomDeco = { "RatKingRoom", "ratKingRoomDeco" },
	RatKingStatues = { "RatKingRoom", "ratKingStatues" },
	StatueOverhang = { "RatKingRoom", "statueOverhang" },
	GooNest = { "GooBossRoom", "gooNest" },
	SewerExit = { "SewerBossExitRoom", "sewerExit" },
	SewerExitOverhang = { "SewerBossExitRoom", "sewerExitOverhang" },
}

-- the class a custom tile entry of the fixture names: a room's nested class, or a module of its own
-- (Carpet, tiles.custom); nil while it is not ported
local function tileClass(name: string): any
	local nested = NESTED_TILES[name]
	if nested ~= nil then
		return J[nested[1]][nested[2]]()
	end
	return if J.has(name) then J[name] else nil
end

local function tileNames(field: string): { string }
	local names = {}
	if field ~= "-" then
		for entry in string.gmatch(field, "[^,]+") do
			local name = string.match(entry, "^%l+%.(%u[%w]*):") or string.match(entry, "^(%u[%w]*):")
			table.insert(names, name :: string)
		end
	end
	return names
end

-- true when every custom tile class the field names is ported
local function tilesPorted(field: string): boolean
	for _, name in tileNames(field) do
		if tileClass(name) == nil then
			return false
		end
	end
	return true
end

-- the potion and scroll classes the two rooms pick from (SecretLaboratoryRoom.potionChances,
-- SecretLibraryRoom.scrollChances), with their weights
local CONSUMABLE_CHANCES: { [string]: { [string]: number } } = {
	SecretLaboratoryRoom = {
		PotionOfHealing = 1,
		PotionOfMindVision = 2,
		PotionOfFrost = 3,
		PotionOfLiquidFlame = 3,
		PotionOfToxicGas = 3,
		PotionOfHaste = 4,
		PotionOfInvisibility = 4,
		PotionOfLevitation = 4,
		PotionOfParalyticGas = 4,
		PotionOfPurity = 4,
		PotionOfExperience = 6,
	},
	SecretLibraryRoom = {
		ScrollOfIdentify = 1,
		ScrollOfRemoveCurse = 2,
		ScrollOfMirrorImage = 3,
		ScrollOfRecharging = 3,
		ScrollOfTeleportation = 3,
		ScrollOfLullaby = 4,
		ScrollOfMagicMapping = 4,
		ScrollOfRage = 4,
		ScrollOfRetribution = 4,
		ScrollOfTerror = 4,
		ScrollOfTransmutation = 6,
	},
}

-- the potion and scroll classes of a heaps field, in heap order
local function consumables(field: string): { string }
	local out = {}
	for cls in string.gmatch(field, ":(%u%w*)/") do
		if string.match(cls, "^Potion") or string.match(cls, "^Scroll") then
			table.insert(out, cls)
		end
	end
	return out
end

-- what does not hang on the identity-hash order: 2-3 classes, pairwise distinct (each pick zeroes its
-- chance), each one of the room's keys (no trinket held, so no exotic swap)
local function checkPicks(name: string, picks: { string }, what: string)
	check(#picks == 2 or #picks == 3, `{what}: {#picks} picked`)
	local seen = {}
	for _, cls in picks do
		check(CONSUMABLE_CHANCES[name][cls] ~= nil, `{what}: {cls} is not a key of the room's chances`)
		check(not seen[cls], `{what}: {cls} picked twice`)
		seen[cls] = true
	end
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

tests["the fixture holds the 19 room classes of the package, and each is ported"] = function()
	check(#order == 19, `19 room classes in the fixture, found {#order}`)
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
			check(
				want[TILES] == nil or tilesPorted(want[TILES]),
				`{name}: a custom tile class of {want[TILES]} is not made`
			)
			if IDENTITY_ORDERED[name] and got[1] == "R" then
				local what = `{name} {w[3]}x{w[4]} seed {w[6]}`
				checkPicks(name, consumables(want[HEAPS]), what .. " (original)")
				checkPicks(name, consumables(got[HEAPS]), what)
			end
			if IDENTITY_ORDERED[name] then
				want[HEAPS] = maskConsumables(want[HEAPS])
				got[HEAPS] = maskConsumables(got[HEAPS])
			end
			check(got[1] == want[1], `{name} {w[3]}x{w[4]} seed {w[6]}: {got[1]} vs {want[1]}`)
			for i = 2, #want do
				if not skip[i] then
					check(
						got[i] == want[i],
						`{name} {w[3]}x{w[4]} layout {w[5]} seed {w[6]} depth {w[7]}: {FIELDS[i]}\n got  {got[i]}\n want {want[i]}`
					)
				end
			end
		end
		J.Dungeon.hero = nil
	end
end

-- The static nested CustomTilemap classes resolve by name as Java's reflection does, before any room
-- is painted, so that a saved custom tile is revived. With CustomTilemap ported all are made as
-- their room loads.
tests["the rooms' custom tile classes resolve by name"] = function()
	local prefix = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms."
	for _, n in
		{
			{ "secret", "RatKingRoom", "RatKingRoomDeco" },
			{ "secret", "RatKingRoom", "RatKingStatues" },
			{ "secret", "RatKingRoom", "StatueOverhang" },
			{ "sewerboss", "GooBossRoom", "GooNest" },
			{ "sewerboss", "SewerBossExitRoom", "SewerExit" },
			{ "sewerboss", "SewerBossExitRoom", "SewerExitOverhang" },
		}
	do
		local outer = J[n[2]]
		local byName = Class.byName(prefix .. n[1] .. "." .. n[2] .. "$" .. n[3])
		check(byName == rawget(outer, n[3]), `{n[2]}${n[3]} by name`)
		check((byName ~= nil) == J.has("CustomTilemap"), `{n[2]}${n[3]} made iff CustomTilemap is ported`)
	end
end

-- The custom tiles are compared as soon as the classes they name exist: each name in the fixture
-- resolves through the room that keeps it, and with that room's accessor giving a class the field
-- counts as ported (the accessor is swapped for the check and put back).
tests["the custom tile comparison turns on once the tile classes exist"] = function()
	local names = {}
	for _, w in cases do
		if w[1] == "R" then
			for _, name in tileNames(w[TILES]) do
				names[name] = w[TILES]
			end
		end
	end
	for _, name in
		{ "RatKingRoomDeco", "RatKingStatues", "StatueOverhang", "GooNest", "SewerExit", "SewerExitOverhang" }
	do
		check(names[name] ~= nil, name .. " is in the fixture's custom tiles")
	end
	for name, field in names do
		local nested = NESTED_TILES[name]
		check(nested ~= nil or name == "Carpet", name .. " resolves to a room's nested class or a module")
		if nested ~= nil then
			local outer = J[nested[1]]
			local accessor = outer[nested[2]]
			local sentinel = {}
			outer[nested[2]] = function()
				return sentinel
			end
			local single = string.match(field, "[^,]*" .. name .. ":[^,]*") :: string
			local ok, res = pcall(tilesPorted, single)
			outer[nested[2]] = accessor
			check(ok and res == true, `{name}: a tile of a made class counts as ported`)
			check(tileClass(name) == accessor(), name .. " resolves through " .. nested[1] .. "." .. nested[2])
		end
	end
end

-- The TrapMechanism cases reach the branch that reveals a trap: some traps are visible, as in the
-- original, and the summoning rooms without a trinket hide every trap.
tests["SecretSummoningRoom reveals traps only with a TrapMechanism held"] = function()
	local revealed, held = 0, 0
	for _, w in cases do
		if w[2] == "SecretSummoningRoom" and w[1] == "R" then
			local n = select(2, string.gsub(w[14], ":SummoningTrap:1:", ""))
			if string.find(w[5], "m", 1, true) then
				held += 1
				revealed += n
			else
				check(n == 0, `SecretSummoningRoom seed {w[6]}: a trap revealed with no trinket`)
			end
		end
	end
	check(held == 64, `64 cases with a TrapMechanism, found {held}`)
	check(revealed > 0, "no trap revealed in the TrapMechanism cases")
end

-- P(class c is among n picks) when n classes are drawn by weight, each pick zeroing its weight
local function inclusion(weights: { [string]: number }, n: number): { [string]: number }
	local p: { [string]: number } = {}
	for c in weights do
		p[c] = 0
	end
	local function walk(left: { [string]: number }, taken: { string }, prob: number)
		if #taken == n then
			for _, c in taken do
				p[c] += prob
			end
			return
		end
		local sum = 0
		for _, v in left do
			sum += v
		end
		for c, v in left do
			if v > 0 then
				local rest = table.clone(left)
				rest[c] = 0
				local more = table.clone(taken)
				table.insert(more, c)
				walk(rest, more, prob * v / sum)
			end
		end
	end
	walk(weights, {}, 1)
	return p
end

-- The weights, which the masked comparison above cannot see: over many paints each class is picked
-- as often as its weight says, within four standard deviations.
tests["SecretLaboratoryRoom and SecretLibraryRoom pick by the original's weights"] = function()
	setup()
	local RUNS = 1500
	for name, weights in CONSUMABLE_CHANCES do
		local byN = { inclusion(weights, 2), inclusion(weights, 3) }
		local count: { [string]: number } = {}
		local expected: { [string]: number } = {}
		local variance: { [string]: number } = {}
		for c in weights do
			count[c], expected[c], variance[c] = 0, 0, 0
		end
		local cls = J[name]
		for run = 1, RUNS do
			J.Dungeon.depth = 1 + run % 20
			J.Dungeon.hero = Class.make(J.Hero)
			J.Random.pushGenerator(7000000 + run)
			local ok, res = pcall(function(): { string }
				local level = newLevel()
				local room = Class.instantiate(cls)
				room:forceSize(room:minWidth(), room:minHeight())
				room:setPos(4, 4)
				door(room, run % 4)
				room:paint(level)
				return consumables(heapsOf(level))
			end)
			J.Random.popGenerator()
			check(ok, `{name} run {run}: {res}`)
			local picks = res :: { string }
			checkPicks(name, picks, `{name} run {run}`)
			for _, c in picks do
				count[c] += 1
			end
			for c, p in byN[#picks - 1] do
				expected[c] += p
				variance[c] += p * (1 - p)
			end
		end
		for c in weights do
			local sd = math.sqrt(variance[c])
			check(
				math.abs(count[c] - expected[c]) <= 4 * sd,
				`{name}: {c} picked {count[c]} times in {RUNS}, expected {string.format("%.1f", expected[c])}`
			)
		end
	end
	J.Dungeon.hero = nil
end

return tests
