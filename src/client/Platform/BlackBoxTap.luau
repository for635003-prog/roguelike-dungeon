-- What the black box sees of the game (docs/DECISIONS.md A12; tools/blackbox/README.md): the
-- client's eyes on the port, which it never changes. Not a port of the original.
--
-- It watches from outside: once a frame it compares the scene on screen and the windows it saw
-- made; once a second it reads the run (Dungeon, Statistics, the hero, the level's mobs); and it
-- wraps a few of the port's functions so that each, after doing exactly what it did, also says what
-- happened: Window.init (a window made), Item.collect (an item picked up), Item.execute (an item
-- used), Hero.die, Dungeon.init (a new run), Dungeon.win, the revive's and the hero passes' calls,
-- the preferences' setters (a setting's name), Messages.setup (a language) and Game.reportException. A
-- function is wrapped only once its module has been loaded by the game itself (rawget on J), so
-- nothing is loaded earlier than it would be, and nothing here draws from Random or writes to the
-- game's state: the same seed plays the same game (tests/spec/black_box.spec.luau).
--
-- What it sees goes to `out(kind, a, b)` (src/client/Platform/BlackBox sends it to the server):
--   out(kind, detail?, number?)  an event: names only, our own ids or the original's class names
--   out("first", name)           the first time this visit of a moment in BlackBoxFormat.FIRSTS
--   out("death", { cause, depth, lvl, turn, cls })
-- new({ J, out, clock? })

local Tap = {}
Tap.__index = Tap

local unpack = table.unpack

-- the black box's own scripts, passed over when an error is placed
Tap.SKIP = { BlackBox = true, BlackBoxTap = true, BlackBoxFormat = true }

function Tap.new(opts: any): any
	local self = setmetatable({}, Tap)
	self.J = opts.J
	self.Format = opts.J.BlackBoxFormat
	self.out = opts.out
	self.clock = opts.clock or os.clock
	-- name -> { mod, field, original }
	self.wrapped = {} :: { [string]: any }
	self.allWrapped = false
	self.frames = 0
	-- windows made: window -> { name, opened = clock or nil, made = clock }
	self.windows = setmetatable({}, { __mode = "k" }) :: any
	-- the windows open, oldest first
	self.open = {} :: { any }
	self.scene = nil :: any
	self.sceneName = nil :: string?
	self.firsts = {} :: { [string]: boolean }
	-- the run being played: { start, deep, lvl, kills, now0, boss, npcs }
	self.run = nil :: any
	return self
end

-- ---------- reading the game, never loading anything ----------

local function loaded(self: any, name: string): any
	return rawget(self.J, name)
end

local function nameOf(self: any, obj: any): string?
	local Class = self.J.Class
	if type(obj) ~= "table" then
		return nil
	end
	if rawget(obj, "__fullName") ~= nil then
		return obj.__name
	end
	local cls = Class.of(obj)
	return if cls ~= nil then cls.__name else nil
end

function Tap:emit(kind: string, detail: string?, n: number?)
	pcall(self.out, kind, detail, n)
end

function Tap:first(name: string)
	if not self.firsts[name] then
		self.firsts[name] = true
		pcall(self.out, "first", name)
	end
end

local function hero(self: any): any
	local Dungeon = loaded(self, "Dungeon")
	return if Dungeon ~= nil then Dungeon.hero else nil
end

local function heroClass(h: any): string?
	local ok, name = pcall(function()
		return h.heroClass:name()
	end)
	return if ok and type(name) == "string" then name else nil
end

local function slot(self: any): number
	local G = loaded(self, "GamesInProgress")
	return if G ~= nil and type(G.curSlot) == "number" then G.curSlot else 0
end

-- ---------- the wraps ----------

-- f wrapped so that after(results, args...) runs once the original has returned, its results
-- passed through untouched; an error in after() is swallowed, an error in the original is not
local function wrap(original: any, after: any): any
	return function(...: any): ...any
		local r = table.pack(original(...))
		pcall(after, r, ...)
		return unpack(r, 1, r.n)
	end
end

-- a run starts (a new one) or goes on (a saved one loaded): the trackers start from where it is
function Tap:startRun(isNew: boolean)
	local Statistics = loaded(self, "Statistics")
	local h = hero(self)
	self.run = {
		start = self.clock(),
		deep = if isNew or Statistics == nil then 0 else Statistics.deepestFloor or 0,
		lvl = if h ~= nil then h.lvl or 1 else 1,
		kills = if Statistics ~= nil then Statistics.enemiesSlain or 0 else 0,
		now0 = nil,
		boss = nil,
		npcs = {},
	}
end

-- Hero.die has run: a blessed ankh raised the hero, an unblessed one waits in WndResurrect, or the
-- hero died (the death may wait for a revive for Robux: Revive.pending)
function Tap:death(h: any, cause: any)
	local Revive = loaded(self, "Revive")
	local WndResurrect = loaded(self, "WndResurrect")
	local name = nameOf(self, cause) or "unknown"
	if (Revive == nil or Revive.pending == nil) and (h.HP or 0) > 0 then
		self:emit("ankh", "blessed:" .. name)
		return
	end
	if (Revive == nil or Revive.pending == nil) and WndResurrect ~= nil and WndResurrect.instance ~= nil then
		self:emit("ankh", "resurrect:" .. name)
		return
	end
	local Dungeon, Statistics = loaded(self, "Dungeon"), loaded(self, "Statistics")
	pcall(self.out, "death", {
		cause = string.sub(name, 1, 40),
		depth = if Dungeon then Dungeon.depth else nil,
		lvl = h.lvl,
		turn = if Statistics then math.floor(Statistics.duration or 0) else nil,
		cls = heroClass(h),
	})
	self:first("death")
end

-- each target: the module in J, its function, and what is said after it ran
local function targets(self: any): { any }
	local F = self.Format
	return {
		{
			"Window",
			"init",
			function(_r: any, w: any)
				local count = 0
				for _ in self.windows do
					count += 1
				end
				if count < 50 then
					self.windows[w] = { name = nameOf(self, w) or "Window", made = self.clock() }
				end
			end,
		},
		{
			"Item",
			"collect",
			function(r: any, item: any, container: any)
				-- once per pickup: the outermost call is the one into the hero's backpack (a call
				-- with no container calls it, a bag's is inside it); the starting kit is collected
				-- before GameScene and is not counted
				local h = hero(self)
				if
					r[1] == true
					and h ~= nil
					and container ~= nil
					and h.belongings ~= nil
					and container == h.belongings.backpack
					and self.sceneName == "GameScene"
				then
					local name = nameOf(self, item)
					if name ~= nil then
						self:emit("item", F.detail(name))
						self:first("item")
					end
				end
			end,
		},
		{
			"Item",
			"execute",
			function(_r: any, item: any, h: any, action: any)
				-- execute(hero) runs execute(hero, defaultAction): only the call with the action counts
				if action ~= nil and h ~= nil and h == hero(self) then
					local name = nameOf(self, item)
					if name ~= nil and type(action) == "string" then
						self:emit("use", F.detail(name .. "/" .. action))
					end
				end
			end,
		},
		{
			"Hero",
			"die",
			function(_r: any, h: any, cause: any)
				self:death(h, cause)
			end,
			-- a death that already waits for a revive is not a new one
			function(h: any): boolean
				local Revive = loaded(self, "Revive")
				return h == hero(self) and (Revive == nil or Revive.pending == nil)
			end,
		},
		{
			"Dungeon",
			"init",
			function()
				self:startRun(true)
				local h = hero(self)
				self:emit("newgame", if h then heroClass(h) else nil, slot(self))
				self:first("newgame")
			end,
		},
		{
			"Dungeon",
			"win",
			function(_r: any, cause: any)
				local Dungeon = loaded(self, "Dungeon")
				self:emit("win", F.detail(nameOf(self, cause) or "Amulet"), if Dungeon then Dungeon.depth else nil)
				self:first("win")
			end,
		},
		{
			"Revive",
			"offer",
			function(r: any)
				if r[1] == true then
					local Revive = loaded(self, "Revive")
					local price = Revive.price()
					self:emit("revive", "offer:" .. Revive.step(), price)
				end
			end,
		},
		{
			"Revive",
			"buy",
			function()
				local Revive = loaded(self, "Revive")
				if Revive.prompting then
					self:emit("revive", "prompt:" .. Revive.step(), Revive.price())
				end
			end,
		},
		{
			"Revive",
			"revive",
			function(r: any)
				if r[1] == true then
					self:emit("revive", "bought", loaded(self, "Revive").count)
					self:first("revive")
				end
			end,
		},
		{
			"Revive",
			"settle",
			function(r: any)
				if r[1] == true and self.settling ~= nil then
					self:emit("revive", self.settling, loaded(self, "Revive").count + 1)
				end
				self.settling = nil
			end,
			function(): boolean
				local Revive = loaded(self, "Revive")
				-- named before the call: whether a death was waiting and was declined or its product
				-- went away (settleIfGone names it "gone")
				if Revive.pending ~= nil and not Revive.prompting and self.settling == nil then
					self.settling = "declined"
				end
				return true
			end,
		},
		{
			"Revive",
			"settleIfGone",
			function()
				self.settling = nil
			end,
			function(): boolean
				self.settling = "gone"
				return true
			end,
		},
		{
			"HeroPasses",
			"offers",
			function(r: any, heroName: any)
				if type(r[1]) == "table" and #r[1] > 0 and type(heroName) == "string" then
					self:emit("pass", F.detail("offer:" .. heroName), #r[1])
				end
			end,
		},
		{
			"HeroPasses",
			"buy",
			nil,
			nil,
			-- the purchase's answer, when it comes, is said too
			function(original: any): any
				return function(key: any, done: any, ...: any): ...any
					local k = if type(key) == "string" then key else "?"
					pcall(self.emit, self, "pass", F.detail("prompt:" .. k))
					return original(key, function(bought: boolean, ...: any): ...any
						pcall(self.emit, self, "pass", F.detail((if bought then "bought:" else "cancel:") .. k))
						return done(bought, ...)
					end, ...)
				end
			end,
		},
		-- a setting changed: SPDSettings keeps GameSettings.put in a local, so the preferences'
		-- own setters are watched, and only a value that changes is said (never the value)
		self:setting("putInteger"),
		self:setting("putLong"),
		self:setting("putBoolean"),
		self:setting("putString"),
		{
			"Messages",
			"setup",
			function(_r: any, l: any)
				local ok, code = pcall(function()
					return l:code()
				end)
				if ok and type(code) == "string" then
					self:emit("lang", F.detail(code))
				end
			end,
		},
		{
			"Game",
			"reportException",
			function(_r: any, err: any)
				local id = F.errorId(tostring(err), Tap.SKIP) or F.errorId(debug.traceback(), Tap.SKIP)
				if id ~= nil then
					pcall(self.out, "cerr", id)
				end
			end,
		},
	}
end

-- a target for one of the preferences' setters (GameSettings.MemoryPreferences)
function Tap:setting(field: string): any
	local F = self.Format
	return {
		"GameSettings.MemoryPreferences",
		field,
		nil,
		nil,
		function(original: any): any
			return function(prefs: any, key: any, val: any, ...: any): ...any
				local before = if type(prefs) == "table" and type(prefs.values) == "table"
					then prefs.values[key]
					else nil
				local r = table.pack(original(prefs, key, val, ...))
				pcall(function()
					if type(key) == "string" and prefs.values[key] ~= before then
						self:emit("set", F.detail(key))
					end
				end)
				return unpack(r, 1, r.n)
			end
		end,
	}
end

-- the module at a dotted path in J ("GameSettings.MemoryPreferences"), only once it is loaded
local function resolve(self: any, path: string): any
	local mod = nil
	for part in string.gmatch(path, "[^%.]+") do
		mod = if mod == nil then loaded(self, part) else rawget(mod, part)
		if type(mod) ~= "table" then
			return nil
		end
	end
	return mod
end

-- Wraps every target whose module the game has loaded; true once all are wrapped.
function Tap:install(): boolean
	if self.allWrapped then
		return true
	end
	local all = true
	for _, t in targets(self) do
		local modName, field, after, guard, custom = t[1], t[2], t[3], t[4], t[5]
		local id = modName .. "." .. field
		if self.wrapped[id] ~= nil then
			continue
		end
		local mod = resolve(self, modName)
		local original = if mod ~= nil then rawget(mod, field) else nil
		if type(original) ~= "function" then
			all = false
			continue
		end
		local f
		if custom ~= nil then
			f = custom(original)
		elseif guard ~= nil then
			f = function(...: any): ...any
				local okG, pass = pcall(guard, ...)
				if not (okG and pass) then
					return original(...)
				end
				local r = table.pack(original(...))
				pcall(after, r, ...)
				return unpack(r, 1, r.n)
			end
		else
			f = wrap(original, after)
		end
		mod[field] = f
		self.wrapped[id] = { mod = mod, field = field, original = original, wrapper = f }
	end
	self.allWrapped = all
	return all
end

-- Puts every wrapped function back (specs).
function Tap:uninstall()
	for _, w in self.wrapped do
		if rawget(w.mod, w.field) == w.wrapper then
			w.mod[w.field] = w.original
		end
	end
	table.clear(self.wrapped)
	self.allWrapped = false
end

-- ---------- once a frame: the scene and the windows ----------

local function interlevelMode(self: any): string?
	local I = loaded(self, "InterlevelScene")
	local ok, name = pcall(function()
		return I.mode:name()
	end)
	return if ok and type(name) == "string" then name else nil
end

function Tap:sceneChanged(scene: any)
	local name = nameOf(self, scene) or "none"
	self.scene = scene
	self.sceneName = name
	-- the windows of the scene that went are gone with it
	local now = self.clock()
	for _, w in self.open do
		local s = self.windows[w]
		if s ~= nil then
			self:emit("close", s.name, math.floor(now - s.opened))
			self.windows[w] = nil
		end
	end
	table.clear(self.open)
	local detail = name
	if name == "InterlevelScene" then
		local mode = interlevelMode(self)
		if mode ~= nil then
			detail = name .. "/" .. mode
		end
	end
	self:emit("scene", self.Format.detail(detail))
	if name == "TitleScene" then
		self:first("title")
	elseif name == "HeroSelectScene" then
		self:first("heroes")
	elseif name == "GameScene" then
		self:first("game")
	elseif name == "InterlevelScene" and interlevelMode(self) == "CONTINUE" then
		-- InterlevelScene's loader has run inside create(): the run is loaded
		self:startRun(false)
		local h = hero(self)
		self:emit("continue", if h then heroClass(h) else nil, slot(self))
		self:first("continue")
	end
end

function Tap:frame()
	self.frames += 1
	if not self.allWrapped and self.frames % 10 == 1 then
		self:install()
	end
	local Game = loaded(self, "Game")
	local inst = if Game ~= nil then Game.instance else nil
	local scene = if inst ~= nil then inst._scene else nil
	if scene ~= self.scene and scene ~= nil then
		self:sceneChanged(scene)
	end
	local now = self.clock()
	for w, s in self.windows do
		if s.opened == nil then
			if w.parent ~= nil then
				s.opened = now
				table.insert(self.open, w)
				self:emit("open", s.name)
			elseif now - s.made > 5 then
				-- made and never shown
				self.windows[w] = nil
			end
		elseif w.parent == nil or w.alive == false then
			self:emit("close", s.name, math.floor(now - s.opened))
			self.windows[w] = nil
			local i = table.find(self.open, w)
			if i then
				table.remove(self.open, i)
			end
		end
	end
end

-- the newest window still open, by class name
function Tap:topWindow(): string?
	local w = self.open[#self.open]
	if w == nil then
		return nil
	end
	local s = self.windows[w]
	return if s ~= nil then s.name else nil
end

-- ---------- once a second: the run ----------

local function boss(self: any, level: any): string
	local F = self.Format
	for _, m in level.mobs do
		local name = nameOf(self, m)
		if name ~= nil and F.BOSSES[name] then
			return name
		end
	end
	return "locked"
end

function Tap:poll()
	self:frame()
	if self.sceneName ~= "GameScene" then
		return
	end
	local Dungeon, Statistics, Actor = loaded(self, "Dungeon"), loaded(self, "Statistics"), loaded(self, "Actor")
	local h = hero(self)
	local level = if Dungeon ~= nil then Dungeon.level else nil
	if h == nil or level == nil or Statistics == nil then
		return
	end
	if self.run == nil then
		self:startRun(false)
	end
	local run = self.run
	-- the first turn: game time passing in GameScene
	if Actor ~= nil then
		local now = Actor.now()
		if run.now0 == nil then
			run.now0 = now
		elseif now > run.now0 then
			self:first("turn")
		end
	end
	-- floors reached for the first time this run, with the seconds since it started or was continued
	local deep = Statistics.deepestFloor or 0
	while run.deep < deep do
		run.deep += 1
		self:emit("floor", tostring(run.deep), math.floor(self.clock() - run.start))
		if run.deep == 2 then
			self:first("floor2")
		elseif run.deep == 3 then
			self:first("floor3")
		end
	end
	if (h.lvl or 1) > run.lvl then
		run.lvl = h.lvl
		self:emit("level", heroClass(h), run.lvl)
	end
	local kills = Statistics.enemiesSlain or 0
	if kills > run.kills then
		run.kills = kills
		self:first("kill")
	end
	-- a boss fight: the level locked behind the hero until the boss falls
	local depth = Dungeon.depth
	if level.locked == true and run.boss == nil then
		run.boss = { name = boss(self, level), at = self.clock(), depth = depth }
		self:emit("boss", "start:" .. run.boss.name, depth)
		self:first("boss")
	elseif run.boss ~= nil and (run.boss.depth ~= depth or level.locked ~= true) then
		if run.boss.depth == depth and h.HP > 0 then
			self:emit("boss", "end:" .. run.boss.name, math.floor(self.clock() - run.boss.at))
		end
		run.boss = nil
	end
	-- the quest givers and traders, the first time the hero sees each this run
	local F = self.Format
	local fov = level.heroFOV
	for _, m in level.mobs do
		local name = nameOf(self, m)
		if name ~= nil and F.NPCS[name] and not run.npcs[name] and fov ~= nil and fov[m.pos] then
			run.npcs[name] = true
			self:emit("npc", name, depth)
		end
	end
end

-- ---------- the stats row and the leave moment ----------

local function popcount(n: number): number
	local c = 0
	n = math.floor(n)
	while n > 0 do
		c += n % 2
		n = n // 2
	end
	return c
end

-- the row in BlackBoxFormat.SK's order after "t"
function Tap:stats(): { number }
	local F = self.Format
	local Dungeon, Statistics = loaded(self, "Dungeon"), loaded(self, "Statistics")
	local h = hero(self)
	local row = { F.indexOf(F.SCENES, self.sceneName), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, #self.open }
	if h ~= nil and Dungeon ~= nil and Statistics ~= nil then
		row[2] = F.indexOf(F.HEROES, heroClass(h))
		row[3] = Dungeon.depth or 0
		row[4] = Statistics.deepestFloor or 0
		row[5] = h.lvl or 0
		row[6] = h.HP or 0
		row[7] = h.HT or 0
		row[8] = Dungeon.gold or 0
		row[9] = math.floor(Statistics.duration or 0)
		row[10] = Statistics.enemiesSlain or 0
		row[11] = if Dungeon.daily
			then (if Dungeon.dailyReplay then 3 else 2)
			elseif (Dungeon.customSeedText or "") ~= "" then 1
			else 0
		row[12] = popcount(Dungeon.challenges or 0)
		row[13] = slot(self)
	end
	return row
end

-- what is on screen: { scene, wnd, depth }
function Tap:leave(): any
	local Dungeon = loaded(self, "Dungeon")
	local h = hero(self)
	return {
		scene = self.sceneName,
		wnd = self:topWindow(),
		depth = if h ~= nil and Dungeon ~= nil then Dungeon.depth else nil,
	}
end

return Tap
