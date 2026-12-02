-- The potions, scrolls and runestones give the original's results: every line of
-- tests/fixtures/consumables.txt, printed by tools/oracle/ConsumablesOracle.java from the original
-- compiled headless (bash tools/oracle/run-consumables.sh), is rebuilt here from the same calls on
-- the port: each class's fields, value, text and save, unknown and known; the labels each run seed
-- gives; healing, strength and experience; ScrollOfUpgrade, RemoveCurse and Transmutation on the
-- kit's items under seeds; Teleportation, MagicMapping and Clairvoyance on levels with rooms and
-- secret doors; the reach of StoneOfShock.
--
-- Classes other packages own are faked only while a test runs and put back after (Dungeon's hero
-- and level, Talent, ItemSpriteSheet), and the fake classes made here are forgotten after the spec
-- (tests/run.luau's __cleanup). The hero is a Char with the few Hero methods the items call
-- (Hero.maxExp's formula; earnExp, interrupt and the sprite record what they are asked). Healing,
-- Poison and Paralysis are fakes with the original's lines for what the items ask of them
-- (setHeal's maxima, Poison.set's maximum), so the amounts the items pass are compared with what
-- the original's buffs hold. The item classes the Generator's tables name and nobody has ported
-- (the tier-1 weapons, thrown weapons, enchantments, curses and glyphs) are registered as plain
-- subclasses of their bases, as tests/spec/items.spec.luau does, so they are drawn and rolled like
-- the real ones.
--
-- What the original cannot run headless, the oracle stops before (see its header): the hero's
-- sprite is a recorder, readAnimation is recorded instead of run, and Hero.interrupt, the Flare of
-- PotionOfExperience and the emitter of StoneOfShock come after the last line of logic. What the
-- port cannot do yet, the cases leave out: PotionOfExperience's level-ups belong to Hero (only the
-- amount the potion passes is compared), and Transmutation of scrolls needs the exotic scrolls.
-- Transmutation of potions is compared in tests/spec/potions_rest.spec.luau.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local noScene = require("../lib/no_scene")

-- calls f(...) as the oracle does where the original throws reaching for the missing scene: a
-- NullPointerException is caught, anything else goes on
local function npe(f: (...any) -> ...any, ...: any)
	local ok, err = pcall(f, ...)
	if not ok and not noScene.isNpe(err) then
		error(err, 0)
	end
end
local Class = J.Class
local Jm = J.Jm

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
for line in string.gmatch(fs.readFile("tests/fixtures/consumables.txt"), "[^\r\n]+") do
	table.insert(fixture, line)
end

local function words(line: string): { string }
	local out = {}
	for w in string.gmatch(line, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- the fixture's lines whose first word is `tag`
local function want(tag: string): { string }
	local out = {}
	for _, line in fixture do
		if string.match(line, "^(%S+)") == tag then
			table.insert(out, line)
		end
	end
	check(#out > 0, "no " .. tag .. " lines in the fixture")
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

local function bits(a: any): string
	local out = table.create(a.length)
	for i = 0, a.length - 1 do
		out[i + 1] = if a[i] then "1" else "0"
	end
	return table.concat(out)
end

local function map(level: any): string
	local out = table.create(level:length())
	for i = 0, level:length() - 1 do
		out[i + 1] = string.format("%d", level.map[i])
	end
	return table.concat(out, ",")
end

-- a JSON text as a canonical string: keys sorted, numbers as digits; `drop` names keys left out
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

local function canonText(text: string, drop: string?): string
	return canon(J.Json.decode(text), drop)
end

-- ---------- fake classes, forgotten after the spec ----------

local made: { any } = {}
local function newClass(full: string, super: any?): any
	local cls = Class.new(full, super)
	table.insert(made, cls)
	return cls
end

-- a class the Generator's tables name, when nobody has ported it
local function standIn(name: string, base: any, init: ((any) -> ())?): any
	local full = PKG .. name
	local existing = Class.byName(full)
	if existing ~= nil then
		return existing
	end
	local c = newClass(full, base)
	if init then
		function c:init()
			base.init(self)
			init(self)
		end
	end
	return c
end

local function curse(cls: any)
	if rawget(cls, "curse") == nil and not J.has(Class.simpleName(cls)) then
		function cls:curse(): boolean
			return true
		end
	end
end

do
	local MeleeWeapon, MissileWeapon = J.MeleeWeapon, J.MissileWeapon
	for _, n in { "MagesStaff", "Dagger", "Gloves", "Rapier", "Cudgel" } do
		standIn("items.weapon.melee." .. n, MeleeWeapon, function(self)
			self.tier = 1
		end)
	end
	for _, n in { "ThrowingKnife", "ThrowingSpike", "darts.Dart" } do
		standIn("items.weapon.missiles." .. n, MissileWeapon, function(self)
			self.tier = 1
		end)
	end
	local Enchantment, Glyph = J.Weapon.Enchantment, J.Armor.Glyph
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
		curse(standIn("items.weapon.curses." .. n, Enchantment))
	end
	for _, n in
		{
			"Obfuscation",
			"Swiftness",
			"Viscosity",
			"Potential",
			"Brimstone",
			"Stone",
			"Entanglement",
			"Repulsion",
			"Camouflage",
			"Flow",
			"Affection",
			"AntiMagic",
			"Thorns",
		}
	do
		standIn("items.armor.glyphs." .. n, Glyph)
	end
	for _, n in
		{ "AntiEntropy", "Corrosion", "Displacement", "Metabolism", "Multiplicity", "Stench", "Overgrowth", "Bulk" }
	do
		curse(standIn("items.armor.curses." .. n, Glyph))
	end
	-- the tables take the stand-ins
	J.Generator.initTables()
	Enchantment.common = nil
	Glyph.common = nil
end

local function itemOf(name: string): any
	return Class.make(Class.byName(PKG .. name) :: any)
end

-- ---------- what the items log, as the oracle logs it ----------

local LOG: { string } = {}

-- Badges' announcements (a badge unlocked and the new line after it) are left out, as the oracle
-- leaves them out: which badge a case unlocks depends on the cases run before it, and the specs run
-- in another order than the oracle (badges.spec checks the announcements)
local function logged(tag: string): { string }
	local out = {}
	local badge = false
	for _, l in LOG do
		if string.sub(l, 1, #"glog @@ Badge unlocked") == "glog @@ Badge unlocked" then
			badge = true
			continue
		end
		if badge and l == "glog \n" then
			badge = false
			continue
		end
		badge = false
		table.insert(out, line("EL", tag, esc(l)))
	end
	table.clear(LOG)
	return out
end

local function append(list: { string }, more: { string })
	for _, l in more do
		table.insert(list, l)
	end
end

-- the fixture's EL lines for one case tag
local function wantLog(tag: string): { string }
	local out = {}
	for _, l in fixture do
		local w = words(l)
		if w[1] == "EL" and w[2] == tag then
			table.insert(out, l)
		end
	end
	return out
end

-- the oracle's sprite hands out new Emitters: Emitter.start draws its first delay from Random
local function fakeEmitter(): any
	return Class.make(J.Emitter)
end

-- the oracle's RecSprite: records what the items ask of the hero's sprite
local function fakeSprite(): any
	local s: any = { visible = false }
	s.parent = {
		add = function() end,
		addToFront = function() end,
	}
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
	function s:emitter(): any
		return fakeEmitter()
	end
	function s:centerEmitter(): any
		return fakeEmitter()
	end
	function s:operate(cell: number)
		table.insert(LOG, "operate " .. str(cell))
	end
	function s:place(cell: number)
		table.insert(LOG, "place " .. str(cell))
	end
	function s:move(from: number, to: number)
		table.insert(LOG, "move " .. str(from) .. " " .. str(to))
	end
	function s:interruptMotion() end
	-- Visual.alpha(): read with no argument, set with one
	function s:alpha(a: number?): number?
		if a == nil then
			return self._alpha or 1
		end
		self._alpha = a
		return nil
	end
	function s:turnTo() end
	function s:center(): any
		return Class.make(J.PointF)
	end
	return s
end

-- what the items ask of Belongings (the hero package)
local function fakeBelongings(): any
	local b: any = { backpack = Class.make(J.Bag), charged = {} }
	function b:contains(_item: any): boolean
		return false
	end
	function b:weapon(): any
		return self._weapon
	end
	function b:secondWep(): any
		return self._secondWep
	end
	function b:armor(): any
		return self._armor
	end
	function b:getSimilar(_item: any): any
		return nil
	end
	function b:getItem(_cls: any): any
		return nil
	end
	function b:charge(n: number)
		table.insert(self.charged, n)
	end
	function b:lostInventory(): boolean
		return false
	end
	return b
end

local Char = J.Char

-- the hero: a Char with the Hero methods the items call
local TestHero = newClass("fake.TestHero", Char)
function TestHero:init()
	Char.init(self)
	self.alignment = Char.Alignment.ALLY
	self.HP, self.HT = 20, 20
	self.lvl = 1
	self.exp = 0
	self._STR = 10
	self.belongings = fakeBelongings()
	self.sprite = fakeSprite()
	self.earned = {}
	-- Hero's field, which Level.updateFieldOfView fills
	self.mindVisionEnemies = Class.make(J.ArrayList)
end
function TestHero:act(): boolean
	return true
end
function TestHero:STR(): number
	return self._STR
end
-- Hero.maxExp(lvl)
function TestHero:maxExp(): number
	return 5 + self.lvl * 5
end
function TestHero:earnExp(amount: number, _source: any)
	table.insert(self.earned, amount)
end
function TestHero:pointsInTalent(_t: any): number
	return 0
end
function TestHero:hasTalent(_t: any): boolean
	return false
end
function TestHero:interrupt()
	table.insert(LOG, "interrupt")
end
function TestHero:updateHT(_boost: boolean) end
-- Hero.busy()
function TestHero:busy()
	self.ready = false
end

-- the oracle's TestChar
local TestChar = newClass("fake.TestChar", Char)
function TestChar:init()
	Char.init(self)
	self.HP, self.HT = 10, 10
	self.alignment = Char.Alignment.ENEMY
end
function TestChar:act(): boolean
	return true
end

-- Healing, Poison and Paralysis, with the original's lines for what the items ask of them
local Healing = newClass(PKG .. "actors.buffs.Healing", J.Buff)
function Healing:init()
	J.Buff.init(self)
	self.healingLeft = 0
	self.percentHealPerTick = 0
	self.flatHealPerTick = 0
end
-- Healing.setHeal(amount, percentPerTick, flatPerTick, applyVialEffect) with no vial of blood held
function Healing:setHeal(amount: number, percentPerTick: number, flatPerTick: number, _vial: boolean?)
	self.healingLeft = math.max(self.healingLeft, amount)
	self.percentHealPerTick = math.max(self.percentHealPerTick, percentPerTick)
	self.flatHealPerTick = math.max(self.flatHealPerTick, flatPerTick)
end

local Poison = newClass(PKG .. "actors.buffs.Poison", J.Buff)
function Poison:init()
	J.Buff.init(self)
	self.left = 0
end
-- Poison.set(duration)
function Poison:set(duration: number)
	self.left = math.max(duration, self.left)
end

local Paralysis = newClass(PKG .. "actors.buffs.Paralysis", J.FlavourBuff)
Paralysis.DURATION = 10

-- ---------- the world the items see ----------

local ISS: any = { Icons = {} }
for _, l in fixture do
	local w = words(l)
	if w[1] == "IS" then
		ISS[w[2]] = tonumber(w[3])
	elseif w[1] == "IC" then
		ISS.Icons[w[2]] = tonumber(w[3])
	end
end

local Dungeon = J.Dungeon

local function fake(name: string, value: any): () -> ()
	local before = rawget(J, name)
	rawset(J, name, value)
	return function()
		rawset(J, name, before)
	end
end

-- a fresh profile: no badges, as a new player's (the oracle's run())
J.Badges.loadGlobal()
J.Badges.reset()

local listener = function(text: string): boolean
	table.insert(LOG, "glog " .. text)
	return false
end

local function world(test: () -> ()): () -> ()
	return function()
		local saved = {
			hero = Dungeon.hero,
			level = Dungeon.level,
			challenges = Dungeon.challenges,
			depth = Dungeon.depth,
			quickslot = Dungeon.quickslot,
		}
		Dungeon.challenges = 0
		Dungeon.depth = 1
		Dungeon.quickslot = Class.make(J.QuickSlot)
		J.Statistics.reset()
		J.Notes.reset()
		local puts = {
			fake("Talent", {
				FARSIGHT = table.freeze({}),
				onPotionUsed = function() end,
				onScrollUsed = function() end,
				onRunestoneUsed = function() end,
			}),
			-- a new Hero's class (Hero.java's field initializer)
			fake("HeroClass", { WARRIOR = table.freeze({}), ROGUE = table.freeze({}) }),
			-- what the trinket gives with none held (Level.updateFieldOfView asks)
			fake("EyeOfNewt", {
				mindVisionRange = function(): number
					return 0
				end,
				visionRangeMultiplier = function(): number
					return 1
				end,
			}),
			fake("Healing", Healing),
			fake("Poison", Poison),
			fake("Paralysis", Paralysis),
		}
		if not J.has("ItemSpriteSheet") then
			table.insert(puts, fake("ItemSpriteSheet", ISS))
		end
		J.GLog.update:add(listener)
		table.clear(LOG)
		local ok, err = xpcall(test, debug.traceback)
		J.GLog.update:remove(listener)
		for i = #puts, 1, -1 do
			puts[i]()
		end
		Dungeon.hero = saved.hero
		Dungeon.level = saved.level
		Dungeon.challenges = saved.challenges
		Dungeon.depth = saved.depth
		Dungeon.quickslot = saved.quickslot
		J.Actor.clear()
		J.Random.resetGenerators()
		if not ok then
			error(err, 0)
		end
	end
end

local function newHero(pos: number): any
	local Actor = J.Actor
	Actor.clear()
	local h = Class.make(TestHero)
	h.heroClass = J.HeroClass.ROGUE
	h.pos = pos
	Dungeon.hero = h
	Actor.add(h)
	return h
end

local function initLabels(seed: number)
	local Random = J.Random
	Random.pushGenerator(seed)
	J.Scroll.initLabels()
	J.Potion.initColors()
	Random.popGenerator()
end

-- what an item is: class, true level, cursed, cursedKnown, levelKnown, quantity, enchantment/glyph
local function desc(item: any): string
	if item == nil then
		return "null"
	end
	local ench = "-"
	if Class.isA(item, J.Weapon) and item.enchantment ~= nil then
		ench = cname(Class.of(item.enchantment))
	elseif Class.isA(item, J.Armor) and item.glyph ~= nil then
		ench = cname(Class.of(item.glyph))
	end
	return line(
		cname(Class.of(item)),
		item:trueLevel(),
		item.cursed,
		item.cursedKnown,
		item.levelKnown,
		item:quantity(),
		ench
	)
end

-- ---------- the levels of the scroll and stone cases ----------

local W, H = 24, 14

local function mapLine(name: string): { number }
	for _, l in want("M") do
		local w = words(l)
		if w[2] == name then
			check(tonumber(w[3]) == W and tonumber(w[4]) == H, "the level's size")
			local out = {}
			for n in string.gmatch(w[5], "[^,]+") do
				table.insert(out, tonumber(n) :: number)
			end
			return out
		end
	end
	error("no map " .. name)
end

-- the oracle's level(): a SewerLevel (or SewerBossLevel) with what Level.create resets, finished
-- as a built level
local function levelOf(cells: { number }, rooms: any?, boss: boolean?): any
	local lv = Class.make(if boss then J.SewerBossLevel else J.SewerLevel)
	lv.mobs = Class.make(J.HashSet)
	lv.heaps = Class.make(J.SparseArray)
	lv.blobs = Class.make(J.HashMap)
	lv.plants = Class.make(J.SparseArray)
	lv.traps = Class.make(J.SparseArray)
	lv.transitions = Class.make(J.ArrayList)
	lv:setSize(W, H)
	for i, t in cells do
		lv.map[i - 1] = t
	end
	lv:buildFlagMaps()
	lv:cleanWalls()
	if rooms then
		lv._rooms = rooms
	end
	return lv
end

-- the oracle's five rooms, sharing walls, with doors between them
local function roomsOf(): any
	local Door = J.Room.Door
	local r1 = Class.make(J.EmptyRoom)
	r1:set(0, 0, 8, 7)
	local r2 = Class.make(J.EmptyRoom)
	r2:set(8, 0, 16, 7)
	local r3 = Class.make(J.ArmoryRoom)
	r3:set(16, 0, 23, 7)
	local r4 = Class.make(J.SecretGardenRoom)
	r4:set(0, 7, 10, 13)
	local r5 = Class.make(J.CryptRoom)
	r5:set(10, 7, 23, 13)
	r1.connected:put(r2, Class.make(Door, 8, 3))
	r2.connected:put(r1, Class.make(Door, 8, 3))
	r3.connected:put(r2, Class.make(Door, 16, 4))
	r4.connected:put(r1, Class.make(Door, 4, 7))
	r5.connected:put(r2, Class.make(Door, 12, 7))
	local rooms = Class.make(J.ArrayList)
	for _, r in { r1, r2, r3, r4, r5 } do
		rooms:add(r)
	end
	return rooms
end

-- what the hero has seen and sees: room 1 and the left half of room 2; variant 3 has seen and
-- sees everything, variant 4 nothing
local function sight(lv: any, h: any, variant: number)
	h.fieldOfView = J.JArray.new(lv:length(), false)
	for i = 0, lv:length() - 1 do
		local x, y = i % W, i // W
		local seen = y <= 7 and x <= 12
		if variant == 1 then
			seen = seen or (y <= 7 and x >= 16)
		end
		if variant == 2 or variant == 3 then
			seen = true
		end
		if variant == 4 then
			seen = false
		end
		lv.visited[i] = seen
		lv.heroFOV[i] = seen and (x <= 9 or variant == 3)
		h.fieldOfView[i] = lv.heroFOV[i]
	end
end

local function secretsLevel(): any
	local lv = levelOf(mapLine("secrets"), roomsOf())
	for i = 0, lv:length() - 1 do
		lv.heroFOV[i] = i % W <= 2 and i // W <= 5
	end
	return lv
end

-- ---------- the specs ----------

local tests = {}

tests["each run seed gives the original's potion colours and scroll runes"] = world(function()
	newHero(0)
	local Generator = J.Generator
	local got = {}
	local seeds = {}
	for _, l in want("L") do
		local s = words(l)[2]
		if seeds[#seeds] ~= s then
			table.insert(seeds, s)
		end
	end
	check(#seeds == 4, "four seeds")
	for _, s in seeds do
		local seed = tonumber(s) :: number
		initLabels(seed + 1)
		for _, c in Generator.Category.POTION.classes do
			local p = Class.make(c)
			table.insert(got, line("L", s, cname(c), p.color, p:image(), esc(p:name())))
		end
		for _, c in Generator.Category.SCROLL.classes do
			local sc = Class.make(c)
			table.insert(got, line("L", s, cname(c), sc.rune, sc:image(), esc(sc:name())))
		end
	end
	expect(want("L"), got, "labels")
end)

local STAT_TAGS = { S = true, SN = true, ST = true, SD = true, SI = true, SB = true }

local function stat(it: any, state: string): { string }
	local c = cname(Class.of(it))
	local tf, tc = "-", "-"
	if Class.isA(it, J.Potion) or Class.isA(it, J.Scroll) then
		tf, tc = str(fb(it.talentFactor)), str(fb(it.talentChance))
	end
	local b = Class.make(J.Bundle)
	b:put("item", it)
	return {
		line(
			"S",
			c,
			state,
			it:image(),
			it.icon,
			it.stackable,
			it:defaultAction(),
			it.unique,
			it.bones,
			it:isUpgradable(),
			it:isIdentified(),
			tf,
			tc,
			it:value(),
			it:energyVal()
		),
		line("SN", c, state, esc(it:name())),
		line("ST", c, state, esc(it:title())),
		line("SD", c, state, esc(it:desc())),
		line("SI", c, state, esc(it:info())),
		line("SB", c, state, b:toString()),
	}
end

tests["every potion, scroll and stone has the original's fields, value, text and save"] = world(function()
	local hero = newHero(0)
	initLabels(6)
	local wanted, got = {}, {}
	local order = {}
	for _, l in fixture do
		local w = words(l)
		if STAT_TAGS[w[1]] then
			table.insert(wanted, l)
			if w[1] == "S" and w[3] ~= "a" and order[#order] ~= w[2] then
				table.insert(order, w[2])
			end
		end
	end
	local anon = {}
	for _, l in want("S") do
		local w = words(l)
		if w[3] == "a" then
			table.insert(anon, w[2])
		end
	end
	for _, name in order do
		local it = itemOf(name)
		it:quantity(3)
		if Class.isA(it, J.Potion) or Class.isA(it, J.Scroll) then
			append(got, stat(it, "u"))
			it:identify()
		end
		append(got, stat(it, "k"))
	end
	-- anonymous items are always known
	for _, name in anon do
		initLabels(6)
		local it = itemOf(name)
		it:anonymize()
		append(got, stat(it, "a"))
	end
	-- StoneOfIntuition tells whether the next use breaks it
	local Tracker = J.StoneOfIntuition.IntuitionUseTracker
	J.Buff.affect(hero, Tracker)
	table.insert(
		got,
		line("SD", "items.stones.StoneOfIntuition", "tracked", esc(Class.make(J.StoneOfIntuition):desc()))
	)

	-- saves are JSON: compared with keys sorted
	local tracker = Class.make(J.Bundle)
	tracker:put("buff", hero:buff(Tracker))
	local wantTracker = nil
	local plain = {}
	for _, l in wanted do
		local w = words(l)
		if w[1] == "SB" and w[2] == "IntuitionUseTracker" then
			wantTracker = string.sub(l, #"SB IntuitionUseTracker - " + 1)
		else
			table.insert(plain, l)
		end
	end
	-- the actor id depends on how many actors were made before
	check(wantTracker ~= nil, "the tracker's save")
	check(
		canonText(tracker:toString(), "id") == canonText(wantTracker :: string, "id"),
		`the tracker saves as {tracker:toString()}, the original as {wantTracker}`
	)

	local function canonLine(l: string): string
		local tag, c, state, json = string.match(l, "^(SB) (%S+) (%S+) (.*)$")
		if tag then
			return line(tag, c, state, canonText(json))
		end
		return l
	end
	local a, b = {}, {}
	for i, l in plain do
		a[i] = canonLine(l)
	end
	for i, l in got do
		b[i] = canonLine(l)
	end
	expect(a, b, "fields, text and saves")
end)

tests["PotionOfHealing heals and cures as the original's"] = world(function()
	local got = {}
	for _, l in want("H") do
		local ht = tonumber(words(l)[2]) :: number
		local hero = newHero(0)
		hero.HT = ht
		hero.HP = 1
		Dungeon.challenges = 0
		table.clear(LOG)
		J.PotionOfHealing.heal(hero)
		local h = hero:buff(Healing)
		table.insert(got, line("H", ht, h.healingLeft, fb(h.percentHealPerTick), h.flatHealPerTick))
		append(got, logged("H" .. str(ht)))
	end
	local wanted = {}
	for _, l in want("H") do
		table.insert(wanted, l)
		append(wanted, wantLog("H" .. words(l)[2]))
	end
	expect(wanted, got, "healing")

	-- the no-healing challenge poisons instead
	got, wanted = {}, {}
	for _, l in want("HP") do
		local lvl = tonumber(words(l)[2]) :: number
		local hero = newHero(0)
		hero.lvl = lvl
		hero.sprite = nil
		Dungeon.challenges = J.Challenges.NO_HEALING
		table.clear(LOG)
		J.PotionOfHealing.heal(hero)
		table.insert(got, line("HP", lvl, fb(hero:buff(Poison).left), hero:buff(Healing) == nil))
		append(got, logged("HP" .. str(lvl)))
		table.insert(wanted, l)
		append(wanted, wantLog("HP" .. str(lvl)))
	end
	expect(wanted, got, "pharmacophobia")
end)

tests["PotionOfStrength and PotionOfExperience give what the original's give"] = world(function()
	local got, wanted = {}, {}
	initLabels(6)
	for _, l in want("STR") do
		local s = tonumber(words(l)[2]) :: number
		local hero = newHero(0)
		hero._STR = s
		local p = Class.make(J.PotionOfStrength)
		p:setCurrent(hero)
		table.clear(LOG)
		p:apply(hero)
		table.insert(got, line("STR", s, hero._STR, p:isKnown()))
		append(got, logged("STR" .. str(s)))
		table.insert(wanted, l)
		append(wanted, wantLog("STR" .. str(s)))
	end
	expect(wanted, got, "strength")

	-- the potion asks the hero to earn a whole level's experience (the level-ups are Hero's)
	got, wanted = {}, {}
	local statusLines = want("XPS")
	for k, l in want("XP") do
		local w = words(l)
		local lvl = tonumber(w[2]) :: number
		local hero = newHero(0)
		hero.lvl = lvl
		local p = Class.make(J.PotionOfExperience)
		p:setCurrent(hero)
		table.clear(LOG)
		-- the potion's Flare comes after its last line of logic and throws with no scene, as the
		-- oracle's does
		pcall(p.apply, p, hero)
		table.insert(got, line("XP", lvl, hero.earned[1], #hero.earned, p:isKnown()))
		table.insert(wanted, line("XP", lvl, w[3], 1, w[6]))
		local status = "-"
		for _, e in LOG do
			if string.sub(e, 1, 7) == "status " then
				status = e
				break
			end
		end
		table.insert(got, line("XPS", lvl, esc(status)))
		table.insert(wanted, statusLines[k])
		table.clear(LOG)
	end
	expect(wanted, got, "experience")
end)

-- the oracle's upgradeCase
local function case(kind: string): any
	if kind == "sword" then
		local w = Class.make(J.WornShortsword)
		w:identify()
		return w
	elseif kind == "cursedsword" then
		local w = Class.make(J.WornShortsword)
		w:enchant(itemOf("items.weapon.curses.Annoying"))
		w.cursed = true
		w.cursedKnown = true
		return w
	elseif kind == "hiddencurse" then
		local w = Class.make(J.WornShortsword)
		w:enchant(itemOf("items.weapon.curses.Annoying"))
		w.cursed = true
		return w
	elseif kind == "blazing5" then
		local w = Class.make(J.WornShortsword)
		w:level(5)
		w:enchant(itemOf("items.weapon.enchantments.Blazing"))
		w:identify()
		return w
	elseif kind == "cursedarmor" then
		local a = Class.make(J.ClothArmor)
		a:inscribe(itemOf("items.armor.curses.AntiEntropy"))
		a.cursed = true
		a.cursedKnown = true
		return a
	elseif kind == "glyph6" then
		local a = Class.make(J.ClothArmor)
		a:level(6)
		a:inscribe(itemOf("items.armor.glyphs.Obfuscation"))
		a:identify()
		return a
	elseif kind == "stones" then
		local s = Class.make(J.ThrowingStone)
		s:quantity(2)
		s:identify()
		return s
	end
	return Class.make(J.Food)
end

tests["ScrollOfUpgrade upgrades the kit's items as the original's, under seeds"] = world(function()
	local Random = J.Random
	initLabels(6)
	local got, wanted = {}, {}
	for _, l in fixture do
		local w = words(l)
		if w[1] == "UB" or w[1] == "U" or w[1] == "UC" or (w[1] == "EL" and string.sub(w[2], 1, 1) == "U") then
			table.insert(wanted, l)
		end
	end
	for _, l in want("UB") do
		local w = words(l)
		local kind, seed = w[2], tonumber(w[3]) :: number
		local hero = newHero(0)
		local item = case(kind)
		table.insert(got, line("UB", kind, seed, desc(item)))
		local s = Class.make(J.ScrollOfUpgrade)
		s:setCurrent(hero)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local result = s:upgradeItem(item)
		table.insert(got, line("U", kind, seed, desc(result), result == item, Random.Int()))
		Random.popGenerator()
		append(got, logged("U" .. kind .. str(seed)))
	end
	table.insert(got, line("UC", J.Statistics.upgradesUsed))
	expect(wanted, got, "upgrades")
end)

tests["ScrollOfRemoveCurse finds and lifts curses as the original's"] = world(function()
	local Remove = J.ScrollOfRemoveCurse
	newHero(0)
	local kinds = { "sword", "cursedsword", "hiddencurse", "blazing5", "cursedarmor", "glyph6", "stones", "food" }
	local got = {}
	for _, kind in kinds do
		table.insert(got, line("RU", kind, Remove.uncursable(case(kind))))
		if kind == "stones" or kind == "sword" then
			local plain = if kind == "sword" then Class.make(J.WornShortsword) else Class.make(J.ThrowingStone)
			table.insert(got, line("RU", kind .. "-unknown", Remove.uncursable(plain)))
		end
	end
	-- unidentified with its curse known and absent, as StoneOfDetectMagic leaves a clean item
	local checked = Class.make(J.WornShortsword)
	checked.cursedKnown = true
	table.insert(got, line("RU", "sword-checked", checked:isIdentified(), Remove.uncursable(checked)))
	table.insert(got, line("RU", "potion", Remove.uncursable(Class.make(J.PotionOfHealing))))
	for _, kind in kinds do
		local hero = newHero(0)
		local item = case(kind)
		table.clear(LOG)
		local procced = Remove.uncurse(hero, item)
		table.insert(got, line("R", kind, procced, desc(item)))
		append(got, logged("R" .. kind))
	end
	local hero = newHero(0)
	local a, b, c = case("sword"), case("cursedarmor"), case("hiddencurse")
	table.clear(LOG)
	table.insert(got, line("RM", Remove.uncurse(hero, a, b, nil, c), desc(a), desc(b), desc(c)))
	append(got, logged("RM"))
	table.insert(got, line("RN", Remove.uncurse(nil, case("cursedsword"))))
	append(got, logged("RN"))

	local wanted = {}
	for _, l in fixture do
		local w = words(l)
		if
			w[1] == "RU"
			or w[1] == "R"
			or w[1] == "RM"
			or w[1] == "RN"
			or (w[1] == "EL" and string.match(w[2], "^R[a-zMN]"))
		then
			table.insert(wanted, l)
		end
	end
	expect(wanted, got, "remove curse")
end)

tests["ScrollOfTransmutation picks the original's results, under seeds"] = world(function()
	local Random = J.Random
	local Generator = J.Generator
	local Transmutation = J.ScrollOfTransmutation
	initLabels(6)
	newHero(0)
	local t = Class.make(Transmutation)
	local got = {}
	for _, i in
		{
			Class.make(J.WornShortsword),
			Class.make(J.ThrowingStone),
			Class.make(J.PotionOfHealing),
			Class.make(J.ScrollOfRage),
			t,
			Class.make(J.StoneOfBlink),
			Class.make(J.Food),
			Class.make(J.ClothArmor),
		}
	do
		table.insert(got, line("TU", cname(Class.of(i)), t:usableOnItem(i)))
	end
	t:quantity(2)
	table.insert(got, line("TU", "self2", t:usableOnItem(t)))

	local stones = {}
	for _, l in want("S") do
		local w = words(l)
		if string.match(w[2], "^items%.stones%.StoneOf") and w[3] == "k" then
			table.insert(stones, w[2])
		end
	end
	for _, seed in { 1, 2, 3, 42 } do
		Random.pushGenerator(seed)
		Generator.fullReset()
		Random.popGenerator()
		for _, lvl in { 0, 2 } do
			for s = 1, 4 do
				newHero(0)
				local w = Class.make(J.WornShortsword)
				w:level(lvl)
				w:identify()
				if lvl > 0 then
					w:enchant(itemOf("items.weapon.enchantments.Blazing"))
				end
				Random.pushGenerator(seed * 100 + s)
				local r = Transmutation.changeItem(w)
				table.insert(got, line("T", "sword" .. str(lvl), seed, s, desc(r), r.augment:name(), Random.Int()))
				Random.popGenerator()
			end
		end
		for s = 1, 4 do
			newHero(0)
			local w = Class.make(J.ThrowingStone)
			w:quantity(3)
			w:damage(30)
			Random.pushGenerator(seed * 100 + s)
			local r = Transmutation.changeItem(w)
			table.insert(got, line("T", "stone", seed, s, desc(r), fb(r:durabilityLeft()), Random.Int()))
			Random.popGenerator()
		end
		for _, name in stones do
			local cls = Class.byName(PKG .. name)
			Random.pushGenerator(seed * 1000 + #Class.simpleName(cls :: any))
			local r = Transmutation.changeItem(Class.make(cls :: any))
			table.insert(got, line("T", name, seed, 0, desc(r), "-", Random.Int()))
			Random.popGenerator()
		end
	end
	local wanted = {}
	append(wanted, want("TU"))
	append(wanted, want("T"))
	expect(wanted, got, "transmutation")
end)

-- the respawn and teleport cases' levels: EXIT is the exit's cell, FREE the other cell the hero
-- does not see in "exit2", SECRET room 4's door
local EXIT, FREE, SECRET = 12 + 3 * W, 14 + 5 * W, 4 + 7 * W

-- the oracle's LargeChar
local LargeChar = newClass("fake.LargeChar", TestChar)
function LargeChar:init()
	TestChar.init(self)
	self._properties:add(Char.Property.LARGE)
end

-- the oracle's setup(kind), with the hero at 3 + 3 * W
local function respawnLevel(cells: { number }, kind: string): any
	local rooms = roomsOf()
	local lv = levelOf(cells, rooms, string.sub(kind, 1, 4) == "boss")
	Dungeon.level = lv
	local hero = newHero(3 + 3 * W)
	if kind == "full" then
		sight(lv, hero, 3)
	elseif kind == "secret" then
		-- room 4's door hidden: a secret room whose door the hero sees
		lv.map[SECRET] = J.Terrain.SECRET_DOOR
		lv:buildFlagMaps()
		lv:cleanWalls()
		sight(lv, hero, 0)
	elseif kind == "entrance" or kind == "large" then
		if kind == "entrance" then
			lv.roomEntrance = rooms:get(0)
		end
		sight(lv, hero, 4)
	elseif kind == "exit1" or kind == "exit2" then
		lv.transitions:add(Class.make(J.LevelTransition, lv, EXIT, J.LevelTransition.Type.REGULAR_EXIT))
		sight(lv, hero, 3)
		lv.heroFOV[EXIT] = false
		hero.fieldOfView[EXIT] = false
		if kind == "exit2" then
			lv.heroFOV[FREE] = false
			hero.fieldOfView[FREE] = false
		end
	else
		-- "boss", "bosslarge": floor 5's level with room 1 as its entrance room
		lv.roomEntrance = rooms:get(0)
		sight(lv, hero, 2)
	end
	return lv
end

tests["ScrollOfTeleportation sends the hero where the original's does, under seeds"] = world(function()
	local Random = J.Random
	local Teleportation = J.ScrollOfTeleportation
	local cells = mapLine("rooms")
	local got, wanted = {}, {}
	for _, l in want("TP") do
		local w = words(l)
		local kind, variant, seed = w[2], tonumber(w[3]) :: number, tonumber(w[4]) :: number
		local lv = levelOf(cells, roomsOf())
		if kind ~= "unseen" then
			lv.locked = string.sub(kind, 5, 5) == "1"
		end
		Dungeon.level = lv
		local hero = newHero(3 + 3 * W)
		sight(lv, hero, variant)
		table.clear(LOG)
		Random.pushGenerator(seed)
		local r
		if kind == "unseen" or string.sub(kind, 6, 6) == "1" then
			r = Teleportation.teleportPreferringUnseen(hero)
		else
			r = Teleportation.teleportChar(hero)
		end
		table.insert(got, line("TP", kind, variant, seed, r, hero.pos, Random.Int(), bits(lv.visited)))
		Random.popGenerator()
		local tag = "TP" .. kind .. (if kind == "unseen" then str(variant) else "") .. str(seed)
		append(got, logged(tag))
		table.insert(wanted, l)
		append(wanted, wantLog(tag))
	end
	for _, l in want("TL") do
		local cell = tonumber(words(l)[2]) :: number
		local lv = levelOf(cells, roomsOf())
		Dungeon.level = lv
		local hero = newHero(3 + 3 * W)
		sight(lv, hero, 0)
		table.clear(LOG)
		local r = Teleportation.teleportToLocation(hero, cell)
		table.insert(got, line("TL", cell, r, hero.pos))
		append(got, logged("TL" .. str(cell)))
		table.insert(wanted, l)
		append(wanted, wantLog("TL" .. str(cell)))
	end

	-- randomRespawnCell itself: RegularLevel's skips the entrance room and the exit, and keeps a
	-- large character to open space; SewerBossLevel's draws from its entrance room
	for _, l in want("RS") do
		local w = words(l)
		local kind, seed = w[2], tonumber(w[3]) :: number
		local lv = respawnLevel(cells, kind)
		local ch = if string.sub(kind, -5) == "large" then Class.make(LargeChar) else Dungeon.hero
		Random.pushGenerator(seed)
		table.insert(got, line("RS", kind, seed, lv:randomRespawnCell(ch), Random.Int()))
		Random.popGenerator()
		table.insert(wanted, l)
	end
	-- teleports on those levels: "full" leaves no respawn cell, so teleportChar gives up after its
	-- 21 tries; "exit1" leaves only the exit; "secret" makes a room behind a hidden door in view a
	-- candidate, and finds the door when the hero lands by it (seeds 14, 17 and 18)
	for _, l in want("TR") do
		local w = words(l)
		local kind, how, seed = w[2], w[3], tonumber(w[4]) :: number
		local lv = respawnLevel(cells, kind)
		local hero = Dungeon.hero
		table.clear(LOG)
		Random.pushGenerator(seed)
		local r
		if how == "unseen" then
			-- the oracle's tele(): ScrollOfMagicMapping.discover(doorPos) fails in CellEmitter.get (no
			-- scene); what follows it is Dungeon.observe(), GameScene.updateFog() (nothing without a
			-- scene) and return true
			local ok, res = pcall(Teleportation.teleportPreferringUnseen, hero)
			if ok then
				r = res
			elseif noScene.isNpe(res) and string.find(tostring(res), "CellEmitter", 1, true) then
				Dungeon.observe()
				r = true
			else
				error(res, 0)
			end
		else
			r = Teleportation.teleportChar(hero)
		end
		table.insert(got, line("TR", kind, how, seed, r, hero.pos, lv.map[SECRET], Random.Int(), bits(lv.visited)))
		Random.popGenerator()
		local tag = "TR" .. kind .. how .. str(seed)
		append(got, logged(tag))
		table.insert(wanted, l)
		append(wanted, wantLog(tag))
	end
	check(#want("RS") == 30 and #want("TR") == 60, "the respawn and teleport cases are all there")
	expect(wanted, got, "teleportation")
end)

tests["ScrollOfMagicMapping and StoneOfClairvoyance map and discover as the original's"] = world(function()
	initLabels(6)
	local got, wanted = {}, {}
	local lv = secretsLevel()
	Dungeon.level = lv
	local hero = newHero(3 + 3 * W)
	local s = Class.make(J.ScrollOfMagicMapping)
	s.readAnimation = function()
		table.insert(LOG, "readAnimation")
	end
	s:setCurrent(hero)
	table.clear(LOG)
	s:doRead()
	table.insert(got, line("MM", map(lv), bits(lv.mapped), s:isKnown()))
	append(got, logged("MM"))
	append(wanted, want("MM"))
	append(wanted, wantLog("MM"))

	for _, l in want("CV") do
		local cell = tonumber(words(l)[2]) :: number
		lv = secretsLevel()
		Dungeon.level = lv
		hero = newHero(1 + W)
		hero.sprite = fakeSprite()
		table.clear(LOG)
		local stone = Class.make(J.StoneOfClairvoyance)
		stone:setCurrent(hero)
		stone:activate(cell)
		table.insert(got, line("CV", cell, map(lv), bits(lv.mapped)))
		append(got, logged("CV" .. str(cell)))
		table.insert(wanted, l)
		append(wanted, wantLog("CV" .. str(cell)))
	end
	expect(wanted, got, "mapping")
end)

tests["StoneOfShock reaches the characters the original's reaches"] = world(function()
	-- the last case is open floor at distances 3, 3 and 2 from the stone: the reach ends at 2
	local cases = {
		{},
		{ 4 + 4 * W },
		{ 4 + 4 * W, 5 + 5 * W, 7 + 3 * W, 10 + 3 * W },
		{ 9 + 3 * W, 2 + 2 * W },
		{ 3 + 3 * W, 6 + 6 * W, 4 + 5 * W },
	}
	local wantLines = want("SH")
	check(#wantLines == #cases, "one line per case")
	local Actor = J.Actor
	for k, positions in cases do
		local lv = levelOf(mapLine("rooms"), roomsOf())
		Dungeon.level = lv
		local hero = newHero(1 + W)
		for _, pos in positions do
			local c = Class.make(TestChar)
			c.pos = pos
			c.sprite = fakeSprite()
			Actor.add(c)
		end
		local s = Class.make(J.StoneOfShock)
		s:setCurrent(hero)
		-- CellEmitter.center needs the scene (the oracle catches the NullPointerException); the
		-- characters were reached before it
		npe(s.activate, s, 6 + 3 * W)
		local hit = {}
		for _, ch in Actor.chars() do
			if ch:buff(Paralysis) ~= nil then
				table.insert(hit, ch.pos)
			end
		end
		table.sort(hit)
		local w = words(wantLines[k])
		local expected: { number } = {}
		if w[3] ~= "-" then
			for n in string.gmatch(w[3], "[^,]+") do
				table.insert(expected, tonumber(n) :: number)
			end
		end
		table.sort(expected)
		check(
			table.concat(hit, ",") == table.concat(expected, ","),
			`case {k}: the port reaches {table.concat(hit, ",")}, the original {table.concat(expected, ",")}`
		)
		-- with no scene the original throws at CellEmitter.center, before its last lines charge the
		-- hero's belongings: the port does the same
		local charged = hero.belongings.charged
		check(#charged == 0, `case {k}: nothing charged, as the original stops at CellEmitter.center`)
		table.clear(LOG)
	end
end)

tests["Identify, DetectMagic and Enchantment work on items as the original's"] = world(function()
	local Random = J.Random
	initLabels(6)
	local kinds = { "sword", "cursedsword", "hiddencurse", "blazing5", "cursedarmor", "glyph6", "stones", "food" }
	local got = {}
	for _, kind in kinds do
		newHero(0)
		local item = case(kind)
		table.clear(LOG)
		J.ScrollOfIdentify.IDItem(item)
		table.insert(got, line("ID", kind, desc(item)))
		append(got, logged("ID" .. kind))
	end
	for _, kind in kinds do
		local hero = newHero(0)
		local item = case(kind)
		local stone = Class.make(J.StoneOfDetectMagic)
		stone:setCurrent(hero)
		table.insert(got, line("DU", kind, stone:usableOnItem(item)))
		table.clear(LOG)
		stone:onItemSelected(item)
		table.insert(got, line("DM", kind, desc(item), fb(hero:cooldown())))
		append(got, logged("DM" .. kind))
	end
	for _, kind in kinds do
		for seed = 1, 3 do
			local hero = newHero(0)
			local item = case(kind)
			local stone = Class.make(J.StoneOfEnchantment)
			stone:setCurrent(hero)
			local usable = stone:usableOnItem(item)
			if not usable then
				table.insert(got, line("EU", kind, seed, usable))
				continue
			end
			table.clear(LOG)
			Random.pushGenerator(seed)
			stone:onItemSelected(item)
			table.insert(got, line("EN", kind, seed, desc(item), Random.Int()))
			Random.popGenerator()
			append(got, logged("EN" .. kind .. str(seed)))
		end
	end
	local wanted = {}
	for _, l in fixture do
		local w = words(l)
		local tag = w[1]
		if
			tag == "ID"
			or tag == "DU"
			or tag == "DM"
			or tag == "EU"
			or tag == "EN"
			or (tag == "EL" and (string.match(w[2], "^ID") or string.match(w[2], "^DM") or string.match(w[2], "^EN")))
		then
			table.insert(wanted, l)
		end
	end
	expect(wanted, got, "items used on items")
end)

tests["StoneOfAggression marks what it lands on as the original's"] = world(function()
	local Aggression = J.StoneOfAggression.Aggression
	local got = {}
	for _, l in want("AG") do
		local cell = tonumber(words(l)[2]) :: number
		Dungeon.level = levelOf(mapLine("rooms"), roomsOf())
		local hero = newHero(1 + W)
		local c = Class.make(TestChar)
		c.pos = 4 + 4 * W
		c.sprite = fakeSprite()
		J.Actor.add(c)
		local stone = Class.make(J.StoneOfAggression)
		stone:setCurrent(hero)
		-- CellEmitter.center needs the scene (the oracle catches the NullPointerException); the buff
		-- was given before it
		npe(stone.activate, stone, cell)
		local ch = J.Actor.findChar(cell)
		local a = if ch == nil then nil else ch:buff(Aggression)
		if a == nil then
			table.insert(got, line("AG", cell, "-", "-", "-", "-"))
		else
			table.insert(got, line("AG", cell, fb(a:cooldown()), fb(a:iconFadePercent()), a.type:name(), a.announced))
		end
		table.clear(LOG)
	end
	expect(want("AG"), got, "aggression")
end)

tests.__cleanup = function()
	for _, cls in made do
		Class.forget(cls)
	end
end

return tests
