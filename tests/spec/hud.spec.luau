-- The HUD (issue #101) against the original: every line of tests/fixtures/hud.txt, printed by
-- tools/oracle/HudOracle.java and HudCases.java from the original's classes run headless (text
-- measured by its own FreeType), is rebuilt here by the same calls on the port, in the same order,
-- and compared word by word (numbers within 1e-3). Under seven screens (360x640, 640x360, 1280x720
-- and 1920x1080 with the mobile interface, 1920x1080 with the full one, 1280x720 with the mixed
-- one, and a 1080x1920 phone at density 3, zoom 8, whose 135 wide toolbar has 3 quickslots and the
-- swapper), in a world of a 9x9 sewer level, a Warrior with items and quickslots and a rat with
-- thirteen buffs: StatusPane (healthy; hurt, shielded and poisoned with a level up; the talent
-- blink; faded), MenuPane (keys, a level feeling, challenges) with KeyDisplay's quads (and more
-- keys than fit, with ties), BuffIndicator (small and large, wrapped, squeezed, capped, an icon
-- fading out, icons partly faded), Toolbar (each mode, flipped, without the swapper, busy, swapped
-- on the phone), GameLog (colours, merged lines, the cap, a log made again over kept entries), the
-- attack, danger, loot and resume tags, the health bars, BossHealthBar, Banner, Compass,
-- CurrencyIndicator, StyledButton (an icon and a label centred, left-justified), InventoryPane (the
-- backpack, a pouch, an empty armour slot), RightClickMenu and RadialMenu; then, with a scene up,
-- what the buttons do: the window each opens, the cell listener the search sets, the hover texts,
-- and what the danger and resume tags and the pane's bag button change.
--
-- Each tree line is the nearest named class, its geometry, visible and active, an Image's frame, a
-- Window's size and camera, and a text after " | " (UiCoreOracle's dump, as ui_core.spec builds it).
--
-- The scene that is up is the original's GameScene with its member list only (HudOracle.java):
-- here a fake GameScene in J that does what those statics do with such a scene (show records the
-- window's class, cancel stops the hero's action, selectCell records the listener's prompt,
-- selectItem shows WndBag), and fakes of the windows of other packages (WndHero, WndGame,
-- WndJournal...), each a class of that name, so the port's buttons make and show them as the
-- original's do; a window that is ported is the real one. Both are taken out of J after the cases.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local f32 = J.Jm.f32

local fixture: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/hud.txt"), "[^\r\n]+") do
	table.insert(fixture, line)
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

-- ---------------- the tree dump (UiCoreOracle.dump) ----------------

local dumpTree

local function dump(label: string, g: any)
	p("T " .. label)
	dumpTree(g, 0)
end

dumpTree = function(g: any, depth: number)
	local parts = { string.rep(".", depth) .. Class.of(g).__name }
	if Class.isA(g, J.Component) then
		table.insert(parts, "C " .. f(g:left()) .. " " .. f(g:top()) .. " " .. f(g:width()) .. " " .. f(g:height()))
	elseif Class.isA(g, J.Visual) then
		table.insert(parts, "V " .. f(g.x) .. " " .. f(g.y) .. " " .. f(g:width()) .. " " .. f(g:height()))
		table.insert(
			parts,
			table.concat({ f(g.rm), f(g.gm), f(g.bm), f(g.am), f(g.ra), f(g.ga), f(g.ba), f(g.aa) }, " ")
		)
	else
		table.insert(parts, "G")
	end
	table.insert(parts, flag(g.visible) .. flag(g.active))
	if
		Class.isA(g, J.Image)
		and not Class.isA(g, J.RenderedText)
		and not Class.isA(g, J.ColorBlock)
		and g._frame ~= nil
	then
		local fr = g._frame
		table.insert(parts, "F " .. f(fr.left) .. " " .. f(fr.top) .. " " .. f(fr.right) .. " " .. f(fr.bottom))
	end
	if Class.isA(g, J.Window) then
		local cam = g:camera()
		table.insert(
			parts,
			table.concat({
				"W",
				tostring(g.width),
				tostring(g.height),
				f(cam.x),
				f(cam.y),
				tostring(cam.width),
				tostring(cam.height),
				f(cam:zoom()),
				f(cam.scroll.x),
				f(cam.scroll.y),
			}, " ")
		)
	end
	local line = table.concat(parts, " ")
	if Class.isA(g, J.RenderedText) or Class.isA(g, J.BitmapText) then
		local text = g:text()
		-- Java prints a null text as "null"
		line ..= " | " .. (if text == nil then "null" else text)
	end
	p(line)
	if Class.isA(g, J.Group) and g.members ~= nil then
		for i = 1, g.length do
			local m = g.members._a[i]
			if m ~= nil then
				dumpTree(m, depth + 1)
			end
		end
	end
end

-- ---------------- input (UiCoreOracle.tap, key) ----------------

local function tap(cam: any, x: number, y: number)
	local PointerEvent = J.PointerEvent
	local s = cam:cameraToScreen(x, y)
	PointerEvent.addPointerEvent(Class.make(PointerEvent, s.x, s.y, 0, PointerEvent.Type.DOWN, PointerEvent.LEFT))
	PointerEvent.processPointerEvents()
	PointerEvent.addPointerEvent(Class.make(PointerEvent, s.x, s.y, 0, PointerEvent.Type.UP, PointerEvent.LEFT))
	PointerEvent.processPointerEvents()
end

local function tapCenter(c: any)
	tap(c:camera(), c:centerX(), c:centerY())
end

local function key(code: number)
	local KeyEvent = J.KeyEvent
	KeyEvent.addKeyEvent(Class.make(KeyEvent, code, true))
	KeyEvent.processKeyEvents()
	KeyEvent.addKeyEvent(Class.make(KeyEvent, code, false))
	KeyEvent.processKeyEvents()
end

local function clearListeners()
	J.PointerEvent.clearListeners()
	J.KeyEvent.clearListeners()
end

-- ---------------- comparison ----------------

local function words(s: string): { string }
	local out = {}
	for w in string.gmatch(s, "%S+") do
		table.insert(out, w)
	end
	return out
end

local function sameLine(want: string, have: string): boolean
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

local function compareAll()
	local bad = {}
	for i = 1, math.max(#fixture, #got) do
		local want, have = fixture[i], got[i]
		if want == nil or have == nil or not sameLine(want, have) then
			table.insert(bad, `line {i}:\n  want {want}\n  got  {have}`)
			if #bad >= 8 then
				break
			end
		end
	end
	if #bad > 0 then
		error(table.concat(bad, "\n"), 2)
	end
end

-- ---------------- the world (HudCases.world) ----------------

local SCREENS = {
	{ 360, 640, 1, 0 },
	{ 640, 360, 1, 0 },
	{ 1280, 720, 1, 0 },
	{ 1920, 1080, 1, 0 },
	{ 1920, 1080, 1, 2 },
	{ 1280, 720, 1, 1 },
	-- a phone at density 3: zoom 8 and a 135 wide interface, where the toolbar shows 3 quickslots
	-- and the swap button
	{ 1080, 1920, 3, 0 },
}

local W, H = 9, 9
local HERO, RAT, EXIT = 40, 41, 11

local level: any, hero: any, rat: any
local food: any, stones: any, dagger: any, pouch: any

local function world()
	local Dungeon, Notes, Buff = J.Dungeon, J.Notes, J.Buff
	J.Actor.clear()
	Dungeon.depth = 3
	Dungeon.branch = 0
	Dungeon.gold = 57
	Dungeon.energy = 0
	Dungeon.challenges = 0
	J.Statistics.amuletObtained = false
	J.Statistics.duration = 0
	Notes.reset()
	Dungeon.quickslot:reset()
	J.QuickSlotButton.reset()
	J.GLog.update:removeAll()
	-- the profile's badges, which the journal's badge tab reads: in the oracle's run they are loaded
	-- by then (Badges' validations load them)
	J.Badges.loadGlobal()

	level = Class.make(J.SewerLevel)
	level.mobs = Class.make(J.HashSet)
	level.heaps = Class.make(J.SparseArray)
	level.blobs = Class.make(J.HashMap)
	level.plants = Class.make(J.SparseArray)
	level.traps = Class.make(J.SparseArray)
	level.transitions = Class.make(J.ArrayList)
	level:setSize(W, H)
	for i = 0, level:length() - 1 do
		local x, y = i % W, i // W
		level.map[i] = if x == 0 or y == 0 or x == W - 1 or y == H - 1 then J.Terrain.WALL else J.Terrain.EMPTY
	end
	level:buildFlagMaps()
	local LevelTransition = J.LevelTransition
	level.transitions:add(Class.make(LevelTransition, level, EXIT, LevelTransition.Type.REGULAR_EXIT))
	level.mapped[EXIT] = true
	Dungeon.level = level

	hero = Class.make(J.Hero)
	hero.heroClass = J.HeroClass.WARRIOR
	hero.pos = HERO
	hero.HP, hero.HT = 20, 20
	hero.lvl = 3
	hero.exp = 4
	hero._ready = true
	Dungeon.hero = hero
	hero.belongings._weapon = Class.make(J.WornShortsword):identify()
	hero.belongings._armor = Class.make(J.ClothArmor):identify()
	food = Class.make(J.Food)
	stones = Class.make(J.ThrowingStone)
	stones:quantity(3)
	dagger = Class.make(J.Dagger)
	pouch = Class.make(J.VelvetPouch)
	local items = hero.belongings.backpack.items
	items:add(food)
	items:add(stones)
	items:add(dagger)
	items:add(pouch)
	Dungeon.quickslot:setSlot(0, food)
	Dungeon.quickslot:setSlot(1, stones)
	Buff.affect(hero, J.Bless, 10)
	Buff.affect(hero, J.Haste, 5)

	rat = Class.make(J.Rat)
	rat.pos = RAT
	rat.HP = 5
	level.mobs:add(rat)
	local flavours = {
		J.Bless,
		J.Haste,
		J.Recharging,
		J.Stamina,
		J.Hex,
		J.Vulnerable,
		J.Weakness,
		J.Cripple,
		J.Slow,
		J.Daze,
		J.Adrenaline,
		J.Roots,
	}
	local d = 3
	for _, c in flavours do
		Buff.affect(rat, c, d)
		d = f32(d + 2.5)
	end
	Buff.affect(rat, J.Poison):set(6)
	local seen = Class.make(J.ArrayList)
	seen:add(rat)
	hero._visibleEnemies = seen
end

local function linkRat()
	local rs = Class.make(J.RatSprite)
	rs:link(rat)
end

-- ---------------- the panes ----------------

local function statusPane()
	local PixelScene, SPDSettings, Game, Buff, StatusPane = J.PixelScene, J.SPDSettings, J.Game, J.Buff, J.StatusPane
	local ui = PixelScene.uiCamera
	local large = SPDSettings.interfaceSize() ~= 0
	local sp = Class.make(StatusPane, large)
	sp._camera = ui
	sp:setRect(0, if large then ui.height - 39 else 0, ui.width, 0)
	Game.elapsed = 0
	sp:update()
	dump("statuspane", sp)

	-- hurt, shielded and poisoned, a level up and a talent to spend
	hero.HP = 5
	Buff.affect(hero, J.Barrier):setShield(4)
	Buff.affect(hero, J.Poison):set(3)
	hero.lvl = 4
	hero.exp = 7
	StatusPane.talentBlink = 10
	Game.elapsed = f32(0.1)
	sp:update()
	dump("statuspane hurt", sp)
	p("S warning " .. f(sp.warning) .. " " .. f(StatusPane.talentBlink))

	-- healed: the talent blink shows
	hero.HP = 20
	Buff.detach(hero, J.Barrier)
	Buff.detach(hero, J.Poison)
	sp:update()
	dump("statuspane blink", sp)
	sp:alpha(0.5)
	dump("statuspane alpha", sp)
	StatusPane.talentBlink = 0
	hero.lvl = 3
	hero.exp = 4
	sp:destroy()
	clearListeners()
end

local function keys(label: string, kd: any)
	kd:updateVertices()
	local q = kd.quads
	local parts = { "K", label, tostring(kd:keyCount()) }
	for i = 0, kd.quadCount * 16 - 1 do
		table.insert(parts, f(q[i]))
	end
	p(table.concat(parts, " "))
end

local function menuPane()
	local PixelScene, SPDSettings, Game, Notes, MenuPane = J.PixelScene, J.SPDSettings, J.Game, J.Notes, J.MenuPane
	local Dungeon = J.Dungeon
	local ui = PixelScene.uiCamera
	Notes.add(Class.make(J.IronKey, 3))
	Notes.add(Class.make(J.IronKey, 3))
	Notes.add(Class.make(J.GoldenKey, 3))
	Notes.add(Class.make(J.IronKey, 2))
	local mp = Class.make(MenuPane)
	mp._camera = ui
	mp:setPos(ui.width - MenuPane.WIDTH, if SPDSettings.interfaceSize() > 0 then 0 else 1)
	Game.elapsed = 0
	mp:update()
	dump("menupane", mp)
	keys("menupane", mp.btnJournal.keyIcon)
	mp:destroy()
	clearListeners()

	-- a level feeling and two challenges, many keys
	level.feeling = J.Level.Feeling.WATER
	Dungeon.challenges = 3
	for _ = 1, 7 do
		Notes.add(Class.make(J.IronKey, 3))
	end
	mp = Class.make(MenuPane)
	mp._camera = ui
	mp:setPos(ui.width - MenuPane.WIDTH, 0)
	mp:update()
	dump("menupane feeling", mp)
	keys("menupane many", mp.btnJournal.keyIcon)
	mp:destroy()
	clearListeners()
	level.feeling = J.Level.Feeling.NONE
	Dungeon.challenges = 0

	-- more keys than fit, with ties: as many worn keys as iron keys (nine), two crystal keys
	for _ = 1, 9 do
		Notes.add(Class.make(J.WornKey, 3))
	end
	Notes.add(Class.make(J.CrystalKey, 3))
	Notes.add(Class.make(J.CrystalKey, 3))
	for _, size in { { 11, 9 }, { 15, 4 }, { 7, 14 }, { 3, 4 } } do
		local kd = Class.make(J.KeyDisplay)
		kd._width = size[1]
		kd._height = size[2]
		kd:updateKeys()
		keys("keys ties " .. size[1] .. "x" .. size[2], kd)
	end
end

local function buffRows()
	local PixelScene, BuffIndicator, Buff, Game = J.PixelScene, J.BuffIndicator, J.Buff, J.Game
	local ui = PixelScene.uiCamera
	for _, large in { false, true } do
		local bi = Class.make(BuffIndicator, rat, large)
		bi._camera = ui
		bi:setRect(0, 0, if large then 142 else 55, 16)
		dump("buffs " .. tostring(large), bi)
		bi:setRect(3, 4, if large then 60 else 30, if large then 16 else 24)
		dump("buffs narrow " .. tostring(large), bi)
		p("S hidden " .. tostring(not bi:allBuffsVisible()))
		bi.maxBuffs = 9
		bi:setRect(0, 0, if large then 142 else 55, 16)
		dump("buffs max " .. tostring(large), bi)
		bi:destroy()
	end
	local bi = Class.make(BuffIndicator, rat, false)
	bi._camera = ui
	bi:setRect(0, 0, 55, 16)
	Buff.detach(rat, J.Hex)
	Buff.detach(rat, J.Daze)
	BuffIndicator.refreshHero()
	bi:setRect(0, 0, 55, 16)
	Game.elapsed = f32(0.3)
	bi:update()
	dump("buffs removed", bi)
	bi:destroy()
	Buff.affect(rat, J.Hex, 3)
	Buff.affect(rat, J.Daze, 3)

	-- icons partly faded: the grey overlay rounds up to a device pixel below half faded, down
	-- above (0.25, 0.35, 0.4, 0.45 and 0.55 of the icon)
	local faded = Class.make(J.Rat)
	Buff.affect(faded, J.Bless, 18)
	Buff.affect(faded, J.Haste, 13)
	Buff.affect(faded, J.Weakness, 12)
	Buff.affect(faded, J.Cripple, f32(5.5))
	Buff.affect(faded, J.Slow, f32(7.5))
	Buff.affect(faded, J.Vulnerable, 9)
	for _, large in { false, true } do
		bi = Class.make(BuffIndicator, faded, large)
		bi._camera = ui
		bi:setRect(0, 0, if large then 142 else 55, 16)
		dump("buffs fade " .. tostring(large), bi)
		bi:destroy()
	end
	clearListeners()
end

local function toolbar()
	local PixelScene, SPDSettings, Game, Toolbar = J.PixelScene, J.SPDSettings, J.Game, J.Toolbar
	local ui = PixelScene.uiCamera
	local tb = Class.make(Toolbar)
	tb._camera = ui
	tb:setRect(0, ui.height - tb:height(), ui.width, tb:height())
	Game.elapsed = 0
	tb:update()
	dump("toolbar", tb)
	local swap = tb.btnSwap
	if swap.visible then
		-- the quickswapper: items in the hidden slots show on the swap button, then swap twice
		local Dungeon = J.Dungeon
		Dungeon.quickslot:setSlot(3, dagger)
		Dungeon.quickslot:setSlot(5, stones)
		J.QuickSlotButton.refresh()
		Toolbar.updateLayout()
		dump("toolbar swapper", tb)
		swap:onClick()
		dump("toolbar swapped", tb)
		p("S swapped " .. tostring(Toolbar.swappedQuickslots))
		swap:onClick()
		dump("toolbar unswapped", tb)
		Dungeon.quickslot:clearSlot(3)
		Dungeon.quickslot:setSlot(1, stones)
		J.QuickSlotButton.refresh()
		Toolbar.updateLayout()
	end
	if SPDSettings.interfaceSize() == 0 then
		-- a mode that is no Toolbar.Mode is reported (Game.reportException) and the default taken
		local report = Game.reportException
		local reported = 0
		Game.reportException = function(_e: any)
			reported += 1
		end
		for _, mode in { "SPLIT", "GROUP", "CENTER", "NONSENSE" } do
			SPDSettings.toolbarMode(mode)
			Toolbar.updateLayout()
			dump("toolbar " .. mode, tb)
		end
		Game.reportException = report
		assert(reported == 1, "the unknown mode is reported once")
		SPDSettings.toolbarMode(if PixelScene.landscape() then "GROUP" else "SPLIT")
		SPDSettings.flipToolbar(true)
		Toolbar.updateLayout()
		dump("toolbar flip", tb)
		SPDSettings.flipToolbar(false)
		SPDSettings.quickSwapper(false)
		Toolbar.updateLayout()
		dump("toolbar noswap", tb)
		SPDSettings.quickSwapper(true)
		Toolbar.updateLayout()
	end
	hero._ready = false
	tb:update()
	dump("toolbar busy", tb)
	hero._ready = true
	tb:destroy()
	clearListeners()
end

local function gameLog()
	local PixelScene, GameLog, GLog = J.PixelScene, J.GameLog, J.GLog
	local ui = PixelScene.uiCamera
	GameLog.wipe()
	local gl = Class.make(GameLog)
	gl._camera = ui
	gl:setRect(0, ui.height - 40, ui.width - 30, 0)
	GLog.i("You descend to the third floor.")
	GLog.i("A second plain line joins the first.")
	GLog.p("You feel better.")
	GLog.n("The rat bites you!")
	GLog.w("You are hungry.")
	GLog.h("A highlighted line.")
	GLog.newLine()
	GLog.h("A new highlighted entry after a new line.")
	gl:update()
	dump("gamelog", gl)
	for i = 0, 5 do
		GLog.i("Filler line number " .. i .. " that is long enough to wrap around the log.")
	end
	gl:update()
	dump("gamelog full", gl)
	-- a new log over the kept entries
	gl:destroy()
	gl = Class.make(GameLog)
	gl._camera = ui
	gl:setRect(0, ui.height - 40, 100, 0)
	dump("gamelog recreated", gl)
	gl:destroy()
	GameLog.wipe()
	GLog.update:removeAll()
	clearListeners()
end

local function tags()
	local PixelScene, Game, AttackIndicator = J.PixelScene, J.Game, J.AttackIndicator
	local ui = PixelScene.uiCamera
	linkRat()
	local thi = Class.make(J.TargetHealthIndicator)
	local ai = Class.make(AttackIndicator)
	ai._camera = ui
	ai:setPos(ui.width - 24, 100)
	AttackIndicator.updateState()
	Game.elapsed = f32(0.1)
	ai:update()
	dump("attack", ai)
	ai:flip(true)
	dump("attack flipped", ai)

	local di = Class.make(J.DangerIndicator)
	di._camera = ui
	di:setPos(ui.width - 24, 50)
	di:update()
	dump("danger", di)

	local Heap = J.Heap
	local heap = Class.make(Heap)
	heap.pos = HERO
	heap:drop(Class.make(J.ThrowingStone):quantity(2))
	level.heaps:put(HERO, heap)
	local li = Class.make(J.LootIndicator)
	li._camera = ui
	li:setPos(ui.width - 24, 130)
	li:update()
	dump("loot", li)
	heap.type = Heap.Type.CHEST
	li:flip(true)
	li:update()
	dump("loot chest", li)
	level.heaps:remove(HERO)
	li:update()
	dump("loot gone", li)

	local ri = Class.make(J.ResumeIndicator)
	ri._camera = ui
	ri:setPos(ui.width - 24, 160)
	ri:update()
	dump("resume idle", ri)
	hero.lastAction = Class.make(J.HeroAction.Move, 30)
	ri:update()
	dump("resume", ri)
	hero.lastAction = nil

	thi:target(rat)
	thi:update()
	dump("target health", thi)
	local chi = Class.make(J.CharHealthIndicator, rat)
	chi:update()
	dump("char health", chi)

	local hb = Class.make(J.HealthBar)
	hb._camera = ui
	hb:setRect(2, 3, 40, hb:height())
	hb:level(f32(0.6), f32(0.8), f32(0.1))
	dump("healthbar", hb)
	hb:level(rat)
	dump("healthbar rat", hb)
	hb:level(f32(0.3))
	dump("healthbar plain", hb)

	ai:destroy()
	di:destroy()
	li:destroy()
	ri:destroy()
	clearListeners()
end

local function bars()
	local PixelScene, Game, BossHealthBar = J.PixelScene, J.Game, J.BossHealthBar
	local ui = PixelScene.uiCamera
	BossHealthBar.assignBoss(rat)
	BossHealthBar.bleed(true)
	local bb = Class.make(BossHealthBar)
	bb._camera = ui
	bb:setPos((ui.width - bb:width()) / 2, 20)
	Game.elapsed = 0
	bb:update()
	dump("boss", bb)
	p("S boss " .. tostring(BossHealthBar.isAssigned()) .. " " .. tostring(BossHealthBar.isBleeding()))
	bb:destroy()
	BossHealthBar.assignBoss(nil)
	bb = Class.make(BossHealthBar)
	bb._camera = ui
	bb:setPos(0, 0)
	dump("boss none", bb)
	bb:destroy()
	clearListeners()
end

-- StyledButton's layout in float arithmetic: an icon and a label centred together (the half pixels
-- align() rounds), and left-justified
local function styled(label: string, b: any)
	local t, im = b._text, b:icon()
	p(label .. " " .. f(t:left()) .. " " .. f(t:top()) .. " " .. f(im.x) .. " " .. f(im.y))
end

local function styledButtons()
	local Icons = J.Icons
	local icons = { "ENTER", "CHANGES", "PREFS", "CHEVRON", "CLOSE", "SNAKE" }
	local labels = { "Go", "Rest", "Search", "Inventory" }
	for _, ic in icons do
		for _, l in labels do
			for w = 20, 100, 4 do
				local b = Class.make(J.RedButton, l)
				b:icon(Icons.get(Icons[ic]))
				b:setRect(0, 0, w, 20)
				styled("B " .. ic .. " " .. l .. " " .. w, b)
				if w == 60 then
					b.leftJustify = true
					b:setRect(0, 0, w, 20)
					styled("B left " .. ic .. " " .. l .. " " .. w, b)
				end
				b:destroy()
			end
		end
	end
	clearListeners()
end

local function misc()
	local Game, Banner, BannerSprites, Camera, Dungeon = J.Game, J.Banner, J.BannerSprites, J.Camera, J.Dungeon
	local b = Class.make(Banner, BannerSprites.get(BannerSprites.Type.GAME_OVER))
	b:show(0xFF0000, f32(0.5), 1)
	dump("banner", b)
	for _, e in { 0.2, 0.4, 0.5, 0.6, 0.3, 0.3 } do
		Game.elapsed = f32(e)
		b:update()
		dump("banner " .. f(f32(e)), b)
	end
	b = Class.make(Banner, J.Assets.Interfaces.BANNERS)
	b:show(0xFFFFFF, f32(0.3))
	Game.elapsed = f32(0.1)
	b:update()
	dump("banner texture", b)

	Camera.main.scroll:set(10, 20)
	local c = Class.make(J.Compass, EXIT)
	c:update()
	dump("compass", c)
	Camera.main.scroll:set(-30, 50)
	c:update()
	dump("compass moved", c)
	local hidden = Class.make(J.Compass, RAT)
	hidden:update()
	dump("compass hidden", hidden)
	Camera.main.scroll:set(0, 0)

	local ci = Class.make(J.CurrencyIndicator)
	ci:setRect(0, 0, 24, 26)
	Game.elapsed = 0
	ci:update()
	dump("currency", ci)
	Dungeon.energy = 3
	Game.elapsed = f32(1.5)
	ci:update()
	dump("currency energy", ci)
	Game.elapsed = 1
	ci:update()
	dump("currency fading", ci)
	Dungeon.energy = 0
end

local function inventoryPane()
	local PixelScene, Dungeon, InventoryPane = J.PixelScene, J.Dungeon, J.InventoryPane
	local ui = PixelScene.uiCamera
	InventoryPane.lastBag = nil
	local ip = Class.make(InventoryPane)
	ip._camera = ui
	ip:setPos(ui.width - InventoryPane.WIDTH, ui.height - InventoryPane.HEIGHT)
	dump("inventorypane", ip)
	Dungeon.energy = 12
	InventoryPane.lastBag = pouch
	hero.belongings._armor = nil
	InventoryPane.refresh()
	hero._ready = false
	ip:update()
	dump("inventorypane pouch", ip)
	hero._ready = true
	hero.belongings._armor = Class.make(J.ClothArmor):identify()
	Dungeon.energy = 0
	InventoryPane.lastBag = nil
	ip:destroy()
	clearListeners()
end

local function menus()
	local PixelScene, Icons = J.PixelScene, J.Icons
	local ui = PixelScene.uiCamera
	local r = Class.make(J.RightClickMenu, food)
	r._camera = ui
	r:setPos(10, 20)
	dump("rightclick", r)
	r:setPos(ui.width - 5, ui.height - 5)
	dump("rightclick corner", r)
	r:destroy()

	r = Class.make(
		J.RightClickMenu,
		Icons.get(Icons.INFO),
		"A menu title long enough to wrap",
		"First",
		"Second option"
	)
	r._camera = ui
	r:setPos(0, 0)
	dump("rightclick plain", r)
	r:destroy()

	local m = Class.make(
		J.RadialMenu,
		"Prompt",
		"Some description text for the menu.",
		J.JArray.of("One", "Two", "Three"),
		J.JArray.of(Icons.get(Icons.INFO), Icons.get(Icons.TALENT), Icons.get(Icons.BACKPACK))
	)
	dump("radial", m)
	m:destroy()
	clearListeners()
end

-- ---------------- what the buttons do (HudCases.events) ----------------

-- what the original's GameScene statics do with a scene up that holds nothing but its members
local shownWindows: { string } = {}
local selectedPrompt: string? = nil
local fakeScene: any = {}
fakeScene.tagDisappeared = false
fakeScene.updateItemDisplays = false
function fakeScene.show(wnd: any)
	table.insert(shownWindows, Class.of(wnd).__name)
end
function fakeScene.cancel(): boolean
	local h = J.Dungeon.hero
	if h ~= nil and (h.curAction ~= nil or h.resting) then
		h.curAction = nil
		h.resting = false
		return true
	end
	-- cancelCellSelector: no listener is set
	return false
end
function fakeScene.selectCell(listener: any)
	selectedPrompt = listener:prompt()
end
function fakeScene.selectItem(listener: any)
	fakeScene.cancel()
	fakeScene.show(J.WndBag.getBag(listener))
end
for _, name in
	{ "handleCell", "centerNextWndOnInvPane", "nextWndOffset", "toggleInvPane", "examineCell", "add", "endIntro" }
do
	fakeScene[name] = function() end
end

-- the windows of other packages the buttons open: classes of their names that take any arguments
local FAKE_WINDOWS = {
	"WndHero",
	"WndGame",
	"WndJournal",
	"WndTitledMessage",
	"WndChallenges",
	"WndStory",
	"WndInfoBuff",
	"WndInfoMob",
	"WndInfoItem",
	"WndUseItem",
	"WndQuickBag",
	"WndBag",
}
local fakes: { [string]: any } = {}
local realScene: any = nil
local function installFakes()
	for _, name in FAKE_WINDOWS do
		if J.has(name) then
			continue
		end
		local cls = Class.new("spec.hud." .. name)
		function cls.init(_self: any) end
		fakes[name] = cls
		rawset(J, name, cls)
	end
	local WndBag = fakes.WndBag
	if WndBag ~= nil then
		-- WndBag.getBag(selector), WndBag.ItemSelector and WndBag.Placeholder (WndBag.java's)
		function WndBag.getBag(_selector: any): any
			return Class.make(WndBag)
		end
		WndBag.ItemSelector = Class.new("spec.hud.WndBag$ItemSelector")
		local Placeholder = Class.new("spec.hud.WndBag$Placeholder", J.Item)
		function Placeholder:init(image: number)
			J.Item.init(self)
			self._image = image
		end
		function Placeholder:name(): string?
			return nil
		end
		function Placeholder:isIdentified(): boolean
			return true
		end
		function Placeholder:isEquipped(_hero: any): boolean
			return true
		end
		WndBag.Placeholder = Placeholder
		fakes["WndBag$ItemSelector"] = WndBag.ItemSelector
		fakes["WndBag$Placeholder"] = Placeholder
	end
	-- the fake windows are no Gizmos, which the port's GameScene.show could not add to a scene: the
	-- fake scene takes GameScene's place in J while the cases run, ported or not
	realScene = rawget(J, "GameScene")
	rawset(J, "GameScene", fakeScene)
end

local function removeFakes()
	for name, cls in fakes do
		if rawget(J, name) == cls then
			rawset(J, name, nil)
		end
		Class.forget(cls)
	end
	table.clear(fakes)
	if rawget(J, "GameScene") == fakeScene then
		rawset(J, "GameScene", realScene)
	end
	realScene = nil
end

-- HudOracle.input: runs an input and prints the windows it showed and the listener it set. Every
-- pointer and key listener the input added (the blockers, buttons and scroll areas of the windows
-- it made) is dropped after it, as the oracle's retainAll does, so nothing it opened takes a later
-- input.
local function input(label: string, fn: () -> ())
	table.clear(shownWindows)
	selectedPrompt = nil
	local PointerEvent, KeyEvent = J.PointerEvent, J.KeyEvent
	local addPointer, addKey = PointerEvent.addPointerListener, KeyEvent.addKeyListener
	local addedPointers, addedKeys = {}, {}
	PointerEvent.addPointerListener = function(l: any)
		table.insert(addedPointers, l)
		addPointer(l)
	end
	KeyEvent.addKeyListener = function(l: any)
		table.insert(addedKeys, l)
		addKey(l)
	end
	local ok, err = pcall(fn)
	PointerEvent.addPointerListener, KeyEvent.addKeyListener = addPointer, addKey
	for _, l in addedPointers do
		PointerEvent.removePointerListener(l)
	end
	for _, l in addedKeys do
		KeyEvent.removeKeyListener(l)
	end
	if not ok then
		error(err, 0)
	end
	local line = "E " .. label
	for _, name in shownWindows do
		line ..= " show " .. name
	end
	if selectedPrompt ~= nil then
		line ..= " select " .. string.gsub(selectedPrompt, "\n", "\\n")
	end
	p(line)
end

local function hover(label: string, button: any)
	local text = button:hoverText()
	p("H " .. label .. " " .. (if text == nil then "null" else text))
end

local function events()
	local PixelScene, SPDSettings, Random, Dungeon = J.PixelScene, J.SPDSettings, J.Random, J.Dungeon
	local ui = PixelScene.uiCamera
	installFakes()
	hero.sprite = Class.make(J.CharSprite)
	Random.pushGenerator(99)

	clearListeners()
	local large = SPDSettings.interfaceSize() ~= 0
	local sp = Class.make(J.StatusPane, large)
	sp._camera = ui
	sp:setRect(0, if large then ui.height - 39 else 0, ui.width, 0)
	hover("hero", sp.heroInfo)
	input("hero", function()
		tapCenter(sp.heroInfo)
	end)
	sp:destroy()

	clearListeners()
	local MenuPane = J.MenuPane
	local mp = Class.make(MenuPane)
	mp._camera = ui
	mp:setPos(ui.width - MenuPane.WIDTH, 0)
	hover("menu", mp.btnMenu)
	hover("journal", mp.btnJournal)
	hover("depth", mp.depthButton)
	input("menu", function()
		tapCenter(mp.btnMenu)
	end)
	input("journal", function()
		tapCenter(mp.btnJournal)
	end)
	input("depth", function()
		tapCenter(mp.depthButton)
	end)
	level.feeling = J.Level.Feeling.WATER
	hover("depth feeling", mp.depthButton)
	input("depth feeling", function()
		tapCenter(mp.depthButton)
	end)
	level.feeling = J.Level.Feeling.NONE
	input("escape", function()
		key(J.GdxInput.Keys.ESCAPE)
	end)
	mp:destroy()

	clearListeners()
	local tb = Class.make(J.Toolbar)
	tb._camera = ui
	tb:setRect(0, ui.height - tb:height(), ui.width, tb:height())
	hover("inventory", tb.btnInventory)
	hover("search", tb.btnSearch)
	hover("wait", tb.btnWait)
	input("inventory", function()
		tapCenter(tb.btnInventory)
	end)
	input("search", function()
		tapCenter(tb.btnSearch)
	end)
	p("S examining " .. tostring(tb.examining))
	local slot2 = tb.btnQuick[2].slot
	hover("quickslot 0", tb.btnQuick[0].slot)
	hover("quickslot 2", slot2)
	input("quickslot empty", function()
		tapCenter(slot2)
	end)
	hero.curAction = Class.make(J.HeroAction.Move, 30)
	input("inventory busy", function()
		tapCenter(tb.btnInventory)
	end)
	p("S curAction " .. tostring(hero.curAction ~= nil))
	tb:destroy()

	clearListeners()
	local bi = Class.make(J.BuffIndicator, rat, true)
	bi._camera = ui
	bi:setRect(0, 0, 142, 16)
	local first = bi.buffButtons:values():iterator():next()
	hover("buff", first)
	input("buff", function()
		tapCenter(first)
	end)
	bi:destroy()

	clearListeners()
	local BossHealthBar = J.BossHealthBar
	BossHealthBar.assignBoss(rat)
	local bb = Class.make(BossHealthBar)
	bb._camera = ui
	bb:setPos(0, 30)
	hover("boss", bb.bossInfo)
	input("boss", function()
		tapCenter(bb.bossInfo)
	end)
	-- the skull's corner, clear of the buff icons
	input("boss skull", function()
		tap(ui, bb:left() + 2, bb:top() + 2)
	end)
	bb:destroy()
	BossHealthBar.assignBoss(nil)

	clearListeners()
	local thi = Class.make(J.TargetHealthIndicator)
	local QuickSlotButton = J.QuickSlotButton
	QuickSlotButton.lastTarget = nil
	local di = Class.make(J.DangerIndicator)
	di._camera = ui
	di:setPos(ui.width - 24, 50)
	di:update()
	hover("danger", di)
	input("danger", function()
		tapCenter(di)
	end)
	p(
		"S danger "
			.. tostring(QuickSlotButton.lastTarget == rat)
			.. " "
			.. tostring(thi:target() == rat)
			.. " "
			.. di.enemyIndex
	)
	di:destroy()

	clearListeners()
	local ri = Class.make(J.ResumeIndicator)
	ri._camera = ui
	ri:setPos(ui.width - 24, 160)
	hero.lastAction = Class.make(J.HeroAction.Move, 30)
	hero.curAction = nil
	ri:update()
	hover("resume", ri)
	input("resume", function()
		tapCenter(ri)
	end)
	p("S resume " .. tostring(Class.isA(hero.curAction, J.HeroAction.Move)) .. " " .. tostring(hero.lastAction == nil))
	hero.curAction = nil
	ri:destroy()

	clearListeners()
	local InventoryPane = J.InventoryPane
	InventoryPane.lastBag = nil
	local ip = Class.make(InventoryPane)
	ip._camera = ui
	ip:setPos(0, 0)
	local item0 = ip.bagItems:get(0)
	hover("pane food", item0)
	input("pane food", function()
		tapCenter(item0)
	end)
	local bag1 = ip.bags:get(1)
	hover("pane bag", bag1)
	input("pane bag", function()
		tapCenter(bag1)
	end)
	p("S lastBag " .. tostring(InventoryPane.lastBag == pouch))
	InventoryPane.lastBag = nil
	ip:destroy()

	Random.popGenerator()
	hero.sprite = nil
	removeFakes()
	-- the slots made while the fakes stood in hold their ItemSelector and Placeholder; none is kept
	Dungeon.hero = hero
end

local function run()
	local Game, SPDSettings, PixelScene, Random = J.Game, J.SPDSettings, J.PixelScene, J.Random
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	-- DeviceCompat asks the platform; this one does not answer, so it is a desktop, as the oracle's
	Game.platform = Class.make(J.PlatformSupport)
	Game.version = "4.0.3"
	J.KeyBindings.setAllBindings(J.SPDAction.getDefaults())
	for _, s in SCREENS do
		Game.width = s[1]
		Game.height = s[2]
		Game.density = s[3]
		SPDSettings.interfaceSize(s[4])
		SPDSettings.scale(0)
		clearListeners()
		world()
		local scene = Class.make(PixelScene)
		scene:create()
		SPDSettings.toolbarMode(if PixelScene.landscape() then "GROUP" else "SPLIT")
		SPDSettings.flipToolbar(false)
		SPDSettings.quickSwapper(true)
		local ui = PixelScene.uiCamera
		p(table.concat({
			"Z",
			s[1],
			s[2],
			s[3],
			s[4],
			SPDSettings.interfaceSize(),
			PixelScene.defaultZoom,
			ui.width,
			ui.height,
		}, " "))
		Random.pushGenerator(4242)
		statusPane()
		menuPane()
		buffRows()
		toolbar()
		gameLog()
		tags()
		bars()
		misc()
		styledButtons()
		inventoryPane()
		menus()
		p("R " .. Random.Int(1000000))
		Random.popGenerator()
		events()
		clearListeners()
	end
end

return {
	["the HUD lays out and reacts as the original"] = function()
		local ok, err = pcall(run)
		if not ok then
			-- the lines compared so far tell where the port left the original
			local okCmp, cmpErr = pcall(compareAll)
			error(
				"the port's run failed after "
					.. #got
					.. " lines: "
					.. tostring(err)
					.. (if okCmp then "" else "\n" .. tostring(cmpErr)),
				0
			)
		end
		compareAll()
	end,
}
