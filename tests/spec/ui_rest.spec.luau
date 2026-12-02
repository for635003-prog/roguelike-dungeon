-- The alchemy, journal and remaining interface classes (issue #131) against the original: every
-- line of tests/fixtures/ui_rest.txt, printed by tools/oracle/UiRestOracle.java and UiRestCases.java
-- from the original's classes run headless (text measured by its own FreeType), is rebuilt here by
-- the same calls on the port, in the same order, and compared word by word (numbers within 1e-3).
-- Under four screens (360x640, 640x360, 1280x720, 1920x1080), with WindowsACases' warrior's new
-- game (seed 1) and floor 1, the tree of each after layout (each member's bounds, colours,
-- visibility, frames and texts, a window's size and camera):
-- - WndChanges, WndChangesTabbed and its second tab;
-- - BadgesList and BadgesGrid for this run and overall, from a profile with set badges (each in a
--   window of its size: a ScrollPane lays out through its parent's camera);
-- - WndJournal on each of its five tabs, the catalog on each of its four pages and the alchemy
--   guide on each of its nine pages (every QuickRecipe row), with notes, found pages and a small
--   fixed set of catalog and bestiary entries on both sides (both empty the lists and add the same
--   few, which keeps the dumps short; badges.spec checks the full lists; no boss, whose sprites
--   need a GameScene for their particles);
-- - CustomNoteButton's note type, depth and item type windows and a CustomNoteWindow;
-- - WndEnergizeItem for a stack and a single item; WndDailies with no, a latest and a replayed
--   daily (one date from before 1970);
-- - AlchemyScene empty, with three seeds put in, and with the split guide on the wide screens;
-- - SurfaceScene by day and by night under a seeded generator (the oracle sets its time zone so
--   the local hour is 12 or 23, this spec sets the clock GregorianCalendar reads to such an hour),
--   the night one with an earth guardian and a grave;
-- - after the last screen, the energy bookkeeping ("B" lines: energy, the energy crystal's use
--   count, items crafted, the toolkit's charge, the repeat and cancel buttons, the last
--   ingredients, the stacks in the backpack and the hero's cooldown; the scene's tree after the
--   main steps): AlchemyScene.combine and craftItem cooking mystery meat, again from its last
--   ingredients, with nothing put in, and with an Alchemist's Toolkit whose energy is spent first;
--   WndEnergizeItem.energizeOne and energizeAll on healing potions inside the alchemy scene and
--   outside it (no GameScene, as GameScene.pickUp and status do nothing without one, and the
--   hero's sprite hidden, so no floating text is asked for).
-- As in windows_b.spec, GameScene is a stand-in put in J with the original's `show` and
-- `selectItem`; the windows the note button opens land on it.
--
-- Not reached headless, here or in the oracle: what most buttons finally do (they need a GameScene,
-- a toolbar or a running game; combine and energizing are called directly instead), the sprites'
-- and emitters' animation, and the bosses' entries. The first crafting badge's banner is posted to
-- the render thread; both sides run it at once.
local fs = require("@lune/fs")
local L = require("../lib/load")
local UiDump = require("../lib/ui_dump")
local J = L.shared("J")
local Class = J.Class

local got: { string } = {}
local U = UiDump.new(J, got)
local p, dump, clear = U.p, U.dump, U.clear

local SCREENS = {
	{ 360, 640, 1, 0 },
	{ 640, 360, 1, 0 },
	{ 1280, 720, 1, 0 },
	{ 1920, 1080, 1, 0 },
}

local WRAP = "The quick brown fox jumps over the lazy dog. _Highlighted words_ and "
	.. "**bold ones** (in parentheses) end here."

local SEED = 1

-- ---------------- WindowsACases' test item ----------------

local TestItem = Class.new("WindowsACases$TestItem", J.Item)
function TestItem:init()
	J.Item.init(self)
	self._image = J.ItemSpriteSheet.DAGGER
	self._defaultAction = "EXTRA"
end
function TestItem:actions(hero: any): any
	local a = J.Item.actions(self, hero)
	a:add("EXTRA")
	return a
end
function TestItem:actionName(action: string, hero: any): string
	return if action == "EXTRA" then "An extra action" else J.Item.actionName(self, action, hero)
end
function TestItem:name(): string
	return "Test item"
end
function TestItem:desc(): string
	return "A test item. " .. WRAP
end

-- ---------------- the scenes windows open on (WindowsAOracle.scenes) ----------------

local gameScene: any = nil

local function scenes(s: any)
	J.Game.instance = setmetatable({ _scene = s, requestedReset = false }, J.Game)
	gameScene = Class.make(J.Group)
	-- the oracle's GameScene, allocated without its constructor, is not active
	gameScene.active = false
	local fake = {}
	function fake.show(w: any)
		gameScene:addToFront(w)
	end
	function fake.selectItem(listener: any): any
		local wnd = J.WndBag.getBag(listener)
		fake.show(wnd)
		return wnd
	end
	rawset(J, "GameScene", fake)
end

local function cleanup()
	rawset(J, "GameScene", nil)
end

-- the newest window a group holds, taken out of it
local function popLast(g: any): any
	local w = nil
	for _, m in U.members(g) do
		if m ~= nil and Class.isA(m, J.Window) then
			w = m
		end
	end
	if w ~= nil then
		g:remove(w)
	end
	return w
end

-- a component in a window of its size (a ScrollPane lays out through its parent's camera)
local function dumpComponent(label: string, c: any, w: number, h: number)
	local wnd = Class.make(J.Window)
	wnd:resize(w, h)
	wnd:add(c)
	c:setRect(0, 0, w, h)
	dump(label, wnd)
	wnd:destroy()
end

-- ---------------- a new game (WindowsACases.newGame) ----------------

local function newGame(): any
	local GamesInProgress = J.GamesInProgress
	GamesInProgress.selectedClass = J.HeroClass.WARRIOR
	GamesInProgress.randomizedClass = false
	GamesInProgress.curSlot = 1
	J.Badges.loadGlobal()
	J.Journal.loadGlobal()
	local Dungeon = J.Dungeon
	Dungeon.hero = nil
	Dungeon.daily, Dungeon.dailyReplay = false, false
	Dungeon.customSeedText = ""
	Dungeon.seed = SEED
	J.Actor.fixTime()
	J.Mob.clearHeldAllies()
	Dungeon.init()
	local hero = Dungeon.hero
	local pack = hero.belongings.backpack
	pack.items:add(Class.make(J.Dagger):identify():upgrade(2))
	pack.items:add(Class.make(J.PotionOfHealing):quantity(2))
	pack.items:add(Class.make(J.ScrollOfUpgrade):quantity(2))
	pack.items:add(Class.make(J.WandOfMagicMissile))
	pack.items:add(Class.make(J.RingOfAccuracy))
	local cursed = Class.make(J.LeatherArmor)
	cursed.cursed = true
	cursed.cursedKnown = true
	pack.items:add(cursed)
	pack.items:add(Class.make(J.ThrowingKnife):quantity(3))
	pack.items:add(Class.make(TestItem))
	local pouch = hero.belongings:getItem(J.VelvetPouch)
	pouch.items:add(Class.make(J.Sungrass.Seed):quantity(2))
	Dungeon.gold = 57
	Dungeon.energy = 0

	Dungeon.level = Dungeon.newLevel()
	J.DungeonTileSheet.setupVariance(Dungeon.level.map.length, Dungeon.seedCurDepth())
	Class.make(J.DungeonTerrainTilemap)
	Class.make(J.TerrainFeaturesTilemap, Dungeon.level.plants, Dungeon.level.traps)
	return hero
end

-- ---------------- the change windows ----------------

local function changes()
	local Icons = J.Icons
	local w = Class.make(J.WndChanges, Icons.get(Icons.INFO), "A change", WRAP)
	dump("changes", w)
	w:destroy()
	clear()
	local t = Class.make(
		J.WndChangesTabbed,
		Icons.get(Icons.INFO),
		"Tabbed changes",
		WRAP,
		"Short.",
		WRAP .. " " .. WRAP .. " " .. WRAP
	)
	dump("changes tabbed", t)
	t:select(1)
	dump("changes tabbed 2", t)
	t:destroy()
	clear()
end

-- ---------------- badges ----------------

local LOCAL_BADGES = {
	"MONSTERS_SLAIN_1",
	"MONSTERS_SLAIN_2",
	"GOLD_COLLECTED_1",
	"ITEM_LEVEL_1",
	"LEVEL_REACHED_1",
	"FOOD_EATEN_1",
}
local GLOBAL_BADGES = {
	"MONSTERS_SLAIN_1",
	"MONSTERS_SLAIN_2",
	"GOLD_COLLECTED_1",
	"ITEM_LEVEL_1",
	"LEVEL_REACHED_1",
	"FOOD_EATEN_1",
	"STRENGTH_ATTAINED_1",
	"BOSS_SLAIN_1",
	"DEATH_FROM_FIRE",
	"GAMES_PLAYED_1",
	"CATALOG_ONE_EQUIPMENT",
	"RESEARCHER_1",
}

local function badges()
	local Badges, Bundle, JArray = J.Badges, J.Bundle, J.JArray
	local global = Class.make(Bundle)
	global:put("badges", JArray.from(GLOBAL_BADGES))
	J.FileUtils.bundleToFile(Badges.BADGES_FILE, global)
	Badges.unload()
	Badges.loadGlobal()
	local localBundle = Class.make(Bundle)
	localBundle:put("badges", JArray.from(LOCAL_BADGES))
	Badges.loadLocal(localBundle)

	dumpComponent("badges list local", Class.make(J.BadgesList, false), 115, 144)
	dumpComponent("badges list global", Class.make(J.BadgesList, true), 126, 180)
	dumpComponent("badges grid local", Class.make(J.BadgesGrid, false), 115, 144)
	dumpComponent("badges grid global", Class.make(J.BadgesGrid, true), 126, 180)
	clear()
end

-- ---------------- the journal ----------------

local function journalWorld()
	local Catalog, Bestiary, Document, Notes = J.Catalog, J.Bestiary, J.Document, J.Notes
	for _, c in Catalog.values() do
		c.seen:clear()
		c._useCount:clear()
	end
	for _, b in Bestiary.values() do
		b.seen:clear()
		b._encounterCount:clear()
	end
	Catalog.MELEE_WEAPONS:addItems(J.Dagger, J.WornShortsword, J.MagesStaff)
	Catalog.ARMOR:addItems(J.LeatherArmor, J.WarriorArmor)
	Catalog.ENCHANTMENTS:addItems(J.Blazing)
	Catalog.GLYPHS:addItems(J.Brimstone)
	Catalog.RINGS:addItems(J.RingOfAccuracy)
	Catalog.POTIONS:addItems(J.PotionOfHealing, J.PotionOfStrength)
	Catalog.EXOTIC_POTIONS:addItems(J.PotionOfShielding)
	Catalog.SCROLLS:addItems(J.ScrollOfUpgrade)
	Catalog.MISC_CONSUMABLES:addItems(J.Gold, J.EnergyCrystal)
	for _, c in
		{
			J.Dagger,
			J.MagesStaff,
			J.LeatherArmor,
			J.WarriorArmor,
			J.Blazing,
			J.PotionOfHealing,
			J.RingOfAccuracy,
			J.Gold,
		}
	do
		Catalog.setSeen(c)
	end
	Catalog.countUses(J.Dagger, 3)
	Catalog.countUses(J.PotionOfHealing, 2)
	Catalog.countUses(J.Gold, 57)

	Bestiary.REGIONAL:addEntities(J.Rat, J.Snake, J.Gnoll)
	Bestiary.TRAP:addEntities(J.WornDartTrap)
	Bestiary.PLANT:addEntities(J.Sungrass)
	Bestiary.setSeen(J.Rat)
	Bestiary.countEncounter(J.Rat)
	Bestiary.countEncounter(J.Rat)
	Bestiary.countEncounter(J.Rat)
	Bestiary.setSeen(J.WornDartTrap)
	Bestiary.setSeen(J.Sungrass)
	Bestiary.countEncounter(J.Sungrass)
	Bestiary.countEncounter(J.Sungrass)

	for i = 0, 2 do
		Document.ADVENTURERS_GUIDE:findPage(i)
	end
	Document.ADVENTURERS_GUIDE:readPage(0)
	for i = 0, 8 do
		Document.ALCHEMY_GUIDE:findPage(i)
	end
	Document.SEWERS_GUARD:findPage(0)

	Notes.add(Class.make(Notes.CustomRecord, "A custom note", "Its text."))
	Notes.add(Class.make(Notes.CustomRecord, 2, "On floor two", ""))
	Notes.add(Notes.Landmark.ALCHEMY, 1)
	J.Statistics.deepestFloor = 3
end

local function journalCase(label: string)
	local WndJournal = J.WndJournal
	WndJournal.INSTANCE = nil
	local w = Class.make(WndJournal)
	dump(label, w)
	w:destroy()
	WndJournal.INSTANCE = nil
	clear()
end

local function journal()
	local WndJournal = J.WndJournal
	journalWorld()
	for i = 0, 4 do
		WndJournal.last_index = i
		journalCase("journal " .. i)
	end
	WndJournal.last_index = 3
	for k = 0, 3 do
		WndJournal.CatalogTab.currentItemIdx = k
		journalCase("journal catalog " .. k)
	end
	WndJournal.CatalogTab.currentItemIdx = 0
	WndJournal.last_index = 2
	for k = 0, 8 do
		WndJournal.AlchemyTab.currentPageIdx = k
		journalCase("journal alchemy " .. k)
	end
	WndJournal.AlchemyTab.currentPageIdx = 0
	WndJournal.last_index = 4
	WndJournal.BadgesTab.global = true
	journalCase("journal badges global")
	WndJournal.BadgesTab.global = false
	WndJournal.last_index = 0
end

-- ---------------- custom notes ----------------

local function notes()
	local btn = Class.make(J.CustomNoteButton)
	btn:onClick()
	local noteSelect = popLast(gameScene)
	dump("note select", noteSelect)
	noteSelect:onSelect(1)
	local depth = popLast(gameScene)
	dump("note depth", depth)
	depth:destroy()
	noteSelect:onSelect(3)
	local itemType = popLast(gameScene)
	dump("note type", itemType)
	itemType:destroy()
	noteSelect:onBackPressed()
	noteSelect:destroy()
	btn:destroy()
	local Notes = J.Notes
	local rec = Notes.getRecords(Notes.CustomRecord):get(0)
	local cw = Class.make(J.CustomNoteButton.CustomNoteWindow, rec, nil)
	dump("note window", cw)
	cw:destroy()
	clear()
end

-- ---------------- energizing ----------------

local function energize()
	local WndEnergizeItem, WndInfoItem = J.WndEnergizeItem, J.WndInfoItem
	WndInfoItem.INSTANCE = nil
	local w = Class.make(WndEnergizeItem, Class.make(J.PotionOfHealing):quantity(3), nil)
	dump("energize stack", w)
	w:destroy()
	WndInfoItem.INSTANCE = nil
	w = Class.make(WndEnergizeItem, Class.make(J.Dagger), nil)
	dump("energize one", w)
	w:destroy()
	WndInfoItem.INSTANCE = nil
	clear()
end

-- ---------------- dailies ----------------

local function dailies()
	local Long = J.Long
	local r = J.Rankings.INSTANCE
	local function key(ms: number): any
		return Long.box(Long.fromNumber(ms))
	end
	r.dailyScoreHistory:clear()
	r.dailyScoreHistory:put(key(1764460800000), 12345)
	r.dailyScoreHistory:put(key(1764547200000), 678)
	r.dailyScoreHistory:put(key(1764547200000 - 5429503678976), 9)
	r.latestDaily = nil
	r.latestDailyReplay = nil
	local w = Class.make(J.WndDailies)
	dump("dailies", w)
	w:destroy()
	r.latestDaily = Class.make(J.Rankings.Record)
	w = Class.make(J.WndDailies)
	dump("dailies latest", w)
	w:destroy()
	r.latestDailyReplay = r.latestDaily
	w = Class.make(J.WndDailies)
	dump("dailies replay", w)
	w:destroy()
	r.latestDaily = nil
	r.latestDailyReplay = nil
	r.dailyScoreHistory:clear()
	clear()
end

-- ---------------- the alchemy scene ----------------

local function alchemy(width: number)
	local AlchemyScene, Dungeon = J.AlchemyScene, J.Dungeon
	AlchemyScene.splitAlchGuide = false
	Dungeon.hero.belongings.backpack.items:add(Class.make(J.Fadeleaf.Seed))
	local a = Class.make(AlchemyScene)
	a:create()
	dump("alchemy", a)
	local seeds = J.ArrayList.of(Class.make(J.Sungrass.Seed):quantity(2), Class.make(J.Fadeleaf.Seed))
	a:populate(seeds, Dungeon.hero.belongings)
	dump("alchemy seeds", a)
	a:destroy()
	clear()
	if width >= 1280 then
		AlchemyScene.splitAlchGuide = true
		a = Class.make(AlchemyScene)
		a:create()
		dump("alchemy split", a)
		a:destroy()
		AlchemyScene.splitAlchGuide = false
		clear()
	end
end

-- ---------------- the surface ----------------

-- a time whose local hour is `hour`, near the runner's pinned day
local function timeAt(hour: number): number
	local base = 1794744000
	for k = 0, 47 do
		local t = base + k * 3600
		if (os.date("*t", t) :: any).hour == hour then
			return t
		end
	end
	error("no time with hour " .. hour)
end

local function surface()
	local Calendar, Dungeon, Random = J.GregorianCalendar, J.Dungeon, J.Random
	local now = Calendar.now
	for _, hour in { 12, 23 } do
		local t = timeAt(hour)
		Calendar.now = function(): number
			return t
		end
		local earth, hilt = nil, nil
		local items = Dungeon.hero.belongings.backpack.items
		if hour == 23 then
			earth = Class.make(J.WandOfLivingEarth):upgrade(3)
			hilt = Class.make(J.BrokenHilt)
			items:add(earth)
			items:add(hilt)
		end
		J.SurfaceScene.Cloud.lastIndex = -1
		Random.pushGenerator(7)
		local s = Class.make(J.SurfaceScene)
		s:create()
		dump("surface " .. hour, s)
		s:destroy()
		Random.popGenerator()
		if earth ~= nil then
			items:remove(earth)
			items:remove(hilt)
		end
		clear()
	end
	Calendar.now = now
end

-- ---------------- the energy bookkeeping ----------------

local healing: any = nil

local function qty(cls: any): number
	local i = J.Dungeon.hero.belongings:getItem(cls)
	return if i == nil then 0 else i:quantity()
end

local function bk(label: string, a: any)
	local AlchemyScene, Dungeon = J.AlchemyScene, J.Dungeon
	local toolkit = AlchemyScene.toolkit
	local last = {}
	for _, i in AlchemyScene.lastIngredients do
		table.insert(last, (string.gsub(i:name(), " ", "_")) .. "*" .. i:quantity() .. ",")
	end
	p(table.concat({
		"B",
		label,
		"energy",
		Dungeon.energy,
		"uses",
		J.Catalog.useCount(J.EnergyCrystal),
		"crafted",
		J.Statistics.itemsCrafted,
		"charge",
		if toolkit == nil then -1 else toolkit:availableEnergy(),
		"repeat",
		if a == nil then "-" else tostring(a.repeat_.active),
		"cancel",
		if a == nil then "-" else tostring(a.cancel.active),
		"last",
		if #last == 0 then "-" else table.concat(last),
		"meat",
		qty(J.MysteryMeat),
		"stewed",
		qty(J.StewedMeat),
		"healing",
		if healing == nil then "-" else tostring(healing:quantity()),
		"cooldown",
		Dungeon.hero:cooldown(),
	}, " "))
end

-- AlchemyScene.combine and craftItem (cooking mystery meat, alone and with the toolkit's energy) and
-- WndEnergizeItem.energizeOne and energizeAll inside the alchemy scene and outside it
local function bookkeeping(scene: any)
	local AlchemyScene, Dungeon, Game, WndEnergizeItem = J.AlchemyScene, J.Dungeon, J.Game, J.WndEnergizeItem
	local hero = Dungeon.hero
	local pack = hero.belongings.backpack.items
	AlchemyScene.splitAlchGuide = false
	Dungeon.energy = 3
	pack:add(Class.make(J.MysteryMeat):quantity(2))
	local a = Class.make(AlchemyScene)
	a:create()
	Game.instance._scene = a
	bk("start", a)
	a:populate(J.ArrayList.of(Class.make(J.MysteryMeat)), hero.belongings)
	a:combine(0)
	bk("one meat", a)
	dump("bookkeeping one meat", a)
	local again = Class.make(J.ArrayList)
	again:addAll(AlchemyScene.lastIngredients)
	a:populate(again, hero.belongings)
	a:combine(0)
	bk("again", a)
	a:combine(0)
	bk("empty", a)
	a:destroy()
	clear()

	local toolkit = Class.make(J.AlchemistsToolkit)
	toolkit._charge = 1
	AlchemyScene.assignToolkit(toolkit)
	Dungeon.energy = 1
	pack:add(Class.make(J.MysteryMeat):quantity(2))
	a = Class.make(AlchemyScene)
	a:create()
	Game.instance._scene = a
	a:populate(J.ArrayList.of(Class.make(J.MysteryMeat):quantity(2)), hero.belongings)
	bk("toolkit start", a)
	-- the third item crafted earns the first crafting badge, whose banner PixelScene.showBadge posts
	-- to the render thread: it runs at once here, as the oracle runs it
	local post = Game.runOnRenderThread
	Game.runOnRenderThread = function(c: () -> ())
		c()
	end
	local ok, err = pcall(function()
		a:combine(0)
	end)
	Game.runOnRenderThread = post
	if not ok then
		error(err, 0)
	end
	bk("toolkit", a)
	dump("bookkeeping toolkit", a)
	AlchemyScene.clearToolkit()

	healing = Class.make(J.PotionOfHealing):quantity(3)
	pack:add(healing)
	WndEnergizeItem.energizeOne(healing)
	bk("energize one", a)
	WndEnergizeItem.energizeAll(healing)
	bk("energize all", a)
	dump("bookkeeping energized", a)
	a:destroy()
	clear()

	-- outside the alchemy scene: no GameScene (GameScene.pickUp does nothing without one, as the
	-- original's static does), and the hero's sprite hidden (its floating text needs a GameScene)
	Game.instance._scene = scene
	local GameScene = J.GameScene
	GameScene.pickUp = function() end
	hero.sprite = Class.make(J.HeroSprite)
	hero.sprite.visible = false
	healing = Class.make(J.PotionOfHealing):quantity(3)
	pack:add(healing)
	bk("outside start", nil)
	WndEnergizeItem.energizeOne(healing)
	bk("outside one", nil)
	p("B outside identified " .. tostring(healing:isIdentified()))
	WndEnergizeItem.energizeAll(healing)
	bk("outside all", nil)
	hero.sprite = nil
	healing = nil
	GameScene.pickUp = nil
	clear()
end

-- ---------------- the run ----------------

local function settings()
	local Game, FileUtils = J.Game, J.FileUtils
	FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	Game.versionCode = 932
	Game.realTime = 0
	Game.platform = Class.make(J.PlatformSupport)
	J.KeyBindings.setAllBindings(J.SPDAction.getDefaults())
	J.Rebrand.ON = false
end

-- a screen, a new game and the scenes windows open on; returns the scene
local function screen(s: { number }): any
	local Game, SPDSettings, PixelScene, Dungeon = J.Game, J.SPDSettings, J.PixelScene, J.Dungeon
	Game.width = s[1]
	Game.height = s[2]
	Game.density = s[3]
	SPDSettings.interfaceSize(s[4])
	SPDSettings.scale(0)
	clear()
	Dungeon.challenges = 0
	cleanup()
	newGame()
	local sc = Class.make(PixelScene)
	sc:create()
	scenes(sc)
	return sc
end

-- ---------------- the items' own windows (UiRestCases.itemWindows) ----------------

local function packNames(): string
	local b = {}
	for _, i in J.Dungeon.hero.belongings.backpack.items do
		table.insert(b, (Class.of(i) :: any).__name .. "*" .. i:quantity())
	end
	return table.concat(b, ",")
end

local function nthOf(g: any, cls: any, n: number): any
	local k = 0
	for _, m in U.members(g) do
		if m ~= nil and Class.isA(m, cls) then
			if k == n then
				return m
			end
			k += 1
		end
	end
	error("no member " .. n)
end

local function itemWindows(scene: any)
	local Dungeon, Statistics, Random = J.Dungeon, J.Statistics, J.Random
	local hero = Dungeon.hero
	local pack = hero.belongings.backpack.items
	J.Item.curUser = hero
	-- no GameScene, as after the bookkeeping: GameScene.pickUp does nothing without one
	J.GameScene.pickUp = function() end
	-- the fake GameScene's flash for a guide page, a no-op as the original's static with no scene
	J.GameScene.flashForDocument = function() end
	hero.sprite = Class.make(J.HeroSprite)
	hero.sprite.visible = false
	scene:add(hero.sprite)

	local cata = Class.make(J.TrinketCatalyst)
	pack:add(cata)
	Statistics.itemsCrafted = 0
	Random.pushGenerator(31)
	local wt = Class.make(J.TrinketCatalyst.wndTrinket(), cata)
	local nextInt = Random.Int()
	Random.popGenerator()
	scene:addToFront(wt)
	dump("trinket window", wt)
	local rolled = {}
	for _, t in cata.rolledTrinkets do
		table.insert(rolled, " " .. (Class.of(t) :: any).__name)
	end
	p("X trinkets" .. table.concat(rolled) .. " next " .. nextInt)
	nthOf(wt, J.ItemButton, 2):onClick()
	local rw = popLast(scene)
	dump("trinket reward", rw)
	scene:addToFront(rw)
	nthOf(rw, J.RedButton, 0):onClick()
	p(
		`X trinket confirm pack {packNames()} crafted {Statistics.itemsCrafted} shown {wt.parent ~= nil} {rw.parent ~= nil}`
	)
	clear()

	local stone = Class.make(J.StoneOfAugmentation)
	pack:add(stone)
	J.Item.curItem = stone
	local sword = Class.make(J.Sword)
	sword.augment = J.Weapon.Augment.SPEED
	local WndAugment = J.StoneOfAugmentation.wndAugment()
	local wa = Class.make(WndAugment, stone, sword)
	scene:addToFront(wa)
	dump("augment weapon", wa)
	wa:hide()
	local leather = Class.make(J.LeatherArmor)
	local wb = Class.make(WndAugment, stone, leather)
	scene:addToFront(wb)
	dump("augment armor", wb)
	wb:hide()
	clear()

	local rose = Class.make(J.DriedRose)
	local WndGhostHero = J.DriedRose.wndGhostHero()
	local wg = Class.make(WndGhostHero, rose)
	scene:addToFront(wg)
	dump("ghost empty", wg)
	wg:hide()
	rose.weapon = Class.make(J.Quarterstaff)
	rose.armor = Class.make(J.LeatherArmor)
	local wh = Class.make(WndGhostHero, rose)
	scene:addToFront(wh)
	dump("ghost equipped", wh)
	nthOf(wh, J.ItemButton, 0):onClick()
	p(`X ghost weapon {rose.weapon == nil} pack {packNames()}`)
	dump("ghost taken back", wh)
	wh:hide()
	clear()
end

local function guessWindow(scene: any)
	local Dungeon, Random = J.Dungeon, J.Random
	local hero = Dungeon.hero
	J.Item.curUser = hero
	Random.pushGenerator(5)
	J.Ring.initGems()
	Random.popGenerator()
	for _, c in J.Generator.Category.RING.classes do
		if c ~= J.RingOfMight then
			Class.make(c):setKnown()
		end
	end
	local stone = Class.make(J.StoneOfIntuition)
	hero.belongings.backpack.items:add(stone)
	J.Item.curItem = stone
	local ring = Class.make(J.RingOfMight)
	local wg = Class.make(J.StoneOfIntuition.wndGuess(), stone, ring)
	scene:addToFront(wg)
	dump("guess ring", wg)
	for _, m in U.members(wg) do
		if m ~= nil and Class.isA(m, J.IconButton) and not Class.isA(m, J.RedButton) then
			m:onClick()
			break
		end
	end
	dump("guess picked", wg)
	nthOf(wg, J.RedButton, 0):onClick()
	p(
		`X guess known {ring:isKnown()} tracker {hero:buff(J.StoneOfIntuition.IntuitionUseTracker) ~= nil} pack {packNames()} shown {wg.parent ~= nil}`
	)
	J.Ring.clearGems()
	clear()
end

local function run()
	local PixelScene = J.PixelScene
	settings()
	for _, s in SCREENS do
		local sc = screen(s)
		p(table.concat({ "Z", s[1], s[2], s[3], s[4], PixelScene.defaultZoom, tostring(PixelScene.landscape()) }, " "))
		changes()
		badges()
		journal()
		notes()
		energize()
		dailies()
		alchemy(s[1])
		surface()
		clear()
		if s[1] == 1920 then
			bookkeeping(sc)
			itemWindows(sc)
			guessWindow(sc)
		end
	end
end

-- ---------------- direct calls ----------------

-- What other packages' classes do with this package's: the original calls them with no condition, so
-- the port must too, whatever J's class index reports (a second module of the same simple name
-- makes J.has false). Here J.has says these classes are missing; each call must still act.
local HIDDEN = { AlchemyScene = true, WndJournal = true, ArabicUtils = true }

local function directCalls()
	local realHas = J.has
	rawset(J, "has", function(name: string): boolean
		if HIDDEN[name] then
			return false
		end
		return realHas(name)
	end)
	local ok, err = pcall(function()
		local Game, AlchemyScene = J.Game, J.AlchemyScene
		-- SpiritForm.java: AlchemyScene.assignToolkit(toolkit); Game.switchScene(AlchemyScene.class)
		local toolkit = Class.make(J.AlchemistsToolkit)
		Game.sceneClass = nil
		Game.instance.requestedReset = false
		J.SpiritForm.applyActiveArtifactEffect(nil, toolkit)
		assert(AlchemyScene.toolkit == toolkit, "SpiritForm did not assign the toolkit")
		assert(Game.sceneClass == AlchemyScene, "SpiritForm did not switch to the alchemy scene")
		assert(Game.instance.requestedReset, "SpiritForm did not ask for the scene switch")
		AlchemyScene.clearToolkit()
		Game.instance.requestedReset = false

		-- MenuPane.java's journal button: GameScene.show(new WndJournal())
		local WndJournal = J.WndJournal
		WndJournal.INSTANCE = nil
		local btn = Class.make(J.MenuPane.JournalButton)
		btn:onClick()
		local w = popLast(gameScene)
		assert(w ~= nil and Class.isA(w, WndJournal), "the journal button showed no WndJournal")
		w:destroy()
		WndJournal.INSTANCE = nil
		btn:destroy()

		-- WndSettings.java's credits in Arabic: converted by ArabicUtils and laid right to left
		local Messages, Languages = J.Messages, J.Languages
		Messages.setup(Languages.ARABIC)
		local tab = Class.make(J.WndSettings.LangsTab)
		tab:setSize(120, 200)
		tab.btnCredits:onClick()
		local credits = popLast(J.Game.scene())
		assert(credits ~= nil, "the credits button showed no window")
		local text = nil
		for _, m in U.members(credits) do
			if m ~= nil and Class.isA(m, J.RenderedTextBlock) and m.rightToLeft then
				text = m
			end
		end
		assert(text ~= nil, "the Arabic credits are not laid right to left")
		local title = J.ArabicUtils.convertTextBlockForDisplay(Messages.titleCase(Messages.get(tab, "translators")))
		local tokens, found = text._tokens, false
		for i = 0, tokens.length - 1 do
			found = found or tokens[i] == title
		end
		assert(found, "the Arabic credits are not converted")
		credits:destroy()
		tab:destroy()
		Messages.setup(Languages.ENGLISH)
	end)
	rawset(J, "has", realHas)
	if not ok then
		J.Messages.setup(J.Languages.ENGLISH)
		error(err, 0)
	end
end

return {
	["this package's classes are called directly, as the original calls them"] = function()
		local ok, err = xpcall(function()
			settings()
			screen(SCREENS[1])
			directCalls()
		end, debug.traceback)
		cleanup()
		J.Rebrand.ON = true
		if not ok then
			error(err, 0)
		end
	end,
	["the alchemy, journal and remaining interface lay out as the original"] = function()
		local ok, err = xpcall(run, debug.traceback)
		cleanup()
		J.Rebrand.ON = true
		if not ok then
			error("the port's run failed after " .. #got .. " lines: " .. tostring(err), 0)
		end
		UiDump.compare(UiDump.lines(fs.readFile("tests/fixtures/ui_rest.txt")), got)
	end,
}
