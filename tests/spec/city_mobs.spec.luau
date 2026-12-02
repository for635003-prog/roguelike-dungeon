-- The city mobs (Ghoul and its GhoulLifeLink, Golem, Monk and its Focus, Senior, Warlock, Succubus)
-- against
-- the compiled original: tests/fixtures/city_mobs.txt, printed by tools/oracle/CityMobsOracle.java
-- (bash tools/oracle/run-city-mobs.sh). Each record replays one case under the printed seed and
-- compares the results and where the generator stands after it (a probe Random.Int(1000)):
-- - mob, roll, chance, loot, drop, restore: the constructors under three seeds (fields,
--   properties, immunities, resistances, sprite class, spawning weight, attack delay, bundle),
--   damage/accuracy/armour rolls, loot chances by the LimitedDrops counters (the golem's equipment,
--   the warlock's healing potions), createLoot with the counters at 0 and 7, rollToDropLoot for a
--   low and a high hero level, and a bundle round trip;
-- - ghoulact, ghouldie, lifelink, ghoulwander: a ghoul making its partner, a ghoul dying beside
--   another (the life link, or a real death), the link acting turn by turn until the ghoul rises
--   (or the link breaks), and a ghoul following its partner while wandering;
-- - golemtele, golemcan, golemhunt, golemwander, golemact: the golem pulling its enemy to it,
--   canTele through walls, one turn of its HUNTING state (attack, approach or pull), its wandering
--   self-teleport and the teleport itself;
-- - monkcd, monkdef, monkparry, monkact: the focus cooldown (spend, move), the focused dodge, the
--   parry that uses up the focus, and a hunting monk's act gaining focus;
-- - wzap, wreach: a Warlock's doAttack on a rat or the hero (the bolt, its hit, degrade on the hero,
--   damage) and its canAttack through walls;
-- - succproc, succblink: a Succubus's attackProc (charming its enemy, or feeding on a charmed one
--   into health and a barrier) and its getCloser (the blink: landing beside a taken cell, around a
--   chasm, failing in a pit; the plain step when close, out of sight, cooling down or rooted).
--
-- The test level is the oracle's: a 20 x 20 CityLevel with walls around, one EmptyRoom over all of
-- it, and a drop() that logs what is dropped and gives a heap whose sprite logs drop(). Every
-- character has a sprite that shows nothing (never visible), so abilities are used at once, as when
-- nobody sees them; the oracle's sprites log status texts, places, moves, zaps, attacks and deaths
-- (a ghoul's also idle() and crumple(), a golem's teleParticles()), and so do these. The hero is a
-- Warrior of level 30 at 17,17. The oracle's CellEmitter is tools/oracle/stubs-traps's, which starts
-- nothing, as here.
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
for line in string.gmatch(fs.readFile("tests/fixtures/city_mobs.txt"), "[^\r\n]+") do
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
			"showInvestigate",
			"hideInvestigate",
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
	if kind == "ghoul" then
		function s:idle()
			log("idle")
		end
		function s:crumple()
			log("crumple")
		end
	elseif kind == "golem" then
		function s:teleParticles(value: boolean)
			log("teleParticles " .. tostring(value))
		end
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
	local l = Class.make(J.CityLevel)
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
	m.sprite = fakeSprite(if Class.isA(m, J.Ghoul) then "ghoul" elseif Class.isA(m, J.Golem) then "golem" else nil)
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
	-- no record kills enough for a badge (the port's badge validators are stubs)
	J.Statistics.enemiesSlain = 0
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
	Ghoul = "Ghoul",
	Golem = "Golem",
	Monk = "Monk",
	Senior = "Senior",
	Warlock = "Warlock",
	Succubus = "Succubus",
}
local function make(name: string): any
	return Class.make(J[CLASSES[name]])
end

local function setDrops(count: number)
	local LD = Dungeon.LimitedDrops
	LD.GOLEM_EQUIP.count = count
	LD.WARLOCK_HP.count = count
end

local function drops(): string
	local LD = Dungeon.LimitedDrops
	return `{LD.GOLEM_EQUIP.count},{LD.WARLOCK_HP.count}`
end

local function contains(a: { number }, v: number): boolean
	return table.find(a, v) ~= nil
end

local function fstr(x: number): string
	return Jm.dstr(f32(x))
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
-- shake, the stub CellEmitter, badges loaded, the GLog lines logged, at depth 17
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
		Dungeon.depth = 17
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
	check(#records.mob == 18, "mob records")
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
		check(fstr(m._lootChance) == want.lootChance, where .. ": lootChance")
		check(lootOf(m.loot) == want.loot, `{where}: loot {lootOf(m.loot)}, want {want.loot}`)
		check(table.concat(props, ",") == want.props, where .. ": properties")
		check(sortedNames(m.immunities) == want.imm, `{where}: immunities {sortedNames(m.immunities)}`)
		check(sortedNames(m.resistances) == want.res, `{where}: resistances {sortedNames(m.resistances)}`)
		check(fstr(m.baseSpeed) == want.baseSpeed, where .. ": baseSpeed")
		check(tostring(m.flying) == want.flying, where .. ": flying")
		check(stateTag(m) == want.state, where .. ": state")
		local sprite = string.match(Class.name(m.spriteClass), "([^%.]+)$")
		check(sprite == want.sprite, `{where}: sprite {sprite}`)
		check(fstr(m:spawningWeight()) == want.weight, `{where}: spawning weight {m:spawningWeight()}`)
		check(fstr(m:attackDelay()) == want.delay, `{where}: attack delay {m:attackDelay()}`)
		check(tostring(next) == want.next, where .. ": the generator after")
		sameBundle(bundleText(m), bundleOf(lines.mob[i]), where)
	end
end)

tests["damage, accuracy and armour rolls are the original's"] = env(function()
	check(#records.roll == 18, "roll records")
	for _, w in records.roll do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local m = make(name)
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
			`roll {seed} {name} dmg={table.concat(dmg, ",")} acc={acc} dr={table.concat(dr, ",")} next={next}`,
			table.concat(w, " ")
		)
	end
end)

tests["loot chances, loot, drops and bundles are the original's"] = env(function()
	check(#records.chance == 24, "chance records")
	for _, w in records.chance do
		local name, want = w[2], kv(w, 3)
		setDrops(tonumber(want.count) :: number)
		local got = make(name):lootChance()
		check(fstr(got) == want.lootChance, `{name} count {want.count}: {got}`)
	end
	setDrops(0)
	check(#records.loot == 96, "loot records")
	for _, w in records.loot do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local count = tonumber(kv(w, 4).count) :: number
		setDrops(count)
		Random.pushGenerator(seed)
		J.Generator.fullReset()
		local m = make(name)
		local item = m:createLoot()
		local next = probe()
		same_(
			`loot {seed} {name} count={count} item={simple(Class.of(item))} qty={item:quantity()} level={item:level()} drops={drops()} next={next}`,
			table.concat(w, " ")
		)
	end
	check(#records.drop == 72, "drop records")
	for i, w in records.drop do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local lvl = tonumber(kv(w, 4).lvl) :: number
		setDrops(0)
		world()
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
	check(#records.restore == 6, "restore records")
	for i, w in records.restore do
		local name = w[2]
		local b = Class.make(J.Bundle)
		make(name):storeInBundle(b)
		b:put("HP", 3)
		b:put("partner_id", 41)
		b:put("times_downed", 2)
		b:put("teleporting", true)
		b:put("self_cooldown", 33)
		b:put("enemy_cooldown", 7)
		b:put("focus_cooldown", f32(4.75))
		b:put("blink_cd", 5)
		local back = make(name)
		back:restoreFromBundle(b)
		sameBundle(bundleText(back), bundleOf(lines.restore[i]), "restore " .. name)
	end
end)

-- ---------------- Ghoul ----------------

local BOX = { cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5), cell(4, 6), cell(5, 6), cell(6, 6) }

local function otherGhoul(g: any): any
	for _, m in Dungeon.level.mobs do
		if m ~= g and Class.isA(m, J.Ghoul) then
			return m
		end
	end
	return nil
end

tests["a ghoul makes its partner as the original's"] = env(function()
	check(#records.ghoulact == 12, "ghoulact records")
	for i, w in records.ghoulact do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		world(if want.walls == "box" then BOX else nil)
		local g = place(make("Ghoul"), cell(5, 5))
		g.state = if want.state == "SLEEPING" then g.SLEEPING else g.WANDERING
		Random.pushGenerator(seed)
		local ret = g:act()
		local next = probe()
		local c = otherGhoul(g)
		local child = if c == nil then "-" else `{c.pos}/{stateTag(c)}`
		local linked = c ~= nil and c.partnerID == g:id() and g.partnerID == c:id()
		same_(
			`ghoulact {seed} state={want.state} walls={want.walls} ret={ret} now={stateTag(g)} pos={g.pos} child={child} linked={linked} mobs={Dungeon.level.mobs:size()} [{logText()}] next={next}`,
			lines.ghoulact[i]
		)
	end
end)

tests["a ghoul dies into its partner's life link as the original's"] = env(function()
	check(#records.ghouldie == 24, "ghouldie records")
	for i, w in records.ghouldie do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local dy, seen = tonumber(want.dy) :: number, want.seen == "1"
		world()
		local a = place(make("Ghoul"), cell(5, 5))
		local b = place(make("Ghoul"), cell(5, 5 + dy))
		local r = target(cell(9, 9))
		if seen then
			fov(b)
		end
		table.clear(LOG)
		local src = if want.cause == "null" then nil elseif want.cause == "chasm" then J.Chasm else r
		Random.pushGenerator(seed)
		a:die(src)
		local next = probe()
		local link = b:buff(J.Ghoul.GhoulLifeLink)
		same_(
			`ghouldie {seed} cause={want.cause} dy={dy} seen={want.seen} linked={a.beingLifeLinked} downed={a.timesDowned} inMobs={Dungeon.level.mobs:contains(
				a
			)} alive={a:isAlive()} active={a:isActive()} host={buffsOf(b)} turns={if link == nil
				then "-"
				else link.turnsToRevive} [{logText()}] next={next}`,
			lines.ghouldie[i]
		)
	end
end)

tests["a ghoul's life link revives it, or breaks, as the original's"] = env(function()
	check(#records.lifelink == 14, "lifelink records")
	for i, w in records.lifelink do
		local seed, c = tonumber(w[2]) :: number, kv(w, 3).case
		world()
		local a = place(make("Ghoul"), cell(5, 5))
		local b = place(make("Ghoul"), cell(5, 7))
		if c == "twice" then
			a.timesDowned = 1
		end
		Random.pushGenerator(seed)
		a:die(nil)
		local Link = J.Ghoul.GhoulLifeLink
		local link = b:buff(Link)
		if c == "blocked" then
			target(cell(5, 5))
		end
		if c == "ally" then
			b.alignment = J.Char.Alignment.ALLY
		end
		-- out of sight: far off, exactly 4 cells away (the link breaks) or 3 (it holds)
		if c == "far" or c == "edge" or c == "near" then
			b.pos = if c == "far" then cell(15, 15) elseif c == "edge" then cell(9, 7) else cell(8, 7)
			b.fieldOfView = J.JArray.new(W * H, false)
		end
		local steps = {}
		local n = 0
		while n < 14 and link ~= nil and link.target ~= nil and link.target:buff(Link) == link do
			link:act()
			table.insert(steps, `{link.turnsToRevive}:{a.HP}:{a.pos}:{a:isAlive()}`)
			n += 1
		end
		local next = probe()
		same_(
			`lifelink {seed} case={c} steps={table.concat(steps, ",")} host={buffsOf(b)} inMobs={Dungeon.level.mobs:contains(
				a
			)} linked={a.beingLifeLinked} [{logText()}] next={next}`,
			lines.lifelink[i]
		)
	end
end)

tests["a wandering ghoul follows its partner as the original's"] = env(function()
	check(#records.ghoulwander == 12, "ghoulwander records")
	for i, w in records.ghoulwander do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local pd = tonumber(want.pdist) :: number
		world()
		local g = place(make("Ghoul"), cell(5, 5))
		g.state = g.WANDERING
		g.target = cell(12, 12)
		if want.pstate ~= "none" then
			local p = place(make("Ghoul"), cell(9, 5))
			p.state = if want.pstate == "WANDERING" then p.WANDERING else p.HUNTING
			p.target = cell(5 + pd, 5)
			g.partnerID = p:id()
		end
		fov(g)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = g.state:continueWandering()
		local next = probe()
		same_(
			`ghoulwander {seed} pstate={want.pstate} pdist={pd} ret={ret} pos={g.pos} target={g.target} [{logText()}] next={next}`,
			lines.ghoulwander[i]
		)
	end
end)

-- ---------------- Golem ----------------

local GOLEM_WALLS = { cell(11, 9), cell(11, 10), cell(11, 11), cell(9, 9) }

local function time100(m: any): number
	return Jm.round(f32(f32(m:cooldown()) * 100))
end

local function xy(s: string): (number, number)
	local x, y = string.match(s, "^(%-?%d+),(%-?%d+)$")
	return tonumber(x) :: number, tonumber(y) :: number
end

tests["a golem pulls its enemy and checks its reach as the original's"] = env(function()
	check(#records.golemtele == 20, "golemtele records")
	for i, w in records.golemtele do
		local ex, ey = xy(w[2])
		local want = kv(w, 3)
		world(if want.walls == "some" then GOLEM_WALLS else nil)
		local g = place(make("Golem"), cell(10, 10))
		local r = target(cell(ex, ey))
		if want.immune == "1" then
			J.Buff.affect(r, J.MagicImmune, 5)
		end
		g.enemy = r
		table.clear(LOG)
		g:teleportEnemy()
		same_(
			`golemtele {ex},{ey} walls={want.walls} immune={want.immune} pos={r.pos} cd={g.enemyTeleCooldown} time={time100(
				g
			)} [{logText()}]`,
			lines.golemtele[i]
		)
	end
	local ring = {}
	for x = 8, 12 do
		table.insert(ring, cell(x, 8))
		table.insert(ring, cell(x, 12))
	end
	for y = 9, 11 do
		table.insert(ring, cell(8, y))
		table.insert(ring, cell(12, y))
	end
	local walls = { none = {}, some = GOLEM_WALLS, ring = ring }
	check(#records.golemcan == 22, "golemcan records")
	for i, w in records.golemcan do
		local tx, ty = xy(w[2])
		local want = kv(w, 3)
		world(walls[want.walls])
		local g = place(make("Golem"), cell(10, 10))
		g.enemyTeleCooldown = tonumber(want.cd) :: number
		same_(`golemcan {tx},{ty} walls={want.walls} cd={want.cd} can={g:canTele(cell(tx, ty))}`, lines.golemcan[i])
	end
end)

tests["a hunting golem attacks, closes in or pulls as the original's"] = env(function()
	check(#records.golemhunt == 84, "golemhunt records")
	local col = { cell(9, 7), cell(9, 8), cell(9, 9), cell(9, 10), cell(9, 11), cell(9, 12), cell(9, 13) }
	for i, w in records.golemhunt do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local dx, cd = tonumber(want.dx) :: number, tonumber(want.cd) :: number
		world(if want.walls == "col" then col else nil)
		local g = place(make("Golem"), cell(5, 10))
		g.state = g.HUNTING
		local r = target(cell(5 + dx, 10))
		g.enemy = r
		g.enemyTeleCooldown = cd
		fov(g)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = g.state:act(g.fieldOfView[r.pos], false)
		local next = probe()
		same_(
			`golemhunt {seed} dx={dx} walls={want.walls} cd={cd} ret={ret} pos={g.pos} enemy={r.pos} HP={r.HP} ecd={g.enemyTeleCooldown} now={stateTag(
				g
			)} [{logText()}] next={next}`,
			lines.golemhunt[i]
		)
	end
end)

tests["a golem wanders and teleports itself as the original's"] = env(function()
	check(#records.golemwander == 24, "golemwander records")
	local box = { cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5), cell(6, 5), cell(4, 6), cell(5, 6), cell(6, 6) }
	for i, w in records.golemwander do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		world(if want.walls == "box" then box else nil)
		local g = place(make("Golem"), cell(5, 5))
		g.state = g.WANDERING
		g.target = if want.target == "far" then cell(14, 14) elseif want.target == "self" then g.pos else -1
		g.selfTeleCooldown = tonumber(want.scd) :: number
		fov(g)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = g.state:continueWandering()
		local next = probe()
		same_(
			`golemwander {seed} target={want.target} walls={want.walls} scd={want.scd} ret={ret} pos={g.pos} now={g.target} tele={g.teleporting} time={time100(
				g
			)} [{logText()}] next={next}`,
			lines.golemwander[i]
		)
	end
	check(#records.golemact == 9, "golemact records")
	for i, w in records.golemact do
		local seed, t = tonumber(w[2]) :: number, kv(w, 3).target
		world()
		local g = place(make("Golem"), cell(5, 5))
		g.teleporting = true
		g.selfTeleCooldown = 3
		g.enemyTeleCooldown = 3
		g.target = if t == "open" then cell(12, 12) elseif t == "hero" then Dungeon.hero.pos else cell(1, 1)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = g:act()
		local next = probe()
		same_(
			`golemact {seed} target={t} ret={ret} pos={g.pos} tele={g.teleporting} scd={g.selfTeleCooldown} ecd={g.enemyTeleCooldown} time={time100(
				g
			)} [{logText()}] next={next}`,
			lines.golemact[i]
		)
	end
end)

-- ---------------- Monk, Senior ----------------

tests["a monk's focus comes, guards and parries as the original's"] = env(function()
	check(#records.monkcd == 6, "monkcd records")
	for i, w in records.monkcd do
		local name, start = w[2], tonumber(kv(w, 3).start) :: number
		world()
		local m = place(make(name), cell(5, 5))
		m.focusCooldown = f32(start)
		m:spend(f32(1.5))
		local a = m.focusCooldown
		m:move(cell(5, 6), false)
		local b = m.focusCooldown
		m:move(cell(5, 7), true)
		local c = m.focusCooldown
		same_(`monkcd {name} start={fstr(start)} spend={fstr(a)} move={fstr(b)} walk={fstr(c)}`, lines.monkcd[i])
	end
	check(#records.monkdef == 16, "monkdef records")
	for i, w in records.monkdef do
		local name, want = w[2], kv(w, 3)
		world()
		local m = place(make(name), cell(5, 5))
		if want.focus == "1" then
			J.Buff.affect(m, J.Monk.Focus)
		end
		m.paralysed = tonumber(want.paralysed) :: number
		m.state = if want.state == "SLEEPING" then m.SLEEPING else m.HUNTING
		same_(
			`monkdef {name} focus={want.focus} paralysed={want.paralysed} state={want.state} def={m:defenseSkill(nil)}`,
			lines.monkdef[i]
		)
	end
	check(#records.monkparry == 8, "monkparry records")
	for i, w in records.monkparry do
		local seed, focus = tonumber(w[2]) :: number, kv(w, 3).focus
		world()
		local m = place(make("Monk"), cell(5, 5))
		if focus == "1" then
			J.Buff.affect(m, J.Monk.Focus)
		end
		table.clear(LOG)
		Random.pushGenerator(seed)
		local verb = m:defenseVerb()
		local next = probe()
		same_(
			`monkparry {seed} focus={focus} verb={(string.gsub(verb, " ", "_"))} cd={fstr(m.focusCooldown)} buffs={buffsOf(
				m
			)} [{logText()}] next={next}`,
			lines.monkparry[i]
		)
	end
	check(#records.monkact == 12, "monkact records")
	for i, w in records.monkact do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local start = tonumber(kv(w, 4).start) :: number
		world()
		local m = place(make(name), cell(12, 12))
		m.state = m.HUNTING
		m.focusCooldown = f32(start)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = m:act()
		local next = probe()
		same_(
			`monkact {seed} {name} start={fstr(start)} ret={ret} pos={m.pos} cd={fstr(m.focusCooldown)} buffs={buffsOf(
				m
			)} state={stateTag(m)} [{logText()}] next={next}`,
			lines.monkact[i]
		)
	end
end)

-- ---------------- Warlock ----------------

tests["a warlock's bolts and reach are the original's"] = env(function()
	check(#records.wzap == 24, "wzap records")
	for i, w in records.wzap do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local dy = tonumber(want.dy) :: number
		world()
		local m = place(make("Warlock"), cell(5, 5))
		local t
		if want.on == "rat" then
			t = target(cell(5, 5 + dy))
		else
			t = Dungeon.hero
			t.pos = cell(5, 5 + dy)
			t.HT = 400
			t.HP = 400
		end
		m.enemy = t
		Random.pushGenerator(seed)
		local ret = m:doAttack(t)
		local next = probe()
		same_(
			`wzap {seed} on={want.on} dy={dy} ret={ret} HP={t.HP} buffs={buffsOf(t)} time={time100(m)} [{logText()}] next={next}`,
			lines.wzap[i]
		)
	end
	local walls = { none = {}, ["6,5"] = { cell(6, 5) }, ["5,7+6,6+4,6"] = { cell(5, 7), cell(6, 6), cell(4, 6) } }
	check(#records.wreach == 185, "wreach records")
	for i, w in records.wreach do
		local x, y = xy(w[2])
		local wall = kv(w, 3).walls
		check(not contains(walls[wall], cell(x, y)), "a wall cell")
		world(walls[wall])
		local m = place(make("Warlock"), cell(5, 5))
		local r = target(cell(x, y))
		same_(`wreach {x},{y} walls={wall} canAttack={m:canAttack(r)}`, lines.wreach[i])
	end
end)

-- ---------------- Succubus ----------------

tests["a succubus's charm and blink are the original's"] = env(function()
	check(#records.succproc == 19, "succproc records")
	local charms = 0
	for i, w in records.succproc do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local hp, dmg = tonumber(want.hp) :: number, tonumber(want.dmg) :: number
		world()
		local m = place(make("Succubus"), cell(5, 5))
		local r = target(cell(5, 6))
		if want.charmed == "1" then
			J.Buff.affect(r, J.Charm, f32(5))
		end
		m.HP = hp
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = m:attackProc(r, dmg)
		local next = probe()
		local bar = m:buff(J.Barrier)
		local ch = r:buff(J.Charm)
		local obj = ch ~= nil and ch.object == m:id()
		local shield = if bar == nil then "-" else tostring(bar:shielding())
		local ign = ch ~= nil and ch.ignoreNextHit
		if want.charmed == "0" and obj then
			charms += 1
		end
		same_(
			`succproc {seed} charmed={want.charmed} hp={hp} dmg={dmg} ret={ret} HP={m.HP} buffs={buffsOf(m)} shield={shield} tbuffs={buffsOf(
				r
			)} obj={obj} ign={ign} [{logText()}] next={next}`,
			lines.succproc[i]
		)
	end
	check(charms > 0, "no record charms the rat")

	check(#records.succblink == 44, "succblink records")
	local blinks = {}
	for i, w in records.succblink do
		local seed, c = tonumber(w[2]) :: number, kv(w, 3).case
		local l = world(if c == "wall" then { cell(10, 5) } else nil)
		local to = if c == "close"
			then cell(7, 5)
			elseif c == "far" then cell(12, 5)
			elseif c == "diag" then cell(9, 9)
			else cell(10, 5)
		if c == "chasm" or c == "pit" then
			for dy = -1, 1 do
				for dx = -1, 1 do
					if c == "pit" or (dx == 0 and dy == 0) then
						l.map[cell(10 + dx, 5 + dy)] = Terrain.CHASM
					end
				end
			end
			l:buildFlagMaps()
		end
		local m = place(make("Succubus"), cell(5, 5))
		if c == "taken" then
			target(to)
		end
		if c == "cooldown" then
			m.blinkCooldown = 3
		end
		if c == "rooted" then
			m.rooted = true
		end
		if c ~= "blind" then
			fov(m)
		end
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = m:getCloser(to)
		local next = probe()
		if string.find(logText(), "place", 1, true) then
			blinks[c] = true
		end
		same_(
			`succblink {seed} case={c} ret={ret} pos={m.pos} cd={m.blinkCooldown} time={time100(m)} [{logText()}] next={next}`,
			lines.succblink[i]
		)
	end
	check(blinks.open and blinks.taken and blinks.chasm and not blinks.pit, "the blink cases")
end)

return tests
