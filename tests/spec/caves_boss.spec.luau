-- The DM-300 fight (CavesBossLevel with its PylonEnergy, DM300 with its FallingRockBuff, Pylon,
-- DelayedRockFall) against the compiled original: tests/fixtures/caves_boss.txt, printed by
-- tools/oracle/CavesBossOracle.java (bash tools/oracle/run-caves-boss.sh). Every record starts from
-- the arena CavesBossLevel.build() makes under its seed, with the four pylons of createMobs(), the
-- hero (a Warrior of 300 HP and level 30) and, where needed, DM-300, and compares what the case does
-- and where the generator stands after it (a probe Random.Int(1000)):
-- - arena: the map's hash, entrance, exit and pylons; cells: invalidHeroPos over every cell,
--   setCellToWater around the pylons, randomRespawnCell for no one and for DM-300;
-- - seal: the hero by a pylon seals the arena and lets DM-300 in;
-- - charge: hits on DM-300 until it supercharges, the pylon it wakes, the energy on the wires, and
--   each woken pylon killed (it loses the charge), at both boss strengths;
-- - rocks, fall, gas: dropRocks with the knockback cases, a FallingRockBuff landing on the hero, rats,
--   a pylon and DM-300 itself, ventGas and the gas actor it queues;
-- - ability: one act() of a hunting DM-300 choosing and using its abilities, or too early for one;
-- - move, dig: stepping onto a wire (the shield, not where energised), and a supercharged DM-300
--   digging through the arena's wall;
-- - die: its death (shards, the gate opening, the energy cleared, the score);
-- - pylondmg, shock, energy: a pylon's damage cap, its shocks around it, and the energy's turn;
-- - text, vis, energydesc, bossdesc, pylondesc: the arena's and CavesLevel's tile texts, the arena
--   visuals' names and descriptions, and the descriptions of DM-300 and a pylon;
-- - restore: DM300, Pylon and FallingRockBuff bundle round trips.
--
-- What a headless oracle cannot reach: DM-300's death while the hero lives (bossSlain shows a banner
-- in a scene), the custom tilemaps' create() (they load a texture), and everything drawn. Sprites
-- are never visible here, so DM-300 vents and drops rocks at once rather than through its sprite's
-- zap and slam, and the pylons shock without lightning. A FallingRockBuff with no positions throws
-- in the original's storeInBundle (Bundle.put of a null int[]); the fight sets them as it makes the
-- buff, so the restore case sets them first.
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
local JArray = J.JArray

local Random = J.Random
local Dungeon = J.Dungeon
local Terrain = J.Terrain
local Actor = J.Actor

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local records: { [string]: { { string } } } = {}
local lines: { [string]: { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/caves_boss.txt"), "[^\r\n]+") do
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

local function sameBundle(got: string, want: string, where: string)
	local d = same(plain(Json.decode(want)), plain(Json.decode(got)), "bundle")
	check(d == nil, `{where}: {d}`)
end

local function same_(got: string, want: string)
	check(got == want, string.format("\n got  %s\n want %s", got, want))
end

local function hex(s: string?): string
	if s == nil then
		return "null"
	end
	local out = {}
	for i = 1, #s do
		table.insert(out, string.format("%02x", string.byte(s, i)))
	end
	return if #out == 0 then "-" else table.concat(out)
end

local function probe(): number
	local next = Random.Int(1000)
	Random.popGenerator()
	return next
end

local function cd100(a: any): number
	return Jm.round(f32(f32(a:cooldown()) * 100))
end

local function buffsOf(ch: any): string
	local out = {}
	for _, b in ch:buffs() do
		table.insert(out, simple(Class.of(b)) .. ":" .. cd100(b))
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

local function blobCount(type_: any): number
	local b = Dungeon.level.blobs:get(type_)
	local n = 0
	if b ~= nil then
		for i = 0, Dungeon.level:length() - 1 do
			if b.cur[i] > 0 then
				n += 1
			end
		end
	end
	return n
end

-- ---------------- the sprites ----------------

local LOG: { string } = {}
local function log(s: string)
	table.insert(LOG, s)
end
local function logText(): string
	return table.concat(LOG, ";")
end

local function noop() end

-- the oracle's RecSprite (a MobSprite with a Group for a parent, never visible, logging some calls),
-- with the metatable `cls` for the PylonSprite and DM300Sprite the fight casts to
local function fakeSprite(cls: any?): any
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
	s.isVisible = function(self: any): boolean
		return self.visible
	end
	if cls ~= nil then
		setmetatable(s, cls)
	end
	return s
end

local function pylonSprite(): any
	local s = fakeSprite(J.PylonSprite)
	function s:activate()
		log("activate")
	end
	return s
end

local function dm300Sprite(): any
	local s = fakeSprite(J.DM300Sprite)
	function s:updateChargeState(enraged: boolean)
		log("chargeState " .. tostring(enraged))
	end
	function s:charge()
		log("charge")
	end
	function s:slam(c: number)
		log("slam " .. c)
	end
	return s
end

local heapSprite: any = {}
function heapSprite:drop(from: number?)
	log(if from == nil then "sprite drop" else "sprite drop " .. from)
end

-- ---------------- the arena ----------------

local CavesBossLevel = J.CavesBossLevel
local PylonEnergy = CavesBossLevel.PylonEnergy
local PYLONS = CavesBossLevel.pylonPositions

local arena: any
local hero: any
local W = 33

local function cell(x: number, y: number): number
	return x + y * W
end

-- the arena under the seed: build() (retried as Level.create retries it), flag maps, the pylons.
-- Level.mobs is a HashSet, which in Java iterates in identity-hash order, different every run:
-- where a record prints that order (`order=`, the pylons' cells), the pylons go into the port's
-- set, which keeps insertion order for objects, in the same order.
local function build(seed: number, order: string?): any
	Actor.clear()
	local l = Class.make(CavesBossLevel)
	l.mobs = Class.make(J.HashSet)
	l.heaps = Class.make(J.SparseArray)
	l.blobs = Class.make(J.HashMap)
	l.plants = Class.make(J.SparseArray)
	l.traps = Class.make(J.SparseArray)
	l.drop = function(_self: any, item: any, c: number): any
		log(string.format("drop %sx%d %d", simple(Class.of(item)), item:quantity(), c))
		return { sprite = heapSprite }
	end
	Dungeon.level = l
	Random.pushGenerator(seed)
	repeat
		l.transitions = Class.make(J.ArrayList)
		l.customTiles = Class.make(J.ArrayList)
		l.customTerrain = Class.make(J.ArrayList)
		l.customWalls = Class.make(J.ArrayList)
	until l:build()
	l:buildFlagMaps()
	l:cleanWalls()
	l:createMobs()
	Random.popGenerator()
	W = l:width()
	if order ~= nil then
		local byPos = {}
		for _, m in l.mobs:toArray() do
			byPos[m.pos] = m
			l.mobs:remove(m)
		end
		for pos in string.gmatch(order, "%d+") do
			l.mobs:add(byPos[tonumber(pos)])
		end
	end
	for _, m in l.mobs do
		m.sprite = pylonSprite()
		m.fieldOfView = JArray.new(l:length(), false)
		Actor.add(m)
	end
	hero = Class.make(J.Hero)
	hero.heroClass = J.HeroClass.WARRIOR
	hero.lvl = 30
	hero.HT = 300
	hero.HP = 300
	hero.pos = l:entrance()
	hero.sprite = fakeSprite()
	hero.fieldOfView = JArray.new(l:length(), false)
	Dungeon.hero = hero
	Actor.add(hero)
	arena = l
	table.clear(LOG)
	return l
end

local function place(m: any, pos: number): any
	m.pos = pos
	if m.sprite == nil then
		m.sprite = fakeSprite()
	end
	m.fieldOfView = JArray.new(arena:length(), false)
	arena.mobs:add(m)
	Actor.add(m)
	return m
end

local function boss(pos: number): any
	local d = Class.make(J.DM300)
	d.sprite = dm300Sprite()
	return place(d, pos)
end

local function rat(pos: number): any
	local r = place(Class.make(J.Rat), pos)
	r.HT = 500
	r.HP = 500
	return r
end

local function fov(m: any)
	m.fieldOfView = JArray.new(arena:length(), false)
	arena:updateFieldOfView(m, m.fieldOfView)
end

local function pylonAt(pos: number): any
	for _, m in arena.mobs do
		if Class.isA(m, J.Pylon) and m.pos == pos then
			return m
		end
	end
	return nil
end

local function firstCell(ok: (number) -> boolean): number
	for c = 0, arena:length() - 1 do
		if ok(c) then
			return c
		end
	end
	return -1
end

local function free(c: number): boolean
	return arena.passable[c] and Actor.findChar(c) == nil
end

local function mapHash(): number
	local h = 0
	for i = 0, arena:length() - 1 do
		h = (h * 31 + arena.map[i]) % 4294967296
	end
	return h
end

-- a free open cell of the arena near (x, y): the first one in cell order within distance 2
local function near(x: number, y: number): number
	local c0 = cell(x, y)
	return firstCell(function(c)
		return free(c) and arena.openSpace[c] and arena.map[c] ~= Terrain.INACTIVE_TRAP and arena:distance(c, c0) <= 2
	end)
end

local function pylonState(): string
	local out = {}
	for _, pos in PYLONS do
		local p = pylonAt(pos)
		table.insert(out, if p == nil then "dead" else p.alignment:name())
	end
	return table.concat(out, ",")
end

-- the gas actor ventGas queues: what is in the actor list and is no Char, Buff or Blob
local function queued(): { any }
	local out = {}
	for _, a in Actor.all() do
		if not Class.isA(a, J.Char) and not Class.isA(a, J.Buff) and not Class.isA(a, J.Blob) then
			table.insert(out, a)
		end
	end
	return out
end

local function challenge(on: boolean)
	Dungeon.challenges = if on then J.Challenges.STRONGER_BOSSES else 0
end

-- ---------------- the environment of a case ----------------

local function trim(s: string): string
	return (string.gsub(s, "^%s+", ""):gsub("%s+$", ""))
end

local listener = function(text: string): boolean
	log("glog " .. trim(text))
	return false
end

-- the oracle's game: no scene up, a bare cell selector, a camera to shake, the stub CellEmitter,
-- badges loaded, the GLog lines logged, at depth 15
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
		Dungeon.depth = 15
		local ok, err = xpcall(test, debug.traceback)
		J.GLog.update:remove(listener)
		putEmitter()
		putSelector()
		J.Game.instance = game
		J.Camera.main = camera
		for k, v in saved do
			Dungeon[k] = v
		end
		PylonEnergy.energySourceSprite = nil
		Actor.clear()
		J.Random.resetGenerators()
		if not ok then
			error(err, 0)
		end
	end
end

local tests = {}

tests["the arena, its cells and the seal are the original's"] = env(function()
	check(#records.arena == 6, "arena records")
	for i, w in records.arena do
		local seed = tonumber(w[2]) :: number
		build(seed)
		local p = {}
		for _, pos in PYLONS do
			local py = pylonAt(pos)
			table.insert(p, if py == nil then "-" else `{py.pos}:{py.HP}:{py.targetNeighbor}`)
		end
		Random.pushGenerator(seed)
		local next = probe()
		same_(
			`arena {seed} map={mapHash()} entrance={arena:entrance()} exit={arena:exit()} pylons={table.concat(p, ",")} next={next}`,
			lines.arena[i]
		)
	end
	check(#records.cells == 6, "cells records")
	for i, w in records.cells do
		local seed = tonumber(w[2]) :: number
		build(seed)
		local inv = {}
		for c = 0, arena:length() - 1 do
			if arena:invalidHeroPos(c) then
				table.insert(inv, c)
			end
		end
		local water = {}
		for _, pos in PYLONS do
			for k = 0, 24 do
				local c = pos + (k % 5 - 2) + (k // 5 - 2) * W
				if c >= 0 and c < arena:length() then
					local before = arena.map[c]
					local set = arena:setCellToWater(false, c)
					table.insert(water, `{c}:{if set then 1 else 0}:{arena.map[c]}`)
					if set then
						arena.map[c] = before
						arena:buildFlagMaps()
					end
				end
			end
		end
		Random.pushGenerator(seed)
		local r1 = arena:randomRespawnCell(nil)
		local r2 = arena:randomRespawnCell(nil)
		local d = Class.make(J.DM300)
		local l1 = arena:randomRespawnCell(d)
		local l2 = arena:randomRespawnCell(d)
		local next = probe()
		same_(
			`cells {seed} invalid={table.concat(inv, ",")} water={table.concat(water, ",")} respawn={r1},{r2} large={l1},{l2} next={next}`,
			lines.cells[i]
		)
	end
	check(#records.seal == 12, "seal records")
	for i, w in records.seal do
		local seed = tonumber(w[2]) :: number
		local which = tonumber(kv(w, 3).pylon) :: number
		build(seed)
		local py = PYLONS[which]
		J.Statistics.qualifiedForBossChallengeBadge = false
		hero.pos = firstCell(function(c)
			return free(c) and arena:distance(c, py) <= 3 and arena:distance(c, py) >= 2
		end)
		table.clear(LOG)
		Random.pushGenerator(seed * 10 + which)
		arena:occupyCell(hero)
		local next = probe()
		local b = nil
		for _, m in arena.mobs do
			if Class.isA(m, J.DM300) then
				b = m
			end
		end
		local bossText = if b == nil then "-" else `{b.pos}:{b.state == b.WANDERING}`
		same_(
			`seal {seed} pylon={which} locked={arena.locked} boss={bossText} entrance={arena.map[arena:entrance()]} gate={arena.map[cell(
				14,
				13
			)]} heroAt={hero.pos} buffs={buffsOf(hero)} qualified={J.Statistics.qualifiedForBossChallengeBadge} [{logText()}] next={next}`,
			lines.seal[i]
		)
	end
end)

tests["DM-300 charges, wakes the pylons and loses its charge as the original's"] = env(function()
	check(#records.charge == 12, "charge records")
	for i, w in records.charge do
		local seed = tonumber(w[2]) :: number
		local chal = tonumber(kv(w, 3).chal) :: number
		local order = kv(w, 3).order
		build(seed, order)
		challenge(chal == 1)
		hero.pos = near(16, 30)
		Random.pushGenerator(seed)
		local d = boss(near(16, 20))
		local src = rat(near(10, 25))
		local s = {}
		for _, hit in { 40, 60, 30, 5, 80, 30, 10 } do
			d:damage(hit, src)
			table.insert(
				s,
				` {hit}:{d.HP}:{d:isSupercharged()}:{d.pylonsActivated}:{pylonState()}:{blobCount(PylonEnergy)}`
			)
			for _, pos in PYLONS do
				local p = pylonAt(pos)
				if p ~= nil and p.alignment == J.Char.Alignment.ENEMY and d:isSupercharged() then
					p:die(nil)
					arena.mobs:remove(p)
					table.insert(
						s,
						`|kill{pos}:{d:isSupercharged()}:{d.turnsSinceLastAbility}:{blobCount(PylonEnergy)}`
					)
					break
				end
			end
		end
		local next = probe()
		same_(
			`charge {seed} chal={chal} order={order}{table.concat(s)} alive={d:isAlive()} [{logText()}] next={next}`,
			lines.charge[i]
		)
		challenge(false)
	end
end)

tests["the rocks and the gas fall where the original's do"] = env(function()
	check(#records.rocks == 18, "rocks records")
	for i, w in records.rocks do
		local seed = tonumber(w[2]) :: number
		local c = kv(w, 3).case
		build(seed)
		local d = boss(near(16, 20))
		local dist = if c == "far" then 4 elseif c == "two" then 2 else 1
		hero.pos = firstCell(function(x)
			return free(x)
				and arena:distance(x, d.pos) == dist
				and arena:trueDistance(x, d.pos) == dist
				and x // W == d.pos // W
		end)
		if hero.pos == -1 then
			hero.pos = firstCell(function(x)
				return free(x) and arena:distance(x, d.pos) == dist
			end)
		end
		fov(d)
		table.clear(LOG)
		Random.pushGenerator(seed)
		d:dropRocks(hero)
		local next = probe()
		local b = d:buff(J.DM300.FallingRockBuff)
		local pos = {}
		for _, p in b.rockPositions do
			table.insert(pos, p)
		end
		same_(
			`rocks {seed} case={c} boss={d.pos} rocks={table.concat(pos, ",")} delay={cd100(b)} heroAt={hero.pos} actors={#queued()} [{logText()}] next={next}`,
			lines.rocks[i]
		)
	end
	check(#records.fall == 12, "fall records")
	for i, w in records.fall do
		local seed = tonumber(w[2]) :: number
		local chal = tonumber(kv(w, 3).chal) :: number
		build(seed)
		challenge(chal == 1)
		local d = boss(near(16, 20))
		local r = rat(near(10, 25))
		local wk = rat(near(22, 25))
		wk.HP = 3
		hero.pos = near(16, 31)
		local empty = near(12, 30)
		local p = pylonAt(PYLONS[1])
		local cells = Class.make(J.ArrayList)
		for _, c in { hero.pos, r.pos, wk.pos, p.pos, d.pos, empty } do
			cells:add(c)
		end
		local b = J.Buff.append(d, J.DM300.FallingRockBuff, 1)
		b:setRockPositions(cells)
		table.clear(LOG)
		Random.pushGenerator(seed)
		b:act()
		local next = probe()
		same_(
			`fall {seed} chal={chal} hero={hero.HP}:{buffsOf(hero)} rat={r.HP}:{buffsOf(r)} weak={wk.HP}:{wk:isAlive()} pylon={p.HP} boss={d.HP}:{buffsOf(
				d
			)} [{logText()}] next={next}`,
			lines.fall[i]
		)
		challenge(false)
	end
	check(#records.gas == 18, "gas records")
	for i, w in records.gas do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local chal, dist = tonumber(want.chal) :: number, tonumber(want.dist) :: number
		build(seed)
		challenge(chal == 1)
		local d = boss(near(16, 20))
		hero.pos = firstCell(function(x)
			return free(x) and arena:distance(x, d.pos) == dist and x // W == d.pos // W
		end)
		table.clear(LOG)
		Random.pushGenerator(seed)
		d:ventGas(hero)
		local q = queued()
		local gas = q[#q]
		local delay = cd100(gas)
		gas:act()
		local next = probe()
		same_(
			`gas {seed} chal={chal} dist={dist} boss={d.pos} hero={hero.pos} delay={delay} gas={blobCells(J.ToxicGas)} [{logText()}] next={next}`,
			lines.gas[i]
		)
		challenge(false)
	end
end)

tests["DM-300's turns, steps, digging and death are the original's"] = env(function()
	check(#records.ability == 30, "ability records")
	for i, w in records.ability do
		local seed, c = tonumber(w[2]) :: number, w[3]
		build(seed)
		local d = boss(near(16, 20))
		local dist = if c == "adjacent" then 1 else 4
		hero.pos = firstCell(function(x)
			return free(x) and arena:distance(x, d.pos) == dist and x // W == d.pos // W
		end)
		d.state = d.HUNTING
		d.enemy = hero
		fov(d)
		d.turnsSinceLastAbility = if c == "early" then 2 else 10
		d.abilityCooldown = 5
		d.lastAbility = if c == "gas" then 1 elseif c == "rocks" then 2 else 0
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = d:act()
		local next = probe()
		local b = d:buff(J.DM300.FallingRockBuff)
		same_(
			`ability {seed} {c} ret={ret} last={d.lastAbility} turns={d.turnsSinceLastAbility} cooldown={d.abilityCooldown} rocks={if b
					== nil
				then 0
				else b.rockPositions.length} gas={#queued()} boss={d.pos} hero={hero.pos} time={cd100(d)} [{logText()}] next={next}`,
			lines.ability[i]
		)
	end
	check(#records.move == 24, "move records")
	for i, w in records.move do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		build(seed)
		local function firstFreeOpenNeighbour(t: number): number
			for _, k in J.PathFinder.NEIGHBOURS8 do
				local c = t + k
				if free(c) and arena.openSpace[c] and arena.map[c] ~= Terrain.INACTIVE_TRAP then
					return c
				end
			end
			return -1
		end
		local wire = firstCell(function(t)
			return arena.map[t] == Terrain.INACTIVE_TRAP and arena.openSpace[t] and firstFreeOpenNeighbour(t) ~= -1
		end)
		local d = boss(firstFreeOpenNeighbour(wire))
		d.HP = 200
		d.state = if want.state == "HUNTING" then d.HUNTING else d.WANDERING
		if want.energized == "1" then
			J.GameScene.add(J.Blob.seed(wire, 1, PylonEnergy))
		end
		if want.seen == "1" then
			arena.heroFOV[wire] = true
		end
		table.clear(LOG)
		-- the one-argument move, the call Mob.getCloser makes (Java: Char.move(int) is move(step, true))
		d:move(wire)
		local b = d:buff(J.Barrier)
		same_(
			`move {seed} state={want.state} energized={want.energized} seen={want.seen} at={d.pos} shield={if b
					== nil
				then -1
				else b:shielding()} [{logText()}]`,
			lines.move[i]
		)
	end
	check(#records.dig == 24, "dig records")
	for i, w in records.dig do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local row, chal = tonumber(want.row) :: number, tonumber(want.chal) :: number
		build(seed)
		challenge(chal == 1)
		local start = firstCell(function(c)
			return c // W == row and free(c) and arena.openSpace[c]
		end)
		local d = boss(start)
		d.supercharged = true
		d.state = d.HUNTING
		fov(d)
		local target = cell(start % W - 3, row)
		local before = {}
		for k = 0, arena:length() - 1 do
			before[k] = arena.map[k]
		end
		table.clear(LOG)
		Random.pushGenerator(seed)
		local ret = d:getCloser(target)
		local next = probe()
		local dug = {}
		for k = 0, arena:length() - 1 do
			if before[k] ~= arena.map[k] then
				table.insert(dug, `{k}:{arena.map[k]}`)
			end
		end
		same_(
			`dig {seed} row={row} chal={chal} start={start} ret={ret} pos={d.pos} dug={if #dug == 0
				then "-"
				else table.concat(dug, ",")} time={cd100(d)} [{logText()}] next={next}`,
			lines.dig[i]
		)
		challenge(false)
	end
	check(#records.die == 6, "die records")
	for i, w in records.die do
		local seed = tonumber(w[2]) :: number
		build(seed)
		local d = boss(near(16, 20))
		J.GameScene.add(J.Blob.seed(near(10, 20), 1, PylonEnergy))
		arena.locked = true
		hero.HP = 0
		J.Statistics.bossScores[2] = 0
		J.Statistics.qualifiedForBossChallengeBadge = false
		table.clear(LOG)
		Random.pushGenerator(seed)
		d:die(nil)
		local next = probe()
		local gate = CavesBossLevel.gate
		local g = {}
		for x = gate.left, gate.right - 1 do
			table.insert(g, arena.map[cell(x, gate.top)])
		end
		same_(
			`die {seed} boss={d.pos} [{logText()}] entrance={arena.map[arena:entrance()]} gate={table.concat(g, ",")} locked={arena.locked} energy={blobCount(
				PylonEnergy
			)} score={J.Statistics.bossScores[2]} next={next}`,
			lines.die[i]
		)
	end
end)

tests["the pylons' damage cap, shocks and energy are the original's"] = env(function()
	check(#records.pylondmg == 4, "pylondmg records")
	for i, w in records.pylondmg do
		local want = kv(w, 2)
		build(1)
		challenge(want.chal == "1")
		local p = pylonAt(PYLONS[0])
		if want.active == "1" then
			p:activate()
		end
		local src = rat(near(16, 30))
		local s = {}
		for dmg = 1, 45 do
			p.HP = p.HT
			p:damage(dmg, src)
			table.insert(s, `{dmg}:{p.HT - p.HP}`)
		end
		same_(`pylondmg active={want.active} chal={want.chal} HT={p.HT} lost={table.concat(s, ",")}`, lines.pylondmg[i])
		challenge(false)
	end
	check(#records.shock == 48, "shock records")
	for i, w in records.shock do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local which, chal, tn =
			tonumber(want.pylon) :: number, tonumber(want.chal) :: number, tonumber(want.tn) :: number
		build(seed)
		challenge(chal == 1)
		local p = pylonAt(PYLONS[which])
		p:activate()
		local rats = {}
		for k = 0, 7 do
			local c = p.pos + J.PathFinder.CIRCLE8[k]
			rats[k] = if free(c) then rat(c) else false
		end
		p.targetNeighbor = tn
		table.clear(LOG)
		Random.pushGenerator(seed)
		p:act()
		local next = probe()
		local s = {}
		for k = 0, 7 do
			table.insert(s, if rats[k] then tostring(rats[k].HP) else "-")
		end
		same_(
			`shock {seed} pylon={which} chal={chal} tn={tn} rats={table.concat(s, ",")} now={p.targetNeighbor} time={cd100(
				p
			)} [{logText()}] next={next}`,
			lines.shock[i]
		)
		challenge(false)
	end
	check(#records.energy == 12, "energy records")
	for i, w in records.energy do
		local seed = tonumber(w[2]) :: number
		local source = kv(w, 3).source
		local order = kv(w, 3).order
		build(seed, order)
		hero.pos = near(8, 18)
		Random.pushGenerator(seed)
		arena:activatePylon()
		local woke = pylonState()
		local cells = blobCount(PylonEnergy)
		local wire = firstCell(function(c)
			return free(c) and arena.map[c] == Terrain.INACTIVE_TRAP
		end)
		local r = rat(wire)
		local water = firstCell(function(c)
			return free(c) and arena.map[c] == Terrain.WATER
		end)
		local rw = rat(water)
		hero.pos = firstCell(function(c)
			return free(c) and arena.map[c] == Terrain.INACTIVE_TRAP
		end)
		PylonEnergy.energySourceSprite = if source == "pylon" then pylonAt(PYLONS[0]).sprite else nil
		J.Statistics.bossScores[2] = 0
		J.Statistics.qualifiedForBossChallengeBadge = true
		local b = arena.blobs:get(PylonEnergy)
		table.clear(LOG)
		b:act()
		local next = probe()
		same_(
			`energy {seed} source={source} order={order} woke={woke} cells={cells} rat={r.HP}:{buffsOf(r)} water={rw.HP} hero={hero.HP} score={J.Statistics.bossScores[2]} qualified={J.Statistics.qualifiedForBossChallengeBadge} vol={b.volume} after={blobCount(
				PylonEnergy
			)} [{logText()}] next={next}`,
			lines.energy[i]
		)
		PylonEnergy.energySourceSprite = nil
	end
end)

tests["the arena's texts and the bundles are the original's"] = env(function()
	build(1)
	local caves = Class.make(J.CavesLevel)
	check(#records.text == 38, "text records")
	for t = 0, 37 do
		same_(
			`text {t} name={hex(arena:tileName(t))} desc={hex(arena:tileDesc(t))} cavesName={hex(caves:tileName(t))} cavesDesc={hex(
				caves:tileDesc(t)
			)}`,
			lines.text[t + 1]
		)
	end
	local vis = nil
	for _, c in arena.customTiles do
		if Class.isA(c, CavesBossLevel.ArenaVisuals) then
			vis = c
		end
	end
	local wire = firstCell(function(c)
		return arena.map[c] == Terrain.INACTIVE_TRAP
	end)
	local at = { { wire % W, wire // W - 12 }, { 15, 1 }, { 3, 5 } }
	for k, p in at do
		same_(`vis {p[1]},{p[2]} name={hex(vis:name(p[1], p[2]))} desc={hex(vis:desc(p[1], p[2]))}`, lines.vis[k])
	end
	local gate = CavesBossLevel.gate
	for x = gate.left, gate.right - 1 do
		J.Level.set(cell(x, 13), Terrain.EMPTY)
	end
	same_(`vis 15,1 broken desc={hex(vis:desc(15, 1))}`, lines.vis[4])
	same_(`energydesc {hex(Class.make(PylonEnergy):tileDesc())}`, lines.energydesc[1])
	local d = boss(near(16, 20))
	same_(`bossdesc 0 {hex(d:description())}`, lines.bossdesc[1])
	d.supercharged = true
	same_(`bossdesc 1 {hex(d:description())}`, lines.bossdesc[2])
	local p = pylonAt(PYLONS[0])
	same_(`pylondesc 0 {hex(p:description())}`, lines.pylondesc[1])
	p:activate()
	same_(`pylondesc 1 {hex(p:description())}`, lines.pylondesc[2])

	local function roundTrip(make: () -> any, changes: (any) -> ()): string
		local b = Class.make(J.Bundle)
		make():storeInBundle(b)
		changes(b)
		local back = make()
		back:restoreFromBundle(b)
		local again = Class.make(J.Bundle)
		back:storeInBundle(again)
		return again:toString()
	end
	local bundles = {
		DM300 = roundTrip(function()
			local m = Class.make(J.DM300)
			m.sprite = dm300Sprite()
			return m
		end, function(b)
			b:put("HP", 77)
			b:put("pylons_activated", 1)
			b:put("supercharged", true)
			b:put("charge_announced", true)
			b:put("turns_since_last_ability", 4)
			b:put("ability_cooldown", 6)
			b:put("last_ability", 2)
		end),
		Pylon = roundTrip(function()
			return Class.make(J.Pylon)
		end, function(b)
			b:put("alignment", J.Char.Alignment.ENEMY)
			b:put("target_neighbour", 5)
		end),
		FallingRockBuff = roundTrip(function()
			local f = Class.make(J.DM300.FallingRockBuff)
			f.rockPositions = JArray.of(7, 8)
			return f
		end, function(b)
			b:put("positions", JArray.of(3, 40, 500))
		end),
	}
	check(#records.restore == 3, "restore records")
	for k, w in records.restore do
		sameBundle(bundles[w[2]], string.match(lines.restore[k], " bundle=(.*)$") :: string, "restore " .. w[2])
	end
end)

return tests
