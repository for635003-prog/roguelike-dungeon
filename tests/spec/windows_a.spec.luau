-- The item and information windows (issue #99) against the original: every line of
-- tests/fixtures/windows_a.txt, printed by tools/oracle/WindowsAOracle.java and WindowsACases.java
-- from the original's classes run headless (text measured by its own FreeType), is rebuilt here by
-- the same calls on the port, in the same order, and compared word by word (numbers within 1e-3).
-- Under five screens (360x640, 640x360, 1280x720, 1920x1080 with the mobile and the full interface),
-- with a warrior's new game (Dungeon.init, seed 1) and its first floor and items added to the backpack: the tree
-- of every window after layout (each member's bounds, colours, visibility, frames and texts, the
-- window's size and camera) and what inputs do.
--
-- The oracle opens windows on two scenes: Game.scene() is a PixelScene, and GameScene.show() adds
-- to a GameScene allocated without its constructor. Here GameScene is a stand-in put in J with the
-- same `show` (add to a group) and `selectItem` (the original's: show WndBag.getBag(listener), as
-- it does with no inventory pane), so the port's calls through J.view reach it. What the oracle
-- cannot reach headless, and so neither does this spec: what WndUpgrade's two buttons do (both
-- need the hero's sprite and GameScene's emitters), and the item actions a WndUseItem button runs
-- for real items (a test item prints the action it is sent instead).
local fs = require("@lune/fs")
local L = require("../lib/load")
local UiDump = require("../lib/ui_dump")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm

local got: { string } = {}
local U = UiDump.new(J, got)
local p, dump, clear = U.p, U.dump, U.clear

local SCREENS = {
	{ 360, 640, 1, 0 },
	{ 640, 360, 1, 0 },
	{ 1280, 720, 1, 0 },
	{ 1920, 1080, 1, 0 },
	{ 1920, 1080, 1, 2 },
}

local WRAP = "The quick brown fox jumps over the lazy dog. _Highlighted words_ and "
	.. "**bold ones** (in parentheses) end here."

local SEED = 1

local Keys = J.GdxInput.Keys

-- ---------------- the oracle's test doubles ----------------

-- an item whose actions print what a button sent (WindowsACases.TestItem)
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
-- execute(hero) and execute(hero, action) are one method in the port: no action is the default one
function TestItem:execute(_hero: any, action: string?)
	p("E execute " .. tostring(action or self:defaultAction()))
end
function TestItem:name(): string
	return "Test item"
end
function TestItem:desc(): string
	return "A test item. " .. WRAP
end

local function testSelector(bag: any): any
	local s = Class.make(J.WndBag.ItemSelector)
	function s.textPrompt(_s: any): string
		return "Choose a weapon"
	end
	function s.preferredBag(_s: any): any
		return bag
	end
	function s.itemSelectable(_s: any, item: any): boolean
		return Class.isA(item, J.Weapon) or Class.isA(item, TestItem)
	end
	function s.onSelect(_s: any, item: any)
		p("E onSelect " .. (if item == nil then "null" else Class.of(item).__name))
	end
	return s
end

-- ---------------- the scenes windows open on (WindowsAOracle.scenes, after) ----------------

local scene: any = nil
local gameScene: any = nil

local function scenes(s: any)
	scene = s
	J.Game.instance = setmetatable({ _scene = s, requestedReset = false }, J.Game)
	gameScene = Class.make(J.Group)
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

local function added(g: any, w: any): string
	local names = {}
	for _, m in U.members(g) do
		if m ~= nil and Class.isA(m, J.Window) and m ~= w then
			local c = Class.of(m) :: any
			table.insert(names, c.__name)
			g:remove(m)
			m:destroy()
		end
	end
	return if #names == 0 then " -" else " " .. table.concat(names, " ")
end

local function after(label: string, w: any)
	local sc = J.Game.sceneClass
	p(
		"E "
			.. label
			.. " shown"
			.. (if w == nil then "" else (if w.parent ~= nil then " 1" else " 0"))
			.. " |"
			.. added(scene, w)
			.. " |"
			.. added(gameScene, w)
			.. " | "
			.. (if sc == nil then "-" else sc.__name)
	)
	J.Game.sceneClass = nil
end

local function close(w: any)
	if w.parent ~= nil then
		w:hide()
	end
end

-- the RedButtons and InventorySlots among a window's members, in member order
local function ofClass(g: any, cls: any): { any }
	local out = {}
	for _, m in U.members(g) do
		if m ~= nil and Class.isA(m, cls) then
			table.insert(out, m)
		end
	end
	return out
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

	-- floor 1 of the seed, with the tilemaps WndInfoCell, WndInfoTrap and WndInfoPlant draw from
	Dungeon.level = Dungeon.newLevel()
	J.DungeonTileSheet.setupVariance(Dungeon.level.map.length, Dungeon.seedCurDepth())
	Class.make(J.DungeonTerrainTilemap)
	Class.make(J.TerrainFeaturesTilemap, Dungeon.level.plants, Dungeon.level.traps)
	return hero
end

-- ---------------- the cases (WindowsACases) ----------------

local function messages()
	local Icons, Messages = J.Icons, J.Messages
	dump("titled", Class.make(J.WndTitledMessage, Icons.get(Icons.INFO), "A title", WRAP))
	clear()
	dump(
		"titled long",
		Class.make(
			J.WndTitledMessage,
			Icons.get(Icons.WARNING),
			"A long title for a long message",
			WRAP .. "\n\n" .. WRAP .. " " .. WRAP .. "\n" .. WRAP .. " " .. WRAP .. " " .. WRAP .. "\n\n" .. WRAP
		)
	)
	clear()
	dump(
		"titled bar",
		Class.make(J.WndTitledMessage, Class.make(J.IconTitle, Class.make(J.Dagger)), Messages.get(J.Dagger, "desc"))
	)
	clear()
	dump("error", Class.make(J.WndError, "Something failed. " .. WRAP))
	clear()
end

local function infoItem()
	local hero = J.Dungeon.hero
	local items = {
		hero.belongings._weapon,
		hero.belongings._armor,
		Class.make(J.Dagger),
		Class.make(J.Dagger):identify():upgrade(2),
		Class.make(J.LeatherArmor):identify():degrade(),
		Class.make(J.PotionOfHealing),
		Class.make(J.WandOfMagicMissile),
		Class.make(J.Gold, 30),
		Class.make(J.PlateArmor),
	}
	for _, i in items do
		local w = Class.make(J.WndInfoItem, i)
		dump("infoitem " .. Class.of(i).__name, w)
	end
	clear()
	local first = Class.make(J.WndInfoItem, Class.make(J.Dagger))
	scene:addToFront(first)
	Class.make(J.WndInfoItem, Class.make(J.Gold, 1))
	p("E infoitem replaced " .. (if first.parent ~= nil then 1 else 0))
	clear()

	local heap = Class.make(J.Heap)
	heap:drop(Class.make(J.Dagger))
	heap:drop(Class.make(J.Gold, 30))
	dump("infoitem heap", Class.make(J.WndInfoItem, heap))
	local chest = Class.make(J.Heap)
	chest.type = J.Heap.Type.CHEST
	chest:drop(Class.make(J.Dagger))
	dump("infoitem chest", Class.make(J.WndInfoItem, chest))
	clear()
end

local function useItem()
	local hero = J.Dungeon.hero
	dump("useitem weapon", Class.make(J.WndUseItem, nil, hero.belongings._weapon))
	clear()
	local potion = hero.belongings:getItem(J.PotionOfHealing)
	dump("useitem potion", Class.make(J.WndUseItem, nil, potion))
	clear()
	dump("useitem outside", Class.make(J.WndUseItem, nil, Class.make(J.Dagger)))
	clear()
	local test = hero.belongings:getItem(TestItem)
	local w = Class.make(J.WndUseItem, nil, test)
	dump("useitem test", w)
	local n = #ofClass(w, J.RedButton)
	clear()
	for b = 0, n - 1 do
		local owner = Class.make(J.WndBag, hero.belongings.backpack)
		scene:addToFront(owner)
		w = Class.make(J.WndUseItem, if b == 0 then nil else owner, test)
		scene:addToFront(w)
		U.tapCenter(ofClass(w, J.RedButton)[b + 1])
		p("E owner " .. (if owner.parent ~= nil then 1 else 0))
		after("useitem button " .. b, w)
		clear()
	end
end

local function longClick(slot: any)
	local PointerEvent, Game = J.PointerEvent, J.Game
	local sp = slot:camera():cameraToScreen(slot:centerX(), slot:centerY())
	PointerEvent.addPointerEvent(Class.make(PointerEvent, sp.x, sp.y, 0, PointerEvent.Type.DOWN, PointerEvent.LEFT))
	PointerEvent.processPointerEvents()
	Game.elapsed = Jm.f32(0.6)
	slot:update()
	Game.elapsed = 0
	PointerEvent.addPointerEvent(Class.make(PointerEvent, sp.x, sp.y, 0, PointerEvent.Type.UP, PointerEvent.LEFT))
	PointerEvent.processPointerEvents()
end

local function bag()
	local Dungeon, WndBag = J.Dungeon, J.WndBag
	local hero = Dungeon.hero
	local InventorySlot = J.InventorySlot
	local w = Class.make(WndBag, hero.belongings.backpack)
	dump("bag", w)
	clear()
	w = Class.make(WndBag, hero.belongings:getItem(J.VelvetPouch))
	dump("bag pouch", w)
	clear()
	Dungeon.energy = 5
	Dungeon.gold = 1234
	w = Class.make(WndBag, hero.belongings.backpack, testSelector(nil))
	dump("bag selector", w)
	clear()
	Dungeon.energy = 0
	Dungeon.gold = 57

	p("E getbag " .. WndBag.getBag(testSelector(J.VelvetPouch)):getSelector():preferredBag().__name)
	clear()
	local g = WndBag.getBag(testSelector(J.Belongings.Backpack))
	p("E getbag backpack " .. g.length)
	clear()
	g = WndBag.getBag(testSelector(nil))
	p("E getbag last " .. g.length)
	clear()

	-- a slot with a selector: onSelect and the window hidden
	w = Class.make(WndBag, hero.belongings.backpack, testSelector(nil))
	scene:addToFront(w)
	U.tapCenter(ofClass(w, InventorySlot)[1])
	after("bag select", w)
	clear()
	-- a disabled slot does nothing
	w = Class.make(WndBag, hero.belongings.backpack, testSelector(nil))
	scene:addToFront(w)
	U.tapCenter(ofClass(w, InventorySlot)[2])
	after("bag disabled", w)
	close(w)
	clear()
	-- no selector: the window of the item opens on the scene
	w = Class.make(WndBag, hero.belongings.backpack)
	scene:addToFront(w)
	U.tapCenter(ofClass(w, InventorySlot)[8])
	after("bag use", w)
	close(w)
	clear()
	-- the tab of the pouch: a new bag window on the scene
	w = Class.make(WndBag, hero.belongings.backpack)
	scene:addToFront(w)
	U.tapCenter(w.selected)
	after("bag tab same", w)
	U.tapCenter(w.tabs:get(1))
	after("bag tab", w)
	clear()
	-- the back key with a selector: onSelect(null)
	w = Class.make(WndBag, hero.belongings.backpack, testSelector(nil))
	scene:addToFront(w)
	U.key(Keys.ESCAPE)
	after("bag back", w)
	clear()
	-- the inventory key closes it, the cycle key moves to the next tab
	w = Class.make(WndBag, hero.belongings.backpack)
	scene:addToFront(w)
	U.key(Keys.I)
	after("bag inventory key", w)
	clear()
	w = Class.make(WndBag, hero.belongings.backpack)
	scene:addToFront(w)
	U.key(Keys.TAB)
	after("bag cycle key", w)
	clear()
	-- a long click with a selector: the info of the item
	w = Class.make(WndBag, hero.belongings.backpack, testSelector(nil))
	scene:addToFront(w)
	longClick(ofClass(w, InventorySlot)[1])
	after("bag long click", w)
	close(w)
	clear()
end

local function quickBag()
	local hero = J.Dungeon.hero
	local q = Class.make(J.WndQuickBag, nil)
	dump("quickbag", q)
	clear()
	q = Class.make(J.WndQuickBag, hero.belongings:getItem(J.VelvetPouch))
	dump("quickbag pouch", q)
	clear()
	q = Class.make(J.WndQuickBag, nil)
	scene:addToFront(q)
	local test = nil
	for _, is in ofClass(q, J.InventorySlot) do
		if Class.isA(is:item(), TestItem) then
			test = is
		end
	end
	U.tapCenter(test)
	after("quickbag use", q)
	clear()
end

local function game()
	local Dungeon, GamesInProgress, SPDSettings = J.Dungeon, J.GamesInProgress, J.SPDSettings
	local hero = Dungeon.hero
	dump("game", Class.make(J.WndGame))
	clear()
	Dungeon.challenges = 4
	dump("game challenges", Class.make(J.WndGame))
	clear()
	Dungeon.challenges = 0
	hero.HP = 0
	local w = Class.make(J.WndGame)
	dump("game dead", w)
	clear()
	for b = 1, 3 do
		w = Class.make(J.WndGame)
		scene:addToFront(w)
		U.tapCenter(ofClass(w, J.RedButton)[b + 1])
		local sel = GamesInProgress.selectedClass
		p("E game slot " .. GamesInProgress.curSlot .. " " .. (if sel == nil then "null" else sel:name()))
		after("game button " .. b, w)
		close(w)
		clear()
	end
	hero.HP = hero.HT
	SPDSettings.intro(true)
	dump("game intro", Class.make(J.WndGame))
	SPDSettings.intro(false)
	clear()
end

local function story()
	local Icons, Messages, Game, PixelScene = J.Icons, J.Messages, J.Game, J.PixelScene
	dump("story", Class.make(J.WndStory, Messages.get(J.Guidebook, "desc")))
	clear()
	local w = Class.make(J.WndStory, Icons.get(Icons.STAIRS), "A story title", WRAP .. "\n\n" .. WRAP)
	dump("story icon", w)
	clear()
	w = Class.make(J.WndStory, Icons.get(Icons.STAIRS), "A story title", WRAP)
	w:setDelays(Jm.f32(0.5), Jm.f32(0.2))
	scene:addToFront(w)
	dump("story delayed", w)
	for _, st in { 0.3, 0.3, 0.1, 0.3 } do
		Game.elapsed = Jm.f32(st)
		w:update()
		Game.elapsed = 0
		local shown = if U.members(w)[4].visible then 1 else 0
		U.tap(PixelScene.uiCamera, 1, 1)
		p("E story step " .. (if w.parent ~= nil then 1 else 0) .. " " .. shown)
	end
	clear()
end

-- WindowsACases.TestTabbed
local TestTabbed = Class.new("WindowsACases$TestTabbed", J.WndTabbed)
function TestTabbed:onClick(tab: any)
	p("E tab " .. self.tabs:indexOf(tab))
	J.WndTabbed.onClick(self, tab)
end

local function testTabbed(): any
	local WndTabbed = J.WndTabbed
	local w = Class.make(TestTabbed)
	local Icons = J.Icons
	w:resize(110, 60)
	w:add(Class.make(WndTabbed.LabeledTab, w, "First"))
	w:add(Class.make(WndTabbed.LabeledTab, w, "Second tab"))
	w:add(Class.make(WndTabbed.IconTab, w, Icons.get(Icons.BACKPACK)))
	w:add(Class.make(WndTabbed.IconTab, w, Icons.get(Icons.TALENT)))
	w:layoutTabs()
	w:select(1)
	return w
end

local function tabbed()
	local w = testTabbed()
	dump("tabbed", w)
	scene:addToFront(w)
	U.tapCenter(w.tabs:get(3))
	U.key(Keys.TAB)
	dump("tabbed clicked", w)
	w:resize(140, 30)
	dump("tabbed resized", w)
	close(w)
	clear()
end

local function upgrade()
	local hero = J.Dungeon.hero
	local b = hero.belongings
	local scroll = b:getItem(J.ScrollOfUpgrade)
	local items = {
		b._weapon,
		b._armor,
		b:getItem(J.Dagger),
		b:getItem(J.RingOfAccuracy),
		b:getItem(J.WandOfMagicMissile),
		b:getItem(J.ThrowingKnife),
		b:getItem(J.LeatherArmor),
		Class.make(J.PlateArmor):identify():upgrade(5),
	}
	for _, i in items do
		dump("upgrade " .. Class.of(i).__name, Class.make(J.WndUpgrade, scroll, i, false))
		clear()
	end
	dump("upgrade forced", Class.make(J.WndUpgrade, Class.make(J.ScrollOfUpgrade), b._weapon, true))
	clear()
end

-- the first cell of each terrain type that floor 1 has (WindowsACases.TERRAINS)
local function terrains(): { number }
	local T = J.Terrain
	return {
		T.EMPTY,
		T.WALL,
		T.DOOR,
		T.WATER,
		T.GRASS,
		T.HIGH_GRASS,
		T.ENTRANCE,
		T.EXIT,
		T.EMPTY_DECO,
		T.WALL_DECO,
		T.EMPTY_SP,
		T.CHASM,
		T.BOOKSHELF,
		T.STATUE,
		T.BARRICADE,
	}
end

local function firstCell(terrain: number): number
	local level = J.Dungeon.level
	for c = 0, level:length() - 1 do
		if level.map[c] == terrain then
			return c
		end
	end
	return -1
end

local function infoCell()
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	for _, t in terrains() do
		local c = firstCell(t)
		if c < 0 then
			continue
		end
		dump("infocell " .. t .. " " .. c, Class.make(J.WndInfoCell, c))
		clear()
	end
	-- a gas the hero sees, described under the tile
	local c = firstCell(Terrain.EMPTY)
	J.Blob.seed(c, 50, J.ToxicGas)
	Dungeon.level.heroFOV[c] = true
	dump("infocell gas", Class.make(J.WndInfoCell, c))
	Dungeon.level.heroFOV[c] = false
	dump("infocell gas unseen", Class.make(J.WndInfoCell, c))
	clear()
end

local function infoTrapPlant()
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local level = Dungeon.level
	for _, t in level.traps:valueList() do
		dump("infotrap " .. t.pos, Class.make(J.WndInfoTrap, t))
		clear()
	end
	local c = firstCell(Terrain.EMPTY)
	-- visible as reveal() makes it; reveal() itself redraws GameScene's map
	local trap = Class.make(J.WornDartTrap)
	trap.visible = true
	trap.pos = c
	level.traps:put(c, trap)
	level.map[c] = Terrain.TRAP
	dump("infotrap placed", Class.make(J.WndInfoTrap, trap))
	clear()
	local g = firstCell(Terrain.GRASS)
	if g < 0 then
		g = firstCell(Terrain.EMPTY)
	end
	local plant = Class.make(J.Sungrass)
	plant.pos = g
	level.plants:put(g, plant)
	dump("infoplant", Class.make(J.WndInfoPlant, plant))
	clear()
end

local function infoTalent()
	local Talent, WndInfoTalent = J.Talent, J.WndInfoTalent
	dump("infotalent", Class.make(WndInfoTalent, Talent.HEARTY_MEAL, 0, nil))
	clear()
	dump("infotalent points", Class.make(WndInfoTalent, Talent.IRON_WILL, 2, nil))
	clear()
	local cb = Class.make(WndInfoTalent.TalentButtonCallback)
	function cb.prompt(_cb: any): string
		return "Upgrade this talent"
	end
	function cb.call(_cb: any)
		p("E talent callback")
	end
	local w = Class.make(WndInfoTalent, Talent.PROVOKED_ANGER, 1, cb)
	dump("infotalent button", w)
	scene:addToFront(w)
	U.tapCenter(ofClass(w, J.RedButton)[1])
	after("infotalent button", w)
	clear()
end

local function infoSubclass()
	local HeroClass, HeroSubClass = J.HeroClass, J.HeroSubClass
	dump("infosubclass berserker", Class.make(J.WndInfoSubclass, HeroClass.WARRIOR, HeroSubClass.BERSERKER))
	clear()
	dump("infosubclass gladiator", Class.make(J.WndInfoSubclass, HeroClass.WARRIOR, HeroSubClass.GLADIATOR))
	clear()
end

local function heroWindow()
	local WndHero, Dungeon = J.WndHero, J.Dungeon
	WndHero.lastIdx = 0
	local w = Class.make(WndHero)
	dump("hero", w)
	scene:addToFront(w)
	U.tapCenter(w.tabs:get(1))
	dump("hero talents", w)
	U.tapCenter(w.tabs:get(2))
	dump("hero buffs", w)
	p("E hero lastIdx " .. WndHero.lastIdx)
	w:offset(5, -3)
	dump("hero offset", w)
	U.key(Keys.H)
	after("hero key", w)
	clear()
	-- the window opens on the tab last shown
	w = Class.make(WndHero)
	dump("hero last tab", w)
	clear()
	WndHero.lastIdx = 0
	Dungeon.hero._STR = 12
	Dungeon.hero.exp = 3
	Dungeon.customSeedText = "AAA-BBB-CCC"
	dump("hero stats", Class.make(WndHero))
	Dungeon.customSeedText = ""
	Dungeon.hero._STR = 10
	Dungeon.hero.exp = 0
	clear()
end

local function more()
	local Dungeon, Icons, PixelScene, SPDSettings, Game = J.Dungeon, J.Icons, J.PixelScene, J.SPDSettings, J.Game
	local hero = Dungeon.hero

	-- WndChallenges: editable, a box toggled, the back key saving the mask; the info button
	local ch = Class.make(J.WndChallenges, 5, true)
	dump("challenges", ch)
	scene:addToFront(ch)
	U.tapCenter(ofClass(ch, J.CheckBox)[2])
	U.tapCenter(ofClass(ch, J.IconButton)[3])
	after("challenges info", ch)
	U.key(Keys.ESCAPE)
	p("E challenges saved " .. SPDSettings.challenges())
	after("challenges back", ch)
	SPDSettings.challenges(0)
	clear()
	dump("challenges fixed", Class.make(J.WndChallenges, 12, false))
	clear()

	dump("list", Class.make(J.WndList, J.JArray.of("one", "two", WRAP)))
	clear()

	local ji = Class.make(J.WndJournalItem, Icons.get(Icons.INFO), "A journal title", WRAP)
	dump("journalitem", ji)
	scene:addToFront(ji)
	U.tap(PixelScene.uiCamera, 1, 1)
	after("journalitem tap", ji)
	clear()

	-- WndDocument over the guide: two pages found, one of them read
	local doc = J.Document.ADVENTURERS_GUIDE
	local pages = {}
	for _, page in doc:pageNames() do
		table.insert(pages, page)
	end
	doc:findPage(pages[1])
	doc:findPage(pages[2])
	doc:readPage(pages[1])
	local wd = Class.make(J.WndDocument, doc)
	dump("document", wd)
	scene:addToFront(wd)
	local items = ofClass(wd.list:content(), J.ScrollingListPane.ListItem)
	U.tapCenter(items[2])
	p("E document read " .. tostring(doc:isPageRead(pages[2])))
	after("document page", wd)
	U.tapCenter(items[3])
	after("document missing", wd)
	close(wd)
	doc:deletePage(pages[1])
	doc:deletePage(pages[2])
	clear()

	-- WndHardNotification: the button counts down, the back key waits for it
	local hn = Class.make(J.WndHardNotification, Icons.get(Icons.WARNING), "A notice", WRAP, "Okay", 3)
	dump("hardnotification", hn)
	scene:addToFront(hn)
	for k = 0, 3 do
		Game.elapsed = 1
		hn:update()
		Game.elapsed = 0
		-- not after the third second: the window would close before the button is enabled
		if k ~= 2 then
			U.key(Keys.ESCAPE)
		end
		p("E hardnotification " .. k .. " " .. (if hn.parent ~= nil then 1 else 0) .. " " .. hn.btnOkay:text())
	end
	clear()

	-- WndCombo with a count of 5
	local combo = J.Buff.affect(hero, J.Combo)
	combo.count = 5
	dump("combo", Class.make(J.WndCombo, combo))
	combo:detach()
	clear()

	-- WndHeroInfo, then with the subclasses tab (BOSS_SLAIN_2 unlocked) and its info button
	local Badges, HeroClass = J.Badges, J.HeroClass
	dump("heroinfo", Class.make(J.WndHeroInfo, HeroClass.WARRIOR))
	clear()
	Badges.unlock(Badges.Badge.BOSS_SLAIN_2)
	local hi = Class.make(J.WndHeroInfo, HeroClass.WARRIOR)
	dump("heroinfo subclasses", hi)
	scene:addToFront(hi)
	U.tapCenter(hi.tabs:get(2))
	dump("heroinfo subclass tab", hi)
	U.tapCenter(hi.subclassInfo.subClsInfos[1])
	after("heroinfo subclass info", hi)
	hi:offset(4, 6)
	dump("heroinfo offset", hi)
	close(hi)
	Badges.disown(Badges.Badge.BOSS_SLAIN_2)
	clear()
end

-- the newest window on the scene, dumped (WindowsACases.dumpFront)
local function dumpFront(label: string)
	local ms = U.members(scene)
	for k = #ms, 1, -1 do
		if ms[k] ~= nil and Class.isA(ms[k], J.Window) then
			dump(label, ms[k])
			return
		end
	end
	p("T " .. label .. " none")
end

-- WndKeyBindings' Default button (WindowsACases.keyDefaults): the window opens on bindings that
-- differ from the defaults, Default reloads the keyboard or controller defaults into every item,
-- and Confirm saves them; the saved bindings are printed in their order.
local function keyDefaults(controller: boolean)
	local KeyBindings, SPDAction = J.KeyBindings, J.SPDAction
	local tag = if controller then "controller" else "keyboard"
	local custom = if controller then SPDAction.getControllerDefaults() else SPDAction.getDefaults()
	if controller then
		custom:remove(Keys.BUTTON_A)
		custom:put(Keys.BUTTON_C, SPDAction.TAG_ATTACK)
		custom:put(Keys.BUTTON_Z, SPDAction.HERO_INFO)
		KeyBindings.setAllControllerBindings(custom)
	else
		custom:remove(Keys.W)
		custom:remove(Keys.UP)
		custom:put(Keys.K, SPDAction.N)
		custom:put(Keys.P, SPDAction.QUICKSLOT_SELECTOR)
		KeyBindings.setAllBindings(custom)
	end
	local kb = Class.make(J.WndKeyBindings, controller)
	scene:addToFront(kb)
	dump("keybindings " .. tag .. " custom", kb)
	U.tapCenter(ofClass(kb, J.RedButton)[1])
	dump("keybindings " .. tag .. " default", kb)
	U.tapCenter(ofClass(kb, J.RedButton)[2])
	after("keybindings " .. tag .. " default confirm", kb)
	local saved = if controller then KeyBindings.getAllControllerBindings() else KeyBindings.getAllBindings()
	local line = { "E keybindings " .. tag .. " saved" }
	for _, k in saved:keySet() do
		table.insert(line, string.format("%d=%s", k, saved:get(k):name()))
	end
	p(table.concat(line, " "))
	KeyBindings.setAllBindings(SPDAction.getDefaults())
	KeyBindings.setAllControllerBindings(SPDAction.getControllerDefaults())
	clear()
end

local function settings()
	local Dungeon, SPDSettings, WndSettings = J.Dungeon, J.SPDSettings, J.WndSettings

	-- WndGame's settings and challenges buttons
	Dungeon.challenges = 4
	local g = Class.make(J.WndGame)
	scene:addToFront(g)
	U.tapCenter(ofClass(g, J.RedButton)[1])
	after("game settings", g)
	g = Class.make(J.WndGame)
	scene:addToFront(g)
	U.tapCenter(ofClass(g, J.RedButton)[2])
	after("game challenges", g)
	Dungeon.challenges = 0
	clear()

	-- the languages tab greys the languages the original marks unfinished; this game shows every
	-- language complete (issue #188, Languages:status()), so the comparison reads the original's
	-- statuses with Rebrand off, as the specs that compare with the original do
	J.Rebrand.ON = false
	WndSettings.last_index = 0
	local w = Class.make(WndSettings)
	dump("settings", w)
	scene:addToFront(w)
	local tabs = w.tabs
	for t = 1, tabs:size() - 1 do
		U.tapCenter(tabs:get(t))
		p("E settings tab " .. t .. " " .. WndSettings.last_index)
	end
	-- the audio tab: mute the music
	U.tapCenter(tabs:get(tabs:size() - 2))
	U.tapCenter(w.audio.chkMusicMute)
	p("E settings music " .. tostring(SPDSettings.music()))
	SPDSettings.music(true)
	-- the display tab
	U.tapCenter(tabs:get(0))
	-- the UI tab: the toolbar settings window (mobile interface) or the flipped indicators
	U.tapCenter(tabs:get(1))
	local ui = w.ui
	if ui.btnToolbarSettings ~= nil then
		U.tapCenter(ui.btnToolbarSettings)
		dumpFront("settings toolbar")
	end
	-- (the flipped indicators box of the full interface lays out GameScene's tags, which the
	-- stand-in scene has not: it is not clicked)
	after("settings ui", w)
	-- the input tab and its key bindings, when there is a hardware keyboard (headless has none)
	if w.input.btnKeyBindings ~= nil then
		U.tapCenter(tabs:get(2))
		U.tapCenter(w.input.btnKeyBindings)
		dumpFront("settings keybindings")
		after("settings input", w)
	end
	-- the input tab, laid out though not shown
	dump("settings input tab", w.input)
	-- the languages tab
	U.tapCenter(tabs:get(tabs:size() - 1))
	p("E settings last " .. WndSettings.last_index)
	close(w)
	after("settings closed", nil)
	WndSettings.last_index = 0
	J.Rebrand.ON = true
	clear()

	-- WndKeyBindings: P bound as the first key of the second action, then confirmed
	local KeyBindings, KeyEvent = J.KeyBindings, J.KeyEvent
	local kb = Class.make(J.WndKeyBindings, false)
	scene:addToFront(kb)
	local item = kb.listItems:get(1)
	U.tap(item:camera(), Jm.f32(item:left() + Jm.f32(item:width() * Jm.f32(0.45))), item:centerY())
	dumpFront("keybindings change")
	U.key(Keys.P)
	dumpFront("keybindings changed")
	local ms = U.members(scene)
	local change = ms[#ms]
	U.tapCenter(change.btnConfirm)
	after("keybindings confirm change", kb)
	dump("keybindings item", item)
	U.tapCenter(ofClass(kb, J.RedButton)[2])
	p("E keybindings P " .. KeyBindings.getActionForKey(Class.make(KeyEvent, Keys.P, true)):name())
	after("keybindings confirm", kb)
	KeyBindings.setAllBindings(J.SPDAction.getDefaults())
	clear()
	keyDefaults(false)
	keyDefaults(true)
	kb = Class.make(J.WndKeyBindings, false)
	kb:offset(3, -2)
	dump("keybindings offset", kb)
	clear()
end

-- WndChooseSubclass: its layout, and the windows its buttons show (choosing itself needs the
-- sprite of the hero). WndChooseAbility lists the armor abilities, which the port has not yet.
local function choose()
	local hero = J.Dungeon.hero
	local w = Class.make(J.WndChooseSubclass, Class.make(J.TengusMask), hero)
	dump("choosesubclass", w)
	scene:addToFront(w)
	local bs = ofClass(w, J.RedButton)
	U.tapCenter(bs[1])
	after("choosesubclass first", w)
	local ibs = ofClass(w, J.IconButton)
	U.tapCenter(ibs[1])
	after("choosesubclass random", w)
	U.tapCenter(ibs[3])
	after("choosesubclass info", w)
	U.tapCenter(bs[#bs])
	after("choosesubclass cancel", w)
	clear()
end

-- The languages tab of WndSettings names each language in its own words. Messages.titleCase does not
-- capitalise beyond ASCII yet ("русский" for "Русский") and ArabicUtils is not ported (Arabic is
-- not shaped), both the messages package's, so the buttons of the languages whose names are not
-- ASCII are left out of both sides; everything else in the tab is compared.
local function withoutForeignLanguageButtons(lines: { string }): { string }
	local out = {}
	local langsDepth: number? = nil
	local i = 1
	while i <= #lines do
		local line = lines[i]
		local dots, name = string.match(line, "^(%.*)(%S+)")
		local depth = if dots then #dots else -1
		if langsDepth ~= nil and (string.sub(line, 1, 1) ~= "." or depth <= langsDepth) then
			langsDepth = nil
		end
		if name == "LangsTab" then
			langsDepth = depth
		elseif langsDepth ~= nil and name == "RedButton" and depth == langsDepth + 1 then
			-- the button's subtree
			local j = i + 1
			local foreign = false
			while j <= #lines do
				local d = string.match(lines[j], "^(%.*)")
				if #d <= depth then
					break
				end
				local text = string.match(lines[j], " | (.*)$")
				if text ~= nil and string.find(text, "[\128-\255]") then
					foreign = true
				end
				j += 1
			end
			if foreign then
				i = j
				continue
			end
		end
		table.insert(out, line)
		i += 1
	end
	return out
end

-- the cases that need the HUD package's HealthBar and BuffIndicator (their labels start "hud")
local function hudPorted(): boolean
	return J.has("HealthBar") and J.has("BuffIndicator")
end

-- the fixture without the "hud" cases: each "T hud..." or "E hud..." line and the tree under it
local function withoutHudCases(lines: { string }): { string }
	local out = {}
	local skipping = false
	for _, line in lines do
		local head = string.sub(line, 1, 2)
		if head == "T " or head == "E " or head == "Z " then
			skipping = string.sub(line, 3, 6) == "hud "
		end
		if not skipping then
			table.insert(out, line)
		end
	end
	return out
end

local function hud()
	local Buff, Bless, Poison = J.Buff, J.Bless, J.Poison
	local rat = Class.make(J.Rat)
	dump("hud infomob rat", Class.make(J.WndInfoMob, rat))
	clear()
	Buff.affect(rat, Bless, 10)
	Buff.affect(rat, Poison):set(5)
	dump("hud infomob rat buffs", Class.make(J.WndInfoMob, rat))
	clear()
	local hero = J.Dungeon.hero
	local bless = Buff.affect(hero, Bless, 10)
	local poison = Buff.affect(hero, Poison)
	poison:set(5)
	dump("hud infobuff bless", Class.make(J.WndInfoBuff, bless))
	clear()
	dump("hud infobuff poison", Class.make(J.WndInfoBuff, poison))
	clear()
	local WndHero = J.WndHero
	WndHero.lastIdx = 2
	local w = Class.make(WndHero)
	dump("hud hero buffs", w)
	scene:addToFront(w)
	U.tapCenter(w.buffs.slots:get(1))
	after("hud hero buff click", w)
	close(w)
	WndHero.lastIdx = 0
	bless:detach()
	poison:detach()
	clear()
end

local function run()
	local Game, SPDSettings, PixelScene, Dungeon = J.Game, J.SPDSettings, J.PixelScene, J.Dungeon
	local FileUtils = J.FileUtils
	FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	Game.versionCode = 932
	Game.realTime = 0
	-- DeviceCompat asks the platform; this one does not answer, so it is a desktop, as the oracle's
	Game.platform = Class.make(J.PlatformSupport)
	J.KeyBindings.setAllBindings(J.SPDAction.getDefaults())
	for _, s in SCREENS do
		Game.width = s[1]
		Game.height = s[2]
		Game.density = s[3]
		SPDSettings.interfaceSize(s[4])
		SPDSettings.scale(0)
		clear()
		Dungeon.challenges = 0
		-- no GameScene while a new game and its floor are made (WindowsAOracle.noScenes)
		rawset(J, "GameScene", nil)
		newGame()
		local sc = Class.make(PixelScene)
		sc:create()
		scenes(sc)
		p(table.concat({ "Z", s[1], s[2], s[3], s[4], PixelScene.defaultZoom, tostring(PixelScene.landscape()) }, " "))
		messages()
		infoItem()
		useItem()
		bag()
		quickBag()
		game()
		story()
		tabbed()
		upgrade()
		infoCell()
		infoTrapPlant()
		infoTalent()
		infoSubclass()
		heroWindow()
		more()
		settings()
		choose()
		if hudPorted() then
			hud()
		end
		clear()
	end
end

return {
	["the item and information windows lay out and react as the original"] = function()
		run()
		local fixture = UiDump.lines(fs.readFile("tests/fixtures/windows_a.txt"))
		if not hudPorted() then
			fixture = withoutHudCases(fixture)
		end
		fixture = withoutForeignLanguageButtons(fixture)
		UiDump.compare(UiDump.without(J, fixture, { "HealthBar" }), withoutForeignLanguageButtons(got))
	end,
}
