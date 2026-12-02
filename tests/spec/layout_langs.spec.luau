-- The game in other languages, booted headless as the Roblox client boots it (issue #143): the
-- title, the settings window with each of its tabs, the hero selection and the about scene lay
-- out in Russian, German, Chinese and Arabic with no error reported (a character without a glyph
-- is reported, as RenderedText reports it), no text missing from the bundles, every text in the
-- language and in the font the original gives it (Chinese and Arabic: the smooth font, which
-- their default system font setting gives all text; Russian and German: the baked pixel font).
-- Then the language window changes the language as the original does: a click on Russian resets
-- the scene into Russian and saves the choice.
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local SaveService = L.server("SaveService")
local SaveStore = L.client("Platform/SaveStore")
local Preferences = L.client("Platform/Preferences")
local Input = L.client("Platform/Input")

local function check(c: any, msg: string)
	if not c then
		error(msg, 2)
	end
end

local function log(s: string)
	print("[layout] " .. s)
end

-- ---------- a player's files on a fake server ----------

local function fakeDataStore(): any
	local s = { values = {} }
	function s:GetAsync(key: string): any
		return s.values[key]
	end
	function s:SetAsync(key: string, value: any, _userIds: any)
		s.values[key] = value
	end
	function s:RemoveAsync(key: string)
		s.values[key] = nil
	end
	return s
end

local USER = 143
local function clientFiles(): any
	local svc = SaveService.new({ store = fakeDataStore(), log = function() end })
	svc:load(USER)
	local files = SaveStore.new(function(request: any): any
		return svc:handle(USER, request)
	end, function() end)
	assert(files:load(), "the client loaded its files")
	J.FileUtils.setDefaultFileProperties(files, "")
	J.GameSettings.set(Preferences.new(files))
	return files
end

-- ---------- the client's loop with a fake input service ----------

local function signal(): any
	local s = { handlers = {} }
	function s:Connect(fn: any): any
		table.insert(s.handlers, fn)
		return { Disconnect = function() end }
	end
	function s:fire(...: any)
		for _, fn in table.clone(s.handlers) do
			fn(...)
		end
	end
	return s
end

local uis = { InputBegan = signal(), InputChanged = signal(), InputEnded = signal(), MouseIconEnabled = true }
local root = { AbsolutePosition = { X = 0, Y = 0 } }
local W, H = 390, 844
local app: any = nil

local function sceneName(): string
	local s = J.Game.scene()
	return if s == nil then "none" else Class.simpleName(Class.of(s) :: any)
end

local function frame()
	app:render(1 / 60)
end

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

local function click(c: any)
	check(c ~= nil, "nothing to click")
	local s = c:camera():cameraToScreen(c:centerX(), c:centerY())
	mouse("down", s.x + 0.5, s.y + 0.5)
	frame()
	mouse("up", s.x + 0.5, s.y + 0.5)
	frame()
end

local function waitFor(name: string)
	for _ = 1, 600 do
		if sceneName() == name and not J.Game.switchingScene() then
			return
		end
		frame()
	end
	error("waited for " .. name .. ", still on " .. sceneName(), 2)
end

local function each(g: any, fn: (any) -> ())
	if g == nil then
		return
	end
	fn(g)
	if Class.isA(g, J.Group) and g.members ~= nil then
		for i = 1, g.length do
			local m = g.members._a[i]
			if m ~= nil then
				each(m, fn)
			end
		end
	end
end

local function find(g: any, pred: (any) -> boolean): any
	local found = nil
	each(g, function(m: any)
		if found == nil and pred(m) then
			found = m
		end
	end)
	return found
end

-- makes and starts the game as the client does (init.client.luau), in a language
local function boot(lang: any)
	local Game, SPDSettings, Dungeon, GamesInProgress = J.Game, J.SPDSettings, J.Dungeon, J.GamesInProgress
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

	clientFiles()
	-- a player who has seen the intro, in the language given
	SPDSettings.version(932)
	SPDSettings.intro(false)
	SPDSettings.victoryNagged(true)
	SPDSettings.language(lang)
	Game.version = J.Rebrand.VERSION
	Game.versionCode = 932
	local platform = Class.make(J.PlatformSupport)
	platform.input = Input.new(root, uis)
	platform.density = function(): number
		return 1
	end
	platform.isDesktop = function(): boolean
		return false
	end
	app = Class.make(J.ShatteredPixelDungeon, platform)
	Game.present = function() end
	J.Messages.setup(SPDSettings.language())
	app:create()
	app:resize(W, H)
	waitFor("TitleScene")
end

-- every text of the scene and its windows: found in the bundles, in the language's font (the
-- smooth one for every text where the language's system font is on, else for the words the
-- original gives droid_sans, such as the Chinese names in the language window); returns how many
local function checkTexts(lang: any, where: string): number
	local Messages, Languages = J.Messages, J.Languages
	local smooth = Languages.requiresSmoothFont(lang)
	local n = 0
	each(J.Game.scene(), function(g: any)
		if not Class.isA(g, J.RenderedText) or not g.visible then
			return
		end
		local text = g:text()
		if text == nil or text == "" then
			return
		end
		n += 1
		check(not string.find(text, Messages.NO_TEXT_FOUND, 1, true), `{where}: a text was not found`)
		check(not string.find(text, "^%?%?%?.*%?%?%?$"), `{where}: missing key {text}`)
		check(g.font ~= nil, `{where}: no font for "{text}"`)
		if smooth or J.Fonts.isSmooth(text) then
			check(g.font.smooth == true, `{where}: "{text}" is not in the smooth font`)
		else
			check(g.font.smooth == nil, `{where}: "{text}" is in the smooth font`)
		end
	end)
	check(n > 0, `{where}: no text`)
	return n
end

-- the title, the settings window and each of its tabs, the hero selection and the about scene
local function tour(lang: any): number
	local Messages = J.Messages
	local texts = 0
	local function add(n: number)
		texts += n
	end
	boot(lang)
	check(J.Messages.lang() == lang, "Messages is in " .. J.Messages.lang():name())
	local title = J.Game.scene()
	check(title.btnPlay:text() == Messages.get(J.TitleScene, "enter"), "the play button says " .. title.btnPlay:text())
	add(checkTexts(lang, "TitleScene"))

	click(title.btnSettings)
	local wnd = find(J.Game.scene(), function(g: any): boolean
		return Class.isA(g, J.WndSettings)
	end)
	check(wnd ~= nil, "the settings window did not open")
	for i = 0, wnd.tabs:size() - 1 do
		wnd:select(i)
		frame()
		add(checkTexts(lang, "WndSettings tab " .. i))
	end
	wnd:hide()
	frame()

	click(title.btnAbout)
	waitFor("AboutScene")
	add(checkTexts(lang, "AboutScene"))

	boot(lang)
	click(J.Game.scene().btnPlay)
	waitFor("HeroSelectScene")
	add(checkTexts(lang, "HeroSelectScene"))
	return texts
end

local spec = {}

local LANGS = { "RUSSIAN", "GERMAN", "CHI_SMPL", "ARABIC" }

for _, name in LANGS do
	spec["lays out in " .. name] = function()
		local Game = J.Game
		local lang = (J.Languages :: any)[name]
		J.Messages.addFiles(L.lang(lang:code()))
		local reportException = Game.reportException
		local reports: { string } = {}
		Game.reportException = function(tr: any)
			table.insert(reports, tostring(tr))
		end
		local ok, result = pcall(tour, lang)
		Game.reportException = reportException
		if not ok then
			error(result, 0)
		end
		check(#reports == 0, #reports .. " error(s) reported, the first: " .. tostring(reports[1]))
		log(`{name}: {result} texts checked`)
	end
end

-- The language window: from English, a click on Russian resets the scene into Russian and keeps
-- the choice; Arabic shows the original's Arabic warning, which names this game.
spec["the language window changes the language"] = function()
	local Languages, Messages, SPDSettings = J.Languages, J.Messages, J.SPDSettings
	Messages.addFiles(L.lang("ru"))
	Messages.addFiles(L.lang("ar"))
	boot(Languages.ENGLISH)
	local function settings(): any
		return find(J.Game.scene(), function(g: any): boolean
			return Class.isA(g, J.WndSettings)
		end)
	end
	local function pick(lang: any)
		-- the settings window, which the original keeps open over the reset scene
		-- (PixelScene.saveWindows and restoreWindows)
		if settings() == nil then
			click(J.Game.scene().btnSettings)
		end
		local wnd = settings()
		check(wnd ~= nil, "the settings window did not open on " .. sceneName() .. " for " .. lang:name())
		local tab = wnd.langs
		check(tab ~= nil, "no language tab")
		wnd:select(wnd.tabs:size() - 1)
		frame()
		local btn = find(tab, function(g: any): boolean
			return Class.isA(g, J.RedButton) and g:text() == Messages.titleCase(lang:nativeName())
		end)
		check(btn ~= nil, "no button for " .. lang:name())
		click(btn)
		waitFor("TitleScene")
		for _ = 1, 120 do
			frame()
		end
	end
	pick(Languages.RUSSIAN)
	check(Messages.lang() == Languages.RUSSIAN, "Messages is in " .. Messages.lang():name())
	check(SPDSettings.language() == Languages.RUSSIAN, "the choice was not kept")
	check(J.Game.scene().btnPlay:text() == Messages.get(J.TitleScene, "enter"), "the title is not in Russian")
	check(settings() ~= nil, "the settings window was not restored over the new title")

	pick(Languages.ARABIC)
	check(Messages.lang() == Languages.ARABIC, "Messages is in " .. Messages.lang():name())
	local warn = find(J.Game.scene(), function(g: any): boolean
		return Class.isA(g, J.WndSettings.WndArabicWarn)
	end)
	check(warn ~= nil, "no Arabic warning")
	local named = find(warn, function(g: any): boolean
		return Class.isA(g, J.RenderedText) and string.find(g:text() or "", "Roguelike", 1, true) ~= nil
	end)
	check(named ~= nil, "the Arabic warning does not name this game")
	check(find(warn, function(g: any): boolean
		return Class.isA(g, J.RenderedText) and string.find(g:text() or "", "Shattered", 1, true) ~= nil
	end) == nil, "the Arabic warning names the original")
	J.SPDSettings.language(Languages.ENGLISH)
	Messages.setup(Languages.ENGLISH)
end

return spec
