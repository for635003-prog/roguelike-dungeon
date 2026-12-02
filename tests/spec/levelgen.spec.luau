-- The level-generation fixtures (tests/fixtures/levels, printed by tools/oracle/run-levelgen.sh from
-- the compiled original) are whole and agree with each other and with the ported Random. What is
-- checked against the ported Random: each floor's seed; Dungeon.seedForDepth's block; the starts
-- of Dungeon.init's and Level.create's blocks; the start of every Generator block, which is one of
-- the run's category seeds; the start of every unseeded block; and in every block, its end and
-- the parent's state at its pop, which are its start and the parent's start stepped by the draws
-- recorded. compareFloor is how a port's floor is held against a fixture: it compares everything
-- except the item classes of heaps in the rooms the dump lists as identity-ordered. The format is
-- in tools/oracle/levelgen/README.md.
--
-- Then the port itself: for every full fixture, tests/lib/levelgen_port.luau runs the port's
-- new-game path as the oracle runs the original's (the same seed or seed text, profile and
-- unseeded generator; Dungeon.init, then Dungeon.newLevel for each floor the fixture has, 1 to 5,
-- or 1 to 10 for seeds 1-8 and the returning seeds 1-3, with the scenes' lines between them) and
-- dumps each floor the same way. Each floor must equal the fixture's under
-- compareFloor: the map and every flag array cell for cell, rooms, doors, transitions, traps,
-- plants, heaps, mobs and blobs with their bundles, every generator block (start, draws, end, and
-- where its parent stood) and the run's state after the floor; the header, Dungeon.init's blocks
-- and the run's state after it too. What the port cannot make yet is named in UNPORTED below, with
-- the class it waits for, and is held to be absent from the port's floors rather than skipped.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local Random = L.shared("watabou/utils/Random")
local Long = L.shared("java/Long")
local J = L.shared("J")
local Class = J.Class

local DIR = "tests/fixtures/levels"
local TWO24 = 16777216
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
-- Document.ADVENTURERS_GUIDE's pages in the document's order
local GUIDE_PAGES = {
	"Intro",
	"Examining",
	"Surprise_Attacks",
	"Identifying",
	"Food",
	"Alchemy",
	"Dieing",
	"Searching",
	"Strength",
	"Upgrades",
	"Looting",
	"Levelling",
	"Positioning",
	"Magic",
}
local PROFILES = {
	["first-install"] = { intro = true, page = 0 },
	returning = { intro = false, page = 2 },
}
local PLACE_EARLY_PAGES = "levels.rooms.standard.entrance.EntranceRoom.placeEarlyGuidePages:"

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local cache = {}
local function fixtures(mode: string): { [string]: any }
	if cache[mode] then
		return cache[mode]
	end
	local out = {}
	for _, name in fs.readDir(DIR) do
		if string.sub(name, -5) == ".json" then
			local d = serde.decode("json", fs.readFile(DIR .. "/" .. name))
			if d.mode == mode then
				out[name] = d
			end
		end
	end
	cache[mode] = out
	return out
end

-- the 48-bit state of the generator on top of the ported stack
local function topState(): number
	local g = Random._top()
	return g.shi * TWO24 + g.slo
end

-- a long from the dump: a number when it fits a double exactly, a decimal string when not
local function longText(v: any): string
	return if type(v) == "number" then string.format("%.0f", v) else v
end

-- What Random.pushGenerator(seed) starts in, for a seed given as a decimal string.
local function pushedState(seed: string): number
	local hi, lo = Long.parse(seed)
	Random.pushGenerator(hi, lo)
	local s = topState()
	Random.popGenerator()
	return s
end

-- A 48-bit state after `draws` calls to next(bits) of the ported java.util.Random.
local function advance(state: number, draws: number): number
	local g = setmetatable({ shi = state // TWO24, slo = state % TWO24 }, Random.JRandom)
	for _ = 1, draws do
		g:next(32)
	end
	return g.shi * TWO24 + g.slo
end

-- seed + 1 as a decimal string (Dungeon.init offsets the seed by one)
local function plusOne(seed: string): string
	local hi, lo = Long.parse(seed)
	return Long.toString(Long.add(hi, lo, 0, 1))
end

-- which run a dump is of: its seed, the profile the game started from and, for a dump made with
-- --from, the floor it starts at
local function key(d: any): string
	return `{d.seed} {d.profile}` .. if d.from ~= nil then ` from {d.from.depth} branch {d.from.branch}` else ""
end

local function eachFloor(fn: (string, any, any) -> ())
	for name, d in fixtures("full") do
		for _, f in d.floors do
			fn(name, d, f)
		end
	end
end

local function deepCopy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

local function diff(a: any, b: any, path: string, skip: { [string]: boolean }, out: { string })
	if skip[path] or #out >= 20 then
		return
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		if a ~= b then
			table.insert(out, `{path}: {tostring(a)} ~= {tostring(b)}`)
		end
		return
	end
	for k, x in a do
		diff(x, b[k], `{path}.{k}`, skip, out)
	end
	for k, x in b do
		if a[k] == nil then
			diff(nil, x, `{path}.{k}`, skip, out)
		end
	end
end

-- The differences between a floor as a fixture records it and a floor as a port makes it, as
-- paths (empty when they agree). Everything is compared except, in heaps whose room is one of
-- `identityOrdered` (rooms that pick item classes in Java's identity-hash order, which no seed
-- decides; docs/PORTING.md section 8), each item's class: the heap's `items` entries and its
-- bundle's items' `__className`. Their number, cells, heap types and every other field count.
-- `bagsDecided` is true from the floor of the first identity-ordered ShopRoom on: which bag it sold
-- is one of those classes, and the run's LimitedDrops counters of the four bags record it.
local SHOP = "levels.rooms.special.ShopRoom"
local BAG_DROPS = { "VELVET_POUCH", "SCROLL_HOLDER", "POTION_BANDOLIER", "MAGICAL_HOLSTER" }
local function compareFloor(expected: any, actual: any, identityOrdered: { string }, bagsDecided: boolean?): { string }
	local ordered = {}
	for _, cls in identityOrdered do
		ordered[cls] = true
	end
	local skip = {}
	if bagsDecided then
		for _, k in BAG_DROPS do
			skip[`.run.limited_drops.{k}`] = true
		end
	end
	for i, h in expected.heaps or {} do
		local room = expected.rooms and expected.rooms[h.room + 1]
		if room and ordered[room.class] then
			for k = 1, #h.items do
				skip[`.heaps.{i}.items.{k}`] = true
				skip[`.heaps.{i}.bundle.items.{k}.__className`] = true
			end
		end
	end
	local out = {}
	diff(expected, actual, "", skip, out)
	return out
end

-- every heap of a dump that lies in an identity-ordered room, as (floor, heap index)
local function identityHeaps(d: any): { { f: any, i: number } }
	local ordered = {}
	for _, cls in d.identityOrdered do
		ordered[cls] = true
	end
	local out = {}
	for _, f in d.floors do
		for i, h in f.heaps do
			if h.room >= 0 and ordered[f.rooms[h.room + 1].class] then
				table.insert(out, { f = f, i = i })
			end
		end
	end
	return out
end

local function holds(h: any, cls: string): boolean
	return table.find(h.items, cls) ~= nil
end

-- ---------- the port against the fixtures ----------

-- What the port's floors cannot hold yet, each with the class it waits for. While that class is
-- not ported, the fixture's entries are taken out and the port's must be empty (or missing);
-- once it is, they are compared like everything else.
local UNPORTED: { { class: string, run: string?, lists: { string }? } } = {
	-- the custom tiles (customTiles, customTerrain, customWalls) are compared since the tiles
	-- package is ported (#90)
	-- the quests of later chapters (Wandmaker, Blacksmith, Imp) are compared since their NPCs are
	-- ported (#110)
}

-- Takes out of a fixture's floor (or `init`) what UNPORTED names, checking the port has none of it.
local function dropUnported(where: string, expected: any, actual: any)
	for _, u in UNPORTED do
		if J.has(u.class) then
			continue
		end
		for _, list in u.lists or {} do
			if expected[list] ~= nil then
				check(actual[list] == nil or #actual[list] == 0, `{where}: {list} before {u.class} is ported`)
				expected[list] = {}
				actual[list] = {}
			end
		end
		if u.run ~= nil and expected.run ~= nil and expected.run.quests ~= nil then
			check(actual.run.quests[u.run] == nil, `{where}: quest {u.run} before {u.class} is ported`)
			expected.run.quests[u.run] = nil
		end
	end
end

-- The original's class, method and line that pushed a block: known to the oracle only.
local function takeAt(expected: { any }, actual: { any })
	for i, p in expected do
		if actual[i] ~= nil then
			actual[i].at = p.at
		end
	end
end

local function portMatches(name: string)
	local P = require("../lib/levelgen_port")
	local d = P.decode(fs.readFile(DIR .. "/" .. name))
	local got = P.run(d)
	local problems = {}
	local function note(where: string, list: { string })
		for _, x in list do
			if #problems < 12 then
				table.insert(problems, where .. x)
			end
		end
	end
	for _, k in { "seed", "customSeed", "intro" } do
		if d[k] ~= got[k] then
			table.insert(problems, `{k}: {tostring(d[k])} ~= {tostring(got[k])}`)
		end
	end
	note("guidePages", compareFloor(d.guidePages, got.guidePages, {}))
	takeAt(d.init.rng, got.init.rng)
	dropUnported(name .. " init", d.init, got.init)
	note("init", compareFloor(d.init, got.init, {}))
	check(#got.floors == #d.floors, name .. ": floors made")
	local bagsDecided = false
	for i, f in d.floors do
		local g = got.floors[i]
		takeAt(f.rng, g.rng)
		dropUnported(`{name} depth {f.depth}`, f, g)
		for _, r in f.rooms or {} do
			if r.class == SHOP and table.find(d.identityOrdered, SHOP) then
				bagsDecided = true
			end
		end
		note(`depth {f.depth}`, compareFloor(f, g, d.identityOrdered, bagsDecided))
	end
	check(#problems == 0, `{name}: the port differs from the original:\n  ` .. table.concat(problems, "\n  "))
end

-- A floor's save loads back into the same floor: Bundle.put of each level the port made from the
-- fixture's run, written as text, read back and stored again gives the same bundle (RegularLevel's
-- rooms with their doors, SewerBossLevel's exit room, every heap, mob, trap and plant). Java does
-- the same on loading a floor; StandardRoom's size category is not saved, and its re-roll on load
-- draws from a generator pushed here as the game's loader has its own.
--
-- The lists of placed things are compared sorted by cell: heaps, plants and traps are a libGDX
-- IntMap, whose order depends on the order the keys went in, so the original's own reload can
-- list them in another order; mobs are a HashSet of objects.
local function byCell(saved: any): any
	for _, k in { "heaps", "plants", "traps", "mobs" } do
		local list = saved.level[k]
		if list ~= nil then
			table.sort(list, function(a: any, b: any): boolean
				if a.pos ~= b.pos then
					return a.pos < b.pos
				end
				return a.__className < b.__className
			end)
		end
	end
	return saved
end

local function roundTrip(name: string)
	local P = require("../lib/levelgen_port")
	local d = P.decode(fs.readFile(DIR .. "/" .. name))
	local got = P.run(d)
	local Bundle = J.Bundle
	for i, level in got.levels do
		local where = `{name} depth {i}`
		-- Blob's save reads Dungeon.level, as the game's does
		J.Dungeon.level = level
		local b = Class.make(Bundle)
		b:put("level", level)
		local text = Bundle.write(b)
		-- the game loads a floor with no actors about (Dungeon.loadLevel calls Actor.clear first), so
		-- each mob keeps its id
		J.Actor.clear()
		Random.pushGenerator(i)
		local back = Bundle.read(text):get("level")
		Random.popGenerator()
		check(Class.of(back) == Class.of(level), where .. ": the level's class")
		local again = Class.make(Bundle)
		again:put("level", back)
		local same = compareFloor(byCell(P.decode(text)), byCell(P.decode(Bundle.write(again))), {})
		check(#same == 0, `{where}: {same[1]}`)
		-- rooms are RegularLevel's; PrisonBossLevel extends Level and has none
		if Class.isA(back, J.RegularLevel) then
			check(back.roomEntrance ~= nil and back.roomEntrance:isEntrance(), where .. ": the entrance room")
			if Class.isA(back, J.SewerBossLevel) then
				check(back.roomExit == back.roomEntrance, where .. ": the boss level's exit room is its entrance")
			elseif Class.isA(back, J.MiningLevel) then
				-- MiningLevel.initRooms makes an entrance and no exit: the way out is the entrance
				check(back.roomExit == nil, where .. ": the mining level has no exit room")
			else
				check(back.roomExit ~= nil and back.roomExit:isExit(), where .. ": the exit room")
			end
		end
		J.Dungeon.level = nil
	end
end

local tests = {
	["the fixtures are there: seeds 1, 2, 3 and others, both profiles, full and rooms"] = function()
		local full, rooms = fixtures("full"), fixtures("rooms")
		local have = {}
		local n = 0
		local caves = {}
		local halls = {}
		local city, impRooms = {}, 0
		-- the mining level (#140): runs by profile, and the Blacksmith quest types they cover
		local mines, mineTypes = {}, {}
		-- the vault (#148): runs by profile, and the floors its entrance was on
		local vaults, vaultDepths = {}, {}
		local ordered = {}
		for name, d in full do
			check(d.format == "levelgen-1", name .. ": format " .. tostring(d.format))
			check(d.heroClass == "WARRIOR", name .. ": hero")
			if d.from == nil then
				check(#d.floors >= 5, name .. ": five floors or more")
				n += 1
			elseif d.from.branch == 1 and d.from.depth >= 16 then
				-- made with --vault: the vault alone, from the game saved on the way into it
				check(d.from.destType == "BRANCH_ENTRANCE", name .. ": enters the vault")
				check(d.from.depth >= 17 and d.from.depth <= 19, name .. ": the vault is below floor 17 to 19")
				check(#d.floors == 1 and d.floors[1].level == "levels.VaultLevel", name .. ": the vault")
				check(d.floors[1].branch == 1, name .. ": branch 1")
				vaults[d.profile] = (vaults[d.profile] or 0) + 1
				vaultDepths[d.from.depth] = true
			elseif d.from.branch == 1 then
				-- made with --mine: the mining level alone, from the game saved on the way into it
				check(d.from.destType == "BRANCH_ENTRANCE", name .. ": enters the mine")
				check(d.from.depth >= 12 and d.from.depth <= 14, name .. ": the mine is below floor 12 to 14")
				check(#d.floors == 1 and d.floors[1].level == "levels.MiningLevel", name .. ": the mining level")
				check(d.floors[1].branch == 1, name .. ": branch 1")
				mines[d.profile] = (mines[d.profile] or 0) + 1
				local game = serde.decode("json", d.from.game)
				mineTypes[game.quests.blacksmith.type] = true
			elseif d.from.depth == 16 then
				-- the city (#122): floors 16 to 20 from the game saved on the way down to 16
				check(d.from.branch == 0, name .. ": starts at floor 16")
				check(#d.floors == 5, name .. ": floors 16 to 20")
				city[d.profile] = (city[d.profile] or 0) + 1
				for _, f in d.floors do
					for _, r in f.rooms or {} do
						if r.class == "levels.rooms.quest.AmbitiousImpRoom" then
							impRooms += 1
						end
					end
				end
			elseif d.from.depth == 11 then
				-- the caves (#135): floors 11 to 15 from the game saved on the way down to 11
				check(d.from.branch == 0, name .. ": starts at floor 11")
				check(#d.floors == 5, name .. ": floors 11 to 15")
				caves[d.profile] = (caves[d.profile] or 0) + 1
			else
				-- the demon halls (#147): floors 21 to 26 from the game saved on the way down to 21
				check(d.from.depth == 21 and d.from.branch == 0, name .. ": starts at floor 11, 16 or 21")
				check(#d.floors == 6, name .. ": floors 21 to 26")
				halls[d.profile] = (halls[d.profile] or 0) + 1
			end
			for i, f in d.floors do
				check(f.depth == (if d.from ~= nil then d.from.depth else 1) + i - 1, `{name}: floor {i} depth`)
			end
			check(have[key(d)] == nil, name .. ": one full dump per seed and profile")
			have[key(d)] = true
			for _, f in d.floors do
				-- a floor that is not a RegularLevel (PrisonBossLevel) has no rooms
				for _, r in f.rooms or {} do
					if table.find(d.identityOrdered, r.class) then
						ordered[r.class] = true
					end
				end
			end
		end
		for _, s in { "1", "2", "3" } do
			check(have[s .. " first-install"], `seed {s} is dumped as a first install`)
		end
		check(n > 3, "a few other seeds as well")
		check(have["1 returning"] ~= nil, "seed 1 is dumped for a returning player too")
		check((caves["first-install"] or 0) + (caves.returning or 0) >= 8, "eight runs or more go down to the caves")
		check((caves.returning or 0) >= 1, "a returning player goes down to the caves too")
		check((city["first-install"] or 0) + (city.returning or 0) >= 8, "eight runs or more go down to the city")
		check((city.returning or 0) >= 1, "a returning player goes down to the city too")
		check(impRooms >= 1, "a city fixture has the Imp's vault entrance")
		check((halls["first-install"] or 0) + (halls.returning or 0) >= 8, "eight runs or more go down to the halls")
		check((halls.returning or 0) >= 1, "a returning player goes down to the halls too")
		check((mines["first-install"] or 0) + (mines.returning or 0) >= 8, "eight runs or more go into the mine")
		check((mines.returning or 0) >= 1, "a returning player goes into the mine too")
		check((vaults["first-install"] or 0) + (vaults.returning or 0) >= 8, "eight runs or more go into the vault")
		check((vaults.returning or 0) >= 1, "a returning player goes into the vault too")
		for depth = 17, 19 do
			check(vaultDepths[depth], `a vault entered from floor {depth}`)
		end
		for t = 1, 3 do
			check(mineTypes[t], `a mine of quest type {t}`)
		end
		for _, cls in { "levels.rooms.secret.SecretLaboratoryRoom", "levels.rooms.secret.SecretLibraryRoom" } do
			check(ordered[cls], `a fixture has a {cls}`)
		end
		for name, d in rooms do
			check(d.format == "levelgen-1", name .. ": format")
			check(have[key(d)] ~= nil, name .. ": a rooms dump has its full dump")
		end
	end,

	["the header says which profile the game started from"] = function()
		for name, d in fixtures("full") do
			local p = PROFILES[d.profile]
			check(p ~= nil, `{name}: profile {tostring(d.profile)}`)
			check(d.intro == p.intro, name .. ": intro setting")
			local n = 0
			for _ in d.guidePages do
				n += 1
			end
			check(n == #GUIDE_PAGES, name .. ": every guide page")
			for _, page in GUIDE_PAGES do
				check(d.guidePages[page] == p.page, `{name}: guide page {page}`)
			end
			check(d.seedCode == nil or string.find(d.seedCode, "^%u%u%u%-%u%u%u%-%u%u%u$") ~= nil, name .. ": code")
		end
	end,

	["the profile decides the early guide pages"] = function()
		for name, d in fixtures("full") do
			for _, f in d.floors do
				local where = `{name} depth {f.depth}`
				local guidebook, searching = false, false
				for _, h in f.heaps do
					if holds(h, "items.journal.Guidebook") then
						check(h.room == f.roomEntrance, where .. ": the guidebook lies in the entrance room")
						guidebook = true
					end
					if holds(h, "items.journal.GuidePage") then
						check(d.profile == "first-install", where .. ": a returning player has found every page")
						for _, it in h.bundle.items do
							if it.page == "Searching" then
								check(h.room == f.roomEntrance, where .. ": the searching page lies in the entrance")
								searching = true
							end
						end
					end
				end
				local first = d.profile == "first-install"
				check(guidebook == (first and f.depth == 1), where .. ": the guidebook")
				check(searching == (first and f.depth == 2), where .. ": the searching page")
				for _, p in f.rng do
					if string.sub(p.at, 1, #PLACE_EARLY_PAGES) == PLACE_EARLY_PAGES then
						local places = first and f.depth <= 2
						check((p.draws > 0) == places, where .. ": placeEarlyGuidePages draws only to place a page")
					end
				end
			end
		end
	end,

	["maps and flag arrays are width by height"] = function()
		eachFloor(function(name, _, f)
			local where = `{name} depth {f.depth}`
			check(#f.map == f.height, where .. ": map rows")
			for y, row in f.map do
				check(#row == f.width, `{where}: map row {y}`)
				for _, t in row do
					check(t >= 0 and t <= 39 and t == math.floor(t), `{where}: terrain {t}`)
				end
			end
			for _, flag in FLAGS do
				local rows = f[flag]
				check(rows ~= nil and #rows == f.height, `{where}: {flag} rows`)
				for _, r in rows do
					check(#r == f.width and string.find(r, "^[01]+$") ~= nil, `{where}: {flag} row`)
				end
			end
		end)
	end,

	["rooms, doors and placed things refer to what exists"] = function()
		eachFloor(function(name, _, f)
			local where = `{name} depth {f.depth}`
			local length = f.width * f.height
			-- a boss level that is not a RegularLevel (PrisonBossLevel, CavesBossLevel) has no rooms, and
			-- its heaps and mobs lie in none
			local nRooms = if f.rooms ~= nil then #f.rooms else 0
			if f.rooms ~= nil then
				check(f.roomEntrance >= 0 and f.roomEntrance < nRooms, where .. ": entrance room")
				if f.level == "levels.MiningLevel" or f.level == "levels.VaultLevel" then
					-- the mining level and the vault have no exit room: their way out is the entrance
					-- (the vault's crystal)
					check(f.roomExit == -1, where .. ": no exit room")
				else
					check(f.roomExit >= 0 and f.roomExit < nRooms, where .. ": exit room")
				end
			end
			for i, r in f.rooms or {} do
				check(r.i == i - 1, `{where}: room index {r.i}`)
				check(
					r.left >= 0 and r.right < f.width and r.top >= 0 and r.bottom < f.height,
					where .. ": room inside"
				)
				for _, c in r.connected do
					check(c[1] >= 0 and c[1] < nRooms, `{where}: room {r.i} connects to {c[1]}`)
				end
			end
			for i, d in f.doors or {} do
				check(d.i == i - 1 and d.cell == d.x + d.y * f.width, `{where}: door {d.i}`)
			end
			for _, list in { f.heaps, f.mobs, f.traps, f.plants } do
				local last = -1
				for _, h in list do
					check(h.cell >= 0 and h.cell < length, `{where}: cell {h.cell}`)
					check(h.cell >= last, where .. ": sorted by cell")
					check(h.room >= -1 and h.room < nRooms, `{where}: room {h.room}`)
					check(h.bundle.pos == nil or h.bundle.pos == h.cell, `{where}: bundle pos at {h.cell}`)
					last = h.cell
				end
			end
			for _, t in f.transitions do
				local x, y = t.cell % f.width, t.cell // f.width
				check(x >= t.left and x <= t.right and y >= t.top and y <= t.bottom, `{where}: transition {t.type}`)
			end
		end)
	end,

	["the generator blocks nest and each one closes"] = function()
		local function phases(where: string, list: { any })
			local byN = {}
			for i, p in list do
				check(p.n == i, `{where}: phase {p.n}`)
				check(p.parent < p.n, `{where}: phase {p.n} parent {p.parent}`)
				local parentDepth = if p.parent == 0 then 1 else byN[p.parent].depth
				check(p.depth == parentDepth + 1, `{where}: phase {p.n} depth`)
				check(p.draws >= 0 and p.start >= 0 and p["end"] >= 0, `{where}: phase {p.n} numbers`)
				check(p.closedBy == "pop" or p.closedBy == "resetGenerators", `{where}: phase {p.n} closed`)
				byN[p.n] = p
			end
		end
		for name, d in fixtures("full") do
			phases(name .. " init", d.init.rng)
			check(d.init.baseDraws == 0, name .. " init: the unseeded base generator was not drawn")
			for _, f in d.floors do
				phases(`{name} depth {f.depth}`, f.rng)
				check(f.baseDraws == 0, `{name} depth {f.depth}: the unseeded base generator was not drawn`)
			end
		end
	end,

	["every block ends where its start and its draws take the ported Random"] = function()
		for name, d in fixtures("full") do
			-- the oracle's base is new java.util.Random(unseeded), never drawn (baseDraws above)
			local uhi, ulo = Long.parse(d.unseeded)
			local u = Random.JRandom.fromLong(uhi, ulo)
			local base = u.shi * TWO24 + u.slo
			local sections = { { where = name .. " init", rng = d.init.rng } }
			for _, f in d.floors do
				table.insert(sections, { where = `{name} depth {f.depth}`, rng = f.rng })
			end
			for _, s in sections do
				for _, p in s.rng do
					local where = `{s.where} block {p.n} ({p.at})`
					check(p["end"] == advance(p.start, p.draws), where .. ": end state")
					if p.parent == 0 then
						check(p.parentDraws == 0 and p.parentState == base, where .. ": the base under it")
					else
						local parent = s.rng[p.parent]
						check(p.parentDraws <= parent.draws, where .. ": parent draws")
						check(p.parentState == advance(parent.start, p.parentDraws), where .. ": parent state")
					end
				end
			end
		end
	end,

	["floor seeds and generator states match the ported Random"] = function()
		for name, d in fixtures("full") do
			-- Dungeon.init: pushGenerator(seed + 1)
			local init = d.init.rng[1]
			check(init.at == "Dungeon.init:243" and init.seeded, name .. ": init block")
			check(init.start == pushedState(plusOne(d.seed)), name .. ": init block start state")

			for _, f in d.floors do
				local where = `{name} depth {f.depth}`
				-- Dungeon.seedForDepth: skip `depth + 30 * branch` longs from the run seed, the next one
				-- is the floor's
				local lookAhead = f.depth + 30 * f.branch
				local hi, lo = Long.parse(d.seed)
				Random.pushGenerator(hi, lo)
				local start = topState()
				for _ = 1, lookAhead do
					Random.Long()
				end
				local shi, slo = Random.Long()
				local finish = topState()
				Random.popGenerator()
				check(Long.toString(shi, slo) == f.levelSeed, `{where}: floor seed {Long.toString(shi, slo)}`)

				local p1, p2 = f.rng[1], f.rng[2]
				check(p1.at == "Dungeon.seedForDepth:422", where .. ": first block is seedForDepth")
				check(p1.start == start and p1["end"] == finish, where .. ": seedForDepth states")
				check(p1.draws == 2 * (lookAhead + 1), where .. ": a long is two draws")
				check(p2.at == "levels.Level.create:222" and p2.parent == 0, where .. ": second block is Level.create")
				check(p2.start == pushedState(f.levelSeed), where .. ": Level.create start state")

				-- Generator.random and randomArtifact push the category's seed (Generator.fullReset)
				local seeds = {}
				for k, v in f.run do
					if string.sub(k, -5) == "_seed" then
						seeds[pushedState(longText(v))] = k
					end
				end
				for _, p in f.rng do
					if string.sub(p.at, 1, 22) == "items.Generator.random" then
						check(seeds[p.start] ~= nil, `{where}: block {p.n} ({p.at}) starts at a category seed`)
					end
				end

				-- unseeded blocks start where new java.util.Random(unseeded) does
				local uhi, ulo = Long.parse(d.unseeded)
				local u = Random.JRandom.fromLong(uhi, ulo)
				for _, p in f.rng do
					if not p.seeded then
						check(p.start == u.shi * TWO24 + u.slo, `{where}: unseeded block {p.n}`)
					end
				end
			end
		end
	end,

	["compareFloor skips only the item classes in identity-ordered rooms"] = function()
		local seen = 0
		for name, d in fixtures("full") do
			for _, f in d.floors do
				local same = compareFloor(f, deepCopy(f), d.identityOrdered)
				check(#same == 0, `{name} depth {f.depth}: a floor equals itself: {same[1]}`)
			end
			for _, at in identityHeaps(d) do
				seen += 1
				local where = `{name} depth {at.f.depth} heap {at.i}`
				local function changed(edit: (any) -> ()): number
					local copy = deepCopy(at.f)
					edit(copy.heaps[at.i])
					return #compareFloor(at.f, copy, d.identityOrdered)
				end
				check(changed(function(h)
					h.items[1] = "not.AnItemClass"
					h.bundle.items[1].__className = "not.AnItemClass"
				end) == 0, where .. ": another item class is accepted")
				check(changed(function(h)
					h.cell += 1
				end) > 0, where .. ": the cell counts")
				check(changed(function(h)
					h.type = "CHEST"
				end) > 0, where .. ": the heap type counts")
				check(changed(function(h)
					h.bundle.items[1].quantity += 1
				end) > 0, where .. ": the quantity counts")
				check(changed(function(h)
					table.insert(h.items, h.items[1])
				end) > 0, where .. ": the number of items counts")
			end
			-- outside those rooms an item class counts
			for _, f in d.floors do
				for i, h in f.heaps do
					local room = h.room >= 0 and f.rooms[h.room + 1].class
					if not table.find(d.identityOrdered, room) then
						local copy = deepCopy(f)
						copy.heaps[i].items[1] = "not.AnItemClass"
						check(#compareFloor(f, copy, d.identityOrdered) > 0, `{name} depth {f.depth}: heap {i} class`)
						break
					end
				end
			end
		end
		check(seen > 0, "some fixture has heaps in an identity-ordered room")
	end,

	["the rooms dumps are the full dumps' rooms before the painter moves them"] = function()
		local full = fixtures("full")
		local byKey = {}
		for _, d in full do
			byKey[key(d)] = d
		end
		for name, d in fixtures("rooms") do
			local whole = byKey[key(d)]
			for k, rf in d.floors do
				local ff = whole.floors[k]
				local where = `{name} depth {rf.depth}`
				check(rf.levelSeed == ff.levelSeed and rf.level == ff.level, where .. ": same floor")
				check(#rf.builds >= 1, where .. ": at least one build")
				for _, b in rf.builds do
					for _, input in b.input do
						check(input.out >= -1 and input.out < #b.rooms, where .. ": input index")
					end
				end
				-- the painter shifts every room by one offset and shuffles the list
				local last = rf.builds[#rf.builds].rooms
				check(#last == #ff.rooms, where .. ": room count")
				local minA, minB = math.huge, math.huge
				local topA, topB = math.huge, math.huge
				for i = 1, #last do
					minA, topA = math.min(minA, last[i].left), math.min(topA, last[i].top)
					minB, topB = math.min(minB, ff.rooms[i].left), math.min(topB, ff.rooms[i].top)
				end
				local dx, dy = minB - minA, topB - topA
				local function roomKey(r: any, ox: number, oy: number): string
					return `{r.class} {r.left + ox} {r.top + oy} {r.right + ox} {r.bottom + oy}`
				end
				local a, b = {}, {}
				for i = 1, #last do
					table.insert(a, roomKey(last[i], dx, dy))
					table.insert(b, roomKey(ff.rooms[i], 0, 0))
				end
				table.sort(a)
				table.sort(b)
				check(table.concat(a, ";") == table.concat(b, ";"), where .. ": the same rooms, shifted")
			end
		end
	end,
}

-- LEVELGEN_ONLY=<text> runs only the port's floors of the fixtures whose name holds the text, for
-- working on one region (`LEVELGEN_ONLY=halls- lune run tests/run --one levelgen.spec.luau`)
local only = require("@lune/process").env.LEVELGEN_ONLY
if only ~= nil then
	tests = {}
end
for name, d in fixtures("full") do
	if only ~= nil and string.find(name, only, 1, true) == nil then
		continue
	end
	local first = if d.from ~= nil then d.from.depth else 1
	tests[`the port makes floors {first} to {first + #d.floors - 1} as the original: {name}`] = function()
		portMatches(name)
	end
end

if only ~= nil then
	return tests
end

tests["a floor's save loads back into the same floor"] = function()
	for _, name in
		{ "seed-1.json", "seed-2.json", "seed-5.json", "mine-seed-3.json", "mine-seed-1.json", "halls-seed-1.json" }
	do
		roundTrip(name)
	end
end

return tests
