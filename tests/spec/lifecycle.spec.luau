-- When the game saves on Roblox (issue #144): src/client/Platform/Lifecycle.luau, the pauses
-- (window focus, the Roblox menu) and the autosave, over the real Game:pause() and the real
-- GameScene:onPause() / InterlevelScene's (Scene's) onPause, with the scenes, the hero and the
-- clock faked and Dungeon.saveAll counted. The real game driven by the client's loop (a new run on
-- the server at once, a mid-floor autosave read back by a new session, a pause during a walk) is in
-- tests/spec/boot_smoke.spec.luau.
local L = require("../lib/load")
local J = L.shared("J")
local Lifecycle = L.client("Platform/Lifecycle")

local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function eq(a: any, b: any, msg: string)
	if a ~= b then
		error(msg .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

-- ---------- the world, faked ----------

local world: any

-- a game on a scene of the class (GameScene or InterlevelScene), the hero waiting for orders
local function setup(sceneClass: any): any
	local Game, GameScene, Dungeon, Actor = J.Game, J.GameScene, J.Dungeon, J.Actor
	world = {
		t = 0,
		time = 0,
		saveAll = 0,
		resumes = 0,
		gameSaves = 0,
		thread = nil :: thread?,
	}
	local scene = setmetatable({}, sceneClass)
	-- the real Game:pause() (the scene's onPause) and resume()
	local app = setmetatable({ _scene = scene, requestedReset = false }, Game)
	function app:resume()
		world.resumes += 1
	end
	Game.instance = app
	GameScene.scene = if sceneClass == GameScene then scene else nil
	GameScene.actorThread = function(): thread?
		return world.thread
	end
	Actor.waitingFor = nil
	Actor.now = function(): number
		return world.time
	end
	J.Statistics.duration = 0
	Dungeon.depth, Dungeon.branch = 1, 0
	Dungeon.hero = {
		_ready = true,
		isAlive = function(): boolean
			return true
		end,
	}
	Dungeon.saveAll = function()
		world.saveAll += 1
		world.gameSaves += 1
	end
	J.Badges.saveGlobal = function() end
	J.Journal.saveGlobal = function() end
	world.app = app
	world.scene = scene
	world.life = Lifecycle.new({
		app = app,
		clock = function(): number
			return world.t
		end,
		saves = function(): number
			return world.gameSaves
		end,
	})
	return world.life
end

-- frames of 1/60 s until `seconds` passed
local function run(seconds: number)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		world.t += 1 / 60
		world.life:step()
	end
end

-- a turn played: game time passes
local function turn()
	world.time += 1
end

-- a live coroutine standing for the actor thread
local function actorThread(): thread
	local co = coroutine.create(function()
		coroutine.yield()
	end)
	coroutine.resume(co)
	return co
end

local spec = {}

-- ---------- the pauses ----------

function spec.focus_and_menu_pause_the_game_once()
	local life = setup(J.GameScene)
	life:pause("focus")
	eq(world.saveAll, 1, "losing focus saves")
	life:pause("menu")
	life:pause("focus")
	eq(world.saveAll, 1, "the menu opening while paused does not save again")
	life:resume("menu")
	eq(world.resumes, 0, "still paused while the window has no focus")
	life:resume("focus")
	eq(world.resumes, 1, "resumed once")
	life:pause("menu")
	eq(world.saveAll, 2, "the next pause saves again")
end

function spec.a_pause_during_a_turn_waits_for_the_turn()
	local life = setup(J.GameScene)
	J.Dungeon.hero._ready = false
	life:pause("menu")
	eq(world.saveAll, 0, "nothing is saved in the middle of the hero's turn")
	run(0.2)
	eq(world.saveAll, 0, "nor while the turn goes on")
	J.Dungeon.hero._ready = true
	run(1 / 60)
	eq(world.saveAll, 1, "saved when the hero waits for orders")
	run(1)
	eq(world.saveAll, 1, "once")
end

function spec.a_pause_waits_for_an_actor_waiting_for_its_sprite()
	local life = setup(J.GameScene)
	world.thread = actorThread()
	J.Actor.waitingFor = "sprite"
	life:pause("focus")
	eq(world.saveAll, 0, "not while an actor waits to act")
	J.Actor.waitingFor = "notify"
	run(1 / 60)
	eq(world.saveAll, 1, "saved once the actor thread waits for the scene")
end

function spec.a_pause_saves_anyway_after_the_originals_wait()
	local life = setup(J.GameScene)
	J.Dungeon.hero._ready = false
	life:pause("focus")
	run(0.4)
	eq(world.saveAll, 0, "within the half second")
	run(0.2)
	eq(world.saveAll, 1, "after it, as GameScene.onPause after waitForActorThread(500)")
end

function spec.coming_back_before_the_turn_ended_cancels_the_pause()
	local life = setup(J.GameScene)
	J.Dungeon.hero._ready = false
	life:pause("menu")
	life:resume("menu")
	J.Dungeon.hero._ready = true
	run(1)
	eq(world.saveAll, 0, "no pause, no save")
	eq(world.resumes, 0, "and no resume")
end

function spec.a_pause_in_interlevel_scene_saves_nothing()
	local life = setup(J.InterlevelScene)
	life:pause("focus")
	eq(world.saveAll, 0, "InterlevelScene's onPause is Scene's")
	check(life.paused, "but the game is paused")
	life:resume("focus")
	eq(world.resumes, 1, "and resumed")
end

-- ---------- the autosave ----------

function spec.the_autosave_runs_every_half_minute_of_play()
	setup(J.GameScene)
	eq(Lifecycle.AUTOSAVE, 30, "the interval")
	turn()
	run(29.9)
	eq(world.saveAll, 0, "not before the interval")
	run(0.2)
	eq(world.saveAll, 1, "after it")
	run(60)
	eq(world.saveAll, 1, "no turn played, nothing to save")
	turn()
	run(1)
	eq(world.saveAll, 2, "a turn after the interval is saved at once")
end

function spec.the_autosave_waits_for_the_end_of_a_turn()
	setup(J.GameScene)
	turn()
	J.Dungeon.hero._ready = false
	run(45)
	eq(world.saveAll, 0, "never in the middle of a turn")
	J.Dungeon.hero._ready = true
	run(0.1)
	eq(world.saveAll, 0, "nor in the moment between two steps")
	run(0.2)
	eq(world.saveAll, 1, "saved once the hero waited a quarter of a second")
end

function spec.a_save_the_game_made_restarts_the_interval()
	setup(J.GameScene)
	turn()
	run(20)
	-- a floor entered: Dungeon.switchLevel saved
	world.gameSaves += 1
	run(1 / 60)
	turn()
	run(15)
	eq(world.saveAll, 0, "thirty seconds count from the game's own save")
	run(16)
	eq(world.saveAll, 1, "then the autosave")
end

function spec.no_autosave_outside_the_dungeon_or_while_paused()
	local life = setup(J.InterlevelScene)
	turn()
	run(90)
	eq(world.saveAll, 0, "InterlevelScene saves on its own")

	life = setup(J.GameScene)
	life:pause("focus")
	eq(world.saveAll, 1, "the pause saved")
	turn()
	run(90)
	eq(world.saveAll, 1, "no autosave while paused")
	J.Game.instance.requestedReset = true
	life:resume("focus")
	run(90)
	eq(world.saveAll, 1, "nor while the scene changes")
end

function spec.a_failed_autosave_is_tried_again_after_the_interval()
	setup(J.GameScene)
	J.Dungeon.saveAll = function()
		world.saveAll += 1
		error("a save that fails", 0)
	end
	turn()
	local errors = 0
	local function frames(seconds: number)
		for _ = 1, math.floor(seconds * 60 + 0.5) do
			world.t += 1 / 60
			if not pcall(world.life.step, world.life) then
				errors += 1
			end
		end
	end
	frames(45)
	eq(world.saveAll, 1, "once in 45 s, not every frame")
	eq(errors, 1, "the error reached the client's report")
	frames(16)
	eq(world.saveAll, 2, "again after the interval")
end

function spec.the_autosave_calls_the_scenes_on_pause()
	local life = setup(J.GameScene)
	local badges = 0
	J.Badges.saveGlobal = function()
		badges += 1
	end
	turn()
	run(31)
	eq(world.saveAll, 1, "Dungeon.saveAll")
	eq(badges, 1, "and the rest of GameScene.onPause")
	eq(world.resumes, 0, "the game was not paused for it")
	eq(life.saves, 1, "counted")
	check(life.maxMs >= 0 and life.totalMs >= life.maxMs, "timed")
end

return spec
