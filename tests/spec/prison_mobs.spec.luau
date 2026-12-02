-- The prison's mobs (Skeleton, Guard, DM100, Necromancer and its NecroSkeleton, SpectralNecromancer,
-- the rot garden's RotHeart and RotLasher), Tengu and the elementals (Elemental's Fire, NewbornFire,
-- AllyNewBorn, Frost, Shock and Chaos) against the compiled original:
-- tests/fixtures/prison_mobs.txt, printed by tools/oracle/PrisonMobsOracle.java
-- (bash tools/oracle/run-prison-mobs.sh). Each record replays one case under the printed seed and
-- compares the results and where the generator stands after it (a probe Random.Int(1000)):
-- constructors with their fields, immunities and bundles; damage, accuracy and armour rolls; an
-- elemental summoned as an ally at five depths; loot chances, loot and drops with the LimitedDrops
-- counters; Elemental.random; bundle round trips; and the behaviour: the skeleton's bone explosion,
-- the DM-100's and the elementals' ranged and melee attacks, the newborn elemental's charged
-- fireball being set up, the elementals hurt by the buffs they fear, the guard's chain, a
-- necromancer's turns as it summons its skeleton (and pushes what stands on the spot), Tengu's
-- ability timing and his damage brackets in both fight states, the rot heart's gas, burning and
-- death, the rot lasher's healing and crippling, and Tengu's abilities once they have landed: the
-- fire spreading four ways and its FireBlob burning out, the shocker's blobs and shocks, the bomb's
-- countdown and blast; his jumps in his cell (with PrisonBossLevel.cleanTenguCell and
-- placeTrapsInTenguCell at three fills from his HP), in the arena and on another level; and
-- placeTrapsInTenguCell for four spots of Tengu and the hero at three fills, with and without the
-- stronger bosses challenge.
--
-- Not reached headless, by the oracle or here: the newborn elemental's thrown fireball and the
-- missile that carries Tengu's bomb, fire and shocker (MissileSprite flies them on the game scene),
-- the spectral necromancer's wraith (Wraith.spawnAt fades its sprite in), and Tengu's fight as
-- PrisonBossLevel moves it between states (the hero's and the camera's sprites). PrisonBossLevel and
-- Tengu as the floor stores him are checked cell for cell by tests/spec/levelgen.spec.luau.
--
-- The test level is the oracle's: a SewerLevel with walls around, one EmptyRoom over all of it, and a
-- drop() that logs what is dropped and gives a heap whose sprite logs drop(). Sprites are the
-- oracle's RecSprite: never seen, logging what the logic asks of them. The hero is a Warrior whose
-- interrupt() is logged (the original's needs the game scene).
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm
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
for line in string.gmatch(fs.readFile("tests/fixtures/prison_mobs.txt"), "[^\r\n]+") do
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

-- Java's Double.toString of a float
local function fstr(x: number): string
	return Jm.dstr(Jm.f32(x))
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

-- the oracle's names for the classes
local function cls(name: string): any
	if name == "NecroSkeleton" then
		return J.Necromancer.NecroSkeleton
	elseif string.find(name, "Elemental$") and name ~= "Elemental" then
		return J.Elemental[name]
	end
	return J[name]
end

local function make(name: string): any
	return Class.make(cls(name))
end

local LimitedDrops = Dungeon.LimitedDrops
local function setDrops(count: number)
	LimitedDrops.SKELE_WEP.count = count
	LimitedDrops.GUARD_ARM.count = count
	LimitedDrops.NECRO_HP.count = count
end

local function drops(): string
	return `{LimitedDrops.SKELE_WEP.count},{LimitedDrops.GUARD_ARM.count},{LimitedDrops.NECRO_HP.count}`
end

-- ---------- the test level, the sprites and the hero ----------

local LOG: { string } = {}
local function log(s: string)
	table.insert(LOG, s)
end

local function cell(x: number, y: number): number
	return x + y * W
end

-- a dummy Emitter for the sprite's emitters (the oracle's are real ones, with no scene to show them)
local function emitter(): any
	return Class.make(J.Emitter)
end

-- PrisonMobsOracle.RecSprite: a CharSprite that logs what the logic asks of it
local function recSprite(): any
	local s = Class.make(J.CharSprite)
	-- the text as asked, before its arguments are put in, as the oracle logs it
	s.showStatusWithIcon = function(_self: any, _color: number, text: string, _icon: number)
		log("status " .. text)
	end
	for _, k in { "showAlert", "hideAlert", "showLost", "hideLost", "idle", "turnTo", "add", "remove", "aura" } do
		s[k] = function() end
	end
	s.clearAura = function() end
	s.flash = function() end
	s.move = function(_self: any, from: number, to: number)
		log(`move {from} {to}`)
	end
	s.place = function(_self: any, c: number)
		log(`place {c}`)
	end
	s.zap = function(_self: any, c: number)
		log(`zap {c}`)
	end
	s.die = function()
		log("die")
	end
	s.center = function(): any
		return Class.make(J.PointF)
	end
	s.centerEmitter = emitter
	s.emitter = emitter
	-- unseen, so no effect needs a scene
	s.visible = false
	return s
end

-- PrisonMobsOracle.RecNecroSprite: what a necromancer's sprite is asked while it summons
local function recNecroSprite(): any
	local s = recSprite()
	s.finishSummoning = function()
		log("finish")
	end
	s.cancelSummoning = function()
		log("cancel")
	end
	return s
end

local heapSprite: any = {}
function heapSprite:drop(from: number?)
	log(if from == nil then "sprite drop" else "sprite drop " .. from)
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

-- PrisonMobsOracle.RecHero: a Warrior whose interrupt() is logged
local function newHero(pos: number): any
	local hero = Class.make(J.Hero)
	hero.heroClass = J.HeroClass.WARRIOR
	hero.pos = pos
	hero.sprite = recSprite()
	hero.interrupt = function()
		log("interrupt")
	end
	Dungeon.hero = hero
	return hero
end

local function place(m: any, pos: number): any
	m.pos = pos
	m.sprite = recSprite()
	Dungeon.level.mobs:add(m)
	Actor.add(m)
	return m
end

-- a char's buffs as Name:cooldown*100, sorted as Java's TreeSet sorts strings
local function buffsOf(ch: any): string
	local out = {}
	for _, b in ch:buffs() do
		table.insert(out, simple(Class.of(b)) .. ":" .. Jm.round(Jm.f32(b:cooldown() * 100)))
	end
	table.sort(out)
	return table.concat(out, ",")
end

local function cooldown100(a: any): number
	return Jm.round(Jm.f32(a:cooldown() * 100))
end

local saved = {
	hero = Dungeon.hero,
	level = Dungeon.level,
	depth = Dungeon.depth,
	challenges = Dungeon.challenges,
}
Dungeon.challenges = 0
Dungeon.depth = 8
J.Badges.loadGlobal()
J.Badges.reset()
J.Statistics.reset()
newHero(0)

local tests = {}

local NAMES = {
	"Skeleton",
	"Guard",
	"DM100",
	"Necromancer",
	"SpectralNecromancer",
	"NecroSkeleton",
	"RotHeart",
	"RotLasher",
	"Tengu",
	"FireElemental",
	"NewbornFireElemental",
	"AllyNewBornElemental",
	"FrostElemental",
	"ShockElemental",
	"ChaosElemental",
}

-- each record's text after its key, as the port gives it
local function line(w: { string }): string
	return table.concat(w, " ", 2)
end

local function sorted(set: any, name: (any) -> string): string
	local out = {}
	for _, x in set do
		table.insert(out, name(x))
	end
	table.sort(out)
	return table.concat(out, ",")
end

tests["the constructors, fields and bundles are the original's"] = function()
	check(#records.mob == 3 * #NAMES, "mob records")
	for _, w in records.mob do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local m
		local next = seeded(seed, function()
			m = make(name)
		end)
		local got = string.format(
			"%d %s HP=%d HT=%d def=%d EXP=%d maxLvl=%d lootChance=%s loot=%s props=%s imm=%s flying=%s viewDistance=%d state=%s next=%d",
			seed,
			name,
			m.HP,
			m.HT,
			m._defenseSkill,
			m.EXP,
			m.maxLvl,
			fstr(m._lootChance),
			lootOf(m.loot),
			sorted(m._properties, function(p: any): string
				return p:name()
			end),
			sorted(m.immunities, simple),
			tostring(m.flying),
			m.viewDistance,
			stateTag(m),
			next
		)
		local want = table.concat(w, " ", 2, #w - 1)
		check(got == want, string.format("%s\n want %s", got, want))
		sameBundle(bundleText(m), string.sub(w[#w], #"bundle=" + 1), `{seed} {name}`)
	end
end

tests["damage, accuracy and armour rolls are the original's"] = function()
	check(#records.roll > 0, "roll records")
	makeLevel()
	for _, w in records.roll do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local dy = tonumber(kv(w, 4).dy) :: number
		local m = make(name)
		m.pos = cell(5, 5)
		local r = make("Rat")
		r.pos = cell(5, 5 + dy)
		local dmg, dr = {}, {}
		local acc
		local next = seeded(seed, function()
			for i = 1, 5 do
				dmg[i] = m:damageRoll()
			end
			acc = m:attackSkill(r)
			for i = 1, 5 do
				dr[i] = m:drRoll()
			end
		end)
		local got =
			`{seed} {name} dy={dy} dmg={table.concat(dmg, ",")} acc={acc} dr={table.concat(dr, ",")} next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
end

tests["an elemental summoned as an ally scales with the region"] = function()
	check(#records.ally == 30, "ally records")
	for _, w in records.ally do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local depth = tonumber(kv(w, 4).depth) :: number
		Dungeon.depth = depth
		local e, acc
		local dmg = {}
		local next = seeded(seed, function()
			e = make(name)
			e:setSummonedALly()
			for i = 1, 5 do
				dmg[i] = e:damageRoll()
			end
			acc = e:attackSkill(nil)
		end)
		local got =
			`{seed} {name} depth={depth} def={e._defenseSkill} HT={e.HT} dmg={table.concat(dmg, ",")} acc={acc} next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Dungeon.depth = 8
end

tests["loot chances, loot and drops are the original's"] = function()
	for _, w in records.chance do
		local name, want = w[2], kv(w, 3)
		setDrops(tonumber(want.count) :: number)
		local got = fstr(make(name):lootChance())
		check(got == want.lootChance, `{name} count {want.count}: lootChance {got}, want {want.lootChance}`)
	end
	setDrops(0)
	for _, w in records.loot do
		local seed, name = tonumber(w[2]) :: number, w[3]
		setDrops(0)
		local item
		local next = seeded(seed, function()
			J.Generator.fullReset()
			item = make(name):createLoot()
		end)
		local got = string.format(
			"%d %s item=%s qty=%d level=%d drops=%s next=%d",
			seed,
			name,
			simple(Class.of(item)),
			item:quantity(),
			item:level(),
			drops(),
			next
		)
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	for _, w in records.drop do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local lvl = tonumber(kv(w, 4).lvl) :: number
		setDrops(0)
		makeLevel({ cell(4, 4), cell(5, 4), cell(6, 4) })
		local hero = newHero(cell(10, 10))
		hero.lvl = lvl
		table.clear(LOG)
		local next = seeded(seed, function()
			J.Generator.fullReset()
			local m = make(name)
			m.pos = cell(5, 5)
			m:rollToDropLoot()
		end)
		local got = `{seed} {name} lvl={lvl} [{table.concat(LOG, ";")}] next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	setDrops(0)
	newHero(0)
end

tests["Elemental.random picks the original's kind"] = function()
	check(#records.random == 80, "random records")
	local chaos = 0
	for _, w in records.random do
		local seed = tonumber(w[2]) :: number
		local c
		local next = seeded(seed, function()
			c = J.Elemental.random()
		end)
		if c == J.Elemental.ChaosElemental then
			chaos += 1
		end
		local got = `{seed} {simple(c)} next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	check(chaos > 0, "a seed picks the chaos elemental")
end

tests["a bundle round trip keeps what the original keeps"] = function()
	for _, w in records.restore do
		local name = w[2]
		local m = make(name)
		local b = Class.make(J.Bundle)
		m:storeInBundle(b)
		b:put("HP", 3)
		if Class.isA(m, J.Guard) then
			b:put("chainsused", true)
		end
		if Class.isA(m, J.Elemental) then
			b:put("cooldown", 7)
			b:put("summoned_ally", true)
		end
		if Class.isA(m, J.Elemental.NewbornFireElemental) then
			b:put("targeting_pos", 44)
		end
		if Class.isA(m, J.Necromancer) then
			b:put("summoning", true)
			b:put("summoning_pos", 61)
			b:put("first_summon", false)
			b:put("my_skeleton", 12)
		end
		if Class.isA(m, J.SpectralNecromancer) then
			b:put("wraith_ids", J.JArray.of(4, 9))
		end
		if Class.isA(m, J.Tengu) then
			b:put("last_ability", 2)
			b:put("abilities_used", 3)
			b:put("arena_jumps", 1)
			b:put("ability_cooldown", 4)
		end
		local back = make(name)
		back:restoreFromBundle(b)
		local want = kv(w, 3)
		check(tostring(back.HT) == want.HT and tostring(back._defenseSkill) == want.def, name .. ": HT, defense")
		sameBundle(bundleText(back), string.sub(w[#w], #"bundle=" + 1), name)
	end
end

-- ---------- behaviour ----------

tests["a skeleton's bones burst on the chars beside it"] = function()
	check(#records.explode == 10, "explode records")
	for _, w in records.explode do
		local seed, cause = tonumber(w[2]) :: number, w[3]
		makeLevel()
		Actor.clear()
		newHero(cell(15, 15)).lvl = 30
		local s = place(make("Skeleton"), cell(5, 5))
		local guards = {}
		for i, at in { cell(4, 5), cell(6, 6), cell(5, 4), cell(4, 4) } do
			guards[i] = place(make("Guard"), at)
		end
		guards[4].HP = 2
		table.clear(LOG)
		local next = seeded(seed, function()
			s:die(if cause == "Chasm" then J.Chasm else nil)
		end)
		local hp = {}
		for i, g in guards do
			hp[i] = g.HP
		end
		local got = `{seed} {cause} hp={table.concat(hp, ",")} [{table.concat(LOG, ";")}] next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

tests["the DM-100's and the elementals' attacks from afar and close by"] = function()
	check(#records.zap == 48, "zap records")
	for _, w in records.zap do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local dy = tonumber(kv(w, 4).dy) :: number
		makeLevel()
		Actor.clear()
		newHero(cell(15, 15))
		local m = place(make(name), cell(5, 5))
		if Class.isA(m, J.Elemental) then
			m.rangedCooldown = -1
		end
		local g = place(make("Guard"), cell(5, 5 + dy))
		m.enemy = g
		table.clear(LOG)
		local ret
		local next = seeded(seed, function()
			ret = m:doAttack(g)
		end)
		local got =
			`{seed} {name} dy={dy} ret={ret} HP={g.HP} buffs={buffsOf(g)} cooldown={cooldown100(m)} [{table.concat(
				LOG,
				";"
			)}] next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

tests["the newborn elemental sets up its fireball as the original"] = function()
	check(#records.charge == 10, "charge records")
	for _, w in records.charge do
		local seed = tonumber(w[2]) :: number
		local dx = tonumber(kv(w, 3).dx) :: number
		makeLevel({ cell(7, 4) })
		Actor.clear()
		newHero(cell(15, 15))
		local e = place(make("NewbornFireElemental"), cell(5, 5))
		e.state = e.HUNTING
		e.rangedCooldown = -1
		local g = place(make("Guard"), cell(5 + dx, 5))
		e.enemy = g
		table.clear(LOG)
		local ret
		local next = seeded(seed, function()
			ret = e:doAttack(g)
		end)
		local got =
			`{seed} dx={dx} ret={ret} targeting={e.targetingPos} cooldown={cooldown100(e)} ranged={e.rangedCooldown} [{table.concat(
				LOG,
				";"
			)}] next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

tests["an elemental is hurt by the buffs it fears"] = function()
	check(#records.harm == 27, "harm records")
	makeLevel()
	for _, w in records.harm do
		local seed, name, buff = tonumber(w[2]) :: number, w[3], w[4]
		local m = make(name)
		m.pos = cell(5, 5)
		m.sprite = recSprite()
		local b = Class.make(if buff == "Frost" then J.Frost elseif buff == "Chill" then J.Chill else J.Burning)
		local ret
		local next = seeded(seed, function()
			ret = m:add(b)
		end)
		local got = `{seed} {name} {buff} ret={ret} HP={m.HP} next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
end

tests["the elementals' melee effects, in and out of water"] = function()
	check(#records.melee == 40, "melee records")
	for _, w in records.melee do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local want = kv(w, 4)
		local l = makeLevel()
		if want.water == "1" then
			l.map[cell(5, 6)] = Terrain.WATER
			l:buildFlagMaps()
		end
		Actor.clear()
		newHero(cell(15, 15))
		local e = place(make(name), cell(5, 5))
		if want.ally == "1" then
			e:setSummonedALly()
		end
		local gs = {
			place(make("Guard"), cell(5, 6)),
			place(make("Guard"), cell(6, 7)),
			place(make("Guard"), cell(9, 9)),
		}
		table.clear(LOG)
		local dmg
		local next = seeded(seed, function()
			dmg = e:attackProc(gs[1], 10)
		end)
		-- as the oracle's StringBuilder joins them: no "|" while the text so far is empty
		local hp, bs = {}, ""
		for i, g in gs do
			hp[i] = g.HP
			bs ..= (if #bs > 0 then "|" else "") .. buffsOf(g)
		end
		local got =
			`{seed} {name} water={want.water} ally={want.ally} dmg={dmg} HP={table.concat(hp, ",")} buffs={bs} [{table.concat(
				LOG,
				";"
			)}] next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

local function fov(m: any)
	m.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
	Dungeon.level:updateFieldOfView(m, m.fieldOfView)
end

tests["a hunting guard throws its chain once, as the original"] = function()
	check(#records.chain == 21, "chain records")
	for _, w in records.chain do
		local seed, c = tonumber(w[2]) :: number, w[3]
		makeLevel(if c == "wall" then { cell(5, 7) } else nil)
		Actor.clear()
		newHero(cell(15, 15))
		local g = place(make("Guard"), cell(5, 5))
		local dy = if c == "far4" then 4 elseif c == "far5" then 5 elseif c == "adjacent" then 1 else 3
		local r = place(make("Rat"), cell(5, 5 + dy))
		if c == "blocked" then
			place(make("Rat"), cell(5, 6))
		end
		if c == "used" then
			g.chainsUsed = true
		end
		g.state = g.HUNTING
		g.enemy = r
		fov(g)
		table.clear(LOG)
		local ret
		local next = seeded(seed, function()
			ret = g.HUNTING:act(true, false)
		end)
		local got =
			`{seed} {c} ret={ret} rat={r.pos} target={g.target} used={g.chainsUsed} buffs={buffsOf(r)} pos={g.pos} cooldown={cooldown100(
				g
			)} [{table.concat(LOG, ";")}] next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

tests["a necromancer summons its skeleton, pushing what stands there"] = function()
	check(#records.necro == 8, "necro records")
	for _, w in records.necro do
		local seed, c = tonumber(w[2]) :: number, w[3]
		makeLevel()
		Actor.clear()
		local hero = newHero(cell(9, 10))
		Actor.add(hero)
		local n = make("Necromancer")
		n.pos = cell(5, 10)
		n.sprite = recNecroSprite()
		Dungeon.level.mobs:add(n)
		Actor.add(n)
		n.state = n.HUNTING
		local out = {}
		local blocker
		local next = seeded(seed, function()
			for turn = 0, 4 do
				table.clear(LOG)
				n:act()
				local sk = n.mySkeleton
				table.insert(
					out,
					string.format(
						"%d:%s,%d,%s,%d,%s,%d,[%s]",
						turn,
						stateTag(n),
						n.pos,
						tostring(n.summoning),
						n.summoningPos,
						if sk == nil then "-" else `{sk.pos}/{sk.HP}`,
						cooldown100(n),
						table.concat(LOG, ";")
					)
				)
				if turn == 0 and c == "blocked" and n.summoning then
					blocker = place(make("Rat"), n.summoningPos)
				end
			end
		end)
		local got = `{seed} {c} {table.concat(out, " ")} rat={if blocker == nil then -1 else blocker.pos} next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

tests["Tengu uses his abilities as often as the original"] = function()
	check(#records.ability == 180, "ability records")
	makeLevel()
	for _, w in records.ability do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		local t = make("Tengu")
		t.HP = tonumber(want.HP) :: number
		t.arenaJumps = tonumber(want.jumps) :: number
		t.abilitiesUsed = tonumber(want.used) :: number
		local uses, cds = {}, {}
		local next = seeded(seed, function()
			for i = 1, 8 do
				uses[i] = if t:canUseAbility() then 1 else 0
				cds[i] = t.abilityCooldown
			end
		end)
		local got =
			`{seed} HP={want.HP} jumps={want.jumps} used={want.used} uses={table.concat(uses, ",")} cooldowns={table.concat(
				cds,
				","
			)} next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
end

tests["Tengu loses his health a bracket at a time"] = function()
	check(#records.tengu == 4, "tengu records")
	local hitSets = { { 30, 30, 60, 5, 100, 40 }, { 10, 24, 1, 26, 80 } }
	local i = 0
	for _, st in { "FIGHT_START", "FIGHT_ARENA" } do
		for _, hits in hitSets do
			i += 1
			local l = Class.make(J.PrisonBossLevel)
			l.mobs = Class.make(J.HashSet)
			l._state = J.PrisonBossLevel.State.valueOf(st)
			Dungeon.level = l
			Actor.clear()
			local hero = newHero(0)
			J.Buff.affect(hero, J.LockedFloor).left = 10
			local t = make("Tengu")
			t.sprite = recSprite()
			l.mobs:add(t)
			local hs, hp, ac, lock = {}, {}, {}, {}
			for _, h in hits do
				if st == "FIGHT_START" and t.HP - h <= t.HT // 2 then
					break
				end
				t:damage(h, Class.make(J.Item))
				table.insert(hs, h)
				table.insert(hp, t.HP)
				table.insert(ac, Actor.all():size())
				table.insert(lock, fstr(hero:buff(J.LockedFloor).left))
			end
			local got =
				`{st} hits={table.concat(hs, ",")} HP={table.concat(hp, ",")} actors={table.concat(ac, ",")} lock={table.concat(
					lock,
					","
				)}`
			local want = line(records.tengu[i])
			check(got == want, string.format("%s\n want %s", got, want))
		end
	end
	Actor.clear()
end

tests["the rot heart's gas, burning and death"] = function()
	check(#records.heart == 8, "heart records")
	for _, w in records.heart do
		local seed, c = tonumber(w[2]) :: number, w[3]
		makeLevel(if c == "walled" then { cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5) } else nil)
		Actor.clear()
		newHero(cell(15, 15)).lvl = 1
		J.Statistics.questScores[1] = 0
		local h = place(make("RotHeart"), cell(5, 5))
		-- one lasher, as the oracle: with two, Java's HashSet of mobs (keyed by identity hash) would
		-- decide which the heart kills first
		local lasher = place(make("RotLasher"), cell(8, 8))
		local g = place(make("Guard"), cell(5, 6))
		table.clear(LOG)
		local next = seeded(seed, function()
			if c == "burn" then
				h:damage(5, Class.make(J.Burning))
			elseif c == "die" then
				h:die(nil)
			else
				h:defenseProc(g, 7)
			end
		end)
		local gas = Dungeon.level.blobs:get(J.ToxicGas)
		local got =
			`{seed} {c} HP={h.HP} gas={if gas == nil then 0 else gas.cur[h.pos]} lasher={lasher:isAlive()} quest={J.Statistics.questScores[1]} [{table.concat(
				LOG,
				";"
			)}] next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

tests["the rot lasher heals when alone and cripples what it hits"] = function()
	check(#records.lasher == 9, "lasher records")
	for _, w in records.lasher do
		local seed, c = tonumber(w[2]) :: number, w[3]
		makeLevel()
		Actor.clear()
		local hero = if c == "near" then newHero(cell(6, 5)) else newHero(cell(15, 15))
		Actor.add(hero)
		local r = place(make("RotLasher"), cell(5, 5))
		r.HP = 70
		local g = place(make("Guard"), cell(5, 6))
		g.alignment = J.Char.Alignment.ALLY
		table.clear(LOG)
		local dmg = 0
		local next = seeded(seed, function()
			if c == "proc" then
				dmg = r:attackProc(g, 10)
			else
				r:act()
			end
		end)
		local got =
			`{seed} {c} HP={r.HP} dmg={dmg} state={stateTag(r)} buffs={buffsOf(g)} cooldown={cooldown100(r)} [{table.concat(
				LOG,
				";"
			)}] next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

-- ---------- Tengu's abilities, his jumps and the traps of his cell ----------
-- CellEmitter.get needs the game scene (its emitters), as the original's does. Here, as in the
-- oracle, a stub scene is set only around the calls that burst one (a FireBlob burning out, Tengu's
-- jump in his cell and the traps he lays there): a plain Group for its emitters, and tilemaps, fog
-- and custom tiles that do nothing when the map changes.

local Statistics = J.Statistics

local function nothing() end
local stubTilemap = { updateMap = nothing, updateMapCell = nothing }
local stubScene = {
	emitters = Class.make(J.Group),
	customTiles = Class.make(J.Group),
	customTilemaps = Class.make(J.ArrayList),
	tiles = stubTilemap,
	occlusion = stubTilemap,
	visualGrid = stubTilemap,
	terrainFeatures = stubTilemap,
	raisedTerrain = stubTilemap,
	walls = stubTilemap,
	wallBlocking = { updateMap = nothing, updateMapCell = nothing, updateArea = nothing },
	fog = { updateFog = nothing, updateFogArea = nothing },
	addCustomTile = nothing,
}

-- fn with the stub scene set
local function inScene(fn: () -> ())
	local GameScene = J.GameScene
	local before = GameScene.scene
	GameScene.scene = stubScene
	local ok, err = pcall(fn)
	GameScene.scene = before
	if not ok then
		error(err, 0)
	end
end

local function resetScores()
	Statistics.bossScores[1] = 0
	Statistics.qualifiedForBossChallengeBadge = true
end

local function scores(): string
	return `{Statistics.bossScores[1]},{tostring(Statistics.qualifiedForBossChallengeBadge)}`
end

-- a blob's cells that hold something, as cell:value in cell order
local function blobCells(type_: any): string
	local b = Dungeon.level.blobs:get(type_)
	if b == nil or b.cur == nil then
		return "-"
	end
	local out = {}
	for i = 0, b.cur.length - 1 do
		if b.cur[i] ~= 0 then
			table.insert(out, `{i}:{b.cur[i]}`)
		end
	end
	return if #out == 0 then "-" else table.concat(out, "/")
end

local function sturdyHero(pos: number): any
	local hero = newHero(pos)
	hero.HT = 500
	hero.HP = 500
	Actor.add(hero)
	return hero
end

-- PrisonMobsOracle.FIRE_SPOTS: direction, then Tengu, the rat, the guard, the hero and a wall, as x,y
local FIRE_CASES: { [string]: { number } } = {
	east = { 3, 3, 10, 6, 10, 7, 12, 9, 8, 8, 10 },
	southwest = { 6, 15, 4, 13, 6, 14, 9, 12, 9, 11, 8 },
	west = { 7, 17, 14, 14, 14, 12, 16, 11, 13, 13, 13 },
	northwest = { 0, 16, 16, 13, 13, 14, 11, 12, 15, 12, 12 },
}

tests["Tengu's fire spreads one way and burns out on what stands there"] = function()
	check(#records.fire == 8, "fire records")
	local Tengu = J.Tengu
	local FireAbility, FireBlob = Tengu.FireAbility, Tengu.FireAbility.FireBlob
	for _, w in records.fire do
		local seed, c = tonumber(w[2]) :: number, w[3]
		local p = FIRE_CASES[c]
		-- east also walls the cell below its wall
		makeLevel(if c == "east" then { cell(p[10], p[11]), cell(p[10], p[11] + 1) } else { cell(p[10], p[11]) })
		Actor.clear()
		resetScores()
		local hero = sturdyHero(cell(p[8], p[9]))
		local t = place(make("Tengu"), cell(p[2], p[3]))
		local rat = place(Class.make(J.Rat), cell(p[4], p[5]))
		local g = place(make("Guard"), cell(p[6], p[7]))
		local f = J.Buff.append(t, FireAbility)
		f.direction = p[1]
		local out = {}
		local next = seeded(seed, function()
			for _ = 0, 8 do
				if t:buff(FireAbility) ~= nil then
					f:act()
				end
				local b = Dungeon.level.blobs:get(FireBlob)
				if b ~= nil then
					inScene(function()
						b:act()
					end)
				end
				local cells = {}
				if f.curCells ~= nil then
					for _, x in f.curCells do
						table.insert(cells, x)
					end
				end
				table.sort(cells)
				table.insert(
					out,
					`{if t:buff(FireAbility) ~= nil then "on" else "off"}|{if #cells == 0
						then "-"
						else table.concat(cells, "/")}|{blobCells(FireBlob)}`
				)
			end
		end)
		local got =
			`{seed} {c} turns=[{table.concat(out, " ")}] buffs={buffsOf(rat)};{buffsOf(g)};{buffsOf(hero)} scores={scores()} next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

tests["Tengu's shocker picks a way to shock and alternates, hurting what is beside it"] = function()
	check(#records.shock == 6, "shock records")
	local Tengu = J.Tengu
	local ShockerAbility, ShockerBlob = Tengu.ShockerAbility, Tengu.ShockerAbility.ShockerBlob
	for _, w in records.shock do
		local seed, c = tonumber(w[2]) :: number, w[3]
		makeLevel(if c == "walled" then { cell(11, 10), cell(10, 11) } else nil)
		Actor.clear()
		resetScores()
		local hero = sturdyHero(cell(11, 9))
		local t = place(make("Tengu"), cell(3, 3))
		t.sprite.parent = Class.make(J.Group)
		local rat = place(Class.make(J.Rat), cell(10, 9))
		local g = place(make("Guard"), cell(9, 11))
		local s = J.Buff.append(t, ShockerAbility)
		s.shockerPos = cell(10, 10)
		local out = {}
		local next = seeded(seed, function()
			for _ = 0, 4 do
				s:act()
				local b = Dungeon.level.blobs:get(ShockerBlob)
				if b ~= nil then
					b:act()
				end
				table.insert(out, `{tostring(s.shockingOrdinals)}|{blobCells(ShockerBlob)}|{rat.HP},{g.HP},{hero.HP}`)
			end
		end)
		local got = `{seed} {c} turns=[{table.concat(out, " ")}] scores={scores()} next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

tests["Tengu's bomb counts down and its blast hurts what is within two steps"] = function()
	check(#records.bomb == 8, "bomb records")
	local Tengu = J.Tengu
	local BombAbility = Tengu.BombAbility
	for _, w in records.bomb do
		local seed, c = tonumber(w[2]) :: number, w[3]
		makeLevel(if c == "walled" then { cell(11, 9), cell(11, 10), cell(11, 11) } else nil)
		Actor.clear()
		resetScores()
		local hero = sturdyHero(cell(12, 10))
		local t = place(make("Tengu"), cell(3, 3))
		local rat = place(Class.make(J.Rat), cell(10, 10))
		local g = place(make("Guard"), cell(9, 11))
		local far = place(Class.make(J.Rat), cell(13, 10))
		local h = Class.make(J.Heap)
		h.pos = cell(10, 10)
		h:drop(Class.make(J.Item))
		h:drop(Class.make(BombAbility.BombItem))
		Dungeon.level.heaps:put(h.pos, h)
		local b = J.Buff.append(t, BombAbility)
		b.bombPos = cell(10, 10)
		-- its smoke is already there, as in the oracle: act() bursts no CellEmitter
		b.smokeEmitters:add(emitter())
		local acts = {}
		local next = seeded(seed, function()
			for _ = 0, 3 do
				table.clear(LOG)
				b:act()
				table.insert(acts, `{b.timer}/{cooldown100(b)}/{tostring(t:buff(BombAbility) ~= nil)}`)
			end
		end)
		local left = Dungeon.level.heaps:get(cell(10, 10))
		local heap = {}
		if left == nil then
			table.insert(heap, "none")
		else
			for _, i in left.items:toArray() do
				table.insert(heap, simple(Class.of(i)))
			end
		end
		local got = `{seed} {c} acts={table.concat(acts, ",")} HP={rat.HP},{g.HP},{hero.HP},{far.HP} heap={table.concat(
			heap,
			","
		)} scores={scores()} next={next}`
		check(got == line(w), string.format("%s\n want %s", got, line(w)))
	end
	Actor.clear()
end

local TENGU_CELL = Class.make(J.Rect, 6, 23, 15, 32)

-- PrisonMobsOracle.bossLevel: a PrisonBossLevel of the original's size made without its build,
-- open floor in walls with Tengu's cell painted as build() paints it
local function bossLevel(state: string): any
	local l = Class.make(J.PrisonBossLevel)
	l.mobs = Class.make(J.HashSet)
	l.heaps = Class.make(J.SparseArray)
	l.blobs = Class.make(J.HashMap)
	l.plants = Class.make(J.SparseArray)
	l.traps = Class.make(J.SparseArray)
	l.transitions = Class.make(J.ArrayList)
	l.customTiles = Class.make(J.ArrayList)
	l.customTerrain = Class.make(J.ArrayList)
	l.customWalls = Class.make(J.ArrayList)
	l:setSize(32, 32)
	for i = 0, l:length() - 1 do
		local x, y = i % 32, i // 32
		l.map[i] = if x == 0 or y == 0 or x == 31 or y == 31 then Terrain.WALL else Terrain.EMPTY
	end
	J.Painter.fill(l, TENGU_CELL, Terrain.WALL)
	J.Painter.fill(l, TENGU_CELL, 1, Terrain.EMPTY)
	l:buildFlagMaps()
	l._state = J.PrisonBossLevel.State.valueOf(state)
	Dungeon.level = l
	return l
end

local function trapCells(): string
	local out = {}
	for i = 0, Dungeon.level:length() - 1 do
		if Dungeon.level.traps:get(i) ~= nil then
			check(Dungeon.level.map[i] == Terrain.SECRET_TRAP, `trap on {i}`)
			table.insert(out, i)
		end
	end
	return if #out == 0 then "-" else table.concat(out, "/")
end

tests["Tengu jumps about his cell laying traps, about the arena, and elsewhere"] = function()
	check(#records.jump == 15, "jump records")
	local i = 0
	for _, seed in { 151, 152, 153 } do
		for _, c in { "start", "arena", "other" } do
			for _, hp in if c == "start" then { 200, 150, 101 } else { 200 } do
				i += 1
				Actor.clear()
				local t, _hero
				if c == "other" then
					makeLevel()
					_hero = sturdyHero(cell(5, 5))
					t = place(make("Tengu"), cell(12, 12))
				else
					local l = bossLevel(if c == "start" then "FIGHT_START" else "FIGHT_ARENA")
					_hero = sturdyHero(if c == "start" then 8 + 24 * 32 else 10 + 10 * 32)
					t = place(make("Tengu"), if c == "start" then 10 + 27 * 32 else 16 + 16 * 32)
					l.tengu = t
				end
				t.HP = hp
				local out = {}
				table.clear(LOG)
				local next = seeded(seed, function()
					for _ = 0, 1 do
						if c == "start" then
							inScene(function()
								t:jump()
							end)
						else
							t:jump()
						end
						table.insert(out, `{t.pos} {trapCells()}`)
					end
				end)
				local got = `{seed} {c} HP={hp} [{table.concat(out, "|")}] arenaJumps={t.arenaJumps} [{table.concat(
					LOG,
					";"
				)}] next={next}`
				local want = line(records.jump[i])
				check(got == want, string.format("%s\n want %s", got, want))
			end
		end
	end
	Actor.clear()
end

tests["the traps in Tengu's cell keep the hero far enough from him, and not too far"] = function()
	local spots = {
		{ 7 + 24 * 32, 13 + 30 * 32 },
		{ 10 + 27 * 32, 12 + 27 * 32 },
		{ 13 + 24 * 32, 7 + 25 * 32 },
		{ 10 + 27 * 32, 11 + 27 * 32 },
	}
	local fills = { Jm.f32(0.4), Jm.f32(0.65), Jm.f32(0.9) }
	local i = 0
	for _, seed in { 181, 182 } do
		for _, spot in spots do
			for _, fill in fills do
				for _, challenged in { false, true } do
					if challenged and fill ~= Jm.f32(0.4) then
						continue
					end
					i += 1
					Actor.clear()
					local l = bossLevel("FIGHT_START")
					sturdyHero(spot[2])
					local t = place(make("Tengu"), spot[1])
					l.tengu = t
					Dungeon.challenges = if challenged then J.Challenges.STRONGER_BOSSES else 0
					local next = seeded(seed, function()
						inScene(function()
							l:placeTrapsInTenguCell(fill)
						end)
					end)
					Dungeon.challenges = 0
					local got = `{seed} tengu={spot[1]} hero={spot[2]} fill={fstr(fill)} challenged={tostring(
						challenged
					)} cells={trapCells()} next={next}`
					local want = line(records.traps[i])
					check(got == want, string.format("%s\n want %s", got, want))
				end
			end
		end
	end
	check(#records.traps == i, "traps records")
	Actor.clear()
end

tests.__cleanup = function()
	Actor.clear()
	Dungeon.hero = saved.hero
	Dungeon.level = saved.level
	Dungeon.depth = saved.depth
	Dungeon.challenges = saved.challenges
end

return tests
