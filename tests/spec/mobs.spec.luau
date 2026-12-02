-- Mob, MobSpawner and the sewer mobs against the original: every record of tests/fixtures/mobs.txt,
-- printed by tools/oracle/MobsOracle.java (the original compiled unchanged, run headless), is
-- replayed on the port:
-- - MobSpawner.getMobRotation for depths 1-26 under six seeds, and the generator's next draw;
-- - each mob's constructor fields (HP, HT, defenseSkill, EXP, maxLvl, lootChance, loot,
--   properties, flying, baseSpeed, viewDistance, alignment) and its storeInBundle;
-- - damageRoll, attackSkill and drRoll under seeds; lootChance with the LimitedDrops counters;
--   createLoot under seeds (Snake, Gnoll, Swarm);
-- - Goo's numbers at full and half health with and without a pump-up, the mimics' numbers by
--   level hidden and revealed, Wraith's and Bee's by level, Piranha's and the statues' by depth,
--   and Slime's damage compression;
-- - rollToDropLoot for heroes of levels maxLvl+1 to maxLvl+4 (the level gate, the loot roll, what
--   is dropped where, CausticSlime's blob cell next to walls and a chasm);
-- - Mimic.spawnAt for the four mimics at ten depths (the level, the prize, the draws) and
--   Statue.random (the statue type, its weapon class, the outer draws);
-- - Ghost.Quest.spawn at depths 1-4 (the gate, the ghost's cell, the quest type, the weapon class);
-- - MobSpawner.act through Level.spawnMob, and RegularLevel.mobLimit;
-- - the AI turn by turn (a Rat's act(): Sleeping, Wandering, Hunting, Fleeing, Passive, the
--   stealth-gameplay Wandering and Investigating, a CrystalMimic's escape), on a test level the
--   oracle builds the same way, with what the AI shows on the sprite.
-- The weapons, armours and rings are not ported: where the original makes one (mimic prizes,
-- statue weapons, the ghost's reward) the port's object is a stub that draws nothing, so only the
-- draws before it are compared (see withStubs). The AI cases stop before the mob attacks the hero
-- (the hero package is not ported); Goo.die is not run (Char.die gives the hero experience).
-- The mob bundles of tests/fixtures/levels/seed-*.json (floors made by the original) are a second
-- check of restoreFromBundle and storeInBundle: each one is restored and stored again and must come
-- out as the original wrote it.
--
-- What is not compared, and why: the loot of mobs whose loot class is not ported yet (MysteryMeat,
-- PhantomMeat; the original names it, the port holds its stand-in, or nothing for GreatCrab's item),
-- the createLoot of Slime and GnollTrickster (tier-2 melee weapons and missile weapons are not
-- ported), the statues' weapon rolls (their weapons are not ported), and everything that needs a
-- sprite or a scene (attacks shown on screen, the AI's sprite calls): the oracle runs with no scene.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm

-- Messages' static initializer reads the language from SPDSettings: English while it loads
do
	local before = rawget(J, "SPDSettings")
	rawset(J, "SPDSettings", {
		language = function()
			return J.Languages.ENGLISH
		end,
	})
	local _ = J.Messages
	rawset(J, "SPDSettings", before)
end

local Dungeon = J.Dungeon
local Random = J.Random

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- the original's Warrior with nothing on it, as the oracle's Dungeon.hero is
local hero: any = { lvl = 1, pos = 0, invisible = 0, HP = 20, HT = 20 }
function hero:buff(_cls: any): any
	return nil
end
function hero:hasTalent(_t: any): boolean
	return false
end
function hero:pointsInTalent(_t: any): number
	return 0
end
function hero:isAlive(): boolean
	return true
end

local saved = { hero = Dungeon.hero, depth = Dungeon.depth, challenges = Dungeon.challenges }
Dungeon.hero = hero
Dungeon.depth = 3
Dungeon.challenges = 0

local records: { [string]: { { string } } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/mobs.txt"), "[^\r\n]+") do
	local w = {}
	for t in string.gmatch(line, "%S+") do
		table.insert(w, t)
	end
	records[w[1]] = records[w[1]] or {}
	table.insert(records[w[1]], w)
end

-- key=value words of a record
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

-- a class's simple name, as getSimpleName gives it (a stand-in of a nested class is "Outer$Inner")
local function simple(c: any): string
	local n = c.__name
	return string.match(n, "([^%$]+)$") or n
end

local function sameNumber(a: number, b: number): boolean
	return a == b or Jm.f32(a) == Jm.f32(b)
end

local function same(a: any, b: any): boolean
	if type(a) == "number" and type(b) == "number" then
		return sameNumber(a, b)
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not same(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function show(v: any): string
	return serde.encode("json", v)
end

local function make(name: string): any
	local m = Class.make(J[name])
	if Class.isA(m, J.Mimic) then
		m:setLevel(3)
	elseif Class.isA(m, J.Bee) then
		m:spawn(3)
	elseif Class.isA(m, J.Wraith) then
		m:adjustStats(3)
	end
	return m
end

local function lootOf(loot: any): string
	if loot == nil then
		return "null"
	elseif Class.isA(loot, J.Generator.Category) then
		return "cat:" .. loot:name()
	elseif rawget(loot, "__fullName") ~= nil then
		return "cls:" .. simple(loot)
	end
	return "item:" .. Class.of(loot).__name .. "x" .. loot:quantity()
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

local tests = {}

tests["MobSpawner.getMobRotation gives the original's rotation for depths 1-26"] = function()
	check(#records.rot == 156, "rotation records")
	for _, w in records.rot do
		local seed, depth = tonumber(w[2]) :: number, tonumber(w[3]) :: number
		local names = {}
		local next = seeded(seed, function()
			for _, c in J.MobSpawner.getMobRotation(depth) do
				table.insert(names, simple(c))
			end
		end)
		local got = table.concat(names, ",") .. " next=" .. next
		check(
			got == w[4] .. " " .. w[5],
			string.format("seed %d depth %d: %s, want %s %s", seed, depth, got, w[4], w[5])
		)
	end
end

tests["every mob's constructor fields and bundle are the original's"] = function()
	for _, w in records.mob do
		local name = w[2]
		local want = kv(w, 3)
		local m = make(name)
		local props = {}
		for _, p in m._properties do
			table.insert(props, p:name())
		end
		table.sort(props)
		local got = {
			HP = tostring(m.HP),
			HT = tostring(m.HT),
			def = tostring(m._defenseSkill),
			EXP = tostring(m.EXP),
			maxLvl = tostring(m.maxLvl),
			props = table.concat(props, ","),
			flying = tostring(m.flying),
			viewDistance = tostring(m.viewDistance),
			alignment = m.alignment:name(),
		}
		for k, v in got do
			check(v == want[k], string.format("%s %s: %s, want %s", name, k, v, tostring(want[k])))
		end
		check(sameNumber(m._lootChance, tonumber(want.lootChance) :: number), name .. " lootChance")
		check(sameNumber(m.baseSpeed, tonumber(want.baseSpeed) :: number), name .. " baseSpeed")

		local loot = lootOf(m.loot)
		local unported = string.match(want.loot, "^cls:(.+)$") or string.match(want.loot, "^item:(%a+)x")
		if unported and not J.has(unported) then
			-- a loot class not ported yet: the port holds its stand-in, or no item
			check(loot == want.loot or loot == "null", name .. " loot " .. loot)
		else
			check(loot == want.loot, string.format("%s loot: %s, want %s", name, loot, want.loot))
		end

		local b = Class.make(J.Bundle)
		m:storeInBundle(b)
		local gotB = serde.decode("json", b:toString())
		local wantB = serde.decode("json", want.bundle)
		check(same(gotB, wantB), name .. " bundle\n got  " .. show(gotB) .. "\n want " .. show(wantB))
	end
end

tests["damageRoll, attackSkill and drRoll draw as the original's"] = function()
	for _, w in records.roll do
		local seed, name = tonumber(w[2]) :: number, w[3]
		local m = make(name)
		local dmg, dr, acc = {}, {}, 0
		local next = seeded(seed, function()
			for i = 1, 5 do
				dmg[i] = m:damageRoll()
			end
			acc = m:attackSkill(nil)
			for i = 1, 5 do
				dr[i] = m:drRoll()
			end
		end)
		local got =
			string.format("dmg=%s acc=%d dr=%s next=%d", table.concat(dmg, ","), acc, table.concat(dr, ","), next)
		local want = table.concat(w, " ", 4)
		check(got == want, string.format("seed %d %s: %s, want %s", seed, name, got, want))
	end
end

tests["lootChance and createLoot are the original's"] = function()
	local LimitedDrops = Dungeon.LimitedDrops
	for _, w in records.chance do
		local name, want = w[2], kv(w, 3)
		local count = tonumber(want.count) :: number
		LimitedDrops.SLIME_WEP.count = if name == "Slime" then count else 0
		LimitedDrops.SWARM_HP.count = if name == "Swarm" then count else 0
		local m = make(name)
		if name == "Swarm" then
			m.generation = tonumber(want.gen) :: number
		end
		local got = m:lootChance()
		check(
			sameNumber(got, tonumber(want.lootChance) :: number),
			string.format("%s %s: %s", name, table.concat(w, " "), tostring(got))
		)
	end
	LimitedDrops.SLIME_WEP.count = 0
	LimitedDrops.SWARM_HP.count = 0

	for _, w in records.loot do
		local seed, name = tonumber(w[2]) :: number, w[3]
		LimitedDrops.SWARM_HP.count = 0
		local m = make(name)
		local item
		local next = seeded(seed, function()
			J.Generator.fullReset()
			item = m:createLoot()
		end)
		local got = string.format(
			"item=%s qty=%d level=%d swarmHp=%d next=%d",
			Class.of(item).__name,
			item:quantity(),
			item:level(),
			LimitedDrops.SWARM_HP.count,
			next
		)
		local want = table.concat(w, " ", 4)
		check(got == want, string.format("seed %d %s: %s, want %s", seed, name, got, want))
	end
	LimitedDrops.SWARM_HP.count = 0
end

tests["Goo's, the mimics', Wraith's, Bee's, Piranha's and the statues' numbers are the original's"] = function()
	for _, w in records.stat do
		local want = table.concat(w, " ", 2)
		local got
		if w[2] == "Goo" then
			local k = kv(w, 3)
			local g = Class.make(J.Goo)
			g.HP = tonumber(k.hp) :: number
			g.pumpedUp = tonumber(k.pumped) :: number
			local acc = g:attackSkill(nil)
			local def = g:defenseSkill(nil)
			local dmg = 0
			local next = seeded(5, function()
				dmg = g:damageRoll()
			end)
			got = string.format(
				"Goo hp=%s pumped=%s acc=%d def=%d dmg=%d pumpedAfter=%d next=%d",
				k.hp,
				k.pumped,
				acc,
				def,
				dmg,
				g.pumpedUp,
				next
			)
		elseif string.find(w[2], "Mimic$") then
			local lvl = tonumber(string.match(w[3], "%d+")) :: number
			local m = Class.make(J[w[2]])
			m:setLevel(lvl)
			local parts = {}
			for _, a in { J.Char.Alignment.NEUTRAL, J.Char.Alignment.ENEMY } do
				m.alignment = a
				local d1, d2, r1 = 0, 0, 0
				local next = seeded(lvl + 100, function()
					d1 = m:damageRoll()
					d2 = m:damageRoll()
					r1 = m:drRoll()
				end)
				table.insert(parts, string.format("%s=%d,%d,%d,%d,%d", a:name(), d1, d2, r1, next, m:attackSkill(nil)))
			end
			got = string.format(
				"%s lvl=%d level=%d HP=%d def=%d %s",
				w[2],
				lvl,
				m.level,
				m.HP,
				m._defenseSkill,
				table.concat(parts, " ")
			)
		elseif w[2] == "Wraith" then
			local lvl = tonumber(string.match(w[3], "%d+")) :: number
			local wr = Class.make(J.Wraith)
			wr:adjustStats(lvl)
			local b = Class.make(J.Bee)
			b:spawn(lvl)
			got = string.format(
				"Wraith lvl=%d def=%d acc=%d | Bee HT=%d def=%d acc=%d",
				lvl,
				wr._defenseSkill,
				wr:attackSkill(nil),
				b.HT,
				b._defenseSkill,
				b:attackSkill(nil)
			)
		elseif string.find(w[2], "^depth=") then
			local depth = tonumber(string.match(w[2], "%d+")) :: number
			Dungeon.depth = depth
			local p = Class.make(J.Piranha)
			local s = Class.make(J.Statue)
			local a = Class.make(J.ArmoredStatue)
			got = string.format(
				"depth=%d Piranha HP=%d def=%d acc=%d Statue HP=%d def=%d ArmoredStatue HP=%d def=%d",
				depth,
				p.HP,
				p._defenseSkill,
				p:attackSkill(nil),
				s.HP,
				s._defenseSkill,
				a.HP,
				a._defenseSkill
			)
			Dungeon.depth = 3
		elseif w[2] == "Slime" then
			local taken = {}
			for dmg = 1, 30 do
				local s = Class.make(J.Slime)
				s.HT = 1000
				s.HP = 1000
				s:damage(dmg, {})
				taken[dmg] = 1000 - s.HP
			end
			got = "Slime taken=" .. table.concat(taken, ",")
		end
		check(got == want, string.format("%s\n want %s", tostring(got), want))
	end
end

tests["the mob bundles of the original's floors restore and store unchanged"] = function()
	local Bundle = J.Bundle
	local checked = 0
	-- an item list or item of a class not ported yet cannot be restored: compare the rest
	local function restorable(v: any): boolean
		if type(v) ~= "table" then
			return true
		end
		if v.__className ~= nil and Class.byName(v.__className) == nil then
			return false
		end
		for _, x in v do
			if not restorable(x) then
				return false
			end
		end
		return true
	end
	-- MissileWeapon's set_id (new SecureRandom().nextLong()) is written "*" by the oracle
	-- (tools/oracle/levelgen/README.md): what the port stores there is not compared
	local function maskSetIds(got: any, want: any)
		if type(got) ~= "table" or type(want) ~= "table" then
			return
		end
		for k, v in want do
			if k == "set_id" and v == "*" then
				got[k] = "*"
			else
				maskSetIds(got[k], v)
			end
		end
	end
	local function walk(node: any)
		if type(node) ~= "table" then
			return
		end
		if
			type(node.class) == "string"
			and string.find(node.class, "^actors%.mobs%.")
			and type(node.bundle) == "table"
		then
			local data = table.clone(node.bundle)
			for k, v in data do
				if k ~= "__className" and not restorable(v) then
					data[k] = nil
				end
			end
			if Class.byName(data.__className) ~= nil then
				-- Lune encodes an empty table as {}; every empty value in these bundles is a list
				local text = string.gsub(serde.encode("json", { x = data }), "{}", "[]")
				local back = Bundle.read(text):get("x")
				local out = Class.make(Bundle)
				out:put("x", back)
				local got = serde.decode("json", out:toString()).x
				maskSetIds(got, data)
				check(
					same(got, data),
					"fixture bundle " .. node.class .. "\n got  " .. show(got) .. "\n want " .. show(data)
				)
				checked += 1
			end
			return
		end
		for _, v in node do
			walk(v)
		end
	end
	for _, file in fs.readDir("tests/fixtures/levels") do
		if string.match(file, "^seed%-.*%.json$") then
			walk(serde.decode("json", fs.readFile("tests/fixtures/levels/" .. file)))
		end
	end
	check(checked > 100, "mob bundles checked: " .. checked)
end

-- ---------------- the test level, the sprites and their log ----------------

local Actor = J.Actor
local Terrain = J.Terrain
local W, H = 20, 20
local LOG: { string } = {}
local made: { any } = {}

saved.level = Dungeon.level
saved.mobsToChampion = Dungeon.mobsToChampion

local function log(s: string)
	table.insert(LOG, s)
end

local function cell(x: number, y: number): number
	return x + y * W
end

-- the original's Warrior with nothing on it, as MobsOracle's: an ally that never acts
local TestHero = Class.new("MobsOracle$TestHero", J.Char)
table.insert(made, TestHero)
function TestHero:init()
	J.Char.init(self)
	self.alignment = J.Char.Alignment.ALLY
	self.HT = 20
	self.HP = 20
	self.lvl = 1
end
function TestHero:name(): string
	return "hero"
end
function TestHero:hasTalent(_t: any): boolean
	return false
end
function TestHero:pointsInTalent(_t: any): number
	return 0
end
function TestHero:interrupt() end

local function newHero(pos: number): any
	local h = Class.make(TestHero)
	h.pos = pos
	Dungeon.hero = h
	return h
end

-- MobsOracle.RecSprite: logs what the AI shows; it has no camera, so it is never on screen
local function recSprite(): any
	local s: any = { visible = true, alive = true }
	function s:showStatus(color: number, text: string, ...: any)
		self:showStatusWithIcon(color, text, 0, ...)
	end
	function s:showStatusWithIcon(color: number, text: string, _icon: number)
		log(string.format("status %x %s", color, text))
	end
	function s:showAlert()
		log("alert")
	end
	function s:hideAlert() end
	function s:showInvestigate()
		log("investigate")
	end
	function s:hideInvestigate() end
	function s:showLost()
		log("lost")
	end
	function s:hideLost() end
	function s:idle()
		log("idle")
	end
	function s:move(from: number, to: number)
		log(string.format("move %d %d", from, to))
	end
	function s:place(c: number)
		log(string.format("place %d", c))
	end
	function s:turnTo(from: number, to: number)
		log(string.format("turn %d %d", from, to))
	end
	function s:isVisible(): boolean
		return false
	end
	function s:add(_state: any) end
	function s:remove(_state: any) end
	function s:aura(_color: number, _n: number) end
	function s:clearAura() end
	function s:center(): any
		return {}
	end
	return s
end

-- MobsOracle.RecItemSprite on the heap the test level's drop() gives
local heapSprite: any = {}
function heapSprite:drop(from: number?)
	log(if from == nil then "sprite drop" else "sprite drop " .. from)
end

-- MobsOracle.makeLevel: a SewerLevel with walls around, one EmptyRoom over all of it, and walls at
-- the given cells; its drop() logs what is dropped
local function makeLevel(walls: { number }?): (any, any)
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
	return l, room
end

local function stateTag(m: any): string
	if m.state == m.SLEEPING then
		return "SLEEPING"
	elseif m.state == m.HUNTING then
		return "HUNTING"
	elseif m.state == m.INVESTIGATING then
		return "INVESTIGATING"
	elseif m.state == m.WANDERING then
		return "WANDERING"
	elseif m.state == m.FLEEING then
		return "FLEEING"
	elseif m.state == m.PASSIVE then
		return "PASSIVE"
	end
	return "?"
end

-- The weapons, armours and rings are not ported: Reflection gives no object of such a class, and
-- Generator.random fails on it. While `fn` runs, an object of a class not ported yet is a stub that
-- keeps its class's name, takes every call and draws nothing, so the draws before it (which class
-- the generator picks) are still compared; the draws its own random() would make are not.
local stubMeta = {
	__index = function(_s: any, _k: any): any
		return function(self: any): any
			return self
		end
	end,
}

local function withStubs(fn: () -> ())
	local Item = J.Item
	local before = Item.newInstance
	Item.newInstance = function(c: any): any
		if J.isStandIn(c) then
			return setmetatable({ __stubName = c.__name }, stubMeta)
		end
		return before(c)
	end
	local ok, err = pcall(fn)
	Item.newInstance = before
	Dungeon.depth = 3
	if not ok then
		error(err, 0)
	end
end

local function isStub(item: any): boolean
	return type(item) == "table" and rawget(item, "__stubName") ~= nil
end

local function nameOf(item: any): string
	if isStub(item) then
		return rawget(item, "__stubName")
	end
	return simple(Class.of(item) :: any)
end

-- whether every class named is ported (a stand-in's own draws are not the original's)
local function allPorted(names: { string }): boolean
	for _, n in names do
		if n ~= "" and not J.has(n) then
			return false
		end
	end
	return true
end

-- GooBlob comes with the quest items; until then CausticSlime drops none. Here a class of that
-- name stands in for it, so the cell the original drops it on is compared.
local TestGooBlob = Class.new("MobsOracle$GooBlob", J.Item)
table.insert(made, TestGooBlob)

tests["rollToDropLoot: the level gate, the draws and what is dropped where are the original's"] = function()
	check(#records.drop == 96, "drop records")
	local LimitedDrops = Dungeon.LimitedDrops
	-- Slime's tier-2 weapons are not ported: with 20 dropped its loot chance is all but 0
	LimitedDrops.SLIME_WEP.count = 20
	local hadGoo = rawget(J, "GooBlob")
	if not J.has("GooBlob") then
		rawset(J, "GooBlob", TestGooBlob)
	end
	local ok, err = pcall(function()
		for _, w in records.drop do
			local seed, name = tonumber(w[2]) :: number, w[3]
			local lvl = tonumber(string.match(w[4], "%d+")) :: number
			local l = makeLevel()
			if name == "CausticSlime" then
				-- a chasm by the slime: neither solid nor passable, so the blob may land on it
				l.map[cell(2, 1)] = Terrain.CHASM
				l:buildFlagMaps()
			end
			local theHero = newHero(cell(10, 10))
			theHero.lvl = lvl
			local m = Class.make(J[name])
			m.pos = if name == "CausticSlime" then cell(1, 1) else cell(5, 5)
			table.clear(LOG)
			local next = seeded(seed, function()
				J.Generator.fullReset()
				m:rollToDropLoot()
			end)
			local got = string.format("%d %s lvl=%d [%s] next=%d", seed, name, lvl, table.concat(LOG, ";"), next)
			local want = table.concat(w, " ", 2)
			check(got == want, string.format("%s\n want %s", got, want))
		end
	end)
	rawset(J, "GooBlob", hadGoo)
	LimitedDrops.SLIME_WEP.count = 0
	if not ok then
		error(err, 0)
	end
end

tests["Mimic.spawnAt: the level, the prize and the draws are the original's"] = function()
	withStubs(function()
		check(#records.prize == 640, "prize records")
		local gold = 0
		for _, w in records.prize do
			local seed, typ = tonumber(w[2]) :: number, w[3]
			local want = kv(w, 4)
			local depth = tonumber(want.depth) :: number
			Dungeon.depth = depth
			newHero(cell(10, 10))
			local m
			local next = seeded(seed, function()
				J.Generator.fullReset()
				m = J.Mimic.spawnAt(cell(4, 4), J[typ], true)
			end)
			local wantNames = {}
			for part in string.gmatch(want.items, "[^,]+") do
				table.insert(wantNames, (string.match(part, "^[^:]+")))
			end
			local gotNames, gotFull = {}, {}
			for _, item in m.items do
				local n = nameOf(item)
				table.insert(gotNames, n)
				table.insert(gotFull, if isStub(item) then n else n .. ":" .. item:quantity() .. ":" .. item:level())
			end
			local where = string.format("seed %d %s depth %d", seed, typ, depth)
			check(tostring(m.level) == want.level, where .. " level " .. tostring(m.level))
			check(tostring(m.HP) == want.HP, where .. " HP " .. tostring(m.HP))
			check(tostring(m.pos) == want.pos, where .. " pos")
			-- the classes up to the first one not ported: after it the stub has not drawn what the
			-- original's random() does
			local upTo = #wantNames
			for i, n in wantNames do
				if not J.has(n) then
					upTo = i
					break
				end
			end
			check(
				table.concat(gotNames, ",", 1, math.min(upTo, #gotNames)) == table.concat(wantNames, ",", 1, upTo),
				where .. " items " .. table.concat(gotNames, ",") .. ", want " .. want.items
			)
			if allPorted(wantNames) then
				check(
					table.concat(gotFull, ",") == want.items,
					where .. " items " .. table.concat(gotFull, ",") .. ", want " .. want.items
				)
				check(tostring(next) == want.next, where .. " next " .. next .. ", want " .. want.next)
				if wantNames[1] == "Gold" then
					gold += 1
				end
			end
		end
		check(gold > 0, "no gold prize compared")
		Dungeon.depth = 3
	end)
end

tests["Statue.random: the statue, its weapon class and the outer draws are the original's"] = function()
	withStubs(function()
		check(#records.statue == 60, "statue records")
		newHero(cell(10, 10))
		for _, w in records.statue do
			local seed, useDecks = tonumber(w[2]) :: number, w[3] == "true"
			local s
			local next = seeded(seed, function()
				J.Generator.fullReset()
				s = J.Statue.random(useDecks)
			end)
			local got = string.format(
				"%d %s %s weapon=%s next=%d",
				seed,
				tostring(useDecks),
				simple(Class.of(s)),
				nameOf(s:weapon()),
				next
			)
			local want = table.concat(w, " ", 2)
			check(got == want, string.format("%s\n want %s", got, want))
		end
	end)
end

tests["Ghost.Quest.spawn: the gate, the ghost's cell and the reward classes are the original's"] = function()
	withStubs(function()
		check(#records.ghost == 64, "ghost records")
		local Quest = J.Ghost.Quest
		local spawned = 0
		for _, w in records.ghost do
			local seed = tonumber(w[2]) :: number
			local want = kv(w, 3)
			local depth = tonumber(want.depth) :: number
			Dungeon.depth = depth
			local l, room = makeLevel()
			newHero(cell(10, 10))
			Quest.reset()
			local next = seeded(seed, function()
				J.Generator.fullReset()
				Quest.spawn(l, room)
			end)
			local where = string.format("seed %d depth %d", seed, depth)
			local isSpawned = l.mobs:size() > 0
			check(tostring(isSpawned) == want.spawned, where .. " spawned")
			if isSpawned then
				spawned += 1
				for _, g in l.mobs do
					check(tostring(g.pos) == want.pos, where .. " pos " .. g.pos .. ", want " .. want.pos)
				end
				-- the quest's type is private: read it from its bundle, without the stub items
				local kept = { Quest.weapon, Quest.armor, Quest.enchant, Quest.glyph }
				Quest.weapon, Quest.armor, Quest.enchant, Quest.glyph = nil, nil, nil, nil
				local b = Class.make(J.Bundle)
				Quest.storeInBundle(b)
				Quest.weapon, Quest.armor, Quest.enchant, Quest.glyph = table.unpack(kept, 1, 4)
				check(tostring(b:getBundle("sadGhost"):getInt("type")) == want.type, where .. " type")
				-- the armours are not ported: the port holds none until they are
				if J.has(want.armor) then
					check(nameOf(Quest.armor) == want.armor, where .. " armor")
				else
					check(Quest.armor == nil, where .. " armor stand-in")
				end
				check(
					nameOf(Quest.weapon) == want.weapon,
					where .. " weapon " .. nameOf(Quest.weapon) .. ", want " .. want.weapon
				)
				-- after the weapon, its random() (tier 2-5 weapons are not ported) draws as the original's
				-- does not, so the following draws are not compared
			else
				check(tostring(next) == want.next, where .. " next " .. next .. ", want " .. want.next)
			end
		end
		check(spawned > 0, "no ghost spawned")
		Quest.reset()
		Dungeon.depth = 3
	end)
end

tests["MobSpawner.act puts the original's mob on the level through Level.spawnMob"] = function()
	check(#records.spawner == 36, "spawner records")
	local placed = 0
	for _, w in records.spawner do
		local seed = tonumber(w[2]) :: number
		local want = kv(w, 3)
		Dungeon.depth = tonumber(want.depth) :: number
		local l = makeLevel()
		Actor.clear()
		Actor.add(newHero(cell(2, 2)))
		Dungeon.mobsToChampion = 3
		local sp = Class.make(J.MobSpawner)
		local next = seeded(seed, function()
			sp:act()
		end)
		local mobs = {}
		for _, m in l.mobs do
			table.insert(mobs, string.format("%s@%d:%s", simple(Class.of(m)), m.pos, stateTag(m)))
			placed += 1
		end
		local where = string.format("seed %d depth %s", seed, want.depth)
		check(
			table.concat(mobs, ",") == want.mobs,
			where .. " mobs " .. table.concat(mobs, ",") .. ", want " .. want.mobs
		)
		check(sameNumber(sp:cooldown(), tonumber(want.cooldown) :: number), where .. " cooldown " .. sp:cooldown())
		check(sameNumber(Dungeon.mobsToChampion, tonumber(want.champion) :: number), where .. " champion")
		check(tostring(next) == want.next, where .. " next " .. next .. ", want " .. want.next)
		local limit, limitLarge = 0, 0
		seeded(seed, function()
			limit = l:mobLimit()
			l.feeling = J.Level.Feeling.LARGE
			limitLarge = l:mobLimit()
		end)
		check(
			string.format("%d,%d", limit, limitLarge) == want.limit,
			where .. " mobLimit " .. limit .. "," .. limitLarge
		)
	end
	check(placed > 0, "no mob placed")
	Actor.clear()
	Dungeon.depth = 3
end

tests["the AI states act turn by turn as the original's"] = function()
	check(#records.ai == 90, "ai records")
	for _, w in records.ai do
		local name, dist = string.match(w[2], "^(%a+)%-(%d+)$")
		local seed = tonumber(w[3]) :: number
		local l = makeLevel({ cell(9, 5), cell(9, 6), cell(9, 7) })
		Actor.clear()
		local theHero = newHero(cell(4, 10))
		Actor.add(theHero)
		local m = Class.make(if name == "crystalHidden" then J.CrystalMimic else J.Rat)
		if Class.isA(m, J.Mimic) then
			m:setLevel(3)
			m.alignment = J.Char.Alignment.ENEMY
		end
		m.pos = theHero.pos + (tonumber(dist) :: number)
		m.sprite = recSprite()
		-- the hero sees the whole room, as in MobsOracle
		for i = 0, l:length() - 1 do
			l.heroFOV[i] = true
		end
		l.mobs:add(m)
		Actor.add(m)
		if name == "wander" then
			m.state = m.WANDERING
		elseif name == "flee" then
			m.state = m.FLEEING
		elseif name == "fleeHidden" or name == "crystalHidden" then
			m.state = m.FLEEING
			theHero.invisible = 1
			m.enemy = theHero
			m.target = theHero.pos
		elseif name == "lost" then
			m.state = m.HUNTING
			theHero.invisible = 1
			m.target = theHero.pos
		elseif name == "passive" then
			m.state = m.PASSIVE
		elseif name == "stealth" then
			m:activateSteathGameplayBehaviour()
			m:setupStealthGameplayWanderPositions(J.JArray.of(m.pos, cell(14, 3), cell(14, 16)), 1)
			m.state = m.WANDERING
		elseif name == "towards" then
			m:activateSteathGameplayBehaviour()
			m:setupStealthGameplayWanderPositions(J.JArray.of(m.pos, cell(1, 13)), 1)
			m.state = m.WANDERING
		end
		local parts = {}
		local next = seeded(seed, function()
			for turn = 0, 13 do
				if l:adjacent(m.pos, theHero.pos) then
					break
				end
				table.clear(LOG)
				m:act()
				table.insert(
					parts,
					string.format(
						"%d:%s,%d,%d,%s,%d,[%s]",
						turn,
						stateTag(m),
						m.pos,
						m.target,
						tostring(m.enemySeen),
						math.floor(Jm.f32(m:cooldown() * 100) + 0.5),
						table.concat(LOG, ";")
					)
				)
			end
		end)
		local got = string.format("%s %d %s next=%d", w[2], seed, table.concat(parts, " "), next)
		local want = table.concat(w, " ", 2)
		check(got == want, string.format("\n got  %s\n want %s", got, want))
	end
	Actor.clear()
end

tests.__cleanup = function()
	Dungeon.hero = saved.hero
	Dungeon.depth = saved.depth
	Dungeon.challenges = saved.challenges
	Dungeon.level = saved.level
	Dungeon.mobsToChampion = saved.mobsToChampion
	for _, cl in made do
		Class.forget(cl)
	end
end

return tests
