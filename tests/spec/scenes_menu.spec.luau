-- The menu scenes (issue #105) against the original: every line of tests/fixtures/scenes_menu.txt,
-- printed by tools/oracle/MenuScenesOracle.java and MenuScenesCases.java from the original's
-- classes run headless (text measured by its own FreeType), is rebuilt here by the same calls on
-- the port, in the same order, and compared word by word (numbers within 1e-3). Under five screens
-- (360x640, 640x360, 1280x720 and 1920x1080 with the mobile interface, 1920x1080 with the full
-- one), each scene is made as Game.switchScene makes it and its tree is dumped: every member's
-- class, rect, colour terms, visibility, an Image's frame, a Window's size and camera, and a text
-- after " | " (UiCoreOracle's dump). Then each button is tapped and what it did is printed: the
-- scene class switched to (and whether without a fade) and the windows the scene holds after it.
-- Random is seeded around each screen, so TitleBackground draws its layers as the original does,
-- after some frames too, carrying its static layers from one scene to the next.
-- Last, on one screen, what those screens never reach: the title's news and update buttons with a
-- service that answers, the daily button under a clock of 2026, and Rankings' order and table trim.
-- That run is the original's (Rebrand.ON off); a second test states what this game's own name
-- changes in the title, welcome, about and changes scenes (docs/PORTING.md section 9).
local fs = require("@lune/fs")
local process = require("@lune/process")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local fixture: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/scenes_menu.txt"), "[^\r\n]+") do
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

-- HeroSelectScene's background: the splash JPGs are not baked, so the port takes the original's
-- catch path (a solid texture framed 800x450) where the original loads the 800x450 JPG whole. The
-- frame is printed as the JPG's, (0, 0, 1, 1), for the background of a scene that took that path.
local splashImages: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any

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
		if splashImages[g] and fr.right == 800 and fr.bottom == 450 and g._texture.width == 1 then
			table.insert(parts, "F 0 0 1 1")
		else
			table.insert(parts, "F " .. f(fr.left) .. " " .. f(fr.top) .. " " .. f(fr.right) .. " " .. f(fr.bottom))
		end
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
	-- SCENES_GOT=<file> keeps the port's lines, to diff against the fixture
	local keep = process.env.SCENES_GOT
	if keep ~= nil then
		fs.writeFile(keep, table.concat(got, string.char(10)))
	end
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

-- ---------------- scenes (MenuScenesOracle.show, did, input) ----------------

local current: any = nil
local reported = 0

local function clearListeners()
	J.PointerEvent.clearListeners()
	J.KeyEvent.clearListeners()
end

-- Game.switchScene's work for a scene: the cameras reset, the old scene destroyed, the new one
-- current and created
local function show(s: any): any
	if current ~= nil then
		current:destroy()
	end
	clearListeners()
	J.Camera.reset()
	J.Game.instance._scene = s
	current = s
	s:create()
	J.Game.elapsed = 0
	return s
end

-- Windows of other packages the scenes open (the windows packages): while one is not ported, a
-- fake class of that name stands in J, an empty Window that takes any constructor arguments, so the
-- scene's button makes and adds it as the original's does and did() reports it by name. Taken out
-- after.
local FAKE_WINDOWS = {
	"WndSettings",
	"WndVictoryCongrats",
	"WndChallenges",
	"WndHeroInfo",
	"WndTextInput",
	"WndTitledMessage",
	"WndRanking",
	"WndDailies",
	"WndChanges",
	"WndChangesTabbed",
}
local fakes: { [string]: any } = {}
local fakeSet: { [any]: boolean } = {}

local function installFakes()
	for _, name in FAKE_WINDOWS do
		if J.has(name) then
			continue
		end
		local cls = Class.new("spec.scenes." .. name, J.Window)
		function cls.init(self: any)
			J.Window.init(self)
		end
		fakes[name] = cls
		fakeSet[cls] = true
		rawset(J, name, cls)
	end
end

local function removeFakes()
	for name, cls in fakes do
		if rawget(J, name) == cls then
			rawset(J, name, nil)
		end
		Class.forget(cls)
	end
	table.clear(fakes)
	table.clear(fakeSet)
end

local function clearSwitch()
	J.Game.sceneClass = nil
	J.Game.instance.requestedReset = false
	J.PixelScene.noFade = false
end

-- what an input did: the scene switched to, and the windows the scene holds (taken out after)
local function did(label: string)
	local line = "E " .. label
	local c = J.Game.sceneClass
	if c ~= nil then
		line ..= " switch " .. c.__name .. (if J.PixelScene.noFade then " nofade" else "")
	end
	for _, g in current.members:toArray() do
		if g ~= nil and (Class.isA(g, J.Window) or fakeSet[Class.of(g)]) then
			line ..= " show " .. Class.of(g).__name
			g:destroy()
			current:erase(g)
			J.KeyEvent.removeKeyListener(g)
		end
	end
	p(line)
	clearSwitch()
end

-- the oracle also drops the pointer and key listeners an input added; here the windows it opened
-- are destroyed by did(), which takes theirs out, and the port's signals are module locals
local function input(label: string, fn: () -> ())
	fn()
	did(label)
end

local function tapButton(label: string, button: any)
	input(label, function()
		tapCenter(button)
	end)
end

-- a few frames of a scene, Game.elapsed seconds each
local function frames(scene: any, n: number, elapsed: number)
	for _ = 1, n do
		J.Game.elapsed = elapsed
		scene:update()
	end
	J.Game.elapsed = 0
end

local function zoom(screen: string)
	local Camera = J.Camera
	p("Z " .. screen .. " " .. J.PixelScene.defaultZoom .. " " .. Camera.main.width .. " " .. Camera.main.height)
end

local function bool(b: boolean): string
	return if b then "true" else "false"
end

-- MenuScenesOracle.musicPlaying: Music.playTracks draws Random.Float() for each track when it
-- starts a new list and nothing when that list is already playing. The oracle makes the theme
-- list the one playing (a headless MockMusic as its player) before the scenes that start it, so
-- the scene's own call draws nothing; the port's Music is put in the same state.
local function musicPlaying()
	local Assets, JArray = J.Assets, J.JArray
	local m = J.Music.INSTANCE
	m.player = J.GdxAudio.get():newMusic(Assets.Music.THEME_1)
	m.trackList = JArray.of(Assets.Music.THEME_1, Assets.Music.THEME_2)
	m.trackChances = JArray.of(1, 1)
end

-- ---------------- TitleScene ----------------

local function title(screen: string)
	musicPlaying()
	local ts = show(Class.make(J.TitleScene))
	zoom(screen)
	dump("title " .. screen, ts)
	-- the background after it scrolled: layers moved off the top come back at the bottom
	frames(ts, 12, 1.5)
	dump("title background " .. screen, ts.members:get(0))
	for _, b in
		{ "btnPlay", "btnSupport", "btnRankings", "btnJournal", "btnNews", "btnChanges", "btnSettings", "btnAbout" }
	do
		tapButton("title " .. b, ts[b])
	end
	-- the chevron fades the buttons out; a tap anywhere fades them back in
	tapButton("title btnFade", ts.btnFade)
	frames(ts, 3, J.Jm.f32(0.2))
	p("S title faded " .. f(ts.uiAlpha) .. " " .. bool(ts.btnPlay.active))
	tap(J.Camera.main, 2, 2)
	frames(ts, 3, J.Jm.f32(0.2))
	p("S title unfaded " .. f(ts.uiAlpha) .. " " .. bool(ts.btnPlay.active))
	dump("title faded back " .. screen, ts.btnPlay)
end

-- ---------------- WelcomeScene ----------------

-- a first start (the intro), an update from before v4.0.0, a patch since v4.0.0, a version newer
-- than this one, and the same version, which goes straight to the title
local function welcome(screen: string)
	local SPDSettings = J.SPDSettings
	local previous = { 0, 850, 911, 999, 932 }
	local intro = { true, false, false, false, false }
	for i = 1, #previous do
		SPDSettings.version(previous[i])
		SPDSettings.intro(intro[i])
		musicPlaying()
		local ws = show(Class.make(J.WelcomeScene))
		did("welcome made " .. previous[i] .. " " .. screen)
		dump("welcome " .. previous[i] .. " " .. screen, ws)
		for _, g in ws.members:toArray() do
			if Class.isA(g, J.StyledButton) then
				tapButton("welcome " .. previous[i] .. " " .. g:text(), g)
				p("S welcome version " .. SPDSettings.version() .. " " .. bool(SPDSettings.intro()))
				SPDSettings.version(previous[i])
				SPDSettings.intro(intro[i])
			end
		end
	end
	SPDSettings.intro(true)
end

local function back(label: string)
	input(label, function()
		key(J.GdxInput.Keys.ESCAPE)
	end)
end

local function exitButton(scene: any): any
	for _, g in scene.members:toArray() do
		if g ~= nil and Class.isA(g, J.ExitButton) then
			return g
		end
	end
	return nil
end

-- ---------------- AboutScene, SupporterScene ----------------

local function about(screen: string)
	local as = show(Class.make(J.AboutScene))
	dump("about " .. screen, as)
	tapButton("about exit", exitButton(as))
	back("about back")
end

local function supporter(screen: string)
	local ss = show(Class.make(J.SupporterScene))
	dump("supporter " .. screen, ss)
	tapButton("supporter exit", exitButton(ss))
	back("supporter back")
end

-- ---------------- StartScene, WndGameInProgress ----------------

local NOW = 1000000000000

-- a game in a slot, as GamesInProgress.set records it from the dungeon and its hero
local function game(
	slot: number,
	cl: any,
	sub: any,
	lvl: number,
	depth: number,
	challenges: number,
	ago: number,
	customSeed: string,
	daily: boolean,
	replay: boolean,
	armor: boolean
)
	local Dungeon, Statistics = J.Dungeon, J.Statistics
	local hero = Class.make(J.Hero)
	hero.heroClass = cl
	hero.subClass = sub
	hero.lvl = lvl
	hero.exp = lvl * 2
	hero.HT = 20 + 5 * lvl
	hero.HP = hero.HT - 3
	if armor then
		hero.belongings._armor = Class.make(J.LeatherArmor)
	end
	Dungeon.hero = hero
	Dungeon.lastPlayed = NOW - ago
	Dungeon.depth = depth
	Dungeon.challenges = challenges
	Dungeon.seed = 123456789 * slot
	Dungeon.customSeedText = customSeed
	Dungeon.daily = daily
	Dungeon.dailyReplay = replay
	Statistics.goldCollected = 100 * slot + 7
	Statistics.deepestFloor = depth + 1
	J.GamesInProgress.set(slot)
	Dungeon.hero = nil
	Dungeon.challenges = 0
	Dungeon.daily = false
	Dungeon.dailyReplay = false
end

local function clearGames()
	for i = 1, J.GamesInProgress.MAX_SLOTS do
		J.GamesInProgress.delete(i)
	end
end

local function redButtons(g: any): { any }
	local out = {}
	for _, m in g.members:toArray() do
		if m ~= nil and Class.isA(m, J.RedButton) then
			table.insert(out, m)
		end
	end
	return out
end

local function startScene(label: string)
	local st = show(Class.make(J.StartScene))
	dump("start " .. label, st)
	p("S start curSlot " .. J.GamesInProgress.curSlot)
end

local function isSlot(g: any): boolean
	return g ~= nil and Class.of(g).__name == "SaveSlotButton"
end

local function start(screen: string)
	local SPDSettings, GamesInProgress, HeroClass, HeroSubClass =
		J.SPDSettings, J.GamesInProgress, J.HeroClass, J.HeroSubClass
	J.Game.realTime = NOW
	SPDSettings.gamesInProgressSort("level")
	clearGames()
	startScene("none " .. screen)
	for _, g in current.members:toArray() do
		if isSlot(g) then
			tapButton("start new slot", g)
		end
	end
	p("S start curSlot " .. GamesInProgress.curSlot)
	back("start back")

	local day = 24 * 60 * 60000
	game(1, HeroClass.WARRIOR, HeroSubClass.NONE, 3, 2, 0, 90000, "", false, false, false)
	game(2, HeroClass.MAGE, HeroSubClass.BATTLEMAGE, 12, 9, 3, 5 * 60 * 60000, "2026-12-01", true, false, true)
	startScene("two " .. screen)

	game(3, HeroClass.ROGUE, HeroSubClass.NONE, 7, 5, 0, 3 * day, "ABC-DEF-GHI", false, false, false)
	game(4, HeroClass.HUNTRESS, HeroSubClass.SNIPER, 20, 17, 1, 4 * 30 * day, "2026-11-30", true, true, true)
	game(5, HeroClass.DUELIST, HeroSubClass.NONE, 1, 1, 0, 30000, "", false, false, false)
	startScene("five " .. screen)
	for _, g in current.members:toArray() do
		if g ~= nil and Class.isA(g, J.StyledButton) then
			tapButton("start sort", g)
			p("S start sort " .. SPDSettings.gamesInProgressSort())
		end
	end
	startScene("five recent " .. screen)
	for _, g in current.members:toArray() do
		if isSlot(g) then
			tapButton("start slot", g)
		end
	end

	game(6, HeroClass.CLERIC, HeroSubClass.NONE, 2, 1, 0, 100 * 30 * day, "", false, false, false)
	startScene("six " .. screen)
	SPDSettings.gamesInProgressSort("level")

	-- each slot's window, and what its buttons do; the erase is confirmed on the last
	local WndGameInProgress = J.WndGameInProgress
	for slot = 1, 6 do
		local wnd = Class.make(WndGameInProgress, slot)
		current:add(wnd)
		dump("wndgame " .. slot .. " " .. screen, wnd)
		local buttons = #redButtons(wnd)
		wnd:destroy()
		current:erase(wnd)
		-- each button on a window of its own: what a tap does is printed and the window closed
		for i = 1, buttons do
			local w = Class.make(WndGameInProgress, slot)
			current:add(w)
			local b = redButtons(w)[i]
			tapButton("wndgame " .. slot .. " " .. b:text(), b)
			p("S wndgame curSlot " .. GamesInProgress.curSlot)
		end
	end
	local last = Class.make(WndGameInProgress, 6)
	current:add(last)
	for _, g in last.members:toArray() do
		if g ~= nil and Class.isA(g, J.RedButton) and g:text() == J.Messages.get(WndGameInProgress, "erase") then
			tapCenter(g)
		end
	end
	local confirm
	for _, g in current.members:toArray() do
		if g ~= nil and Class.isA(g, J.WndOptions) then
			confirm = g
		end
	end
	dump("wndgame erase confirm " .. screen, confirm)
	input("wndgame erase yes", function()
		confirm:onSelect(0)
	end)
	p("S wndgame erased " .. bool(GamesInProgress.check(6) == nil))
	clearGames()
	J.Dungeon.customSeedText = ""
end

-- ---------------- HeroSelectScene ----------------

local function heroScene(label: string): any
	local hs = Class.make(J.HeroSelectScene)
	-- the background a picked hero's splash failed to load into (see splashImages)
	hs.setSelectedHero = function(scene: any, cl: any)
		J.HeroSelectScene.setSelectedHero(scene, cl)
		splashImages[scene.background] = true
	end
	show(hs)
	did("hero made " .. label)
	dump("hero " .. label, hs)
	return hs
end

-- a tap whose window stays open
local function tapKeep(button: any)
	tapCenter(button)
	clearSwitch()
end

local function heroSelect(screen: string)
	local SPDSettings, GamesInProgress, Badges, Dungeon = J.SPDSettings, J.GamesInProgress, J.Badges, J.Dungeon
	local HeroClass, PixelScene, Camera = J.HeroClass, J.PixelScene, J.Camera
	J.Game.realTime = NOW
	SPDSettings.lastDaily(0)
	SPDSettings.victoryNagged(true)
	GamesInProgress.selectedClass = nil

	-- a first run: the intro hides the options and the exit; only the warrior is unlocked
	SPDSettings.intro(true)
	local hs = heroScene("intro " .. screen)
	local btns = hs.heroBtns
	tapButton("hero mage locked", btns:get(1))
	tapButton("hero warrior", btns:get(0))
	p("S hero selected " .. tostring(GamesInProgress.selectedClass:name()))
	frames(hs, 1, J.Jm.f32(0.1))
	dump("hero warrior " .. screen, hs)
	tapButton("hero warrior again", btns:get(0))
	tapButton("hero info", hs.infoButton)
	-- in portrait the interface fades after 4 seconds, and a tap brings it back
	frames(hs, 6, 1)
	p("S hero fade " .. f(hs.uiAlpha))
	dump("hero faded " .. screen, hs.startBtn)
	tap(Camera.main, 2, 2)
	frames(hs, 2, J.Jm.f32(0.3))
	p("S hero unfade " .. f(hs.uiAlpha))
	if PixelScene.landscape() then
		tapButton("hero chevron", hs.btnFade)
		frames(hs, 3, 0.25)
		p("S hero chevron " .. f(hs.uiAlpha))
		tap(Camera.main, 2, 2)
		frames(hs, 3, 0.25)
		p("S hero chevron back " .. f(hs.uiAlpha))
	end
	tapButton("hero start", hs.startBtn)
	p("S hero seed " .. Dungeon.seed .. " " .. bool(Dungeon.daily))
	back("hero back intro")

	-- not the first run, two classes unlocked and a victory: the options pane and its buttons
	SPDSettings.intro(false)
	Badges.unlock(Badges.Badge.UNLOCK_MAGE)
	Badges.unlock(Badges.Badge.VICTORY)
	SPDSettings.customSeed("ABC-DEF-GHI")
	SPDSettings.challenges(5)
	GamesInProgress.selectedClass = HeroClass.MAGE
	hs = heroScene("options " .. screen)
	tapButton("hero options", hs.btnOptions)
	local pane = hs.optionsPane
	frames(hs, 1, J.Jm.f32(0.1))
	dump("hero options pane " .. screen, pane)
	local opts = pane.buttons
	for i = 0, opts:size() - 2 do
		tapButton("hero option " .. i, opts:get(i))
	end
	-- the daily window: start one
	SPDSettings.lastDaily(0)
	tapKeep(opts:get(1))
	local daily
	for _, g in hs.members:toArray() do
		if g ~= nil and Class.isA(g, J.WndOptions) then
			daily = g
		end
	end
	dump("hero daily " .. screen, daily)
	input("hero daily yes", function()
		daily:onSelect(0)
	end)
	p(
		"S hero daily "
			.. bool(Dungeon.daily)
			.. " "
			.. bool(Dungeon.dailyReplay)
			.. " "
			.. SPDSettings.lastDaily()
			.. " "
			.. Dungeon.seed
	)
	frames(hs, 1, J.Jm.f32(0.1))
	dump("hero daily button " .. screen, opts:get(1))
	-- the randomize window: confirm with the challenges randomized too
	tapKeep(opts:get(opts:size() - 1))
	local rnd
	for _, g in hs.members:toArray() do
		if g ~= nil and Class.of(g).__name == "WndRandomize" then
			rnd = g
		end
	end
	dump("hero randomize " .. screen, rnd)
	local checks = {}
	for _, g in rnd.members:toArray() do
		if g ~= nil and Class.isA(g, J.CheckBox) then
			table.insert(checks, g)
		end
	end
	tapCenter(checks[2])
	dump("hero randomize chals " .. screen, rnd)
	local confirm
	for _, g in rnd.members:toArray() do
		if g ~= nil and Class.isA(g, J.RedButton) then
			confirm = g
		end
	end
	tapButton("hero randomize confirm", confirm)
	p(
		"S hero randomized "
			.. GamesInProgress.selectedClass:name()
			.. " "
			.. bool(GamesInProgress.randomizedClass)
			.. " "
			.. SPDSettings.challenges()
	)
	dump("hero randomized " .. screen, hs)
	back("hero back")

	Badges.disown(Badges.Badge.UNLOCK_MAGE)
	Badges.disown(Badges.Badge.VICTORY)
	SPDSettings.customSeed("")
	SPDSettings.challenges(0)
	SPDSettings.intro(true)
	GamesInProgress.selectedClass = nil
	Dungeon.daily = false
	Dungeon.dailyReplay = false
end

-- ---------------- AmuletScene ----------------

-- with its text and without; the stars it sparkles over a few seconds; staying. Leaving is a win
-- (Dungeon.win with a hero and the rankings), which needs a finished run: not printed.
local function amulet(screen: string)
	local AmuletScene = J.AmuletScene
	AmuletScene.noText = false
	local as = show(Class.make(AmuletScene))
	dump("amulet " .. screen, as)
	frames(as, 8, 0.75)
	dump("amulet stars " .. screen, as)
	tapButton("amulet stay", as.btnStay)
	AmuletScene.noText = true
	as = show(Class.make(AmuletScene))
	dump("amulet notext " .. screen, as)
	back("amulet back")
	AmuletScene.noText = false
end

-- ---------------- Rankings, RankingsScene ----------------

local function record(
	cl: any,
	win: boolean,
	ascending: boolean,
	depth: number,
	level: number,
	cause: any,
	seed: string,
	daily: boolean,
	score: number,
	id: string
): any
	local r = Class.make(J.Rankings.Record)
	r.heroClass = cl
	r.win = win
	r.ascending = ascending
	r.depth = depth
	r.herolevel = level
	r.cause = cause
	r.customSeed = seed
	r.daily = daily
	r.score = score
	r.armorTier = 1
	r.gameID = id
	r.date = "2026-12-01"
	r.version = "v4.0.3"
	return r
end

local function rankingsState(count: number, total: number, won: number, last: number, daily: boolean)
	local R = J.Rankings.INSTANCE
	local classes = J.HeroClass.values()
	local causes = { [0] = J.Rat, [1] = J.Hunger, [2] = nil, [3] = J.Snake }
	R.records = Class.make(J.ArrayList)
	for i = 0, count - 1 do
		R.records:add(
			record(
				classes[i % classes.length],
				i % 5 == 0,
				i % 10 == 5,
				if i == 3 then 0 else 1 + i * 2,
				if i == 4 then 0 else 3 + i,
				causes[i % 4],
				if i % 7 == 2 then "ABC-DEF-GHI" else "",
				i % 6 == 1,
				5000 - i * 300,
				"id" .. i
			)
		)
	end
	R.totalNumber = total
	R.wonNumber = won
	R.lastRecord = last
	R.latestDaily = if daily
		then record(J.HeroClass.MAGE, false, false, 3, 4, J.Rat, "2026-12-01", true, 900, "daily")
		else nil
end

local function rankingsScene(label: string)
	musicPlaying()
	local rs = show(Class.make(J.RankingsScene))
	did("rankings made " .. label)
	dump("rankings " .. label, rs)
end

local function rankings(screen: string)
	local R = J.Rankings.INSTANCE
	rankingsState(0, 0, 0, 0, false)
	rankingsScene("none " .. screen)
	back("rankings back")

	rankingsState(4, 4, 1, 2, false)
	rankingsScene("four " .. screen)
	rankingsState(11, 23, 5, 7, true)
	rankingsScene("full " .. screen)
	-- WndRanking loads the record's game (Generator.fullReset draws from the generator): the windows
	-- of another package are opened under a generator of their own, so the scene's draws stay
	-- comparable whatever the window does
	J.Random.pushGenerator(77)
	local row = false
	for _, g in current.members:toArray() do
		if g ~= nil and Class.isA(g, J.IconButton) and not Class.isA(g, J.ExitButton) then
			tapButton("rankings dailies", g)
		end
		if g ~= nil and Class.isA(g, J.RankingsScene.Record) and not row then
			tapButton("rankings row", g)
			row = true
		end
	end
	J.Random.popGenerator()
	-- the scene clears the daily flag when it is left, so a daily opens WndDailies only on arrival
	J.Dungeon.daily = true
	rankingsScene("daily " .. screen)
	p("S rankings daily after " .. bool(J.Dungeon.daily))

	-- the table saved and read back
	R:save()
	R:unload()
	p("S rankings unloaded " .. bool(R.records == nil) .. " " .. R.totalNumber)
	R:load()
	local line = "S rankings loaded "
		.. R.records:size()
		.. " "
		.. R.lastRecord
		.. " "
		.. R.totalNumber
		.. " "
		.. R.wonNumber
		.. " "
		.. bool(R.latestDaily ~= nil)
	for _, r in R.records do
		line ..= " | " .. r.heroClass:name() .. " " .. bool(r.win) .. " " .. r.depth .. " " .. r.herolevel .. " " .. r.score .. " " .. r.customSeed .. " " .. bool(
			r.daily
		) .. " " .. r:desc()
	end
	p(line)
	R:unload()
	R.dailyScoreHistory:clear()
end

-- Rankings.calculateScore for a run of this version and one from before v1.3.0
local function scores()
	local Statistics, Dungeon = J.Statistics, J.Dungeon
	Statistics.reset()
	local hero = Class.make(J.Hero)
	hero.lvl = 6
	Dungeon.hero = hero
	Statistics.deepestFloor = 5
	Statistics.goldCollected = 420
	Statistics.floorsExplored:put(1, 0.75)
	Statistics.floorsExplored:put(2, 1)
	Statistics.floorsExplored:put(3, J.Jm.f32(0.333))
	Statistics.bossScores[0] = 1000
	Statistics.questScores[1] = 500
	Dungeon.challenges = 3
	for _, v in { 932, 600 } do
		for _, w in { false, true } do
			Dungeon.initialVersion = v
			Statistics.gameWon = w
			Statistics.ascended = w
			Statistics.heldItemValue = 0
			local s = J.Rankings.INSTANCE:calculateScore()
			p(table.concat({
				"S score",
				v,
				bool(w),
				s,
				Statistics.progressScore,
				Statistics.treasureScore,
				Statistics.exploreScore,
				Statistics.totalBossScore,
				Statistics.totalQuestScore,
				f(Statistics.winMultiplier),
				f(Statistics.chalMultiplier),
			}, " "))
		end
	end
	Dungeon.hero = nil
	Dungeon.challenges = 0
	Statistics.reset()
end

-- ---------------- NewsScene ----------------

local DAY_MS = 24 * 60 * 60000

local function article(i: number, icon: string?): any
	local a = Class.make(J.NewsArticle)
	a.title = "Article number " .. i .. (if i % 2 == 0 then " with a longer title" else "")
	a.summary = "The summary of article " .. i .. "."
	a.URL = "https://example.com/" .. i
	-- noon UTC, the same day in any time zone near it
	a.date = 20500 * DAY_MS + 12 * 60 * 60000 - i * 3 * DAY_MS
	a.icon = icon
	return a
end

-- a news service that finds its articles at once
local function newsService(count: number)
	local list = Class.make(J.ArrayList)
	local icons = { "ICON: NEWS", "ITEM: 12", "interfaces/icons.png, 0, 0, 16, 16", false, "ICON: BOGUS" }
	for i = 0, count - 1 do
		local icon = icons[i % #icons + 1]
		list:add(article(i, if icon == false then nil else icon :: string))
	end
	local News = J.News
	News.service = {
		checkForArticles = function(_s: any, _useMetered: boolean, _forceHTTPS: boolean, callback: any)
			callback:onArticlesFound(Class.make(J.ArrayList, list))
		end,
	}
	News.clearArticles()
	News.checkForNews()
end

local function newsScene(label: string): any
	local ns = show(Class.make(J.NewsScene))
	dump("news " .. label, ns)
	return ns
end

local function news(screen: string)
	local SPDSettings, News = J.SPDSettings, J.News
	SPDSettings.WiFi(false)
	SPDSettings.news(true)
	newsScene("offline " .. screen)
	back("news back")
	SPDSettings.news(false)
	local ns = newsScene("disabled " .. screen)
	for _, g in ns.members:toArray() do
		if g ~= nil and Class.of(g).__name == "NewsInfo" then
			for _, m in g.members:toArray() do
				if m ~= nil and Class.isA(m, J.RedButton) then
					tapButton("news enable", m)
				end
			end
		end
	end
	p("S news " .. bool(SPDSettings.news()))

	for _, count in { 3, 9 } do
		newsService(count)
		SPDSettings.newsLastRead(20500 * DAY_MS - 4 * DAY_MS)
		ns = newsScene("articles " .. count .. " " .. screen)
		for _, g in ns.members:toArray() do
			if g ~= nil and Class.of(g).__name == "ArticleButton" then
				tapButton("news article", g)
				p("S news read " .. SPDSettings.newsLastRead())
			end
		end
	end
	News.service = nil
	News.clearArticles()
	SPDSettings.newsLastRead(0)
	SPDSettings.news(true)
end

-- ---------------- ChangesScene ----------------

local function changes(screen: string)
	local ChangesScene = J.ChangesScene
	local all = J.Game.width == 640 or J.Game.width == 1280
	for sel = 0, 8 do
		if sel > 0 and not all then
			break
		end
		ChangesScene.changesSelected = sel
		musicPlaying()
		local cs = show(Class.make(ChangesScene))
		dump("changes " .. sel .. " " .. screen, cs)
		if sel == 0 or sel == 8 then
			-- a change with one message and one with several, as a tap on the list reaches them
			local list
			for _, g in cs.members:toArray() do
				if g ~= nil and Class.isA(g, J.ScrollPane) and cs.rightScroll ~= g then
					list = g
				end
			end
			local clicked = 0
			for _, info in list:content().members:toArray() do
				if info == nil or not Class.isA(info, J.ChangeInfo) then
					continue
				end
				for _, b in info.members:toArray() do
					if b ~= nil and Class.isA(b, J.ChangeButton) and clicked < 2 then
						input("changes click " .. clicked, function()
							list:onClick(b:centerX(), b:centerY())
						end)
						clicked += 1
						if cs.rightScroll ~= nil then
							dump("changes right " .. clicked .. " " .. screen, cs.rightScroll)
						end
					end
				end
			end
		end
		for _, g in cs.members:toArray() do
			if g ~= nil and Class.isA(g, J.StyledButton) then
				tapButton("changes select " .. g:text(), g)
				p("S changes " .. ChangesScene.changesSelected)
				ChangesScene.changesSelected = sel
			end
		end
	end
	back("changes back")
	ChangesScene.changesSelected = 0
end

-- ---------------- JournalScene ----------------

-- The tab in the panel is WndJournal's (the windows package), which the oracle takes out of the
-- scene and prints by its class. While WndJournal is not ported the port makes no tab; the line
-- printed here is the tab JournalScene's own table names for the tab last picked.
local function journalScene(label: string, idx: number): any
	local js = show(Class.make(J.JournalScene))
	if J.has("WndJournal") then
		for _, g in js.members:toArray() do
			if g ~= nil and string.find(Class.of(g).__fullName, "WndJournal$", 1, true) then
				p("S journal tab " .. Class.of(g).__name)
				js:remove(g)
				g:destroy()
			end
		end
	else
		p("S journal tab " .. J.JournalScene.TABS[idx][1])
	end
	dump("journal " .. label, js)
	return js
end

-- under a generator of its own: WndJournal's tabs (another package's) draw from it
local function journal(screen: string)
	J.Random.pushGenerator(78)
	local js = journalScene("0 " .. screen, 0)
	for i = 1, 4 do
		local idx = i % 4
		local tabs = {}
		for _, g in js.members:toArray() do
			if g ~= nil and Class.isA(g, J.StyledButton) then
				table.insert(tabs, g)
			end
		end
		-- addToBack: the last tab button made is first
		tapButton("journal tab " .. idx, tabs[4 - idx])
		js = journalScene(idx .. " " .. screen, idx)
	end
	back("journal back")
	J.Random.popGenerator()
end

-- ---------------- the run (MenuScenesCases.run) ----------------

-- ---------------- services, clocks and the rankings' order ----------------

-- What the screens above never reach (MenuScenesCases.extras): the title's news and update buttons
-- with a service that answers, the daily button under a clock of 2026 (its countdown and every
-- window it opens), and the rankings' order and table trim as Rankings.submit makes them.

local HOUR_MS = 60 * 60000

local function lastWindow(g: any): any
	local w
	for _, m in g.members:toArray() do
		if m ~= nil and (Class.isA(m, J.Window) or fakeSet[Class.of(m)]) then
			w = m
		end
	end
	return w
end

-- a title screen after one frame, its buttons' colour taken at timeTotal 0.3
local function titleScene(): any
	musicPlaying()
	local ts = show(Class.make(J.TitleScene))
	J.Game.timeTotal = J.Jm.f32(0.3)
	frames(ts, 1, J.Jm.f32(0.1))
	return ts
end

-- NewsButton: the newest article's date taken as read on a first start; the unread articles
-- (Date.after, strict) counted, at most 9, and the button's pulsing colour
local function titleNews()
	local SPDSettings, News = J.SPDSettings, J.News
	newsService(12)
	SPDSettings.newsLastRead(0)
	local ts = titleScene()
	p("S title news read " .. SPDSettings.newsLastRead())
	dump("title news first", ts.btnNews)
	frames(ts, 1, J.Jm.f32(0.1))
	dump("title news none", ts.btnNews)
	SPDSettings.newsLastRead(article(2, nil).date)
	ts = titleScene()
	dump("title news two", ts.btnNews)
	SPDSettings.newsLastRead(20500 * DAY_MS - 40 * DAY_MS)
	ts = titleScene()
	dump("title news nine", ts.btnNews)
	tapButton("title news unread", ts.btnNews)
	News.service = nil
	News.clearArticles()
	SPDSettings.newsLastRead(0)
end

-- an update service that finds this update at once
local function updateService(version: string?, desc: string?)
	local d = Class.make(J.AvailableUpdateData)
	d.versionName = version
	d.versionCode = 940
	d.desc = desc
	d.URL = "https://example.com/update"
	J.Updates.service = {
		supportsUpdatePrompts = function(_s: any): boolean
			return true
		end,
		supportsBetaChannel = function(_s: any): boolean
			return false
		end,
		checkForUpdate = function(_s: any, useMetered: boolean, includeBetas: boolean, callback: any)
			p("S update check " .. bool(useMetered) .. " " .. bool(includeBetas))
			callback:onUpdateAvailable(d)
		end,
		initializeUpdate = function(_s: any, u: any)
			p("S update launch " .. (if u.versionName == nil then "null" else u.versionName) .. " " .. u.URL)
		end,
		supportsReviews = function(_s: any): boolean
			return false
		end,
	}
	J.Updates.clearUpdate()
end

-- ChangesButton: "Update" and its pulsing colour, and the window's two choices, for an update with
-- a version and a description and one with neither
local function titleUpdate()
	local ChangesScene = J.ChangesScene
	local variants = { { "v4.1.0", "Fixes and a new boss." }, { nil, nil } }
	for v = 0, 1 do
		updateService(variants[v + 1][1], variants[v + 1][2])
		for choice = 0, 1 do
			local ts = titleScene()
			local btn = ts.btnChanges
			if choice == 0 then
				dump("title update " .. v, btn)
			end
			tapKeep(btn)
			local w = lastWindow(ts)
			if choice == 0 then
				dump("title update window " .. v, w)
			end
			ChangesScene.changesSelected = 3
			input("title update " .. v .. " choice " .. choice, function()
				w:onSelect(choice)
			end)
			p("S title update changes " .. ChangesScene.changesSelected)
		end
	end
	J.Updates.service = nil
	J.Updates.clearUpdate()
	ChangesScene.changesSelected = 0
end

-- 2026-05-27 05:00 UTC: after the earliest daily of v4.0 (Apr 01 2026, day 20,544)
local T = 20600 * DAY_MS + 5 * HOUR_MS

-- the daily button under T with this last daily: its text (and again half a second and two and a
-- half seconds on, as its update runs once a second), the window a tap opens and its "yes"
local function dailyCase(label: string, lastDaily: number)
	local Game, SPDSettings, Dungeon = J.Game, J.SPDSettings, J.Dungeon
	Game.realTime = T
	SPDSettings.lastDaily(lastDaily)
	local hs = Class.make(J.HeroSelectScene)
	hs.setSelectedHero = function(scene: any, cl: any)
		J.HeroSelectScene.setSelectedHero(scene, cl)
		splashImages[scene.background] = true
	end
	show(hs)
	did("daily made " .. label)
	tapKeep(hs.btnOptions)
	frames(hs, 1, J.Jm.f32(0.1))
	local db = hs.optionsPane.buttons:get(1)
	dump("daily button " .. label, db)
	Game.realTime = T + 500
	frames(hs, 1, J.Jm.f32(0.1))
	p("S daily text " .. label .. " " .. db:text())
	Game.realTime = T + 2500
	frames(hs, 1, J.Jm.f32(0.1))
	p("S daily text " .. label .. " " .. db:text())
	tapKeep(db)
	local w = lastWindow(hs)
	dump("daily window " .. label, w)
	if Class.isA(w, J.WndOptions) then
		input("daily yes " .. label, function()
			w:onSelect(0)
		end)
	else
		did("daily tap " .. label)
	end
	p(
		"S daily "
			.. label
			.. " "
			.. bool(Dungeon.daily)
			.. " "
			.. bool(Dungeon.dailyReplay)
			.. " "
			.. SPDSettings.lastDaily()
			.. " "
			.. Dungeon.seed
	)
	Dungeon.daily = false
	Dungeon.dailyReplay = false
end

-- never played; played today (19 hours left); a last daily 6 hours on (25 hours left, which
-- HH:mm:ss shows as 01:00:00); two days on (more than 30 hours); a daily in progress
local function daily()
	local SPDSettings, Badges, GamesInProgress, HeroClass = J.SPDSettings, J.Badges, J.GamesInProgress, J.HeroClass
	-- the last screen's daily set the seed text to its date, and Badges.unlock skips seeded runs
	J.Dungeon.customSeedText = ""
	SPDSettings.intro(false)
	SPDSettings.victoryNagged(true)
	Badges.unlock(Badges.Badge.VICTORY)
	GamesInProgress.selectedClass = HeroClass.WARRIOR
	clearGames()
	dailyCase("fresh", 0)
	dailyCase("played", 20600 * DAY_MS)
	dailyCase("tomorrow", 20600 * DAY_MS + 6 * HOUR_MS)
	dailyCase("later", 20602 * DAY_MS)
	game(1, HeroClass.WARRIOR, J.HeroSubClass.NONE, 3, 2, 0, 90000, "", true, false, false)
	dailyCase("existing", 0)
	clearGames()
	Badges.disown(Badges.Badge.VICTORY)
	SPDSettings.intro(true)
	SPDSettings.lastDaily(0)
	GamesInProgress.selectedClass = nil
	J.Game.realTime = NOW
end

-- Rankings.scoreComparator: custom seeds after the rest, higher scores first, equal scores by the
-- ids' String.hashCode (an int subtraction that overflows: "polygenelubricants" hashes to
-- Integer.MIN_VALUE). Every pair compared, and the list sorted.
local function order()
	local ids = {
		"0f8fad5b-d9cb-469f-a165-70867728950e",
		"7c9e6679-7425-40de-944b-e07fc1f90ae7",
		"f47ac10b-58cc-4372-a567-0e02b2c3d479",
		"polygenelubricants",
		"6ba7b810-9dad-11d1-80b4-00c04fd430c8",
		"e02fa0e4-01ad-090a-c130-0d05a0008ba0",
		"zz",
	}
	local scoreOf = { 500, 500, 900, 500, 100, 700, 100 }
	local seeds = { "", "", "SEED", "", "SEED", "", "OTHER" }
	local Rankings = J.Rankings
	local list = Class.make(J.ArrayList)
	for i = 1, #ids do
		list:add(record(J.HeroClass.WARRIOR, false, false, 1, 1, nil, seeds[i], false, scoreOf[i], ids[i]))
	end
	local line = { "S rankings compare" }
	for _, a in list do
		for _, b in list do
			table.insert(line, tostring(Rankings.scoreComparator(a, b)))
		end
	end
	p(table.concat(line, " "))
	J.Collections.sort(list, Rankings.scoreComparator)
	line = { "S rankings sorted" }
	for _, r in list do
		table.insert(line, r.gameID)
	end
	p(table.concat(line, " "))
end

-- one Rankings.submit of a lost run over this table: the table's scores are the run's score plus
-- these offsets, with a custom seed where given. The run's record (its id is a random UUID) is
-- printed as "new", with its date.
local function submitCase(label: string, base: number, offsets: { number }, tableSeeds: { string }, seed: string)
	local R = J.Rankings.INSTANCE
	local classes = J.HeroClass.values()
	R.records = Class.make(J.ArrayList)
	for i = 0, #offsets - 1 do
		R.records:add(
			record(
				classes[i % classes.length],
				false,
				false,
				2,
				3,
				J.Rat,
				tableSeeds[i + 1],
				false,
				base + offsets[i + 1],
				"id" .. i
			)
		)
	end
	R.totalNumber = 3
	R.wonNumber = 0
	R.lastRecord = 0
	J.Dungeon.customSeedText = seed
	R:submit(false, J.Rat)
	local line = "S submit " .. label .. " " .. R.lastRecord .. " " .. R.records:size() .. " " .. R.totalNumber
	line ..= " " .. R.wonNumber
	for _, r in R.records do
		line ..= " | "
		if string.sub(r.gameID, 1, 2) == "id" then
			line ..= r.gameID .. " " .. r.score .. " " .. r.customSeed
		else
			line ..= table.concat({
				"new",
				r.score,
				r.customSeed,
				r.date,
				r.version,
				bool(r.win),
				r.heroClass:name(),
				r.depth,
				r.herolevel,
				Class.simpleName(r.cause),
			}, " ")
		end
	end
	p(line)
	J.Dungeon.customSeedText = ""
end

-- Rankings.submit's sort and trim to TABLE_SIZE (11): a run that ranks last on a full table (the
-- one above it goes), one in the middle (the last goes, here a custom-seeded run sorted after the
-- rest), a custom-seeded run (after every other, not counted), and a short table. The game's data
-- is saved with the record, so the item handlers and the hero's talents are made first.
local function submits()
	local Statistics, Dungeon = J.Statistics, J.Dungeon
	Statistics.reset()
	J.Potion.initColors()
	J.Scroll.initLabels()
	J.Ring.initGems()
	local hero = Class.make(J.Hero)
	hero.heroClass = J.HeroClass.WARRIOR
	J.Talent.initClassTalents(hero)
	hero.lvl = 4
	Dungeon.hero = hero
	Dungeon.depth = 3
	Dungeon.challenges = 0
	Dungeon.initialVersion = 932
	Dungeon.daily = false
	Dungeon.dailyReplay = false
	Statistics.deepestFloor = 3
	Statistics.goldCollected = 250
	-- noon UTC, the same date in any time zone near it
	J.Game.realTime = 20600 * DAY_MS + 12 * HOUR_MS
	local base = J.Rankings.INSTANCE:calculateScore()
	p("S submit base " .. base)
	local none, above, middle, below = {}, {}, {}, {}
	for i = 0, 10 do
		none[i + 1] = ""
		above[i + 1] = 100 * (11 - i)
		middle[i + 1] = 550 - 100 * i
		below[i + 1] = -100 * (i + 1)
	end
	local oneSeeded = table.clone(none)
	oneSeeded[4] = "ABC"
	submitCase("last", base, above, none, "")
	submitCase("middle", base, middle, oneSeeded, "")
	submitCase("seeded", base, below, none, "XYZ")
	submitCase("short", base, { 200, -200, -300 }, { "", "", "" }, "")
	J.Rankings.INSTANCE:unload()
	Dungeon.hero = nil
	Statistics.reset()
	J.Game.realTime = NOW
end

local function extras()
	local Game, SPDSettings, Random = J.Game, J.SPDSettings, J.Random
	Game.width = 360
	Game.height = 640
	Game.density = 1
	SPDSettings.interfaceSize(0)
	SPDSettings.scale(0)
	Random.pushGenerator(4343)
	titleNews()
	titleUpdate()
	daily()
	order()
	submits()
	p("R " .. Random.Int(1000000))
	Random.popGenerator()
end

local SCREENS = {
	{ 360, 640, 1, 0 },
	{ 640, 360, 1, 0 },
	{ 1280, 720, 1, 0 },
	{ 1920, 1080, 1, 0 },
	{ 1920, 1080, 1, 2 },
}

-- the state both runs start from: the oracle's platform, version, settings and fake windows
local function setUp()
	local Game, SPDSettings = J.Game, J.SPDSettings
	-- the splash JPGs are not baked, so every hero picked reports the original's failed load; the
	-- reports are counted here instead of printed
	Game.reportException = function(_tr: any)
		reported += 1
	end
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	-- DeviceCompat asks the platform; this one does not answer, so it is a desktop, as the oracle's
	Game.platform = Class.make(J.PlatformSupport)
	-- the oracle's platform (tools/fonts/BakePlatform.java) says it is on an unmetered network
	Game.platform.connectedToUnmeteredNetwork = function(_p: any): boolean
		return true
	end
	Game.version = "4.0.3"
	Game.versionCode = 932
	-- Game.instance made without its constructor, as the oracle's
	Game.instance = setmetatable({ _scene = nil, requestedReset = false }, J.ShatteredPixelDungeon)
	J.KeyBindings.setAllBindings(J.SPDAction.getDefaults())

	installFakes()
	SPDSettings.intro(true)
	SPDSettings.news(true)
	SPDSettings.updates(true)
	SPDSettings.victoryNagged(false)
	SPDSettings.challenges(0)
	SPDSettings.customSeed("")
end

local function run()
	local Game, SPDSettings, Random = J.Game, J.SPDSettings, J.Random
	-- the original, with none of this game's own changes: they are checked one by one after
	-- (docs/PORTING.md section 9, "This game's own name")
	J.Rebrand.ON = false
	setUp()
	for _, s in SCREENS do
		Game.width = s[1]
		Game.height = s[2]
		Game.density = s[3]
		SPDSettings.interfaceSize(s[4])
		SPDSettings.scale(0)
		local screen = s[1] .. "x" .. s[2] .. "i" .. s[4]
		Random.pushGenerator(4242)
		title(screen)
		welcome(screen)
		about(screen)
		supporter(screen)
		start(screen)
		heroSelect(screen)
		amulet(screen)
		rankings(screen)
		news(screen)
		changes(screen)
		journal(screen)
		p("R " .. Random.Int(1000000))
		Random.popGenerator()
	end
	scores()
	extras()
	if current ~= nil then
		current:destroy()
	end
	removeFakes()
	J.Rebrand.ON = true
end

-- ---------------- this game's own name (docs/PORTING.md section 9) ----------------

-- Rebrand.ON's differences in the menu scenes, stated one by one. Each scene is made with it off
-- (the original's, as the run above proves line by line) and on, from the same seed and state, and
-- the second dump must be the first with exactly these changes. The title background
-- (TitleBackground, whose static layers carry over from scene to scene) is left out here: the run
-- above checks it, and nothing in it changes.

local function fail(msg: string)
	error(msg, 2)
end

local function capture(fn: () -> ()): { string }
	local saved = got
	got = {}
	fn()
	local out = got
	got = saved
	return out
end

local function depthOf(line: string): number
	return #(string.match(line, "^%.*") :: string)
end

-- the index of the last line of the subtree that starts at lines[i]
local function subtreeEnd(lines: { string }, i: number): number
	local d = depthOf(lines[i])
	local j = i + 1
	while j <= #lines and depthOf(lines[j]) > d do
		j += 1
	end
	return j - 1
end

local function nameOf(line: string): string
	return string.match(line, "^%.*(%S+)") :: string
end

-- a dump line's numbers: x, y, width, height of a Component or a Visual
local function rectOf(line: string): (number, number, number, number)
	local w = words((string.match(line, "^(.-) | ") or line) :: string)
	return tonumber(w[3]) :: number, tonumber(w[4]) :: number, tonumber(w[5]) :: number, tonumber(w[6]) :: number
end

-- the line with its y (and, given, its height) moved
local function moved(line: string, dy: number, dh: number?): string
	local head, text = string.match(line, "^(.-)( | .*)$")
	head = head or line
	local w = words(head :: string)
	if w[2] == "C" or w[2] == "V" then
		w[4] = f((tonumber(w[4]) :: number) + dy)
		if dh then
			w[6] = f((tonumber(w[6]) :: number) + dh)
		end
	end
	return table.concat(w, " ") .. (text or "")
end

-- the words of a text as the dump shows them: highlighting marks gone, one space between words
local function wordsOf(s: string): string
	return table.concat(words((string.gsub(s, "_", ""))), " ")
end

local function textOf(lines: { string }, i: number, j: number): string
	local out = {}
	for k = i, j do
		local t = string.match(lines[k], " | (.*)$")
		if t ~= nil then
			table.insert(out, t)
		end
	end
	return wordsOf(table.concat(out, " "))
end

local function sameLines(what: string, want: { string }, have: { string })
	for i = 1, math.max(#want, #have) do
		if want[i] == nil or have[i] == nil or not sameLine(want[i], have[i]) then
			fail(`{what}, line {i}:\n  want {want[i]}\n  got  {have[i]}`)
		end
	end
end

-- the scene's members (depth-1 subtrees) as { name, lines }, the background left out
local function members(lines: { string }): { { any } }
	local out = {}
	local i = 2
	while i <= #lines do
		local j = subtreeEnd(lines, i)
		local name = nameOf(lines[i])
		if name ~= "TitleBackground" then
			table.insert(out, { name, table.move(lines, i, j, 1, {}) })
		end
		i = j + 1
	end
	return out
end

-- a text with every text of Rebrand.TEXTS in place of the original's
local function rebranded(s: string): string
	local Rebrand, Messages = J.Rebrand, J.Messages
	for k, text in Rebrand.TEXTS do
		Rebrand.ON = false
		local original = wordsOf(Messages.get(k))
		Rebrand.ON = true
		local i, j = string.find(s, original, 1, true)
		if i ~= nil then
			s = string.sub(s, 1, i - 1) .. wordsOf(text) .. string.sub(s, (j :: number) + 1)
		end
	end
	return s
end

-- the scene made by `make` with the rebrand off and on: both dumps, and what `after` printed
local function offAndOn(make: () -> any, after: ((any) -> ())?): ({ string }, { string }, { string })
	local dumps, outs = {}, {}
	for i, on in { false, true } do
		J.Rebrand.ON = on
		J.Game.version = if on then J.Rebrand.VERSION else "4.0.3"
		J.Random.pushGenerator(4242)
		musicPlaying()
		local scene = make()
		dumps[i] = capture(function()
			dumpTree(scene, 0)
		end)
		outs[i] = capture(function()
			if after then
				after(scene)
			end
		end)
		J.Random.popGenerator()
	end
	J.Rebrand.ON = true
	return dumps[1], dumps[2], outs[2]
end

-- The title logo comes from this game's sheet: the scene's two banner images (the title and its
-- glow) show the four title rects of BannerSprites for the screen's orientation, and every pixel
-- under them, as the port decodes the baked interfaces/banners.png, is the pixel of
-- assets/overrides/interfaces/banners.png (made by tools/art/logo/make.py).
local logoSheet: any = nil
local function logoFromNewSheet(what: string, scene: any)
	if logoSheet == nil then
		local Png = L.shared("Gfx/Png")
		logoSheet = Png.decode(buffer.fromstring(fs.readFile("assets/overrides/interfaces/banners.png")))
	end
	local tex = J.TextureCache.get(J.Assets.Interfaces.BANNERS)
	local bmp = tex._bitmap
	if bmp.width ~= logoSheet.w or bmp.height ~= logoSheet.h then
		fail(`{what}: the banner sheet is {bmp.width}x{bmp.height}, the new one {logoSheet.w}x{logoSheet.h}`)
	end
	local want = if J.PixelScene.landscape()
		then { "0 100 240 157", "240 100 480 157" }
		else { "0 0 139 100", "139 0 278 100" }
	local seen = {}
	for _, g in scene.members:toArray() do
		if g ~= nil and Class.of(g) == J.Image and g._texture == tex then
			local fr = g._frame
			local x0, y0 = math.round(fr.left * tex.width), math.round(fr.top * tex.height)
			local x1, y1 = math.round(fr.right * tex.width), math.round(fr.bottom * tex.height)
			table.insert(seen, `{x0} {y0} {x1} {y1}`)
			for y = y0, y1 - 1 do
				for x = x0, x1 - 1 do
					local o = (y * bmp.width + x) * 4
					if buffer.readu32(bmp.pixels, o) ~= buffer.readu32(logoSheet.buf, o) then
						fail(`{what}: the logo's pixel {x},{y} is not the new sheet's`)
					end
				end
			end
		end
	end
	table.sort(seen)
	sameLines(`{what}: the logo's rects`, want, seen)
end

local TITLE_BUTTONS = {
	"btnPlay",
	"btnSupport",
	"btnRankings",
	"btnJournal",
	"btnNews",
	"btnChanges",
	"btnSettings",
	"btnAbout",
}

-- the rows the title's buttons close up into without the supporter and news buttons
local TITLE_ROWS = {
	land = { { "btnPlay" }, { "btnRankings", "btnJournal" }, { "btnSettings", "btnChanges", "btnAbout" } },
	port = { { "btnPlay" }, { "btnRankings", "btnJournal" }, { "btnChanges" }, { "btnSettings", "btnAbout" } },
}

-- TitleScene: the supporter and news buttons are not added and the other buttons close up the rows
-- they leave (TITLE_ROWS): the rows start where the original's do, one original gap apart, each
-- spans the width of the original's button area with the original's 2 pixels between buttons, and
-- nothing overlaps or leaves the screen. The version label reads this game's version, right-aligned
-- as the original's; the logo comes from the new sheet; every other member is the original's.
local function rebrandTitle(screen: string)
	local rects = {}
	local off, on = offAndOn(function()
		return show(Class.make(J.TitleScene))
	end, function(ts: any)
		local r = {}
		for _, name in TITLE_BUTTONS do
			local b = ts[name]
			r[name] = { l = b:left(), t = b:top(), r = b:right(), b = b:bottom(), added = b.parent == ts }
		end
		local fade = ts.btnFade
		r.btnFade = { l = fade:left(), t = fade:top(), r = fade:right(), b = fade:bottom(), added = true }
		rects[J.Rebrand.ON] = r
		if J.Rebrand.ON then
			logoFromNewSheet(`title {screen}`, ts)
		end
	end)
	local o, n = rects[false], rects[true]
	local land = J.PixelScene.landscape()
	local isButton = { StyledButton = true, ChangesButton = true, SettingsButton = true }
	local want, have = members(off), members(on)
	local kept = {}
	for _, m in want do
		if m[1] ~= "SupportButton" and m[1] ~= "NewsButton" then
			table.insert(kept, m)
		end
	end
	if #kept ~= #want - 2 or #have ~= #kept or n.btnSupport.added or n.btnNews.added then
		fail(`title {screen}: {#have} members, want the original's {#want} less two`)
	end
	for i, m in kept do
		local h = have[i]
		if m[1] ~= h[1] then
			fail(`title {screen}: member {i} is {h[1]}, the original's {m[1]}`)
		elseif m[1] == "BitmapText" then
			local x0, y0, w0 = rectOf(m[2][1])
			local x1, y1, w1 = rectOf(h[2][1])
			local text = string.match(h[2][1], " | (.*)$")
			if text ~= "v" .. J.Rebrand.VERSION or math.abs((x0 + w0) - (x1 + w1)) > 1e-3 or y0 ~= y1 then
				fail(`title {screen}: version label {h[2][1]}`)
			end
		elseif not isButton[m[1]] then
			sameLines(`title {screen} {m[1]}`, m[2], h[2])
		end
	end

	local function near(a: number, b: number): boolean
		return math.abs(a - b) < 1e-3
	end
	local function say(name: string, r: any): string
		return `title {screen}: {name} at {r.l},{r.t} to {r.r},{r.b}`
	end
	-- the original's gap between rows and its button area
	local gap = (if land then o.btnRankings.t else o.btnSupport.t) - o.btnPlay.b
	local areaRight = if land then o.btnSupport.r else o.btnPlay.r
	local top = o.btnPlay.t
	for _, row in TITLE_ROWS[if land then "land" else "port"] do
		local left = o.btnPlay.l
		local width = n[row[1]].r - n[row[1]].l
		for _, name in row do
			local r = n[name]
			if not near(r.t, top) or not near(r.b - r.t, 20) or not near(r.l, left) or not near(r.r - r.l, width) then
				fail(say(name, r) .. `, want {left},{top}, {width} wide, 20 high`)
			end
			left = r.r + 2
		end
		-- the row fills the area: the original's thirds end a pixel past it, as the original's do
		local right = left - 2
		if right < areaRight - 1e-3 or right > areaRight + 1 + 1e-3 then
			fail(`title {screen}: the row of {row[1]} ends at {right}, the area at {areaRight}`)
		end
		top += 20 + gap
	end
	local cam = J.Camera.main
	local shown = { "btnPlay", "btnRankings", "btnJournal", "btnChanges", "btnSettings", "btnAbout", "btnFade" }
	for i, a in shown do
		local r = n[a]
		if r.l < 0 or r.t < 0 or r.r > cam.width + 1e-3 or r.b > cam.height + 1e-3 then
			fail(say(a, r) .. `, off the {cam.width}x{cam.height} screen`)
		end
		for j = i + 1, #shown do
			local s = n[shown[j]]
			if math.min(r.r, s.r) - math.max(r.l, s.l) > 1e-3 and math.min(r.b, s.b) - math.max(r.t, s.t) > 1e-3 then
				fail(say(a, r) .. ` overlaps {shown[j]}`)
			end
		end
	end
end

-- WelcomeScene: the message is the original's with Rebrand.TEXTS in place, centred where the
-- original's is; the logo comes from the new sheet; everything else is the original's
local function rebrandWelcome(screen: string)
	local SPDSettings = J.SPDSettings
	for _, previous in { 0, 850, 911, 999 } do
		local off, on = offAndOn(function()
			SPDSettings.version(previous)
			SPDSettings.intro(previous == 0)
			return show(Class.make(J.WelcomeScene))
		end, function(ws: any)
			if J.Rebrand.ON then
				logoFromNewSheet(`welcome {previous} {screen}`, ws)
			end
		end)
		local want, have = members(off), members(on)
		if #want ~= #have then
			fail(`welcome {previous} {screen}: {#have} members, the original {#want}`)
		end
		for i, m in want do
			local h = have[i]
			if m[1] == "RenderedTextBlock" then
				local t0, t1 = textOf(m[2], 1, #m[2]), textOf(h[2], 1, #h[2])
				if t1 ~= rebranded(t0) or (previous ~= 0) == (t0 == t1) then
					fail(`welcome {previous} {screen}: "{t1}" from "{t0}"`)
				end
				local x0, y0, w0, h0 = rectOf(m[2][1])
				local x1, y1, w1, h1 = rectOf(h[2][1])
				if math.abs((x0 + w0 / 2) - (x1 + w1 / 2)) > 0.5 or math.abs((y0 + h0 / 2) - (y1 + h1 / 2)) > 0.5 then
					fail(`welcome {previous} {screen}: message at {h[2][1]}, the original's {m[2][1]}`)
				end
			else
				sameLines(`welcome {previous} {screen} {m[1]}`, m[2], h[2])
			end
		end
	end
	SPDSettings.intro(true)
end

-- the members of a scroll pane's content (depth 3 under the scene) as { first, last } line ranges
local function contentOf(lines: { string }, pane: number): (number, { { number } })
	local panes = {}
	for i, line in lines do
		if depthOf(line) == 1 and nameOf(line) == "ScrollPane" then
			table.insert(panes, i)
		end
	end
	local at = panes[if pane < 0 then #panes + 1 + pane else pane] + 1
	local out = {}
	local i = at + 1
	while i <= #lines and depthOf(lines[i]) >= 3 do
		local j = subtreeEnd(lines, i)
		table.insert(out, { i, j })
		i = j + 1
	end
	return at, out
end

-- the original's content lines from member `from` on, moved down by dy
local function movedFrom(lines: { string }, ranges: { { number } }, from: number, dy: number): { string }
	local out = {}
	for k = from, #ranges do
		for i = ranges[k][1], ranges[k][2] do
			table.insert(out, moved(lines[i], dy))
		end
	end
	return out
end

-- the dump without the scene's background (see above)
local function noBackground(lines: { string }): { string }
	local out = {}
	local i = 1
	while i <= #lines do
		if depthOf(lines[i]) == 1 and nameOf(lines[i]) == "TitleBackground" then
			i = subtreeEnd(lines, i) + 1
		else
			table.insert(out, lines[i])
			i += 1
		end
	end
	return out
end

-- the original's dump with this game's members first in a scroll pane's content: `added` members
-- taken from the rebranded dump, the original's members after them moved down by dy, the
-- content's height grown by dh
local function withContent(off: { string }, on: { string }, pane: number, added: number, dy: number, dh: number)
	local at0, r0 = contentOf(off, pane)
	local _, r1 = contentOf(on, pane)
	local out = table.move(off, 1, at0 - 1, 1, {})
	table.insert(out, moved(off[at0], 0, dh))
	for k = 1, added do
		for i = r1[k][1], r1[k][2] do
			table.insert(out, on[i])
		end
	end
	for _, l in movedFrom(off, r0, 1, dy) do
		table.insert(out, l)
	end
	local last = if #r0 > 0 then r0[#r0][2] else at0
	-- the pane's scroll thumb: as long as the pane is high, times the pane's share of the content
	-- (ScrollPane.layout), so it follows the content's new height; a hidden one is not laid out
	local _, _, _, paneH = rectOf(off[at0 - 1])
	local _, _, _, contentH = rectOf(off[at0])
	local i = last + 1
	while i <= #off and depthOf(off[i]) >= 2 do
		local l = off[i]
		local w = words(l)
		if depthOf(l) == 2 and nameOf(l) == "ColorBlock" and string.sub(w[#w], 1, 1) == "1" then
			local _, _, _, thumbH = rectOf(l)
			l = moved(l, 0, paneH * paneH / (contentH + dh) - thumbH)
		end
		table.insert(out, l)
		i += 1
	end
	return table.move(off, i, #off, #out + 1, out)
end

-- AboutScene: the port's entry (no link while Rebrand.SOURCE_URL is empty) and a line, then every
-- original credit, all moved down by the same whole number of pixels
local function rebrandAbout(screen: string)
	local Rebrand = J.Rebrand
	for _, url in { "", "https://example.org/roguelike-dungeon" } do
		Rebrand.SOURCE_URL = url
		local off, on = offAndOn(function()
			return show(Class.make(J.AboutScene))
		end)
		off, on = noBackground(off), noBackground(on)
		local _, r1 = contentOf(on, 1)
		local port = table.move(on, r1[1][1], r1[1][2], 1, {})
		local want =
			wordsOf(J.Messages.get("roguelike.aboutscene.title") .. " " .. J.Messages.get("roguelike.aboutscene.body"))
		if url ~= "" then
			want ..= " example.org/roguelike-dungeon"
		end
		local hasLink = false
		for _, l in port do
			hasLink = hasLink or nameOf(l) == "PointerArea"
		end
		if nameOf(port[1]) ~= "CreditsBlock" or textOf(port, 1, #port) ~= want or hasLink ~= (url ~= "") then
			fail(`about {screen} "{url}": the port's entry reads "{textOf(port, 1, #port)}", link {hasLink}`)
		end
		local _, y, _, h = rectOf(port[1])
		local _, lineY = rectOf(on[r1[2][1]])
		if nameOf(on[r1[2][1]]) ~= "ColorBlock" or math.abs(lineY - (y + h + 4)) > 1e-3 then
			fail(`about {screen}: the line under the port's entry is {on[r1[2][1]]}`)
		end
		local ofs = math.ceil(h + 8)
		sameLines(`about {screen} "{url}"`, withContent(off, on, 1, 2, ofs, ofs), on)
	end
	Rebrand.SOURCE_URL = ""
end

-- ChangesScene: a notice that the history is the original's, then the original's list, moved down
-- by the notice's height
local function rebrandChanges(screen: string)
	J.ChangesScene.changesSelected = 0
	local off, on = offAndOn(function()
		return show(Class.make(J.ChangesScene))
	end)
	off, on = noBackground(off), noBackground(on)
	local at0 = contentOf(off, -1)
	local at1, r1 = contentOf(on, -1)
	local notice = table.move(on, r1[1][1], r1[1][2], 1, {})
	if
		nameOf(notice[1]) ~= "ChangeInfo"
		or textOf(notice, 1, #notice) ~= wordsOf(J.Messages.get("roguelike.changesscene.intro"))
	then
		fail(`changes {screen}: the first change reads "{textOf(notice, 1, #notice)}"`)
	end
	local _, _, _, h = rectOf(notice[1])
	local dh = select(4, rectOf(on[at1])) - select(4, rectOf(off[at0]))
	if math.abs(dh - h) > 1 then
		fail(`changes {screen}: the list grew by {dh}, the notice is {h} high`)
	end
	sameLines(`changes {screen}`, withContent(off, on, -1, 1, h, dh), on)
end

-- HeroSelectScene in portrait: the hero row and the title above it raised by HeroBtn.BOTTOM_LIFT,
-- the row's frames ending inside the screen (#190); in landscape nothing moves
local function rebrandHeroRow(screen: string)
	local HeroBtn = J.HeroSelectScene.HeroBtn
	J.GamesInProgress.selectedClass = nil
	local at = {}
	for i, on in { false, true } do
		J.Rebrand.ON = on
		local hs = show(Class.make(J.HeroSelectScene))
		local btn = hs.heroBtns:get(0)
		at[i] = { btn:top(), hs.title:top(), btn:bottom() }
	end
	J.Rebrand.ON = true
	local lift = if J.PixelScene.landscape() then 0 else HeroBtn.BOTTOM_LIFT
	for k, what in { "hero row", "title" } do
		if at[1][k] - at[2][k] ~= lift then
			fail(`hero select {screen}: the {what} moved {at[1][k] - at[2][k]}, want {lift}`)
		end
	end
	if lift > 0 and at[2][3] > J.Camera.main.height then
		fail(`hero select {screen}: the row ends at {at[2][3]}, past the screen's {J.Camera.main.height}`)
	end
end

-- the title's own layout under more screens than the oracle's: phones and tablets either way up,
-- each interface size
local TITLE_SCREENS = {
	{ 720, 1280, 2, 0 },
	{ 1080, 2400, 3, 0 },
	{ 2400, 1080, 3, 0 },
	{ 768, 1024, 1, 0 },
	{ 1024, 768, 1, 0 },
	{ 480, 800, 1.5, 0 },
	{ 800, 480, 1.5, 0 },
	{ 1920, 1080, 1, 1 },
	{ 1080, 1920, 1, 2 },
}

local function rebrandAll()
	local Game, SPDSettings = J.Game, J.SPDSettings
	setUp()
	for _, s in table.move(TITLE_SCREENS, 1, #TITLE_SCREENS, #SCREENS + 1, table.clone(SCREENS)) do
		Game.width = s[1]
		Game.height = s[2]
		Game.density = s[3]
		SPDSettings.interfaceSize(s[4])
		SPDSettings.scale(0)
		rebrandTitle(s[1] .. "x" .. s[2] .. "i" .. s[4])
	end
	for _, s in { SCREENS[1], SCREENS[2] } do
		Game.width = s[1]
		Game.height = s[2]
		Game.density = s[3]
		SPDSettings.interfaceSize(s[4])
		SPDSettings.scale(0)
		local screen = s[1] .. "x" .. s[2] .. "i" .. s[4]
		rebrandWelcome(screen)
		rebrandAbout(screen)
		rebrandChanges(screen)
		rebrandHeroRow(screen)
	end
	if current ~= nil then
		current:destroy()
		current = nil
	end
	removeFakes()
	J.Rebrand.ON = true
end

return {
	["the menu scenes lay out and react as the original"] = function()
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

	["this game's own name changes the menu scenes only as docs/PORTING.md section 9 says"] = function()
		local ok, err = xpcall(rebrandAll, debug.traceback)
		J.Rebrand.ON = true
		if not ok then
			error(err, 0)
		end
	end,
}
