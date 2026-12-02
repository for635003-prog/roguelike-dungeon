-- GameScene, CellSelector and InterlevelScene (issue #100) against the original: every line of
-- tests/fixtures/game_scene.txt, printed by tools/oracle/GameSceneOracle.java from the original's
-- classes run headless, is rebuilt here by the same calls on the port, in the same order, and
-- compared word by word (numbers within 1e-3; game.dat as JSON values).
--
-- Five new games (seeds 1 to 5, at 360x640, 640x360, 1280x720 and 1920x1080 device pixels) go
-- through InterlevelScene DESCEND with no hero: its tree, every frame's phase, time left and
-- loading text, the region intro story tapped away with Continue, the switch to GameScene. Then
-- GameScene's tree to two levels (the world groups in order and what each holds: tilemaps, level
-- visuals, heap sprites, the hero and mob sprites, fog, the HUD), Camera.main after create() and
-- after 30 frames, and the hero and mobs. On seed 1 a scripted run follows, each step driven
-- through GameScene.handleCell (CellSelector.select and the default listener) with frames of
-- 1/60 s until the hero waits again: a walk, a rat added beside the hero and attacked until it
-- dies, food dropped and picked up, food dropped under the hero and the cell examined (the
-- WndOptions with one button per object), a walk onto the exit that descends; then game.dat as saved by
-- the descent, the InterlevelScene of floor 2 and floor 2's GameScene. On seed 2, CellSelector's
-- input: a tap on a cell through pointer events, a drag of the camera, the mouse wheel out and in,
-- and the W key held for 20 frames.
--
-- The HUD and the windows are other packages' (ported in parallel): tree lines of the HUD classes
-- the port does not have yet are left out of the fixture, and a group's member count is the count
-- of what is left. Both sides keep AttackIndicator inactive with no candidates (it draws from the
-- game's generator). A visual's line carries its colour (multipliers and offsets), and each
-- InterlevelScene frame the alpha of every member, so the fades are compared too. The first guide pages are read and found and the
-- tutorial is off before each game: EntranceRoom places those pages from Random.pushGenerator()
-- with no seed, which no two runs of the original repeat. What a headless run cannot show: no frame is drawn, so
-- the presenter's work (A3) is the lead's check in Studio.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local f32 = J.Jm.f32

local TAGS =
	{ P = true, Z = true, S = true, K = true, I = true, H = true, M = true, B = true, L = true, D = true, E = true }

local fixture: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/game_scene.txt"), "[^\r\n]+") do
	local tag = string.sub(line, 1, 1)
	if (TAGS[tag] and string.sub(line, 2, 2) == " ") or tag == "." then
		table.insert(fixture, line)
	end
end

local got: { string } = {}
local function p(s: string)
	table.insert(got, s)
end

local function f(v: number): string
	return string.format("%.9g", v)
end

local function flag(b: any): string
	return if b then "1" else "0"
end

-- ---------------- the HUD the port may not have yet ----------------

local HUD = {
	"MenuPane",
	"StatusPane",
	"BossHealthBar",
	"ResumeIndicator",
	"LootIndicator",
	"AttackIndicator",
	"GameLog",
	"Toolbar",
	"InventoryPane",
	"TargetHealthIndicator",
	"CharHealthIndicator",
	"Banner",
}
local unportedHud: { [string]: boolean } = {}
for _, name in HUD do
	if not J.has(name) then
		unportedHud[name] = true
	end
end

-- drops the lines of unported HUD classes (and what is under them), and takes each dropped member
-- off the count of the depth-1 group that listed it
local function withoutUnported(lines: { string }): { string }
	local out = {}
	local skipDepth: number? = nil
	local group: number? = nil -- index in out of the last depth-1 group line
	for _, line in lines do
		local dots, name = string.match(line, "^(%.+)(%S+)")
		if dots == nil then
			skipDepth = nil
			group = nil
			table.insert(out, line)
			continue
		end
		local depth = #dots
		if skipDepth ~= nil and depth > skipDepth then
			continue
		end
		skipDepth = nil
		if unportedHud[name] then
			skipDepth = depth
			if depth == 2 and group ~= nil then
				local head, n, rest = string.match(out[group], "^(%.%S+ G )(%d+)( .*)$")
				out[group] = head .. (tonumber(n) :: number - 1) .. rest
			end
			continue
		end
		table.insert(out, line)
		if depth == 1 then
			group = if string.match(line, "^%.%S+ G ") then #out else nil
		end
	end
	return out
end

-- ---------------- the tree (GameSceneOracle.tree) ----------------

-- a visual's colour: its multipliers and offsets (rm gm bm am ra ga ba aa)
local function colour(v: any): string
	return table.concat({ f(v.rm), f(v.gm), f(v.bm), f(v.am), f(v.ra), f(v.ga), f(v.ba), f(v.aa) }, " ")
end

-- the alpha a member shows: a visual's am and aa, or those of the first visual inside a group
-- (depth first: a text block's first word, a button's background); "-" when there is none
local function alphaOf(g: any): string
	if Class.isA(g, J.Visual) then
		return f(g.am) .. " " .. f(g.aa)
	end
	if Class.isA(g, J.Group) then
		for i = 1, g.length do
			local m = g.members._a[i]
			if m ~= nil then
				local a = alphaOf(m)
				if a ~= "-" then
					return a
				end
			end
		end
	end
	return "-"
end

local function node(g: any, depth: number)
	local parts = { string.rep(".", depth) .. Class.of(g).__name }
	if Class.isA(g, J.Component) then
		table.insert(parts, "C " .. f(g:left()) .. " " .. f(g:top()) .. " " .. f(g:width()) .. " " .. f(g:height()))
	elseif Class.isA(g, J.Visual) then
		table.insert(
			parts,
			"V " .. f(g.x) .. " " .. f(g.y) .. " " .. f(g:width()) .. " " .. f(g:height()) .. " " .. colour(g)
		)
	elseif Class.isA(g, J.Group) then
		local n = 0
		for i = 1, g.length do
			if g.members._a[i] ~= nil then
				n += 1
			end
		end
		table.insert(parts, "G " .. n)
	else
		table.insert(parts, "Z")
	end
	table.insert(parts, flag(g.visible) .. flag(g.active))
	local line = table.concat(parts, " ")
	if Class.isA(g, J.RenderedText) or Class.isA(g, J.StyledButton) then
		line ..= " | " .. tostring(g:text())
	end
	p(line)
	if depth < 2 and Class.isA(g, J.Group) and not Class.isA(g, J.Component) then
		for i = 1, g.length do
			local m = g.members._a[i]
			if m ~= nil then
				node(m, depth + 1)
			end
		end
	end
end

local function tree(tag: string, root: any)
	p("S " .. tag)
	for i = 1, root.length do
		local m = root.members._a[i]
		if m ~= nil then
			node(m, 1)
		end
	end
end

local function camera(tag: string)
	local c = J.Camera.main
	p(table.concat({ "K", tag, c.x, c.y, c.width, c.height, f(c:zoom()), f(c.scroll.x), f(c.scroll.y) }, " "))
end

-- ---------------- frames and scenes ----------------

local scene: any = nil
local LOG: { string } = {}
local function record(text: string): boolean
	table.insert(LOG, text)
	return false
end

local function frame()
	local Game = J.Game
	Game.elapsed = f32(1 / 60)
	Game.timeTotal = f32(Game.timeTotal + Game.elapsed)
	scene:update()
	J.Camera.updateAll()
end

local function switching(): boolean
	return J.Game.instance.requestedReset == true
end

-- the unseeded generators, as the oracle's: the stack with only its base, and Collections' own
local function unseeded()
	local Random = J.Random
	Random.JRandom.unseeded = function()
		return Random.JRandom.fromLong(0, 4242)
	end
	Random.resetGenerators()
	J.Collections.r = Random.JRandom.fromLong(0, 31 * 4242)
end

-- Game.switchScene() as the original's step() makes it
local function switchScene()
	local Game = J.Game
	local c = Game.sceneClass
	Game.instance.requestedReset = false
	local nextScene = Class.make(c)
	J.Camera.reset()
	if scene ~= nil then
		scene:destroy()
	end
	scene = nextScene
	Game.instance._scene = nextScene
	-- the original's GameScene makes a GameLog, which takes the log signal for itself (replace) before
	-- the arrival is logged: until the port has GameLog, the record stops listening the same way
	if Class.isA(nextScene, J.GameScene) and not J.has("GameLog") then
		J.GLog.update:remove(record)
	end
	nextScene:create()
	-- the oracle listens again after GameLog has taken the signal (the port's has no GameLog yet)
	J.GLog.update:add(record)
	Game.elapsed = 0
	Game.timeScale = 1
	Game.timeTotal = 0
	-- the oracle's freeze of the emitters in GameScene (they draw from the game's generator on the
	-- original's render thread, while its actor thread may draw too)
	if Class.isA(nextScene, J.GameScene) then
		J.Emitter.freezeEmitters = true
		Game.timeTotal = 2
		-- the oracle sets the unseeded generators again (its loader leaves the base in a state that
		-- differs between runs of the original)
		unseeded()
	end
	-- the oracle's freezeAttack(): AttackIndicator draws from the game's generator
	if Class.isA(scene, J.GameScene) and scene.attack ~= nil then
		scene.attack.active = false
		-- Hero.ready() asks it to check the enemies (AttackIndicator.updateState), which picks one
		-- with Random.element: its candidates are kept empty, as the oracle's list that adds nothing
		local candidates = Class.make(J.ArrayList)
		candidates.add = function()
			return false
		end
		scene.attack.candidates = candidates
	end
end

local function tap(cam: any, x: number, y: number)
	local PointerEvent = J.PointerEvent
	local s = cam:cameraToScreen(x, y)
	PointerEvent.addPointerEvent(Class.make(PointerEvent, s.x, s.y, 0, PointerEvent.Type.DOWN, PointerEvent.LEFT))
	PointerEvent.processPointerEvents()
	PointerEvent.addPointerEvent(Class.make(PointerEvent, s.x, s.y, 0, PointerEvent.Type.UP, PointerEvent.LEFT))
	PointerEvent.processPointerEvents()
end

local function interlevelFrame(i: number)
	local phase, timeLeft = scene:state()
	local text = string.gsub(scene.loadingText:text(), " ", "_")
	local parts = { "I", i, phase:name(), f(timeLeft), text, tostring(switching()), "A" }
	-- the fades: what each member of the scene shows (the gradient's aa, the loading text, the
	-- story, its background, Continue and the hide button)
	for k = 1, scene.length do
		local m = scene.members._a[k]
		if m ~= nil then
			table.insert(parts, alphaOf(m))
		end
	end
	p(table.concat(parts, " "))
end

-- an InterlevelScene up to its switch to GameScene; the story's Continue is tapped once it shows
local function interlevel(tag: string)
	tree("interlevel " .. tag, scene)
	local i = 0
	while not switching() and i < 600 do
		frame()
		interlevelFrame(i)
		local b = scene.btnContinue
		if b ~= nil and b.active and b:alpha() == 1 and not switching() then
			tree("story " .. tag, scene)
			tap(b:camera(), b:centerX(), b:centerY())
			p("E continue")
		end
		i += 1
	end
end

-- ---------------- the hero ----------------

-- frames until the hero waits for input with nothing moving
local function settle(): number
	local Dungeon, Actor, GameScene = J.Dungeon, J.Actor, J.GameScene
	local n = 0
	while n < 900 do
		frame()
		n += 1
		if switching() then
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
			break
		end
	end
	return n
end

local function hero(tag: string, frames: number)
	local Dungeon, Actor = J.Dungeon, J.Actor
	local h = Dungeon.hero
	p(table.concat({
		"H",
		tag,
		frames,
		h.pos,
		h.HP,
		h.HT,
		tostring(h._ready),
		f(Actor.now()),
		f(h.sprite.x),
		f(h.sprite.y),
		string.format("%d", J.Random._top().shi * 16777216 + J.Random._top().slo),
	}, " "))
	local mobs = {}
	for _, m in Dungeon.level.mobs do
		table.insert(mobs, m)
	end
	table.sort(mobs, function(a, b)
		return a.pos < b.pos
	end)
	for _, m in mobs do
		local vis = if m.sprite ~= nil then tostring(m.sprite.visible) else "-"
		p(table.concat({ "M", Class.of(m).__name, m.pos, m.HP, vis }, " "))
	end
	for _, hp in Dungeon.level.heaps:valueList() do
		local hl = { "P", hp.pos, hp.type:name() }
		for _, i in hp.items do
			table.insert(hl, Class.of(i).__name .. "x" .. i:quantity())
		end
		p(table.concat(hl, " "))
	end
	local b = { "B" }
	for _, i in h.belongings.backpack.items do
		table.insert(b, Class.of(i).__name .. "x" .. i:quantity())
	end
	p(table.concat(b, " "))
	for _, l in LOG do
		p("L " .. string.gsub(l, "\n", " "))
	end
	table.clear(LOG)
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
			and l.plants:get(c) == nil
		then
			return c
		end
	end
	return -1
end

local function script()
	local GameScene, Dungeon, Actor = J.GameScene, J.Dungeon, J.Actor
	GameScene.handleCell(cellAt(3))
	hero("walk", settle())

	local c = cellAt(1)
	local rat = Class.make(J.Rat)
	rat.pos = c
	rat.state = rat.HUNTING
	GameScene.add(rat)
	Dungeon.level:occupyCell(rat)
	hero("rat", settle())
	for i = 0, 19 do
		if not rat:isAlive() then
			break
		end
		GameScene.handleCell(rat.pos)
		hero("attack" .. i, settle())
	end

	c = cellAt(1)
	Dungeon.level:drop(Class.make(J.Food), c).sprite:drop()
	hero("dropped", settle())
	GameScene.handleCell(c)
	hero("pickup", settle())

	-- examine mode on a cell with two objects (the hero and a heap): WndOptions with one button
	-- per name, which is hidden again without a choice
	Dungeon.level:drop(Class.make(J.Food), Dungeon.hero.pos)
	GameScene.examineCell(Dungeon.hero.pos)
	local wnd = nil
	for k = 1, scene.length do
		local m = scene.members._a[k]
		if m ~= nil and Class.isA(m, J.Window) then
			wnd = m
		end
	end
	assert(wnd ~= nil, "examineCell showed no window")
	p(table.concat({
		"E examine",
		Class.simpleName(Class.of(wnd) :: any),
		wnd.width,
		wnd.height,
		tostring(GameScene.showingWindow()),
	}, " "))
	tree("examine", wnd)
	wnd:hide()
	p("E examined " .. tostring(GameScene.showingWindow()))

	local exit = Dungeon.level:exit()
	local nextCell = -1
	for _, n in J.PathFinder.NEIGHBOURS8 do
		local d = exit + n
		if Dungeon.level.passable[d] and Actor.findChar(d) == nil then
			nextCell = d
			break
		end
	end
	Dungeon.hero.pos = nextCell
	Dungeon.hero.sprite:place(nextCell)
	Dungeon.observe()
	GameScene.updateFog()
	hero("at exit", settle())
	-- a tap on the exit walks onto it; a tap on the exit the hero stands on takes it
	local i = 0
	while i < 3 and not switching() do
		GameScene.handleCell(exit)
		local n = settle()
		p(table.concat({
			"E exit",
			i,
			tostring(switching()),
			n,
			Dungeon.hero.pos,
			J.InterlevelScene.mode:name(),
		}, " "))
		i += 1
	end
	assert(switching(), "the hero did not descend")
end

local function pointer(x: number, y: number, typ: any, existing: boolean)
	local PointerEvent = J.PointerEvent
	local e = Class.make(PointerEvent, x, y, 0, typ, PointerEvent.LEFT)
	if existing then
		PointerEvent.addIfExisting(e)
	else
		PointerEvent.addPointerEvent(e)
	end
	PointerEvent.processPointerEvents()
end

local function pressKey(code: number, pressed: boolean)
	local KeyEvent = J.KeyEvent
	KeyEvent.addKeyEvent(Class.make(KeyEvent, code, pressed))
	KeyEvent.processKeyEvents()
end

-- CellSelector's input (the oracle's input()): a tap on a cell two steps away, a drag across the
-- screen, the mouse wheel out and in, and a movement key held for 20 frames
local function input(tag: string)
	local Camera, Game, Type = J.Camera, J.Game, J.PointerEvent.Type
	local w = J.DungeonTilemap.tileCenterToWorld(cellAt(2))
	local s = Camera.main:cameraToScreen(w.x, w.y)
	pointer(s.x, s.y, Type.DOWN, false)
	pointer(s.x, s.y, Type.UP, false)
	hero("tap " .. tag, settle())

	local x, y = Game.width // 2, Game.height // 2
	pointer(x, y, Type.DOWN, false)
	for i = 1, 5 do
		pointer(x + 20 * i, y + 12 * i, Type.DOWN, true)
		frame()
	end
	pointer(x + 100, y + 60, Type.UP, false)
	frame()
	camera("drag " .. tag)

	local ScrollEvent, PointF = J.ScrollEvent, J.PointF
	ScrollEvent.addScrollEvent(Class.make(ScrollEvent, Class.make(PointF, x, y), 3))
	ScrollEvent.processScrollEvents()
	frame()
	camera("wheel out " .. tag)
	ScrollEvent.addScrollEvent(Class.make(ScrollEvent, Class.make(PointF, x, y), -3))
	ScrollEvent.processScrollEvents()
	frame()
	camera("wheel in " .. tag)

	local W = J.GdxInput.Keys.W
	pressKey(W, true)
	for _ = 1, 20 do
		frame()
	end
	pressKey(W, false)
	hero("key " .. tag, settle())
end

local function gameDat(tag: string)
	local b = J.FileUtils.bundleFromFile(J.GamesInProgress.gameFile(1))
	p("D " .. tag .. " " .. b:toString())
end

-- ---------------- the runs ----------------

local function newGame(seed: number, w: number, h: number, play: boolean)
	local Game, SPDSettings, Dungeon, GamesInProgress, Random =
		J.Game, J.SPDSettings, J.Dungeon, J.GamesInProgress, J.Random
	Game.width = w
	Game.height = h
	Game.density = 1
	SPDSettings.interfaceSize(0)
	SPDSettings.scale(0)
	SPDSettings.zoom(0)
	J.PointerEvent.clearListeners()
	J.KeyEvent.clearListeners()
	table.clear(LOG)
	J.FileUtils.deleteDir(GamesInProgress.gameFolder(1))
	unseeded()

	-- no guide page is placed (the original places them from an unseeded generator)
	SPDSettings.intro(false)
	local Document = J.Document
	Document.ADVENTURERS_GUIDE:findPage(Document.GUIDE_INTRO)
	Document.ADVENTURERS_GUIDE:readPage(Document.GUIDE_INTRO)
	Document.ADVENTURERS_GUIDE:findPage(Document.GUIDE_SEARCHING)
	GamesInProgress.selectedClass = J.HeroClass.WARRIOR
	GamesInProgress.randomizedClass = false
	GamesInProgress.curSlot = 1
	Dungeon.hero = nil
	Dungeon.daily = false
	Dungeon.dailyReplay = false
	Dungeon.customSeedText = ""
	Dungeon.seed = seed
	local InterlevelScene, PixelScene = J.InterlevelScene, J.PixelScene
	InterlevelScene.mode = InterlevelScene.Mode.DESCEND
	Game.sceneClass = InterlevelScene
	scene = nil
	switchScene()
	local tag = seed .. " " .. w .. "x" .. h
	p("Z " .. tag .. " " .. PixelScene.defaultZoom .. " " .. f(PixelScene.minZoom) .. " " .. f(PixelScene.maxZoom))
	interlevel(tag)
	switchScene()
	tree("game " .. tag, scene)
	camera("created " .. tag)
	for _ = 1, 30 do
		frame()
	end
	camera("after 30 " .. tag)
	hero("arrived " .. tag, 30)
	if seed == 2 then
		input(tag)
	end
	if play then
		script()
		switchScene()
		gameDat("floor1 " .. tag)
		interlevel("descend " .. tag)
		switchScene()
		tree("floor2 " .. tag, scene)
		camera("floor2 " .. tag)
		hero("floor2 " .. tag, 0)
	end
	J.GameScene.endActorThread()
	scene:destroy()
	scene = nil
end

-- ---------------- comparison ----------------

local function words(s: string): { string }
	local out = {}
	for w in string.gmatch(s, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- MissileWeapon's set_id is a Random.Long() drawn before the generators are set (no two runs of the
-- original agree on it): it is not compared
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

-- game.dat as values, with what the port cannot have yet taken out, each in docs/PORTING.md
-- section 9: the Wandmaker, Blacksmith and Imp quests (J.view until their chapters are ported). The
-- badges and the discovered item types come from HashSets (identity-hash order in the original):
-- they are compared as sets.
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
	return v
end

local function sameLine(want: string, have: string): boolean
	if string.sub(want, 1, 2) == "D " and string.sub(have, 1, 2) == "D " then
		local wTag, wJson = string.match(want, "^D (%S+ %S+ %S+) (.*)$")
		local hTag, hJson = string.match(have, "^D (%S+ %S+ %S+) (.*)$")
		return wTag == hTag and sameValue(saveValues(wJson), saveValues(hJson))
	end
	local wHead, wText = string.match(want, "^(.-) | (.*)$")
	local hHead, hText = string.match(have, "^(.-) | (.*)$")
	if wHead ~= nil or hHead ~= nil then
		if wText ~= hText then
			return false
		end
		want, have = wHead or want, hHead or have
	end
	local a, b = words(want), words(have)
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		local x, y = tonumber(a[i]), tonumber(b[i])
		if x ~= nil and y ~= nil then
			if math.abs(x - y) > 1e-3 then
				return false
			end
		elseif a[i] ~= b[i] then
			return false
		end
	end
	return true
end

local ran = false
local function run()
	if ran then
		return
	end
	ran = true
	local Game, FileUtils = J.Game, J.FileUtils
	FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	Game.version = "4.0.3"
	Game.versionCode = 932
	local platform = Class.make(J.PlatformSupport)
	Game.instance = Class.make(J.ShatteredPixelDungeon, platform)
	Game.platform = platform
	-- the oracle's Game is allocated without its constructor: no reset requested
	Game.instance.requestedReset = false
	J.KeyBindings.setAllBindings(J.SPDAction.getDefaults())
	J.Badges.loadGlobal()
	J.Journal.loadGlobal()
	J.GLog.update:add(record)

	local ok, err = pcall(function()
		newGame(1, 360, 640, true)
		newGame(2, 360, 640, false)
		newGame(3, 640, 360, false)
		newGame(4, 1280, 720, false)
		newGame(5, 1920, 1080, false)
	end)
	if not ok then
		p("ERROR " .. tostring(err))
	end
end

-- The hero and the mobs are added in the order Level.mobs gives them, a HashSet of objects (identity
-- hash order in the original, so no two runs agree), then sorted stably by their bottom: sprites
-- with the same bottom keep that order. Both sides list such ties by their text.
local function sortTies(lines: { string }): { string }
	local out = table.clone(lines)
	local i = 1
	while i <= #out do
		local function key(l: string): string?
			local name, y, h = string.match(l, "^%.%.(%S+Sprite) V %S+ (%S+) %S+ (%S+) ")
			if name == nil or name == "ItemSprite" then
				return nil
			end
			return f((tonumber(y) :: number) + (tonumber(h) :: number))
		end
		local k = key(out[i])
		if k == nil then
			i += 1
			continue
		end
		local j = i
		while out[j + 1] ~= nil and key(out[j + 1]) == k do
			j += 1
		end
		if j > i then
			local tied = table.move(out, i, j, 1, {})
			table.sort(tied)
			table.move(tied, 1, #tied, i, out)
		end
		i = j + 1
	end
	return out
end

local function compare(prefix: string?)
	run()
	local dump = require("@lune/process").env.RD_GAME_SCENE_DUMP
	if dump ~= nil then
		fs.writeFile(dump, table.concat(got, "\n") .. "\n")
	end
	local want = sortTies(withoutUnported(fixture))
	got = sortTies(got)
	local bad = {}
	for i = 1, math.max(#want, #got) do
		local w, h = want[i], got[i]
		if prefix ~= nil and w ~= nil and string.sub(w, 1, #prefix) ~= prefix then
			continue
		end
		if w == nil or h == nil or not sameLine(w, h) then
			table.insert(
				bad,
				`line {i}:\n  want {string.sub(w or "nil", 1, 300)}\n  got  {string.sub(h or "nil", 1, 300)}`
			)
			if #bad >= 6 then
				break
			end
		end
	end
	if #bad > 0 then
		error(table.concat(bad, "\n"), 2)
	end
end

return {
	["every line of the original's run, in order"] = function()
		compare(nil)
	end,
}
