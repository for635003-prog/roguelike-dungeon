-- The black box (docs/DECISIONS.md A12; src/shared/BlackBoxFormat.luau, src/server/BlackBox.luau,
-- src/client/Platform/BlackBoxTap.luau; tools/blackbox/README.md).
--
-- - Names only: what the client sends is checked against a names-only pattern, script errors are
--   <script>:<line>, numbers are made finite.
-- - The server's record: header, stats rows, samples, deaths, firsts, the leave moment, the trail
--   with repeats merged; bad strings and reserved kinds dropped; reports rate-limited; the trail
--   capped and the record trimmed under its size; written under day/user/join with the userId and
--   indexed newest first; Studio writes nothing.
-- - The tap on the real game, headless as tests/lib/smoke_client drives it: the same seed with and
--   without it plays the same game to the same death, and it sees the scenes, the run, the floor,
--   the death, the revive, windows, items, settings and errors.
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local C = require("../lib/smoke_client")
local I = C.internal
local Input = L.client("Platform/Input")
local Format = L.shared("BlackBoxFormat")
local BlackBox = L.server("BlackBox")
local Tap = L.client("Platform/BlackBoxTap")
local serde = require("@lune/serde")

local spec = {}

local function check(c: any, msg: string)
	if not c then
		error(msg, 2)
	end
end

local function eq(a: any, b: any, msg: string)
	if a ~= b then
		error(msg .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

-- ---------- names only ----------

function spec.a_only_names_pass()
	eq(Format.clean("WndBag"), "WndBag", "a class name")
	eq(Format.clean("offer:MAGE"), "offer:MAGE", "an id with a colon")
	eq(Format.clean("InterlevelScene/DESCEND"), "InterlevelScene/DESCEND", "a slash")
	eq(Format.clean("my seed"), nil, "a space: typed text")
	eq(Format.clean("héros"), nil, "not ASCII")
	eq(Format.clean(""), nil, "empty")
	eq(Format.clean(string.rep("a", 41)), nil, "over 40")
	eq(Format.clean({}), nil, "not a string")
	eq(Format.kind(string.rep("k", 21)), nil, "a kind over 20")
	eq(Format.num(0 / 0), nil, "NaN")
	eq(Format.num(math.huge), nil, "infinity")
	eq(Format.num(1.23456), 1.23, "hundredths")
	eq(Format.num(1e12), 1e9, "kept within a billion")
	eq(Format.num("5"), nil, "a string is no number")
	eq(
		Format.errorId("ReplicatedStorage.Shared.spd.actors.hero.Hero:2131: attempt to index nil"),
		"Hero:2131",
		"a Roblox message"
	)
	eq(Format.errorId("src/shared/spd/Dungeon.luau:12: boom"), "Dungeon:12", "a Lune message")
	eq(
		Format.errorId("Client.Platform.BlackBoxTap:40 function f\nShared.spd.items.Item:213", Tap.SKIP),
		"Item:213",
		"the black box's own frames passed over"
	)
	eq(Format.errorId("no place here"), nil, "nothing to place")
	eq(Format.detail(string.rep("b", 50)), string.rep("b", 40), "a detail cut to 40")
end

-- ---------- the server's record ----------

local BASE = 1794744000 -- 2026-11-15 12:00 UTC

local function fakeStore(): any
	local s = { sets = {}, fail = 0 }
	function s:SetAsync(key: string, value: any, userIds: any)
		if s.fail > 0 then
			s.fail -= 1
			error("HTTP 503", 0)
		end
		table.insert(s.sets, { key = key, value = value, userIds = userIds })
	end
	return s
end

local function newBox(opts: any?): any
	local o = opts or {}
	local clk = { t = 0 }
	local printed = {}
	local box = BlackBox.new({
		store = if o.noStore then nil else (o.store or fakeStore()),
		recent = o.recent or fakeStore(),
		studio = o.studio,
		studioPrint = o.studioPrint,
		print = function(line: string)
			table.insert(printed, line)
		end,
		encode = function(v: any): string
			return serde.encode("json", v)
		end,
		now = function(): number
			return BASE + math.floor(clk.t)
		end,
		clock = function(): number
			return clk.t
		end,
		budget = o.budget,
		wait = o.wait or function(s: number)
			clk.t += s
		end,
		log = function() end,
		placeVersion = 42,
	})
	box.clk = clk
	box.printed = printed
	return box
end

local UID = 555

local function joined(box: any): any
	return box:join({ uid = UID, acc = 30, loc = "en-us", prem = false, players = 1 })
end

-- the events of a record as "kind detail number xrepeats"
local function trail(rec: any): { string }
	local out = {}
	for _, e in rec.ev do
		local s = e[2] .. " " .. e[3]
		if e[4] ~= false then
			s ..= " " .. tostring(e[4])
		end
		if e[5] ~= nil then
			s ..= " x" .. e[5]
		end
		table.insert(out, s)
	end
	return out
end

local function has(list: { string }, s: string): boolean
	return table.find(list, s) ~= nil
end

function spec.b_a_visit_is_recorded_and_written_on_leave()
	local box = newBox()
	local rec = joined(box)
	eq(rec.v, Format.FORMAT, "the format")
	eq(rec.day, "2026-11-15", "the UTC day")
	eq(rec.ver, 42, "the place version")
	eq(rec.code, L.shared("Version"), "the code version")
	eq(rec.loc, "en-us", "the locale")
	box.clk.t = 3
	box:report(UID, "dev", {
		k = "phone",
		w = 390,
		h = 844,
		touch = true,
		lang = "ru",
		saved = false,
		slots = 0,
	})
	box:report(UID, "boot", { files = 1.5, lang = 2, create = 2.5, el = 2.75 })
	box:report(UID, "stats", { 6, 1, 1, 1, 1, 20, 20, 0, 0, 0, 1, 0, 1, 0 })
	box:report(UID, "first", "title")
	box:report(UID, "scene", "TitleScene")
	box.clk.t = 65
	box:report(UID, "stats", { 6, 1, 2, 2, 3, 15, 25, 40, 120, 7, 1, 0, 1, 1 })
	box:report(UID, "perf", { fps = 58.4, mem = 900 })
	box:sample(UID, 120.7)
	box:report(UID, "death", { cause = "Rat", depth = 2, lvl = 3, turn = 140, cls = "WARRIOR" })
	box:report(
		UID,
		"last",
		{ scene = "GameScene", wnd = "WndGame", depth = 2, still = 4, menu = true, focus = false, focusFor = 2 }
	)
	box.clk.t = 70
	box:leave(UID, "left")
	eq(box:record(UID), nil, "the session is over")

	eq(rec.dev.k, "phone", "the device")
	eq(rec.lang, "ru", "the game's language")
	eq(rec.new, true, "no saved settings: new")
	eq(rec.boot.scripts, 0.25, "seconds from join to the scripts")
	eq(rec.s0[1], 3, "the first row at its second")
	eq(rec.s0[2], 6, "GameScene")
	eq(#rec.snap, 1, "one row a minute")
	eq(rec.s1[4], 2, "the last row: depth 2")
	eq(#rec.sk, #rec.s1, "a column for every value")
	eq(rec.fps[1], 58.4, "the frame rate")
	eq(rec.ping[1], 120, "the ping")
	eq(rec.deaths[1].cause, "Rat", "the death's cause")
	eq(rec.deaths[1].turn, 140, "its turn")
	eq(rec.first.title, 3, "the first title")
	eq(rec.first.death, 65, "the first death")
	eq(rec.last.wnd, "WndGame", "the window on screen at the end")
	eq(rec.last.focus, "lost", "focus lost")
	eq(rec.last.menu, true, "the menu open")
	eq(rec.len, 70, "the length")
	eq(rec.ended, "left", "how it ended")
	local t = trail(rec)
	check(has(t, "join "), "joined")
	check(has(t, "death Rat 2"), "the death in the trail")
	check(has(t, "left left"), "the end in the trail")

	local store = box.store
	eq(#store.sets, 1, "written once")
	eq(store.sets[1].key, "2026-11-15/555/" .. BASE, "day/user/join")
	eq(store.sets[1].userIds[1], UID, "tagged with the userId")
	eq(#box.recent.sets, 1, "indexed")
	eq(box.recent.sets[1].key, "2026-11-15_555_" .. BASE, "the index key")
	eq(box.recent.sets[1].value, BASE, "valued by the join")
	box:leave(UID, "left")
	eq(#store.sets, 1, "a second leave writes nothing")
end

function spec.c_bad_strings_and_reserved_kinds_are_dropped()
	local box = newBox()
	local rec = joined(box)
	box:report(UID, "open", "my secret seed")
	box:report(UID, "open", { "a table" })
	box:report(UID, "a kind with spaces", "x")
	box:report(UID, "left", "fake")
	box:report(UID, "bought", "product:1")
	box:report(UID, "cerr", "Hero:12 attempt to index")
	box:report(UID, "first", "everything")
	box:report(UID, "dev", { k = "fridge", w = 0 / 0, lang = "x y" })
	box:report(UID, "stats", { 0 / 0, "five", math.huge })
	box:report(UID, "last", { scene = "My Name", depth = "deep" })
	box:report(UID, "use", "PotionOfHealing/DRINK", 0 / 0)
	local t = trail(rec)
	check(has(t, "open  x2"), "the event kept, its text dropped")
	check(not has(t, "left fake"), "left is the server's")
	check(not has(t, "bought product:1"), "bought is the server's")
	for _, s in t do
		check(not string.find(s, "secret", 1, true), "no typed text")
		check(not string.find(s, "cerr", 1, true), "an error with its message dropped")
		check(not string.find(s, "everything", 1, true), "an unknown first dropped")
	end
	eq(next(rec.first), nil, "no first")
	eq(rec.dev.k, "?", "an unknown device")
	eq(rec.dev.w, nil, "NaN dropped")
	eq(rec.lang, nil, "a language with a space dropped")
	eq(rec.s0[2], 0, "NaN reads 0")
	eq(rec.s0[3], 0, "a string reads 0")
	eq(rec.s0[4], 0, "infinity reads 0")
	eq(rec.last.scene, nil, "a scene with a space dropped")
	check(has(t, "use PotionOfHealing/DRINK"), "an event with a bad number keeps its name")
	-- at most 10 errors
	box.sessions[UID].tokens = math.huge
	for i = 1, 14 do
		box:report(UID, "cerr", "Hero:" .. i)
	end
	local n = 0
	for _, s in trail(rec) do
		if string.sub(s, 1, 4) == "cerr" then
			n += 1
		end
	end
	eq(n, Format.MAX_ERRORS, "errors capped")
end

function spec.d_reports_are_rate_limited()
	local box = newBox()
	local rec = joined(box)
	for i = 1, 30 do
		box:report(UID, "tap", "b" .. i)
	end
	eq(#rec.ev, 1 + BlackBox.BURST, "20 at once")
	box.clk.t += 1
	for i = 1, 30 do
		box:report(UID, "tap", "c" .. i)
	end
	eq(#rec.ev, 1 + BlackBox.BURST + BlackBox.RATE, "then 5 a second")
end

function spec.e_repeats_merge()
	local box = newBox()
	local rec = joined(box)
	box:report(UID, "open", "WndBag")
	box:report(UID, "close", "WndBag", 3)
	box.clk.t += 1
	box:report(UID, "open", "WndBag")
	box:report(UID, "close", "WndBag", 2)
	box:report(UID, "item", "Food")
	box:report(UID, "item", "Food")
	box:report(UID, "floor", "2", 30)
	box:report(UID, "floor", "2", 40)
	box.clk.t += 40
	box:report(UID, "item", "Food")
	local t = trail(rec)
	check(has(t, "open WndBag x2"), "the same window again merged")
	check(has(t, "close WndBag 5 x2"), "its seconds added")
	check(has(t, "floor 2 30") and has(t, "floor 2 40"), "events with numbers stay apart")
	eq(t[#t], "item Food", "over 30 s later: a new event")
	check(has(t, "item Food x2"), "the item twice merged")
end

function spec.f_the_trail_is_capped_and_the_record_trimmed()
	local box = newBox()
	local rec = joined(box)
	box.sessions[UID].tokens = math.huge
	for i = 1, Format.MAX_EVENTS + 50 do
		box.sessions[UID].tokens = 20
		box:report(UID, "x", "e" .. i)
	end
	eq(#rec.ev, Format.MAX_EVENTS, "capped")
	eq(rec.drop, 51, "the dropped counted (the join kept)")
	eq(rec.ev[2][3], "e1", "the first ones kept")
	eq(rec.ev[#rec.ev][3], "e" .. (Format.MAX_EVENTS + 50), "the newest kept")

	local saved = Format.MAX_BYTES
	Format.MAX_BYTES = 40000
	local ok, err = pcall(function()
		for i = 1, 200 do
			table.insert(rec.snap, { i, 6, 1, 1, 1, 1, 20, 20, 0, 0, 0, 1, 0, 1, 0 })
		end
		local json = box:fit(rec)
		check(json ~= nil and #json <= Format.MAX_BYTES, "under the size: " .. tostring(json and #json))
		eq(rec.ev[2][3], "e1", "the first events still there")
		eq(rec.ev[#rec.ev][3], "e" .. (Format.MAX_EVENTS + 50), "the last still there")
		check(rec.drop > 51, "the trimmed counted")
	end)
	Format.MAX_BYTES = saved
	if not ok then
		error(err, 0)
	end
end

function spec.g_studio_writes_nothing()
	local box = newBox({ studio = true })
	joined(box)
	box:leave(UID, "left")
	eq(#box.store.sets, 0, "nothing written in Studio")
	eq(#box.recent.sets, 0, "nothing indexed")
	eq(#box.printed, 0, "nothing printed without BlackBoxStudio")
	box = newBox({
		studio = true,
		studioPrint = function(): boolean
			return true
		end,
	})
	joined(box)
	box:leave(UID, "left")
	eq(#box.store.sets, 0, "still nothing written")
	check(#box.printed >= 2, "printed in parts")
	check(string.find(box.printed[1], "2026-11-15/555/", 1, true) ~= nil, "with its key")
end

function spec.h_a_write_waits_for_the_saves_and_retries_once()
	local budget = 0
	local waits = 0
	local box = newBox({
		budget = function(): number
			budget += 1
			return budget
		end,
		wait = function(_s: number)
			waits += 1
		end,
	})
	box.store.fail = 1
	joined(box)
	box:leave(UID, "left")
	eq(#box.store.sets, 1, "written on the second try")
	check(waits >= BlackBox.BUDGET_FLOOR - 1, "waited for the saves' budget")
	eq(#box.recent.sets, 1, "indexed once written")
	eq(box.inflight, 0, "nothing in flight")
	local box2 = newBox()
	box2.store.fail = 5
	joined(box2)
	box2:leave(UID, "left")
	eq(#box2.store.sets, 0, "gave up after two tries")
	eq(#box2.recent.sets, 0, "not indexed")
end

function spec.i_ping_spikes_are_lag()
	local box = newBox()
	local rec = joined(box)
	box:sample(UID, 450)
	box:sample(UID, 500)
	box.clk.t += 30
	box:sample(UID, 600)
	local n = 0
	for _, s in trail(rec) do
		if string.sub(s, 1, 8) == "lag ping" then
			n += 1
		end
	end
	eq(n, 2, "a spike, then none for 20 s")
	eq(#rec.ping, 3, "every sample kept")
end

-- ---------- the tap on the game ----------

local function unseeded()
	local Random = J.Random
	Random.JRandom.unseeded = function()
		return Random.JRandom.fromLong(0, 4242)
	end
	Random.resetGenerators()
	J.Collections.r = Random.JRandom.fromLong(0, 31 * 4242)
end

local app: any = nil
-- called with every frame the game draws (Game.present), as the client's RenderStepped calls the tap
local onFrame: (() -> ())? = nil

local function relaunch()
	local Game, Dungeon, GamesInProgress = J.Game, J.Dungeon, J.GamesInProgress
	if app ~= nil then
		app:destroy()
		app = nil
	end
	Game.instance = nil
	Game.sceneClass = nil
	Dungeon.hero = nil
	Dungeon.level = nil
	for i = 1, GamesInProgress.MAX_SLOTS do
		GamesInProgress.setUnknown(i)
	end
	J.PointerEvent.clearListeners()
	J.KeyEvent.clearListeners()
	J.Revive.reset()
	J.Revive.platform = nil
	J.Rankings.INSTANCE.records = nil
	unseeded()
end

-- no remains carried from one run to the next: the runs are compared
J.Bones.get = function(): any
	return nil
end

local function boot(svc: any): any
	local Game = J.Game
	local files = I.clientFiles(svc)
	Game.version = J.Rebrand.VERSION
	Game.versionCode = 932
	local platform = Class.make(J.PlatformSupport)
	platform.input = Input.new(I.root, I.uis)
	platform.density = function(): number
		return 1
	end
	platform.isDesktop = function(): boolean
		return false
	end
	Game.sceneClass = nil
	app = Class.make(J.ShatteredPixelDungeon, platform)
	I.setApp(app)
	Game.present = function(_list: any, _count: number)
		if onFrame ~= nil then
			onFrame()
		end
	end
	app:create()
	app:resize(I.size[1], I.size[2])
	return files
end

local function waitGame(limit: number)
	for _ = 1, limit do
		local name = C.sceneName()
		if name == "GameScene" and not J.Game.switchingScene() then
			I.settle()
			return
		end
		local s = J.Game.scene()
		if name == "InterlevelScene" then
			local b = s.btnContinue
			if b ~= nil and b.active and b:alpha() == 1 and not J.Game.switchingScene() then
				C.click(b)
				continue
			end
		end
		C.frame()
	end
	error("no GameScene, on " .. C.sceneName())
end

local function frames(n: number)
	for _ = 1, n do
		C.frame()
	end
end

-- a new Warrior on a custom seed, on floor 1
local function newGame(seed: string, platform: any)
	local Dungeon, SPDSettings, Badges, Game = J.Dungeon, J.SPDSettings, J.Badges, J.Game
	relaunch()
	local record = { class = "WARRIOR", seed = seed, log = function() end, findings = {}, notes = {} }
	I.begin(record)
	I.setDt(1 / 20)
	local store = I.fakeDataStore()
	local svc = I.server(store)
	local files = I.clientFiles(svc)
	SPDSettings.version(932)
	SPDSettings.intro(false)
	SPDSettings.victoryNagged(true)
	Dungeon.customSeedText = ""
	Badges.loadGlobal()
	Badges.unlock(Badges.Badge.VICTORY)
	Badges.saveGlobal(true)
	assert(files:push(), "pushed")
	svc:release(111)
	svc = I.server(store)
	boot(svc)
	for _ = 1, 600 do
		if C.sceneName() == "TitleScene" and not Game.switchingScene() then
			break
		end
		C.frame()
	end
	eq(C.sceneName(), "TitleScene", "the title")
	J.Revive.platform = platform
	local GamesInProgress = J.GamesInProgress
	GamesInProgress.curSlot = 1
	GamesInProgress.selectedClass = J.HeroClass.WARRIOR
	GamesInProgress.randomizedClass = false
	SPDSettings.customSeed(seed)
	Dungeon.hero = nil
	Dungeon.daily = false
	Dungeon.dailyReplay = false
	Dungeon.initSeed()
	J.ActionIndicator.clearAction()
	J.InterlevelScene.mode = J.InterlevelScene.Mode.DESCEND
	Game.switchScene(J.InterlevelScene)
	waitGame(1500)
	eq(#record.findings, 0, "no findings starting the game")
end

-- a rat beside the hero that always hits for 1000, and the hero resting until it falls
local function killHero()
	local Dungeon, Actor = J.Dungeon, J.Actor
	local hero = Dungeon.hero
	local cell = -1
	for _, ofs in J.PathFinder.NEIGHBOURS8 do
		local c = hero.pos + ofs
		if Dungeon.level.passable[c] and Actor.findChar(c) == nil and not Dungeon.level.pit[c] then
			cell = c
			break
		end
	end
	check(cell ~= -1, "a free cell beside the hero")
	local rat = Class.make(J.Rat)
	rat.attackSkill = function(_self: any, _target: any): number
		return 10000
	end
	rat.damageRoll = function(_self: any): number
		return 1000
	end
	rat.pos = cell
	rat.state = rat.HUNTING
	J.GameScene.add(rat)
	frames(2)
	for _ = 1, 60 do
		if not hero:isAlive() then
			break
		end
		if hero._ready then
			hero:rest(false)
		end
		C.frame()
	end
	check(not hero:isAlive(), "the rat killed the hero")
end

-- everything the run's state and its random streams say after the same play
local function digest(): string
	local Dungeon, Statistics = J.Dungeon, J.Statistics
	local hero = Dungeon.hero
	local out = {
		string.format("hero pos %d HP %d HT %d lvl %d exp %d", hero.pos, hero.HP, hero.HT, hero.lvl, hero.exp),
		string.format(
			"depth %d gold %d duration %s slain %d now %s",
			Dungeon.depth,
			Dungeon.gold,
			tostring(Statistics.duration),
			Statistics.enemiesSlain,
			tostring(J.Actor.now())
		),
	}
	local mobs = {}
	for _, m in Dungeon.level.mobs do
		table.insert(mobs, string.format("%s@%d:%d", Class.simpleName(Class.of(m) :: any), m.pos, m.HP))
	end
	table.sort(mobs)
	table.insert(out, "mobs " .. table.concat(mobs, ","))
	local cells = {}
	for cell = 0, Dungeon.level:length() - 1 do
		local heap = Dungeon.level.heaps:get(cell)
		if heap ~= nil then
			table.insert(cells, cell .. ":" .. heap.items:size())
		end
	end
	table.insert(out, "heaps " .. table.concat(cells, ","))
	local records = J.Rankings.INSTANCE.records
	if records ~= nil then
		for _, r in records do
			table.insert(out, string.format("record %s depth %d score %d", Class.simpleName(r.cause), r.depth, r.score))
		end
	end
	table.insert(out, "game exists " .. tostring(J.GamesInProgress.gameExists(1)))
	table.insert(
		out,
		string.format("random %d %d %d", J.Random.Int(1000000), J.Random.Int(1000000), J.Random.Int(1000000))
	)
	return table.concat(out, "\n")
end

-- the same play: a walk toward the exit, then the rat
local function play(): string
	newGame("BLACKBOX-1", nil)
	for _, w in I.windows() do
		w:hide()
	end
	C.frame()
	-- a few steps: to each free cell beside the hero in turn, fighting what comes
	local Dungeon = J.Dungeon
	for _ = 1, 8 do
		local hero = Dungeon.hero
		for _, ofs in J.PathFinder.NEIGHBOURS8 do
			local c = hero.pos + ofs
			if Dungeon.level.passable[c] and J.Actor.findChar(c) == nil and not Dungeon.level.pit[c] then
				I.clickCell(c)
				break
			end
		end
	end
	I.walkToward(Dungeon.level:exit(), function(): boolean
		return false
	end, 12, true)
	killHero()
	frames(4)
	return digest()
end

-- a tap that keeps what it says, driven by the game's frames (a poll every 20 frames, a second)
local function attach(): (any, { string })
	local said = {}
	local tap = Tap.new({
		J = J,
		out = function(kind: string, a: any, b: any)
			if kind == "death" then
				table.insert(
					said,
					string.format("death %s %s %s %s", a.cause, tostring(a.depth), tostring(a.cls), tostring(a.lvl))
				)
			else
				local s = kind .. " " .. (if type(a) == "string" then a else "")
				if b ~= nil then
					s ..= " " .. tostring(b)
				end
				table.insert(said, s)
			end
		end,
		clock = function(): number
			return I.frames() / 20
		end,
	})
	tap:install()
	local n = 0
	onFrame = function()
		n += 1
		if n % 20 == 0 then
			tap:poll()
		else
			tap:frame()
		end
	end
	return tap, said
end

local function detach(tap: any)
	onFrame = nil
	tap:uninstall()
end

local function saidAny(said: { string }, prefix: string): boolean
	for _, s in said do
		if string.sub(s, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

function spec.j_the_tap_changes_nothing_the_game_does()
	-- the first game of a process differs from the next ones (what loads on first use), so the
	-- run compared against is the second
	play()
	local without = play()
	local dieBefore, collectBefore = rawget(J.Hero, "die"), rawget(J.Item, "collect")
	local tap, said = attach()
	check(rawget(J.Hero, "die") ~= dieBefore, "Hero.die wrapped")
	local ok, err = pcall(function()
		local with = play()
		eq(with, without, "the same seed plays the same game with the black box watching")
		check(saidAny(said, "scene TitleScene"), "the title seen")
		check(saidAny(said, "scene InterlevelScene/DESCEND"), "the descent seen")
		check(saidAny(said, "scene GameScene"), "the game seen")
		check(saidAny(said, "newgame WARRIOR 1"), "the new run, its class and slot")
		check(saidAny(said, "floor 1"), "floor 1 reached")
		check(saidAny(said, "first game"), "the first GameScene")
		check(saidAny(said, "death Rat 1 WARRIOR"), "the death, its cause, floor and class")
		check(saidAny(said, "first death"), "the first death")
		check(saidAny(said, "set "), "settings named")
	end)
	detach(tap)
	if not ok then
		error(err, 0)
	end
	-- unwrapped: every function is the game's own again
	eq(rawget(J.Hero, "die"), dieBefore, "Hero.die is the game's own again")
	eq(rawget(J.Item, "collect"), collectBefore, "Item.collect too")
end

local function fakeRevive(prices: { [number]: number }): any
	local p = { prices = prices, buys = {} }
	function p:enabled(n: number): boolean
		return p.prices[math.min(n, 10)] ~= nil
	end
	function p:price(n: number): number?
		return p.prices[math.min(n, 10)]
	end
	function p:refresh(_n: number) end
	function p:buy(n: number, done: (boolean) -> ())
		table.insert(p.buys, { n = n, done = done })
	end
	function p:take(done: (boolean) -> ())
		J.Game.runOnRenderThread(function()
			done(false)
		end)
	end
	return p
end

function spec.k_the_tap_sees_the_run()
	-- the error reported below is not printed
	local report = rawget(J.Game, "reportException")
	J.Game.reportException = function(_err: any) end
	local tap, said = attach()
	local ok, err = pcall(function()
		newGame("BLACKBOX-2", fakeRevive({ [1] = 25 }))
		frames(30)
		-- the stats row and the moment on screen
		local row = tap:stats()
		eq(#row, #Format.SK - 1, "a value for every column after t")
		eq(row[1], table.find(Format.SCENES, "GameScene"), "GameScene")
		eq(row[2], 1, "the warrior")
		eq(row[3], 1, "floor 1")
		eq(row[5], 1, "level 1")
		check(row[6] > 0 and row[7] > 0, "HP and HT")
		eq(row[11], 1, "a custom seed, never its text")
		eq(row[13], 1, "slot 1")
		local l = tap:leave()
		eq(l.scene, "GameScene", "on screen")
		eq(l.depth, 1, "floor 1")

		-- a window opened and closed
		local w = Class.make(J.WndMessage, "black box")
		J.GameScene.show(w)
		frames(2)
		eq(tap:topWindow(), "WndMessage", "the window on top")
		check(saidAny(said, "open WndMessage"), "opened")
		w:hide()
		frames(2)
		check(saidAny(said, "close WndMessage"), "closed")
		eq(tap:topWindow(), nil, "none open")

		-- an item picked up and used
		local potion = Class.make(J.PotionOfHealing)
		check(potion:collect(), "collected")
		check(saidAny(said, "item PotionOfHealing"), "the pickup, once")
		local n = 0
		for _, s in said do
			if s == "item PotionOfHealing" then
				n += 1
			end
		end
		eq(n, 1, "one pickup is one event")
		check(saidAny(said, "first item"), "the first item")
		potion:execute(J.Dungeon.hero, potion:defaultAction())
		frames(5)
		check(saidAny(said, "use PotionOfHealing/"), "the use, with its action")

		-- the language, an error
		J.Messages.setup(J.Languages.ENGLISH)
		check(saidAny(said, "lang en"), "the language")
		J.Game.reportException("ReplicatedStorage.Shared.spd.items.Item:213: boom")
		check(saidAny(said, "cerr Item:213"), "the error placed")

		-- the death waits for a revive, then is declined
		killHero()
		frames(4)
		check(saidAny(said, "revive offer:1 25"), "the revive offered at its price")
		check(saidAny(said, "death Rat 1"), "the death")
		check(J.Revive.settle(), "declined")
		check(saidAny(said, "revive declined 1"), "the decline")
	end)
	detach(tap)
	J.Game.reportException = report
	if not ok then
		error(err, 0)
	end
end

return spec
