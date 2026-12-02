-- The shop, quest, choice, rankings and other windows (issue #106) against the original: every line
-- of tests/fixtures/windows_b.txt, printed by tools/oracle/WindowsBOracle.java and
-- WindowsBCases.java from the original's classes run headless (text measured by its own FreeType),
-- is rebuilt here by the same calls on the port, in the same order, and compared word by word
-- (numbers within 1e-3). Under four screens (360x640, 640x360, 1280x720, 1920x1080), with
-- WindowsACases' warrior's new game (seed 1) and floor 1: the tree of every window after layout
-- (each member's bounds, colours, visibility, frames and texts, the window's size and camera) and
-- what inputs do (the windows a tap or key opens, on the scene or on GameScene, and whether the
-- window is still shown).
--
-- As in windows_a.spec, GameScene is a stand-in put in J with the original's `show` and
-- `selectItem`. The oracle's GameScene is allocated without its constructor, so its `active` (a
-- field initializer) is false: the windows GameScene shows are inactive there, their buttons do not
-- take a tap, and a tap goes on to the window below (InputOracle's "a window's button that closes
-- it" scenario). This spec's GameScene group is made inactive the same way. The quest NPCs and the
-- shopkeeper are ported (#110); each case sets their quests' statics as the original's does.
-- Rankings is not ported: WndRanking's load throws inside its try,
-- where the original's loadGameData of a record with no stored game clears the game and returns;
-- both then show the record's score alone, and the case puts the game back (the spec also clears
-- the quick slots, as that loadGameData does) and calls createControls. BadgesList and BadgesGrid
-- are not ported, so their trees are left out of the comparison until they are.
--
-- Not reached headless, here or in the oracle: what the sell, buy, reward-confirm, reforge and
-- resurrect buttons finally do (they pick items up through GameScene's toolbar and the hero's
-- sprite), the monk's abilities (GameScene.selectCell prompts through the scene's toolbar), and the
-- support prompt's link (it opens a browser). Lines labelled "scene ..." switch to a scene of a
-- later package (SupporterScene) and are compared once it is ported.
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
}

local WRAP = "The quick brown fox jumps over the lazy dog. _Highlighted words_ and "
	.. "**bold ones** (in parentheses) end here."

local SEED = 1

local Keys = J.GdxInput.Keys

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
function TestItem:execute(_hero: any, action: string?)
	p("E execute " .. tostring(action or self:defaultAction()))
end
function TestItem:name(): string
	return "Test item"
end
function TestItem:desc(): string
	return "A test item. " .. WRAP
end

-- ---------------- the scenes windows open on (WindowsAOracle.scenes, after) ----------------

local scene: any = nil
local gameScene: any = nil

local function scenes(s: any)
	scene = s
	J.Game.instance = setmetatable({ _scene = s, requestedReset = false }, J.Game)
	gameScene = Class.make(J.Group)
	-- the oracle's GameScene, allocated without its constructor, is not active (see the header)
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

local function ofClass(g: any, cls: any): { any }
	local out = {}
	for _, m in U.members(g) do
		if m ~= nil and Class.isA(m, cls) then
			table.insert(out, m)
		end
	end
	return out
end

-- the newest window a scene holds
local function last(g: any): any
	local w = nil
	for _, m in U.members(g) do
		if m ~= nil and Class.isA(m, J.Window) then
			w = m
		end
	end
	return w
end

-- only one WndInfoItem can be up: forget the last one a dump made
local function forgetInfo()
	J.WndInfoItem.INSTANCE = nil
end

-- fresh items that tell the item selectors' conditions apart (WindowsBCases.probes)
local function probes(): { any }
	local cursed = Class.make(J.Dagger):identify()
	cursed.cursed = true
	local hardened = Class.make(J.Dagger):identify()
	hardened.enchantHardened = true
	local armorHardened = Class.make(J.LeatherArmor):identify()
	armorHardened.glyphHardened = true
	local armorCursed = Class.make(J.LeatherArmor):identify()
	armorCursed.cursed = true
	return {
		Class.make(J.Dagger),
		Class.make(J.Dagger):identify(),
		Class.make(J.Dagger):identify():upgrade(),
		Class.make(J.Dagger):identify():upgrade(2),
		cursed,
		hardened,
		Class.make(J.LeatherArmor):identify(),
		armorHardened,
		armorCursed,
		Class.make(J.PotionOfHealing),
		Class.make(J.WandOfMagicMissile):identify(),
		Class.make(J.Ankh),
		Class.make(J.VelvetPouch),
	}
end

-- an item selector's prompt and which probes it can select
local function selector(label: string, sel: any)
	local parts = { "E " .. label .. " selector " .. sel:textPrompt() .. " |" }
	for _, i in probes() do
		table.insert(parts, if sel:itemSelectable(i) then "1" else "0")
	end
	p(table.concat(parts, " "))
end

-- the window a tap opened on GameScene: its tree, and for a bag its selector on the probes
local function opened(label: string)
	local o = last(gameScene)
	if o == nil then
		p("E " .. label .. " none")
		return
	end
	dump(label, o)
	if Class.isA(o, J.WndBag) then
		selector(label, o:getSelector())
	end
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

-- ---------------- the cases (WindowsBCases) ----------------

local function quest()
	dump("quest", Class.make(J.WndQuest, Class.make(J.Ghost), WRAP))
	clear()
end

local function condensed()
	local WndOptionsCondensed = J.WndOptionsCondensed
	local w = Class.makeWith(WndOptionsCondensed, {
		enabled = function(_o: any, index: number): boolean
			return index ~= 1
		end,
		onSelect = function(_o: any, index: number)
			p("E onSelect " .. index)
		end,
	}, "A title", WRAP, "Yes", "No", "A much longer option here", "Short", "Another one", "X", "Last")
	dump("condensed", w)
	scene:addToFront(w)
	U.tapCenter(ofClass(w, J.RedButton)[3])
	after("condensed tap", w)
	clear()
	dump(
		"condensed icon",
		Class.make(WndOptionsCondensed, J.Icons.get(J.Icons.WARNING), "Warning", "Short message.", "A", "B", "C")
	)
	clear()
	dump(
		"condensed long",
		Class.make(
			WndOptionsCondensed,
			nil,
			"Only a message, no title.",
			"Option one",
			"Option two",
			"Option three",
			"Option four",
			"Option five",
			"Option six"
		)
	)
	clear()
end

local function monk()
	local hero = J.Dungeon.hero
	local energy = J.Buff.affect(hero, J.MonkEnergy)
	energy.energy = 3
	dump("monk", Class.make(J.WndMonkAbilities, energy))
	clear()
	energy:detach()
end

local function support()
	local SPDSettings = J.SPDSettings
	local w = Class.make(J.WndSupportPrompt)
	dump("support", w)
	scene:addToFront(w)
	U.key(Keys.ESCAPE)
	after("support back", w)
	U.tapCenter(ofClass(w, J.RedButton)[2])
	p("E nagged " .. tostring(SPDSettings.supportNagged()))
	after("support close", w)
	SPDSettings.supportNagged(false)
	clear()
end

local function victory()
	local w = Class.make(J.WndVictoryCongrats)
	dump("victory", w)
	scene:addToFront(w)
	U.key(Keys.ESCAPE)
	after("victory back", w)
	if J.has("SupporterScene") then
		U.tapCenter(ofClass(w, J.RedButton)[1])
		after("scene victory support", w)
	end
	U.tapCenter(ofClass(w, J.RedButton)[2])
	after("victory close", w)
	clear()
end

-- What this game's own name changes in WndVictoryCongrats (docs/PORTING.md section 9): no support
-- prompt and no Support button; the thanks alone, Close across the whole row; everything above
-- the thanks where the original's is. Checked on each screen with nothing printed, so the lines
-- above stay the original's.
local rebrandFailures: { string } = {}

local function rectOf(g: any): string
	if Class.isA(g, J.Component) then
		return `{g:left()} {g:top()} {g:width()} {g:height()}`
	end
	return `{g.x} {g.y} {g:width()} {g:height()}`
end

local function rebrandVictory(screen: string)
	local function fail(msg: string)
		table.insert(rebrandFailures, screen .. ": " .. msg)
	end
	local made = {}
	for i, on in { false, true } do
		J.Rebrand.ON = on
		made[i] = Class.make(J.WndVictoryCongrats)
	end
	J.Rebrand.ON = false
	local off, on = made[1], made[2]
	local m0, m1 = U.members(off), U.members(on)
	if #m1 ~= #m0 - 1 then
		fail(`{#m1} members, the original's {#m0} less one`)
		return
	end
	-- the original's last three: the final text, Support, Close; this game's: the text, Close. The
	-- window's frame (its chrome and shadow) follows the window's height.
	for i = 1, #m0 - 3 do
		local frame = Class.isA(m0[i], J.NinePatch) or Class.isA(m0[i], J.ShadowBox)
		if Class.of(m0[i]) ~= Class.of(m1[i]) or (not frame and rectOf(m0[i]) ~= rectOf(m1[i])) then
			fail(`member {i} is {rectOf(m1[i])}, the original's {rectOf(m0[i])}`)
		end
	end
	local text0, text1 = m0[#m0 - 2], m1[#m1 - 1]
	local thanks = J.Rebrand.TEXTS["windows.wndvictorycongrats.thank_you"]
	if text1:text() ~= thanks or text1:left() ~= text0:left() or text1:top() ~= text0:top() then
		fail(`the final text is "{text1:text()}" at {rectOf(text1)}`)
	end
	local btnClose = m1[#m1]
	if
		#ofClass(on, J.RedButton) ~= 1
		or btnClose:text() ~= J.Messages.get(J.WndVictoryCongrats, "close")
		or btnClose:left() ~= 0
		or btnClose:width() ~= on.width
		or btnClose:top() ~= Jm.toInt(text1:bottom()) + 4
		or btnClose:height() ~= 18
	then
		fail(`Close is "{btnClose:text()}" at {rectOf(btnClose)}, the window {on.width} wide`)
	end
	if on.width ~= off.width or on.height ~= Jm.toInt(btnClose:bottom()) then
		fail(`the window is {on.width}x{on.height}, the original's {off.width}x{off.height}`)
	end
	off:destroy()
	on:destroy()
end

local function score()
	local Dungeon, Statistics = J.Dungeon, J.Statistics
	local version = Dungeon.initialVersion
	Statistics.progressScore = 54321
	Statistics.treasureScore = 12345
	Statistics.exploreScore = 20000
	Statistics.totalBossScore = 3000
	Statistics.totalQuestScore = 0
	Statistics.winMultiplier = 1.5
	Statistics.chalMultiplier = 1.25
	Statistics.totalScore = 1234567
	dump("score", Class.make(J.WndScoreBreakdown))
	clear()
	Dungeon.initialVersion = 600
	Statistics.progressScore = 80000
	Statistics.winMultiplier = 1
	Statistics.chalMultiplier = 1
	dump("score old", Class.make(J.WndScoreBreakdown))
	clear()
	Dungeon.initialVersion = version
	Statistics.progressScore, Statistics.treasureScore, Statistics.exploreScore = 0, 0, 0
	Statistics.totalBossScore, Statistics.totalScore = 0, 0
	Statistics.winMultiplier, Statistics.chalMultiplier = 1, 1
end

local function resurrect()
	local hero = J.Dungeon.hero
	local w = Class.make(J.WndResurrect, Class.make(J.Ankh))
	dump("resurrect", w)
	scene:addToFront(w)
	U.key(Keys.ESCAPE)
	after("resurrect back", w)
	U.tapCenter(w.btnItem1)
	opened("resurrect item1 opened")
	after("resurrect item1", w)
	w.itemSelector:onSelect(hero.belongings._armor)
	dump("resurrect selected", w)
	U.tapCenter(w.btnContinue)
	after("resurrect continue", w)
	close(w)
	p("E resurrect instance " .. (if J.WndResurrect.instance == nil then "null" else "set"))
	clear()
end

local function sadGhost()
	local Ghost = J.Ghost
	Ghost.Quest.weapon = Class.make(J.Shortsword):identify()
	Ghost.Quest.armor = Class.make(J.LeatherArmor):identify()
	local ghost = Class.make(Ghost)
	for t = 1, 4 do
		dump("sadghost " .. t, Class.make(J.WndSadGhost, ghost, t))
		clear()
	end
	local w = Class.make(J.WndSadGhost, ghost, 2)
	scene:addToFront(w)
	U.tapCenter(ofClass(w, J.ItemButton)[2])
	local reward = last(gameScene)
	dump("sadghost reward", reward)
	-- the cancel button's click: a tap would go on to the window below, the reward window being
	-- inactive on the oracle's GameScene (see the header)
	ofClass(reward, J.RedButton)[2]:onClick()
	p("E sadghost reward shown " .. (if reward.parent ~= nil then 1 else 0))
	after("sadghost armor", w)
	close(w)
	forgetInfo()
	Ghost.Quest.weapon = nil
	Ghost.Quest.armor = nil
	clear()
end

local function wandmaker()
	local hero = J.Dungeon.hero
	local Wandmaker = J.Wandmaker
	Wandmaker.Quest.wand1 = Class.make(J.WandOfMagicMissile)
	Wandmaker.Quest.wand2 = Class.make(J.WandOfFrost)
	local wm = Class.make(Wandmaker)
	local dust = Class.make(J.CorpseDust)
	for _, i in { dust, Class.make(J.Embers), Class.make(J.Rotberry.Seed), Class.make(J.Dagger) } do
		dump("wandmaker " .. (Class.of(i) :: any).__name, Class.make(J.WndWandmaker, wm, i))
		clear()
	end
	local w = Class.make(J.WndWandmaker, wm, dust)
	scene:addToFront(w)
	U.tapCenter(ofClass(w, J.ItemButton)[1])
	after("wandmaker no item", w)
	clear()
	hero.belongings.backpack.items:add(dust)
	w = Class.make(J.WndWandmaker, wm, dust)
	scene:addToFront(w)
	U.tapCenter(ofClass(w, J.ItemButton)[2])
	local reward = last(gameScene)
	dump("wandmaker reward", reward)
	after("wandmaker wand2", w)
	close(w)
	forgetInfo()
	hero.belongings.backpack.items:remove(dust)
	Wandmaker.Quest.wand1 = nil
	Wandmaker.Quest.wand2 = nil
	clear()
end

local function impOld()
	local Imp = J.Imp
	Imp.Quest.reward = nil
	local tokens = Class.make(J.DwarfToken)
	tokens:quantity(5)
	local imp = Class.make(Imp)
	local w = Class.make(J.WndImpOld, imp, tokens)
	dump("impold", w)
	scene:addToFront(w)
	U.tapCenter(ofClass(w, J.RedButton)[1])
	after("impold reward", w)
	clear()
end

local function trade()
	local Dungeon, WndTradeItem = J.Dungeon, J.WndTradeItem
	local hero = Dungeon.hero
	local dagger = hero.belongings:getItem(J.Dagger)
	local potions = hero.belongings:getItem(J.PotionOfHealing)
	local knives = hero.belongings:getItem(J.ThrowingKnife)
	dump("trade sell dagger", Class.make(WndTradeItem, dagger, nil))
	forgetInfo()
	dump("trade sell potions", Class.make(WndTradeItem, potions, nil))
	forgetInfo()
	dump("trade sell knives", Class.make(WndTradeItem, knives, nil))
	forgetInfo()
	knives.extraThrownLeft = true
	dump("trade sell knives left", Class.make(WndTradeItem, knives, nil))
	forgetInfo()
	knives.extraThrownLeft = false
	clear()
	local w = Class.make(WndTradeItem, dagger, nil)
	scene:addToFront(w)
	U.key(Keys.ESCAPE)
	after("trade sell back", w)
	forgetInfo()
	clear()

	local heap = Class.make(J.Heap)
	heap.type = J.Heap.Type.FOR_SALE
	heap.pos = hero.pos
	heap:drop(Class.make(J.PotionOfHealing))
	dump("trade buy poor", Class.make(WndTradeItem, heap))
	p("E trade showgold " .. tostring(J.CurrencyIndicator.showGold))
	forgetInfo()
	Dungeon.gold = 1000
	w = Class.make(WndTradeItem, heap)
	dump("trade buy", w)
	scene:addToFront(w)
	U.key(Keys.ESCAPE)
	p("E trade showgold " .. tostring(J.CurrencyIndicator.showGold))
	after("trade buy back", w)
	forgetInfo()
	clear()

	local armband = Class.make(J.MasterThievesArmband)
	armband._charge = 2
	armband:activate(hero)
	w = Class.make(WndTradeItem, heap)
	dump("trade buy steal", w)
	scene:addToFront(w)
	U.tapCenter(ofClass(w, J.RedButton)[2])
	opened("trade steal opened")
	after("trade steal", w)
	close(w)
	forgetInfo()
	hero:buff(J.MasterThievesArmband.Thievery):detach()
	Dungeon.gold = 57
	J.CurrencyIndicator.showGold = false
	clear()
end

local function blacksmith()
	local hero = J.Dungeon.hero
	local WndBlacksmith = J.WndBlacksmith
	local Quest = J.Blacksmith.Quest
	local troll = Class.make(J.Blacksmith)
	Quest.favor = 0
	Quest.pickaxe = nil
	Quest.freePickaxe = false
	Quest.reforges, Quest.hardens, Quest.upgrades = 0, 0, 0
	Quest.smiths = 0
	dump("blacksmith none", Class.make(WndBlacksmith, troll, hero))
	clear()

	Quest.favor = 3000
	Quest.pickaxe = Class.make(J.Pickaxe)
	Quest.freePickaxe = true
	Quest.reforges = 1
	local w = Class.make(WndBlacksmith, troll, hero)
	dump("blacksmith rich", w)
	scene:addToFront(w)
	local b = ofClass(w, J.RedButton)
	local names = { "pickaxe", "reforge", "harden", "upgrade", "smith", "cashout" }
	for i, name in names do
		U.tapCenter(b[i])
		if i == 2 then
			local r = last(gameScene)
			dump("blacksmith reforge", r)
			selector("blacksmith reforge", r.itemSelector)
			local slots = ofClass(r, J.ItemButton)
			local sel = r.itemSelector
			r.btnPressed = slots[1]
			sel:onSelect(hero.belongings:getItem(J.Dagger))
			r.btnPressed = slots[2]
			sel:onSelect(Class.make(J.Dagger):identify())
			dump("blacksmith reforge ready", r)
			sel:onSelect(Class.make(J.Shortsword):identify())
			p("E blacksmith reforge mixed " .. tostring(r.btnReforge.active))
		else
			opened("blacksmith " .. name .. " opened")
		end
		after("blacksmith " .. name, w)
	end
	close(w)
	clear()

	-- a pickaxe that costs favor: its question without the free note
	Quest.freePickaxe = false
	w = Class.make(WndBlacksmith, troll, hero)
	scene:addToFront(w)
	U.tapCenter(ofClass(w, J.RedButton)[1])
	opened("blacksmith paid pickaxe opened")
	after("blacksmith paid pickaxe", w)
	close(w)
	clear()

	local rewards = Class.make(J.ArrayList)
	rewards:add(Class.make(J.Shortsword):identify())
	rewards:add(Class.make(J.LeatherArmor):identify())
	rewards:add(Class.make(J.Dagger):identify())
	Quest.smithRewards = rewards
	local s = Class.make(WndBlacksmith.WndSmith, troll, hero)
	dump("blacksmith smith", s)
	scene:addToFront(s)
	U.key(Keys.ESCAPE)
	after("blacksmith smith back", s)
	U.tapCenter(ofClass(s, J.ItemButton)[3])
	local reward = last(gameScene)
	dump("blacksmith smith reward", reward)
	after("blacksmith smith tap", s)
	close(s)
	forgetInfo()
	Quest.smithRewards = nil
	Quest.favor = 0
	Quest.pickaxe = nil
	Quest.freePickaxe = false
	Quest.reforges = 0
	clear()
end

-- WindowsBCases.ranking(label, hero, level): a record with no stored game, then the game put back
-- and the tabs a loaded game gets; full: every quick slot holds an item
local function rankingWindow(label: string, hero: any, level: any, full: boolean?): any
	local Dungeon = J.Dungeon
	local rec = {
		heroClass = J.HeroClass.WARRIOR,
		armorTier = 2,
		herolevel = 7,
		date = "2026-12-01",
		version = "v4.0.3",
		score = 12345,
		gameID = "test",
	}
	local w = Class.make(J.WndRanking, rec)
	dump(label .. " nodata", w)
	-- what the original's loadGameData cleared (see the header)
	if not J.has("Rankings") then
		Dungeon.quickslot:reset()
	end
	Dungeon.hero = hero
	Dungeon.level = level
	Dungeon.quickslot:setSlot(0, hero.belongings:getItem(J.PotionOfHealing))
	Dungeon.quickslot:setSlot(2, hero.belongings:getItem(J.ThrowingKnife))
	if full then
		Dungeon.quickslot:setSlot(1, hero.belongings:getItem(J.ScrollOfUpgrade))
		Dungeon.quickslot:setSlot(3, hero.belongings:getItem(J.WandOfMagicMissile))
		Dungeon.quickslot:setSlot(4, hero.belongings:getItem(J.RingOfAccuracy))
		Dungeon.quickslot:setSlot(5, hero.belongings:getItem(J.Dagger))
	end
	w:createControls()
	return w
end

-- the last member of a window whose class has this simple name
local function page(w: any, name: string): any
	local out = nil
	for _, m in U.members(w) do
		if m ~= nil and (Class.of(m) :: any).__name == name then
			out = m
		end
	end
	return out
end

local function ranking()
	local Dungeon, Statistics, Challenges = J.Dungeon, J.Statistics, J.Challenges
	local hero = Dungeon.hero
	local level = Dungeon.level
	Statistics.totalScore = 4321
	Statistics.duration = Jm.f32(1234.5)
	Statistics.deepestFloor = 3
	Statistics.enemiesSlain = 17
	Statistics.goldCollected = 1234
	Statistics.foodEaten = 2
	Statistics.itemsCrafted = 1
	Dungeon.challenges = bit32.bor(Challenges.NO_FOOD, Challenges.DARKNESS)

	local w = rankingWindow("ranking", hero, level)
	dump("ranking", w)
	scene:addToFront(w)
	w:select(4)
	dump("ranking challenges", w)
	U.tapCenter(ofClass(page(w, "ChallengesTab"), J.IconButton)[1])
	after("ranking challenge info", w)
	close(w)
	clear()

	Dungeon.challenges = 0
	Dungeon.customSeedText = "custom"
	Statistics.highestAscent = 2
	w = rankingWindow("ranking custom", hero, level)
	dump("ranking custom", w)
	scene:addToFront(w)
	U.tapCenter(ofClass(page(w, "StatsTab"), J.IconButton)[1])
	after("ranking score info", w)
	w:select(2)
	U.tapCenter(U.members(page(w, "ItemsTab"))[1])
	after("ranking item", w)
	forgetInfo()
	close(w)
	Dungeon.customSeedText = ""
	Statistics.highestAscent = 0
	clear()

	-- six quick slots and a trinket: the items page's slots narrower than 28 (109 / 7 wide)
	local skull = Class.make(J.RatSkull)
	hero.belongings.backpack.items:add(skull)
	w = rankingWindow("ranking slots", hero, level, true)
	scene:addToFront(w)
	w:select(2)
	dump("ranking slots", page(w, "ItemsTab"))
	close(w)
	hero.belongings.backpack.items:remove(skull)
	clear()
end

-- the fixture without the cases a later package's class decides: each "E <prefix>..." line
local function withoutCases(lines: { string }, prefix: string): { string }
	local out = {}
	for _, line in lines do
		if string.sub(line, 1, 2 + #prefix) ~= "E " .. prefix then
			table.insert(out, line)
		end
	end
	return out
end

-- the GameScene stand-in this spec put in J, taken out again
local function cleanup()
	rawset(J, "GameScene", nil)
end

local function run()
	local Game, SPDSettings, PixelScene, Dungeon = J.Game, J.SPDSettings, J.PixelScene, J.Dungeon
	local FileUtils = J.FileUtils
	FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	Game.versionCode = 932
	Game.realTime = 0
	Game.platform = Class.make(J.PlatformSupport)
	J.KeyBindings.setAllBindings(J.SPDAction.getDefaults())
	-- the original's windows; this game's own name is checked apart (rebrandVictory)
	J.Rebrand.ON = false
	for _, s in SCREENS do
		Game.width = s[1]
		Game.height = s[2]
		Game.density = s[3]
		SPDSettings.interfaceSize(s[4])
		SPDSettings.scale(0)
		clear()
		Dungeon.challenges = 0
		-- the real GameScene while a new game is made
		cleanup()
		newGame()
		local sc = Class.make(PixelScene)
		sc:create()
		scenes(sc)
		p(table.concat({ "Z", s[1], s[2], s[3], s[4], PixelScene.defaultZoom, tostring(PixelScene.landscape()) }, " "))
		quest()
		condensed()
		monk()
		support()
		victory()
		rebrandVictory(s[1] .. "x" .. s[2])
		score()
		resurrect()
		sadGhost()
		wandmaker()
		impOld()
		trade()
		blacksmith()
		ranking()
		clear()
	end
end

return {
	["the shop, quest, choice and rankings windows lay out and react as the original"] = function()
		local ok, err = xpcall(run, debug.traceback)
		cleanup()
		if not ok then
			error(err, 0)
		end
		local fixture = UiDump.lines(fs.readFile("tests/fixtures/windows_b.txt"))
		if not J.has("SupporterScene") then
			fixture = withoutCases(fixture, "scene ")
		end
		UiDump.compare(UiDump.without(J, fixture, { "BadgesList", "BadgesGrid" }), got)
		J.Rebrand.ON = true
		if #rebrandFailures > 0 then
			local sep = string.char(10)
			error("WndVictoryCongrats with this game's own name:" .. sep .. table.concat(rebrandFailures, sep), 0)
		end
	end,
}
