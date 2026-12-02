-- The halls mobs (Succubus, Eye, Scorpio, Acidic, DemonSpawner, RipperDemon and Yog-Dzewa's Larva,
-- YogRipper, YogEye and YogScorpio) against the compiled original: tests/fixtures/halls_mobs.txt,
-- printed by tools/oracle/HallsMobsOracle.java (bash tools/oracle/run-halls-mobs.sh). Each record
-- replays one case under the printed seed and compares the results and where the generator stands
-- after it (a probe Random.Int(1000)):
-- - mob, roll, chance, loot, drop, restore: the constructors under three seeds (fields, properties,
--   immunities, resistances, view distance, spawning weight, sprite class, bundle), damage, accuracy
--   and armour rolls with the attack delay, loot chances, createLoot (the eye's dew around it),
--   rollToDropLoot for a low and a high hero level, and a bundle round trip;
-- - succ, blink: the succubus' charm and its life drain into a shield in attackProc, and its blink
--   in getCloser towards a rat, an empty cell or a chasm, past walls, with its cooldown up or not;
-- - eyeaim, eye, eyedmg, eyehunt: the eye's canAttack (its beam's aim through walls), doAttack (the
--   charge, the death gaze through two rats and grass, or a melee attack while cooling down), the
--   quartered damage while charged and a charged eye's Hunting turn;
-- - scaim, sccloser, scaggro: the scorpio's ranged canAttack, its retreat while hunting and its aggro
--   only on what it sees; acid: the acidic scorpio's ooze on attack and defence;
-- - spawner, spdmg: one DemonSpawner turn on floors 21 to 24 (the ripper it spawns, its cooldown,
--   the ascension cap, no room to spawn) and its damage cap;
-- - ripper, leap: a hunting RipperDemon's turn (getting ready to leap, aiming beside a moving
--   target, walls in the way) and the leap the turn after (onto an ally, boxed in, rooted, to an
--   empty cell).
--
-- The test level is the oracle's: a 20 x 20 HallsLevel with walls around, one EmptyRoom over all of
-- it, and a drop() that logs what is dropped and gives a heap whose sprite logs drop(). Every
-- character has a sprite that shows nothing (never visible), so abilities are used at once, as when
-- nobody sees them; the oracle's sprites log status texts, places, moves, zaps, attacks and deaths
-- (the eye's also turns, idles and charges, the ripper's leap preparations and losses) and land a
-- jump at once, and so do these. The hero is a Warrior of level 30 at 17,17 who sees nothing. The
-- oracle's CellEmitter is tools/oracle/stubs-traps's, which starts nothing, as here.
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
for line in string.gmatch(fs.readFile("tests/fixtures/halls_mobs.txt"), "[^\r\n]+") do
	local w = {}
	for t in string.gmatch(line, "%S+") do
		table.insert(w, t)
	end
	records[w[1]] = records[w[1]] or {}
	table.insert(records[w[1]], w)
	lines[w[1]] = lines[w[1]] or {}
	table.insert(lines[w[1]], line)
end

local function kv(w: { string }, from: number): { [string]: string }
	local out = {}
	for i = from, #w do
		local k, v = string.match(w[i], "^([^=]+)=(.*)$")
		if k then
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

-- the text after "bundle=" on a record line
local function bundleOf(line: string): string
	return (string.match(line, " bundle=(.*)$")) :: string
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

local function lootOf(loot: any): string
	if loot == nil then
		return "null"
	elseif Class.isA(loot, J.Generator.Category) then
		return "cat:" .. loot:name()
	elseif rawget(loot, "__fullName") ~= nil then
		return "cls:" .. simple(loot)
	end
	return "item:" .. simple(Class.of(loot))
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

local CLASSES = {
	Succubus = "Succubus",
	Eye = "Eye",
	Scorpio = "Scorpio",
	Acidic = "Acidic",
	DemonSpawner = "DemonSpawner",
	RipperDemon = "RipperDemon",
	Larva = "YogDzewa$Larva",
	YogRipper = "YogDzewa$YogRipper",
	YogEye = "YogDzewa$YogEye",
	YogScorpio = "YogDzewa$YogScorpio",
}
local function make(name: string): any
	local path = CLASSES[name]
	local outer, inner = string.match(path, "^(.-)%$(.+)$")
	return Class.make(if outer then J[outer][inner] else J[path])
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
-- shake, the stub CellEmitter, badges loaded, the GLog lines logged, at depth 22
local function env(test: () -> ()): () -> ()
	return function()
		local saved = {
			hero = Dungeon.hero,
			level = Dungeon.level,
			depth = Dungeon.depth,
			challenges = Dungeon.challenges,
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
		Dungeon.depth = 22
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

local NAMES = {
	"Succubus",
	"Eye",
	"Scorpio",
	"Acidic",
	"DemonSpawner",
	"RipperDemon",
	"Larva",
	"YogRipper",
	"YogEye",
	"YogScorpio",
}

local function shieldOf(ch: any): number
	local b = ch:buff(J.Barrier)
	return if b == nil then 0 else b:shielding()
end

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

tests["the constructors, fields and bundles are the original's"] = env(function()
	check(#records.mob == 30, "mob records")
	for i, w in records.mob do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local want = kv(w, 4)
		Random.pushGenerator(seed)
		local m = make(name)
		local next = probe()
		local props = {}
		for _, p in m._properties do
			table.insert(props, p:name())
		end
		table.sort(props)
		local where = `{seed} {name}`
		check(tostring(m.HP) == want.HP and tostring(m.HT) == want.HT, where .. ": HP")
		check(tostring(m._defenseSkill) == want.def, where .. ": defense")
		check(tostring(m.EXP) == want.EXP and tostring(m.maxLvl) == want.maxLvl, where .. ": EXP, maxLvl")
		check(f32(m._lootChance) == f32(tonumber(want.lootChance) :: number), where .. ": lootChance")
		check(lootOf(m.loot) == want.loot, `{where}: loot {lootOf(m.loot)}, want {want.loot}`)
		check(table.concat(props, ",") == want.props, where .. ": properties")
		check(sortedNames(m.immunities) == want.imm, `{where}: immunities {sortedNames(m.immunities)}`)
		check(sortedNames(m.resistances) == want.res, `{where}: resistances {sortedNames(m.resistances)}`)
		check(f32(m.baseSpeed) == f32(tonumber(want.baseSpeed) :: number), where .. ": baseSpeed")
		check(tostring(m.flying) == want.flying, where .. ": flying")
		check(stateTag(m) == want.state, where .. ": state")
		check(tostring(m.viewDistance) == want.view, where .. ": view distance")
		check(f32(m:spawningWeight()) == f32(tonumber(want.weight) :: number), where .. ": spawning weight")
		local sprite = string.match(Class.name(m.spriteClass), "([^%.]+)$")
		check(sprite == want.sprite, `{where}: sprite {sprite}`)
		check(tostring(next) == want.next, where .. ": the generator after")
		sameBundle(bundleText(m), bundleOf(lines.mob[i]), where)
	end
end)

tests["damage, accuracy and armour rolls are the original's"] = env(function()
	check(#records.roll == 30, "roll records")
	for i, w in records.roll do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local m = make(name)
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
			`roll {seed} {name} dmg={table.concat(dmg, ",")} acc={acc} dr={table.concat(dr, ",")} delay={fs_(
				m:attackDelay()
			)} next={next}`,
			lines.roll[i]
		)
	end
end)

tests["loot chances, loot and drops are the original's"] = env(function()
	check(#records.chance == #NAMES, "chance records")
	for _, w in records.chance do
		local name, want = w[2], kv(w, 3)
		local got = make(name):lootChance()
		check(f32(got) == f32(tonumber(want.lootChance) :: number), `{name}: {got}`)
	end
	check(#records.loot == 56, "loot records")
	for i, w in records.loot do
		local seed, name = tonumber(w[2]) :: number, w[3]
		world({ cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5) })
		Random.pushGenerator(seed)
		J.Generator.fullReset()
		local m = make(name)
		m.pos = cell(5, 5)
		local item = m:createLoot()
		local next = probe()
		same_(
			`loot {seed} {name} item={simple(Class.of(item))} qty={item:quantity()} [{logText()}] next={next}`,
			lines.loot[i]
		)
	end
	check(#records.drop == 80, "drop records")
	for i, w in records.drop do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local lvl = tonumber(kv(w, 4).lvl) :: number
		world({ cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5) })
		Dungeon.hero.lvl = lvl
		Random.pushGenerator(seed)
		J.Generator.fullReset()
		local m = make(name)
		m.pos = cell(5, 5)
		m:rollToDropLoot()
		local next = probe()
		same_(`drop {seed} {name} lvl={lvl} [{logText()}] next={next}`, lines.drop[i])
	end
end)

tests["bundles round-trip as the original's"] = env(function()
	check(#records.restore == #NAMES, "restore records")
	for i, w in records.restore do
		local name = w[2]
		local m = make(name)
		local b = Class.make(J.Bundle)
		m:storeInBundle(b)
		b:put("HP", 3)
		b:put("blink_cd", 4)
		b:put("beamTarget", 77)
		b:put("beamCooldown", 2)
		b:put("beamCharged", true)
		b:put("spawn_cooldown", f32(12.5))
		b:put("spawn_recorded", true)
		b:put("last_enemy_pos", 55)
		b:put("leap_pos", 66)
		b:put("leap_cd", f32(1.5))
		local back = make(name)
		back:restoreFromBundle(b)
		sameBundle(bundleText(back), bundleOf(lines.restore[i]), name)
	end
end)

tests["the succubus' charm and drain are the original's"] = env(function()
	check(#records.succ == 48, "succ records")
	for i, w in records.succ do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local charmed = want.charmed == "true"
		local hp, dmg = tonumber(want.hp) :: number, tonumber(want.dmg) :: number
		world()
		local s = place(Class.make(J.Succubus), cell(5, 5))
		s.HP = hp
		local r = target(cell(5, 6))
		if charmed then
			J.Buff.affect(r, J.Charm, 5)
		end
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = s:attackProc(r, dmg)
		local next = probe()
		same_(
			`succ {seed} charmed={charmed} hp={hp} dmg={dmg} ret={ret} HP={s.HP} shield={shieldOf(s)} buffs={buffsOf(r)} [{logText()}] next={next}`,
			lines.succ[i]
		)
	end
end)

local BLINK_WALLS = {
	none = {},
	col9 = { cell(9, 3), cell(9, 4), cell(9, 5), cell(9, 6), cell(9, 7) },
}

tests["the succubus' blink is the original's"] = env(function()
	check(#records.blink == 144, "blink records")
	for i, w in records.blink do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local tx, ty = string.match(want.to, "^(%d+),(%d+)$")
		local cd = tonumber(want.cd) :: number
		local l = world(BLINK_WALLS[want.walls])
		local t = cell(tonumber(tx) :: number, tonumber(ty) :: number)
		if want.what == "chasm" then
			l.map[t] = Terrain.CHASM
			l:buildFlagMaps()
			l:cleanWalls()
		end
		local s = place(Class.make(J.Succubus), cell(5, 5))
		s.state = s.HUNTING
		if want.what == "rat" then
			target(t)
		end
		s.blinkCooldown = cd
		fov(s)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = s:getCloser(t)
		local next = probe()
		same_(
			`blink {seed} to={want.to} what={want.what} walls={want.walls} cd={cd} ret={ret} pos={s.pos} after={s.blinkCooldown} time={time(
				s
			)} [{logText()}] next={next}`,
			lines.blink[i]
		)
	end
end)

local EYE_WALLS = {
	none = {},
	["5,7"] = { cell(5, 7) },
	["7,7+6,5"] = { cell(7, 7), cell(6, 5) },
}

tests["the eye's aim, beam and gaze are the original's"] = env(function()
	check(#records.eyeaim == 72, "eyeaim records")
	for i, w in records.eyeaim do
		local x, y = string.match(w[2], "^(%d+),(%d+)$")
		local want = kv(w, 3)
		local cd, charged = tonumber(want.cd) :: number, want.charged == "true"
		world(EYE_WALLS[want.walls])
		local e = place(Class.make(J.Eye), cell(5, 5))
		local r = target(cell(tonumber(x) :: number, tonumber(y) :: number))
		e.beamCooldown = cd
		e.beamCharged = charged
		fov(e)
		local ret = e:canAttack(r)
		same_(
			`eyeaim {w[2]} walls={want.walls} cd={cd} charged={charged} ret={ret} target={e.beamTarget}`,
			lines.eyeaim[i]
		)
	end
	check(#records.eye == 64, "eye records")
	for i, w in records.eye do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local dy, cd = tonumber(want.dy) :: number, tonumber(want.cd) :: number
		local charged, grass = want.charged == "true", want.grass == "true"
		local l = world()
		if grass then
			l.map[cell(5, 6)] = Terrain.GRASS
			l:buildFlagMaps()
			l:cleanWalls()
		end
		local e = place(Class.make(J.Eye), cell(5, 5))
		local r = target(cell(5, 5 + dy))
		local behind = target(cell(5, 9))
		fov(e)
		e.enemy = r
		e:canAttack(r)
		e.beamCooldown = cd
		e.beamCharged = charged
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = e:doAttack(r)
		local next = probe()
		same_(
			`eye {seed} dy={dy} charged={charged} cd={cd} grass={grass} ret={ret} HP={r.HP},{behind.HP} now={e.beamCharged} after={e.beamCooldown} target={e.beamTarget} time={time(
				e
			)} map={l.map[cell(5, 6)]} [{logText()}] next={next}`,
			lines.eye[i]
		)
	end
	check(#records.eyedmg == 6, "eyedmg records")
	for i, w in records.eyedmg do
		local want = kv(w, 2)
		local charged, dmg = want.charged == "true", tonumber(want.dmg) :: number
		world()
		local e = place(Class.make(J.Eye), cell(5, 5))
		e.beamCharged = charged
		e:damage(dmg, {})
		same_(`eyedmg charged={charged} dmg={dmg} HP={e.HP}`, lines.eyedmg[i])
	end
	check(#records.eyehunt == 6, "eyehunt records")
	for i, w in records.eyehunt do
		local seed = tonumber(w[2]) :: number
		local inFov = kv(w, 3).fov == "true"
		world()
		local e = place(Class.make(J.Eye), cell(5, 5))
		e.state = e.HUNTING
		local r = target(cell(5, 8))
		fov(e)
		e.enemy = r
		e:canAttack(r)
		e.beamCharged = true
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = e.state:act(inFov, false)
		local next = probe()
		same_(
			`eyehunt {seed} fov={inFov} ret={ret} HP={r.HP} now={e.beamCharged} seen={e.enemySeen} [{logText()}] next={next}`,
			lines.eyehunt[i]
		)
	end
end)

tests["the scorpios' aim, retreat, aggro and ooze are the original's"] = env(function()
	check(#records.scaim == 10, "scaim records")
	for i, w in records.scaim do
		local x, y = string.match(w[2], "^(%d+),(%d+)$")
		local walls = kv(w, 3).walls
		world(if walls == "none" then {} else { cell(7, 5) })
		local s = place(Class.make(J.Scorpio), cell(5, 5))
		local r = target(cell(tonumber(x) :: number, tonumber(y) :: number))
		fov(s)
		same_(`scaim {w[2]} walls={walls} ret={s:canAttack(r)}`, lines.scaim[i])
	end
	check(#records.sccloser == 16, "sccloser records")
	for i, w in records.sccloser do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local dx, seen = tonumber(want.dx) :: number, want.seen == "true"
		world()
		local s = place(Class.make(J.Scorpio), cell(8, 8))
		s.state = if want.state == "HUNTING" then s.HUNTING else s.WANDERING
		local r = target(cell(8 + dx, 8))
		fov(s)
		s.enemy = r
		s.enemySeen = seen
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = s:getCloser(r.pos)
		local next = probe()
		same_(
			`sccloser {seed} dx={dx} seen={seen} state={want.state} ret={ret} pos={s.pos} [{logText()}] next={next}`,
			lines.sccloser[i]
		)
	end
	check(#records.scaggro == 2, "scaggro records")
	for i, w in records.scaggro do
		local inFov = kv(w, 2).fov == "true"
		world({ cell(7, 5), cell(7, 4), cell(7, 6) })
		local s = place(Class.make(J.Scorpio), cell(5, 5))
		local r = target(if inFov then cell(5, 8) else cell(9, 5))
		fov(s)
		s:aggro(r)
		same_(`scaggro fov={inFov} enemy={s.enemy == r}`, lines.scaggro[i])
	end
	check(#records.acid == 4, "acid records")
	for i, w in records.acid do
		local want = kv(w, 2)
		local dx = tonumber(want.dx) :: number
		world()
		local a = place(Class.make(J.Acidic), cell(5, 5))
		local r = target(cell(5 + dx, 5))
		Random.pushGenerator(5)
		local ret = if want.what == "attack" then a:attackProc(r, 10) else a:defenseProc(r, 10)
		local next = probe()
		same_(`acid what={want.what} dx={dx} ret={ret} buffs={buffsOf(r)} next={next}`, lines.acid[i])
	end
end)

tests["the demon spawner's turns and damage cap are the original's"] = env(function()
	check(#records.spawner == 72, "spawner records")
	for i, w in records.spawner do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local depth, cd = tonumber(want.depth) :: number, tonumber(want.cd) :: number
		local asc, blocked = want.asc == "true", want.blocked == "true"
		world()
		Dungeon.depth = depth
		J.Statistics.spawnersAlive = 0
		if asc then
			J.Buff.affect(Dungeon.hero, J.AscensionChallenge)
		end
		local d = place(Class.make(J.DemonSpawner), cell(5, 5))
		d.spawnCooldown = f32(cd)
		if blocked then
			for _, n in J.PathFinder.NEIGHBOURS8 do
				target(d.pos + n)
			end
		end
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = d:act()
		local next = probe()
		same_(
			`spawner {seed} depth={depth} cd={want.cd} asc={asc} blocked={blocked} ret={ret} after={fs_(d.spawnCooldown)} alive={J.Statistics.spawnersAlive} time={time(
				d
			)} mobs={mobsOf(d)} [{logText()}] next={next}`,
			lines.spawner[i]
		)
	end
	Dungeon.depth = 22
	J.Statistics.spawnersAlive = 0
	check(#records.spdmg == 7, "spdmg records")
	for i, w in records.spdmg do
		local dmg = tonumber(kv(w, 2).dmg) :: number
		world()
		local d = place(Class.make(J.DemonSpawner), cell(5, 5))
		d.HT = 500
		d.HP = 500
		d:damage(dmg, {})
		same_(`spdmg dmg={dmg} HP={d.HP} cd={fs_(d.spawnCooldown)}`, lines.spdmg[i])
	end
end)

tests["the ripper demon's leap is the original's"] = env(function()
	check(#records.ripper == 72, "ripper records")
	for i, w in records.ripper do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local dx, moved = tonumber(want.dx) :: number, want.moved == "true"
		local cd = tonumber(want.cd) :: number
		world(if want.walls == "0" then {} else { cell(8, 5) })
		local m = place(Class.make(J.RipperDemon), cell(5, 5))
		m.state = m.HUNTING
		local r = target(cell(5 + dx, 5))
		m.enemy = r
		m.lastEnemyPos = if moved then r.pos + W else r.pos
		m.leapCooldown = f32(cd)
		fov(m)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = m.state:act(m.fieldOfView[r.pos], false)
		local next = probe()
		same_(
			`ripper {seed} dx={dx} moved={moved} cd={want.cd} walls={want.walls} ret={ret} pos={m.pos} leap={m.leapPos} after={fs_(
				m.leapCooldown
			)} time={time(m)} [{logText()}] next={next}`,
			lines.ripper[i]
		)
	end
	check(#records.leap == 54, "leap records")
	for i, w in records.leap do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local at, rooted = tonumber(want.at) :: number, want.rooted == "true"
		world()
		local m = place(Class.make(J.RipperDemon), cell(5, 5))
		m.state = m.HUNTING
		local r = target(if want.what == "empty" then cell(12, 12) else at)
		r.alignment = J.Char.Alignment.ALLY
		if want.what == "boxed" then
			for _, n in J.PathFinder.NEIGHBOURS8 do
				if Actor.findChar(at + n) == nil and Dungeon.level.passable[at + n] then
					target(at + n)
				end
			end
		end
		m.enemy = r
		m.leapPos = at
		m.rooted = rooted
		fov(m)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = m.state:act(true, false)
		local next = probe()
		same_(
			`leap {seed} at={at} what={want.what} rooted={rooted} ret={ret} pos={m.pos} leap={m.leapPos} after={fs_(
				m.leapCooldown
			)} HP={r.HP} buffs={buffsOf(r)} [{logText()}] next={next}`,
			lines.leap[i]
		)
	end
end)

return tests
