-- WndClericSpells against the original: every line of tests/fixtures/cleric_window.txt, printed by
-- tools/oracle/ClericWindowOracle.java from the original's classes run headless (text measured by
-- its own FreeType), is rebuilt here by the same calls on the port, in the same order, and compared
-- word by word (numbers within 1e-3). Under three screens (360x640 and 640x360 at the mobile
-- interface size, where the window is moved down above the toolbar, and 1920x1080 at the desktop
-- one), with WindowsACases' new game (seed 1) and its hero made a cleric holding a HolyTome: the
-- window's tree in cast and info mode for a cleric with no spell talents, a priest with every one
-- and a full tome, a paladin with every one and a tome of one charge (the spells it cannot cast
-- are dimmed), then what a tap does on the info button (the other mode opens and this one closes)
-- and on a spell in info mode (its description opens). Then BodyForm, MindForm and SpiritForm cast
-- with a dozen item types found and the hero holding Trinity: the window each shows (Trinity's
-- WndItemtypeSelect) and, for BodyForm, a tap on its first option and the WndItemConfirm it opens.
--
-- The harness is windows_b.spec's (GameScene is a stand-in put in J with the original's `show`;
-- the oracle's GameScene is allocated without its constructor, so the windows it shows are
-- inactive). Casting from the window needs the hero's sprite and a level and is checked by
-- cleric_spells.spec.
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
	{ 1920, 1080, 1, 2 },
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

-- ---------------- the cases (ClericWindowOracle) ----------------

local TALENTS = {
	"HOLY_INTUITION",
	"SHIELD_OF_LIGHT",
	"RECALL_INSCRIPTION",
	"SUNRAY",
	"DIVINE_SENSE",
	"BLESS",
	"CLEANSE",
	"HOLY_LANCE",
	"HALLOWED_GROUND",
	"MNEMONIC_PRAYER",
	"LAY_ON_HANDS",
	"AURA_OF_PROTECTION",
	"WALL_OF_LIGHT",
	"DIVINE_INTERVENTION",
	"JUDGEMENT",
	"FLASH",
	"BODY_FORM",
	"MIND_FORM",
	"SPIRIT_FORM",
	"BEAMING_RAY",
	"LIFE_LINK",
	"STASIS",
}

-- the hero as a cleric of a subclass, with every spell talent at `pts` (0: none), and its tome
local function cleric(sub: string, pts: number, charge: number): any
	local h = J.Dungeon.hero
	local Talent = J.Talent
	h.heroClass = J.HeroClass.CLERIC
	h.subClass = J.HeroSubClass[sub]
	local tier = h.talents:get(0)
	for _, t in TALENTS do
		tier:remove(Talent[t])
	end
	if pts > 0 then
		for _, t in TALENTS do
			tier:put(Talent[t], pts)
		end
	end
	local tome = Class.make(J.HolyTome)
	tome._charge = charge
	h.belongings._artifact = tome
	return tome
end

local function buttons(w: any): { any }
	return ofClass(w, J.IconButton)
end

-- item types marked found before the forms are cast (ClericWindowOracle.FOUND); the windows go
-- through the catalogs as the original lists them
local FOUND = {
	"weapon/enchantments/Blazing",
	"weapon/enchantments/Lucky",
	"weapon/enchantments/Grim",
	"armor/glyphs/Obfuscation",
	"armor/glyphs/Viscosity",
	"wands/WandOfMagicMissile",
	"wands/WandOfFireblast",
	"weapon/missiles/ThrowingKnife",
	"weapon/missiles/darts/PoisonDart",
	"rings/RingOfMight",
	"artifacts/AlchemistsToolkit",
	"artifacts/HolyTome",
}

local function markFound()
	for _, f in FOUND do
		J.Statistics.itemTypesDiscovered:add(J.get("spd/items/" .. f))
	end
end

-- the window GameScene.show gave the GameScene last
local function shown(): any
	local out = nil
	for _, m in U.members(gameScene) do
		if m ~= nil and Class.isA(m, J.Window) then
			out = m
		end
	end
	return out
end

-- BodyForm, MindForm and SpiritForm cast: each shows Trinity's WndItemtypeSelect with the item types
-- found so far; a tap on BodyForm's first option opens Trinity's WndItemConfirm
local function forms()
	markFound()
	for _, s in { J.BodyForm.INSTANCE, J.MindForm.INSTANCE, J.SpiritForm.INSTANCE } do
		local tome = cleric("NONE", 1, 10)
		-- the forms are Trinity's: the hero has it, as only a cleric with Trinity has the forms
		J.Dungeon.hero.armorAbility = Class.make(J.Trinity)
		s:onCast(tome, J.Dungeon.hero)
		local w = shown()
		dump("form " .. (Class.of(s) :: any).__name, w)
		if s == J.BodyForm.INSTANCE then
			local first = ofClass(w, J.ItemButton)[1]
			-- taken to the active scene, as the windows tapped above are
			gameScene:remove(w)
			scene:addToFront(w)
			U.tapCenter(first)
			dump("form option", shown())
			after("form option tap", w)
		end
		close(w)
		clear()
	end
end

local function cases()
	local Wnd = J.WndClericSpells
	local hero = function()
		return J.Dungeon.hero
	end
	local tome = cleric("NONE", 0, 3)
	dump("cast none", Class.make(Wnd, tome, hero(), false))
	tome = cleric("NONE", 0, 3)
	dump("info none", Class.make(Wnd, tome, hero(), true))
	tome = cleric("PRIEST", 1, 10)
	dump("cast priest", Class.make(Wnd, tome, hero(), false))
	tome = cleric("PALADIN", 2, 1)
	dump("cast paladin", Class.make(Wnd, tome, hero(), false))
	tome = cleric("PALADIN", 2, 1)
	dump("info paladin", Class.make(Wnd, tome, hero(), true))

	-- the info button: the window shows the other mode and closes
	tome = cleric("PRIEST", 1, 10)
	local w = Class.make(Wnd, tome, hero(), false)
	scene:addToFront(w)
	U.tapCenter(buttons(w)[1])
	after("info tap", w)
	clear()

	-- a spell in info mode: its description opens
	tome = cleric("PRIEST", 1, 10)
	w = Class.make(Wnd, tome, hero(), true)
	scene:addToFront(w)
	U.tapCenter(buttons(w)[3])
	after("spell info tap", w)
	close(w)
	clear()
	forms()
end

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
	["WndClericSpells lays out and reacts as the original"] = function()
		local ok, err = xpcall(run, debug.traceback)
		cleanup()
		if not ok then
			error(err, 0)
		end
		UiDump.compare(UiDump.lines(fs.readFile("tests/fixtures/cleric_window.txt")), got)
	end,
}
