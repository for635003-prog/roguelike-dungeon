-- The real game booted headless (issue #111). Two parts, run in this order:
--
-- a. The save round trip against the original: a new Warrior game on the custom seed "BOOT-112",
--    started as InterlevelScene starts one, taken down to floor 2, then read back as
--    InterlevelScene's restore reads it after a relaunch. Every file of the game folder after each
--    step is compared, as JSON values, with what tools/oracle/BootOracle.java printed from the
--    original (tests/fixtures/boot.txt). The files travel the Roblox way in between: FileUtils over
--    the client's SaveStore, sent to SaveService, written to a fake DataStore, and read back by a
--    new service and a new store before the restore. The seed's first floors hold no
--    SecretLaboratoryRoom or SecretLibraryRoom, whose item classes the original picks in
--    identity-hash order (docs/PORTING.md section 8); a level's blobs and mobs, kept in a HashMap
--    by class and a HashSet, are compared by class and by cell, their actor ids as a set.
--
-- b. The smoke run: ShatteredPixelDungeon made and driven as the Roblox client drives it (create,
--    resize, render(dt) at a fixed 1/60 s), with a fake presenter that counts each frame's draw
--    list and the real input adapter (src/client/Platform/Input.luau) over a fake
--    UserInputService, so every action is a mouse click through the interface: WelcomeScene ->
--    TitleScene -> HeroSelectScene -> the Warrior -> the options' custom seed typed into
--    WndTextInput -> start -> InterlevelScene (the region's story tapped away) -> GameScene on
--    floor 1 -> a walk, the bag opened and closed, an item picked up, a rat fought when one is
--    near, the exit found and taken -> InterlevelScene -> floor 2 -> the game paused (it saves)
--    -> a new game object, over the files the server kept, continues it from StartScene on floor
--    2. The scene classes, the hero's cell and depth are asserted; the draw-list length per frame
--    (min, median, max) is printed per scene, as the presenter's cost in Studio depends on it.
--    A first start (no settings) is checked too: WelcomeScene's intro goes to HeroSelectScene.
--
-- What a headless run cannot show: nothing is drawn (the presenter is the lead's check in Studio)
-- and no sound plays. As in tests/spec/game_scene.spec.luau, the unseeded generators are fixed
-- (new java.util.Random(4242) and (31 * 4242)) and the first guide pages are found already, so
-- both runs are the same every time.
local serde = require("@lune/serde")
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local SaveService = L.server("SaveService")
local SaveStore = L.client("Platform/SaveStore")
local Preferences = L.client("Platform/Preferences")
local Input = L.client("Platform/Input")
local Lifecycle = L.client("Platform/Lifecycle")

local SEED = "BOOT-112"

local function check(c: any, msg: string)
	if not c then
		error(msg, 2)
	end
end

-- ---------- the server, a fake DataStore ----------

local function fakeDataStore(): any
	local s = { values = {} }
	function s:GetAsync(key: string): any
		local v = s.values[key]
		return if v == nil then nil else serde.decode("json", v)
	end
	function s:SetAsync(key: string, value: any, _userIds: any)
		local text = serde.encode("json", value)
		assert(#text <= 4194304, "over the DataStore limit")
		s.values[key] = text
	end
	function s:RemoveAsync(key: string)
		s.values[key] = nil
	end
	return s
end

local USER = 111
local function server(store: any): any
	local svc = SaveService.new({ store = store, log = function() end })
	svc:load(USER)
	return svc
end

-- the client's files, from the server, as the client's FileUtils and settings
local function clientFiles(svc: any): any
	local files = SaveStore.new(function(request: any): any
		return svc:handle(USER, request)
	end, function() end)
	assert(files:load(), "the client loaded its files")
	J.FileUtils.setDefaultFileProperties(files, "")
	J.GameSettings.set(Preferences.new(files))
	return files
end

-- the client leaves: what it changed reaches the server, which writes it and lets go
local function leave(files: any, svc: any)
	assert(files:push(), "pushed")
	svc:release(USER)
end

-- ---------- the unseeded generators and the tutorial, as the oracles set them ----------

local function unseeded()
	local Random = J.Random
	Random.JRandom.unseeded = function()
		return Random.JRandom.fromLong(0, 4242)
	end
	Random.resetGenerators()
	J.Collections.r = Random.JRandom.fromLong(0, 31 * 4242)
end

local function guidePagesFound()
	local Document = J.Document
	Document.ADVENTURERS_GUIDE:findPage(Document.GUIDE_INTRO)
	Document.ADVENTURERS_GUIDE:readPage(Document.GUIDE_INTRO)
	Document.ADVENTURERS_GUIDE:findPage(Document.GUIDE_SEARCHING)
end

-- ---------- comparing saves (as game_scene.spec does) ----------

-- MissileWeapon's set_id is a Random.Long() drawn from a generator no two runs share
local function sameValue(a: any, b: any, key: any?): boolean
	if key == "set_id" then
		return true
	end
	if type(a) == "number" and type(b) == "number" then
		return a == b or math.abs(a - b) <= 1e-6 * math.max(1, math.abs(a))
	elseif type(a) == "table" and type(b) == "table" then
		for k, v in a do
			if not sameValue(v, b[k], k) then
				return false
			end
		end
		for k in b do
			if a[k] == nil then
				return false
			end
		end
		return true
	end
	return a == b
end

-- what the port cannot have yet is taken out, each in docs/PORTING.md section 9: the quests of
-- unported NPCs. The badges and the discovered item types are HashSets (identity-hash order in the
-- original), compared as sets
local function saveValues(text: string): any
	local v = serde.decode("json", text)
	if v.quests ~= nil then
		v.quests.wandmaker = if J.has("Wandmaker") then v.quests.wandmaker else nil
		v.quests.blacksmith = if J.has("Blacksmith") then v.quests.blacksmith else nil
		v.quests.demon = if J.has("Imp") then v.quests.demon else nil
	end
	if v.badges ~= nil then
		table.sort(v.badges)
	end
	if v.item_types_discovered ~= nil then
		table.sort(v.item_types_discovered)
	end
	-- a level's blobs are a HashMap keyed by class and its mobs a HashSet: identity-hash order in
	-- the original, compared by class and by cell
	local level = v.level
	if level ~= nil then
		if level.blobs ~= nil then
			table.sort(level.blobs, function(a: any, b: any)
				return a.__className < b.__className
			end)
			-- Actor ids are handed out in that order too: the blobs' ids are compared as a set
			local ids = {}
			for _, blob in level.blobs do
				table.insert(ids, blob.id)
				blob.id = nil
			end
			table.sort(ids)
			level.blobIds = ids
		end
		if level.mobs ~= nil then
			table.sort(level.mobs, function(a: any, b: any)
				return a.pos < b.pos
			end)
			local ids = {}
			for _, mob in level.mobs do
				table.insert(ids, mob.id)
				mob.id = nil
			end
			table.sort(ids)
			level.mobIds = ids
		end
	end
	return v
end

-- the first path inside two values that differ, for the failure message
local function firstDifference(a: any, b: any, path: string): string?
	if type(a) == "table" and type(b) == "table" then
		for k, v in a do
			if k ~= "set_id" then
				local d = firstDifference(v, b[k], path .. "." .. tostring(k))
				if d then
					return d
				end
			end
		end
		for k in b do
			if a[k] == nil then
				return path .. "." .. tostring(k) .. " only in the port"
			end
		end
		return nil
	end
	if sameValue(a, b) then
		return nil
	end
	return path .. ": original " .. tostring(a) .. ", port " .. tostring(b)
end

local spec = {}

-- ---------- a. the save round trip ----------

local function gameFiles(step: string, out: { [string]: string })
	local FileUtils, GamesInProgress = J.FileUtils, J.GamesInProgress
	local folder = GamesInProgress.gameFolder(1)
	for _, name in FileUtils.filesInDir(folder) do
		local path = folder .. "/" .. name
		out[step .. " " .. path] = FileUtils.bundleFromFile(path):toString()
	end
end

function spec.a_save_round_trip_matches_the_original()
	local Game, SPDSettings, Dungeon, GamesInProgress = J.Game, J.SPDSettings, J.Dungeon, J.GamesInProgress
	local Mob, Level = J.Mob, J.Level
	local store = fakeDataStore()
	local svc = server(store)
	local files = clientFiles(svc)
	Game.version = "4.0.3"
	Game.versionCode = 932
	Game.realTime = 0
	local platform = Class.make(J.PlatformSupport)
	Game.instance = Class.make(J.ShatteredPixelDungeon, platform)
	Game.platform = platform
	Game.instance.requestedReset = false

	unseeded()
	SPDSettings.intro(false)
	guidePagesFound()
	SPDSettings.customSeed(SEED)
	GamesInProgress.selectedClass = J.HeroClass.WARRIOR
	GamesInProgress.randomizedClass = false
	GamesInProgress.curSlot = 1
	Dungeon.hero = nil
	Dungeon.daily = false
	Dungeon.dailyReplay = false

	local got: { [string]: string } = {}
	Dungeon.initSeed()
	Mob.clearHeldAllies()
	Dungeon.init()
	local level = Dungeon.newLevel()
	Dungeon.switchLevel(level, -1)
	local seedLine = "S seed " .. string.format("%d", Dungeon.seed) .. " " .. Dungeon.customSeedText
	gameFiles("floor1", got)

	local exit = level:getTransition(J.LevelTransition.Type.REGULAR_EXIT)
	Level.beforeTransition()
	Mob.holdAllies(Dungeon.level)
	Dungeon.saveAll()
	Dungeon.depth = exit.destDepth
	Dungeon.branch = exit.destBranch
	level = Dungeon.newLevel()
	Dungeon.switchLevel(level, level:getTransition(exit.destType):cell())
	gameFiles("floor2", got)

	-- the client leaves; a new server and a new client read the files back from the DataStore
	leave(files, svc)
	svc = server(store)
	files = clientFiles(svc)
	Dungeon.hero = nil
	Dungeon.level = nil
	Mob.clearHeldAllies()
	Dungeon.loadGame(1)
	level = Dungeon.loadLevel(1)
	Dungeon.switchLevel(level, Dungeon.hero.pos)
	gameFiles("restored", got)
	leave(files, svc)
	J.GameScene.endActorThread()

	-- RD_BOOT_DUMP=<file> keeps the port's files, to diff against the fixture
	local dump = require("@lune/process").env.RD_BOOT_DUMP
	if dump ~= nil then
		local lines = { seedLine }
		for key, text in got do
			table.insert(lines, "F " .. key .. " " .. text)
		end
		table.sort(lines)
		fs.writeFile(dump, table.concat(lines, "\n") .. "\n")
	end

	local count = 0
	for line in string.gmatch(fs.readFile("tests/fixtures/boot.txt"), "[^\r\n]+") do
		if string.sub(line, 1, 2) == "S " then
			check(line == seedLine, "seed: original " .. line .. ", port " .. seedLine)
			continue
		end
		local step, path, json = string.match(line, "^F (%S+) (%S+) (.*)$")
		check(step ~= nil, "a fixture line")
		local mine = got[step .. " " .. path]
		check(mine ~= nil, step .. " " .. path .. " was not written by the port")
		local diff = firstDifference(saveValues(json), saveValues(mine), step .. " " .. path)
		check(diff == nil, tostring(diff))
		got[step .. " " .. path] = nil
		count += 1
	end
	check(count == 8, "eight files compared, got " .. count)
	check(next(got) == nil, "the port wrote a file the original did not: " .. tostring(next(got)))
	J.FileUtils.setDefaultFileProperties(J.FileUtils.MemoryStore.new(), "")
end

-- ---------- b. the smoke run: the client's loop with fakes ----------

-- a signal of the fake UserInputService
local function signal(): any
	local s = { handlers = {} }
	function s:Connect(fn: any): any
		table.insert(s.handlers, fn)
		return {
			Disconnect = function()
				local i = table.find(s.handlers, fn)
				if i then
					table.remove(s.handlers, i)
				end
			end,
		}
	end
	function s:fire(...: any)
		for _, fn in table.clone(s.handlers) do
			fn(...)
		end
	end
	return s
end

local uis = {
	InputBegan = signal(),
	InputChanged = signal(),
	InputEnded = signal(),
	MouseBehavior = nil,
	MouseIconEnabled = true,
}
-- the presenter's root frame
local root = { AbsolutePosition = { X = 0, Y = 0 } }

local W, H = 390, 844
local DT = 1 / 60

local app: any = nil
-- the client's pauses and autosave (Platform/Lifecycle), on a clock of frames
local lifecycle: any = nil
local clockT = 0
-- draw-list length per frame, per scene class
local drawn: { [string]: { number } } = {}
local frames = 0

local function sceneName(): string
	local s = J.Game.scene()
	return if s == nil then "none" else Class.simpleName(Class.of(s) :: any)
end

-- the client's frame: render(dt), the presenter counting the draw list
local function frame()
	app:render(DT)
	clockT += DT
	if lifecycle ~= nil then
		lifecycle:step()
	end
	frames += 1
end

-- a mouse event at (x, y), through the client's input adapter
local function mouse(kind: string, x: number, y: number)
	local io = {
		UserInputType = { Name = "MouseButton1" },
		UserInputState = { Name = if kind == "up" then "End" else "Begin" },
		KeyCode = { Name = "Unknown" },
		Position = { X = x, Y = y, Z = 0 },
	}
	if kind == "down" then
		uis.InputBegan:fire(io, false)
	else
		uis.InputEnded:fire(io, false)
	end
end

-- a click on a point of a camera's view
local function clickAt(cam: any, x: number, y: number)
	local s = cam:cameraToScreen(x, y)
	mouse("down", s.x + 0.5, s.y + 0.5)
	frame()
	mouse("up", s.x + 0.5, s.y + 0.5)
	frame()
end

local function click(c: any)
	check(c ~= nil, "nothing to click")
	clickAt(c:camera(), c:centerX(), c:centerY())
end

local function key(name: string)
	local io = {
		UserInputType = { Name = "Keyboard" },
		UserInputState = { Name = "Begin" },
		KeyCode = { Name = name },
		Position = { X = 0, Y = 0, Z = 0 },
	}
	uis.InputBegan:fire(io, false)
	frame()
	uis.InputEnded:fire(io, false)
	frame()
end

-- frames until the scene is of the class, or fails after `limit`
local function waitFor(name: string, limit: number?)
	for _ = 1, limit or 600 do
		if sceneName() == name and not J.Game.switchingScene() then
			return
		end
		frame()
	end
	error("waited for " .. name .. ", still on " .. sceneName(), 2)
end

-- the first member, depth first, for which pred holds
local function find(g: any, pred: (any) -> boolean): any
	if g == nil then
		return nil
	end
	if pred(g) then
		return g
	end
	if Class.isA(g, J.Group) and g.members ~= nil then
		for i = 1, g.length do
			local m = g.members._a[i]
			if m ~= nil then
				local r = find(m, pred)
				if r ~= nil then
					return r
				end
			end
		end
	end
	return nil
end

local function windowOf(cls: any): any
	return find(J.Game.scene(), function(g: any): boolean
		return Class.isA(g, cls)
	end)
end

-- a button whose text is `text`
local function button(g: any, text: string): any
	return find(g, function(m: any): boolean
		return Class.isA(m, J.StyledButton) and m.active and m:text() == text
	end)
end

-- makes and starts the game as the client does (init.client.luau), over the server's files
local function boot(svc: any): any
	local Game = J.Game
	local files = clientFiles(svc)
	Game.version = J.Rebrand.VERSION
	Game.versionCode = 932
	local platform = Class.make(J.PlatformSupport)
	platform.input = Input.new(root, uis)
	-- a phone: GUI points, no keyboard (the mobile interface: the bag is a toolbar button)
	platform.density = function(): number
		return 1
	end
	platform.isDesktop = function(): boolean
		return false
	end
	Game.sceneClass = nil
	app = Class.make(J.ShatteredPixelDungeon, platform)
	Game.present = function(_list: any, count: number)
		local name = sceneName()
		drawn[name] = drawn[name] or {}
		table.insert(drawn[name], count)
	end
	app:create()
	app:resize(W, H)
	lifecycle = Lifecycle.new({
		app = app,
		clock = function(): number
			return clockT
		end,
		saves = function(): number
			return files.gameSaves
		end,
	})
	return files
end

-- ---------- in the dungeon ----------

-- frames until the hero waits for input with nothing moving (game_scene.spec's settle)
local function settle(): number
	local Dungeon, Actor, GameScene = J.Dungeon, J.Actor, J.GameScene
	local n = 0
	while n < 1200 do
		frame()
		n += 1
		if J.Game.switchingScene() or sceneName() ~= "GameScene" then
			break
		end
		local t = GameScene.actorThread()
		if
			Dungeon.hero._ready
			and not Dungeon.hero.sprite.isMoving
			and t ~= nil
			and coroutine.status(t) == "suspended"
			and Actor.processing()
		then
			-- one frame more: the interface (the toolbar's tools) follows the hero on its update
			frame()
			break
		end
	end
	return n
end

-- a click on a cell of the dungeon
local function clickCell(cell: number)
	local w = J.DungeonTilemap.tileCenterToWorld(cell)
	clickAt(J.Camera.main, w.x, w.y)
	settle()
end

-- the first passable, seen, empty cell at the given distance from the hero
local function cellAt(dist: number): number
	local Dungeon, Actor = J.Dungeon, J.Actor
	local l = Dungeon.level
	for c = 0, l:length() - 1 do
		if
			l:distance(Dungeon.hero.pos, c) == dist
			and l.passable[c]
			and l.heroFOV[c]
			and Actor.findChar(c) == nil
			and l.heaps:get(c) == nil
			and l.traps:get(c) == nil
		then
			return c
		end
	end
	return -1
end

-- a cell as cellAt finds one, that no level transition and no chasm is on: walking there stays
-- on the floor
local function quietCell(dist: number): number
	local Dungeon, Actor = J.Dungeon, J.Actor
	local l = Dungeon.level
	for c = 0, l:length() - 1 do
		if
			l:distance(Dungeon.hero.pos, c) == dist
			and l.passable[c]
			and not l.pit[c]
			and l.heroFOV[c]
			and Actor.findChar(c) == nil
			and l.heaps:get(c) == nil
			and l.traps:get(c) == nil
			and l:getTransition(c) == nil
		then
			return c
		end
	end
	return -1
end

-- a living enemy next to the hero, or nil
local function adjacentEnemy(): any
	local Dungeon = J.Dungeon
	for _, m in Dungeon.level.mobs do
		if
			m:isAlive()
			and m.alignment == J.Char.Alignment.ENEMY
			and Dungeon.level:adjacent(m.pos, Dungeon.hero.pos)
			and Dungeon.level.heroFOV[m.pos]
		then
			return m
		end
	end
	return nil
end

-- clicks an enemy until it dies (or `limit` clicks)
local function fight(m: any, limit: number): number
	local n = 0
	while m:isAlive() and n < limit and sceneName() == "GameScene" do
		clickCell(m.pos)
		n += 1
	end
	return n
end

-- walks toward a cell as a player does: straight to it once it is known, else to the known
-- passable cell nearest to it (not one the hero stood on or failed to reach already), fighting
-- what comes next to the hero; stops when done() holds. Returns whether it did.
local function walkToward(target: number, done: () -> boolean, limit: number): boolean
	local Dungeon, Actor = J.Dungeon, J.Actor
	local tried: { [number]: boolean } = {}
	for _ = 1, limit do
		if done() then
			return true
		end
		if sceneName() ~= "GameScene" or J.Game.switchingScene() then
			return done()
		end
		local enemy = adjacentEnemy()
		if enemy ~= nil then
			fight(enemy, 30)
			continue
		end
		local l = Dungeon.level
		local hero = Dungeon.hero
		tried[hero.pos] = true
		local goal = -1
		if (l.visited[target] or l.mapped[target]) and not tried[target] then
			goal = target
		else
			local best = math.huge
			for c = 0, l:length() - 1 do
				if (l.visited[c] or l.mapped[c]) and l.passable[c] and not tried[c] and Actor.findChar(c) == nil then
					local d = l:distance(c, target) * 1000 + l:distance(c, hero.pos)
					if d < best then
						best, goal = d, c
					end
				end
			end
		end
		if goal == -1 then
			return done()
		end
		local from = hero.pos
		clickCell(goal)
		if Dungeon.hero.pos == from and goal ~= target then
			tried[goal] = true
		elseif goal == target and Dungeon.hero.pos ~= target then
			tried[target] = Dungeon.hero.pos == from
		end
	end
	return done()
end

local function log(s: string)
	print("[boot] " .. s)
end

local function heroLine(tag: string)
	local Dungeon = J.Dungeon
	local h = Dungeon.hero
	log(
		string.format(
			"%s: %s depth %d cell %d HP %d/%d, %d items, %d gold",
			tag,
			sceneName(),
			Dungeon.depth,
			h.pos,
			h.HP,
			h.HT,
			h.belongings.backpack.items:size(),
			Dungeon.gold
		)
	)
end

-- ---------- the run ----------

local function drawStats()
	local names = {}
	for name in drawn do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local counts = table.clone(drawn[name])
		table.sort(counts)
		log(
			string.format(
				"draw list %-16s %5d frames  min %5d  median %5d  max %5d",
				name,
				#counts,
				counts[1],
				counts[(#counts + 1) // 2],
				counts[#counts]
			)
		)
	end
end

-- a new game object in a fresh client: what the process kept from the last one is let go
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
	lifecycle = nil
	unseeded()
end

-- What a player who closed the tab now would find: the client's push (it runs after each frame),
-- the server writing every changed group as PlayerRemoving does, then a new server and a new
-- client reading the DataStore. Returns GamesInProgress' info on slot 1 there, the hero's bundle
-- from its game.dat, and the size in bytes of the game folder's files; the game played here goes
-- on, on its own files.
local function onServer(svc: any, store: any, files: any): (any, any, number)
	local FileUtils, GamesInProgress = J.FileUtils, J.GamesInProgress
	assert(files:push(), "pushed")
	svc:flush(svc.sessions[USER], true)
	local other = server(store)
	local fresh = SaveStore.new(function(request: any): any
		return other:handle(USER, request)
	end, function() end)
	assert(fresh:load(), "a new client loaded the files")
	FileUtils.setDefaultFileProperties(fresh, "")
	GamesInProgress.setUnknown(1)
	local info = GamesInProgress.check(1)
	local hero = if info ~= nil then FileUtils.bundleFromFile(GamesInProgress.gameFile(1)):getBundle("hero") else nil
	local bytes = 0
	local folder = GamesInProgress.gameFolder(1)
	for _, name in FileUtils.filesInDir(folder) do
		bytes += #(fresh:read(folder .. "/" .. name) or "")
	end
	FileUtils.setDefaultFileProperties(files, "")
	GamesInProgress.setUnknown(1)
	return info, hero, bytes
end

local function smokeRun()
	local Dungeon, SPDSettings, Badges, Messages = J.Dungeon, J.SPDSettings, J.Badges, J.Messages
	local store = fakeDataStore()

	-- an earlier session of a player who has won once (custom seeds need the VICTORY badge) and
	-- has seen the intro: settings and badges.dat on the server
	relaunch()
	local svc = server(store)
	local files = clientFiles(svc)
	SPDSettings.version(932)
	SPDSettings.intro(false)
	-- the title's congratulations were shown after that win
	SPDSettings.victoryNagged(true)
	Dungeon.customSeedText = ""
	Badges.loadGlobal()
	Badges.unlock(Badges.Badge.VICTORY)
	Badges.saveGlobal(true)
	leave(files, svc)

	-- the game starts: WelcomeScene goes on to the title
	svc = server(store)
	files = boot(svc)
	waitFor("TitleScene")
	log("title after " .. frames .. " frames")

	click(J.Game.scene().btnPlay)
	waitFor("HeroSelectScene")
	local hs = J.Game.scene()
	local warrior = nil
	for _, b in hs.heroBtns do
		if b.cl == J.HeroClass.WARRIOR then
			warrior = b
		end
	end
	click(warrior)
	check(J.GamesInProgress.selectedClass == J.HeroClass.WARRIOR, "the Warrior is chosen")

	-- the custom seed, typed into WndTextInput from the options
	click(hs.btnOptions)
	check(hs.optionsPane.visible, "the options are open")
	click(hs.optionsPane.buttons:get(0))
	local wnd = windowOf(J.WndTextInput)
	check(wnd ~= nil, "the seed window is open")
	wnd.textBox.textField:type(SEED)
	click(button(wnd, Messages.get(J.HeroSelectScene, "custom_seed_set")))
	check(windowOf(J.WndTextInput) == nil, "the seed window closed")
	log("custom seed " .. SPDSettings.customSeed())
	check(SPDSettings.customSeed() ~= "", "the seed is set")
	click(hs.btnOptions)

	click(hs.startBtn)
	waitFor("InterlevelScene")
	-- the region's story is tapped away with Continue, as a player does
	for _ = 1, 900 do
		local s = J.Game.scene()
		if sceneName() ~= "InterlevelScene" then
			break
		end
		local b = s.btnContinue
		if b ~= nil and b.active and b:alpha() == 1 and not J.Game.switchingScene() then
			click(b)
		else
			frame()
		end
	end
	waitFor("GameScene")
	settle()
	check(Dungeon.depth == 1, "on floor 1")
	check(Dungeon.hero.heroClass == J.HeroClass.WARRIOR, "a Warrior")
	heroLine("arrived")

	-- a new run is on the server as soon as floor 1 is entered: Dungeon.switchLevel saved it
	local slotInfo, saved, bytes = onServer(svc, store, files)
	check(slotInfo ~= nil and slotInfo.depth == 1, "a new run is saved at once")
	check(saved:getInt("pos") == Dungeon.hero.pos, "where the hero arrived")
	log(string.format("floor 1 saved on arrival: %d bytes in the game folder", bytes))

	-- a walk
	local start = Dungeon.hero.pos
	clickCell(cellAt(3))
	check(Dungeon.hero.pos ~= start, "the hero walked")
	heroLine("walked")

	-- the bag, opened from the toolbar and closed with the back key
	click(J.Game.scene().toolbar.btnInventory)
	check(windowOf(J.WndBag) ~= nil, "the bag is open")
	key("Escape")
	check(windowOf(J.WndBag) == nil, "the bag is closed")

	-- an item picked up: the nearest plain heap, walked to
	local Heap = J.Heap
	local picked = false
	local heaps = {}
	for _, hp in Dungeon.level.heaps:valueList() do
		if hp.type == Heap.Type.HEAP then
			table.insert(heaps, hp)
		end
	end
	table.sort(heaps, function(a: any, b: any)
		return Dungeon.level:distance(a.pos, Dungeon.hero.pos) < Dungeon.level:distance(b.pos, Dungeon.hero.pos)
	end)
	for _, hp in heaps do
		local before = Dungeon.hero.belongings.backpack.items:size() + Dungeon.gold
		local cell = hp.pos
		walkToward(cell, function(): boolean
			return Dungeon.level.heaps:get(cell) ~= hp
		end, 60)
		if Dungeon.hero.belongings.backpack.items:size() + Dungeon.gold > before then
			picked = true
			heroLine("picked up at " .. cell)
			break
		end
	end
	check(picked, "an item was picked up")

	-- a rat fought, if one is near
	for _, m in Dungeon.level.mobs do
		if Class.isA(m, J.Rat) and m:isAlive() and Dungeon.level:distance(m.pos, Dungeon.hero.pos) <= 6 then
			local clicks = fight(m, 40)
			log("fought a rat at " .. m.pos .. " for " .. clicks .. " clicks, alive " .. tostring(m:isAlive()))
			break
		end
	end

	-- the exit, found and taken: walked to, then tapped again to go down
	local exit = Dungeon.level:exit()
	local function leaving(): boolean
		return sceneName() ~= "GameScene" or J.Game.switchingScene()
	end
	walkToward(exit, function(): boolean
		return leaving() or Dungeon.hero.pos == exit
	end, 120)
	for _ = 1, 3 do
		if leaving() then
			break
		end
		clickCell(exit)
	end
	check(Dungeon.hero:isAlive(), "the hero lives")
	waitFor("InterlevelScene")
	waitFor("GameScene")
	settle()
	check(Dungeon.depth == 2, "on floor 2")
	heroLine("floor 2")

	-- the Roblox menu opened during a walk: the pause waits for the hero to stop, then saves once
	local far = -1
	for d = 6, 3, -1 do
		far = quietCell(d)
		if far ~= -1 then
			break
		end
	end
	check(far ~= -1, "a cell to walk to")
	local grace = lifecycle.grace
	lifecycle.grace = math.huge
	local w = J.DungeonTilemap.tileCenterToWorld(far)
	clickAt(J.Camera.main, w.x, w.y)
	for _ = 1, 10 do
		if not Dungeon.hero._ready then
			break
		end
		frame()
	end
	check(not Dungeon.hero._ready, "the hero walks")
	local before = lifecycle.saves
	lifecycle:pause("menu")
	check(lifecycle.saves == before, "nothing saved in the middle of the walk")
	for _ = 1, 600 do
		if lifecycle.saves ~= before then
			break
		end
		frame()
	end
	check(lifecycle.saves == before + 1, "the pause saved when the walk ended")
	check(Dungeon.hero._ready, "with the hero waiting for orders")
	slotInfo, saved = onServer(svc, store, files)
	check(saved:getInt("pos") == Dungeon.hero.pos, "where the walk ended")
	settle()
	lifecycle:resume("menu")
	lifecycle.grace = grace
	heroLine("paused after a walk")

	-- the autosave: a turn played, then half a minute: a closed tab finds the floor as it was
	clickCell(quietCell(2))
	clockT += Lifecycle.AUTOSAVE
	frame()
	local pos, hp, items = Dungeon.hero.pos, Dungeon.hero.HP, Dungeon.hero.belongings.backpack.items:size()
	slotInfo, saved, bytes = onServer(svc, store, files)
	check(slotInfo ~= nil and slotInfo.depth == 2, "the autosave is on floor 2")
	check(saved:getInt("pos") == pos and saved:getInt("HP") == hp, "with the hero where it stands")
	check(slotInfo.hp == hp and items > 0, "and its HP")
	local GamesInProgress = J.GamesInProgress
	local sent = #files:read(GamesInProgress.gameFile(1))
		+ #files:read(GamesInProgress.depthFile(1, Dungeon.depth, Dungeon.branch))
	log(
		string.format(
			"autosaved on floor 2: %d bytes sent (game.dat and the floor), %d in the game folder; "
				.. "%d saves so far, %.1f ms each on average, %.1f ms the longest",
			sent,
			bytes,
			lifecycle.saves,
			lifecycle.totalMs / math.max(1, lifecycle.saves),
			lifecycle.maxMs
		)
	)

	-- the window loses focus: the game pauses, and GameScene saves
	local pauses = lifecycle.saves
	lifecycle:pause("focus")
	check(lifecycle.saves == pauses + 1, "the pause saved")
	log(
		string.format(
			"%d saves in the first session, %.1f ms each on average, %.1f ms the longest",
			lifecycle.saves,
			lifecycle.totalMs / math.max(1, lifecycle.saves),
			lifecycle.maxMs
		)
	)
	local savedPos, savedHP = Dungeon.hero.pos, Dungeon.hero.HP
	leave(files, svc)

	-- a new game object over the files the server kept continues the game
	relaunch()
	svc = server(store)
	files = boot(svc)
	waitFor("TitleScene")
	click(J.Game.scene().btnPlay)
	waitFor("StartScene")
	local slot = find(J.Game.scene(), function(g: any): boolean
		return Class.isA(g, J.StartScene.SaveSlotButton) and g.slot == 1 and not g.newGame
	end)
	check(slot ~= nil, "the saved game is listed")
	click(slot)
	local info = windowOf(J.WndGameInProgress)
	check(info ~= nil, "the saved game's window")
	click(button(info, Messages.get(J.WndGameInProgress, "continue")))
	waitFor("InterlevelScene")
	waitFor("GameScene")
	settle()
	check(Dungeon.depth == 2, "continued on floor 2")
	check(Dungeon.hero.pos == savedPos, "at the cell it was saved at")
	check(Dungeon.hero.HP == savedHP, "with its HP")
	heroLine("continued")
	local at = Dungeon.hero.pos
	clickCell(cellAt(2))
	check(Dungeon.hero.pos ~= at, "and plays on")
	heroLine("played on")
	lifecycle:pause("focus")
	leave(files, svc)

	-- a first start: no settings, WelcomeScene's intro goes straight to choosing a hero
	relaunch()
	files = boot(server(fakeDataStore()))
	waitFor("WelcomeScene")
	local enter = find(J.Game.scene(), function(g: any): boolean
		return Class.isA(g, J.StyledButton) and g.active and g.visible
	end)
	click(enter)
	waitFor("HeroSelectScene")
	log("a first start goes from WelcomeScene to HeroSelectScene")
	relaunch()

	drawStats()
	log(frames .. " frames in all")
end

-- The run, with every error the game catches and reports counted: as in the original, a reported
-- error (Game.reportException: Music, Sample.load, a save on pause, a levelgen timeout...) does not
-- stop the game, so the run fails on any report rather than on raised errors alone.
function spec.b_smoke_run_plays_through_the_interface()
	local Game = J.Game
	local reportException = Game.reportException
	local reports: { string } = {}
	Game.reportException = function(tr: any)
		table.insert(reports, tostring(tr) .. "\n" .. debug.traceback())
	end
	check(J.ShatteredPixelDungeon.reportException == Game.reportException, "the game reports through Game")
	local ok, err = pcall(smokeRun)
	Game.reportException = reportException
	if not ok then
		error(err, 0)
	end
	check(#reports == 0, #reports .. " error(s) reported, the first:\n" .. tostring(reports[1]))
end

return spec
