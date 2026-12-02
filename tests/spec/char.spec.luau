-- Char against the original: every case in tests/fixtures/char.txt, printed by
-- tools/oracle/CharOracle.java from the original built headless (bash tools/oracle/run-char.sh), is
-- replayed on the port with the same seed, stats and buffs, and must give the same results, HP,
-- buffs (in order, with their times and ids), sprite and log calls (in order), and the same next
-- number from the generator, which shows the same random draws were made.
--
-- The classes Char works with that are not ported yet are faked with the original's names and,
-- where Char's results depend on them, the original's code for the cases the oracle runs: the
-- buffs (types, announcement, immunities, attachTo/detach/recover/speedFactor), Barkskin, the
-- Warrior's shield and ShieldBuff, and AntiMagic's set. FloatingText is the ported class: its hit and
-- miss reason icons (the reasons' sort and unwinding) are checked through the icon every hit case
-- shows, against the icon the original's hit() left.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

-- every class this spec makes, forgotten after it (tests/run.luau's __cleanup): several carry the
-- original's names, and the specs after this one must find the real classes
local made: { any } = {}
local function newClass(full: string, super: any?): any
	local cls = Class.new(full, super)
	table.insert(made, cls)
	return cls
end
local JArray = J.JArray
local Jm = J.Jm
local f32 = Jm.f32

-- Messages' static initializer reads the language from SPDSettings, which another package owns:
-- English while it loads, then J as it was (as messages.spec does)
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

local Actor = J.Actor
local Buff = J.Buff
local FlavourBuff = J.FlavourBuff
local Char = J.Char
local Random = J.Random
local Alignment = Char.Alignment
local Property = Char.Property

local P = "com.shatteredpixel.shatteredpixeldungeon."
local CORROSION = "spd/actors/buffs/Corrosion"

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- ---------------- the fixture ----------------

local cases: { [string]: { any } } = {}
local levelCase: any = nil
for line in string.gmatch(fs.readFile("tests/fixtures/char.txt"), "[^\r\n]+") do
	local c = serde.decode("json", line)
	if c.kind == "level" then
		levelCase = c
	else
		cases[c.kind] = cases[c.kind] or {}
		table.insert(cases[c.kind], c)
	end
end

-- ---------------- the log the sprites, the level and GLog write to ----------------

local LOG: { string } = {}
local function log(s: string)
	table.insert(LOG, s)
end

-- ---------------- fake classes, with the original's names ----------------

local fakes: { [string]: any } = {} -- J name -> fake
local byName: { [string]: any } = {} -- the oracle's names -> class

local function fake(simple: string, full: string, super: any?, init: ((any) -> ())?): any
	local cls = newClass(full, super)
	if init or super then
		cls.init = function(self)
			if super and super.init then
				super.init(self)
			end
			if init then
				init(self)
			end
		end
	end
	fakes[simple] = cls
	byName[simple] = cls
	return cls
end

local NEG, POS = Buff.buffType.NEGATIVE, Buff.buffType.POSITIVE

local function buff(simple: string, flavour: boolean, type: any?, announced: boolean, extra: ((any) -> ())?): any
	return fake(simple, P .. "actors.buffs." .. simple, if flavour then FlavourBuff else Buff, function(self)
		if type then
			self.type = type
		end
		self.announced = announced
		if extra then
			extra(self)
		end
	end)
end

buff("Bless", true, POS, true)
buff("Hex", true, NEG, true)
buff("Daze", true, NEG, true)
buff("Fury", false, POS, true)
buff("Weakness", true, NEG, true)
buff("Vulnerable", true, NEG, true)
buff("Invulnerability", true, POS, true, function(self)
	self._immunities:add(byName.Paralysis)
	self._immunities:add(byName.Frost)
end)
local Barkskin = buff("Barkskin", false, POS, false, function(self)
	self.level = 0
	self.interval = 1
end)
buff("Doom", false, NEG, true)
local Terror = buff("Terror", true, NEG, true, function(self)
	self.object = 0
	self.ignoreNextHit = false
end)
local Charm = buff("Charm", true, NEG, true, function(self)
	self.object = 0
	self.ignoreHeroAllies = false
	self.ignoreNextHit = false
end)
local Dread = buff("Dread", false, NEG, true, function(self)
	self.left = 20
	self.object = 0
	self._immunities:add(byName.Terror)
end)
local Frost = buff("Frost", true, NEG, true, function(self)
	-- can't chill what's frozen!
	self._immunities:add(byName.Chill)
end)
local MagicalSleep = buff("MagicalSleep", false, nil, false)
buff("Slow", true, NEG, true)
local Chill = buff("Chill", true, NEG, true)
buff("Speed", true, nil, false)
buff("Cripple", true, NEG, true)
buff("Haste", true, POS, false)
buff("Stamina", true, POS, false)
buff("Adrenaline", true, POS, true)
local Vertigo = buff("Vertigo", true, NEG, true)
buff("Poison", false, NEG, true)
buff("Burning", false, NEG, true)
buff("Bleeding", false, NEG, true)
local Corrosion = buff("Corrosion", false, NEG, true)
fakes.Corrosion = nil
fakes[CORROSION] = Corrosion
buff("Ooze", false, NEG, true)
local Hunger = buff("Hunger", false, nil, false)
buff("Paralysis", true, NEG, true)
buff("Sleep", true, nil, false)
buff("Amok", true, NEG, true)
buff("AllyBuff", false, nil, false)

-- the oracle's buff that grants a resistance
local ResistBuff = newClass("CharOracle$ResistBuff", Buff)
function ResistBuff:init()
	Buff.init(self)
	self._resistances:add(byName.Poison)
end
byName.ResistBuff = ResistBuff

function Barkskin:set(value: number, time: number)
	if self.level <= value then
		self.level = value
		self.interval = time
		self:spend(f32(f32(time - self:cooldown()) - 1))
	end
end

function Barkskin.currentLevel(ch: any): number
	local level = 0
	for _, b in ch:buffs(Barkskin) do
		level = math.max(level, b.level)
	end
	return level
end

function Terror:recover()
	if self.ignoreNextHit then
		self.ignoreNextHit = false
		return
	end
	self:spend(-5)
	if self:cooldown() <= 0 then
		self:detach()
	end
end

function Charm:recover(src: any)
	if self.ignoreHeroAllies and Class.isA(src, Char) then
		if src ~= J.Dungeon.hero and src.alignment == Alignment.ALLY then
			return
		end
	end
	if self.ignoreNextHit then
		self.ignoreNextHit = false
		return
	end
	self:spend(-5)
	if self:cooldown() <= 0 then
		self:detach()
	end
end

function Dread:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		Buff.detach(target, Terror)
		return true
	end
	return false
end

function Dread:recover()
	self.left -= 5
	if self.left <= 0 then
		self:detach()
	end
end

-- the hero and Thief branches of Frost.attachTo cannot apply to the test characters
function Frost:attachTo(target: any): boolean
	Buff.detach(target, byName.Burning)
	if FlavourBuff.attachTo(self, target) then
		target.paralysed += 1
		Buff.detach(target, Chill)
		return true
	end
	return false
end

function Frost:detach()
	FlavourBuff.detach(self)
	if self.target.paralysed > 0 then
		self.target.paralysed -= 1
	end
	if J.Dungeon.level.water[self.target.pos] then
		Buff.prolong(self.target, Chill, f32(10 / 2))
	end
end

function MagicalSleep:attachTo(target: any): boolean
	if not target:isImmune(byName.Sleep) and Buff.attachTo(self, target) then
		target.paralysed += 1
		if target.alignment == Alignment.ALLY then
			if target.HP == target.HT then
				self:detach()
				return true
			end
		end
		return true
	end
	return false
end

function MagicalSleep:detach()
	if self.target.paralysed > 0 then
		self.target.paralysed -= 1
	end
	Buff.detach(self)
end

function Chill:speedFactor(): number
	return math.max(0.5, f32(1 - f32(self:cooldown() * f32(0.1))))
end

-- ShieldBuff and the Warrior's shield
local ShieldBuff = fake("ShieldBuff", P .. "actors.buffs.ShieldBuff", Buff, function(self)
	self._shielding = 0
	self.shieldUsePriority = 0
	self.detachesAtZero = true
end)

function ShieldBuff:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		target.needsShieldUpdate = true
		return true
	end
	return false
end

function ShieldBuff:detach()
	self.target.needsShieldUpdate = true
	Buff.detach(self)
end

function ShieldBuff:shielding(): number
	return self._shielding
end

function ShieldBuff:incShield(amt: number)
	self._shielding += amt
	if self.target ~= nil then
		self.target.needsShieldUpdate = true
	end
end

function ShieldBuff:decShield(amt: number)
	self._shielding -= amt
	if self.target ~= nil then
		self.target.needsShieldUpdate = true
	end
end

function ShieldBuff:absorbDamage(dmg: number): number
	if self._shielding >= dmg then
		self._shielding -= dmg
		dmg = 0
	else
		dmg -= self._shielding
		self._shielding = 0
	end
	if self._shielding <= 0 and self.detachesAtZero then
		self:detach()
	end
	if self.target ~= nil then
		self.target.needsShieldUpdate = true
	end
	return dmg
end

-- the hero's PROVOKED_ANGER branch cannot apply to the test characters
function ShieldBuff.processDamage(target: any, damage: number, src: any): number
	if Class.isA(src, Hunger) then
		return damage
	end
	local list = Class.make(J.ArrayList, target:buffs(ShieldBuff))
	if not list:isEmpty() then
		list:sort(function(a, b)
			return b.shieldUsePriority - a.shieldUsePriority
		end)
		for _, b in list do
			if b:shielding() <= 0 then
				continue
			end
			damage = b:absorbDamage(damage)
			if damage == 0 then
				break
			end
		end
	end
	return damage
end

local WarriorShield = newClass(P .. "items.BrokenSeal$WarriorShield", ShieldBuff)
function WarriorShield:init()
	ShieldBuff.init(self)
	self.type = POS
	self.detachesAtZero = false
	self.shieldUsePriority = 2
	self.cooldown_ = 0
	self.turnsSinceEnemies = 0
	self.initialShield = 0
	-- maxShield needs the hero's armour: the oracle prints what it gives
	self.fixtureMax = 0
end
function WarriorShield:maxShield(): number
	return self.fixtureMax
end
function WarriorShield:activate()
	self:incShield(self:maxShield())
	self.cooldown_ = math.max(0, self.cooldown_ + 150)
	self.turnsSinceEnemies = 0
	self.initialShield = self:maxShield()
end
function WarriorShield:coolingDown(): boolean
	return self.cooldown_ > 0
end
function WarriorShield:reduceCooldown(percentage: number)
	self.cooldown_ -= Jm.round(f32(150 * percentage))
	self.cooldown_ = math.max(self.cooldown_, -150)
end
fakes.BrokenSeal = { WarriorShield = WarriorShield }

-- blobs, enchantments, items, a mob and Chasm, as damage sources and resistance classes
local Blob = fake("Blob", P .. "actors.blobs.Blob", Actor)
fake("ToxicGas", P .. "actors.blobs.ToxicGas", Blob)
fake("Electricity", P .. "actors.blobs.Electricity", Blob)
local Enchantment = newClass(P .. "items.weapon.Weapon$Enchantment")
fake("Grim", P .. "items.weapon.enchantments.Grim", Enchantment)
fake("Blazing", P .. "items.weapon.enchantments.Blazing", Enchantment)
fake("Shocking", P .. "items.weapon.enchantments.Shocking", Enchantment)
fake("WandOfFireblast", P .. "items.wands.WandOfFireblast")
fake("ScrollOfRetribution", P .. "items.scrolls.ScrollOfRetribution")
local FireElemental = newClass(P .. "actors.mobs.Elemental$FireElemental")
fakes.Elemental = { FireElemental = FireElemental }
byName.FireElemental = FireElemental
local Chasm = fake("Chasm", P .. "levels.features.Chasm")

byName.Buff = Buff
byName.FlavourBuff = FlavourBuff
byName.Actor = Actor
byName.Char = Char

-- AntiMagic.RESISTS, as far as these fakes go, and drRoll for a char with no glyph
local antiMagicResists = Class.make(J.HashSet)
for _, n in
	{
		"MagicalSleep",
		"Charm",
		"Weakness",
		"Vulnerable",
		"Hex",
		"ScrollOfRetribution",
		"WandOfFireblast",
		"Blazing",
		"Shocking",
		"Grim",
	}
do
	antiMagicResists:add(byName[n])
end
fakes.AntiMagic = {
	RESISTS = antiMagicResists,
	drRoll = function(_owner: any, level: number): number
		if level == -1 then
			return 0
		end
		error("AntiMagic.drRoll with a glyph is not in the cases")
	end,
}

-- ---------------- the test characters, sprites, level and hero ----------------

local TestChar = newClass("CharOracle$TestChar", Char)
function TestChar:init(tag: string)
	Char.init(self)
	self.tag = tag
	self.acu, self.def, self.dmgMin, self.dmgMax, self.drMin, self.drMax = 0, 0, 1, 1, 0, 0
	self.alignment = Alignment.ENEMY
	self.HT = 20
	self.HP = 20
end
function TestChar:name(): string
	return self.tag
end
function TestChar:attackSkill(_target: any): number
	return self.acu
end
function TestChar:defenseSkill(_enemy: any): number
	return self.def
end
function TestChar:damageRoll(): number
	return Random.NormalIntRange(self.dmgMin, self.dmgMax)
end
function TestChar:drRoll(): number
	local dr = Char.drRoll(self)
	return dr + Random.NormalIntRange(self.drMin, self.drMax)
end

local function sprite(tag: string): any
	local s: any = { tag = tag, visible = true, alive = true, parent = nil }
	function s:showStatus(color: number, text: string, ...: any)
		self:showStatusWithIcon(color, text, J.FloatingText.NO_ICON, ...)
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
	function s:move(from: number, to: number)
		log(string.format("%s move %d %d", self.tag, from, to))
	end
	function s:place(cell: number)
		log(string.format("%s place %d", self.tag, cell))
	end
	function s:turnTo(from: number, to: number)
		log(string.format("%s turn %d %d", self.tag, from, to))
	end
	-- Visual.isVisible: inside its camera's bounds, which a sprite at 0,0 of size 0 is for the
	-- oracle's camera at 0,0; with no camera it is not visible
	function s:isVisible(): boolean
		return self.camera ~= nil and self.visible
	end
	function s:center(): any
		return {}
	end
	return s
end

local function make(tag: string, pos: number): any
	local c = Class.make(TestChar, tag)
	c.pos = pos
	c.sprite = sprite(tag)
	return c
end

local W, H = levelCase.width, levelCase.height
local N = W * H
local level: any = {
	passable = JArray.new(N, false),
	avoid = JArray.new(N, false),
	openSpace = JArray.new(N, false),
	heroFOV = JArray.new(N, false),
	water = JArray.new(N, false),
	map = JArray.new(N, 0),
	heaps = {
		get = function(_self: any, _cell: number): any
			return nil
		end,
	},
}
for i = 0, N - 1 do
	level.passable[i] = string.sub(levelCase.passable, i + 1, i + 1) == "1"
	level.avoid[i] = string.sub(levelCase.avoid, i + 1, i + 1) == "1"
	level.openSpace[i] = string.sub(levelCase.openSpace, i + 1, i + 1) == "1"
end
function level:length(): number
	return N
end
function level:width(): number
	return W
end
function level:distance(a: number, b: number): number
	local ax, ay = a % W, a // W
	local bx, by = b % W, b // W
	return math.max(math.abs(ax - bx), math.abs(ay - by))
end
function level:adjacent(a: number, b: number): boolean
	return self:distance(a, b) == 1
end

-- the original Hero with no talents, buffs or items, as the oracle's Dungeon.hero is
local hero: any = {
	heroClass = "WARRIOR",
	subClass = "NONE",
	alignment = Alignment.ALLY,
	pos = levelCase.heroPos,
	lvl = 1,
	belongings = {
		armor = function(_self: any): any
			return nil
		end,
		attackingWeapon = function(_self: any): any
			return nil
		end,
		-- no item held (the trinket hooks ask for theirs)
		getItem = function(_self: any, _cls: any): any
			return nil
		end,
	},
}
function hero:hasTalent(_talent: any): boolean
	return false
end
function hero:pointsInTalent(_talent: any): number
	return 0
end
function hero:buff(_cls: any): any
	return nil
end
function hero:glyphLevel(_cls: any): number
	return -1
end

local Dungeon: any = { hero = hero, level = level }
fakes.Dungeon = Dungeon

local function tagOf(ch: any): string
	return if ch.tag then ch.tag else "?"
end
function level:occupyCell(ch: any)
	log(string.format("occupy %s %d", tagOf(ch), ch.pos))
end

-- ---------------- running cases ----------------

local function faking(fn: () -> ())
	local saved = {}
	for name, f in fakes do
		saved[name] = rawget(J, name)
		rawset(J, name, f)
	end
	local listener = function(text: string): boolean
		log("glog " .. text)
		return false
	end
	J.GLog.update:add(listener)
	J.PathFinder.setMapSize(W, H)
	local ok, err = pcall(fn)
	J.GLog.update:remove(listener)
	for name in fakes do
		rawset(J, name, saved[name])
	end
	if not ok then
		error(err, 0)
	end
end

local function reset(fov: { number }?)
	Actor.clear()
	Actor.resetNextID()
	for i = 0, N - 1 do
		level.heroFOV[i] = false
	end
	for _, cell in fov or {} do
		level.heroFOV[cell] = true
	end
	Dungeon.hero = hero
	table.clear(LOG)
end

local function classOf(name: string): any
	return byName[name] or error("no class " .. name)
end

-- Buff.affect(ch, cl, duration) for a FlavourBuff, Buff.affect(ch, cl) for any other buff
local function affect(ch: any, name: string, duration: number): any
	local cl = classOf(name)
	if Class.extends(cl, FlavourBuff) then
		return Buff.affect(ch, cl, duration)
	end
	return Buff.affect(ch, cl)
end

local function addBuffs(ch: any, names: { string }, duration: number)
	for _, n in names do
		affect(ch, n, duration)
	end
end

local function nextInt(): number
	local n = Random.Int(1000000)
	Random.popGenerator()
	return n
end

local function buffList(ch: any): { any }
	local out = {}
	for _, b in ch:buffs() do
		table.insert(out, { Class.simpleName(Class.of(b) :: any), f32(b:cooldown() + Actor.now()), b._id })
	end
	return out
end

local function show(v: any): string
	if type(v) == "table" then
		local parts = {}
		for _, x in v do
			table.insert(parts, show(x))
		end
		return "[" .. table.concat(parts, ", ") .. "]"
	end
	return tostring(v)
end

local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		if not same(a[i], b[i]) then
			return false
		end
	end
	return true
end

-- compares what the port gave with the oracle's fields of the same names
local function compare(c: any, i: number, got: { [string]: any })
	for key, value in got do
		local want = c[key]
		if not same(value, want) then
			error(
				string.format(
					"%s case %d (seed %s): %s is %s, the original gives %s",
					c.kind,
					i,
					tostring(c.seed),
					key,
					show(value),
					show(want)
				),
				2
			)
		end
	end
end

local function copy(list: { string }): { string }
	return table.clone(list)
end

local tests = {
	["hit() rolls as the original: accuracy, evasion, Bless, Hex, Daze, invisibility, infinities"] = function()
		faking(function()
			check(#cases.hit == 180, "the fixture has its hit cases")
			for i, c in cases.hit do
				reset()
				local a, d = make("A", 16), make("D", 17)
				a.acu = c.acu
				d.def = c.def
				a.invisible = c.inv
				d.paralysed = c.para
				addBuffs(a, c.ab, 10)
				addBuffs(d, c.db, 10)
				table.clear(LOG)

				Random.pushGenerator(c.seed)
				local res
				if c.form == "magic" then
					res = Char.hit(a, d, c.magic)
				else
					res = Char.hit(a, d, f32(c.acc), false)
				end
				-- the icon hit() leaves is shown by the next damage the defender takes
				d:damage(0, a)
				compare(c, i, { res = res, log = copy(LOG), next = nextInt() })
			end
		end)
	end,

	["attack() deals the original's damage: rolls, multipliers, armour, Vulnerable, death"] = function()
		faking(function()
			check(#cases.attack == 150, "the fixture has its attack cases")
			local deaths, misses = 0, 0
			for i, c in cases.attack do
				reset(if c.visible then { 16 } else {})
				local a, d = make("A", 16), make("D", 17)
				a.acu = c.acu
				a.dmgMin, a.dmgMax = c.dmg[1], c.dmg[2]
				if c.ally then
					a.alignment = Alignment.ALLY
				end
				d.def = c.def
				d.drMin, d.drMax = c.dr[1], c.dr[2]
				d.HP = c.hp
				if c.object then
					d._properties:add(Property.OBJECT)
				end
				Actor.add(a)
				Actor.add(d)
				addBuffs(a, c.ab, 10)
				addBuffs(d, c.db, 10)
				if c.bark > 0 then
					Buff.affect(d, Barkskin):set(c.bark, 10)
				end
				table.clear(LOG)

				Random.pushGenerator(c.seed)
				local res
				if c.oneArg then
					res = a:attack(d)
				else
					res = a:attack(d, f32(c.multi), f32(c.bonus), f32(c.acc))
				end
				compare(c, i, {
					res = res,
					hpAfter = d.HP,
					alive = d:isAlive(),
					inActor = Actor.chars():contains(d),
					buffs = buffList(d),
					log = copy(LOG),
					next = nextInt(),
				})
				if not c.alive then
					deaths += 1
				end
				if not c.res then
					misses += 1
				end
			end
			check(deaths > 5 and misses > 5, "the cases include deaths and misses")
		end)
	end,

	["damage() resists, is immune and recovers as the original"] = function()
		faking(function()
			check(#cases.damage == 208, "the fixture has its damage cases")
			for i, c in cases.damage do
				reset()
				local t, s = make("T", 17), make("S", 16)
				t.HP = c.hp
				for _, p in c.props do
					t._properties:add(Property.valueOf(p))
				end
				for _, r in c.resists do
					t.resistances:add(classOf(r))
				end
				for _, m in c.immunes do
					t.immunities:add(classOf(m))
				end
				Actor.add(t)
				addBuffs(t, c.buffs, f32(c.dur))
				table.clear(LOG)
				local source = if c.src == "char" then s else Class.make(classOf(c.src))

				Random.pushGenerator(c.seed)
				t:damage(c.dmg, source)
				compare(c, i, {
					hpAfter = t.HP,
					alive = t:isAlive(),
					buffsAfter = buffList(t),
					log = copy(LOG),
					next = nextInt(),
				})
			end
		end)
	end,

	["the Warrior's shield triggers where the original's does"] = function()
		faking(function()
			check(#cases.shield == 56, "the fixture has its shield cases")
			local triggered = 0
			for i, c in cases.shield do
				reset()
				-- the hero: Char.damage runs on it as the oracle runs it on a Hero
				local h = make("H", 24)
				h.alignment = Alignment.ALLY
				Dungeon.hero = h
				local ws = Buff.affect(h, WarriorShield)
				ws.fixtureMax = c.maxShield
				h.HT = c.ht
				h.HP = c.hp
				if c.pre == "cooling" then
					ws:activate()
					ws:decShield(ws:shielding())
				elseif c.pre == "negative" then
					ws:reduceCooldown(f32(1.5))
				elseif c.pre == "shielded" then
					ws:activate()
					ws:reduceCooldown(1)
				end
				check(h:shielding() == c.shieldBefore, "shield before, case " .. i)
				local s = make("S", 16)
				table.clear(LOG)
				local source = if c.src == "Hunger" then Class.make(Hunger) else s

				Random.pushGenerator(c.seed)
				h:damage(c.dmg, source)
				compare(c, i, {
					hpAfter = h.HP,
					shieldAfter = h:shielding(),
					cooling = ws:coolingDown(),
					log = copy(LOG),
					next = nextInt(),
				})
				if LOG[1] and string.find(LOG[1], "status ff00 19", 1, true) then
					triggered += 1
				end
			end
			check(triggered > 5 and triggered < #cases.shield, "some hits trigger the shield, some do not")
		end)
	end,

	["resist() halves once per matching class, isImmune() as the original"] = function()
		faking(function()
			check(#cases.resist == 48, "the fixture has its resist cases")
			local quarters = 0
			for i, c in cases.resist do
				reset()
				local t = make("T", 17)
				for _, p in c.props do
					t._properties:add(Property.valueOf(p))
				end
				for _, r in c.resists do
					t.resistances:add(classOf(r))
				end
				for _, m in c.immunes do
					t.immunities:add(classOf(m))
				end
				addBuffs(t, c.buffs, 5)
				compare(c, i, { buffsAfter = buffList(t) })
				local results = {}
				for _, r in c.results do
					local cls = classOf(r[1])
					local value = t:resist(cls)
					if value == 0.25 then
						quarters += 1
					end
					table.insert(results, { r[1], value, t:isImmune(cls) })
				end
				compare(c, i, { results = results })
			end
			check(quarters > 0, "two matching resistances make a quarter")
		end)
	end,

	["buffs attach, detach, save and restore in the original's order"] = function()
		faking(function()
			check(#cases.buffs == 2, "the fixture has its buff cases")
			for i, c in cases.buffs do
				reset()
				local ch = make("C", 10)
				ch.HP = 13
				ch.previousPos = 9
				if c.inActor then
					Actor.add(ch)
				end
				Buff.affect(ch, byName.Bless, 5)
				Buff.affect(ch, byName.Hex, 3)
				Buff.append(ch, byName.Bless, 2)
				Buff.affect(ch, byName.Bless, 4)
				Buff.prolong(ch, byName.Daze, 6)
				Buff.affect(ch, byName.Fury)
				ch:buff(byName.Hex):detach()
				Buff.affect(ch, byName.Hex, 7)
				Buff.detach(ch, byName.Daze)
				Buff.append(ch, byName.Doom)
				ch:remove(byName.Doom)
				Buff.affect(ch, byName.Weakness, f32(2.5))
				local order = buffList(ch)
				local exactFlavour = ch:buff(FlavourBuff) ~= nil
				local flavours = ch:buffs(FlavourBuff):size()
				local blesses = ch:buffs(byName.Bless):size()
				local all = ch:buffs(Buff):size()
				ch:spendConstant(f32(1.5))

				local b = Class.make(J.Bundle)
				ch:storeInBundle(b)
				local saved = {}
				for _, e in b:getBundleArray("buffs") do
					table.insert(saved, { e:getString("__className"), e:getFloat("time"), e:getInt("id") })
				end
				local log1 = copy(LOG)
				table.clear(LOG)

				local r = Class.make(TestChar, "R")
				r:restoreFromBundle(b)
				compare(c, i, {
					order = order,
					exactFlavour = exactFlavour,
					flavours = flavours,
					blesses = blesses,
					all = all,
					restored = buffList(r),
					restoredPos = r.pos,
					restoredPrev = r.previousPos,
					restoredHP = r.HP,
					restoredTime = r:cooldown(),
					restoredId = r:id(),
					log = log1,
					restoreLog = copy(LOG),
				})
				local want = c.saved
				check(
					b:getInt("pos") == want.pos
						and b:getInt("prev_pos") == want.prev_pos
						and b:getInt("HP") == want.HP
						and b:getInt("HT") == want.HT
						and b:getFloat("time") == want.time
						and b:getInt("id") == want.id,
					"the char's own fields are saved, case " .. i
				)
				check(
					same(saved, want.buffs),
					"saved buffs " .. show(saved) .. ", the original saves " .. show(want.buffs)
				)
			end
		end)
	end,

	["speed() and spend() scale as the original"] = function()
		faking(function()
			check(#cases.speed == 32 and #cases.spend == 48, "the fixture has its speed and spend cases")
			for i, c in cases.speed do
				reset()
				local ch = make("C", 10)
				addBuffs(ch, c.buffs, 10)
				compare(c, i, { speed = ch:speed() })
			end
			for i, c in cases.spend do
				reset()
				local ch = make("C", 10)
				for _, n in c.buffs do
					affect(ch, n, if n == "Chill" then f32(c.chill) else 10)
				end
				ch:spend(f32(c.spend))
				compare(c, i, { time = ch:cooldown() })
			end
		end)
	end,

	["move() stumbles with Vertigo and occupies the cell as the original"] = function()
		faking(function()
			check(#cases.move == 48, "the fixture has its move cases")
			for i, c in cases.move do
				reset(if c.seen then { 17, 18, 23, 10 } else {})
				local m, blocker = make("M", 17), make("B", 11)
				Actor.add(m)
				Actor.add(blocker)
				if c.vertigo then
					Buff.affect(m, Vertigo, 5)
				end
				if c.large then
					m._properties:add(Property.LARGE)
				end
				table.clear(LOG)

				Random.pushGenerator(c.seed)
				if c.travelling then
					m:move(c.step)
				else
					m:move(c.step, false)
				end
				compare(c, i, {
					pos = m.pos,
					prev = m.previousPos,
					visible = m.sprite.visible,
					log = copy(LOG),
					next = nextInt(),
				})
			end
		end)
	end,

	["interact() swaps places where the original does"] = function()
		faking(function()
			check(#cases.interact == 60, "the fixture has its interact cases")
			local group, camera = {}, {}
			local swaps = 0
			for i, c in cases.interact do
				reset(if c.seen then { c.apos } else {})
				local a, ch = make("A", c.apos), make("C", c.cpos)
				Actor.add(a)
				Actor.add(ch)
				if c.parent then
					a.sprite.parent = group
				end
				if c.camera then
					a.sprite.camera = camera
				end
				local cond = c.cond
				if cond == "paralysed" then
					a.paralysed = 1
				elseif cond == "rooted" then
					ch.rooted = true
				elseif cond == "vertigoA" then
					Buff.affect(a, Vertigo, 5)
				elseif cond == "vertigoC" then
					Buff.affect(ch, Vertigo, 5)
				elseif cond == "immovable" then
					ch._properties:add(Property.IMMOVABLE)
				elseif cond == "largeA" then
					a._properties:add(Property.LARGE)
				elseif cond == "largeC" then
					ch._properties:add(Property.LARGE)
				elseif cond == "flying" then
					ch.flying = true
				elseif cond == "haste" then
					Buff.affect(ch, byName.Haste, 5)
				end
				table.clear(LOG)
				local ret = a:interact(ch)
				compare(c, i, {
					ret = ret,
					aposAfter = a.pos,
					cposAfter = ch.pos,
					aprev = a.previousPos,
					cprev = ch.previousPos,
					ctime = ch:cooldown(),
					log = copy(LOG),
				})
				if a.pos ~= c.apos then
					swaps += 1
				end
			end
			check(swaps > 5 and swaps < #cases.interact, "some pairs swap, some do not")
		end)
	end,

	["die() removes the char and the buffs others hold on it"] = function()
		faking(function()
			check(#cases.die == 4, "the fixture has its die cases")
			for i, c in cases.die do
				reset()
				local v, x, y, z = make("V", 17), make("X", 10), make("Y", 11), make("Z", 12)
				Actor.add(v)
				Actor.add(x)
				Actor.add(y)
				Actor.add(z)
				Buff.affect(v, byName.Bless, 5)
				Buff.affect(v, byName.Doom)
				Buff.affect(x, Charm, 5).object = v:id()
				Buff.affect(y, Terror, 5).object = v:id()
				Buff.affect(z, Terror, 5).object = y:id()
				Buff.affect(z, Dread).object = if c.dreadOnV then v:id() else x:id()
				table.clear(LOG)
				local src = if c.src == "char" then make("K", 16) else Chasm
				v:die(src)
				compare(c, i, {
					hp = v.HP,
					inActor = Actor.chars():contains(v),
					v = buffList(v),
					x = buffList(x),
					y = buffList(y),
					z = buffList(z),
					log = copy(LOG),
				})
			end
		end)
	end,

	["classes that are not ported yet change nothing"] = function()
		-- no fakes: every buff check is false and every static helper gives its no-op value
		local Dungeon0 = { hero = hero, level = level }
		local saved = rawget(J, "Dungeon")
		rawset(J, "Dungeon", Dungeon0)
		local ok, err = pcall(function()
			Actor.clear()
			local a = Class.make(TestChar, "A")
			local d = Class.make(TestChar, "D")
			a.acu, d.def = 10, 3
			check(a:speed() == 1 and a:stealth() == 0, "speed 1, stealth 0")
			check(a:resist(Buff) == 1 and not a:isImmune(Buff), "no resistances")
			check(a:shielding() == 0 and a:incomingDOT() == 0, "no shields, no damage over time")
			a:spend(1)
			check(a:cooldown() == 1, "spend without Slow, Chill or Speed")
			Random.pushGenerator(7)
			local hit = Char.hit(a, d, false)
			Random.popGenerator()
			check(type(hit) == "boolean", "hit runs")
			check(Char.hasProp(a, Property.LARGE) == false and not Char.hasProp(nil, Property.LARGE), "hasProp")
		end)
		rawset(J, "Dungeon", saved)
		if not ok then
			error(err, 0)
		end
	end,
}

tests.__cleanup = function()
	for _, cls in made do
		Class.forget(cls)
	end
end

return tests
