-- The thrown weapons and darts give the original's results: every line of tests/fixtures/missiles.txt,
-- printed by tools/oracle/MissilesOracle.java from the original compiled headless
-- (bash tools/oracle/run-missiles.sh), is rebuilt here from the same calls on the port: each
-- class's fields, min, max, STR and durability per use by level, value, name, title, info, save and
-- actions (fresh, identified, upgraded twice, cursed); castDelay; random() under 12 seeds; damage
-- rolls; TippedDart.getTipped for every seed and randomTipped under seeds; merging stacks (with
-- the darts TippedDart loses); durability throw after throw; proc on enemies and allies (an undead
-- for HolyDart, a boss for RotDart, water for ChillingDart, a buffed enemy for CleansingDart),
-- with the defender's buffs saved; Shuriken's tracker; HeavyBoomerang's CircleBack; and the
-- roundings those miss (Tomahawk's bleed at odd levels, ForceCube's halving of odd damage, Dart's
-- half price on odd stacks).
--
-- Set ids: every weapon but the darts gets the fixed id 77777777777 before it is saved (the
-- original draws one from SecureRandom, the port from a clock-seeded generator; docs/PORTING.md
-- section 9), and the darts keep their shared id 0.
--
-- The hero is a Char with the Hero methods the items call (STR, talents at 0, empty belongings), as
-- in tests/spec/consumables.spec.luau; it is never the attacker. Talent (the hero package) is a
-- table of constants while a test runs, ItemSpriteSheet and BuffIndicator take the fixture's
-- values, and the enchantments and curses, not ported, are registered as plain subclasses under
-- their names so random() draws and names them as the original does. Saves of buffs are compared
-- without their actor ids.
--
-- What neither side reaches headless (see the oracle's header): the throw (Item.cast needs
-- MissileSprite), HeavyBoomerang's return, ForceCube's blast, ShockingDart's Lightning, the tip and
-- clean windows, and everything that needs a Crossbow, a Mob, a Piranha or the hero as attacker
-- (surprise attacks, charged shots). CleansingDart on an ally is compared in
-- tests/spec/potions_rest.spec.luau, with PotionOfCleansing.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm
local Long = J.Long

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- Messages' static initializer asks SPDSettings for the language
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

-- ---------- the fixture ----------

local fixture: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/missiles.txt"), "[^\r\n]+") do
	table.insert(fixture, line)
end

local function words(line: string): { string }
	local out = {}
	for w in string.gmatch(line, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- the fixture's lines whose tag is one of `tags`, and its EL lines whose second word is `el`
local function want(tags: { string }, el: string?): { string }
	local set = {}
	for _, t in tags do
		set[t] = true
	end
	local out = {}
	for _, line in fixture do
		local tag, second = string.match(line, "^(%S+) (%S+)")
		if set[tag] or (el ~= nil and tag == "EL" and second == el) then
			table.insert(out, line)
		end
	end
	check(#out > 0, "no " .. table.concat(tags, ",") .. " lines in the fixture")
	return out
end

local function expect(wanted: { string }, got: { string }, what: string)
	local bad = {}
	for i = 1, math.max(#wanted, #got) do
		if wanted[i] ~= got[i] then
			table.insert(bad, `\n got  {got[i]}\n want {wanted[i]}`)
		end
	end
	if #bad > 0 then
		error(`{what}: {#bad} of {#wanted} lines differ from Java:` .. table.concat(bad, "", 1, math.min(#bad, 4)), 2)
	end
end

-- Java's "" + v for what the oracle prints
local function str(v: any): string
	if v == nil then
		return "null"
	elseif type(v) == "number" then
		check(v == math.floor(v), "not an int: " .. tostring(v))
		return string.format("%d", v)
	end
	return tostring(v)
end

local function line(...: any): string
	local parts = table.pack(...)
	local out = {}
	for i = 1, parts.n do
		out[i] = str(parts[i])
	end
	return table.concat(out, " ")
end

local function fb(x: number): number
	return (string.unpack("<i4", string.pack("<f", x)))
end

local function esc(s: string?): string
	if s == nil then
		return "null"
	end
	return (string.gsub(string.gsub(s, "\\", "\\\\"), "\n", "\\n"))
end

local PKG = "com.shatteredpixel.shatteredpixeldungeon."

local function cname(cls: any): string
	return (string.gsub(Class.name(cls), "^com%.shatteredpixel%.shatteredpixeldungeon%.", ""))
end

-- a JSON text as a canonical string: keys sorted, numbers as digits, the key `drop` left out
local function canon(v: any, drop: string?): string
	local Json = J.Json
	local t = type(v)
	if t == "string" then
		return string.format("%q", v)
	elseif t == "number" then
		if v == math.floor(v) and math.abs(v) < 2 ^ 53 then
			return string.format("%d", v)
		end
		return Jm.fstr(v)
	elseif t == "boolean" then
		return tostring(v)
	elseif getmetatable(v) == Json.Array then
		local out = {}
		for i = 0, v:length() - 1 do
			out[i + 1] = canon(v:opt(i), drop)
		end
		return "[" .. table.concat(out, ",") .. "]"
	elseif getmetatable(v) == Json.Object then
		local keys = {}
		for _, k in v:keys() do
			if k ~= drop then
				table.insert(keys, k)
			end
		end
		table.sort(keys)
		local out = {}
		for i, k in keys do
			out[i] = k .. ":" .. canon(v:opt(k), drop)
		end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return tostring(v)
end

-- a line whose last field, from word `n` on, is a save: the save made canonical
local function canonLine(l: string, n: number, drop: string?): string
	local w = words(l)
	if #w < n then
		return l
	end
	local head = table.concat(w, " ", 1, n - 1)
	local json = string.sub(l, #head + 2)
	return head .. " " .. canon(J.Json.decode(json), drop)
end

local function canonLines(lines: { string }, tags: { [string]: number }, drop: string?): { string }
	local out = {}
	for i, l in lines do
		local n = tags[string.match(l, "^(%S+)") :: string]
		out[i] = if n then canonLine(l, n, drop) else l
	end
	return out
end

-- ---------- fake classes, forgotten after the spec ----------

local made: { any } = {}
local function newClass(full: string, super: any?): any
	local cls = Class.new(full, super)
	table.insert(made, cls)
	return cls
end

-- a class nobody has ported, registered under its name as a plain subclass of its base
local function standIn(name: string, base: any): any
	local full = PKG .. name
	local existing = Class.byName(full)
	if existing ~= nil then
		return existing
	end
	return newClass(full, base)
end

do
	local Enchantment = J.Weapon.Enchantment
	for _, n in
		{
			"Blazing",
			"Chilling",
			"Kinetic",
			"Shocking",
			"Venomous",
			"Blocking",
			"Blooming",
			"Eldritch",
			"Elastic",
			"Lucky",
			"Projecting",
			"Unstable",
			"Vorpal",
			"Corrupting",
			"Crystal",
			"Grim",
			"Vampiric",
		}
	do
		standIn("items.weapon.enchantments." .. n, Enchantment)
	end
	for _, n in
		{
			"Annoying",
			"Displacing",
			"Dazzling",
			"Explosive",
			"Friendly",
			"Polarized",
			"Pressurized",
			"Sacrificial",
			"Wayward",
			"Wondrous",
		}
	do
		local cls = standIn("items.weapon.curses." .. n, Enchantment)
		if rawget(cls, "curse") == nil and not J.has(n) then
			function cls:curse(): boolean
				return true
			end
		end
	end
	-- the tables take the stand-ins
	Enchantment.common = nil
end

-- ---------- the world: the oracle's level, hero, characters and sprites ----------

local LOG: { string } = {}

-- the oracle's ItemSpriteSheet and BuffIndicator values
local ISS: { [string]: number } = {}
for _, l in want({ "IS" }) do
	local w = words(l)
	ISS[w[2]] = tonumber(w[3]) :: number
end
local BI: { [string]: number } = {}
for _, l in want({ "BI" }) do
	local w = words(l)
	BI[w[2]] = tonumber(w[3]) :: number
end

-- Talent's constants as values no field holds (the hero has no talents)
local Talent = setmetatable({}, {
	__index = function(t: any, k: any): any
		local v = table.freeze({ name = k })
		rawset(t, k, v)
		return v
	end,
})

-- the oracle's RecSprite: records the status texts; Visual's other calls do nothing
local function fakeSprite(withParent: boolean): any
	local s: any = { visible = false, alive = true }
	if withParent then
		s.parent = {
			add = function() end,
			addToFront = function() end,
		}
	end
	function s:showStatusWithIcon(_color: any, text: string, _icon: any, ...: any)
		if select("#", ...) > 0 then
			text = J.Messages.format(text, ...)
		end
		table.insert(LOG, "status " .. text)
	end
	function s:showStatus(_color: any, text: string, ...: any)
		if select("#", ...) > 0 then
			text = J.Messages.format(text, ...)
		end
		table.insert(LOG, "status " .. text)
	end
	-- the oracle's sprite hands out new Emitters: Emitter.start draws from Random
	function s:emitter(): any
		return Class.make(J.Emitter)
	end
	function s:centerEmitter(): any
		return Class.make(J.Emitter)
	end
	function s:place(cell: number)
		table.insert(LOG, "place " .. str(cell))
	end
	function s:center(): any
		return Class.make(J.PointF)
	end
	function s:alpha(a: number?): number?
		if a == nil then
			return self._alpha or 1
		end
		self._alpha = a
		return nil
	end
	return setmetatable(s, {
		__index = function(_: any, k: any): any
			if k == "parent" then
				return nil
			end
			return function() end
		end,
	})
end

-- what the items ask of Belongings (the hero package): nothing held
local function fakeBelongings(): any
	local b: any = { backpack = Class.make(J.Bag) }
	function b:weapon(): any
		return nil
	end
	function b:secondWep(): any
		return nil
	end
	function b:getItem(_cls: any): any
		return nil
	end
	function b:contains(_item: any): boolean
		return false
	end
	function b:lostInventory(): boolean
		return false
	end
	return b
end

local Char = J.Char

-- the hero: a Char with the Hero methods the items call (a new Hero's: 10 strength, no talents)
local TestHero = newClass("fake.TestHero", Char)
function TestHero:init()
	Char.init(self)
	self.alignment = Char.Alignment.ALLY
	self.HP, self.HT = 20, 20
	self.lvl = 1
	self._STR = 10
	self.belongings = fakeBelongings()
end
function TestHero:act(): boolean
	return true
end
function TestHero:STR(): number
	return self._STR
end
function TestHero:pointsInTalent(_t: any): number
	return 0
end
function TestHero:hasTalent(_t: any): boolean
	return false
end

-- the oracle's TChar
local TChar = newClass("fake.TChar", Char)
function TChar:init(alignment: any)
	Char.init(self)
	self.alignment = alignment
	self.HP, self.HT = 50, 50
end
function TChar:name(): string
	return "T"
end
function TChar:prop(p: any)
	self._properties:add(p)
end

local W, H = 16, 16
local HERO_POS, A_POS, D_POS = 13 + 13 * W, 2 + 2 * W, 3 + 2 * W
local SET_ID = 77777777777

local Dungeon = J.Dungeon
local level: any = nil
local hero: any = nil

local function fake(name: string, value: any): () -> ()
	local before = rawget(J, name)
	rawset(J, name, value)
	return function()
		rawset(J, name, before)
	end
end

-- the oracle's world(): the level, the hero, nothing else acting
local function world()
	local Actor = J.Actor
	Actor.clear()
	Actor.resetNextID()
	Dungeon.depth = 1
	Dungeon.branch = 0
	Dungeon.challenges = 0
	Dungeon.quickslot = Class.make(J.QuickSlot)
	J.Statistics.reset()
	J.Notes.reset()
	local Terrain = J.Terrain
	local lv = Class.make(J.SewerLevel)
	lv.mobs = Class.make(J.HashSet)
	lv.heaps = Class.make(J.SparseArray)
	lv.blobs = Class.make(J.HashMap)
	lv.plants = Class.make(J.SparseArray)
	lv.traps = Class.make(J.SparseArray)
	lv.transitions = Class.make(J.ArrayList)
	lv:setSize(W, H)
	for i = 0, lv:length() - 1 do
		local x, y = i % W, i // W
		local wall = x == 0 or y == 0 or x == W - 1 or y == H - 1
		lv.map[i] = if wall then Terrain.WALL else Terrain.EMPTY
	end
	lv:buildFlagMaps()
	lv:cleanWalls()
	for i = 0, lv:length() - 1 do
		lv.heroFOV[i] = true
	end
	level = lv
	Dungeon.level = lv
	hero = Class.make(TestHero)
	hero.pos = HERO_POS
	Dungeon.hero = hero
	Actor.add(hero)
	J.Item.curUser = nil
	J.Item.curItem = nil
	J.Dart.bow = nil
	J.TippedDart.lostDarts = 0
	table.clear(LOG)
end

local function tchar(alignment: any, pos: number, sprite: string): any
	local c = Class.make(TChar, alignment)
	c.pos = pos
	if sprite ~= "none" then
		c.sprite = fakeSprite(sprite == "parent")
	end
	J.Actor.add(c)
	return c
end

local function make(cls: any): any
	local w = Class.make(cls)
	if not Class.isA(w, J.Dart) then
		w.setID = J.MissileWeapon.setIdOf(Long.fromNumber(SET_ID))
	end
	return w
end

local function log(tag: string, out: { string })
	for _, l in LOG do
		table.insert(out, line("EL", tag, esc(l)))
	end
	table.clear(LOG)
end

local listener = function(text: string): boolean
	table.insert(LOG, "glog " .. text)
	return false
end

-- runs a test in the world's fakes, and puts everything back after
local function env(test: () -> ()): () -> ()
	return function()
		local puts = {
			fake("Talent", Talent),
		}
		if not J.has("ItemSpriteSheet") then
			table.insert(puts, fake("ItemSpriteSheet", ISS))
		end
		if not J.has("BuffIndicator") then
			table.insert(puts, fake("BuffIndicator", BI))
		end
		local saved = { hero = Dungeon.hero, level = Dungeon.level, depth = Dungeon.depth }
		J.GLog.update:add(listener)
		local ok, err = xpcall(test, debug.traceback)
		J.GLog.update:remove(listener)
		for i = #puts, 1, -1 do
			puts[i]()
		end
		Dungeon.hero, Dungeon.level, Dungeon.depth = saved.hero, saved.level, saved.depth
		J.Actor.clear()
		J.Random.resetGenerators()
		if not ok then
			error(err, 0)
		end
	end
end

local CLASSES: { any } = {}
for _, l in want({ "S" }) do
	table.insert(CLASSES, Class.byName(PKG .. words(l)[2]))
end

local function joined(list: any): string
	local out = {}
	for _, v in list do
		table.insert(out, str(v))
	end
	return table.concat(out, ",")
end

local function bundleOf(key: string, v: any): string
	local b = Class.make(J.Bundle)
	b:put(key, v)
	return b:toString()
end

local tests = {}

tests["every class: fields, numbers by level, value, text, save and actions"] = env(function()
	local got = {}
	local function statLines(w: any, c: string, st: string)
		table.insert(got, line("SV", c, st, w:value()))
		table.insert(got, line("SN", c, st, esc(w:name())))
		table.insert(got, line("ST", c, st, esc(w:title())))
		table.insert(got, line("SI", c, st, esc(w:info())))
		table.insert(got, line("SB", c, st, bundleOf("item", w)))
		table.insert(got, line("SA", c, st, joined(w:actions(hero))))
	end
	for _, cl in CLASSES do
		world()
		local w = make(cl)
		local c = cname(cl)
		table.insert(
			got,
			line(
				"S",
				c,
				w:image(),
				w._hitSound,
				fb(w.hitSoundPitch),
				w.tier,
				fb(w.baseUses),
				w.sticky,
				w.bones,
				w.stackable,
				w.levelKnown,
				w.cursedKnown,
				w.usesTargeting,
				w:defaultQuantity(),
				w:quantity(),
				w:isUpgradable(),
				w:isIdentified(),
				w:defaultAction(),
				fb(w:durabilityLeft()),
				w.useRoundingInDurabilityCalc,
				fb(w:pickupDelay())
			)
		)
		for lvl = 0, 4 do
			table.insert(got, line("SL", c, lvl, w:min(lvl), w:max(lvl), w:STRReq(lvl), fb(w:durabilityPerUse(lvl))))
		end
		table.insert(got, line("SM", c, w:min(), w:max(), w:STRReq(), fb(w:durabilityPerUse())))
		statLines(w, c, "u")
		w:identify()
		statLines(w, c, "k")
		w:upgrade()
		w:upgrade()
		statLines(w, c, "up")
		local cw = make(cl)
		cw:quantity(1)
		cw.cursed = true
		cw.cursedKnown = true
		statLines(cw, c, "c")
		log("S " .. c, got)
	end
	local tags = { "S", "SL", "SM", "SV", "SN", "ST", "SI", "SB", "SA" }
	local saves = { SB = 4 }
	expect(canonLines(want(tags, "S"), saves), canonLines(got, saves), "stats")
end)

tests["castDelay at a character and at an empty cell"] = env(function()
	local Alignment = Char.Alignment
	local got = {}
	for _, cl in CLASSES do
		world()
		local a = tchar(Alignment.ALLY, A_POS, "rec")
		tchar(Alignment.ENEMY, D_POS, "rec")
		local w = make(cl)
		table.insert(got, line("CD", cname(cl), fb(w:castDelay(a, D_POS)), fb(w:castDelay(a, D_POS + W))))
	end
	expect(want({ "CD" }), got, "castDelay")
end)

tests["random(): level, curse and enchantment under 12 seeds"] = env(function()
	local Random = J.Random
	local got = {}
	for _, cl in CLASSES do
		world()
		for seed = 1, 12 do
			local w = make(cl)
			Random.pushGenerator(seed)
			w:random()
			local nxt = Random.Int(1000)
			Random.popGenerator()
			local ench = if w.enchantment == nil then "-" else cname(Class.of(w.enchantment))
			table.insert(got, line("R", cname(cl), seed, w:level(), w.cursed, ench, w:quantity(), nxt))
		end
	end
	expect(want({ "R" }), got, "random()")
end)

tests["damageRoll with an owner that is not the hero"] = env(function()
	local Random = J.Random
	local got = {}
	for _, cl in CLASSES do
		world()
		local a = tchar(Char.Alignment.ALLY, A_POS, "rec")
		for _, lvl in { 0, 3 } do
			local w = make(cl)
			w:level(lvl)
			Random.pushGenerator(lvl * 100 + 7)
			local r = {}
			for i = 1, 6 do
				r[i] = str(w:damageRoll(a))
			end
			Random.popGenerator()
			table.insert(got, line("DR", cname(cl), lvl, table.concat(r, ",")))
		end
	end
	expect(want({ "DR" }), got, "damageRoll")
end)

tests["TippedDart.getTipped for every seed, randomTipped under seeds"] = env(function()
	local Random = J.Random
	local TippedDart = J.TippedDart
	local got = {}
	world()
	for _, sc in J.Generator.Category.SEED.classes do
		local s = Class.make(sc)
		for q = 1, 3 do
			local d = TippedDart.getTipped(s, q)
			table.insert(got, line("T", cname(sc), cname(Class.of(d)), d:quantity(), esc(d:name()), d:value()))
		end
	end
	for seed = 1, 16 do
		Random.pushGenerator(seed)
		local d = TippedDart.randomTipped(2)
		local nxt = Random.Int(1000)
		Random.popGenerator()
		table.insert(got, line("TR", seed, cname(Class.of(d)), d:quantity(), nxt))
	end
	expect(want({ "T", "TR" }), got, "tipped darts")
end)

tests["merging two stacks: quantity, durability and the darts lost"] = env(function()
	local pairs_ = { { 30, 40 }, { 80, 90 }, { 100, 100 }, { 10, 100 } }
	local got = {}
	for _, n in { "PoisonDart", "RotDart", "Dart", "Javelin" } do
		for _, p in pairs_ do
			world()
			local a = make(J[n])
			local b = make(J[n])
			a:quantity(2)
			b:quantity(2)
			a.durability = p[1]
			b.durability = p[2]
			a:merge(b)
			table.insert(
				got,
				line(
					"M",
					cname(J[n]),
					fb(p[1]),
					fb(p[2]),
					a:quantity(),
					b:quantity(),
					fb(a:durabilityLeft()),
					J.TippedDart.lostDarts
				)
			)
		end
	end
	expect(want({ "M" }), got, "merge")
end)

tests["decrementDurability, throw after throw"] = env(function()
	local got = {}
	for _, cl in CLASSES do
		world()
		local w = make(cl)
		local r = {}
		for i = 1, 8 do
			w:decrementDurability()
			r[i] = str(fb(w:durabilityLeft()))
		end
		table.insert(got, line("DU", cname(cl), table.concat(r, ",")))
		log("DU " .. cname(cl), got)
	end
	expect(want({ "DU" }, "DU"), got, "durability")
end)

-- the oracle's kinds(): the defenders each class meets
local function kinds(cl: any): { string }
	if cl == J.HolyDart then
		return { "enemy", "ally", "undead" }
	elseif cl == J.RotDart then
		return { "enemy", "ally", "boss" }
	elseif cl == J.ChillingDart then
		return { "enemy", "ally", "water" }
	elseif cl == J.CleansingDart then
		return { "enemy", "buffed" }
	end
	return { "enemy", "ally" }
end

-- the oracle's spriteKind()
local function spriteKind(cl: any): string
	if cl == J.PoisonDart or cl == J.ShockingDart then
		return "none"
	elseif cl == J.DisplacingDart then
		return "parent"
	end
	return "rec"
end

tests["proc on enemies and allies: damage, the defender and its buffs"] = env(function()
	local Random, Buff = J.Random, J.Buff
	local Alignment, Property = Char.Alignment, Char.Property
	local got = {}
	for _, cl in CLASSES do
		local c = cname(cl)
		for _, kind in kinds(cl) do
			for seed = 1, 2 do
				world()
				local a = tchar(Alignment.ALLY, A_POS, "rec")
				local d = tchar(if kind == "ally" then Alignment.ALLY else Alignment.ENEMY, D_POS, spriteKind(cl))
				if kind == "undead" then
					d:prop(Property.UNDEAD)
				end
				if kind == "boss" then
					d:prop(Property.BOSS)
				end
				if kind == "water" then
					level.water[D_POS] = true
				end
				if cl == J.DisplacingDart then
					level.heroFOV[D_POS] = false
				end
				if kind == "buffed" then
					Buff.affect(d, J.Bless, 10)
					Buff.affect(d, J.Haste, 5)
					Buff.prolong(d, J.Cripple, 3)
				end
				table.clear(LOG)
				local w = make(cl)
				Random.pushGenerator(seed)
				local r = w:proc(a, d, 10)
				local nxt = Random.Int(1000)
				Random.popGenerator()
				table.insert(got, line("P", c, kind, seed, r, d.HP, d.pos, d:isAlive(), nxt))
				for _, b in d:buffs() do
					table.insert(got, line("PB", c, kind, seed, cname(Class.of(b)), bundleOf("b", b)))
				end
				log(`P {c} {kind} {seed}`, got)
			end
		end
	end
	local saves = { PB = 6 }
	expect(canonLines(want({ "P", "PB" }, "P"), saves, "id"), canonLines(got, saves, "id"), "proc")
end)

tests["Shuriken's instant throws and their tracker"] = env(function()
	local Alignment = Char.Alignment
	world()
	local a = tchar(Alignment.ALLY, A_POS, "rec")
	tchar(Alignment.ENEMY, D_POS, "rec")
	local Shuriken = J.Shuriken
	local Tracker = Shuriken.ShurikenInstantTracker
	local s = make(Shuriken)
	local got = {}
	table.insert(got, line("SH", "none", fb(s:castDelay(a, D_POS)), fb(s:castDelay(a, D_POS + W))))
	J.Buff.affect(a, Tracker, Tracker.DURATION - 1)
	local t = a:buff(Tracker)
	table.insert(
		got,
		line(
			"SH",
			"tracked",
			fb(s:castDelay(a, D_POS)),
			fb(s:castDelay(a, D_POS + W)),
			t:icon(),
			fb(t:iconFadePercent()),
			fb(t:cooldown())
		)
	)
	table.insert(got, line("SHB", bundleOf("b", t)))
	local saves = { SHB = 2 }
	expect(canonLines(want({ "SH", "SHB" }), saves, "id"), canonLines(got, saves, "id"), "Shuriken")
end)

tests["HeavyBoomerang: CircleBack counts down, saves and restores"] = env(function()
	local Alignment = Char.Alignment
	world()
	local a = tchar(Alignment.ALLY, A_POS, "rec")
	local d = tchar(Alignment.ENEMY, D_POS, "rec")
	local HeavyBoomerang = J.HeavyBoomerang
	local hb = make(HeavyBoomerang)
	local got = {}
	table.insert(got, line("CB", "plain", fb(hb:pickupDelay())))
	hb.circlingBack = true
	table.insert(got, line("CB", "circling", fb(hb:pickupDelay()), fb(hb:adjacentAccFactor(a, d))))
	hb.circlingBack = false
	local cb = J.Buff.append(hero, HeavyBoomerang.CircleBack)
	cb:setup(hb, 40, HERO_POS, 1, 0)
	for _ = 1, 3 do
		local r = cb:act()
		table.insert(got, line("CB", "act", r, cb.left, fb(cb:cooldown())))
	end
	Dungeon.depth = 2
	local r = cb:act()
	table.insert(got, line("CB", "away", r, cb.left, fb(cb:cooldown())))
	Dungeon.depth = 1
	local b = Class.make(J.Bundle)
	b:put("b", cb)
	table.insert(got, line("CBB", b:toString()))
	local back = Class.make(HeavyBoomerang.CircleBack)
	back:restoreFromBundle(b:getBundle("b"))
	local boomerang = back.boomerang
	table.insert(
		got,
		line(
			"CB",
			"restored",
			back:returnPos(),
			back:activeDepth(),
			back.thrownPos,
			back.returnBranch,
			back.left,
			cname(Class.of(boomerang)),
			Long.toString(Long.unbox(boomerang.setID))
		)
	)
	local saves = { CBB = 2 }
	expect(canonLines(want({ "CB", "CBB" }), saves, "id"), canonLines(got, saves, "id"), "CircleBack")
end)

-- the roundings the cases above never reach: Tomahawk's half bleed at odd levels (and the stats
-- text and the Bleeding a proc gives), ForceCube's int halving of odd damage to allies, and Dart's
-- Math.round(x/2f) on stacks whose full price is odd
tests["odd levels, odd damage and odd prices round as in Java"] = env(function()
	local Random = J.Random
	local Alignment = Char.Alignment
	local got = {}
	world()
	local t = make(J.Tomahawk)
	for lvl = 0, 5 do
		table.insert(got, line("XB", lvl, fb(t:minBleed(lvl)), fb(t:maxBleed(lvl))))
	end
	for _, lvl in { 1, 3 } do
		for seed = 1, 3 do
			world()
			local a = tchar(Alignment.ALLY, A_POS, "rec")
			local d = tchar(Alignment.ENEMY, D_POS, "rec")
			local w = make(J.Tomahawk)
			w:level(lvl)
			w:identify()
			table.insert(got, line("XS", lvl, seed, fb(w:minBleed()), fb(w:maxBleed()), esc(w:statsInfo())))
			Random.pushGenerator(seed)
			local r = w:proc(a, d, 10)
			local nxt = Random.Int(1000)
			Random.popGenerator()
			table.insert(got, line("XP", lvl, seed, r, d.HP, nxt))
			for _, b in d:buffs() do
				table.insert(got, line("XPB", lvl, seed, cname(Class.of(b)), bundleOf("b", b)))
			end
		end
	end
	for _, kind in { "ally", "enemy" } do
		for _, dmg in { 0, 1, 3, 7, 9, 11 } do
			world()
			local a = tchar(Alignment.ALLY, A_POS, "rec")
			local d = tchar(if kind == "ally" then Alignment.ALLY else Alignment.ENEMY, D_POS, "rec")
			local w = make(J.ForceCube)
			Random.pushGenerator(1)
			local r = w:proc(a, d, dmg)
			local nxt = Random.Int(1000)
			Random.popGenerator()
			table.insert(got, line("XF", kind, dmg, r, d.HP, nxt))
		end
	end
	for _, q in { 1, 3, 5 } do
		world()
		local u = make(J.Dart)
		u:quantity(q)
		local k = make(J.Dart)
		k:quantity(q)
		k:identify()
		local up = make(J.Dart)
		up:quantity(q)
		up:identify()
		up:upgrade()
		local c = make(J.Dart)
		c:quantity(q)
		c.cursed = true
		c.cursedKnown = true
		table.insert(got, line("XV", q, u:value(), k:value(), up:value(), c:value()))
	end
	local saves = { XPB = 5 }
	local tags = { "XB", "XS", "XP", "XPB", "XF", "XV" }
	expect(canonLines(want(tags), saves, "id"), canonLines(got, saves, "id"), "odd roundings")
end)

tests.__cleanup = function()
	for _, cls in made do
		Class.forget(cls)
	end
end

return tests
