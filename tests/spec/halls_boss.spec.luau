-- Yog-Dzewa, its six fists and the floors of the end (HallsBossLevel, LastLevel) against the compiled
-- original: tests/fixtures/halls_boss.txt, printed by tools/oracle/HallsBossOracle.java
-- (bash tools/oracle/run-halls-boss.sh). Each record replays one case and compares the results and,
-- where a generator is pushed, where it stands after (a probe Random.Int(1000)):
-- - yog, yognotice: the constructor under four seeds, the spawners alive and the challenge (the fist,
--   challenge and regular summons it draws from the floor's seed, its bundle), and notice();
-- - yogact: one turn in phases 1, 2, 4 and 5: the beams fired at the cells aimed last turn (on a
--   rooted hero or not), the beams aimed now, the cooldowns, the summon rotation with a fist about or
--   not;
-- - yogsummon: one turn with a summon due (once or several times): the spawn cell among the eight
--   around it (free, taken by rats, or by sheep it kills) with the hero south, west or east (ties
--   between cells as far from the hero), the summon cooldown per phase with a fist about or not, the
--   rotation of the regular summons (the oracle's RecLarva and RecYogRipper, given the sprite a scene
--   would give them);
-- - yogdmg, yogfist, yogfistdie, yogdie: damage in phases 0 to 4 (the phase gates, the fists it
--   calls, the locked floor's time), processFistDeath, the last fist's death, and its own death with
--   its minions about;
-- - yogaggro, yogview, yogrestore: aggro spread to its minions, updateVisibility, a bundle round
--   trip;
-- - fist, fistroll, fistact, fistzap, fistattack, fistcan, fistdmg: the six fists' constructors and
--   rolls, one turn of each on floor, water and grass, their zaps, doAttack in and out of melee,
--   canAttack, and damage from four kinds of source at three HP levels, beside Yog-Dzewa or not
--   (the soiled fist's grass, the rotting fist's bleeding, the rusted fist's deferred damage, the
--   bright and dark fists' teleport);
-- - bosslevel, bossunseal, bossrestore, lastlevel: Yog-Dzewa's floor made under four seeds, its
--   respawn cell, the seal when the hero steps in (Yog-Dzewa placed), the unseal and a save round
--   trip; the Amulet's floor made, its respawn cell and updateCellFlags.
--
-- The test level is halls_mobs.spec's with an exit at 10,2, Yog-Dzewa at 10,5 (as on its floor) and
-- the hero at 10,12 with 500 HP; floors are at depth 25. With no scene, GameScene.add puts a summon
-- on the level but not among the actors, so the summons of one turn share a cell (in the original
-- and here alike). Not reached headless: the boss-slain banner (Yog-Dzewa dies with the hero at 0
-- HP); the custom tilemaps' create(), which needs textures. The oracle's Beam is a stub with no
-- texture; the port's rays are made and handed to a sprite parent that keeps nothing.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
-- the armor abilities Char, Mob and Hero reach through J.opt, loaded before any fake below goes in
for _, n in { "PowerOfMany", "Challenge", "Feint", "ElementalStrike", "AscendedForm", "NaturesPower", "SpiritHawk" } do
	local _ = J[n]
end
local noScene = require("../lib/no_scene")
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32
local Json = J.Json

local Random = J.Random
local Dungeon = J.Dungeon
local Terrain = J.Terrain
local Actor = J.Actor

local W, H = 20, 20

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local records: { [string]: { { string } } } = {}
local lines: { [string]: { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/halls_boss.txt"), "[^\r\n]+") do
	local w = {}
	for t in string.gmatch(line, "%S+") do
		table.insert(w, t)
	end
	records[w[1]] = records[w[1]] or {}
	table.insert(records[w[1]], w)
	lines[w[1]] = lines[w[1]] or {}
	table.insert(lines[w[1]], line)
end

-- the first value of each key: a record holds a case's settings before its results, some by the same name
local function kv(w: { string }, from: number): { [string]: string }
	local out = {}
	for i = from, #w do
		local k, v = string.match(w[i], "^([^=]+)=(.*)$")
		if k and out[k] == nil then
			out[k] = v
		end
	end
	return out
end

local function simple(c: any): string
	local n = Class.name(c)
	return string.match(n, "([^%.%$]+)$") or n
end

-- a Json value as plain tables
local function plain(v: any): any
	if type(v) == "table" and Class.isA(v, Json.Object) then
		local out = {}
		for _, k in v:keys() do
			out[k] = plain(v:opt(k))
		end
		return out
	elseif type(v) == "table" and Class.isA(v, Json.Array) then
		local out = {}
		for i = 0, v:length() - 1 do
			out[i + 1] = plain(v:opt(i))
		end
		return out
	elseif v == Json.NULL then
		return nil
	end
	return v
end

local function same(a: any, b: any, path: string): string?
	if type(a) == "number" and type(b) == "number" then
		return if a == b or f32(a) == f32(b) then nil else `{path}: {a} ~= {b}`
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return if a == b then nil else `{path}: {tostring(a)} ~= {tostring(b)}`
	end
	for k, v in a do
		local d = same(v, b[k], `{path}.{k}`)
		if d then
			return d
		end
	end
	for k in b do
		if a[k] == nil then
			return `{path}.{k}: missing`
		end
	end
	return nil
end

local function bundleText(m: any): string
	local b = Class.make(J.Bundle)
	m:storeInBundle(b)
	return b:toString()
end

local function sameBundle(got: string, want: string, where: string)
	local d = same(plain(Json.decode(want)), plain(Json.decode(got)), "bundle")
	check(d == nil, `{where}: {d}`)
end

local function probe(): number
	local next = Random.Int(1000)
	Random.popGenerator()
	return next
end

local function stateTag(m: any): string
	if m.state == m.SLEEPING then
		return "SLEEPING"
	elseif m.state == m.HUNTING then
		return "HUNTING"
	elseif m.state == m.WANDERING then
		return "WANDERING"
	elseif m.state == m.FLEEING then
		return "FLEEING"
	elseif m.state == m.PASSIVE then
		return "PASSIVE"
	end
	return "?"
end

local function sortedNames(set: any): string
	local out = {}
	for _, c in set do
		table.insert(out, simple(c))
	end
	table.sort(out)
	return table.concat(out, ",")
end

local function buffsOf(ch: any): string
	local out = {}
	for _, b in ch:buffs() do
		table.insert(out, simple(Class.of(b)) .. ":" .. Jm.round(f32(f32(b:cooldown()) * 100)))
	end
	table.sort(out)
	return table.concat(out, ",")
end

-- ---------------- the test level, the sprites and the hero ----------------

local LOG: { string } = {}
local function log(s: string)
	table.insert(LOG, s)
end
local function logText(): string
	return table.concat(LOG, ";")
end

local function noop() end

-- the oracle's RecSprite: a MobSprite with a Group for a parent, never visible, logging some calls;
-- alive as a Gizmo is, so buffs announce themselves
local function fakeSprite(kind: string?): any
	local s: any = { visible = false, alive = true, exists = true }
	s.parent = {
		add = noop,
		addToFront = noop,
		bringToFront = noop,
		recycle = function(_self: any, c: any): any
			return Class.make(c)
		end,
	}
	for _, m in
		{
			"showAlert",
			"hideAlert",
			"showInvestigate",
			"hideInvestigate",
			"hideLost",
			"add",
			"remove",
			"flash",
			"bloodBurstA",
			"interruptMotion",
			"burst",
			"showSleep",
			"hideSleep",
			"operate",
			"kill",
			"link",
			"resetColor",
			"processStateRemoval",
			"fall",
		}
	do
		s[m] = noop
	end
	function s:showStatusWithIcon(_color: number, text: string)
		log("status " .. text)
	end
	function s:showStatus(_color: number, text: string)
		log("status " .. text)
	end
	function s:place(c: number)
		log("place " .. c)
	end
	function s:move(from: number, to: number)
		log("move " .. from .. " " .. to)
	end
	function s:zap(c: number)
		log("zap " .. c)
	end
	function s:attack(c: number)
		log("attack " .. c)
	end
	-- the Eye's and the RipperDemon's sprites are their own classes in the oracle, with more calls logged
	function s:turnTo(from: number, to: number)
		if kind == "eye" then
			log("turn " .. from .. " " .. to)
		end
	end
	function s:idle()
		if kind == "eye" then
			log("idle")
		end
	end
	function s:showLost()
		if kind == "ripper" then
			log("lost")
		end
	end
	function s:charge(c: number)
		log("charge " .. c)
	end
	function s:leapPrep(c: number)
		log("prep " .. c)
	end
	-- jump(from, to, callback) and jump(from, to, height, duration, callback): it lands at once
	function s:jump(from: number, to: number, a: any, duration: number?, callback: any?)
		log("jump " .. from .. " " .. to)
		local cb = if duration == nil then a else callback
		cb()
	end
	function s:die()
		log("die")
	end
	s.emitter = function()
		return Class.make(J.Emitter)
	end
	s.centerEmitter = s.emitter
	s.bottomEmitter = s.emitter
	s.center = function()
		return Class.make(J.PointF)
	end
	function s:alpha(a: number?): number?
		if a == nil then
			return self._alpha or 1
		end
		self._alpha = a
		return nil
	end
	s.isVisible = function(self: any): boolean
		return self.visible
	end
	return s
end

local heapSprite: any = {}
function heapSprite:drop(from: number?)
	log(if from == nil then "sprite drop" else "sprite drop " .. from)
end

local function cell(x: number, y: number): number
	return x + y * W
end

local function makeLevel(walls: { number }?): any
	local l = Class.make(J.HallsLevel)
	l.transitions = Class.make(J.ArrayList)
	l.mobs = Class.make(J.HashSet)
	l.heaps = Class.make(J.SparseArray)
	l.blobs = Class.make(J.HashMap)
	l.plants = Class.make(J.SparseArray)
	l.traps = Class.make(J.SparseArray)
	l.customTiles = Class.make(J.ArrayList)
	l.customTerrain = Class.make(J.ArrayList)
	l.customWalls = Class.make(J.ArrayList)
	l:setSize(W, H)
	for i = 0, l:length() - 1 do
		local x, y = i % W, i // W
		l.map[i] = if x == 0 or y == 0 or x == W - 1 or y == H - 1 then Terrain.WALL else Terrain.EMPTY
	end
	for _, c in walls or {} do
		l.map[c] = Terrain.WALL
	end
	l:buildFlagMaps()
	l:cleanWalls()
	local room = Class.make(J.EmptyRoom)
	room:set(0, 0, W - 1, H - 1)
	l._rooms = Class.make(J.ArrayList)
	l._rooms:add(room)
	l.drop = function(_self: any, item: any, c: number): any
		log(string.format("drop %sx%d %d", simple(Class.of(item)), item:quantity(), c))
		return { sprite = heapSprite }
	end
	Dungeon.level = l
	return l
end

local function newHero(pos: number): any
	local hero = Class.make(J.Hero)
	hero.heroClass = J.HeroClass.WARRIOR
	hero.lvl = 30
	hero.pos = pos
	hero.sprite = fakeSprite()
	hero.fieldOfView = J.JArray.new(W * H, false)
	Dungeon.hero = hero
	Actor.add(hero)
	return hero
end

local function place(m: any, pos: number): any
	m.pos = pos
	m.sprite = fakeSprite(if Class.isA(m, J.Eye) then "eye" elseif Class.isA(m, J.RipperDemon) then "ripper" else nil)
	m.fieldOfView = J.JArray.new(W * H, false)
	Dungeon.level.mobs:add(m)
	Actor.add(m)
	return m
end

local function fov(m: any)
	m.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
	Dungeon.level:updateFieldOfView(m, m.fieldOfView)
end

-- a fresh level and hero, nothing acting
local function world(walls: { number }?): any
	Actor.clear()
	local l = makeLevel(walls)
	newHero(cell(17, 17))
	table.clear(LOG)
	return l
end

-- a rat that does not die from what a record does to it
local function target(pos: number): any
	local r = place(Class.make(J.Rat), pos)
	r.HT = 500
	r.HP = 500
	return r
end

-- ---------------- the environment of a case ----------------

local function trim(s: string): string
	return (string.gsub(s, "^%s+", ""):gsub("%s+$", ""))
end

local listener = function(text: string): boolean
	log("glog " .. trim(text))
	return false
end

-- the oracle's game: no scene up (Level.drop asks Game.scene()), a bare cell selector, a camera to
-- shake, the stub CellEmitter, badges loaded, the GLog lines logged, at depth 25, game seed 1
local function env(test: () -> ()): () -> ()
	return function()
		local saved = {
			hero = Dungeon.hero,
			level = Dungeon.level,
			depth = Dungeon.depth,
			challenges = Dungeon.challenges,
			seed = Dungeon.seed,
		}
		local camera = J.Camera.main
		local game = J.Game.instance
		J.Game.instance = {}
		local putSelector = noScene.cellSelector(J)
		local putEmitter = noScene.quietCellEmitter(J)
		J.Camera.main = Class.make(J.Camera, 0, 0, 100, 100, 1)
		J.Badges.loadGlobal()
		J.GLog.update:add(listener)
		Dungeon.challenges = 0
		Dungeon.depth = 25
		Dungeon.seed = 1
		J.Game.versionCode = 932
		world()
		local ok, err = xpcall(test, debug.traceback)
		J.GLog.update:remove(listener)
		putEmitter()
		putSelector()
		J.Game.instance = game
		J.Camera.main = camera
		for k, v in saved do
			Dungeon[k] = v
		end
		J.Statistics.spawnersAlive = 0
		J.BossHealthBar.boss = nil
		J.BossHealthBar.bleed(false)
		Actor.clear()
		J.Random.resetGenerators()
		if not ok then
			error(err, 0)
		end
	end
end

local function same_(got: string, want: string)
	check(got == want, string.format("\n got  %s\n want %s", got, want))
end

local tests = {}

local function time(a: any): number
	return Jm.round(f32(f32(a:cooldown()) * 100))
end

-- Double.toString of a float, as the oracle prints one
local function fs_(x: number): string
	return Jm.dstr(f32(x))
end

-- every mob on the level but the given one, sorted, as Class@cell:STATE
local function mobsOf(skip: any): string
	local out = {}
	for _, m in Dungeon.level.mobs do
		if m ~= skip then
			table.insert(out, simple(Class.of(m)) .. "@" .. m.pos .. ":" .. stateTag(m))
		end
	end
	table.sort(out)
	return if #out == 0 then "-" else table.concat(out, ",")
end

local EXIT = cell(10, 2)
local YOG = EXIT + 3 * W
local HERO = cell(10, 12)

-- the test level with an exit at 10,2, the hero at 10,12 with 500 HP, no boss on the health bar
local function bossWorld(walls: { number }?): any
	local l = world(walls)
	local LevelTransition = J.LevelTransition
	l.transitions:add(Class.make(LevelTransition, l, EXIT, LevelTransition.Type.REGULAR_EXIT))
	Dungeon.hero.pos = HERO
	Dungeon.hero.HT = 500
	Dungeon.hero.HP = 500
	J.Statistics.spawnersAlive = 0
	J.Statistics.bossScores = J.JArray.new(5, 0)
	J.BossHealthBar.boss = nil
	J.BossHealthBar.bleed(false)
	return l
end

-- made under a generator of its own, as the oracle makes it
local function yog(): any
	Random.pushGenerator(5)
	local y = Class.make(J.YogDzewa)
	Random.popGenerator()
	return place(y, YOG)
end

local function names(list: any): string
	local out = {}
	for _, c in list do
		table.insert(out, simple(c))
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

local function ints(list: any): string
	local out = {}
	for _, c in list do
		table.insert(out, tostring(c))
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

local function yogState(y: any): string
	return `phase={y.phase} acd={fs_(y.abilityCooldown)} scd={fs_(y.summonCooldown)} targeted={ints(y.targetedCells)}`
end

-- a record line without its bundle, and the bundle
local function split(line: string): (string, string)
	local head, bundle = string.match(line, "^(.-) bundle=(.*)$")
	return head :: string, bundle :: string
end

tests["Yog-Dzewa's constructor draws its summons as the original's"] = env(function()
	check(#records.yog == 24, "yog records")
	for i, w in records.yog do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local alive, chal = tonumber(want.alive) :: number, tonumber(want.chal) :: number
		Dungeon.seed = seed
		Dungeon.depth = 25
		Dungeon.challenges = chal
		J.Statistics.spawnersAlive = alive
		Random.pushGenerator(seed * 7)
		local y = Class.make(J.YogDzewa)
		local next = probe()
		local head, bundle = split(lines.yog[i])
		same_(
			`yog {seed} alive={alive} chal={chal} fists={names(y.fistSummons)} challenge={names(y.challengeSummons)} regular={names(
				y.regularSummons
			)} HP={y.HP} EXP={y.EXP} view={y.viewDistance} state={stateTag(y)} next={next}`,
			head
		)
		sameBundle(bundleText(y), bundle, `yog {seed} {alive} {chal}`)
	end
	Dungeon.challenges = 0
	Dungeon.seed = 1
end)

tests["Yog-Dzewa's notice and turns are the original's"] = env(function()
	check(#records.yognotice == 3, "yognotice records")
	for i, w in records.yognotice do
		local seed = tonumber(w[2]) :: number
		bossWorld()
		local y = yog()
		Random.pushGenerator(seed)
		y:notice()
		local first = yogState(y)
		y:notice()
		local next = probe()
		same_(
			`yognotice {seed} {first} then {yogState(y)} assigned={J.BossHealthBar.isAssigned()} [{logText()}] next={next}`,
			lines.yognotice[i]
		)
	end
	check(#records.yogact == 180, "yogact records")
	for i, w in records.yogact do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local phase = tonumber(want.phase) :: number
		local acd, scd = tonumber(want.acd) :: number, tonumber(want.scd) :: number
		local pre, fist = tonumber(want.pre) :: number, want.fist == "true"
		bossWorld()
		J.Statistics.spawnersAlive = 2
		local y = yog()
		y.phase = phase
		y.HP = if phase == 5 then 50 else y.HT - 300 * (phase - 1) - 50
		y.abilityCooldown = f32(acd)
		y.summonCooldown = f32(scd)
		if pre > 0 then
			y.targetedCells:add(HERO)
		end
		Dungeon.hero.rooted = pre == 2
		if fist then
			place(Class.make(J.YogFist.BurningFist), cell(3, 10))
		end
		if scd <= 0 then
			for _, n in J.PathFinder.NEIGHBOURS8 do
				target(YOG + n)
			end
		end
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = y:act()
		local next = probe()
		same_(
			`yogact {seed} phase={phase} acd={want.acd} scd={want.scd} pre={pre} fist={fist} ret={ret} {yogState(y)} heroHP={Dungeon.hero.HP} score={J.Statistics.bossScores[4]} time={time(
				y
			)} regular={names(y.regularSummons)} mobs={mobsOf(y)} [{logText()}] next={next}`,
			lines.yogact[i]
		)
	end
	Dungeon.hero.rooted = false
end)

-- the cells around Yog-Dzewa, in PathFinder.NEIGHBOURS8's order: '.' free, 'r' a rat, 's' a sheep
local HEROES = { south = HERO, west = cell(3, 5), east = cell(17, 5) }

tests["Yog-Dzewa's summons are placed and timed as the original's"] = env(function()
	check(#records.yogsummon == 480, "yogsummon records")
	-- the oracle's RecLarva and RecYogRipper: the regular summons with the sprite a scene would give them
	local RecLarva = Class.new("HallsBossOracle$RecLarva", J.YogDzewa.Larva)
	function RecLarva:init()
		J.YogDzewa.Larva.init(self)
		self.sprite = fakeSprite()
	end
	local RecYogRipper = Class.new("HallsBossOracle$RecYogRipper", J.YogDzewa.YogRipper)
	function RecYogRipper:init()
		J.YogDzewa.YogRipper.init(self)
		self.sprite = fakeSprite("ripper")
	end
	local ok, err = pcall(function()
		for i, w in records.yogsummon do
			local seed = tonumber(w[2]) :: number
			local want = kv(w, 3)
			local phase, fist = tonumber(want.phase) :: number, want.fist == "true"
			local scd = tonumber(want.scd) :: number
			local around = want.cells
			bossWorld()
			Dungeon.hero.pos = HEROES[want.hero]
			J.Statistics.spawnersAlive = 2
			local y = yog()
			y.phase = phase
			y.HP = if phase == 5 then 50 else y.HT - 300 * (phase - 1) - 50
			y.abilityCooldown = 5
			y.summonCooldown = f32(scd)
			y.regularSummons:clear()
			y.regularSummons:add(RecLarva)
			y.regularSummons:add(RecYogRipper)
			y.regularSummons:add(RecLarva)
			if fist then
				place(Class.make(J.YogFist.BurningFist), cell(3, 10))
			end
			for k, n in J.PathFinder.NEIGHBOURS8 do
				local c = string.sub(around, k + 1, k + 1)
				if c == "r" then
					target(YOG + n)
				elseif c == "s" then
					place(Class.make(J.Sheep), YOG + n)
				end
			end
			table.clear(LOG)
			Random.pushGenerator(seed)
			local ret = y:act()
			local next = probe()
			same_(
				`yogsummon {seed} phase={phase} fist={fist} scd={want.scd} hero={want.hero} cells={around} ret={ret} {yogState(
					y
				)} time={time(y)} regular={names(y.regularSummons)} mobs={mobsOf(y)} [{logText()}] next={next}`,
				lines.yogsummon[i]
			)
		end
	end)
	Class.forget(RecLarva)
	Class.forget(RecYogRipper)
	if not ok then
		error(err, 0)
	end
end)

tests["Yog-Dzewa's damage, fists and death are the original's"] = env(function()
	check(#records.yogdmg == 36, "yogdmg records")
	for i, w in records.yogdmg do
		local want = kv(w, 2)
		local phase, dmg = tonumber(want.phase) :: number, tonumber(want.dmg) :: number
		local fist, lock = want.fist == "true", want.lock == "true"
		bossWorld()
		local y = yog()
		y.phase = phase
		y.HP = if phase == 0 then 1000 elseif phase < 4 then y.HT - 300 * (phase - 1) - 20 else 120
		y.abilityCooldown = 8
		y.summonCooldown = 2
		if fist then
			place(Class.make(J.YogFist.BurningFist), cell(3, 10))
		end
		if lock then
			J.Buff.affect(Dungeon.hero, J.LockedFloor)
		end
		table.clear(LOG)
		Random.pushGenerator(7)
		y:damage(dmg, {})
		local next = probe()
		local lf = Dungeon.hero:buff(J.LockedFloor)
		same_(
			`yogdmg phase={phase} dmg={dmg} fist={fist} lock={lock} HP={y.HP} {yogState(y)} view={Dungeon.level.viewDistance},{Dungeon.hero.viewDistance} left={if lf
					== nil
				then "-"
				else fs_(lf.left)} mobs={mobsOf(y)} [{logText()}] next={next}`,
			lines.yogdmg[i]
		)
	end
	check(#records.yogfist == 4, "yogfist records")
	for i, w in records.yogfist do
		local want = kv(w, 2)
		local phase, fist = tonumber(want.phase) :: number, want.fist == "true"
		bossWorld()
		local y = yog()
		y.phase = phase
		if fist then
			place(Class.make(J.YogFist.DarkFist), cell(3, 10))
		end
		y:processFistDeath()
		same_(
			`yogfist phase={phase} fist={fist} {yogState(y)} bleeding={J.BossHealthBar.isBleeding()} [{logText()}]`,
			lines.yogfist[i]
		)
	end
	do
		bossWorld()
		local y = yog()
		y.phase = 4
		local fist = place(Class.make(J.YogFist.RustedFist), cell(3, 10))
		Random.pushGenerator(3)
		fist:die(nil)
		local next = probe()
		same_(`yogfistdie {yogState(y)} mobs={mobsOf(y)} [{logText()}] next={next}`, lines.yogfistdie[1])
	end
	check(#records.yogdie == 6, "yogdie records")
	for i, w in records.yogdie do
		local want = kv(w, 2)
		local alive, chal = tonumber(want.alive) :: number, tonumber(want.chal) :: number
		bossWorld()
		Dungeon.challenges = chal
		J.Statistics.spawnersAlive = alive
		J.Statistics.qualifiedForBossChallengeBadge = true
		place(Class.make(J.YogDzewa.Larva), cell(5, 5))
		place(Class.make(J.YogDzewa.YogEye), cell(6, 6))
		place(Class.make(J.Eye), cell(7, 7))
		local y = yog()
		y.phase = 5
		y.HP = 0
		Dungeon.hero.HP = 0
		table.clear(LOG)
		Random.pushGenerator(9)
		y:die(nil)
		local next = probe()
		local S = J.Statistics
		same_(
			`yogdie alive={alive} chal={chal} mobs={mobsOf(nil)} spawners={S.spawnersAlive} score={S.bossScores[4]} qualified={S.qualifiedForBossChallengeBadge} view={Dungeon.level.viewDistance} locked={Dungeon.level.locked} [{logText()}] next={next}`,
			lines.yogdie[i]
		)
		Dungeon.challenges = 0
	end
end)

tests["Yog-Dzewa's aggro, sight and bundle are the original's"] = env(function()
	check(#records.yogaggro == 4, "yogaggro records")
	for i, w in records.yogaggro do
		local who = kv(w, 2).ch
		bossWorld()
		local y = yog()
		local near = place(Class.make(J.YogDzewa.Larva), YOG + 2)
		local mid = place(Class.make(J.YogDzewa.YogEye), YOG + 3 * W)
		local far = place(Class.make(J.YogDzewa.Larva), cell(10, 16))
		local plainEye = place(Class.make(J.Eye), YOG - 2)
		local ally = target(cell(14, 5))
		ally.alignment = J.Char.Alignment.ALLY
		local ch = if who == "hero"
			then Dungeon.hero
			elseif who == "larva" then near
			elseif who == "ally" then ally
			else nil
		y:aggro(ch)
		local out = {}
		for _, m in { near, mid, far, plainEye } do
			local e = m.enemy
			local name = if e == nil
				then "-"
				elseif e == Dungeon.hero then "hero"
				elseif e == near then "larva"
				elseif e == ally then "ally"
				else "?"
			table.insert(out, name .. ":" .. stateTag(m))
		end
		same_(`yogaggro ch={who} enemies={table.concat(out, ",")}`, lines.yogaggro[i])
	end
	check(#records.yogview == 24, "yogview records")
	for i, w in records.yogview do
		local want = kv(w, 2)
		local phase, dark, light = tonumber(want.phase) :: number, want.dark == "true", want.light == "true"
		bossWorld()
		Dungeon.challenges = if dark then J.Challenges.DARKNESS else 0
		if light then
			J.Buff.affect(Dungeon.hero, J.Light, 10)
		end
		Dungeon.hero.viewDistance = 9
		local y = yog()
		y.phase = phase
		y:updateVisibility(Dungeon.level)
		same_(
			`yogview phase={phase} dark={dark} light={light} view={Dungeon.level.viewDistance},{Dungeon.hero.viewDistance}`,
			lines.yogview[i]
		)
		Dungeon.challenges = 0
	end
	do
		bossWorld()
		Random.pushGenerator(5)
		local y = Class.make(J.YogDzewa)
		local b = Class.make(J.Bundle)
		y:storeInBundle(b)
		b:put("phase", 3)
		b:put("ability_cd", f32(4.5))
		b:put("summon_cd", f32(-2.25))
		b:put("fist_summons", J.JArray.of(J.YogFist.DarkFist))
		b:put("regular_summons", J.JArray.of(J.YogDzewa.Larva, J.YogDzewa.YogRipper))
		b:put("targeted_cells", J.JArray.of(44, 45))
		local back = Class.make(J.YogDzewa)
		Random.popGenerator()
		back:restoreFromBundle(b)
		local head, bundle = split(lines.yogrestore[1])
		same_(`yogrestore phase={back.phase}`, head)
		sameBundle(bundleText(back), bundle, "yogrestore")
	end
end)

local function fist(name: string): any
	return Class.make(J.YogFist[name .. "Fist"])
end

local function blobCells(type_: any): string
	local b = Dungeon.level.blobs:get(type_)
	local out = {}
	if b ~= nil then
		for i = 0, Dungeon.level:length() - 1 do
			if b.cur[i] > 0 then
				table.insert(out, i .. ":" .. b.cur[i])
			end
		end
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

local function around(c: number): string
	local out = {}
	for _, n in J.PathFinder.NEIGHBOURS9 do
		table.insert(out, tostring(Dungeon.level.map[c + n]))
	end
	return table.concat(out, ",")
end

local function paint(l: any, c: number, terrain: number)
	for _, n in J.PathFinder.NEIGHBOURS9 do
		l.map[c + n] = terrain
	end
	l:buildFlagMaps()
	l:cleanWalls()
end

local function ground(l: any, at: number, g: string)
	if g == "water" then
		paint(l, at, Terrain.WATER)
	elseif g == "grass" then
		paint(l, at, Terrain.GRASS)
	end
end

tests["the fists' constructors, rolls, turns and zaps are the original's"] = env(function()
	check(#records.fist == 12, "fist records")
	for i, w in records.fist do
		local seed, name = tonumber(w[2]) :: number, w[3]
		Random.pushGenerator(seed)
		local m = fist(name)
		local next = probe()
		local props = {}
		for _, p in m._properties do
			table.insert(props, p:name())
		end
		table.sort(props)
		local sprite = string.match(Class.name(m.spriteClass), "([^%.]+)$")
		local head, bundle = split(lines.fist[i])
		same_(
			`fist {seed} {name} HP={m.HP} def={m._defenseSkill} EXP={m.EXP} maxLvl={m.maxLvl} props={table.concat(
				props,
				","
			)} imm={sortedNames(m.immunities)} res={sortedNames(m.resistances)} state={stateTag(m)} view={m.viewDistance} melee={m.canRangedInMelee} sprite={sprite} next={next}`,
			head
		)
		sameBundle(bundleText(m), bundle, `fist {seed} {name}`)
	end
	check(#records.fistroll == 12, "fistroll records")
	for i, w in records.fistroll do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local m = fist(name)
		Random.pushGenerator(seed)
		local dmg, dr = {}, {}
		for k = 1, 5 do
			dmg[k] = m:damageRoll()
		end
		local acc = m:attackSkill(nil)
		for k = 1, 5 do
			dr[k] = m:drRoll()
		end
		local next = probe()
		same_(
			`fistroll {seed} {name} dmg={table.concat(dmg, ",")} acc={acc} dr={table.concat(dr, ",")} next={next}`,
			lines.fistroll[i]
		)
	end
	check(#records.fistact == 54, "fistact records")
	for i, w in records.fistact do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local g = kv(w, 4).ground
		local l = bossWorld()
		local at = cell(5, 10)
		ground(l, at, g)
		local m = place(fist(name), at)
		m.HP = 200
		m.rangedCooldown = 5
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = m:act()
		local next = probe()
		same_(
			`fistact {seed} {name} ground={g} ret={ret} pos={m.pos} HP={m.HP} ranged={fs_(m.rangedCooldown)} around={around(
				at
			)} fire={blobCells(J.Fire)} gas={blobCells(J.ToxicGas)} [{logText()}] next={next}`,
			lines.fistact[i]
		)
	end
	check(#records.fistzap == 54, "fistzap records")
	for i, w in records.fistzap do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local g = kv(w, 4).ground
		local l = bossWorld()
		local at = cell(5, 14)
		ground(l, at, g)
		local m = place(fist(name), cell(5, 10))
		local r = target(at)
		m.enemy = r
		table.clear(LOG)
		Random.pushGenerator(seed)
		m:zap()
		local next = probe()
		same_(
			`fistzap {seed} {name} ground={g} HP={r.HP} buffs={buffsOf(r)} around={around(at)} fire={blobCells(J.Fire)} gas={blobCells(
				J.ToxicGas
			)} time={time(m)} [{logText()}] next={next}`,
			lines.fistzap[i]
		)
	end
	check(#records.fistattack == 48, "fistattack records")
	for i, w in records.fistattack do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local want = kv(w, 4)
		local dx, rc = tonumber(want.dx) :: number, tonumber(want.ranged) :: number
		bossWorld()
		local m = place(fist(name), cell(5, 10))
		local r = target(cell(5 + dx, 10))
		m.enemy = r
		m.rangedCooldown = f32(rc)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = m:doAttack(r)
		local next = probe()
		same_(
			`fistattack {seed} {name} dx={dx} ranged={want.ranged} ret={ret} after={fs_(m.rangedCooldown)} HP={r.HP} buffs={buffsOf(
				r
			)} time={time(m)} [{logText()}] next={next}`,
			lines.fistattack[i]
		)
	end
	check(#records.fistcan == 16, "fistcan records")
	for i, w in records.fistcan do
		local name = w[2]
		local x, y = string.match(w[3], "^(%d+),(%d+)$")
		local rc = kv(w, 4).ranged
		bossWorld({ cell(7, 10) })
		local m = place(fist(name), cell(5, 10))
		local r = target(cell(tonumber(x) :: number, tonumber(y) :: number))
		m.rangedCooldown = f32(tonumber(rc) :: number)
		fov(m)
		same_(`fistcan {name} {w[3]} ranged={rc} ret={m:canAttack(r)}`, lines.fistcan[i])
	end
end)

tests["the fists' damage is the original's"] = env(function()
	check(#records.fistdmg == 168, "fistdmg records")
	for i, w in records.fistdmg do
		local name = w[2]
		local want = kv(w, 3)
		local hp, near, grass = tonumber(want.hp) :: number, want.near == "true", tonumber(want.grass) :: number
		local l = bossWorld()
		local at = if near then YOG + 1 else cell(5, 10)
		for g = 0, grass - 1 do
			l.map[at + W - 1 + g] = Terrain.FURROWED_GRASS
		end
		l:buildFlagMaps()
		l:cleanWalls()
		J.Buff.affect(Dungeon.hero, J.Light, 10)
		local m = place(fist(name), at)
		m.HP = hp
		local src = if want.src == "burning"
			then Class.make(J.Burning)
			elseif want.src == "bleeding" then Class.make(J.Bleeding)
			elseif want.src == "deferred" then Class.make(J.Viscosity.DeferedDamage)
			else {}
		table.clear(LOG)
		Random.pushGenerator(51)
		m:damage(40, src)
		local next = probe()
		same_(
			`fistdmg {name} src={want.src} hp={hp} near={near} grass={grass} HP={m.HP} pos={m.pos} state={stateTag(m)} buffs={buffsOf(
				m
			)} hero={buffsOf(Dungeon.hero)} [{logText()}] next={next}`,
			lines.fistdmg[i]
		)
	end
end)

local function flags(l: any, c: number): string
	return (if l.passable[c] then "p" else "-")
		.. (if l.solid[c] then "s" else "-")
		.. (if l.avoid[c] then "a" else "-")
		.. (if l.discoverable[c] then "d" else "-")
		.. (if l.visited[c] then "v" else "-")
end

tests["the floors of the end seal, unseal, save and flag as the original's"] = env(function()
	check(#records.bosslevel == 4, "bosslevel records")
	for i, w in records.bosslevel do
		local seed = tonumber(w[2]) :: number
		Actor.clear()
		Dungeon.seed = seed
		Dungeon.depth = 25
		J.Statistics.spawnersAlive = 0
		J.BossHealthBar.boss = nil
		local l = Class.make(J.HallsBossLevel)
		l:create()
		Dungeon.level = l
		local hero = newHero(l:entrance())
		hero.HT = 500
		hero.HP = 500
		hero.fieldOfView = J.JArray.new(l:length(), false)
		Random.pushGenerator(seed)
		local respawn = l:randomRespawnCell(nil)
		table.clear(LOG)
		hero.pos = l:entrance() - 2 * l:width()
		l:occupyCell(hero)
		local next = probe()
		local mobs = {}
		for _, m in l.mobs do
			table.insert(mobs, simple(Class.of(m)) .. "@" .. m.pos)
		end
		same_(
			`bosslevel {seed} respawn={respawn} entrance={l.map[l:entrance()]} exit={l.map[l:exit()]} locked={l.locked} view={l.viewDistance},{hero.viewDistance} mobs={table.concat(
				mobs
			)} [{logText()}] next={next}`,
			lines.bosslevel[i]
		)
		table.clear(LOG)
		l:unseal()
		same_(
			`bossunseal {seed} entrance={l.map[l:entrance()]} exit={l.map[l:exit()]} locked={l.locked} [{logText()}]`,
			lines.bossunseal[i]
		)
		local Bundle = J.Bundle
		local b = Class.make(Bundle)
		b:put("level", l)
		local text = Bundle.write(b)
		Actor.clear()
		local back = Bundle.read(text):get("level")
		same_(`bossrestore {seed} view={back.viewDistance} mobs={back.mobs:size()}`, lines.bossrestore[i])
	end
	check(#records.lastlevel == 2, "lastlevel records")
	for i, w in records.lastlevel do
		local seed = tonumber(w[2]) :: number
		Actor.clear()
		Dungeon.seed = seed
		Dungeon.depth = 26
		local LastLevel = J.LastLevel
		local l = Class.make(LastLevel)
		l:create()
		Dungeon.level = l
		local h = l.heaps:get(LastLevel.AMULET_POS)
		local hero = newHero(l:entrance())
		hero.fieldOfView = J.JArray.new(l:length(), false)
		Random.pushGenerator(seed)
		local respawn = l:randomRespawnCell(nil)
		local next = probe()
		local fl = {}
		local wd = l:width()
		for _, c in
			{
				l:entrance(),
				l:entrance() + wd,
				55 * wd + 2,
				55 * wd + 7,
				5 + 10 * wd,
				l:length() - 3,
				3 + 60 * wd,
				8 + 30 * wd,
			}
		do
			l.map[c] = Terrain.EMPTY
			l:updateCellFlags(c)
			table.insert(fl, c .. ":" .. flags(l, c))
		end
		same_(
			`lastlevel {seed} amulet={if h == nil then "-" else simple(Class.of(h:peek()))} respawn={respawn} view={l.viewDistance} flags={table.concat(
				fl,
				","
			)} next={next}`,
			lines.lastlevel[i]
		)
	end
	Dungeon.depth = 25
end)

return tests
