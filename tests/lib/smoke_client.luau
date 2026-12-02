-- The whole game played headless, floor 1 to the Amulet (issue #153). The real client loop as
-- tests/spec/boot_smoke.spec.luau drives it (ShatteredPixelDungeon made, resized and rendered at a
-- fixed step, 1/60 s unless the run asks for another, a mouse through the client's input adapter
-- over a fake UserInputService, the client's SaveStore over SaveService over a fake DataStore),
-- and a run of one hero class on one custom seed taken down every floor:
--
-- - started as HeroSelectScene's start button starts one (InterlevelScene, DESCEND, no hero yet);
-- - on each floor (tests/lib/smoke_play.luau): the level is checked (its class, built, painted,
--   its mobs), the hero is given what keeps it alive (a large HTBoost, HP topped up after each
--   action) and the experience a player would have there, spends its talent points, gets a few
--   Generator.random items, meets the quest givers, shops and alchemy pots on the floor
--   (smoke_quests.luau), uses items (smoke_act.luau: Item.execute as WndUseItem calls it, cells
--   picked by taps, windows answered), walks toward the exit fighting what comes, searches, saves
--   (Dungeon.saveAll) and comes back as a relaunch does: the files through the server to a new
--   client, InterlevelScene's CONTINUE, compared before and after;
-- - boss floors (smoke_boss.luau): the hero goes where the fight starts, fights by taps, and the
--   fight is sped up through the game's own damage() until the level opens; the boss's prize
--   (Tengu's mask, the King's crown) is put on;
-- - the exit taken as stairs are: the hero put on it (ScrollOfTeleportation.teleportToLocation)
--   and the cell tapped, so Hero.handle -> LvlTransition -> Level.activateTransition ->
--   InterlevelScene DESCEND (a boss floor's locked exit opened with the boss's key first);
-- - floor 26: the Amulet picked up, AmuletScene, its exit button: Dungeon.win, RankingsScene.
--
-- This module is the client and the hands: the fakes, frames, taps, the hero's walks, the
-- watchdog for runaway actor loops, and the run's record of findings (smoke_run.luau).
local serde = require("@lune/serde")
local L = require("./load")
local J = L.shared("J")
local Class = J.Class
local SaveService = L.server("SaveService")
local SaveStore = L.client("Platform/SaveStore")
local Preferences = L.client("Platform/Preferences")

local M = {}

-- ---------- the server, a fake DataStore (as boot_smoke) ----------

local function fakeDataStore(): any
	local s = { values = {} }
	function s:GetAsync(key: string): any
		local v = s.values[key]
		return if v == nil then nil else serde.decode("json", v)
	end
	function s:SetAsync(key: string, value: any, _userIds: any)
		local text = serde.encode("json", value)
		assert(#text <= 4194304, "over the DataStore limit: " .. key .. " " .. #text)
		s.values[key] = text
	end
	function s:RemoveAsync(key: string)
		s.values[key] = nil
	end
	return s
end

-- what the server and the client's store log is a finding: a save refused or not written
local cur: any = nil
local function saveLog(line: string)
	if cur ~= nil then
		local at = string.format("%s seed %s floor %s", cur.class, cur.seed, tostring(J.Dungeon.depth))
		table.insert(cur.findings, { kind = "save", at = at, msg = line, stack = debug.traceback() })
		cur.log("[smoke] " .. at .. ": FINDING save: " .. line)
	end
end

local USER = 111
local function server(store: any): any
	local svc = SaveService.new({ store = store, log = saveLog })
	svc:load(USER)
	return svc
end

local function clientFiles(svc: any): any
	local files = SaveStore.new(function(request: any): any
		return svc:handle(USER, request)
	end, saveLog)
	assert(files:load(), "the client loaded its files")
	J.FileUtils.setDefaultFileProperties(files, "")
	J.GameSettings.set(Preferences.new(files))
	return files
end

-- ---------- the client: frames, a mouse, the scene graph ----------

local function signal(): any
	local s = { handlers = {} }
	function s:Connect(fn: any): any
		table.insert(s.handlers, fn)
		return {
			Disconnect = function()
				local i = table.find(s.handlers, fn)
				if i then
					table.remove(s.handlers, i)
				end
			end,
		}
	end
	function s:fire(...: any)
		for _, fn in table.clone(s.handlers) do
			fn(...)
		end
	end
	return s
end

local uis = {
	InputBegan = signal(),
	InputChanged = signal(),
	InputEnded = signal(),
	MouseBehavior = nil,
	MouseIconEnabled = true,
}
local root = { AbsolutePosition = { X = 0, Y = 0 } }
local W, H = 390, 844
-- the frame's time step: the client's 1/60 s; the short run in scripts/check.sh takes longer
-- frames (a slow phone's), which the game's tweens and timers take as they come
local DT = 1 / 60

local app: any = nil
local frames = 0

local function sceneName(): string
	local s = J.Game.scene()
	return if s == nil then "none" else Class.simpleName(Class.of(s) :: any)
end

-- The watchdog: Actor.process asks Game.switchingScene() once per turn it gives, so the count of
-- those calls in one frame is the number of actor turns in it. Past WATCH_TURNS the actors still
-- acting are wrapped to record who acts; past twice that the run stops with them and the stack (a
-- runaway actor loop would otherwise hang the frame forever).
local WATCH_TURNS = 200000
local turns = 0
local acting: { string } = {}
local wrapped = false
local switching = J.Game.switchingScene
J.Game.switchingScene = function(...: any): any
	turns += 1
	if turns > WATCH_TURNS and not wrapped then
		wrapped = true
		for _, a in J.Actor.all() do
			local act = a.act
			a.act = function(self: any, ...: any): any
				if #acting < 40 then
					table.insert(acting, Class.simpleName(Class.of(self) :: any) .. "@" .. tostring(self.time))
				end
				return act(self, ...)
			end
		end
	elseif turns > 2 * WATCH_TURNS then
		error(
			string.format(
				"runaway actor loop: %d turns in one frame, game time %s; acting: %s",
				turns,
				tostring(J.Actor.now()),
				table.concat(acting, ", ")
			),
			2
		)
	end
	return switching(...)
end

local function frame()
	turns = 0
	app:render(DT)
	frames += 1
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

local function clickAt(cam: any, x: number, y: number)
	local s = cam:cameraToScreen(x, y)
	mouse("down", s.x + 0.5, s.y + 0.5)
	frame()
	mouse("up", s.x + 0.5, s.y + 0.5)
	frame()
end

local function click(c: any)
	assert(c ~= nil, "nothing to click")
	clickAt(c:camera(), c:centerX(), c:centerY())
end

local function key(name: string)
	local io = {
		UserInputType = { Name = "Keyboard" },
		UserInputState = { Name = "Begin" },
		KeyCode = { Name = name },
		Position = { X = 0, Y = 0, Z = 0 },
	}
	uis.InputBegan:fire(io, false)
	frame()
	uis.InputEnded:fire(io, false)
	frame()
end

local function find(g: any, pred: (any) -> boolean): any
	if g == nil then
		return nil
	end
	if pred(g) then
		return g
	end
	if Class.isA(g, J.Group) and g.members ~= nil then
		for i = 1, g.length do
			local m = g.members._a[i]
			if m ~= nil then
				local r = find(m, pred)
				if r ~= nil then
					return r
				end
			end
		end
	end
	return nil
end

-- every member, depth first, for which pred holds
local function findAll(g: any, pred: (any) -> boolean, out: { any }): { any }
	if g == nil then
		return out
	end
	if pred(g) then
		table.insert(out, g)
	end
	if Class.isA(g, J.Group) and g.members ~= nil then
		for i = 1, g.length do
			local m = g.members._a[i]
			if m ~= nil then
				findAll(m, pred, out)
			end
		end
	end
	return out
end

-- the windows open in the scene, the newest last
local function windows(): { any }
	return findAll(J.Game.scene(), function(g: any): boolean
		return Class.isA(g, J.Window) and g.alive and g.parent ~= nil
	end, {})
end

-- ---------- the run's record ----------

-- (cur, declared with the save log above, is the run being played: its class, seed, findings and
-- notes, set by run())

local function where(): string
	local Dungeon = J.Dungeon
	return string.format(
		"%s seed %s floor %s%s",
		cur.class,
		cur.seed,
		tostring(Dungeon.depth),
		if (Dungeon.branch or 0) ~= 0 then " branch " .. Dungeon.branch else ""
	)
end

-- a new run's record: { class, seed, log, findings, notes }
local function begin(record: any)
	cur = record
end

local function log(s: string)
	cur.log("[smoke] " .. where() .. ": " .. s)
end

-- a finding: an error, a report, a failed check or a budget run out; the run goes on
local function finding(kind: string, msg: string, stack: string?)
	table.insert(cur.findings, { kind = kind, at = where(), msg = msg, stack = stack or "" })
	log("FINDING " .. kind .. ": " .. msg)
end

-- what the run could not do the way a player does, kept apart from the findings
local function note(msg: string)
	table.insert(cur.notes, where() .. ": " .. msg)
	log("note: " .. msg)
end

local function check(c: any, msg: string): boolean
	if not c then
		finding("check", msg, debug.traceback())
	end
	return not not c
end

-- ---------- in the dungeon ----------

local function inGame(): boolean
	return sceneName() == "GameScene" and not J.Game.switchingScene()
end

-- frames until the hero waits for input with nothing moving, a window opens, or the scene goes
local function settle(): number
	local Dungeon, Actor, GameScene = J.Dungeon, J.Actor, J.GameScene
	local n = 0
	while n < 1500 do
		frame()
		n += 1
		if not inGame() then
			break
		end
		local t = GameScene.actorThread()
		local hero = Dungeon.hero
		if
			hero._ready
			and not hero.sprite.isMoving
			and t ~= nil
			and coroutine.status(t) == "suspended"
			and Actor.processing()
		then
			frame()
			break
		end
		if not hero:isAlive() then
			break
		end
	end
	if n >= 1500 then
		finding("budget", "the hero was not ready after 1500 frames")
	end
	return n
end

-- the hero kept alive: HP topped up (HTBoost is set once in run())
local function heal()
	local hero = J.Dungeon.hero
	if hero ~= nil and hero:isAlive() then
		hero.HP = hero.HT
	end
end

-- a tap on a cell of the dungeon. A cell off the middle of the screen (the camera still panning
-- after a teleport, a far goal, under the status pane or the toolbar) is given to the cell selector
-- as the tap would give it (GameScene.handleCell: CellSelector.select)
local function clickCell(cell: number)
	-- a player taps once the view has stopped panning (after a teleport the camera follows the hero
	-- over several frames, further per frame when frames are long)
	local cam = J.Camera.main
	for _ = 1, 60 do
		local x, y = cam.scroll.x, cam.scroll.y
		frame()
		if cam.scroll.x == x and cam.scroll.y == y then
			break
		end
	end
	local w = J.DungeonTilemap.tileCenterToWorld(cell)
	local s = J.Camera.main:cameraToScreen(w.x, w.y)
	if s.x >= 20 and s.x <= W - 20 and s.y >= 130 and s.y <= H - 130 then
		clickAt(J.Camera.main, w.x, w.y)
	else
		J.GameScene.handleCell(cell)
		frame()
	end
	settle()
	heal()
end

local function adjacentEnemy(): any
	local Dungeon = J.Dungeon
	for _, m in Dungeon.level.mobs do
		if
			m:isAlive()
			and m.alignment == J.Char.Alignment.ENEMY
			and Dungeon.level:adjacent(m.pos, Dungeon.hero.pos)
			and Dungeon.level.heroFOV[m.pos]
		then
			return m
		end
	end
	return nil
end

-- the nearest visible living enemy, or nil
local function visibleEnemy(): any
	local Dungeon = J.Dungeon
	local best, bestD = nil, math.huge
	for _, m in Dungeon.level.mobs do
		if m:isAlive() and m.alignment == J.Char.Alignment.ENEMY and Dungeon.level.heroFOV[m.pos] then
			local d = Dungeon.level:distance(m.pos, Dungeon.hero.pos)
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

local function fight(m: any, limit: number): number
	local n = 0
	while m:isAlive() and n < limit and inGame() and J.Dungeon.hero:isAlive() do
		clickCell(m.pos)
		n += 1
	end
	return n
end

-- boot_smoke's walk toward a cell, fighting what comes next to the hero, at most `limit` clicks;
-- with `stayOff`, no click lands on a level transition (a tap there takes it)
local function walkToward(target: number, done: () -> boolean, limit: number, stayOff: boolean?): boolean
	local Dungeon, Actor = J.Dungeon, J.Actor
	local tried: { [number]: boolean } = {}
	for _ = 1, limit do
		if done() then
			return true
		end
		if not inGame() or not Dungeon.hero:isAlive() or #windows() > 0 then
			return done()
		end
		local enemy = adjacentEnemy()
		if enemy ~= nil then
			fight(enemy, 10)
			continue
		end
		local l = Dungeon.level
		local hero = Dungeon.hero
		tried[hero.pos] = true
		local goal = -1
		if (l.visited[target] or l.mapped[target]) and not tried[target] and not stayOff then
			goal = target
		else
			local best = math.huge
			for c = 0, l:length() - 1 do
				if
					(l.visited[c] or l.mapped[c])
					and l.passable[c]
					and not tried[c]
					and Actor.findChar(c) == nil
					and not (stayOff and l:getTransition(c) ~= nil)
				then
					local d = l:distance(c, target) * 1000 + l:distance(c, hero.pos)
					if d < best then
						best, goal = d, c
					end
				end
			end
		end
		if goal == -1 then
			return done()
		end
		local from = hero.pos
		clickCell(goal)
		if Dungeon.hero.pos == from and goal ~= target then
			tried[goal] = true
		elseif goal == target and Dungeon.hero.pos ~= target then
			tried[target] = Dungeon.hero.pos == from
		end
	end
	return done()
end

-- the hero put on a cell (or the free cell nearest to it), as a teleport does
local function putHero(cell: number): boolean
	local Dungeon, Actor = J.Dungeon, J.Actor
	local l = Dungeon.level
	local hero = Dungeon.hero
	if hero.pos == cell then
		return true
	end
	if Actor.findChar(cell) ~= nil or not (l.passable[cell] or l.avoid[cell]) then
		local best, bestD = -1, math.huge
		for c = 0, l:length() - 1 do
			if l.passable[c] and not l.pit[c] and Actor.findChar(c) == nil then
				local d = l:distance(c, cell)
				if d < bestD then
					best, bestD = c, d
				end
			end
		end
		if best == -1 then
			return false
		end
		cell = best
	end
	local Tele = J.ScrollOfTeleportation
	if not Tele.teleportToLocation(hero, cell) then
		-- not reachable from where the hero stands (a locked door, a wall of the boss arena)
		Tele.appear(hero, cell)
		l:occupyCell(hero)
		Dungeon.observe()
		J.GameScene.updateFog()
	end
	frame()
	return hero.pos == cell
end

M.frame = frame
M.click = click
M.key = key
M.find = find
M.sceneName = sceneName
M.internal = {
	begin = begin,
	where = where,
	windows = windows,
	findAll = findAll,
	clickAt = clickAt,
	uis = uis,
	root = root,
	size = { W, H },
	setDt = function(dt: number)
		DT = dt
	end,
	setApp = function(a: any)
		app = a
	end,
	frames = function(): number
		return frames
	end,
	adjacentEnemy = adjacentEnemy,
	settle = settle,
	walkToward = walkToward,
	putHero = putHero,
	visibleEnemy = visibleEnemy,
	fight = fight,
	clickCell = clickCell,
	heal = heal,
	finding = finding,
	note = note,
	check = check,
	log = log,
	inGame = inGame,
	fakeDataStore = fakeDataStore,
	server = server,
	clientFiles = clientFiles,
	key = key,
}

return M
