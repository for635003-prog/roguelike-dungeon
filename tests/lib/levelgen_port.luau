-- Runs the port's new-game path as tools/oracle/levelgen/LevelGenOracle.java runs the original's,
-- and gives what it prints, as the table the fixture decodes to: the run starts from the
-- fixture's seed and profile, Dungeon.init and Dungeon.newLevel make floors 1 to 5, and each floor
-- is dumped when newLevel returns (map, flags, rooms, doors, transitions, traps, plants, heaps,
-- mobs, blobs, custom tiles, generator blocks and the run's state). The same lines of the scenes
-- run between floors as in the oracle (Level.beforeTransition, Actor.fixTime, Mob.holdAllies,
-- Dungeon.saveAll, switchLevel). tools/oracle/levelgen/README.md has the format.
--
-- The generator blocks are traced as the oracle traces them: every pushGenerator ... popGenerator
-- of a section, its start and end states and its draws (calls to next(bits)). Their `at` (the
-- original's class, method and line) is not known here; compare() takes it from the fixture.
local L = require("./load")
local J = L.shared("J")
local Class = J.Class
local Long = J.Long

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon."
local TWO24 = 16777216
local TWO53 = 2 ^ 53

local M = {}

-- ---------- generator tracing ----------

local Random = J.Random
local JRandom = Random.JRandom

local origNext = JRandom.next
local origPush = Random.pushGenerator
local origPop = Random.popGenerator
local origReset = Random.resetGenerators

-- the section being recorded: its phases, and the stack of open ones (with their generators)
local section: any = nil
local open: { any } = {}

local function stateOf(g: any): number
	return g.shi * TWO24 + g.slo
end

local function drawsOf(g: any): number
	return rawget(g, "_draws") or 0
end

local function close(p: any, how: string)
	local g = p.gen
	p.out.draws = drawsOf(g)
	p.out["end"] = stateOf(g)
	local under = p.under
	p.out.parentDraws = drawsOf(under) - (p.underBase or 0)
	p.out.parentState = stateOf(under)
	p.out.closedBy = how
end

local function install(unseeded: string)
	local uhi, ulo = Long.parse(unseeded)
	JRandom.unseeded = function()
		return JRandom.fromLong(uhi, ulo)
	end
	-- java.util.Collections' own static generator, which the oracle seeds the same way
	J.Collections.r = JRandom.fromLong(uhi, ulo)
	JRandom.next = function(self: any, bits: number): number
		rawset(self, "_draws", drawsOf(self) + 1)
		return origNext(self, bits)
	end
	Random.pushGenerator = function(seed: any?, lo: number?)
		local under = Random._top()
		origPush(seed, lo)
		if section == nil then
			return
		end
		local g = Random._top()
		local parent = open[#open]
		local p = {
			gen = g,
			under = under,
			-- a block pushed on the base counts the base's draws since the section began
			underBase = if parent == nil then section.baseStart else 0,
			out = {
				n = #section.phases + 1,
				parent = if parent then parent.out.n else 0,
				depth = (if parent then parent.out.depth else 1) + 1,
				seeded = seed ~= nil,
				start = stateOf(g),
			},
		}
		table.insert(section.phases, p.out)
		table.insert(open, p)
	end
	Random.popGenerator = function()
		local p = table.remove(open)
		if p ~= nil then
			close(p, "pop")
		end
		origPop()
	end
	Random.resetGenerators = function()
		while #open > 0 do
			close(table.remove(open) :: any, "resetGenerators")
		end
		origReset()
		if section ~= nil then
			section.base = Random._top()
			section.baseStart = drawsOf(section.base)
		end
	end
	origReset()
end

local function begin(): any
	section = { phases = {}, base = Random._top(false) }
	section.baseStart = drawsOf(section.base)
	open = {}
	return section
end

local function finish(s: any): (any, number)
	section = nil
	return s.phases, drawsOf(s.base) - s.baseStart
end

-- ---------- values as the dump writes them ----------

-- the original's class name without the package prefix
local function name(cls: any): string
	local n = Class.name(cls)
	if string.sub(n, 1, #PREFIX) == PREFIX then
		return string.sub(n, #PREFIX + 1)
	end
	return n
end
M.name = name

local Json = J.Json
local MASKED = { set_id = true }
local UNORDERED = { item_types_discovered = true }

-- a Json value of the port as the oracle's canon() prints it, decoded
local function plain(v: any): any
	if v == nil or v == Json.NULL then
		return nil
	elseif type(v) == "table" and Class.isA(v, Json.Object) then
		local out = {}
		for _, k in v:keys() do
			if MASKED[k] then
				out[k] = "*"
			elseif UNORDERED[k] then
				local list = plain(v:get(k))
				table.sort(list, function(a, b)
					return tostring(a) < tostring(b)
				end)
				out[k] = list
			else
				out[k] = plain(v:opt(k))
			end
		end
		return out
	elseif type(v) == "table" and Class.isA(v, Json.Array) then
		local out = {}
		for i = 0, v:length() - 1 do
			out[i + 1] = plain(v:opt(i))
		end
		return out
	elseif type(v) == "table" and v.hi ~= nil and v.lo ~= nil then
		local s = Long.toString(v.hi, v.lo)
		local n = tonumber(s) :: number
		return if math.abs(n) > TWO53 then s else n
	end
	return v
end
M.plain = plain

-- A fixture's text read as the port's Json reads it, which rounds every number correctly (Lune's
-- JSON decoder can be one ulp off: docs/PORTING.md section 8), as plain tables.
function M.decode(text: string): any
	return plain(Json.decode(text))
end

-- what Bundle.put(key, object) stores for a Bundlable, as plain tables
local function bundleOf(o: any): any
	local b = Class.make(J.Bundle)
	local ok, err = pcall(b.put, b, "o", o)
	if not ok then
		error(`{Class.name(Class.of(o))}: {err}`, 0)
	end
	return plain(b.data:opt("o"))
end
M.bundleOf = bundleOf

-- the run-wide state that carries from floor to floor, as Dungeon.saveGame stores it
local function runState(withLabels: boolean): any
	local Bundle = J.Bundle
	local b = Class.make(Bundle)
	local limDrops = Class.make(Bundle)
	J.Dungeon.LimitedDrops.store(limDrops)
	b:put("limited_drops", limDrops)
	local quests = Class.make(Bundle)
	J.Ghost.Quest.storeInBundle(quests)
	J.view("Wandmaker").Quest.storeInBundle(quests)
	J.view("Blacksmith").Quest.storeInBundle(quests)
	J.view("Imp").Quest.storeInBundle(quests)
	b:put("quests", quests)
	J.SpecialRoom.storeRoomsInBundle(b)
	J.SecretRoom.storeRoomsInBundle(b)
	J.Statistics.storeInBundle(b)
	J.Generator.storeInBundle(b)
	if withLabels then
		J.Scroll.save(b)
		J.Potion.save(b)
		J.Ring.save(b)
	end
	return plain(b.data)
end

-- ---------- one floor ----------

-- the flag arrays, then what the level saves as rows of 0 and 1
local ROWS = {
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
	"visited",
	"mapped",
}
-- Level.storeInBundle's keys the floor lists elsewhere (LevelGenOracle.LEVEL_BUNDLE_ELSEWHERE)
local LEVEL_BUNDLE_ELSEWHERE = {
	"map",
	"visited",
	"mapped",
	"transitions",
	"heaps",
	"plants",
	"traps",
	"customTiles",
	"customTerrain",
	"customWalls",
	"mobs",
	"blobs",
}

local function enumName(e: any): any
	return if e == nil then nil else e:name()
end

local function sortedBy(list: any, key: (any) -> any): { any }
	local out = {}
	for _, x in list do
		table.insert(out, x)
	end
	-- stable: ties keep their order (Java's List.sort is stable)
	for i = 2, #out do
		local x = out[i]
		local j = i - 1
		while j >= 1 and key(x) < key(out[j]) do
			out[j + 1] = out[j]
			j -= 1
		end
		out[j + 1] = x
	end
	return out
end

local function tilemaps(list: any): { any }
	local out = {}
	for _, t in list do
		table.insert(out, {
			class = name(Class.of(t)),
			tileX = t.tileX,
			tileY = t.tileY,
			tileW = t.tileW,
			tileH = t.tileH,
			bundle = bundleOf(t),
		})
	end
	return out
end

local function floor(level: any, levelSeed: string, phases: any, baseDraws: number): any
	local Dungeon = J.Dungeon
	local w, h = level:width(), level:height()
	local f: any = {
		depth = Dungeon.depth,
		branch = Dungeon.branch,
		level = name(Class.of(level)),
		levelSeed = levelSeed,
		feeling = enumName(level.feeling),
		width = w,
		height = h,
		viewDistance = level.viewDistance,
		locked = level.locked,
		entrance = level:entrance(),
		exit = level:exit(),
	}
	f.map = {}
	for y = 0, h - 1 do
		local row = {}
		for x = 0, w - 1 do
			row[x + 1] = level.map[x + y * w]
		end
		f.map[y + 1] = row
	end
	for _, flag in ROWS do
		local a = level[flag]
		local rows = {}
		for y = 0, h - 1 do
			local r = table.create(w)
			for x = 0, w - 1 do
				r[x + 1] = if a[x + y * w] then "1" else "0"
			end
			rows[y + 1] = table.concat(r)
		end
		f[flag] = rows
	end

	f.levelBundle = bundleOf(level)
	for _, k in LEVEL_BUNDLE_ELSEWHERE do
		f.levelBundle[k] = nil
	end

	local isRegular = Class.isA(level, J.RegularLevel)
	local index = {}
	local rooms = if isRegular then level._rooms else nil
	if rooms ~= nil then
		for i = 0, rooms:size() - 1 do
			index[rooms:get(i)] = i
		end
	end
	local function roomAt(cell: number): number
		if not isRegular then
			return -1
		end
		local r = level:room(cell)
		return if r == nil then -1 else (index[r] or -1)
	end
	if isRegular then
		f.roomEntrance = index[level.roomEntrance] or -1
		f.roomExit = index[level.roomExit] or -1
		local doorIndex = {}
		local doors, roomLines = {}, {}
		for _, r in rooms do
			for k, d in r.connected do
				if d ~= nil and doorIndex[d] == nil then
					doorIndex[d] = #doors
					table.insert(doors, {
						i = #doors,
						cell = level:pointToCell(d),
						x = d.x,
						y = d.y,
						type = enumName(d.type),
						rooms = { index[r], index[k] or -1 },
					})
				end
			end
			local connected, neighbours = {}, {}
			for k, d in r.connected do
				table.insert(connected, { index[k] or -1, if d == nil then nil else doorIndex[d] })
			end
			for _, n in r.neigbours do
				table.insert(neighbours, index[n] or -1)
			end
			local sizeCat = if Class.isA(r, J.StandardRoom) and r.sizeCat ~= nil then r.sizeCat:name() else nil
			table.insert(roomLines, {
				i = index[r],
				class = name(Class.of(r)),
				left = r.left,
				top = r.top,
				right = r.right,
				bottom = r.bottom,
				sizeCat = sizeCat,
				connected = connected,
				neighbours = neighbours,
			})
		end
		f.rooms = roomLines
		f.doors = doors
	end

	f.transitions = {}
	for _, t in level.transitions do
		table.insert(f.transitions, {
			type = enumName(t.type),
			cell = t:cell(),
			left = t.left,
			top = t.top,
			right = t.right,
			bottom = t.bottom,
			destDepth = t.destDepth,
			destBranch = t.destBranch,
			destType = enumName(t.destType),
		})
	end

	local byPos = function(x: any): number
		return x.pos
	end
	f.traps = {}
	for _, t in sortedBy(level.traps:valueList(), byPos) do
		table.insert(f.traps, {
			cell = t.pos,
			room = roomAt(t.pos),
			class = name(Class.of(t)),
			visible = t.visible,
			active = t.active,
			bundle = bundleOf(t),
		})
	end
	f.plants = {}
	for _, p in sortedBy(level.plants:valueList(), byPos) do
		table.insert(f.plants, { cell = p.pos, room = roomAt(p.pos), class = name(Class.of(p)), bundle = bundleOf(p) })
	end
	f.heaps = {}
	for _, hp in sortedBy(level.heaps:valueList(), byPos) do
		local items = {}
		for _, it in hp.items do
			table.insert(items, name(Class.of(it)))
		end
		table.insert(f.heaps, {
			cell = hp.pos,
			room = roomAt(hp.pos),
			type = enumName(hp.type),
			items = items,
			bundle = bundleOf(hp),
		})
	end
	f.mobs = {}
	local mobs = sortedBy(level.mobs, function(m: any): any
		return string.format("%09d %s", m.pos, Class.name(Class.of(m)))
	end)
	for _, m in mobs do
		table.insert(f.mobs, { cell = m.pos, room = roomAt(m.pos), class = name(Class.of(m)), bundle = bundleOf(m) })
	end
	f.blobs = {}
	for _, bl in
		sortedBy(level.blobs:values(), function(x: any): string
			return Class.name(Class.of(x))
		end)
	do
		table.insert(f.blobs, { class = name(Class.of(bl)), volume = bl.volume, bundle = bundleOf(bl) })
	end
	f.customTiles = tilemaps(level.customTiles)
	f.customTerrain = tilemaps(level.customTerrain)
	f.customWalls = tilemaps(level.customWalls)

	f.rng = phases
	f.baseDraws = baseDraws
	f.run = runState(false)
	return f
end

-- ---------- the run ----------

-- The adventurer's guide as the dump's header holds it: page name -> 0 not found, 1 found, 2 read.
local function guidePages(): any
	local Document = J.Document
	local guide = Document.ADVENTURERS_GUIDE
	local out = {}
	for _, page in guide:pageNames() do
		out[page] = if guide:isPageRead(page)
			then Document.READ
			elseif guide:isPageFound(page) then Document.FOUND
			else Document.NOT_FOUND
	end
	return out
end

-- Makes the run a fixture records (its seed or seed text, profile and unseeded generator) and
-- returns what the oracle would print for it: the header fields that come from the run, `init`
-- and `floors`, and `levels`, the floors' Level objects (not part of the dump). A fixture made with
-- --seed-text has the text typed as its customSeed.
function M.run(d: any): any
	local seedText = if d.customSeed ~= "" then d.customSeed else nil
	local Dungeon = J.Dungeon
	local SPDSettings = J.SPDSettings
	local GamesInProgress = J.GamesInProgress
	local Document = J.Document
	local Journal = J.Journal

	-- a fresh profile: an empty settings file and an empty save directory
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	J.FileUtils.setDefaultFileProperties(J.FileUtils.MemoryStore.new(), "")
	Journal.unload()

	-- the platform, as the oracle sets it up (desktop/build.gradle's appVersionName and Code)
	J.Game.version = "4.0.3"
	J.Game.versionCode = 932

	install(d.unseeded)
	local init = begin()

	if d.profile == "returning" then
		SPDSettings.intro(false)
		for _, page in Document.ADVENTURERS_GUIDE:pageNames() do
			Document.ADVENTURERS_GUIDE:findPage(page)
			Document.ADVENTURERS_GUIDE:readPage(page)
		end
		Journal.saveGlobal(true)
		Journal.unload()
	end

	-- TitleScene (no games in progress): Play
	GamesInProgress.selectedClass = nil
	GamesInProgress.curSlot = 1

	-- HeroSelectScene.create, then the Warrior is picked
	Dungeon.hero = nil
	J.Badges.loadGlobal()
	Journal.loadGlobal()
	GamesInProgress.selectedClass = J.HeroClass.WARRIOR
	GamesInProgress.randomizedClass = false

	-- the start button
	Dungeon.hero = nil
	Dungeon.daily = false
	Dungeon.dailyReplay = false
	if seedText ~= nil then
		SPDSettings.customSeed(seedText)
		Dungeon.initSeed()
	else
		Dungeon.customSeedText = ""
		Dungeon.seed = tonumber(d.seed) :: number
	end

	local out: any = {
		seed = string.format("%.0f", Dungeon.seed),
		customSeed = Dungeon.customSeedText,
		intro = SPDSettings.intro(),
		guidePages = guidePages(),
	}

	-- InterlevelScene's loader, mode DESCEND, hero == null: descend()
	J.Actor.fixTime()
	J.Mob.clearHeldAllies()
	Dungeon.init()
	local initPhases, initBase = finish(init)
	out.init = { rng = initPhases, baseDraws = initBase, run = runState(true) }

	out.floors = {}
	-- the levels themselves, for specs that go on with them (not part of the dump)
	out.levels = {}
	local level = nil
	local LevelTransition = J.LevelTransition
	local first = 1
	local destType = nil
	if d.from ~= nil then
		-- A fixture made with --from starts deeper: the original made the floors above it and saved
		-- the game on the way down (Dungeon.saveAll). The port loads that game file, as a continued
		-- game does (Dungeon.loadGame), and goes down from there. The oracle's --reload checks that
		-- this gives the original's floors; loading draws from the base generator, which is seeded
		-- from the clock and never drawn while a floor is made, so its state is put back after it.
		first = d.from.depth
		J.FileUtils.bundleToFile(GamesInProgress.gameFile(GamesInProgress.curSlot), J.Bundle.read(d.from.game))
		local base = Random._top()
		local shi, slo, draws = base.shi, base.slo, rawget(base, "_draws")
		Dungeon.loadGame(GamesInProgress.curSlot)
		base.shi, base.slo = shi, slo
		rawset(base, "_draws", draws)
		Dungeon.depth = d.from.depth
		Dungeon.branch = d.from.branch
		destType = LevelTransition.Type.valueOf(d.from.destType)
	end
	for depth = first, first + #d.floors - 1 do
		local exit = nil
		if depth > first then
			exit = level:getTransition(LevelTransition.Type.REGULAR_EXIT)
			J.Level.beforeTransition()
			J.Actor.fixTime()
			J.Mob.holdAllies(Dungeon.level)
			Dungeon.saveAll()
			Dungeon.depth = exit.destDepth
			Dungeon.branch = exit.destBranch
		end

		local seed = Dungeon.seedCurDepth()
		local levelSeed = Long.toString(seed.hi, seed.lo)

		local sec = begin()
		level = Dungeon.newLevel()
		local phases, baseDraws = finish(sec)

		Dungeon.level = level
		table.insert(out.floors, floor(level, levelSeed, phases, baseDraws))
		table.insert(out.levels, level)
		Dungeon.level = nil

		if depth == 1 then
			Dungeon.switchLevel(level, -1)
		else
			local dest = level:getTransition(if exit ~= nil then exit.destType else destType)
			Dungeon.switchLevel(level, dest:cell())
		end
	end
	return out
end

return M
