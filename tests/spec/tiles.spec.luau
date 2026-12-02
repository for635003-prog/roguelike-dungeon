-- The tiles package against the original: tests/fixtures/tiles.txt, printed by
-- tools/oracle/TilesOracle.java (the original compiled unchanged, run headless), holds what the
-- original's tilemaps, fog of war and custom tiles make of floors 1-5 of levelgen seeds 1, 2, 3, 8
-- and 13. Both sides rebuild each floor from the same levelgen fixture (the original's own floor:
-- map, flags, traps, plants, custom tiles, depth, branch) and set up the tile variance from its seed
-- as GameScene does. Compared per floor:
-- - the tile variance, and every cell's tile in DungeonTerrainTilemap, DungeonWallsTilemap,
--   GridTileMap (grid setting 0 and 2), WallOcclusionTilemap, RaisedTerrainTilemap,
--   TerrainFeaturesTilemap and WallBlockingTilemap;
-- - the flat visuals of every terrain id 0-40 (DungeonTerrainTilemap.tile, TerrainFeaturesTilemap.tile;
--   a terrain with none throws on both sides), the trap and plant visuals' frames, the world
--   coordinate helpers and screenToTile through a camera, with and without wall assist;
-- - three sets of seen cells (random, random with two areas changed, and explored around the
--   entrance): WallBlockingTilemap made over them and updated by area, and FogOfWar's pixmap pixel by
--   pixel after a full update, after updates of three dirty areas, and at brightness 1;
-- - one cell changed (a door opened, high grass trampled, a hidden trap found): each tilemap's
--   tiles in the 5 x 5 cells around it after updateMapCell (updateArea for the blockers), and the
--   dirty rectangle each one marked;
-- - every custom tile on the floors, and every custom tile class of the sewers made by hand through
--   each overload of pos, setRect and Carpet.overrideTile (and a Carpet saved and restored): create()
--   (position, width, tiles), image, allowWater, name and desc of every tile.
-- Not reached headless: drawing (the presenter draws the textures, docs/DECISIONS.md A3), discover()
-- and growPlant(), whose tweeners only fade and scale an image over the map.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon."

-- ---------- the fixture ----------

type Floor = { file: string, depth: number, w: number, h: number, lines: { { string } }, raw: { string } }

local floors: { Floor } = {}
do
	local cur: Floor? = nil
	for line in string.gmatch(fs.readFile("tests/fixtures/tiles.txt"), "[^\r\n]+") do
		local w = {}
		for t in string.gmatch(line, "%S+") do
			table.insert(w, t)
		end
		if w[1] == "F" then
			cur = {
				file = w[2],
				depth = tonumber(w[3]) :: number,
				w = tonumber(w[4]) :: number,
				h = tonumber(w[5]) :: number,
				lines = {},
				raw = {},
			}
			table.insert(floors, cur :: Floor)
		else
			local f = cur :: Floor
			table.insert(f.lines, w)
			table.insert(f.raw, line)
		end
	end
end

-- "a,b*3,c" back to the values, as text
local function unrle(s: string): { string }
	local out = {}
	for item in string.gmatch(s, "[^,]+") do
		local v, n = string.match(item, "^(.-)%*(%d+)$")
		if v then
			for _ = 1, tonumber(n) :: number do
				table.insert(out, v)
			end
		else
			table.insert(out, item)
		end
	end
	return out
end

local function arr(a: any, n: number): { string }
	local out = table.create(n)
	for i = 0, n - 1 do
		out[i + 1] = tostring(a[i])
	end
	return out
end

-- the first difference between two lists, or nil
local function diff(got: { string }, want: { string }, w: number?): string?
	if #got ~= #want then
		return `{#got} values, want {#want}`
	end
	for i = 1, #want do
		if got[i] ~= want[i] then
			local at = if w then ` (x {(i - 1) % w}, y {(i - 1) // w})` else ""
			return `at {i - 1}{at}: {got[i]}, want {want[i]}`
		end
	end
	return nil
end

local levelFiles: { [string]: any } = {}
local function levelFile(name: string): any
	local d = levelFiles[name]
	if d == nil then
		d = serde.decode("json", fs.readFile("tests/fixtures/levels/" .. name))
		levelFiles[name] = d
	end
	return d
end

local function floorOf(name: string, depth: number): any
	for _, f in levelFile(name).floors do
		if f.depth == depth then
			return f
		end
	end
	error(`no depth {depth} in {name}`)
end

local FLAGS = {
	"passable",
	"losBlocking",
	"flamable",
	"secret",
	"solid",
	"avoid",
	"water",
	"pit",
	"openSpace",
	"discoverable",
}

-- a custom tile's saved bundle (ints and int arrays) as a Bundle; an empty array decodes as an
-- empty table, which JSON could not tell from an object if it were encoded again
local function bundleOf(saved: any): any
	local b = Class.make(J.Bundle)
	for k, v in saved do
		if k == "__className" then
			continue
		elseif type(v) == "table" then
			b:put(k, J.JArray.from(v))
		else
			b:put(k, v)
		end
	end
	return b
end

-- the floor as TilesOracle.build makes it
local function build(fl: any): any
	local level = Class.make(Class.byName(PREFIX .. fl.level))
	local w, h = fl.width, fl.height
	level:setSize(w, h)
	for y = 0, h - 1 do
		local row = fl.map[y + 1]
		for x = 0, w - 1 do
			level.map[x + y * w] = row[x + 1]
		end
	end
	for _, flag in FLAGS do
		-- a new array, as the oracle sets each flag field (setSize makes some, buildFlagMaps the rest)
		local a = J.JArray.new(w * h, false)
		level[flag] = a
		for y = 0, h - 1 do
			local row = fl[flag][y + 1]
			for x = 0, w - 1 do
				a[x + y * w] = string.sub(row, x + 1, x + 1) == "1"
			end
		end
	end
	level.plants = Class.make(J.SparseArray)
	level.traps = Class.make(J.SparseArray)
	level.customTiles = Class.make(J.ArrayList)
	level.customTerrain = Class.make(J.ArrayList)
	level.customWalls = Class.make(J.ArrayList)
	level.mobs = Class.make(J.HashSet)
	level.heaps = Class.make(J.SparseArray)
	level.blobs = Class.make(J.HashMap)
	level.transitions = Class.make(J.ArrayList)
	for _, t in fl.traps do
		local trap = Class.make(Class.byName(PREFIX .. t.class))
		trap.pos = t.cell
		trap.visible = t.visible
		trap.active = t.active
		level.traps:put(trap.pos, trap)
	end
	for _, p in fl.plants do
		local plant = Class.make(Class.byName(PREFIX .. p.class))
		plant.pos = p.cell
		level.plants:put(plant.pos, plant)
	end
	J.Dungeon.level = level
	for _, list in { "customTiles", "customTerrain", "customWalls" } do
		for _, c in fl[list] do
			local t = Class.make(Class.byName(PREFIX .. c.class))
			t:restoreFromBundle(bundleOf(c.bundle))
			level[list]:add(t)
		end
	end
	return level
end

local function seedOf(s: string): any
	return J.Long.box(J.Long.parse(s))
end

local function setup(f: Floor): any
	local fl = floorOf(f.file, f.depth)
	local level = build(fl)
	J.Dungeon.depth = fl.depth
	J.Dungeon.branch = fl.branch
	J.PathFinder.setMapSize(level:width(), level:height())
	J.DungeonTileSheet.setupVariance(level:length(), seedOf(fl.levelSeed))
	return level, fl
end

-- ---------- what the oracle printed, line by line ----------

-- Reads the floor's lines in order, as the oracle printed them; `problems` collects differences.
local function reader(f: Floor)
	local r = { i = 0, problems = {} }
	function r.next(kind: string): { string }
		r.i += 1
		local w = f.lines[r.i]
		check(w ~= nil and w[1] == kind, `{f.file} depth {f.depth}: line {r.i} is {w and w[1]}, want {kind}`)
		return w
	end
	function r.raw(): string
		return f.raw[r.i]
	end
	function r.peek(): string?
		local w = f.lines[r.i + 1]
		return w and w[1]
	end
	function r.note(what: string, d: string?)
		if d ~= nil and #r.problems < 15 then
			table.insert(r.problems, `{what}: {d}`)
		end
	end
	function r.same(what: string, got: string, want: string)
		if got ~= want then
			r.note(what, `got {got}, want {want}`)
		end
	end
	return r
end

local function rectOf(r: any): string
	return `{r.left} {r.top} {r.right} {r.bottom}`
end

local fstr = Jm.fstr

local function frameOf(img: any): string
	if img == nil then
		return "null"
	end
	local r = img:frame()
	return `{fstr(r.left)} {fstr(r.top)} {fstr(r.right)} {fstr(r.bottom)}`
end

local function applySet(level: any, digits: string)
	for i = 0, #digits - 1 do
		local v = string.byte(digits, i + 1) - 48
		level.heroFOV[i] = bit32.band(v, 1) ~= 0
		level.visited[i] = bit32.band(v, 2) ~= 0
		level.mapped[i] = bit32.band(v, 4) ~= 0
	end
end

-- the fog pixmap as TilesOracle.printFog writes it: a palette in order of first use, then runs
local function fogOf(fog: any, w: number, h: number): string
	local p = fog._texture._bitmap
	local palette, letters, n = {}, {}, 0
	local out = {}
	local last, run = "", 0
	for y = 0, h * 2 - 1 do
		for x = 0, w * 2 - 1 do
			local c = p:getPixel(x, y)
			local ch = letters[c]
			if ch == nil then
				ch = string.char(97 + n)
				n += 1
				letters[c] = ch
				table.insert(palette, string.format("%08x", c))
			end
			if ch == last then
				run += 1
			else
				if run > 0 then
					table.insert(out, last .. run)
				end
				last, run = ch, 1
			end
		end
	end
	table.insert(out, last .. run)
	return table.concat(palette, ",") .. " " .. table.concat(out)
end

local function firstCell(level: any, terrain: number): number
	for i = 0, level:length() - 1 do
		if level.map[i] == terrain and (terrain ~= J.Terrain.SECRET_TRAP or level.traps:get(i) ~= nil) then
			return i
		end
	end
	return -1
end

local function textOf(s: string?): string
	return if s == nil then "<null>" else (string.gsub(s, "\n", "\\n"))
end

-- create(), then image, allowWater, name and desc of every tile (TilesOracle.custom)
local function custom(r: any, list: string, i: number, t: any)
	local v = t:create()
	local w = r.next("CT")
	local where = `{list} {i}`
	r.same(where .. " class", w[4], string.sub(Class.of(t).__fullName, #PREFIX + 1))
	r.same(where .. " rect", `{w[5]} {w[6]} {w[7]} {w[8]}`, `{t.tileX} {t.tileY} {t.tileW} {t.tileH}`)
	r.same(where .. " vis", `{w[9]} {w[10]} {w[11]}`, `{fstr(v.x)} {fstr(v.y)} {v.mapWidth}`)
	r.note(where .. " data", diff(arr(v.data, v.data.length), unrle(w[12])))
	for y = 0, t.tileH - 1 do
		for x = 0, t.tileW - 1 do
			local ci = r.next("CI")
			local img = if t:image(x, y) ~= nil then "1" else "0"
			local water = if t:allowWater(x, y) then "1" else "0"
			r.same(`{where} image {x},{y}`, img .. " " .. water, ci[6] .. " " .. ci[7])
			r.next("CN")
			local text = string.match(r.raw(), "|(.*)$") :: string
			r.same(`{where} name {x},{y}`, textOf(t:name(x, y)) .. "|" .. textOf(t:desc(x, y)), text)
		end
	end
end

local function visualOrE(tm: any, pos: number, tile: number): string
	local ok, v = pcall(tm.getTileVisual, tm, pos, tile, true)
	if not ok then
		check(Jm.catches(v, "NullPointerException"), "flat visual threw " .. tostring(v))
		return "E"
	end
	return tostring(v)
end

-- TilesOracle.floor, step by step
local function replay(f: Floor, r: any)
	local Dungeon, Terrain, SPDSettings = J.Dungeon, J.Terrain, J.SPDSettings
	local DungeonTilemap = J.DungeonTilemap
	local level, fl = setup(f)
	local w, h, len = level:width(), level:height(), level:length()
	check(w == f.w and h == f.h, "floor size")

	r.note("tileVariance", diff(arr(J.DungeonTileSheet.tileVariance, len), unrle(r.next("V")[2]), w))

	SPDSettings.visualGrid(0)
	local terrain = Class.make(J.DungeonTerrainTilemap)
	local walls = Class.make(J.DungeonWallsTilemap)
	local grid = Class.make(J.GridTileMap)
	local occlusion = Class.make(J.WallOcclusionTilemap)
	local raised = Class.make(J.RaisedTerrainTilemap)
	local features = Class.make(J.TerrainFeaturesTilemap, level.plants, level.traps)
	local blocking = Class.make(J.WallBlockingTilemap)
	local function data(name: string, tm: any)
		local line = r.next("D")
		check(line[2] == name, `D {line[2]}, want {name}`)
		r.note(name, diff(arr(tm.data, len), unrle(line[3]), w))
	end
	data("terrain", terrain)
	data("walls", walls)
	data("grid", grid)
	data("occlusion", occlusion)
	data("raised", raised)
	data("features", features)
	data("blocking", blocking)
	SPDSettings.visualGrid(2)
	data("grid2", Class.make(J.GridTileMap))
	SPDSettings.visualGrid(0)

	local entrance, exit = fl.entrance, fl.exit
	for t = 0, 40 do
		local line = r.next("FLAT")
		r.same(
			`flat {t}`,
			visualOrE(terrain, entrance, t) .. " " .. visualOrE(features, entrance, t),
			line[3] .. " " .. line[4]
		)
	end
	for _, t in fl.traps do
		local line = r.next("TV")
		local trap = level.traps:get(t.cell)
		r.same(
			`trap visual {t.cell}`,
			frameOf(J.TerrainFeaturesTilemap.getTrapVisual(trap)),
			table.concat(line, " ", 3)
		)
	end
	for _, p in fl.plants do
		local line = r.next("PV")
		local plant = level.plants:get(p.cell)
		r.same(
			`plant visual {p.cell}`,
			frameOf(J.TerrainFeaturesTilemap.getPlantVisual(plant)),
			table.concat(line, " ", 3)
		)
	end
	for _, cell in { 0, entrance, exit, len - 1 } do
		local line = r.next("W")
		local a = DungeonTilemap.tileToWorld(cell)
		local b = DungeonTilemap.tileCenterToWorld(cell)
		local c = DungeonTilemap.raisedTileCenterToWorld(cell)
		local back = DungeonTilemap.worldToTile(Jm.f32(c.x + Jm.f32(3.7)), Jm.f32(c.y + Jm.f32(11.2)), w)
		r.same(
			`world {cell}`,
			`{cell} {fstr(a.x)} {fstr(a.y)} {fstr(b.x)} {fstr(b.y)} {fstr(c.x)} {fstr(c.y)} {back}`,
			table.concat(line, " ", 2)
		)
	end
	local cam = Class.make(J.Camera, 0, 0, 200, 150, 3)
	cam.scroll:set(13.5, 7.25)
	terrain._camera = cam
	for sx = 0, 599, 97 do
		for sy = 0, 449, 89 do
			local a = r.next("ST")
			r.same(`screenToTile {sx},{sy}`, tostring(terrain:screenToTile(sx, sy)), a[5])
			local b = r.next("ST")
			r.same(`screenToTile {sx},{sy} assisted`, tostring(terrain:screenToTile(sx, sy, true)), b[5])
		end
	end

	-- the fog and the wall blockers, for three sets of seen cells
	local function blockers(name: string, tm: any)
		local line = r.next("B")
		check(line[2] == name, `B {line[2]}, want {name}`)
		r.note("blocking " .. name, diff(arr(tm.data, len), unrle(line[3]), w))
		r.same("blocking " .. name .. " updated", rectOf(tm.updated), table.concat(line, " ", 4))
	end
	local function fogLine(name: string, fog: any)
		local line = r.next("FOG")
		check(line[2] == name, `FOG {line[2]}, want {name}`)
		local got = fogOf(fog, w, h)
		local want = line[3] .. " " .. line[4]
		if got ~= want then
			r.note("fog " .. name, `got {string.sub(got, 1, 120)}...\n want {string.sub(want, 1, 120)}...`)
		end
	end

	local setA = r.next("SET")[3]
	applySet(level, setA)
	blocking = Class.make(J.WallBlockingTilemap)
	blockers("A", blocking)
	local fog = Class.make(J.FogOfWar, w, h)
	fog:updateTexture(level.heroFOV, level.visited, level.mapped)
	fogLine("A", fog)

	local setC = r.next("SET")[3]
	applySet(level, setC)
	fog:updateFog(entrance, 2)
	fog:updateFog(exit, 3)
	fog:updateFogArea(1, 1, 4, 3)
	fog:updateTexture(level.heroFOV, level.visited, level.mapped)
	fogLine("C", fog)
	blocking.updated:setEmpty()
	blocking:updateArea(entrance, 2)
	blocking:updateArea(math.max(0, exit % w - 1), math.max(0, exit // w - 1), 3, 2)
	blockers("C", blocking)

	local setB = r.next("SET")[3]
	applySet(level, setB)
	SPDSettings.brightness(1)
	fog:updateFog()
	fog:updateTexture(level.heroFOV, level.visited, level.mapped)
	fogLine("B", fog)
	SPDSettings.brightness(0)
	blocking = Class.make(J.WallBlockingTilemap)
	blockers("B", blocking)

	-- one cell changed: a door opened, high grass trampled, a hidden trap found
	local maps = { terrain, walls, grid, occlusion, raised, features, blocking }
	local names = { "terrain", "walls", "grid", "occlusion", "raised", "features", "blocking" }
	local kinds = { "door", "grass", "trap" }
	local from = { Terrain.DOOR, Terrain.HIGH_GRASS, Terrain.SECRET_TRAP }
	for k = 1, 3 do
		local cell = firstCell(level, from[k])
		if cell < 0 then
			continue
		end
		local old = level.map[cell]
		if k == 1 then
			J.Level.set(cell, Terrain.OPEN_DOOR)
		elseif k == 2 then
			J.Level.set(cell, Terrain.GRASS)
		else
			level:discover(cell)
		end
		r.same(`change {kinds[k]}`, `{kinds[k]} {cell} {old} {level.map[cell]}`, table.concat(r.next("CH"), " ", 2))
		for _, tm in maps do
			tm.updated:setEmpty()
		end
		for m = 1, 6 do
			maps[m]:updateMapCell(cell)
		end
		blocking:updateArea(cell, 1)
		for m, tm in maps do
			local line = r.next("CD")
			check(line[2] == names[m], `CD {line[2]}, want {names[m]}`)
			local window = {}
			for dy = -2, 2 do
				for dx = -2, 2 do
					local x, y = cell % w + dx, cell // w + dy
					table.insert(
						window,
						if x < 0 or y < 0 or x >= w or y >= h then "x" else tostring(tm.data[x + y * w])
					)
				end
			end
			r.same(
				`{kinds[k]} {names[m]}`,
				rectOf(tm.updated) .. " " .. table.concat(window, ","),
				table.concat(line, " ", 3)
			)
		end
	end

	-- the custom tiles
	for _, list in { "customTiles", "customTerrain", "customWalls" } do
		local i = 0
		for _, t in level[list] do
			custom(r, list, i, t)
			i += 1
		end
	end
	Dungeon.level = nil
end

-- TilesOracle.synthetic: every custom tile class of the sewers made by hand on floor 1 of the first
-- file
local function synthetic(f: Floor, r: any)
	local Dungeon = J.Dungeon
	local fl = floorOf(floors[1].file, 1)
	local level = build(fl)
	local w = level:width()
	Dungeon.depth = 1
	Dungeon.branch = 0
	J.PathFinder.setMapSize(w, level:height())
	J.DungeonTileSheet.setupVariance(level:length(), seedOf(fl.levelSeed))
	local e = fl.entrance
	local ex = math.max(2, math.min(w - 3, e % w))
	local ey = math.max(2, math.min(level:height() - 3, e // w))
	check(f.w == w, "synthetic floor")

	local Carpet = J.Carpet
	local carpet = Class.make(Carpet)
	carpet:setRect((ey - 1) * w + ex - 1, (ey + 2) * w + ex + 2)
	carpet:overrideTile(0, 0, Carpet.CITY_STATUE)
	carpet:overrideTile(level, carpet.tileX + 1, carpet.tileY + 1, Carpet.CITY_PEDESTAL)
	carpet:overrideTile((ey + 1) * w + ex + 1, level, Carpet.SKIP)
	custom(r, "synthetic", 0, carpet)
	Dungeon.depth = 17
	custom(r, "synthetic", 1, carpet)
	Dungeon.depth = 1
	local b = Class.make(J.Bundle)
	carpet:storeInBundle(b)
	local back = Class.make(Carpet)
	back:restoreFromBundle(b)
	custom(r, "synthetic", 2, back)

	local rooms = PREFIX .. "levels.rooms."
	local nest = Class.make(Class.byName(rooms .. "sewerboss.GooBossRoom$GooNest"))
	nest:setRect(ex - 2, ey - 2, 5, 4)
	custom(r, "synthetic", 3, nest)
	nest:setRect(ex - 1, ey - 1, 4, 5)
	custom(r, "synthetic", 4, nest)

	local floor = Class.make(Class.byName(rooms .. "special.DemonSpawnerRoom$CustomFloor"))
	floor:setRect(ex - 2, ey - 2, 5, 5)
	custom(r, "synthetic", 5, floor)

	local well = Class.make(Class.byName(rooms .. "special.WeakFloorRoom$HiddenWell"))
	well:pos(ey * w + ex)
	custom(r, "synthetic", 6, well)

	local exitVis = Class.make(Class.byName(rooms .. "sewerboss.SewerBossExitRoom$SewerExit"))
	exitVis:pos(ey * w + ex - 1, level)
	custom(r, "synthetic", 7, exitVis)
	local overhang = Class.make(Class.byName(rooms .. "sewerboss.SewerBossExitRoom$SewerExitOverhang"))
	overhang:pos(ex - 1, ey - 2)
	custom(r, "synthetic", 8, overhang)

	local i = 9
	for _, n in { "RatKingRoomDeco", "RatKingStatues", "StatueOverhang" } do
		local t = Class.make(Class.byName(rooms .. "secret.RatKingRoom$" .. n))
		t:setRect(ex - 2, ey - 2, 5, 5)
		custom(r, "synthetic", i, t)
		i += 1
	end
	Dungeon.level = nil
end

local tests: { [string]: () -> () } = {}

tests["the fixture holds floors 1-5 of five seeds and the hand-made custom tiles"] = function()
	local seen = {}
	for _, f in floors do
		seen[f.file] = (seen[f.file] or 0) + 1
	end
	for _, s in { 1, 2, 3, 8, 13 } do
		check(seen[`seed-{s}.json`] == 5, `seed {s}: 5 floors`)
	end
	check(seen.synthetic == 1, "the synthetic floor")
end

for _, f in floors do
	local name = if f.file == "synthetic" then "custom tiles made by hand" else `{f.file} depth {f.depth}`
	tests[name .. " matches the original"] = function()
		local r = reader(f)
		local ok, err = pcall(if f.file == "synthetic" then synthetic else replay, f, r)
		J.Dungeon.level = nil
		J.SPDSettings.brightness(0)
		J.SPDSettings.visualGrid(0)
		check(ok, tostring(err))
		check(r.i == #f.lines, `{r.i} of {#f.lines} lines compared`)
		check(#r.problems == 0, `{name}:\n  ` .. table.concat(r.problems, "\n  "))
	end
end

return tests
