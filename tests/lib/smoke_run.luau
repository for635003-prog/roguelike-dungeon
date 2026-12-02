-- The run of tests/lib/smoke_client.luau's header: one hero class on one custom seed, from a new
-- game to the Amulet. run(opts) returns { deepest, amulet, won, findings, notes, frames, seconds }.
-- opts: class (a HeroClass name), seed (custom seed text), floors (the last floor to play, 26 by
-- default), items (items used per floor), dt (the frame's time step, 1/60 s by default), log
-- (print by default).
local L = require("./load")
local J = L.shared("J")
local Class = J.Class
local C = require("./smoke_client")
local I = C.internal
local Play = require("./smoke_play")
local Input = L.client("Platform/Input")

local M = {}

-- the unseeded generators fixed, as the oracles and boot_smoke set them
local function unseeded()
	local Random = J.Random
	Random.JRandom.unseeded = function()
		return Random.JRandom.fromLong(0, 4242)
	end
	Random.resetGenerators()
	J.Collections.r = Random.JRandom.fromLong(0, 31 * 4242)
end

-- makes and starts the game as the client does (init.client.luau), over the server's files
local function boot(svc: any): any
	local Game = J.Game
	local files = I.clientFiles(svc)
	Game.version = J.Rebrand.VERSION
	Game.versionCode = 932
	local platform = Class.make(J.PlatformSupport)
	platform.input = Input.new(I.root, I.uis)
	platform.density = function(): number
		return 1
	end
	platform.isDesktop = function(): boolean
		return false
	end
	Game.sceneClass = nil
	local app = Class.make(J.ShatteredPixelDungeon, platform)
	I.setApp(app)
	Game.present = function(_list: any, _count: number) end
	app:create()
	app:resize(I.size[1], I.size[2])
	return app, files
end

local function relaunch(app: any)
	local Game, Dungeon, GamesInProgress = J.Game, J.Dungeon, J.GamesInProgress
	if app ~= nil then
		app:destroy()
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
	unseeded()
end

-- frames until GameScene runs, the region's story tapped away with Continue as a player does
local function waitGame(limit: number): boolean
	for _ = 1, limit do
		local name = C.sceneName()
		if name == "GameScene" and not J.Game.switchingScene() then
			I.settle()
			return true
		end
		local s = J.Game.scene()
		if name == "InterlevelScene" then
			local b = s.btnContinue
			if b ~= nil and b.active and b:alpha() == 1 and not J.Game.switchingScene() then
				C.click(b)
				continue
			end
			local err = C.find(s, function(g: any): boolean
				return Class.isA(g, J.WndError)
			end)
			if err ~= nil then
				I.finding("load", "InterlevelScene showed WndError")
				return false
			end
		end
		C.frame()
	end
	I.finding("budget", "no GameScene after " .. limit .. " frames, on " .. C.sceneName())
	return false
end

function M.run(opts: any): any
	local Dungeon, SPDSettings, Badges, Game = J.Dungeon, J.SPDSettings, J.Badges, J.Game
	local record = {
		class = opts.class,
		seed = opts.seed,
		log = opts.log or print,
		findings = {},
		notes = {},
		deepest = 0,
		amulet = false,
		won = false,
	}
	I.begin(record)
	I.setDt(opts.dt or 1 / 60)
	local started = os.clock()
	local lastFloor = opts.floors or 26

	-- every exception the game catches and reports is a finding (the game goes on)
	local reportException = Game.reportException
	Game.reportException = function(tr: any)
		I.finding("reported", tostring(tr), debug.traceback())
	end

	-- the game's log (GLog through DeviceCompat.log) goes to the run's log
	local deviceLog = J.DeviceCompat.log
	J.DeviceCompat.log = function(tag: string, text: string)
		record.log("[" .. tag .. "] " .. text)
	end

	local ok, err = xpcall(function()
		local store = I.fakeDataStore()
		relaunch(nil)
		-- an earlier session that won once and has seen the intro
		local svc = I.server(store)
		local files = I.clientFiles(svc)
		SPDSettings.version(932)
		SPDSettings.intro(false)
		SPDSettings.victoryNagged(true)
		Dungeon.customSeedText = ""
		Badges.loadGlobal()
		Badges.unlock(Badges.Badge.VICTORY)
		Badges.saveGlobal(true)
		assert(files:push(), "pushed")
		svc:release(111)

		svc = I.server(store)
		local app
		app, files = boot(svc)
		for _ = 1, 600 do
			if C.sceneName() == "TitleScene" and not Game.switchingScene() then
				break
			end
			C.frame()
		end
		I.check(C.sceneName() == "TitleScene", "the title")

		-- HeroSelectScene's start button, with the class and the seed chosen
		local GamesInProgress = J.GamesInProgress
		GamesInProgress.curSlot = 1
		GamesInProgress.selectedClass = J.HeroClass.valueOf(opts.class)
		GamesInProgress.randomizedClass = false
		SPDSettings.customSeed(opts.seed)
		Dungeon.hero = nil
		Dungeon.daily = false
		Dungeon.dailyReplay = false
		Dungeon.initSeed()
		J.ActionIndicator.clearAction()
		J.InterlevelScene.mode = J.InterlevelScene.Mode.DESCEND
		Game.switchScene(J.InterlevelScene)
		assert(waitGame(1500), "the first floor")

		local ctx = {
			store = store,
			svc = svc,
			files = files,
			app = app,
			waitGame = waitGame,
			itemsPerFloor = opts.items or 6,
			lastFloor = lastFloor,
			record = record,
			rng = opts.rngSeed or 1,
		}
		Play.start(ctx)
		while true do
			record.deepest = math.max(record.deepest, Dungeon.depth)
			local going = Play.floor(ctx)
			if not going or Dungeon.depth >= lastFloor and Dungeon.branch == 0 and ctx.finished then
				break
			end
		end
		relaunch(ctx.app)
		I.setApp(nil)
	end, function(e: any): string
		return debug.traceback(tostring(e), 2)
	end)
	Game.reportException = reportException
	J.DeviceCompat.log = deviceLog
	if not ok then
		local msg = tostring(err)
		local firstLine = string.match(msg, "^[^\n]*") or msg
		I.finding("error", firstLine, msg)
	end
	record.frames = I.frames()
	record.seconds = os.clock() - started
	return record
end

return M
