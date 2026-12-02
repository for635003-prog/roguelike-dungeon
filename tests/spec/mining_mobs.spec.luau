-- The mining level's mobs (CrystalWisp, CrystalGuardian, CrystalSpire, GnollGuard, GnollSapper,
-- GnollGeomancer with its RockArmor and GnollRockFall, FungalCore, FungalSentry, FungalSpinner)
-- against the compiled original: tests/fixtures/mining_mobs.txt, printed by
-- tools/oracle/MiningMobsOracle.java (bash tools/oracle/run-mining-mobs.sh). Each record replays one
-- case under the printed seed and compares the results and where the generator stands after it (a
-- probe Random.Int(1000)):
-- - mob, roll, guardroll, loot, restore: the constructors under three seeds (fields, properties,
--   immunities, resistances, sprite class, act priority, view distance, bundle), damage/accuracy/
--   armour rolls (the guard's spear reach too), createLoot and a bundle round trip;
-- - fspin, guard, guardcan, sentry, sentryproc, wispzap, wisppass: the fungal spinner's grass
--   cover, the guard's damage while its sapper lives and its spear reach, the sentry's reach and
--   poison, the wisp's light beam and its way through crystals;
-- - rockfall, rockthrow: the geomancer's rock fall and rock throw statics, which sappers use too;
-- - spireaoe, spireact: the crystal spire's two attack shapes at seven HP levels, and one turn of it
--   with a queued attack (crystals, damage, knockback, the next attack);
-- - gdown, gproc, gspeed, gact: a crystal guardian going down, its defence while recovering, its
--   speed in enclosed space and its recovery turn;
-- - geodmg, geocd, inv: the geomancer's HP brackets, cooldown cut and rock armour, and who can
--   hurt whom;
-- - sapdmg, sapperact, geoact: the sapper's cooldown cut; one hunting turn of a sapper and of the
--   geomancer (throw, rock fall, wait).
--
-- The test level is the oracle's: a 20 x 20 MiningLevel with walls around, one EmptyRoom over all
-- of it, and a drop() that logs what is dropped. Every character has a sprite that shows nothing
-- (never visible); the oracle's sprites log status texts, places, moves, zaps, attacks and deaths,
-- and so do these. The hero is a Warrior of level 30 at 17,17 who sees nothing; Dungeon.depth is
-- 13. Not reached here: doRockThrowAttack's landing (a MissileSprite's callback, which needs the
-- scene), carveRockAndDash and the pickaxe hits of interact (the hero's sprite callback), and die()
-- of the bosses (music and the boss banner); their code is the original's, line by line.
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
for line in string.gmatch(fs.readFile("tests/fixtures/mining_mobs.txt"), "[^\r\n]+") do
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
	local l = Class.make(J.MiningLevel)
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

local function make(name: string): any
	return Class.make(J[name])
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
-- shake, the stub CellEmitter, badges loaded, the GLog lines logged, at depth 13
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
		Dungeon.depth = 13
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

local dstr = Jm.dstr

local function round100(x: number): number
	return Jm.round(f32(x * 100))
end

local function ints(a: any): string
	if a == nil then
		return "null"
	end
	local out = {}
	for i = 0, a.length - 1 do
		table.insert(out, tostring(a[i]))
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

-- the cells of a list of lists, as a|b|c with each list comma separated
local function lists(l: any): string
	local out = {}
	for _, inner in l do
		local t = {}
		for _, c in inner do
			table.insert(t, tostring(c))
		end
		table.insert(out, if #t == 0 then "-" else table.concat(t, ","))
	end
	return if #out == 0 then "none" else table.concat(out, "|")
end

-- the GnollRockFall buffs on a character: their cells and when they fall (cooldown x100)
local function rockFalls(ch: any): string
	local out = {}
	for _, b in ch:buffs(J.GnollGeomancer.GnollRockFall) do
		table.insert(out, ints(b.rockPositions) .. "@" .. round100(b:cooldown()))
	end
	return if #out == 0 then "none" else table.concat(out, ";")
end

local function arrayList(cells: { number }): any
	local l = Class.make(J.ArrayList)
	for _, c in cells do
		l:add(c)
	end
	return l
end

local NAMES = {
	"CrystalWisp",
	"CrystalGuardian",
	"CrystalSpire",
	"GnollGuard",
	"GnollSapper",
	"GnollGeomancer",
	"FungalCore",
	"FungalSentry",
	"FungalSpinner",
}

-- the record lines of a kind, in order
local function want(kind: string, n: number): { string }
	local l = lines[kind] or {}
	check(#l == n, `{kind} records: {#l}, want {n}`)
	return l
end

tests["the constructors, fields and bundles are the original's"] = env(function()
	check(#records.mob == 27, "mob records")
	for i, w in records.mob do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local wanted = kv(w, 4)
		Random.pushGenerator(seed)
		local m = make(name)
		local next = probe()
		local props = {}
		for _, p in m._properties do
			table.insert(props, p:name())
		end
		table.sort(props)
		local where = `{seed} {name}`
		check(tostring(m.HP) == wanted.HP and tostring(m.HT) == wanted.HT, where .. ": HP")
		check(tostring(m._defenseSkill) == wanted.def, where .. ": defense")
		check(tostring(m.EXP) == wanted.EXP and tostring(m.maxLvl) == wanted.maxLvl, where .. ": EXP, maxLvl")
		check(f32(m._lootChance) == f32(tonumber(wanted.lootChance) :: number), where .. ": lootChance")
		check(lootOf(m.loot) == wanted.loot, `{where}: loot {lootOf(m.loot)}, want {wanted.loot}`)
		check(table.concat(props, ",") == wanted.props, where .. ": properties")
		check(sortedNames(m.immunities) == wanted.imm, `{where}: immunities {sortedNames(m.immunities)}`)
		check(sortedNames(m.resistances) == wanted.res, `{where}: resistances {sortedNames(m.resistances)}`)
		check(f32(m.baseSpeed) == f32(tonumber(wanted.baseSpeed) :: number), where .. ": baseSpeed")
		check(tostring(m.flying) == wanted.flying, where .. ": flying")
		check(stateTag(m) == wanted.state, where .. ": state")
		local sprite = string.match(Class.name(m.spriteClass), "([^%.]+)$")
		check(sprite == wanted.sprite, `{where}: sprite {sprite}`)
		check(tostring(m._actPriority) == wanted.prio, `{where}: act priority {m._actPriority}`)
		check(tostring(m.viewDistance) == wanted.view, `{where}: view distance {m.viewDistance}`)
		check(tostring(next) == wanted.next, where .. ": the generator after")
		sameBundle(bundleText(m), bundleOf(lines.mob[i]), where)
	end
end)

tests["damage, accuracy and armour rolls are the original's, the guard's spear reach too"] = env(function()
	local l = want("roll", 27)
	local i = 0
	for _, seed in { 7, 8, 9 } do
		for _, name in NAMES do
			i += 1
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
				`roll {seed} {name} dmg={table.concat(dmg, ",")} acc={acc} dr={table.concat(dr, ",")} next={next}`,
				l[i]
			)
		end
	end
	l = want("guardroll", 4)
	i = 0
	for _, seed in { 21, 22 } do
		for _, dy in { 1, 2 } do
			i += 1
			world()
			local g = place(make("GnollGuard"), cell(5, 5))
			g.enemy = target(cell(5, 5 + dy))
			Random.pushGenerator(seed)
			local dmg = {}
			for k = 1, 5 do
				dmg[k] = g:damageRoll()
			end
			local next = probe()
			same_(`guardroll {seed} dy={dy} dmg={table.concat(dmg, ",")} next={next}`, l[i])
		end
	end
end)

tests["loot and saves are the original's"] = env(function()
	local l = want("loot", 12)
	local i = 0
	for _, seed in { 11, 12, 13, 14, 15, 16 } do
		for _, name in { "GnollGuard", "FungalSpinner" } do
			i += 1
			Random.pushGenerator(seed)
			J.Generator.fullReset()
			local m = make(name)
			local item = m:createLoot()
			local next = probe()
			same_(
				`loot {seed} {name} item={simple(Class.of(item))} qty={item:quantity()} level={item:level()} next={next}`,
				l[i]
			)
		end
	end
	check(#records.restore == 9, "restore records")
	for k, name in NAMES do
		Random.pushGenerator(5)
		local m = make(name)
		local b = Class.make(J.Bundle)
		m:storeInBundle(b)
		b:put("HP", 3)
		b:put("sapper_id", 7)
		b:put("ability_cooldown", 4)
		b:put("last_ability_was_rockfall", true)
		b:put("recovering", true)
		b:put("hits", 2)
		b:put("partner_id", 9)
		b:put("spawn_pos", 33)
		b:put("rock_to_pos", 55)
		b:put("web_cooldown", 4)
		b:put("last_enemy_pos", 77)
		if name == "GnollGeomancer" then
			b:put("rock_from_pos", J.JArray.of(12, -1, 14))
			b:put("sapper_spawns", J.JArray.of(5, 6, -1))
		else
			b:put("rock_from_pos", 44)
		end
		b:put("targeted_cells0", J.JArray.of(1, 2, 3))
		b:put("targeted_cells1", J.JArray.of(4))
		local back = make(name)
		back:restoreFromBundle(b)
		Random.popGenerator()
		check(records.restore[k][2] == name, "restore order")
		sameBundle(bundleText(back), bundleOf(lines.restore[k]), "restore " .. name)
	end
end)

tests["the fungal spinner's grass, the guard's sapper and spear, the sentry, the wisp"] = env(function()
	local Terrain_ = Terrain
	local l = want("fspin", 18)
	local i = 0
	for g = 0, 5 do
		for _, dmg in { 3, 10, 17 } do
			i += 1
			world()
			local s = place(make("FungalSpinner"), cell(5, 5))
			for k = 0, g - 1 do
				Dungeon.level.map[cell(5, 5) + J.PathFinder.NEIGHBOURS9[k]] = if k % 2 == 0
					then Terrain_.HIGH_GRASS
					else Terrain_.FURROWED_GRASS
			end
			s:damage(dmg, Class.make(J.Rat))
			same_(`fspin grass={g} dmg={dmg} HP={s.HP} [{logText()}]`, l[i])
		end
	end

	l = want("guard", 6)
	i = 0
	for sap = 0, 1 do
		for _, dmg in { 3, 10, 21 } do
			i += 1
			world()
			local g = place(make("GnollGuard"), cell(5, 5))
			if sap == 1 then
				local s = place(make("GnollSapper"), cell(6, 6))
				s:linkPartner(g)
			end
			g:damage(dmg, Class.make(J.Rat))
			same_(`guard sapper={sap} dmg={dmg} HP={g.HP} has={g:hasSapper()} [{logText()}]`, l[i])
		end
	end

	l = want("guardcan", 141)
	i = 0
	local walls = { {}, { cell(6, 5) }, { cell(5, 6), cell(6, 6) } }
	local wallNames = { "none", "6,5", "5,6+6,6" }
	for w = 1, 3 do
		for y = 2, 8 do
			for x = 2, 8 do
				if (x == 5 and y == 5) or table.find(walls[w], cell(x, y)) then
					continue
				end
				i += 1
				world(walls[w])
				local g = place(make("GnollGuard"), cell(5, 5))
				local r = target(cell(x, y))
				same_(`guardcan {x},{y} walls={wallNames[w]} can={g:canAttack(r)}`, l[i])
			end
		end
	end

	l = want("sentry", 10)
	i = 0
	walls = { {}, { cell(5, 7) } }
	wallNames = { "none", "5,7" }
	for w = 1, 2 do
		for _, p in { { 5, 6 }, { 5, 9 }, { 8, 8 }, { 9, 6 }, { 2, 12 } } do
			i += 1
			world(walls[w])
			local s = place(make("FungalSentry"), cell(5, 5))
			local r = target(cell(p[1], p[2]))
			same_(`sentry {p[1]},{p[2]} walls={wallNames[w]} can={s:canAttack(r)}`, l[i])
		end
	end
	l = want("sentryproc", 2)
	i = 0
	for _, dmg in { 4, 9 } do
		i += 1
		world()
		local s = place(make("FungalSentry"), cell(5, 5))
		local r = target(cell(5, 6))
		J.Buff.affect(r, J.Poison):set(2)
		local ret = s:attackProc(r, dmg)
		same_(`sentryproc dmg={dmg} ret={ret} buffs={buffsOf(r)}`, l[i])
	end

	l = want("wispzap", 8)
	i = 0
	for _, seed in { 51, 52, 53, 54 } do
		for _, dy in { 3, 1 } do
			i += 1
			world()
			local m = place(make("CrystalWisp"), cell(5, 5))
			local r = target(cell(5, 5 + dy))
			m.enemy = r
			Random.pushGenerator(seed)
			local ret = m:doAttack(r)
			local next = probe()
			same_(
				`wispzap {seed} dy={dy} ret={ret} HP={r.HP} cooldown={round100(m:cooldown())} [{logText()}] next={next}`,
				l[i]
			)
		end
	end
	l = want("wisppass", 2)
	i = 0
	for _, n in { 0, 3 } do
		i += 1
		world()
		for k = 0, n - 1 do
			Dungeon.level.map[cell(3 + k, 3)] = Terrain_.MINE_CRYSTAL
		end
		Dungeon.level:buildFlagMaps()
		local m = place(make("CrystalWisp"), cell(5, 5))
		local copy = J.JArray.new(Dungeon.level:length(), false)
		for k = 0, copy.length - 1 do
			copy[k] = Dungeon.level.passable[k]
		end
		local p = m:modifyPassable(copy)
		local count = 0
		for k = 0, p.length - 1 do
			if p[k] then
				count += 1
			end
		end
		same_(`wisppass crystals={n} passable={count}`, l[i])
	end
end)

tests["the geomancer's rock fall and rock throw, which sappers use too"] = env(function()
	local GnollGeomancer = J.GnollGeomancer
	local l = want("rockfall", 24)
	local i = 0
	for _, seed in { 61, 62, 63, 64 } do
		for _, src in { "GnollSapper", "GnollGeomancer" } do
			for _, ra in { { 2, true }, { 2, false }, { 6, true } } do
				i += 1
				world()
				Dungeon.level.map[cell(12, 12)] = Terrain.BARRICADE
				Dungeon.level:buildFlagMaps()
				local source = place(make(src), cell(10, 13))
				place(make("GnollSapper"), cell(9, 10))
				local r = target(cell(10, 10))
				Random.pushGenerator(seed)
				local ret = GnollGeomancer.prepRockFallAttack(r, source, ra[1], ra[2])
				local next = probe()
				same_(
					`rockfall {seed} source={src} range={ra[1]} avoid={ra[2]} ret={ret} rocks={rockFalls(source)} [{logText()}] next={next}`,
					l[i]
				)
			end
		end
	end

	l = want("rockthrow", 10)
	i = 0
	local boulders = {
		{},
		{ cell(8, 8) },
		{ cell(8, 8), cell(11, 11), cell(4, 12) },
		{ cell(11, 11), cell(13, 13), cell(12, 3) },
		{ cell(11, 12), cell(10, 12) },
	}
	for k = 1, #boulders do
		for busy = 0, 1 do
			i += 1
			world()
			for _, c in boulders[k] do
				Dungeon.level.map[c] = Terrain.MINE_BOULDER
			end
			Dungeon.level:buildFlagMaps()
			local s = place(make("GnollSapper"), cell(5, 5))
			local other = place(make("GnollSapper"), cell(15, 3))
			if busy == 1 and #boulders[k] > 0 then
				other.throwingRockFromPos = boulders[k][1]
			end
			local r = target(cell(12, 12))
			fov(s)
			local aim = GnollGeomancer.prepRockThrowAttack(r, s)
			local text = if aim == nil then "null" else `{aim.sourcePos},{aim.collisionPos}`
			same_(`rockthrow case={k - 1} busy={busy} aim={text}`, l[i])
		end
	end
end)

tests["the crystal spire's attacks and its turn"] = env(function()
	-- 200 and 100 sit exactly on the HP < 2*HT/3f and HP < HT/3f wave thresholds
	local l = want("spireaoe", 28)
	local i = 0
	for _, kind in { "diamondAOEAttack", "lineAttack" } do
		for _, hp in { 300, 200, 199, 150, 100, 99, 40 } do
			for _, hx in { 10, 13 } do
				i += 1
				world({ cell(11, 12) })
				Dungeon.level.map[cell(10, 12)] = Terrain.MINE_CRYSTAL
				Dungeon.level:buildFlagMaps()
				Dungeon.hero.pos = cell(hx, 14)
				local s = place(make("CrystalSpire"), cell(10, 10))
				s.HP = hp
				s[kind](s)
				same_(`spireaoe kind={kind} hp={hp} hx={hx} cells={lists(s.targetedCells)}`, l[i])
			end
		end
	end

	l = want("spireact", 12)
	i = 0
	for _, seed in { 71, 72, 73 } do
		for _, hits in { 0, 3 } do
			for _, cd in { 0, 2.5 } do
				i += 1
				world()
				Dungeon.hero.pos = cell(10, 15)
				local s = place(make("CrystalSpire"), cell(10, 10))
				local r = target(cell(10, 12))
				local g = place(make("CrystalGuardian"), cell(12, 10))
				g.sprite = nil
				s.hits = hits
				s.abilityCooldown = cd
				s.targetedCells:add(arrayList({ cell(10, 12), cell(12, 10), cell(10, 10), cell(9, 9) }))
				s.targetedCells:add(arrayList({ cell(9, 12) }))
				table.clear(LOG)
				Random.pushGenerator(seed)
				local ret = s:act()
				local next = probe()
				local crystals = {}
				for c = 0, Dungeon.level:length() - 1 do
					if Dungeon.level.map[c] == Terrain.MINE_CRYSTAL then
						table.insert(crystals, tostring(c))
					end
				end
				same_(
					`spireact {seed} hits={hits} cd={dstr(cd)} ret={ret} rat={r.pos}:{r.HP} guardian={g.pos}:{g.HP}:{buffsOf(
						g
					)} crystals={table.concat(crystals, ",")} cdAfter={dstr(s.abilityCooldown)} cells={lists(
						s.targetedCells
					)} time={round100(s:cooldown())} [{logText()}] next={next}`,
					l[i]
				)
			end
		end
	end
end)

tests["a crystal guardian goes down, defends and recovers as the original's"] = env(function()
	local l = want("gdown", 1)
	world()
	local g = place(make("CrystalGuardian"), cell(5, 5))
	g.sprite = nil
	J.Buff.affect(g, J.Cripple, 10)
	J.Buff.affect(g, J.Poison):set(5)
	J.Buff.affect(g, J.Doom)
	local before = buffsOf(g)
	g.HP = 0
	local alive = g:isAlive()
	same_(`gdown buffs={before} alive={alive} HP={g.HP} recovering={g:recovering()} buffsAfter={buffsOf(g)}`, l[1])

	l = want("gproc", 4)
	local i = 0
	for _, hp in { 40, 3 } do
		for _, dmg in { 2, 10 } do
			i += 1
			world()
			g = place(make("CrystalGuardian"), cell(5, 5))
			g._recovering = true
			g.HP = hp
			local ret = g:defenseProc(Class.make(J.Rat), dmg)
			same_(`gproc HP={hp} dmg={dmg} ret={ret} after={g.HP} [{logText()}]`, l[i])
		end
	end

	l = want("gspeed", 2)
	for enclosed = 0, 1 do
		world(if enclosed == 1 then { cell(4, 5), cell(6, 5), cell(4, 4), cell(5, 4), cell(6, 4) } else {})
		g = place(make("CrystalGuardian"), cell(5, 5))
		same_(
			`gspeed enclosed={enclosed == 1} open={Dungeon.level.openSpace[cell(5, 5)]} speed={dstr(g:speed())}`,
			l[enclosed + 1]
		)
	end

	l = want("gact", 2)
	i = 0
	for _, hp in { 50, 97 } do
		i += 1
		world()
		g = place(make("CrystalGuardian"), cell(5, 5))
		g._recovering = true
		g.HP = hp
		local ret = g:act()
		same_(
			`gact HP={hp} ret={ret} after={g.HP} recovering={g:recovering()} cooldown={round100(g:cooldown())} [{logText()}]`,
			l[i]
		)
	end
end)

tests["the geomancer's HP brackets and who can hurt whom"] = env(function()
	local l = want("geodmg", 12)
	local i = 0
	for _, hp in { 150, 120, 101, 60, 51, 45 } do
		for _, dmg in { 5, 40 } do
			i += 1
			world()
			local g = place(make("GnollGeomancer"), cell(10, 10))
			g.state = g.HUNTING
			g.sapperSpawns = J.JArray.of(-1, -1, -1)
			g.abilityCooldown = 4
			g.HP = hp
			g:damage(dmg, Class.make(J.Rat))
			same_(
				`geodmg HP={hp} dmg={dmg} after={g.HP} final={g.inFinalBracket} alive={g:isAlive()} cd={g.abilityCooldown} buffs={buffsOf(
					g
				)} [{logText()}]`,
				l[i]
			)
		end
	end

	-- the int abilityCooldown -= dmg/10f, at or below zero where the (int) cast truncates toward zero
	l = want("geocd", 12)
	i = 0
	for _, cd0 in { 4, 1, 0, -1 } do
		for _, dmg in { 5, 15, 25 } do
			i += 1
			world()
			local g = place(make("GnollGeomancer"), cell(10, 10))
			g.state = g.HUNTING
			g.sapperSpawns = J.JArray.of(-1, -1, -1)
			g.abilityCooldown = cd0
			g:damage(dmg, Class.make(J.Rat))
			same_(`geocd cd0={cd0} dmg={dmg} cd={g.abilityCooldown}`, l[i])
		end
	end

	l = want("inv", 40)
	i = 0
	local effects = { J.Pickaxe, J.Rat, J.Hero, J.CrystalSpire, J.Poison }
	for _, name in { "CrystalSpire", "GnollGeomancer", "CrystalGuardian", "GnollGuard" } do
		for c = 0, 1 do
			world()
			local m = place(make(name), cell(5, 5))
			if c == 1 then
				if Class.isA(m, J.GnollGeomancer) then
					J.Buff.affect(m, J.GnollGeomancer.RockArmor):setShield(25)
				end
				if Class.isA(m, J.CrystalGuardian) then
					m._recovering = true
				end
			end
			for _, e in effects do
				i += 1
				same_(`inv {name} case={c} effect={simple(e)} ret={m:isInvulnerable(e)}`, l[i])
			end
		end
	end
end)

tests["one hunting turn of a sapper and of the geomancer"] = env(function()
	-- GnollSapper.damage: the int abilityCooldown -= dmg/10f
	local l = want("sapdmg", 12)
	local i = 0
	for _, cd0 in { 4, 3, 0, -1 } do
		for _, dmg in { 5, 15, 25 } do
			i += 1
			world()
			local s = place(make("GnollSapper"), cell(5, 5))
			s.abilityCooldown = cd0
			s:damage(dmg, Class.make(J.Rat))
			same_(`sapdmg cd0={cd0} dmg={dmg} HP={s.HP} cd={s.abilityCooldown}`, l[i])
		end
	end

	l = want("sapperact", 24)
	i = 0
	for _, seed in { 81, 82, 83 } do
		for _, cd in { 0, 3 } do
			for boulders = 0, 1 do
				for barricade = 0, 1 do
					i += 1
					world()
					if boulders == 1 then
						Dungeon.level.map[cell(7, 9)] = Terrain.MINE_BOULDER
						Dungeon.level.map[cell(3, 7)] = Terrain.MINE_BOULDER
					end
					if barricade == 1 then
						Dungeon.level.map[cell(6, 10)] = Terrain.BARRICADE
					end
					Dungeon.level:buildFlagMaps()
					local s = place(make("GnollSapper"), cell(5, 5))
					s.spawnPos = s.pos
					s.state = s.HUNTING
					local r = target(cell(5, 9))
					s.enemy = r
					s.abilityCooldown = cd
					fov(s)
					table.clear(LOG)
					Random.pushGenerator(seed)
					local ret = s.state:act(true, false)
					local next = probe()
					same_(
						`sapperact {seed} cd={cd} boulders={boulders} barricade={barricade} ret={ret} from={s.throwingRockFromPos} to={s.throwingRockToPos} cdAfter={s.abilityCooldown} rockfall={s.lastAbilityWasRockfall} rocks={rockFalls(
							s
						)} time={round100(s:cooldown())} [{logText()}] next={next}`,
						l[i]
					)
				end
			end
		end
	end

	l = want("geoact", 24)
	i = 0
	for _, seed in { 91, 92 } do
		for _, hp in { 150, 80, 30 } do
			for armor = 0, 1 do
				for _, cd in { 0, 1 } do
					i += 1
					world()
					for _, c in { cell(8, 13), cell(12, 15), cell(11, 11), cell(6, 16) } do
						Dungeon.level.map[c] = Terrain.MINE_BOULDER
					end
					Dungeon.level:buildFlagMaps()
					local g = place(make("GnollGeomancer"), cell(10, 10))
					g.state = g.HUNTING
					g.HP = hp
					if armor == 1 then
						J.Buff.affect(g, J.GnollGeomancer.RockArmor):setShield(25)
					end
					local r = target(cell(10, 14))
					g.enemy = r
					g.abilityCooldown = cd
					fov(g)
					table.clear(LOG)
					Random.pushGenerator(seed)
					local ret = g.state:act(true, false)
					local next = probe()
					same_(
						`geoact {seed} hp={hp} armor={armor} cd={cd} ret={ret} from={ints(g.throwingRocksFromPos)} to={g.throwingRockToPos} cdAfter={g.abilityCooldown} rocks={rockFalls(
							g
						)} time={round100(g:cooldown())} [{logText()}] next={next}`,
						l[i]
					)
				end
			end
		end
	end
end)

return tests
