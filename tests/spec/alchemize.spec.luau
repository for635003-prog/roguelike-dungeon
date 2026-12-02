-- Alchemize's window and item selector (issue #120) against the original: every line of
-- tests/fixtures/alchemize.txt, printed by tools/oracle/AlchemizeOracle.java from the original's
-- classes run headless (text measured by its own FreeType), is rebuilt here by the same calls on the
-- port, in the same order, and compared word by word (numbers within 1e-3). Under two screens
-- (360x640, 640x360), with WindowsACases' warrior's new game (seed 1) and floor 1, as
-- windows_b.spec: the selector's prompt and which probes it selects; the value, energy, canSell and
-- selectability of eight items; the tree of WndAlchemizeItem for each (a +2 dagger, two potions, two
-- scrolls of upgrade, three throwing knives with and without a thrown weapon used up, two seeds, a
-- trinket, a stack of the spell and one); a trinket's energize button, which asks first, and the
-- "no" that closes both windows; consumeAlchemize with a stack, with the last one and with no
-- owner (what is left, whether the owner bag is shown, the windows opened on GameScene, and the
-- next number of a generator seeded before them, which shows each drew its talent roll).
--
-- As in windows_b.spec, GameScene is a stand-in put in J with the original's `show` and
-- `selectItem`. Not reached headless, here or in the oracle: what the sell and energize buttons
-- finally do (they pick gold or energy up through GameScene's toolbar and the hero's sprite);
-- WndEnergizeItem.energizeOne and energizeAll, which they call, are checked in ui_rest.spec.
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
function TestItem:execute(_hero: any, action: string?)
	p("E execute " .. tostring(action or self:defaultAction()))
end
function TestItem:name(): string
	return "Test item"
end
function TestItem:desc(): string
	return "A test item. " .. WRAP
end

-- ---------------- the scenes windows open on (WindowsAOracle.scenes, added) ----------------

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

-- the windows a scene holds besides w, taken away again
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

-- ---------------- the cases (AlchemizeOracle.cases) ----------------

local function b(v: boolean): string
	return if v then "1" else "0"
end

local function contains(list: any, x: any): boolean
	return list:contains(x)
end

local function cases()
	local Dungeon, Alchemize, Item = J.Dungeon, J.Alchemize, J.Item
	local WndAlchemizeItem = Alchemize.WndAlchemizeItem
	local hero = Dungeon.hero
	local gs = gameScene
	local dagger = hero.belongings:getItem(J.Dagger)
	local potions = hero.belongings:getItem(J.PotionOfHealing)
	local upgrades = hero.belongings:getItem(J.ScrollOfUpgrade)
	local knives = hero.belongings:getItem(J.ThrowingKnife)
	local seeds = hero.belongings:getItem(J.Sungrass.Seed)
	local skull = Class.make(J.RatSkull)
	local spell = Class.make(Alchemize):quantity(8)
	local one = Class.make(Alchemize)

	-- the spell's own numbers and its selector
	local sel = Alchemize.getItemSelector()
	selector("alchemize", sel)
	local items = { dagger, potions, upgrades, knives, seeds, skull, spell, one }
	local names = { "dagger", "potions", "upgrades", "knives", "seeds", "skull", "spell", "one" }
	for i, it in items do
		p(table.concat({
			"E alchemize item",
			names[i],
			tostring(it:quantity()),
			tostring(it:value()),
			tostring(it:energyVal()),
			b(J.Shopkeeper.canSell(it)),
			b(sel:itemSelectable(it)),
		}, " "))
	end

	-- the window for each item
	for i, it in items do
		dump("alchemize wnd " .. names[i], Class.make(WndAlchemizeItem, it, nil))
		forgetInfo()
	end
	knives.extraThrownLeft = true
	dump("alchemize wnd knives left", Class.make(WndAlchemizeItem, knives, nil))
	forgetInfo()
	knives.extraThrownLeft = false
	clear()

	-- a trinket asks first; its "no" closes both windows
	local w = Class.make(WndAlchemizeItem, skull, nil)
	gs:addToFront(w)
	local bs = ofClass(w, J.RedButton)
	bs[#bs]:onClick()
	local o = last(gs)
	dump("alchemize skull warn", o)
	ofClass(o, J.RedButton)[2]:onClick()
	p("E alchemize skull no " .. b(w.parent ~= nil) .. " " .. b(o.parent ~= nil) .. added(gs, nil))
	forgetInfo()
	clear()

	-- consumeAlchemize, with a stack of three and then the last one; each draws its talent roll from
	-- a generator seeded here
	J.Random.pushGenerator(120)
	local a = Class.make(Alchemize)
	a:quantity(3)
	a:collect()
	Item.curUser = hero
	Item.curItem = a
	local owner = J.GameScene.selectItem(sel)
	w = Class.make(WndAlchemizeItem, potions, owner)
	w:consumeAlchemize()
	p(
		"E alchemize consume "
			.. a:quantity()
			.. " "
			.. b(owner.parent ~= nil)
			.. " "
			.. b(contains(hero.belongings.backpack.items, a))
			.. added(gs, nil)
	)
	forgetInfo()
	owner = J.GameScene.selectItem(sel)
	a:quantity(1)
	w = Class.make(WndAlchemizeItem, potions, owner)
	w:consumeAlchemize()
	p(
		"E alchemize consume last "
			.. a:quantity()
			.. " "
			.. b(owner.parent ~= nil)
			.. " "
			.. b(contains(hero.belongings.backpack.items, a))
			.. added(gs, nil)
	)
	forgetInfo()
	w = Class.make(WndAlchemizeItem, potions, nil)
	Item.curItem = Class.make(Alchemize)
	w:consumeAlchemize()
	p("E alchemize consume none" .. added(gs, nil) .. " " .. J.Random.Int(1000000))
	J.Random.popGenerator()
	forgetInfo()
	clear()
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
		cases()
		clear()
	end
end

return {
	["Alchemize's window and selector lay out and act as the original"] = function()
		local ok, err = xpcall(run, debug.traceback)
		cleanup()
		J.Rebrand.ON = true
		if not ok then
			error(err, 0)
		end
		UiDump.compare(UiDump.lines(fs.readFile("tests/fixtures/alchemize.txt")), got)
	end,
}
