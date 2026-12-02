-- The buffs HoldFast to WellFed against the original: every case in tests/fixtures/buffs2.txt,
-- printed by tools/oracle/BuffsOracle.java from the original built headless
-- (bash tools/oracle/run-buffs2.sh), is replayed on the port step by step. Each step must give
-- the original's result, the same buffs on the character (in order, with their times and fields),
-- the same icon, fade, icon text, name, description and tint, the same save (compared as JSON
-- objects) restored to the same fields, the same sprite, hero and log calls in order, and, where a
-- case seeds the generator, the same next number, which shows the same random draws were made.
--
-- The characters mirror the oracle's: TestChar, and TestHero over a stand-in for Hero under its
-- real name (the hero package is ported in parallel) with what the original Hero does for the
-- calls the buffs make (add, remove, isAlive, next, isStarving, STR with no rings or talents);
-- like the oracle's TestHero it takes talents from a table and records damage, interrupt and
-- updateHT. BuffIndicator's, HeroIcon's, FloatingText's and CharSprite's constants and
-- AntiMagic.RESISTS (as far as its classes are ported) are taken from the fixture, as the
-- interface, effects and glyph packages are not ported yet. Dungeon.observe and Dungeon.fail are
-- recorded instead of run (field of view and rankings belong to other packages); the oracle runs
-- the original's, which change nothing the cases compare.
--
-- The mobs the buffs look at mirror the oracle's TestMob (a Mob there, a TestChar here: Mob is
-- ported with the mobs package) with the fields and methods the buffs read. For the original's
-- Ghoul, RipperDemon, YogDzewa.Larva and Wraith, which MonkEnergy.gainEnergy tells apart, this spec
-- puts TestMob subclasses where J.opt finds those classes, for as long as it runs. ActionIndicator is
-- the real class (#97) with no indicator on screen, so a case can read which action is offered.
--
-- Not reached headless, in the oracle or here: Poison's splash on a character with a sprite,
-- Momentum's, Preparation's and the monk abilities' actions (they need a scene and the hero's
-- sprite), SuperNovaTracker's blast and halo,
-- PrismaticGuard's search for the closest enemy (what it finds only decides whether and where a
-- PrismaticImage is summoned, which needs a scene in the original and is not ported here),
-- and gainEnergy with RingOfForce's BrawlersStance on (rings are not ported).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
-- the armor abilities Char, Mob and Hero reach through J.opt, loaded before any fake below goes in,
-- so their superclasses and static tables are the real classes, not the fakes
for _, n in { "PowerOfMany", "Challenge", "Feint", "ElementalStrike", "AscendedForm", "NaturesPower", "SpiritHawk" } do
	local _ = J[n]
end
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

-- every class this spec makes, forgotten after it: the Hero stand-in carries the real name
local made: { any } = {}
local function newClass(full: string, super: any?): any
	local cls = Class.new(full, super)
	table.insert(made, cls)
	return cls
end

local P = "com.shatteredpixel.shatteredpixeldungeon."

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- ---------------- the fixture ----------------

local consts: any = nil
local cases: { any } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/buffs2.txt"), "[^\r\n]+") do
	local c = serde.decode("json", line)
	if c.kind == "consts" then
		consts = c
	else
		table.insert(cases, c)
	end
end

-- ---------------- the log ----------------

local LOG: { string } = {}
local function log(s: string)
	table.insert(LOG, s)
end

local function simpleName(o: any): string
	if o == nil then
		return "null"
	end
	if J.isStandIn(o) then
		-- a class not ported yet: the last part of its name
		return string.match(o.__name, "([^%$%.]+)$")
	end
	if rawget(o, "__fullName") ~= nil then
		return o.__name
	end
	local c = Class.of(o)
	return if c then c.__name else tostring(o)
end

-- ---------------- stand-ins for classes of other packages ----------------

local Actor = J.Actor
local Buff = J.Buff
local Char = J.Char
local Random = J.Random
local JArray = J.JArray
local Alignment = Char.Alignment

local fakes: { [string]: any } = {}

local BuffIndicator = table.clone(consts.BuffIndicator)
BuffIndicator.refreshHero = function() end
fakes.BuffIndicator = BuffIndicator
fakes.HeroIcon = consts.HeroIcon
fakes.FloatingText = consts.FloatingText
local CharSprite = table.clone(consts.CharSprite)
-- CharSprite.State's constants, as their names
CharSprite.State = setmetatable({}, {
	__index = function(_, k)
		return k
	end,
})
fakes.CharSprite = CharSprite
do
	local resists = Class.make(J.HashSet)
	for _, n in consts.antiMagic do
		if J.has(n) then
			resists:add(J[n])
		end
	end
	fakes.AntiMagic = { RESISTS = resists }
end

-- ActionIndicator is the real class (#97), with no indicator on screen
local ActionIndicator = J.ActionIndicator

-- the items the cases equip
local Armor = J.Armor
local WornShortsword = J.WornShortsword
local ThrowingStone = J.ThrowingStone

-- a talent's name, whether Talent is ported or a stand-in
local function talentName(t: any): string
	return if J.isStandIn(t) then t.__name else t:name()
end

-- Belongings with an empty backpack, and an armor and a weapon when a case equips them; armor()
-- and weapon() as Belongings.java has them (the fields are `_armor` and `_weapon`, as Bones reads
-- them)
local function belongings(): any
	local b: any = { lost = false, _armor = nil, _weapon = nil }
	function b:armor(): any
		if not self.lost or (self._armor ~= nil and self._armor:keptThroughLostInventory()) then
			return self._armor
		end
		return nil
	end
	function b:weapon(): any
		if not self.lost or (self._weapon ~= nil and self._weapon:keptThroughLostInventory()) then
			return self._weapon
		end
		return nil
	end
	function b:secondWep(): any
		return nil
	end
	function b:contains(_item: any): boolean
		return false
	end
	function b:getItem(_cls: any): any
		return nil
	end
	function b:lostInventory(v: boolean?): boolean?
		if v == nil then
			return self.lost
		end
		self.lost = v
		return nil
	end
	return b
end

-- Hero, as far as the buffs use it: the original's Hero.java for a hero with no items
local Hero = newClass(P .. "actors.hero.Hero", Char)
fakes.Hero = Hero
Hero.Doom = Class.interface(P .. "actors.hero.Hero$Doom")
table.insert(made, Hero.Doom)
function Hero:init()
	Char.init(self)
	self._actPriority = Actor.HERO_PRIO
	self.alignment = Alignment.ALLY
	self.heroClass = J.opt("HeroClass").ROGUE
	self.subClass = J.opt("HeroSubClass").NONE
	self.lvl = 1
	self.resting = false
	self.HP, self.HT = 20, 20
	self._STR = 10
	self.belongings = belongings()
	self.mindVisionEnemies = Class.make(J.ArrayList)
end
function Hero:STR(): number
	return self._STR
end
function Hero:hasTalent(t: any): boolean
	return self:pointsInTalent(t) > 0
end
function Hero:pointsInTalent(_t: any): number
	return 0
end
function Hero:visibleEnemies(): number
	return 0
end
function Hero:isStarving(): boolean
	return Buff.affect(self, J.Hunger):isStarving()
end
function Hero:isAlive(): boolean
	if self.HP <= 0 then
		return false -- no Berserk
	end
	return Char.isAlive(self)
end
function Hero:next()
	if self:isAlive() then
		Actor.next(self)
	end
end
function Hero:add(buff: any): boolean
	if
		buff.type == Buff.buffType.NEGATIVE
		and (self:buff(J.opt("TimekeepersHourglass$timeStasis")) ~= nil or self:buff(J.TimeStasis) ~= nil)
	then
		return false
	end
	local added = Char.add(self, buff)
	if self.sprite ~= nil and added then
		local msg = buff:heroMessage()
		if msg ~= nil then
			J.GLog.w(msg)
		end
		if Class.isA(buff, J.Paralysis) or Class.isA(buff, J.Vertigo) then
			self:interrupt()
		end
	end
	return added
end
function Hero:remove(x: any): boolean?
	return Char.remove(self, x)
end
function Hero:interrupt() end
function Hero:updateHT(_boostHP: boolean) end

-- the oracle's characters
local TestHero = newClass("BuffsOracle$TestHero", Hero)
function TestHero:init()
	Hero.init(self)
	self.points = {}
end
function TestHero:pointsInTalent(t: any): number
	return self.points[talentName(t)] or 0
end
function TestHero:damage(dmg: number, src: any)
	log(string.format("H damage %d %s", dmg, simpleName(src)))
	self.HP -= dmg
end
function TestHero:interrupt()
	log("H interrupt")
end
function TestHero:updateHT(boostHP: boolean)
	log("H updateHT " .. tostring(boostHP))
end

local TestChar = newClass("BuffsOracle$TestChar", Char)
function TestChar:init(tag: string)
	Char.init(self)
	self.tag = tag
	self.dmgMin, self.dmgMax = 1, 4
	self.alignment = Alignment.ENEMY
	self.HP, self.HT = 20, 20
end
function TestChar:name(): string
	return self.tag
end
function TestChar:damageRoll(): number
	return Random.NormalIntRange(self.dmgMin, self.dmgMax)
end
function TestChar:prop(p: any)
	self._properties:add(p)
end
function TestChar:pass(time: number)
	self:spend(time)
end

-- the oracle's TestMob: its swarm alert range is set by the cases
local TestMob = newClass("BuffsOracle$TestMob", TestChar)
function TestMob:init(tag: string)
	TestChar.init(self, tag)
	self.alert = 0
end
function TestMob:swarmAlertRange(): number
	return self.alert
end

-- the original's mobs that give a monk half energy, as far as gainEnergy sees them: TestMobs of
-- their own classes with the original's properties, found by J.opt under the original's names
-- while this spec runs
local function halfMob(name: string, props: { string }): any
	local cls = newClass("BuffsSpec$" .. name, TestMob)
	function cls:init(tag: string)
		TestMob.init(self, tag)
		for _, p in props do
			self:prop(Char.Property.valueOf(p))
		end
	end
	return cls
end
local MOBS = {
	Test = TestMob,
	Ghoul = halfMob("Ghoul", { "UNDEAD" }),
	RipperDemon = halfMob("RipperDemon", { "DEMONIC", "UNDEAD" }),
	Larva = halfMob("Larva", { "DEMONIC", "BOSS_MINION" }),
	Wraith = halfMob("Wraith", { "UNDEAD", "INORGANIC" }),
}
fakes.Ghoul = MOBS.Ghoul
fakes.RipperDemon = MOBS.RipperDemon
fakes.YogDzewa = { Larva = MOBS.Larva }
fakes.Wraith = MOBS.Wraith

local function sprite(tag: string): any
	local s: any = { tag = tag, visible = true, alive = true }
	function s:showStatus(color: number, text: string, ...: any)
		self:showStatusWithIcon(color, text, consts.FloatingText.NO_ICON, ...)
	end
	function s:showStatusWithIcon(color: number, text: string, icon: number, ...: any)
		if select("#", ...) > 0 then
			text = J.Messages.format(text, ...)
		end
		log(string.format("%s status %x %d %s", self.tag, color, icon, text))
	end
	function s:die()
		log(self.tag .. " die")
	end
	function s:bloodBurstA(_from: any, damage: number)
		log(string.format("%s blood %d", self.tag, damage))
	end
	function s:flash()
		log(self.tag .. " flash")
	end
	function s:add(state: string)
		log(self.tag .. " add " .. state)
	end
	function s:remove(state: string)
		log(self.tag .. " remove " .. state)
	end
	function s:aura(color: number, nRays: number)
		log(string.format("%s aura %x %d", self.tag, color, nRays))
	end
	function s:clearAura()
		log(self.tag .. " clearAura")
	end
	function s:idle()
		log(self.tag .. " idle")
	end
	function s:center(): any
		return {}
	end
	return s
end

-- the oracle's 7x7 level: walls around, empty floor inside, its flag maps as buildFlagMaps makes them
local W, H = consts.width, consts.height
local N = W * H
local function makeLevel(): any
	local Terrain = J.Terrain
	local l: any = {
		map = JArray.new(N, 0),
		passable = JArray.new(N, false),
		solid = JArray.new(N, false),
		losBlocking = JArray.new(N, false),
		avoid = JArray.new(N, false),
		water = JArray.new(N, false),
		heroFOV = JArray.new(N, false),
		mobs = Class.make(J.HashSet),
		-- as the oracle's level: ToxicImbue seeds its gas there (GameScene.add(Blob.seed(...)))
		blobs = Class.make(J.HashMap),
		locked = false,
		viewDistance = 8,
	}
	for i = 0, N - 1 do
		local x, y = i % W, i // W
		local wall = x == 0 or y == 0 or x == W - 1 or y == H - 1
		l.map[i] = if wall then Terrain.WALL else Terrain.EMPTY
		l.passable[i] = not wall
		l.solid[i] = wall
		l.losBlocking[i] = wall
	end
	function l:length(): number
		return N
	end
	function l:width(): number
		return W
	end
	function l:distance(a: number, b: number): number
		return math.max(math.abs(a % W - b % W), math.abs(a // W - b // W))
	end
	function l:adjacent(a: number, b: number): boolean
		return self:distance(a, b) == 1
	end
	function l:occupyCell(ch: any)
		log(string.format("occupy %s %d", if ch == J.Dungeon.hero then "H" else ch.tag, ch.pos))
	end
	return l
end

-- ---------------- the world ----------------

local Dungeon = J.Dungeon
local MonkAbility = J.MonkEnergy.MonkAbility

local NESTED = {
	ParalysisResist = J.Paralysis.ParalysisResist,
	NovaBombImmune = J.SuperNovaTracker.NovaBombImmune,
	UnarmedAbilityTracker = MonkAbility.UnarmedAbilityTracker,
	FlurryEmpowerTracker = MonkAbility.FlurryEmpowerTracker,
	FlurryCooldownTracker = MonkAbility.FlurryCooldownTracker,
	FocusBuff = MonkAbility.Focus.FocusBuff,
	MeditateResistance = MonkAbility.Meditate.MeditateResistance,
}
local function classOf(name: string): any
	return NESTED[name] or J[name]
end

-- Java field names the port renames (docs/PORTING.md section 3)
local RENAMED = { cooldown = "_cooldown" }

local level: any, hero: any, target: any, target2: any, cur: any, mob: any
local items: { [string]: any } = {}
local seeded = false

local function makeChar(tag: string, pos: number): any
	local c = Class.make(TestChar, tag)
	c.pos = pos
	c.sprite = sprite(tag)
	return c
end

local function reset()
	Actor.clear()
	Actor.resetNextID()
	level = makeLevel()
	Dungeon.level = level
	Dungeon.depth = 1
	Dungeon.branch = 0
	Dungeon.challenges = 0
	hero = Class.make(TestHero)
	hero.heroClass = J.opt("HeroClass").WARRIOR
	hero.pos = 24
	hero.sprite = sprite("H")
	Dungeon.hero = hero
	target, target2, cur, mob = nil, nil, nil, nil
	ActionIndicator.action = nil
	table.clear(items)
	seeded = false
	table.clear(LOG)
end

local function ability(name: string): any
	for i = 0, MonkAbility.abilities.length - 1 do
		local a = MonkAbility.abilities[i]
		if Class.of(a).__name == name then
			return a
		end
	end
	error("no ability " .. name)
end

local function arg(s: string): any
	if s == "null" then
		return nil
	elseif s == "true" then
		return true
	elseif s == "false" then
		return false
	end
	local n = tonumber(s)
	if n ~= nil then
		-- the oracle parses a number with a point as a float
		return if string.find(s, ".", 1, true) then f32(n) else n
	end
	if s == "T" then
		return target
	elseif s == "T2" then
		return target2
	elseif s == "H" then
		return hero
	elseif string.sub(s, 1, 3) == "ab:" then
		return ability(string.sub(s, 4))
	end
	return classOf(s) or error("no argument " .. s)
end

-- the buff's fields as they are now, by their Java names
local function fields(b: any): any
	local snapshot = table.clone(b)
	return setmetatable({}, {
		__index = function(_, k)
			return snapshot[RENAMED[k] or k]
		end,
	})
end

local function state(ch: any): any
	local buffs = {}
	for _, b in ch:buffs() do
		table.insert(buffs, { simpleName(b), b:cooldown(), fields(b) })
	end
	local isHero = Class.isA(ch, Hero)
	return {
		hp = ch.HP,
		ht = ch.HT,
		para = ch.paralysed,
		invis = ch.invisible,
		rooted = ch.rooted,
		flying = ch.flying,
		view = ch.viewDistance,
		alive = ch:isAlive(),
		rest = isHero and ch.resting,
		lost = isHero and ch.belongings:lostInventory(),
		buffs = buffs,
	}
end

local function base(b: any): any
	return { type = b.type:name(), announced = b.announced, revive = b.revivePersists, prio = b._actPriority }
end

local function info(b: any): any
	local img = Class.make(J.Image)
	b:tintIcon(img)
	return {
		icon = b:icon(),
		fade = b:iconFadePercent(),
		text = b:iconTextDisplay(),
		name = b:name(),
		desc = b:desc(),
		hero = b:heroMessage() or "null",
		tint = { img.rm, img.gm, img.bm, img.am, img.ra, img.ga, img.ba, img.aa },
		base = base(b),
	}
end

-- a collection as the oracle prints it: its elements' simple names, sorted
local function names(c: any): { string }
	local out = {}
	for _, x in c do
		table.insert(out, simpleName(x))
	end
	table.sort(out)
	return out
end

local function isCollection(v: any): boolean
	return type(v) == "table" and (Class.isA(v, J.HashSet) or Class.isA(v, J.ArrayList))
end

-- ---------------- saves ----------------

-- a JSON value as canonical text: keys sorted, numbers as the shortest float or whole digits, and
-- MissileWeapon's set ids left out (each thrown weapon draws one from an unseeded generator)
local function canon(v: any): string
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
	elseif J.Long.isBox(v) then
		return J.Long.toString(J.Long.unbox(v))
	elseif getmetatable(v) == Json.Array then
		local out = {}
		for i = 0, v:length() - 1 do
			out[i + 1] = canon(v:opt(i))
		end
		return "[" .. table.concat(out, ",") .. "]"
	elseif getmetatable(v) == Json.Object then
		local keys = {}
		for _, k in v:keys() do
			if k ~= "set_id" then
				table.insert(keys, k)
			end
		end
		table.sort(keys)
		local out = {}
		for _, k in keys do
			table.insert(out, string.format("%q", k) .. ":" .. canon(v:opt(k)))
		end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return tostring(v)
end

local function canonText(text: string): string
	return canon(J.Json.decode(text))
end

-- ---------------- comparing ----------------

-- whether the oracle's value `want` (decoded JSON) and the port's `got` are the same; floats come
-- as "f:" and Float.toString and compare as floats
local function same(want: any, got: any, path: string): (boolean, string?)
	if want == nil or want == "null" then
		if got == nil or got == "null" then
			return true
		end
		return false, path .. ": want null, got " .. tostring(got)
	end
	local tw = type(want)
	if tw == "string" and string.sub(want, 1, 2) == "f:" then
		local s = string.sub(want, 3)
		local w = if s == "Infinity"
			then math.huge
			elseif s == "-Infinity" then -math.huge
			elseif s == "NaN" then 0 / 0
			else tonumber(s)
		if type(got) ~= "number" then
			return false, path .. ": want " .. s .. ", got " .. tostring(got)
		end
		local a, b = f32(w :: number), f32(got)
		if a == b or (a ~= a and b ~= b) then
			return true
		end
		return false, string.format("%s: want %s, got %s", path, s, Jm.fstr(got))
	elseif tw == "string" then
		local g = got
		if type(got) == "table" then
			local mt = getmetatable(got)
			g = if type(mt) == "table" and rawget(mt, "__isEnum") then got:name() else simpleName(got)
		end
		if g == want then
			return true
		end
		return false, string.format("%s: want %q, got %s", path, want, tostring(g))
	elseif tw == "number" or tw == "boolean" then
		if got == want then
			return true
		end
		return false, string.format("%s: want %s, got %s", path, tostring(want), tostring(got))
	elseif
		tw == "table" and #want > 0 or (tw == "table" and next(want) == nil and type(got) == "table" and #got == 0)
	then
		local list = if isCollection(got) then names(got) else got
		if type(list) ~= "table" then
			return false, path .. ": want a list, got " .. tostring(got)
		end
		if #list ~= #want then
			return false, string.format("%s: want %d entries, got %d", path, #want, #list)
		end
		for i = 1, #want do
			local ok, err = same(want[i], list[i], path .. "[" .. i .. "]")
			if not ok then
				return false, err
			end
		end
		return true
	elseif tw == "table" then
		if type(got) ~= "table" then
			return false, path .. ": want an object, got " .. tostring(got)
		end
		for k, v in want do
			local ok, err = same(v, got[k], path .. "." .. k)
			if not ok then
				return false, err
			end
		end
		return true
	end
	return false, path .. ": cannot compare " .. tw
end

-- ---------------- the steps ----------------

local function affect(how: string, name: string, dur: string?): any
	local c = classOf(name)
	local d = if dur then f32(tonumber(dur) :: number) else nil
	if how == "append" then
		return Buff.append(target, c, d)
	elseif how == "prolong" then
		return Buff.prolong(target, c, d :: number)
	end
	return Buff.affect(target, c, d)
end

local function call(self: any, holder: any, method: string, args: { string }): any
	local f = holder[method]
	if f == nil then
		error("no method " .. method)
	end
	local vals = {}
	for i, a in args do
		vals[i] = arg(a)
	end
	if self ~= nil then
		return (f(self, table.unpack(vals, 1, #args)))
	end
	return (f(table.unpack(vals, 1, #args)))
end

-- a call's result as the oracle prints it
local function result(v: any): any
	if isCollection(v) then
		return names(v)
	end
	return v
end

local function bundle(): any
	local b = Class.make(J.Bundle)
	cur:storeInBundle(b)
	local r = Class.make(Class.of(cur))
	r:restoreFromBundle(b)
	local again = Class.make(J.Bundle)
	r:storeInBundle(again)
	return { json = b:toString(), restored = r, again = again:toString() }
end

local function step(line: string): any
	local t = string.split(line, " ")
	local op = t[1]
	if op == "on" then
		target = if t[2] == "hero" then hero else makeChar("A", 16)
	elseif op == "char2" then
		target2 = makeChar("B", 17)
		Actor.add(target2)
	elseif op == "nosprite" then
		target.sprite = nil
	elseif op == "ally" then
		target.alignment = Alignment.ALLY
	elseif op == "hp" then
		target.HP = tonumber(t[2])
	elseif op == "ht" then
		target.HT = tonumber(t[2])
	elseif op == "hp2" then
		target2.HP = tonumber(t[2])
	elseif op == "prop2" then
		target2:prop(Char.Property.valueOf(t[2]))
	elseif op == "inv" then
		target.invisible = tonumber(t[2])
	elseif op == "fly" then
		target.flying = true
	elseif op == "pos" then
		target.pos = tonumber(t[2])
	elseif op == "lvl" then
		hero.lvl = tonumber(t[2])
	elseif op == "talent" then
		hero.points[t[2]] = tonumber(t[3])
	elseif op == "class" then
		hero.heroClass = J.opt("HeroClass")[t[2]]
	elseif op == "subclass" then
		hero.subClass = J.opt("HeroSubClass")[t[2]]
	elseif op == "depth" then
		Dungeon.depth = tonumber(t[2])
	elseif op == "challenge" then
		Dungeon.challenges = tonumber(t[2])
	elseif op == "water" then
		level.water[tonumber(t[2])] = true
	elseif op == "fov" then
		level.heroFOV[tonumber(t[2])] = true
	elseif op == "locked" then
		level.locked = true
	elseif op == "unlocked" then
		level.locked = false
	elseif op == "levelview" then
		level.viewDistance = tonumber(t[2])
	elseif op == "seed" then
		Random.pushGenerator(tonumber(t[2]))
		seeded = true
	elseif op == "affect" or op == "append" or op == "prolong" then
		cur = affect(op, t[2], t[3])
		return simpleName(cur)
	elseif op == "other" then
		return simpleName(affect("affect", t[2], t[3]))
	elseif op == "cur" then
		cur = target:buff(classOf(t[2]))
		return cur ~= nil
	elseif op == "make" then
		cur = Class.make(classOf(t[2]))
	elseif op == "attach" then
		return cur:attachTo(target)
	elseif op == "call" then
		return result(call(cur, cur, t[2], table.move(t, 3, #t, 1, {})))
	elseif op == "static" then
		return result(call(nil, classOf(t[2]), t[3], table.move(t, 4, #t, 1, {})))
	elseif op == "set" then
		cur[RENAMED[t[2]] or t[2]] = arg(t[3])
	elseif op == "act" then
		local out = {}
		for _ = 1, tonumber(t[2]) :: number do
			local r = cur:act()
			table.insert(out, { r, state(target) })
		end
		return out
	elseif op == "state" then
		return state(target)
	elseif op == "state2" then
		return state(target2)
	elseif op == "fields" then
		return fields(cur)
	elseif op == "base" then
		return base(cur)
	elseif op == "info" then
		return info(cur)
	elseif op == "bundle" then
		return bundle()
	elseif op == "detach" then
		cur:detach()
		return state(target)
	elseif op == "immune" then
		return target:isImmune(classOf(t[2]))
	elseif op == "resist" then
		return target:resist(classOf(t[2]))
	elseif op == "immunities" then
		return names(cur:immunities())
	elseif op == "linkboth" then
		local d = f32(tonumber(t[2]) :: number)
		local a = Buff.affect(target, J.LifeLink, d)
		a.object = target2:id()
		local b = Buff.affect(target2, J.LifeLink, d)
		b.object = target:id()
		cur = a
	elseif op == "item" then
		local i = Class.make(classOf(t[3]))
		i:quantity(tonumber(t[4]))
		items[t[2]] = i
	elseif op == "split" then
		items[t[2]] = items[t[3]]:split(tonumber(t[4]))
	elseif op == "stick" then
		cur:stick(items[t[2]])
	elseif op == "items" then
		local out = {}
		for _, i in cur:getStuckItems() do
			table.insert(out, { simpleName(i), i:quantity() })
		end
		return out
	elseif op == "grab" then
		local i = cur:grabOne()
		return { simpleName(i), i:quantity() }
	elseif op == "ability" then
		local a = ability(t[2])
		return { a:name(), a:desc(), a:energyCost(), a:usable(cur), a:targetingPrompt() or "null" }
	elseif op == "mob" then
		-- a mob on the level's list, as every mob in play is
		mob = Class.make(MOBS[t[2]] or error("no mob " .. t[2]), "M")
		mob.pos = tonumber(t[3])
		level.mobs:add(mob)
	elseif op == "mobprop" then
		mob:prop(Char.Property.valueOf(t[2]))
	elseif op == "mobalign" then
		mob.alignment = Alignment.valueOf(t[2])
	elseif op == "mobpos" then
		mob.pos = tonumber(t[2])
	elseif op == "mobalert" then
		mob.alert = tonumber(t[2])
	elseif op == "mobspend" then
		mob:pass(f32(tonumber(t[2]) :: number))
	elseif op == "charpass" then
		target:pass(f32(tonumber(t[2]) :: number))
	elseif op == "charfov" then
		if target.fieldOfView == nil or target.fieldOfView.length ~= level:length() then
			target.fieldOfView = JArray.new(level:length(), false)
		end
		target.fieldOfView[tonumber(t[2])] = true
	elseif op == "nofov" then
		target.fieldOfView = nil
	elseif op == "armor" then
		hero.belongings._armor = Class.make(Armor, tonumber(t[2]))
	elseif op == "weapon" then
		if t[2] == "stone" then
			hero.belongings._weapon = Class.make(ThrowingStone)
		else
			local w = Class.make(WornShortsword)
			w.tier = tonumber(t[2])
			hero.belongings._weapon = w
		end
	elseif op == "gain" then
		cur:gainEnergy(mob)
		return fields(cur)
	elseif op == "action" then
		return simpleName(ActionIndicator.action)
	else
		error("no step " .. line)
	end
	return nil
end

-- compares a step's output, the bundle step's saves as JSON objects and both restores
local function compareStep(want: any, got: any, where: string)
	local op = string.split(want.step, " ")[1]
	if op == "bundle" then
		local w = want.out
		check(
			canonText(got.json) == canonText(w.json),
			where .. ": the save\n  want " .. w.json .. "\n  got  " .. got.json
		)
		check(
			canonText(got.again) == canonText(w.again),
			where .. ": the save of the restored buff\n  want " .. w.again
		)
		local ok, err = same(w.restored, fields(got.restored), where .. " restored")
		check(ok, err :: string)
		-- and the original's save, read by the port
		local r = Class.make(Class.of(cur))
		r:restoreFromBundle(J.Bundle.read(w.json))
		ok, err = same(w.restored, fields(r), where .. " restored from the original's save")
		check(ok, err :: string)
		return
	end
	local ok, err = same(want.out, got, where)
	check(ok, err :: string)
end

local function faking(fn: () -> ())
	local saved = {}
	for name, f in fakes do
		saved[name] = rawget(J, name)
		rawset(J, name, f)
	end
	local observe, fail = Dungeon.observe, Dungeon.fail
	-- recorded, not run: field of view and rankings belong to other packages
	Dungeon.observe = function() end
	Dungeon.fail = function(cause: any)
		log("fail " .. simpleName(cause))
	end
	local listener = function(text: string): boolean
		log("glog " .. text)
		return false
	end
	J.GLog.update:add(listener)
	J.SPDSettings.intro(false)
	local Game = J.Game
	local game = Game.instance
	if game == nil then
		-- no scene is up, as in the oracle
		Game.instance = {}
	end
	J.PathFinder.setMapSize(W, H)
	local ok, err = xpcall(fn, debug.traceback)
	J.GLog.update:remove(listener)
	Game.instance = game
	Dungeon.observe, Dungeon.fail = observe, fail
	for name in fakes do
		rawset(J, name, saved[name])
	end
	if not ok then
		error(err, 0)
	end
end

local function runCase(c: any)
	reset()
	for i, s in c.steps do
		table.clear(LOG)
		local where = string.format("%s, step %d (%s)", c.name, i, s.step)
		local got = step(s.step)
		compareStep(s, got, where)
		local ok, err = same(s.log, LOG, where .. " log")
		if not ok then
			error(err .. "\n  want " .. table.concat(s.log, " | ") .. "\n  got  " .. table.concat(LOG, " | "), 0)
		end
	end
	if seeded then
		local n = Random.Int(1000000)
		Random.popGenerator()
		check(n == c.next, string.format("%s: next number %d, want %d", c.name, n, c.next))
	else
		check(c.next == nil, c.name .. ": the oracle seeded the generator")
	end
end

-- ---------------- the specs ----------------

local tests = {}

local GROUPS = {
	{ "made", "every class as it is made" },
	{ "lifecycle", "the timed buffs through affect, prolong, a save and detach" },
}

local function groupOf(name: string): string
	for _, g in GROUPS do
		if string.find(name, g[1], 1, true) then
			return g[2]
		end
	end
	return name
end

local grouped: { [string]: { any } } = {}
for _, c in cases do
	local g = groupOf(c.name)
	grouped[g] = grouped[g] or {}
	table.insert(grouped[g], c)
end

for g, list in grouped do
	tests[g] = function()
		faking(function()
			for _, c in list do
				runCase(c)
			end
		end)
	end
end

tests["every class is found by its Java name, as saves find it"] = function()
	local count = 0
	for _, c in cases do
		local name = string.match(c.name, "^(%S+) made$")
		if name then
			local cls = classOf(name)
			check(Class.byName(cls.__fullName) == cls, name .. " by its Java name")
			count += 1
		end
	end
	check(count >= 51, "every class has a case: " .. count)
end

tests.__cleanup = function()
	for _, cls in made do
		Class.forget(cls)
	end
end

return tests
