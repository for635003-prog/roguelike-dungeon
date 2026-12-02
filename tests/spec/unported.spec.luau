-- Game logic that reaches classes not ported yet (the scenes, windows, sprites, effects, sounds and
-- interface, AscendedForm) runs without them, as docs/PORTING.md
-- section 3 asks: a view call through J.view does nothing, a constant or a buff class through
-- J.opt is a stand-in, a window is shown once its class is ported and nothing is shown until then
-- (WndOptions is ported now: its windows are made and handed to GameScene's show, which shows
-- nothing with no scene up).
-- Each case raised "J: no class ..." while the base classes named those classes directly.
--
-- No oracle: these paths show things, and the original runs them with its scene up. The cases
-- check that the logic around the missing view still does what the original's does (the item is
-- picked up, the gold counted, the reach unchanged, the window's choice not taken).
local L = require("../lib/load")
local J = L.shared("J")
local noScene = require("../lib/no_scene")
local Class = J.Class

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- a sprite that takes the calls the original's invisible CharSprite takes (hero.spec's)
local function fakeSprite(): any
	local s = { visible = false }
	local function noop() end
	for _, m in { "showStatus", "showStatusWithIcon", "operate", "attack", "idle", "move", "turnTo", "place" } do
		s[m] = noop
	end
	s.looping = function()
		return false
	end
	return s
end

-- a new game as hero.spec starts one, with nothing standing in for the later quests: Dungeon.init
-- resets Wandmaker's, Blacksmith's and Imp's
local function setup(): any
	local FileUtils = J.FileUtils
	FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	J.Game.versionCode = 932
	J.Game.realTime = 0
	J.GamesInProgress.curSlot = 1
	J.Badges.loadGlobal()
	J.Journal.loadGlobal()
	J.GamesInProgress.selectedClass = J.HeroClass.WARRIOR
	local Dungeon = J.Dungeon
	Dungeon.hero = nil
	Dungeon.daily, Dungeon.dailyReplay = false, false
	Dungeon.customSeedText = ""
	Dungeon.seed = 1
	J.Actor.fixTime()
	Dungeon.init()
	return Dungeon.hero
end

local W, H, HERO = 7, 7, 24

-- the hero on HeroOracle's 7x7 level, seeing every cell
local function onLevel(): any
	local h = setup()
	local lv = Class.make(J.SewerLevel)
	lv.mobs = Class.make(J.HashSet)
	lv.heaps = Class.make(J.SparseArray)
	lv.blobs = Class.make(J.HashMap)
	lv.plants = Class.make(J.SparseArray)
	lv.traps = Class.make(J.SparseArray)
	lv.transitions = Class.make(J.ArrayList)
	lv:setSize(W, H)
	for i = 0, lv:length() - 1 do
		local x, y = i % W, i // W
		lv.map[i] = if x == 0 or y == 0 or x == W - 1 or y == H - 1 then J.Terrain.WALL else J.Terrain.EMPTY
	end
	lv:buildFlagMaps()
	lv:cleanWalls()
	lv._rooms = Class.make(J.ArrayList)
	J.Dungeon.level = lv
	h.pos = HERO
	h.fieldOfView = J.JArray.new(lv:length(), true)
	h.sprite = fakeSprite()
	return h
end

local function run(what: string, fn: () -> ())
	local ok, err = pcall(fn)
	check(ok, `{what}: {err}`)
end

local tests = {}

-- Item.execute calls GameScene.cancel(), which resets the held keys of GameScene's cell selector:
-- as the oracles do, the selector is one made without its constructor (tests/lib/no_scene.luau)
noScene.cellSelector(J)

tests["a game starts, resets the later quests and ends"] = function()
	run("Dungeon.init", setup)
	check(J.Dungeon.hero ~= nil, "Dungeon.init made the hero")
	-- the quest NPCs are ported (#110): Dungeon.init reset their quests
	check(not J.Imp.Quest.given() and not J.Imp.Quest.isCompleted(), "the imp's quest is reset")
	check(J.Wandmaker.Quest.wand1 == nil and J.Wandmaker.Quest.wand2 == nil, "the wandmaker's quest is reset")
	check(J.Blacksmith.Quest.Type() == 0 and J.Blacksmith.Quest.pickaxe ~= nil, "the blacksmith's quest is reset")
	local quests = Class.make(J.Bundle)
	J.Imp.Quest.storeInBundle(quests)
	check(quests:getBundle("demon"):getBoolean("spawned") == false, "the imp's quest saves as not spawned")
	run("Dungeon.fail", function()
		J.Dungeon.fail(J.Dungeon.hero)
	end)
	check(J.Statistics.gameWon == false, "fail() marks the game lost")
	-- the rankings are ported (#105): the lost run is recorded
	local rankings = J.Rankings.INSTANCE
	check(rankings.records ~= nil and rankings.records:size() == 1, "fail() submits the run to the rankings")
	check(rankings.records:get(0).win == false and rankings.totalNumber == 1, "the run is recorded lost")
end

tests["Item.execute throws through GameScene's cell selector"] = function()
	-- the thrower goes to GameScene.selectCell, which sets it on the selector
	local h = onLevel()
	local dagger = Class.make(J.Dagger)
	check(dagger:collect(h.belongings.backpack), "the dagger is collected")
	run("execute(THROW)", function()
		dagger:execute(h, J.Item.AC_THROW)
	end)
	check(J.Item.curItem == dagger and J.Item.curUser == h, "execute sets the current item and user")
	local thrower = J.Item.thrower
	check(thrower ~= nil and type(thrower.onSelect) == "function", "the thrower is made with its onSelect")
	check(thrower:prompt() == J.Messages.get(J.Item, "prompt"), "the thrower's prompt")
end

tests["items, gold and dew are picked up with no scene and no sounds"] = function()
	local h = onLevel()
	local potion = Class.make(J.PotionOfStrength)
	run("Item.doPickUp", function()
		check(potion:doPickUp(h), "the potion is picked up")
	end)
	check(h.belongings.backpack:contains(potion), "the potion is in the backpack")

	local gold = J.Dungeon.gold
	run("Gold.doPickUp", function()
		check(Class.make(J.Gold, 25):doPickUp(h), "the gold is picked up")
	end)
	check(J.Dungeon.gold == gold + 25, "the gold is counted")

	-- the Warrior's waterskin is not full: the dew goes into it
	local flask = h.belongings:getItem(J.Waterskin)
	local volume = flask.volume
	run("Dewdrop.doPickUp", function()
		check(Class.make(J.Dewdrop):doPickUp(h), "the dew is collected")
	end)
	check(flask.volume == volume + 1, "the dew is in the waterskin")

	local dagger = Class.make(J.Dagger)
	check(not dagger:isIdentified(), "a new dagger is not identified")
	run("EquipableItem.doPickUp", function()
		check(dagger:doPickUp(h), "the dagger is picked up")
	end)
end

tests["Weapon.reachFactor for a hero, with AscendedForm not ported"] = function()
	local h = onLevel()
	local weapon = h.belongings:weapon()
	run("reachFactor", function()
		check(weapon:reachFactor(h) == 1, "the shortsword reaches one cell")
	end)
end

tests["the windows of item actions are made, and their choice is not taken until one is picked"] = function()
	-- WndOptions is ported (#97): a window needs PixelScene's cameras; GameScene, which would show
	-- it, has no scene up, so nothing is picked
	local Game = J.Game
	Game.platform = Class.make(J.PlatformSupport)
	Game.width, Game.height = 360, 640
	Class.make(J.PixelScene):create()
	local h = onLevel()
	-- a third ring with both ring slots and the artifact slot taken asks which to swap out
	local rings = { Class.make(J.RingOfAccuracy), Class.make(J.RingOfEnergy), Class.make(J.RingOfArcana) }
	local cape = Class.make(J.CapeOfThorns)
	for _, it in { rings[1], rings[2], cape, rings[3] } do
		it:collect(h.belongings.backpack)
	end
	for _, it in { rings[1], rings[2], cape } do
		check(it:doEquip(h), "equipped " .. Class.simpleName(Class.of(it) :: any))
	end
	run("KindofMisc.doEquip", function()
		check(rings[3]:doEquip(h) == false, "the third ring waits for the window")
	end)
	check(h.belongings.backpack:contains(rings[3]), "the third ring stays in the backpack")

	-- drinking a known harmful potion asks first
	local potion = Class.make(J.PotionOfToxicGas)
	potion:collect(h.belongings.backpack)
	potion:identify()
	run("Potion.execute(DRINK)", function()
		potion:execute(h, J.Potion.AC_DRINK)
	end)
	check(h.belongings.backpack:contains(potion), "the potion is not drunk")
end

tests["a window not ported yet is not shown: nothing joins GameScene"] = function()
	-- GameScene.show adds the window to the scene; a stand-in in its place would stay among the
	-- scene's members (updated and drawn every frame) where the original adds a real window
	local Game = J.Game
	Game.platform = Class.make(J.PlatformSupport)
	Game.width, Game.height = 360, 640
	Class.make(J.PixelScene):create()
	local h = onLevel()
	local scene = Class.make(J.GameScene)
	local before = J.GameScene.scene
	J.GameScene.scene = scene
	local runOnRenderThread = Game.runOnRenderThread
	Game.runOnRenderThread = function(c: () -> ())
		c()
	end
	local function members(): number
		local n = 0
		for i = 1, scene.length do
			if scene.members._a[i] ~= nil then
				n += 1
			end
		end
		return n
	end
	local cases = {
		{
			"WndUseItem",
			"BrokenSeal.execute(INFO)",
			function()
				Class.make(J.BrokenSeal):execute(h, J.Item.AC_INFO)
			end,
		},
		{
			"WndUseItem",
			"Blandfruit.execute(CHOOSE)",
			function()
				local fruit = Class.make(J.Blandfruit)
				fruit:cook(Class.make(J.Sungrass.Seed))
				fruit:execute(h, J.Potion.AC_CHOOSE)
			end,
		},
		{
			"WndUpgrade",
			"ScrollOfUpgrade.onItemSelected",
			function()
				Class.make(J.ScrollOfUpgrade):onItemSelected(h.belongings:weapon())
			end,
		},
		{
			"WndTradeItem",
			"Hero.actBuy",
			function()
				local heap = Class.make(J.Heap)
				heap.type = J.Heap.Type.FOR_SALE
				heap.pos = HERO
				heap.items:add(Class.make(J.Dagger))
				J.Dungeon.level.heaps:put(HERO, heap)
				-- Hero.ready() asks GameScene's AttackIndicator to check the enemies
				local attack = J.AttackIndicator.instance
				J.AttackIndicator.instance = Class.make(J.AttackIndicator)
				-- the trade window and Heap.title price the item through Shopkeeper.sellPrice (#110)
				local ok, err = pcall(h.actBuy, h, Class.make(J.HeroAction.Buy, HERO))
				J.AttackIndicator.instance = attack
				if not ok then
					error(err, 0)
				end
			end,
		},
	}
	local ok, err = pcall(function()
		for _, c in cases do
			local name, what, fn = c[1], c[2], c[3]
			local n = members()
			run(what, fn)
			local want = if J.has(name) then n + 1 else n
			check(members() == want, `{what}: {members()} members, {want} wanted ({name} ported: {J.has(name)})`)
			-- the shown window is closed again, so the next case starts from the same scene
			for i = scene.length, 1, -1 do
				local m = scene.members._a[i]
				if m ~= nil and Class.isA(m, J.Window) then
					m:hide()
				end
			end
		end
	end)
	Game.runOnRenderThread = runOnRenderThread
	J.GameScene.scene = before
	if not ok then
		error(err, 0)
	end
end

tests["a buff's icon is BuffIndicator's NONE, a stand-in until the interface is ported"] = function()
	local icon
	run("Buff.icon", function()
		icon = Class.make(J.Buff):icon()
	end)
	check(J.has("BuffIndicator") or J.isStandIn(icon), "the icon is the stand-in")
end

tests.__cleanup = function()
	J.Actor.clear()
	J.Random.resetGenerators()
end

return tests
