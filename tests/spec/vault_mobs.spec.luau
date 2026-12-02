-- The vault's mobs and devices (VaultRat, VaultSkeleton, VaultDM100, VaultDM200, VaultShaman,
-- VaultGhoul, VaultGolem, the three VaultElementals, VaultBossElemental with its ability buffs,
-- VaultSentry, VaultLaser, VaultTokenDoor, VaultMirror) and TormentedSpirit against the compiled
-- original: tests/fixtures/vault_mobs.txt, printed by tools/oracle/VaultMobsOracle.java
-- (bash tools/oracle/run-vault-mobs.sh). Each record replays one case under the printed seed and
-- compares the results and where the generator stands after it (a probe Random.Int(1000)):
-- - mob, roll, restore: the constructors under three seeds (fields, properties, sprite class, act
--   priority, bundle), damage/accuracy/armour rolls, loot chance and loot, and a bundle round trip;
-- - elemrandom, mirror, spirit, shaman, throw: VaultElemental.random, the mirror's reward for each
--   hero class, the spirit's cleansing prize, the shaman's debuffs, and the devices throwing a heap
--   off their cell;
-- - bossdmg: the boss's damage by form, HP and source (a rat, the hero, a wand), within one HP
--   bracket: a form change asks AttackIndicator and TargetHealthIndicator, which need the scene;
-- - firewall, fireball, vcells, vortex, chase, cone, bolt: the boss's fire wall and its turns, its
--   fireball, the frost vortex's cells and turns, the lightning chases' paths, the frost cone and its
--   turns, the lightning bolt's aim (its strike adds Lightning effects, which load textures);
-- - sentry, laser: eight turns of a scanning sentry and six of a laser, the hero in their way.
--
-- The test level is the oracle's: a 21 x 21 MiningLevel with walls around, one EmptyRoom over all
-- of it, and a drop() that logs what is dropped (class, quantity, level, curse, enchantment or
-- glyph). Every character has a sprite that shows nothing (never visible); the boss's logs its form
-- changes. The hero is a Warrior of level 30 with 200 HP at 17,17 who sees nothing unless a record
-- says so; Dungeon.depth is 18; the quest scores are zeros and the Imp's quest is reset.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local noScene = require("../lib/no_scene")
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32
local Json = J.Json

local Random = J.Random
local Dungeon = J.Dungeon
local Terrain = J.Terrain
local Actor = J.Actor

local W, H = 21, 21

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local records: { [string]: { { string } } } = {}
local lines: { [string]: { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/vault_mobs.txt"), "[^\r\n]+") do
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
	elseif m.state == m.INVESTIGATING then
		return "INVESTIGATING"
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

local function buffsOf(ch: any): string
	local out = {}
	for _, b in ch:buffs() do
		local n = simple(Class.of(b))
		if not table.find(out, n) then
			table.insert(out, n)
		end
	end
	table.sort(out)
	return if #out == 0 then "-" else table.concat(out, ",")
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

-- the integers of a collection, sorted
local function sorted(c: any): string
	local out = {}
	for _, x in c do
		table.insert(out, x)
	end
	table.sort(out)
	for i, x in out do
		out[i] = tostring(x)
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

local dstr = Jm.dstr

local function same_(got: string, want: string)
	check(got == want, string.format("\n got  %s\n want %s", got, want))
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

-- the oracle's RecSprite: a MobSprite with a Group for a parent, never visible, logging some calls
local function fakeSprite(): any
	local s: any = { visible = false, alive = true, exists = true, flipHorizontal = false }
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
			"jump",
			"kill",
			"link",
			"resetColor",
			"processStateRemoval",
			"killAndErase",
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
	function s:operate(c: number)
		log("operate " .. c)
	end
	function s:die()
		log("die")
	end
	function s:tint()
		log("tint")
	end
	function s:updateForm()
		log("updateForm")
	end
	function s:setForm(form: any)
		log("setForm " .. form:name())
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

-- an item as the oracle's drop logs it
local function itemOf(item: any): string
	local extra = ""
	if Class.isA(item, J.Weapon) and item.enchantment ~= nil then
		extra = " ench=" .. simple(Class.of(item.enchantment))
	elseif Class.isA(item, J.Armor) and item.glyph ~= nil then
		extra = " glyph=" .. simple(Class.of(item.glyph))
	end
	return string.format(
		"%sx%d lvl=%d cursed=%s known=%s%s",
		simple(Class.of(item)),
		item:quantity(),
		item:level(),
		tostring(item.cursed),
		tostring(item.cursedKnown),
		extra
	)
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
		log(string.format("drop %s %d", itemOf(item), c))
		return { sprite = heapSprite }
	end
	Dungeon.level = l
	return l
end

local function newHero(pos: number): any
	local hero = Class.make(J.Hero)
	hero.heroClass = J.HeroClass.WARRIOR
	hero.lvl = 30
	hero.HT = 200
	hero.HP = 200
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

-- a fresh level and hero, nothing acting
local function world(walls: { number }?): any
	Actor.clear()
	local l = makeLevel(walls)
	newHero(cell(17, 17))
	J.Statistics.questScores = J.JArray.new(5, 0)
	J.Imp.Quest.reset()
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

local NAMES = {
	"VaultRat",
	"VaultSkeleton",
	"VaultDM100",
	"VaultDM200",
	"VaultShaman",
	"VaultGhoul",
	"VaultGolem",
	"VaultElemental$Fire",
	"VaultElemental$Frost",
	"VaultElemental$Shock",
	"VaultBossElemental",
	"VaultSentry",
	"VaultLaser",
	"VaultTokenDoor",
	"VaultMirror",
	"TormentedSpirit",
}

local function make(name: string): any
	local outer, inner = string.match(name, "^([^%$]+)%$(.+)$")
	if outer ~= nil then
		return Class.make(J[outer][inner])
	end
	return Class.make(J[name])
end

-- what a room gives a device before it can be saved: a sentry's scan directions, a laser's
local function prep(m: any): any
	if Class.isA(m, J.VaultSentry) then
		m.scanDirs = J.JArray.of(J.JArray.of(5), J.JArray.of(6, 7))
	end
	if Class.isA(m, J.VaultLaser) then
		m.laserDirs = J.JArray.of(9)
	end
	return m
end

-- ---------------- the environment of a case ----------------

local function trim(s: string): string
	return (string.gsub(s, "^%s+", ""):gsub("%s+$", ""))
end

local listener = function(text: string): boolean
	log("glog " .. trim(text))
	return false
end

-- the oracle's game: no scene up, a bare cell selector, a camera, the stub CellEmitter, badges
-- loaded, the GLog lines logged, at depth 18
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
		Dungeon.depth = 18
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

-- the record lines of a kind, in order
local function want(kind: string, n: number): { string }
	local l = lines[kind] or {}
	check(#l == n, `{kind} records: {#l}, want {n}`)
	return l
end

local tests = {}

tests["the constructors, fields and bundles are the original's"] = env(function()
	check(#records.mob == 48, "mob records")
	for i, w in records.mob do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local wanted = kv(w, 4)
		Random.pushGenerator(seed)
		local m = prep(make(name))
		local next = probe()
		local props = {}
		for _, p in m._properties do
			table.insert(props, p:name())
		end
		table.sort(props)
		local where = `{seed} {name}`
		check(tostring(m.HP) == wanted.HP and tostring(m.HT) == wanted.HT, where .. ": HP")
		check(tostring(m._defenseSkill) == wanted.def, `{where}: defense {m._defenseSkill}`)
		check(tostring(m.EXP) == wanted.EXP and tostring(m.maxLvl) == wanted.maxLvl, where .. ": EXP, maxLvl")
		check(f32(m._lootChance) == f32(tonumber(wanted.lootChance) :: number), where .. ": lootChance")
		check(lootOf(m.loot) == wanted.loot, `{where}: loot {lootOf(m.loot)}, want {wanted.loot}`)
		check(table.concat(props, ",") == wanted.props, `{where}: properties {table.concat(props, ",")}`)
		check(stateTag(m) == wanted.state, `{where}: state {stateTag(m)}`)
		local sprite = string.match(Class.name(m.spriteClass), "([^%.]+)$")
		check(sprite == wanted.sprite, `{where}: sprite {sprite}`)
		check(tostring(m._actPriority) == wanted.prio, `{where}: act priority {m._actPriority}`)
		check(tostring(next) == wanted.next, where .. ": the generator after")
		sameBundle(bundleText(m), bundleOf(lines.mob[i]), where)
	end
end)

tests["rolls, loot and saves are the original's"] = env(function()
	local l = want("roll", 32)
	local i = 0
	for _, seed in { 7, 8 } do
		for _, name in NAMES do
			i += 1
			Random.pushGenerator(seed + 100)
			local m = make(name)
			Random.popGenerator()
			if Class.isA(m, J.TormentedSpirit) then
				m:adjustStats(18)
			end
			Random.pushGenerator(seed)
			local dmg, dr = {}, {}
			for k = 1, 5 do
				dmg[k] = m:damageRoll()
			end
			local acc = m:attackSkill(nil)
			for k = 1, 5 do
				dr[k] = m:drRoll()
			end
			local lc = m:lootChance()
			local item = "-"
			if m.loot ~= nil then
				item = simple(Class.of(m:createLoot()))
			end
			local next = probe()
			same_(
				`roll {seed} {name} dmg={table.concat(dmg, ",")} acc={acc} dr={table.concat(dr, ",")} loot={dstr(
					f32(lc)
				)} item={item} next={next}`,
				l[i]
			)
		end
	end
	check(#records.restore == #NAMES, "restore records")
	for k, name in NAMES do
		Random.pushGenerator(5)
		local m = prep(make(name))
		local b = Class.make(J.Bundle)
		m:storeInBundle(b)
		b:put("HP", 3)
		b:put("level", 9)
		b:put("type", 4)
		b:put("elemental_form", "FROST")
		b:put("env_atk_cooldown", 3)
		b:put("sp_atk_cooldown", 2)
		b:put("sp_target_cell", 40)
		b:put("last_enemy_pos", 41)
		b:put("lightning_ofs", 1)
		b:put("scan_width", f32(45))
		b:put("scan_length", f32(4.49))
		b:put("scan_dir_idx", 1)
		b:put("scan_dirs_len", 2)
		b:put("scan_dirs_0", J.JArray.of(1, 2))
		b:put("scan_dirs_1", J.JArray.of(3))
		b:put("after_shot_cooldown", 3)
		b:put("cur_cooldown", 2)
		b:put("shots", 2)
		b:put("shots_fired", 1)
		b:put("warning", true)
		b:put("recent_zaps", J.JArray.of(5, 6))
		b:put("laser_dirs", J.JArray.of(7))
		b:put("laser_dir_idx", 0)
		local back = make(name)
		back:restoreFromBundle(b)
		Random.popGenerator()
		sameBundle(bundleText(back), bundleOf(lines.restore[k]), "restore " .. name)
	end
end)

tests["the elementals' kinds, the mirror's rewards and the spirit's prize are the original's"] = env(function()
	local l = want("elemrandom", 3)
	for i, seed in { 31, 32, 33 } do
		Random.pushGenerator(seed)
		local out = {}
		for k = 1, 20 do
			out[k] = simple(J.VaultElemental.random())
		end
		local next = probe()
		same_(`elemrandom {seed} {table.concat(out, ",")} next={next}`, l[i])
	end

	l = want("mirror", 12)
	local i = 0
	for _, seed in { 41, 42 } do
		for _, hc in J.HeroClass.values() do
			i += 1
			local mirror = Class.make(J.VaultMirror)
			Random.pushGenerator(seed)
			mirror:createReward(hc)
			local next = probe()
			local r = mirror.reward
			local extra = ""
			if Class.isA(r, J.BrokenSeal) then
				extra = " glyph=" .. (if r.glyph == nil then "null" else simple(Class.of(r.glyph)))
			elseif Class.isA(r, J.Artifact) then
				extra = " charge=" .. r._charge
			end
			same_(`mirror {seed} {hc:name()} reward={itemOf(r)} ided={r:isIdentified()}{extra} next={next}`, l[i])
		end
	end

	l = want("spirit", 6)
	for k, seed in { 51, 52, 53, 54, 55, 56 } do
		world()
		local s = place(Class.make(J.TormentedSpirit), cell(5, 5))
		Random.pushGenerator(seed)
		J.Generator.fullReset()
		s:cleanse()
		local next = probe()
		same_(`spirit {seed} alive={Dungeon.level.mobs:contains(s)} [{logText()}] next={next}`, l[k])
	end
end)

tests["the shaman's debuffs and the devices' thrown heaps are the original's"] = env(function()
	local l = want("shaman", 5)
	for t = 0, 4 do
		world()
		local s = place(Class.make(J.VaultShaman), cell(5, 5))
		local r = target(cell(6, 5))
		s.type = t
		s:debuff(r)
		local out = {}
		for _, x in r:buffs() do
			table.insert(out, simple(Class.of(x)) .. ":" .. Jm.round(f32(f32(x:cooldown()) * 100)))
		end
		same_(`shaman {t} buffs={table.concat(out, ",")}`, l[t + 1])
	end

	l = want("throw", 2)
	for k, name in { "VaultTokenDoor", "VaultMirror" } do
		world()
		local m = place(make(name), cell(5, 5))
		local h = Class.make(J.Heap)
		h.pos = cell(5, 5)
		h:drop(Class.make(J.DwarfToken))
		Dungeon.level.heaps:put(h.pos, h)
		m:throwItems()
		same_(`throw {name} [{logText()}] defense={m:defenseSkill(nil)} reset={m:reset()}`, l[k])
	end
end)

-- ---------------- the boss ----------------

local Form = J.VaultBossElemental.ElementalForm

-- the boss at 10,10, made on a generator of its own, then given the form and HP (the oracle's boss())
local function boss(form: any, hp: number): any
	Random.pushGenerator(777)
	local made = Class.make(J.VaultBossElemental)
	Random.popGenerator()
	local b = place(made, cell(10, 10))
	b.form = form
	b.HP = hp
	return b
end

local function bossState(b: any): string
	local fc = b.formChances
	return `HP={b.HP} form={b:curForm():name()} chances={dstr(fc[0])},{dstr(fc[1])},{dstr(fc[2])} env={b.envAttackCooldown} sp={b.spAttackCooldown} target={b.spTargetCell} weak={tostring(
		b.weakAnnounced
	)}`
end

tests["the boss's damage by form, HP and source is the original's"] = env(function()
	local l = want("bossdmg", 36)
	local i = 0
	local seed = 61
	for _, form in { Form.FIRE, Form.FROST, Form.SHOCK } do
		for _, hp in { 600, 300 } do
			for _, dmg in { 10, 40 } do
				for _, src in { "rat", "hero", "wand" } do
					i += 1
					world()
					local b = boss(form, hp)
					local source = if src == "rat"
						then target(cell(9, 10))
						elseif src == "hero" then Dungeon.hero
						else Class.make(J.WandOfMagicMissile)
					Random.pushGenerator(seed)
					seed += 1
					b:damage(dmg, source)
					local next = probe()
					same_(
						`bossdmg {seed - 1} {form:name()} hp={hp} dmg={dmg} src={src} {bossState(b)} [{logText()}] next={next}`,
						l[i]
					)
				end
			end
		end
	end
end)

-- the hero's weapon for a record: none, a thrown knife in flight (belongings.thrownWeapon, as
-- Hero.shoot sets it before the hit) or a shortsword in hand
local function arm(wep: string)
	local belongings = Dungeon.hero.belongings
	belongings.thrownWeapon = nil
	belongings._weapon = nil
	if wep == "thrown" then
		belongings.thrownWeapon = Class.make(J.ThrowingKnife)
	elseif wep == "melee" then
		belongings._weapon = Class.make(J.Shortsword)
	end
end

tests["the boss's damage from the hero's thrown and melee weapons is the original's"] = env(function()
	local l = want("bosswep", 12)
	local i = 0
	local seed = 901
	for _, form in { Form.FIRE, Form.FROST, Form.SHOCK } do
		for _, dmg in { 10, 40 } do
			for _, wep in { "thrown", "melee" } do
				i += 1
				world()
				local b = boss(form, 600)
				arm(wep)
				Random.pushGenerator(seed)
				seed += 1
				b:damage(dmg, Dungeon.hero)
				local next = probe()
				same_(
					`bosswep {seed - 1} {form:name()} hp=600 dmg={dmg} wep={wep} {bossState(b)} [{logText()}] next={next}`,
					l[i]
				)
			end
		end
	end
end)

tests["the boss's evasion against thrown and melee weapons is the original's"] = env(function()
	local l = want("bossdef", 18)
	local i = 0
	for _, form in { Form.FIRE, Form.FROST, Form.SHOCK } do
		for _, wep in { "none", "thrown", "melee" } do
			for _, hx in { 11, 14 } do
				i += 1
				world()
				local b = boss(form, 600)
				for k = 0, W * H - 1 do
					b.fieldOfView[k] = true
				end
				b.enemySeen = true
				Dungeon.hero.pos = cell(hx, 10)
				arm(wep)
				same_(`bossdef {form:name()} wep={wep} hero={hx},10 def={b:defenseSkill(Dungeon.hero)}`, l[i])
			end
		end
	end
end)

tests["the boss's fire wall and fireball are the original's"] = env(function()
	local FireWall = J.VaultBossElemental.FireWall
	local l = want("firewall", 12)
	local i = 0
	local seed = 101
	for _, hpos in { { 10, 14 }, { 6, 10 }, { 14, 7 }, { 12, 12 }, { 5, 5 }, { 15, 15 } } do
		for _, hp in { 600, 200 } do
			i += 1
			world()
			Dungeon.hero.pos = cell(hpos[1], hpos[2])
			local b = boss(Form.FIRE, hp)
			Random.pushGenerator(seed)
			seed += 1
			b:setupFireWall()
			local wall = b:buff(FireWall)
			local first = ints(wall.cells)
			local steps = {}
			for k = 1, 3 do
				wall:act()
				steps[k] = ints(wall.cells)
			end
			local next = probe()
			same_(
				`firewall {seed - 1} hero={hpos[1]},{hpos[2]} hp={hp} dir={wall.direction} cells={first} steps={table.concat(
					steps,
					"|"
				)} heroHP={Dungeon.hero.HP} buffs={buffsOf(Dungeon.hero)} q={J.Statistics.questScores[3]} next={next}`,
				l[i]
			)
		end
	end

	l = want("fireball", 4)
	seed = 121
	for k, last in { cell(11, 10), cell(12, 9), cell(3, 3), -1 } do
		world()
		local b = boss(Form.FIRE, 600)
		local r = target(cell(12, 10))
		b.lastEnemyPos = last
		Random.pushGenerator(seed)
		seed += 1
		b:setupFireBall(r)
		local t = b.spTargetCell
		b:doFireBall(t)
		local fire = Dungeon.level.blobs:get(J.get("spd/actors/blobs/Fire"))
		local fc = {}
		for c = 0, Dungeon.level:length() - 1 do
			if fire ~= nil and fire.cur[c] > 0 then
				table.insert(fc, c)
			end
		end
		local next = probe()
		same_(
			`fireball {seed - 1} last={last} target={t} fire={sorted(fc)} rat={r.HP} buffs={buffsOf(r)} next={next}`,
			l[k]
		)
	end
end)

tests["the boss's frost vortex and frost cone are the original's"] = env(function()
	local FrostVortex = J.VaultBossElemental.FrostVortex
	local l = want("vcells", 80)
	local i = 0
	world({ cell(12, 12), cell(8, 6), cell(7, 7) })
	local v = Class.make(FrostVortex)
	for _, start in { cell(10, 10), cell(3, 4), cell(17, 15), cell(11, 11) } do
		for _, dist in { 0, 2, 3, 4, -5 } do
			for _, d in { { -1, -1 }, { -1, 1 }, { 1, 1 }, { 1, -1 } } do
				i += 1
				local far = v:getFurthestValid(start, d[1], d[2])
				local cells = v:getCells(start, dist, d[1], d[2])
				same_(`vcells {start} {dist} {d[1]} {d[2]} furthest={far} cells={sorted(cells)}`, l[i])
			end
		end
	end

	l = want("vortex", 4)
	i = 0
	local seed = 141
	for _, hpos in { { 10, 13 }, { 4, 15 } } do
		for _, hp in { 600, 200 } do
			i += 1
			world()
			Dungeon.hero.pos = cell(hpos[1], hpos[2])
			local b = boss(Form.FROST, hp)
			Random.pushGenerator(seed)
			seed += 1
			b:setupFrostVortex()
			local vortex = b:buff(FrostVortex)
			local steps = {}
			for _ = 1, 8 do
				if vortex.target == nil then
					break
				end
				vortex:act()
				table.insert(steps, `{vortex.distance}:{tostring(vortex.fullVortex)}:{tostring(vortex.altDirection)}`)
			end
			local next = probe()
			same_(
				`vortex {seed - 1} hero={hpos[1]},{hpos[2]} hp={hp} steps={table.concat(steps, "/")} heroHP={Dungeon.hero.HP} buffs={buffsOf(
					Dungeon.hero
				)} q={J.Statistics.questScores[3]} next={next}`,
				l[i]
			)
		end
	end

	l = want("cone", 3)
	seed = 181
	for k, epos in { { 13, 12 }, { 10, 4 }, { 4, 9 } } do
		world()
		local b = boss(Form.FROST, 600)
		local r = target(cell(epos[1], epos[2]))
		Random.pushGenerator(seed)
		seed += 1
		b:setupFrostCone(r)
		local t = b.spTargetCell
		b:doFrostCone(t)
		local c = b:buff(J.VaultBossElemental.FrostCone)
		local first = sorted(c.cells)
		local steps = {}
		for _ = 1, 6 do
			if c.target == nil then
				break
			end
			c:act()
			table.insert(steps, `{c.distance}:{sorted(c.cells)}`)
		end
		local next = probe()
		same_(
			`cone {seed - 1} enemy={epos[1]},{epos[2]} target={t} start={c.startPos} cells={first} steps={table.concat(
				steps,
				"/"
			)} rat={r.HP} buffs={buffsOf(r)} next={next}`,
			l[k]
		)
	end
end)

tests["the boss's lightning chases and bolt aim are the original's"] = env(function()
	local LightningChase = J.VaultBossElemental.LightningChase
	local l = want("chase", 6)
	local i = 0
	local seed = 161
	for _, hpos in { { 3, 16 }, { 16, 4 }, { 10, 17 } } do
		for _, hp in { 600, 200 } do
			i += 1
			world()
			Dungeon.hero.pos = cell(hpos[1], hpos[2])
			local b = boss(Form.SHOCK, hp)
			Random.pushGenerator(seed)
			seed += 1
			b:setupLightningChase()
			local all = {}
			for _, c in b:buffs() do
				if Class.isA(c, LightningChase) then
					local s = {}
					for _ = 1, 6 do
						if c.target == nil then
							break
						end
						c:act()
						table.insert(s, `{c.curCell}:{c.midCell}:{c.endCell}:{dstr(c.direction)}`)
					end
					table.insert(all, table.concat(s, "/"))
				end
			end
			local next = probe()
			same_(
				`chase {seed - 1} hp={hp} hero={hpos[1]},{hpos[2]} chases={table.concat(all, ";")} heroHP={Dungeon.hero.HP} buffs={buffsOf(
					Dungeon.hero
				)} q={J.Statistics.questScores[3]} next={next}`,
				l[i]
			)
		end
	end

	l = want("bolt", 4)
	seed = 201
	for k, epos in { { 13, 12 }, { 10, 4 }, { 4, 9 }, { 15, 15 } } do
		world()
		local b = boss(Form.SHOCK, 600)
		local r = target(cell(epos[1], epos[2]))
		Random.pushGenerator(seed)
		seed += 1
		b:setupLightningBolt(r)
		local next = probe()
		same_(
			`bolt {seed - 1} enemy={epos[1]},{epos[2]} ofs={b.lightningOfs} target={b.spTargetCell} next={next}`,
			l[k]
		)
	end
end)

-- ---------------- the devices ----------------

tests["a scanning sentry and a laser turn as the original's"] = env(function()
	local JArray = J.JArray
	local l = want("sentry", 6)
	local i = 0
	local seed = 221
	for c = 0, 1 do
		for _, hpos in { { 12, 10 }, { 10, 7 }, { 12, 12 } } do
			i += 1
			world()
			for k = 0, Dungeon.level:length() - 1 do
				Dungeon.level.heroFOV[k] = true
			end
			Dungeon.hero.pos = cell(hpos[1], hpos[2])
			Dungeon.hero.alignment = J.Char.Alignment.ALLY
			J.Imp.Quest.hazardFreebies = 1
			local s = place(Class.make(J.VaultSentry), cell(10, 10))
			local p = s.pos
			if c == 0 then
				s.scanLength = 4
				s.scanWidth = 90
				s.afterScanCooldown = 3
				s.scanDirs = JArray.of(JArray.of(p - 1), JArray.of(p - W), JArray.of(p + 1), JArray.of(p + W))
			else
				s.scanLength = f32(4.49)
				s.scanWidth = 45
				s.afterScanCooldown = 2
				s.giveWarning = true
				s.scanDirs = JArray.of(
					JArray.of(p - 2, p + 2),
					JArray.of(p - 2 - W, p + 2 + W),
					JArray.of(p - 2 - 2 * W, p + 2 + 2 * W),
					JArray.of(p - 1 - 2 * W, p + 1 + 2 * W)
				)
			end
			Random.pushGenerator(seed)
			seed += 1
			local steps = {}
			for k = 1, 8 do
				s:act()
				steps[k] =
					`{Dungeon.hero.HP}:{J.Statistics.questScores[3]}:{J.Imp.Quest.hazardFreebies}:{s.curCooldown}:{s.scanDirIdx}:{s.recentZaps:size()}`
			end
			local next = probe()
			same_(
				`sentry {seed - 1} cfg={c} hero={hpos[1]},{hpos[2]} steps={table.concat(steps, "/")} next={next}`,
				l[i]
			)
		end
	end

	l = want("laser", 4)
	i = 0
	seed = 241
	for _, shots in { 1, 2 } do
		for _, hpos in { { 10, 8 }, { 11, 8 } } do
			i += 1
			world()
			Dungeon.hero.pos = cell(hpos[1], hpos[2])
			Dungeon.hero.alignment = J.Char.Alignment.ALLY
			local laser = place(Class.make(J.VaultLaser), cell(10, 3))
			laser.laserDirs = JArray.of(cell(10, 4), cell(11, 4))
			laser.afterShotCooldown = 3
			laser.curCooldown = 2
			laser.shotsAfterCooldown = shots
			Random.pushGenerator(seed)
			seed += 1
			local steps = {}
			for k = 1, 6 do
				laser:act()
				steps[k] =
					`{Dungeon.hero.HP}:{J.Statistics.questScores[3]}:{laser.curCooldown}:{laser.laserDirIdx}:{laser.shotsFired}`
			end
			local next = probe()
			same_(
				`laser {seed - 1} shots={shots} hero={hpos[1]},{hpos[2]} steps={table.concat(steps, "/")} next={next}`,
				l[i]
			)
		end
	end
end)

local function sentryStep(s: any): string
	local ids = {}
	for _, id in s.recentZaps do
		table.insert(ids, if id == Dungeon.hero:id() then "hero" else "other")
	end
	return `{Dungeon.hero.HP}:{J.Statistics.questScores[3]}:{J.Imp.Quest.hazardFreebies}:{s.curCooldown}:{s.scanDirIdx}:{if #ids
			== 0
		then "-"
		else table.concat(ids, ",")}`
end

-- every zap after the first is a repeat zap (3-6, not 6-12), and the sentry read back from its
-- saved text still knows whom it zapped last
tests["a sentry's repeat zaps and their save are the original's"] = env(function()
	local JArray = J.JArray
	local l = want("sentryrepeat", 2)
	local i = 0
	local seed = 261
	for _, hpos in { { 12, 10 }, { 11, 10 } } do
		i += 1
		world()
		for k = 0, Dungeon.level:length() - 1 do
			Dungeon.level.heroFOV[k] = true
		end
		Dungeon.hero.pos = cell(hpos[1], hpos[2])
		Dungeon.hero.alignment = J.Char.Alignment.ALLY
		local s = place(Class.make(J.VaultSentry), cell(10, 10))
		s.scanLength = 4
		s.scanWidth = 90
		s.scanDirs = JArray.of(JArray.of(s.pos + 1))
		Random.pushGenerator(seed)
		seed += 1
		local steps = {}
		for k = 1, 4 do
			s:act()
			steps[k] = sentryStep(s)
		end
		local saved = Class.make(J.Bundle)
		s:storeInBundle(saved)
		local text = saved:toString()
		local back = Class.make(J.VaultSentry)
		back:restoreFromBundle(J.Bundle.read(text))
		Actor.remove(s)
		Dungeon.level.mobs:remove(s)
		place(back, s.pos)
		local after = {}
		for k = 1, 4 do
			back:act()
			after[k] = sentryStep(back)
		end
		local next = probe()
		local wantLine = l[i]
		same_(
			`sentryrepeat {seed - 1} hero={hpos[1]},{hpos[2]} steps={table.concat(steps, "/")} after={table.concat(
				after,
				"/"
			)} next={next}`,
			(string.gsub(wantLine, " bundle=.*$", ""))
		)
		-- actor ids count every actor made in the run, so they differ between the two runs: the
		-- zapped id is checked to be the hero's on each side, the rest of the bundle as it is
		local got, wanted = plain(Json.decode(text)), plain(Json.decode(bundleOf(wantLine)))
		check(
			#got.recent_zaps == 1 and got.recent_zaps[1] == Dungeon.hero:id(),
			"the port's sentry saved the hero's id"
		)
		check(#wanted.recent_zaps == 1, "the original's sentry saved one id")
		got.id, wanted.id, got.recent_zaps, wanted.recent_zaps = nil, nil, nil, nil
		local d = same(wanted, got, "bundle")
		check(d == nil, `sentryrepeat {seed - 1}: {d}`)
	end
end)

return tests
