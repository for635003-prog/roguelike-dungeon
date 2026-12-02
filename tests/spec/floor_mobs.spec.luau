-- The floor 1-5 mobs ported with the levelgen package (Thief, Bandit, GnollExile, HermitCrab)
-- against the compiled original: tests/fixtures/floor_mobs.txt, printed by
-- tools/oracle/FloorMobsOracle.java (bash tools/oracle/run-floor-mobs.sh). Each record replays one
-- case under the printed seed and compares the results and where the generator stands after it (a
-- probe Random.Int(1000)): the constructors with their fields and bundles, the damage, accuracy and
-- armour rolls, the loot chances and drops (the Thief's falling by a third per drop), the Thief's
-- speed with and without an item, the exile's reach of two and its drops, and a bundle round trip.
-- Their AI states run in the game's turns, which a headless oracle cannot reach without a hero
-- that acts; the levelgen fixtures check their state tags and bundles on real floors.
--
-- The test level is the oracle's: a SewerLevel with walls around, one EmptyRoom over all of it,
-- and a drop() that logs what is dropped and gives a heap whose sprite logs drop(). The hero is a
-- real Hero, a Warrior with nothing on it, as the oracle's.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm
local Json = J.Json

local Random = J.Random
local Dungeon = J.Dungeon
local Terrain = J.Terrain

local W, H = 20, 20

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local records: { [string]: { { string } } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/floor_mobs.txt"), "[^\r\n]+") do
	local w = {}
	for t in string.gmatch(line, "%S+") do
		table.insert(w, t)
	end
	records[w[1]] = records[w[1]] or {}
	table.insert(records[w[1]], w)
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

-- Java's Double.toString of a float, as a number to compare with
local function float(s: string): number
	return tonumber(s) :: number
end

-- a Json value as plain tables, numbers compared as floats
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
		return if a == b or Jm.f32(a) == Jm.f32(b) then nil else `{path}: {a} ~= {b}`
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

local function seeded(seed: number, fn: () -> ()): number
	Random.pushGenerator(seed)
	local ok, err = pcall(fn)
	local next = Random.Int(1000)
	Random.popGenerator()
	if not ok then
		error(err, 0)
	end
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

-- ---------- the test level and the hero ----------

local LOG: { string } = {}
local function log(s: string)
	table.insert(LOG, s)
end

local heapSprite: any = {}
function heapSprite:drop(from: number?)
	log(if from == nil then "sprite drop" else "sprite drop " .. from)
end

local function cell(x: number, y: number): number
	return x + y * W
end

local function makeLevel(walls: { number }?): any
	local l = Class.make(J.SewerLevel)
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
	hero.pos = pos
	Dungeon.hero = hero
	return hero
end

local saved = { hero = Dungeon.hero, level = Dungeon.level, depth = Dungeon.depth, challenges = Dungeon.challenges }
Dungeon.challenges = 0
Dungeon.depth = 4
newHero(0)

local function make(name: string): any
	return Class.make(J[name])
end

local tests = {}

tests["the constructors, fields and bundles are the original's"] = function()
	check(#records.mob == 16, "mob records")
	for _, w in records.mob do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local want = kv(w, 4)
		local m
		local next = seeded(seed, function()
			m = make(name)
		end)
		local props = {}
		for _, p in m._properties do
			table.insert(props, p:name())
		end
		table.sort(props)
		local where = `{seed} {name}`
		check(tostring(m.HP) == want.HP and tostring(m.HT) == want.HT, where .. ": HP")
		check(tostring(m._defenseSkill) == want.def, where .. ": defense")
		check(tostring(m.EXP) == want.EXP and tostring(m.maxLvl) == want.maxLvl, where .. ": EXP, maxLvl")
		check(Jm.f32(m._lootChance) == Jm.f32(float(want.lootChance)), where .. ": lootChance")
		check(lootOf(m.loot) == want.loot, `{where}: loot {lootOf(m.loot)}, want {want.loot}`)
		check(table.concat(props, ",") == want.props, where .. ": properties")
		check(Jm.f32(m.baseSpeed) == Jm.f32(float(want.baseSpeed)), where .. ": baseSpeed")
		check(stateTag(m) == want.state, where .. ": state")
		check(tostring(next) == want.next, where .. ": the generator after")
		sameBundle(bundleText(m), want.bundle, where)
	end
end

tests["damage, accuracy and armour rolls are the original's"] = function()
	for _, w in records.roll do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local m = make(name)
		local dmg, dr = {}, {}
		local acc
		local next = seeded(seed, function()
			for i = 1, 5 do
				dmg[i] = m:damageRoll()
			end
			acc = m:attackSkill(nil)
			for i = 1, 5 do
				dr[i] = m:drRoll()
			end
		end)
		local got = string.format(
			"%d %s dmg=%s acc=%d dr=%s next=%d",
			seed,
			name,
			table.concat(dmg, ","),
			acc,
			table.concat(dr, ","),
			next
		)
		local want = table.concat(w, " ", 2)
		check(got == want, string.format("%s\n want %s", got, want))
	end
end

tests["loot chances, speeds and loot are the original's"] = function()
	local LimitedDrops = Dungeon.LimitedDrops
	for _, w in records.chance do
		local name, want = w[2], kv(w, 3)
		LimitedDrops.THEIF_MISC.count = tonumber(want.count) :: number
		local got = make(name):lootChance()
		check(got == float(want.lootChance), `{name} count {want.count}: lootChance {got}, want {want.lootChance}`)
	end
	LimitedDrops.THEIF_MISC.count = 0
	for _, w in records.speed do
		local name, want = w[2], kv(w, 3)
		local m = make(name)
		if want.item == "1" then
			m.item = Class.make(J.Gold)
		end
		check(m:speed() == float(want.speed), `{name} item {want.item}: speed {m:speed()}`)
		check(m:attackDelay() == float(want.attackDelay), `{name} item {want.item}: attackDelay`)
	end
	for _, w in records.loot do
		local seed, name = tonumber(w[2]) :: number, w[3]
		LimitedDrops.THEIF_MISC.count = 0
		local item
		local next = seeded(seed, function()
			J.Generator.fullReset()
			item = make(name):createLoot()
		end)
		local got = string.format(
			"%d %s item=%s qty=%d level=%d theif=%d next=%d",
			seed,
			name,
			simple(Class.of(item)),
			item:quantity(),
			item:level(),
			LimitedDrops.THEIF_MISC.count,
			next
		)
		local want = table.concat(w, " ", 2)
		check(got == want, string.format("%s\n want %s", got, want))
	end
	LimitedDrops.THEIF_MISC.count = 0
end

tests["what each drops when it dies is the original's"] = function()
	local LimitedDrops = Dungeon.LimitedDrops
	check(#records.drop > 0, "drop records")
	for _, w in records.drop do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local want = kv(w, 4)
		LimitedDrops.THEIF_MISC.count = 0
		makeLevel({ cell(4, 4), cell(5, 4), cell(6, 4) })
		local hero = newHero(cell(10, 10))
		hero.lvl = tonumber(want.lvl) :: number
		table.clear(LOG)
		local next = seeded(seed, function()
			J.Generator.fullReset()
			local m = make(name)
			m.pos = cell(5, 5)
			if want.item == "1" then
				m.item = Class.make(J.Gold):quantity(7)
			end
			m:rollToDropLoot()
		end)
		local got = string.format(
			"%d %s lvl=%s item=%s [%s] next=%d",
			seed,
			name,
			want.lvl,
			want.item,
			table.concat(LOG, ";"),
			next
		)
		local wantText = table.concat(w, " ", 2)
		check(got == wantText, string.format("%s\n want %s", got, wantText))
	end
	LimitedDrops.THEIF_MISC.count = 0
	newHero(0)
end

tests["the exile reaches two cells over open ground"] = function()
	local WALLS = { none = {}, ["6,5"] = { cell(6, 5) }, ["6,4-6"] = { cell(6, 4), cell(6, 5), cell(6, 6) } }
	check(#records.reach > 100, "reach records")
	for _, w in records.reach do
		local x, y = string.match(w[3], "^(%d+),(%d+)$")
		local want = kv(w, 4)
		makeLevel(WALLS[want.walls])
		local g = make("GnollExile")
		g.pos = cell(5, 5)
		local r = make("Rat")
		r.pos = cell(tonumber(x) :: number, tonumber(y) :: number)
		local got = tostring(g:canAttack(r))
		check(got == want.canAttack, `{w[3]} walls {want.walls}: canAttack {got}`)
	end
end

tests["a bundle round trip keeps what the original keeps"] = function()
	for _, w in records.restore do
		local name = w[2]
		local m = make(name)
		local b = Class.make(J.Bundle)
		m:storeInBundle(b)
		b:put("HP", 3)
		if Class.isA(m, J.Thief) then
			b:put("item", Class.make(J.Gold):quantity(5))
		end
		if Class.isA(m, J.GnollExile) then
			b:put(J.GnollExile.SEEN_NOTIF_CD, 17)
		end
		local back = make(name)
		back:restoreFromBundle(b)
		sameBundle(bundleText(back), string.sub(w[3], #"bundle=" + 1), name)
	end
end

tests.__cleanup = function()
	Dungeon.hero = saved.hero
	Dungeon.level = saved.level
	Dungeon.depth = saved.depth
	Dungeon.challenges = saved.challenges
end

return tests
