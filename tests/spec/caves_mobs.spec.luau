-- The caves mobs (Bat, Brute and its BruteRage, ArmoredBrute and its ArmoredRage, the Red, Blue
-- and Purple Shaman, Spinner, DM200, DM201) against the compiled original:
-- tests/fixtures/caves_mobs.txt, printed by tools/oracle/CavesMobsOracle.java
-- (bash tools/oracle/run-caves-mobs.sh). Each record replays one case under the printed seed and
-- compares the results and where the generator stands after it (a probe Random.Int(1000)):
-- - mob, roll, chance, loot, drop, random, restore: the constructors under three seeds (fields,
--   properties, immunities, resistances, sprite class, bundle), damage/accuracy/armour rolls (the
--   brutes with their rage on too), loot chances by the LimitedDrops counters, createLoot,
--   rollToDropLoot for a low and a high hero level (the DM201's metal shard), Shaman.random and a
--   bundle round trip;
-- - bat: the bat's life drain in attackProc; rage: a brute at 0 HP asked isAlive(), then its rage
--   acting turn by turn until it has died or detached;
-- - zap, reach: a Shaman's doAttack on a rat three cells off (the bolt, its hit, debuff and damage)
--   and adjacent (a melee attack), and its canAttack through walls;
-- - spin, webpos, web, spinact: the Spinner's poison in attackProc, webPos for six enemy cells, five
--   moves, both states and two wall layouts, shootWeb's webs, and one turn of its HUNTING and
--   FLEEING states;
-- - vent, dm200: DM200.canVent, and one turn of a hunting DM200 (moving closer, or venting over a
--   chasm it cannot cross);
-- - dm201dmg, dm201: what makes a DM201 feel threatened, and its corrosive vent.
--
-- The test level is the oracle's: a 20 x 20 CavesLevel with walls around, one EmptyRoom over all of
-- it, and a drop() that logs what is dropped and gives a heap whose sprite logs drop(). Every
-- character has a sprite that shows nothing (never visible), so abilities are used at once, as when
-- nobody sees them; the oracle's sprites log status texts, places, moves, zaps, attacks and deaths,
-- and so do these. The hero is a Warrior of level 30 at 17,17 who sees nothing. The oracle's
-- CellEmitter is tools/oracle/stubs-traps's, which starts nothing, as here.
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
for line in string.gmatch(fs.readFile("tests/fixtures/caves_mobs.txt"), "[^\r\n]+") do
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
local function fakeSprite(): any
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
			"showLost",
			"hideLost",
			"turnTo",
			"idle",
			"add",
			"remove",
			"flash",
			"bloodBurstA",
			"interruptMotion",
			"showSleep",
			"hideSleep",
			"operate",
			"jump",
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
	local l = Class.make(J.CavesLevel)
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
	m.sprite = fakeSprite()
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
	Bat = "Bat",
	Brute = "Brute",
	ArmoredBrute = "ArmoredBrute",
	RedShaman = "Shaman$RedShaman",
	BlueShaman = "Shaman$BlueShaman",
	PurpleShaman = "Shaman$PurpleShaman",
	Spinner = "Spinner",
	DM200 = "DM200",
	DM201 = "DM201",
}
local function make(name: string): any
	local path = CLASSES[name]
	local outer, inner = string.match(path, "^(.-)%$(.+)$")
	return Class.make(if outer then J[outer][inner] else J[path])
end

local function setDrops(count: number)
	local LD = Dungeon.LimitedDrops
	LD.BAT_HP.count = count
	LD.SHAMAN_WAND.count = count
	LD.DM200_EQUIP.count = count
end

local function drops(): string
	local LD = Dungeon.LimitedDrops
	return `{LD.BAT_HP.count},{LD.SHAMAN_WAND.count},{LD.DM200_EQUIP.count}`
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
-- shake, the stub CellEmitter, badges loaded, the GLog lines logged, at depth 12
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
		Dungeon.depth = 12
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
		setDrops(0)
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

tests["the constructors, fields and bundles are the original's"] = env(function()
	check(#records.mob == 27, "mob records")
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
		local sprite = string.match(Class.name(m.spriteClass), "([^%.]+)$")
		check(sprite == want.sprite, `{where}: sprite {sprite}`)
		check(tostring(next) == want.next, where .. ": the generator after")
		sameBundle(bundleText(m), bundleOf(lines.mob[i]), where)
	end
end)

tests["damage, accuracy and armour rolls are the original's, the brutes' rage too"] = env(function()
	check(#records.roll == 33, "roll records")
	for _, w in records.roll do
		local seed = tonumber(w[2]) :: number
		local name, rage = string.match(w[3], "^([^+]+)(.*)$")
		local m = make(name :: string)
		if rage == "+rage" then
			J.Buff.affect(m, if name == "Brute" then J.Brute.BruteRage else J.ArmoredBrute.ArmoredRage)
		end
		Random.pushGenerator(seed)
		local dmg, dr = {}, {}
		for i = 1, 5 do
			dmg[i] = m:damageRoll()
		end
		local acc = m:attackSkill(nil)
		for i = 1, 5 do
			dr[i] = m:drRoll()
		end
		local next = probe()
		same_(
			`roll {seed} {w[3]} dmg={table.concat(dmg, ",")} acc={acc} dr={table.concat(dr, ",")} next={next}`,
			table.concat(w, " ")
		)
	end
end)

tests["loot chances, loot and drops are the original's"] = env(function()
	for _, w in records.chance do
		local name, want = w[2], kv(w, 3)
		setDrops(tonumber(want.count) :: number)
		local got = make(name):lootChance()
		check(f32(got) == f32(tonumber(want.lootChance) :: number), `{name} count {want.count}: {got}`)
	end
	setDrops(0)
	check(#records.loot == 54, "loot records")
	for _, w in records.loot do
		local seed, name = tonumber(w[2]) :: number, w[3]
		setDrops(0)
		Random.pushGenerator(seed)
		J.Generator.fullReset()
		local m = make(name)
		local item = m:createLoot()
		local next = probe()
		same_(
			`loot {seed} {name} item={simple(Class.of(item))} qty={item:quantity()} level={item:level()} drops={drops()} next={next}`,
			table.concat(w, " ")
		)
	end
	check(#records.drop == 108, "drop records")
	for i, w in records.drop do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local lvl = tonumber(kv(w, 4).lvl) :: number
		setDrops(0)
		world({ cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5) })
		Dungeon.hero.lvl = lvl
		Random.pushGenerator(seed)
		J.Generator.fullReset()
		local m = make(name)
		m.pos = cell(5, 5)
		m:rollToDropLoot()
		local next = probe()
		same_(`drop {seed} {name} lvl={lvl} [{logText()}] drops={drops()} next={next}`, lines.drop[i])
	end
	setDrops(0)
end)

tests["Shaman.random and the bundle round trips are the original's"] = env(function()
	for _, w in records.random do
		local seed = tonumber(w[2]) :: number
		Random.pushGenerator(seed)
		local c = J.Shaman.random()
		local next = probe()
		same_(`random {seed} {simple(c)} next={next}`, table.concat(w, " "))
	end
	for i, w in records.restore do
		local name = w[2]
		local b = Class.make(J.Bundle)
		make(name):storeInBundle(b)
		b:put("HP", 3)
		b:put("has_raged", true)
		b:put("web_cooldown", 4)
		b:put("last_enemy_pos", 77)
		b:put("vent_cooldown", 12)
		local back = make(name)
		back:restoreFromBundle(b)
		sameBundle(bundleText(back), bundleOf(lines.restore[i]), "restore " .. name)
	end
end)

tests["the bat drains life and the brutes rage as the original's"] = env(function()
	check(#records.bat == 12, "bat records")
	for i, w in records.bat do
		local want = kv(w, 2)
		local hp, dmg = tonumber(want.HP) :: number, tonumber(want.dmg) :: number
		world()
		local b = place(Class.make(J.Bat), cell(5, 5))
		b.HP = hp
		local r = target(cell(5, 6))
		local ret = b:attackProc(r, dmg)
		same_(`bat HP={hp} dmg={dmg} ret={ret} after={b.HP} [{logText()}]`, lines.bat[i])
	end
	check(#records.rage == 4, "rage records")
	for i, w in records.rage do
		local name, hp = w[2], tonumber(kv(w, 3).hp) :: number
		world()
		local m = place(make(name), cell(5, 5))
		m.HP = 0
		local alive = m:isAlive()
		m.HP = hp
		local rage = nil
		for _, r in m:buffs(J.Brute.BruteRage) do
			rage = r
		end
		local shields = { if rage == nil then -1 else rage:shielding() }
		local n = 0
		while n < 40 and rage ~= nil do
			rage:act()
			table.insert(shields, rage:shielding())
			if rage:shielding() <= 0 then
				break
			end
			n += 1
		end
		same_(
			`rage {name} hp={hp} alive={alive} shields={table.concat(shields, ",")} end={m:isAlive()} time={Jm.round(
				f32(f32(m:cooldown()) * 100)
			)} [{logText()}]`,
			lines.rage[i]
		)
	end
end)

tests["the shamans' bolts and reach are the original's"] = env(function()
	check(#records.zap == 36, "zap records")
	for i, w in records.zap do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local dy = tonumber(kv(w, 4).dy) :: number
		world()
		local m = place(make(name), cell(5, 5))
		local r = target(cell(5, 5 + dy))
		m.enemy = r
		Random.pushGenerator(seed)
		local ret = m:doAttack(r)
		local next = probe()
		same_(
			`zap {seed} {name} dy={dy} ret={ret} HP={r.HP} buffs={buffsOf(r)} cooldown={Jm.round(
				f32(f32(m:cooldown()) * 100)
			)} [{logText()}] next={next}`,
			lines.zap[i]
		)
	end
	local walls = {
		none = {},
		["6,5"] = { cell(6, 5) },
		["5,7+6,6+4,6"] = { cell(5, 7), cell(6, 6), cell(4, 6) },
	}
	check(#records.reach == 185, "reach records")
	for i, w in records.reach do
		local x, y = string.match(w[2], "^(%d+),(%d+)$")
		local wallName = kv(w, 3).walls
		world(walls[wallName])
		local m = place(Class.make(J.Shaman.RedShaman), cell(5, 5))
		local r = target(cell(tonumber(x) :: number, tonumber(y) :: number))
		same_(`reach {w[2]} walls={wallName} canAttack={m:canAttack(r)}`, lines.reach[i])
	end
end)

local SPIN_WALLS = { none = {}, ["10,12+11,11"] = { 10 + 12 * W, 11 + 11 * W } }

tests["the spinner's poison, webs and turns are the original's"] = env(function()
	check(#records.spin == 8, "spin records")
	for i, w in records.spin do
		local seed = tonumber(w[2]) :: number
		world()
		local s = place(Class.make(J.Spinner), cell(5, 5))
		s.state = s.HUNTING
		s.webCoolDown = 5
		local r = target(cell(5, 6))
		Random.pushGenerator(seed)
		local ret = s:attackProc(r, 10)
		local next = probe()
		same_(
			`spin {seed} ret={ret} buffs={buffsOf(r)} state={stateTag(s)} web={s.webCoolDown} next={next}`,
			lines.spin[i]
		)
	end
	check(#records.webpos == 120, "webpos records")
	for i, w in records.webpos do
		local ex, ey = string.match(w[2], "^(%-?%d+),(%-?%d+)$")
		local dx, dy = string.match(w[3], "^(%-?%d+),(%-?%d+)$")
		local want = kv(w, 4)
		world(SPIN_WALLS[want.walls])
		local s = place(Class.make(J.Spinner), cell(10, 10))
		s.state = if want.state == "HUNTING" then s.HUNTING else s.FLEEING
		local exn, eyn = tonumber(ex) :: number, tonumber(ey) :: number
		local r = target(cell(exn, eyn))
		s.enemy = r
		s.lastEnemyPos = cell(exn + (tonumber(dx) :: number), eyn + (tonumber(dy) :: number))
		same_(`webpos {w[2]} {w[3]} state={want.state} walls={want.walls} pos={s:webPos()}`, lines.webpos[i])
	end
	check(#records.web == 30, "web records")
	for i, w in records.web do
		local ex, ey = string.match(w[2], "^(%-?%d+),(%-?%d+)$")
		local dx, dy = string.match(w[3], "^(%-?%d+),(%-?%d+)$")
		world({ cell(9, 13) })
		local s = place(Class.make(J.Spinner), cell(10, 10))
		s.state = s.FLEEING
		local exn, eyn = tonumber(ex) :: number, tonumber(ey) :: number
		local r = target(cell(exn, eyn))
		s.enemy = r
		s.lastEnemyPos = cell(exn + (tonumber(dx) :: number), eyn + (tonumber(dy) :: number))
		s:shootWeb()
		same_(`web {w[2]} {w[3]} webs={blobCells(J.Web)} cooldown={s.webCoolDown}`, lines.web[i])
	end
	check(#records.spinact == 36, "spinact records")
	for i, w in records.spinact do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local dx, dy = string.match(w[4], "^(%-?%d+),(%-?%d+)$")
		local poison, cd = tonumber(want.poison) :: number, tonumber(want.cd) :: number
		world()
		local s = place(Class.make(J.Spinner), cell(10, 10))
		s.state = if want.state == "HUNTING" then s.HUNTING else s.FLEEING
		local r = target(cell(10, 13))
		if poison == 1 then
			J.Buff.affect(r, J.Poison):set(5)
		end
		s.enemy = r
		s.lastEnemyPos = cell(10 + (tonumber(dx) :: number), 13 + (tonumber(dy) :: number))
		s.webCoolDown = cd
		fov(s)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = s.state:act(true, false)
		local next = probe()
		same_(
			`spinact {seed} state={want.state} {w[4]} poison={poison} cd={cd} ret={ret} now={stateTag(s)} pos={s.pos} webs={blobCells(
				J.Web
			)} web={s.webCoolDown} HP={r.HP} [{logText()}] next={next}`,
			lines.spinact[i]
		)
	end
end)

local VENT_WALLS = {
	none = {},
	row7 = { cell(5, 7), cell(4, 7), cell(6, 7), cell(3, 7), cell(7, 7) },
	boxed = { cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5), cell(6, 5), cell(4, 6), cell(5, 6), cell(6, 6) },
}

-- column 7 from top to bottom: walls for "col7"'s five cells, a chasm for "chasm"
local COL7 = {}
for y = 1, H - 2 do
	table.insert(COL7, cell(7, y))
end
local DM200_WALLS = {
	none = {},
	col7 = { cell(7, 3), cell(7, 4), cell(7, 5), cell(7, 6), cell(7, 7) },
	chasm = COL7,
}

tests["the DM200's vents and turns are the original's"] = env(function()
	check(#records.vent == 45, "vent records")
	for i, w in records.vent do
		local tx, ty = string.match(w[2], "^(%d+),(%d+)$")
		local want = kv(w, 3)
		world(VENT_WALLS[want.walls])
		local d = place(Class.make(J.DM200), cell(5, 5))
		d.ventCooldown = tonumber(want.cd) :: number
		local can = d:canVent(cell(tonumber(tx) :: number, tonumber(ty) :: number))
		same_(`vent {w[2]} cd={want.cd} walls={want.walls} can={can}`, lines.vent[i])
	end
	check(#records.dm200 == 72, "dm200 records")
	for i, w in records.dm200 do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local dx, cd = tonumber(want.dx) :: number, tonumber(want.cd) :: number
		local l = world(DM200_WALLS[want.walls])
		if want.walls == "chasm" then
			for _, c in COL7 do
				l.map[c] = Terrain.CHASM
			end
			l:buildFlagMaps()
			l:cleanWalls()
		end
		local d = place(Class.make(J.DM200), cell(5, 5))
		d.state = d.HUNTING
		local r = target(cell(5 + dx, 5))
		d.enemy = r
		d.ventCooldown = cd
		fov(d)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = d.state:act(d.fieldOfView[r.pos], false)
		local next = probe()
		same_(
			`dm200 {seed} dx={dx} walls={want.walls} cd={cd} ret={ret} pos={d.pos} vent={d.ventCooldown} gas={blobCells(
				J.ToxicGas
			)} HP={r.HP} [{logText()}] next={next}`,
			lines.dm200[i]
		)
	end
end)

tests["what threatens a DM201 and its corrosive vent are the original's"] = env(function()
	check(#records.dm201dmg == 12, "dm201dmg records")
	for i, w in records.dm201dmg do
		local want = kv(w, 2)
		world()
		local d = place(Class.make(J.DM201), cell(5, 5))
		local near, far = target(cell(5, 6)), target(cell(9, 9))
		if want.enemy ~= "none" then
			d.enemy = if want.enemy == "adjacent" then near else far
		end
		local src = if want.src == "adjacent"
			then near
			elseif want.src == "far" then far
			elseif want.src == "corruption" then Class.make(J.get("spd/actors/buffs/Corruption"))
			else {}
		d:damage(10, src)
		same_(`dm201dmg src={want.src} enemy={want.enemy} threatened={d.threatened} HP={d.HP}`, lines.dm201dmg[i])
	end
	check(#records.dm201 == 4, "dm201 records")
	for i, w in records.dm201 do
		local seed = tonumber(w[2]) :: number
		local threatened = tonumber(kv(w, 3).threatened) :: number
		world({ cell(9, 5), cell(9, 6) })
		local d = place(Class.make(J.DM201), cell(5, 5))
		d.state = d.HUNTING
		local r = target(cell(8, 5))
		d.enemy = r
		d.threatened = threatened == 1
		fov(d)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = d.state:act(true, false)
		local next = probe()
		local g = Dungeon.level.blobs:get(J.CorrosiveGas)
		same_(
			`dm201 {seed} threatened={threatened} ret={ret} now={d.threatened} pos={d.pos} gas={blobCells(
				J.CorrosiveGas
			)} strength={if g == nil then "-" else g.strength} [{logText()}] next={next}`,
			lines.dm201[i]
		)
	end
end)

return tests
