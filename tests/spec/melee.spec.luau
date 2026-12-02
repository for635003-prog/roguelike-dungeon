-- The melee weapons, the enchantments and the weapon curses against the original: every line of
-- tests/fixtures/melee.txt, printed by tools/oracle/MeleeOracle.java from the original built
-- headless (bash tools/oracle/run-melee.sh), is rebuilt here from the same calls on the port.
--
--   W, WB  all 32 weapons at levels 0-3, unidentified and identified: tier, min, max, STRReq,
--          accuracy and delay factors, reach, defence, value, name, info, ability and stats texts,
--          the augments' damage and delay, and the save (compared as JSON)
--   N      every enchantment's and curse's names and description
--   R      Weapon.random() under 240 seeds: level, cursed, enchantment, the generator's next int
--   E, U   the Enchantment.random* draws, Weapon.enchant() and Weapon.upgrade(enchant) under seeds
--   P, PE  16 enchantments' procs on two characters, twelve hits a case: the damage returned, both
--          characters' HP and buffs (in order, with time and fields) and the sprite calls after each
--          hit, and the generator's next int after the case
--   HC     Crystal's proc with the hero attacking, 30 hits a case: wear, alerts, the shatter
--   HD     the surprise-attack damageRoll of Dagger, Dirk and AssassinsBlade (and Sword's) for a
--          hero, by level, augment, STR and target, with the generator's next int
--   HK     Kinetic.ConservedDamage decaying turn by turn until it detaches
--   HG     MeleeWeapon.Charger gaining charge on a hero, by hero level, with ArtifactRecharge
--   HB     MeleeWeapon.beforeAbilityUsed on a Duelist: the charge spent and Aggressive Barrier
--
-- Hero and Mob are other packages: for the H lines a stand-in for each is put where J finds them
-- (see "the paths that need the hero" below). RingOfForce is not ported, so the Charger's 50%
-- slower gain under Brawler's Stance is not run on either side.
--
-- What the oracle cannot reach headless: CellEmitter.center (Venomous) and Flare.show (Eldritch)
-- throw with no scene at the end of the proc, after its effects; the oracle prints EXC for the
-- returned damage there and the spec compares the state only. Procs that need a level or another
-- package (Shocking, Blooming, Elastic, Unstable, Corrupting, Annoying, Displacing, Dazzling,
-- Explosive, Pressurized, Wondrous) and the Duelist abilities themselves (they need the hero's
-- whole class and a level) are not run on either side; execute(AC_ABILITY) asking for a cell is
-- checked on the port alone (GameScene's cell selector exists only with a scene). The sprite constants
-- are taken from the fixture's C lines while the procs run, and AntiMagic.RESISTS (the armor glyphs
-- are another package) from its CA lines; FloatingText is the real class (#97), and its constants are
-- checked against the fixture's CF lines.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function fake(name: string, value: any): () -> ()
	local before = rawget(J, name)
	rawset(J, name, value)
	return function()
		rawset(J, name, before)
	end
end

-- Messages' static initializer asks SPDSettings for the language
do
	local put = fake("SPDSettings", {
		language = function()
			return J.Languages.ENGLISH
		end,
	})
	local _ = J.Messages
	put()
end

-- ---------- the fixture ----------

local rows: { [string]: { { string } } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/melee.txt"), "[^\r\n]+") do
	local w = string.split(line, "\t")
	rows[w[1]] = rows[w[1]] or {}
	table.insert(rows[w[1]], w)
end

local function want(tag: string): { { string } }
	local r = rows[tag]
	check(r ~= nil and #r > 0, "no " .. tag .. " lines in the fixture")
	return r
end

-- Java's "" + v, escaped as the oracle escapes it
local function str(v: any): string
	if v == nil then
		return "null"
	elseif type(v) == "number" then
		check(v == math.floor(v), "not an int: " .. tostring(v))
		return string.format("%d", v)
	end
	local s = tostring(v)
	return (string.gsub(string.gsub(string.gsub(s, "\\", "\\\\"), "\n", "\\n"), "\t", "\\t"))
end

local function simple(o: any): string
	if o == nil then
		return "null"
	end
	local c = if rawget(o, "__fullName") ~= nil then o else Class.of(o)
	return (string.match(c.__fullName, "([^%.]+)$"))
end

-- compares the port's fields with a fixture row from column `from`
local function same(what: string, row: { string }, from: number, got: { any })
	for i, v in got do
		local w = row[from + i - 1]
		local g = str(v)
		if g ~= w then
			error(`{what}: column {from + i - 1} is {g}, the original {w}`, 2)
		end
	end
end

-- JSON values as the original's Bundle writes them, compared by value
local function deepEq(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return false
	elseif type(a) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deepEq(v, b[k]) then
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

local Weapon = J.Weapon
local Augment = Weapon.Augment
local Random = J.Random

local function weapon(name: string): any
	return Class.make(J[name])
end

local tests = {}

tests["weapons: stats, value, augments and texts by level"] = function()
	check(J.Dungeon.hero == nil, "no hero, as in the oracle")
	for _, r in want("W") do
		local w = weapon(r[2])
		local lvl = tonumber(r[3]) :: number
		w:level(lvl)
		local what = `{r[2]} +{lvl} {r[4]}`
		if r[4] == "K" then
			w:identify()
		end
		if r[4] == "U" or r[4] == "K" then
			same(what, r, 5, {
				w.tier,
				w:min(),
				w:max(),
				w:STRReq(),
				Jm.fstr(w.ACC),
				Jm.fstr(w.DLY),
				w.RCH,
				w:defenseFactor(nil),
				w:value(),
				w:name(),
				w:info(),
				w:abilityInfo(),
				w:statsInfo(),
				w:upgradeAbilityStat(lvl),
				w:targetingPrompt(),
			})
		else
			w:identify()
			local a = Augment.valueOf(r[4])
			w.augment = a
			same(what, r, 5, {
				a:damageFactor(w:min()),
				a:damageFactor(w:max()),
				Jm.fstr(a:delayFactor(w.DLY)),
				w:upgradeAbilityStat(lvl),
				w:abilityInfo(),
				w:info(),
			})
		end
	end
end

tests["weapons: saves"] = function()
	for _, r in want("WB") do
		local w = weapon(r[2])
		local lvl = tonumber(r[3]) :: number
		w:level(lvl)
		w:identify()
		if lvl == 2 then
			w:enchant(Class.make(J.Blazing))
			w.cursedKnown = true
		end
		local b = Class.make(J.Bundle)
		b:put("item", w)
		local what = `{r[2]} +{lvl}`
		same(what, r, 4, { w:value(), w:name() })
		local got = serde.decode("json", b:toString())
		local wanted = serde.decode("json", r[6])
		check(deepEq(got, wanted), `{what}: save {b:toString()}, the original {r[6]}`)

		-- and it restores to the same weapon
		local back = J.Bundle.read(J.Bundle.write(b)):get("item")
		check(Class.of(back) == Class.of(w), what .. ": restored class")
		check(back:level() == w:level() and back:name() == w:name(), what .. ": restored level and name")
	end
end

tests["enchantments: names and descriptions"] = function()
	for _, r in want("N") do
		local e = Class.make(J[r[2]])
		same(r[2], r, 3, { tostring(e:curse()), e:name("Sword"), e:name(), e:desc() })
	end
end

tests["Weapon.random under seeds"] = function()
	for _, r in want("R") do
		local seed = tonumber(r[2]) :: number
		Random.pushGenerator(seed)
		local w = weapon(r[3])
		w:random()
		local ench = if w.enchantment ~= nil then simple(w.enchantment) else "null"
		same(`random seed {seed} {r[3]}`, r, 4, { w:level(), tostring(w.cursed), ench, Random.Int() })
		Random.popGenerator()
	end
end

tests["enchantment draws and Weapon.enchant under seeds"] = function()
	local E = Weapon.Enchantment
	for _, r in want("E") do
		local seed = tonumber(r[2]) :: number
		Random.pushGenerator(seed * 31)
		local a = simple(E.random())
		local b = simple(E.randomCommon())
		local c = simple(E.randomUncommon(J.Blocking, J.Lucky))
		local d = simple(E.randomRare(J.Grim))
		local e = simple(E.randomCurse(J.Annoying))
		local f = simple(E.random(J.Blazing, J.Chilling))
		local s = weapon("Sword")
		s:enchant(Class.make(J.Kinetic))
		s:enchant()
		same(`draws seed {seed}`, r, 3, { a, b, c, d, e, f, simple(s.enchantment), Random.Int() })
		Random.popGenerator()
	end
end

tests["Weapon.upgrade of enchanted, hardened and cursed weapons under seeds"] = function()
	for _, r in want("U") do
		local seed = tonumber(r[2]) :: number
		local start = r[3]
		local lvl = tonumber(r[4]) :: number
		local hardened = tonumber(r[5]) :: number
		local k = if start == "Blazing" then 0 elseif start == "Crystal" then 1 elseif start == "Annoying" then 2 else 3
		Random.pushGenerator(seed * 1000 + k * 100 + lvl * 2 + hardened)
		local m = weapon("Mace")
		m:level(lvl)
		if start ~= "null" then
			m:enchant(Class.make(J[start]))
		end
		m.enchantHardened = hardened == 1
		m.cursed = start == "Annoying"
		m:upgrade(seed % 5 == 0)
		local ench = if m.enchantment ~= nil then simple(m.enchantment) else "null"
		same(
			`upgrade seed {seed} {start} +{lvl} hardened {hardened}`,
			r,
			6,
			{ m:level(), ench, tostring(m.enchantHardened), tostring(m.cursed), Random.Int() }
		)
		Random.popGenerator()
	end
end

-- ---------- procs on two characters ----------

local Char = J.Char
local Actor = J.Actor
local Alignment = Char.Alignment

local TestChar = Class.new("MeleeOracle$TestChar", Char)
function TestChar:init(tag: string, a: any, hp: number, ht: number)
	Char.init(self)
	self.tag = tag
	self.alignment = a
	self.HP = hp
	self.HT = ht
end
function TestChar:name(): string
	return self.tag
end

local LOG: { string } = {}
local consts = want("C")[1]
local NO_ICON = tonumber(consts[7]) :: number
-- AntiMagic.RESISTS (the armor glyphs are another package), from the fixture's CA lines: the
-- classes of it that are ported
local function antiMagicResists(): any
	local set = Class.make(J.HashSet)
	for _, r in want("CA") do
		local c = J.Item.classFor("com.shatteredpixel.shatteredpixeldungeon." .. r[2])
		if not J.isStandIn(c) then
			set:add(c)
		end
	end
	return set
end

-- FloatingText's icon constants, from the fixture's CF lines
local floatingText: { [string]: number } = {}
for _, r in want("CF") do
	floatingText[r[2]] = tonumber(r[3]) :: number
end

-- the oracle's RecSprite: the calls the procs and Char.damage make, recorded as it records them.
-- Its emitters are real Emitters, not attached to anything, as the oracle's are: Emitter.start
-- draws its delay from Random (burst draws Random.Float(0)), so the draws match the game's.
local function sprite(tag: string): any
	local s: any = { tag = tag, alive = true, visible = true }
	function s:showStatus(color: number, text: string, ...: any)
		self:showStatusWithIcon(color, text, NO_ICON, ...)
	end
	function s:showStatusWithIcon(color: number, text: string, icon: number, ...: any)
		if select("#", ...) > 0 then
			text = J.Messages.format(text, ...)
		end
		table.insert(LOG, string.format("%s status %x %d %s", self.tag, color, icon, text))
	end
	function s:add(state: string)
		table.insert(LOG, self.tag .. " add " .. state)
	end
	function s:remove(state: string)
		table.insert(LOG, self.tag .. " remove " .. state)
	end
	function s:die()
		table.insert(LOG, self.tag .. " die")
	end
	function s:flash() end
	function s:bloodBurstA() end
	function s:emitter(): any
		return Class.make(J.Emitter)
	end
	function s:centerEmitter(): any
		return Class.make(J.Emitter)
	end
	function s:center(): any
		return {}
	end
	return s
end

local function fieldValue(b: any, f: string, wanted: string): string
	local v = rawget(b, f)
	if v == nil then
		v = rawget(b, "_" .. f)
	end
	if type(v) == "number" and string.find(wanted, "[%.E]") then
		return Jm.fstr(v)
	elseif type(v) == "table" then
		return simple(v)
	end
	return str(v)
end

-- the port's buffs in the oracle's form, reading the fields the oracle's line names
local function buffs(ch: any, wanted: string): string
	local want_ = {}
	if wanted ~= "-" then
		for _, part in string.split(wanted, ";") do
			table.insert(want_, string.split(part, ","))
		end
	end
	local out = {}
	local i = 0
	for _, b in ch:buffs(nil) do
		i += 1
		local parts = { simple(b) .. ":" .. Jm.fstr(b:cooldown()) }
		local w = want_[i]
		if w then
			for k = 2, #w do
				local f, value = string.match(w[k], "^([^=]+)=(.*)$")
				table.insert(parts, f .. "=" .. fieldValue(b, f :: string, value :: string))
			end
		end
		table.insert(out, table.concat(parts, ","))
	end
	return if #out == 0 then "-" else table.concat(out, ";")
end

tests["enchantment procs on two characters under seeds"] = function()
	local Dungeon = J.Dungeon
	local hero: any = {
		alignment = Alignment.ALLY,
		pos = 0,
		HP = 20,
		HT = 20,
		belongings = {
			weapon = function()
				return nil
			end,
			secondWep = function()
				return nil
			end,
			contains = function()
				return false
			end,
		},
	}
	function hero:buff(): any
		return nil
	end
	function hero:pointsInTalent(): number
		return 0
	end
	function hero:hasTalent(): boolean
		return false
	end
	function hero:isAlive(): boolean
		return true
	end
	local puts = {
		fake("CharSprite", {
			DEFAULT = tonumber(consts[2]),
			POSITIVE = tonumber(consts[3]),
			NEGATIVE = tonumber(consts[4]),
			WARNING = tonumber(consts[5]),
			NEUTRAL = tonumber(consts[6]),
			-- CharSprite.State's constants, as their names
			State = setmetatable({}, {
				__index = function(_, k)
					return k
				end,
			}),
		}),
		fake("AntiMagic", {
			RESISTS = antiMagicResists(),
			-- AntiMagic.java's drRoll, for characters with no armor (glyph level -1)
			drRoll = function(_owner: any, glyphLevel: number): number
				assert(glyphLevel == -1, "the test characters wear no armor")
				return 0
			end,
		}),
	}
	local oldHero, oldDepth = Dungeon.hero, Dungeon.depth
	Dungeon.hero = hero
	Dungeon.depth = 7

	local ok, err = pcall(function()
		local p = want("P")
		local ends = want("PE")
		local row = 0
		for _, e in ends do
			local cls = e[2]
			local lvl = tonumber(e[3]) :: number
			local seed = tonumber(e[4]) :: number
			Actor.clear()
			table.clear(LOG)
			Random.pushGenerator(seed * 7919 + lvl)
			local ench = Class.make(J[cls])
			local w = weapon("Sword")
			w:level(lvl)
			local a = Class.make(TestChar, "A", Alignment.ALLY, 12, 40)
			a.sprite = sprite("A")
			local d = Class.make(TestChar, "D", Alignment.ENEMY, 300, 300)
			d.sprite = sprite("D")
			if cls == "Kinetic" then
				J.Buff.affect(a, J.Kinetic.ConservedDamage):setBonus(6)
			end
			-- as in the oracle (Poison.attachTo's CellEmitter throws there with no scene)
			if cls == "Venomous" then
				d.sprite = nil
			end
			for i = 0, 11 do
				row += 1
				local r = p[row]
				local what = `{cls} +{lvl} seed {seed} hit {i}`
				check(r ~= nil and r[2] == cls and tonumber(r[5]) == i, what .. ": fixture order")
				local dmg = 3 + i * 2
				-- the original throws at the end of the proc with no scene (Flare.show): EXC
				local procOk, ret = pcall(ench.proc, ench, w, a, d, dmg)
				if not procOk and r[7] ~= "EXC" then
					error(ret, 0)
				end
				local gotRet = if r[7] == "EXC" then "EXC" else str(ret)
				same(what, r, 6, {
					dmg,
					gotRet,
					a.HP,
					d.HP,
					buffs(a, r[10]),
					buffs(d, r[11]),
					table.concat(LOG, "|"),
				})
				table.clear(LOG)
			end
			same(`{cls} +{lvl} seed {seed}: next int`, e, 5, { Random.Int() })
			Random.popGenerator()
		end
		check(row == #p, "every P line was replayed")
	end)

	Dungeon.hero, Dungeon.depth = oldHero, oldDepth
	for _, put in puts do
		put()
	end
	Actor.clear()
	if not ok then
		error(err, 0)
	end
end

-- ---------- the paths that need the hero ----------

--
-- Hero and Mob are other packages. The oracle runs these cases on the original's Hero (fresh: no
-- talents but the ones a case gives, no items, no buffs, STR 10, level 1) and on a Mob that is
-- always surprised; here a stand-in for each is put where J finds Hero and Mob, doing what those
-- do for the calls the cases make. Hero.heroDamageIntRange is the original's with no
-- ThirteenLeafClover held (its chance is 0, so it draws one Float and then NormalIntRange).

local FakeHero = Class.new("MeleeOracle$FakeHero", Char)
-- the causes of death implement Hero.Doom, which they reach through J.Hero while it is faked
FakeHero.Doom = J.Hero.Doom
function FakeHero:init()
	Char.init(self)
	self.HP = 20
	self.HT = 20
	self.strength = 10
	self.lvl = 1
	self.pos = 9
	self.alignment = Alignment.ALLY
	self.talentPoints = {}
	self._attackTarget = nil
	self.belongings = {
		weapon = function(_self: any): any
			return nil
		end,
		secondWep = function(_self: any): any
			return nil
		end,
		contains = function(_self: any): boolean
			return false
		end,
	}
end
function FakeHero:STR(): number
	return self.strength
end
function FakeHero:attackTarget(): any
	return self._attackTarget
end
function FakeHero:pointsInTalent(t: any): number
	return self.talentPoints[t] or 0
end
function FakeHero:hasTalent(t: any): boolean
	return self:pointsInTalent(t) > 0
end
function FakeHero.heroDamageIntRange(min: number, max: number): number
	if Random.Float() < 0 then
		error("ThirteenLeafClover is not held")
	end
	return Random.NormalIntRange(min, max)
end

local FakeMob = Class.new("MeleeOracle$TestMob", Char)
function FakeMob:surprisedBy(_enemy: any, _attacking: boolean?): boolean
	return true
end

-- runs fn with the hero's stand-ins in place, a fresh actor list, GLog recorded into LOG and, with
-- `view`, the sprite constants faked from the fixture as the procs test fakes them
local function withHero(view: boolean, fn: () -> ())
	-- the modules the cases load, loaded before Hero is faked (ToxicGas and Chasm tag themselves
	-- with Hero.Doom when they load)
	local _ = {
		J.Barrier,
		J.ArtifactRecharge,
		J.Crystal,
		J.Kinetic,
		J.Regeneration,
		J.Sword,
		J.Dagger,
		J.ToxicGas,
		J.Chasm,
		J.SewerLevel,
		J.MobSprite,
	}
	local puts = {
		fake("Hero", FakeHero),
		fake("Mob", FakeMob),
		-- GLog's lines go to LOG, not to the console as well
		fake("DeviceCompat", setmetatable({ log = function() end }, { __index = J.DeviceCompat })),
	}
	if view then
		table.insert(
			puts,
			fake("CharSprite", {
				DEFAULT = tonumber(consts[2]),
				POSITIVE = tonumber(consts[3]),
				NEGATIVE = tonumber(consts[4]),
				WARNING = tonumber(consts[5]),
				NEUTRAL = tonumber(consts[6]),
				State = setmetatable({}, {
					__index = function(_, k)
						return k
					end,
				}),
			})
		)
		table.insert(
			puts,
			fake("AntiMagic", {
				RESISTS = antiMagicResists(),
				-- AntiMagic.java's drRoll, for characters with no armor (glyph level -1)
				drRoll = function(_owner: any, glyphLevel: number): number
					assert(glyphLevel == -1, "the test characters wear no armor")
					return 0
				end,
			})
		)
	end
	local Dungeon = J.Dungeon
	local oldHero, oldDepth, oldLevel = Dungeon.hero, Dungeon.depth, Dungeon.level
	Dungeon.depth = 7
	-- the oracle's 8 x 8 TestLevel: Splash.at finds the cell's place through the level's width
	-- (GameScene.emitter() is null headless, so nothing is drawn)
	Dungeon.level = Class.make(J.SewerLevel)
	Dungeon.level:setSize(8, 8)
	local listener = function(text: string): boolean
		table.insert(LOG, "glog " .. text)
		return false
	end
	J.GLog.update:add(listener)
	Actor.clear()
	table.clear(LOG)
	local ok, err = pcall(fn)
	J.GLog.update:remove(listener)
	Dungeon.hero, Dungeon.depth, Dungeon.level = oldHero, oldDepth, oldLevel
	for _, put in puts do
		put()
	end
	Actor.clear()
	table.clear(LOG)
	if not ok then
		error(err, 0)
	end
end

tests["Crystal's wear with the hero as the attacker under seeds"] = function()
	withHero(true, function()
		local p = want("HC")
		local ends = want("HCE")
		local row = 0
		for _, e in ends do
			local lvl = tonumber(e[2]) :: number
			local seed = tonumber(e[3]) :: number
			Actor.clear()
			table.clear(LOG)
			Random.pushGenerator(seed * 104729 + lvl)
			local h = Class.make(FakeHero)
			J.Dungeon.hero = h
			local d = Class.make(TestChar, "D", Alignment.ENEMY, 300, 300)
			d.sprite = sprite("D")
			local w = weapon("Sword")
			w:level(lvl)
			local ench = Class.make(J.Crystal)
			w:enchant(ench)
			for i = 0, 29 do
				row += 1
				local r = p[row]
				local what = `Crystal +{lvl} seed {seed} hit {i}`
				check(r ~= nil and tonumber(r[2]) == lvl and tonumber(r[4]) == i, what .. ": fixture order")
				local dmg = 3 + i * 2
				local ret = ench:proc(w, h, d, dmg)
				local wEnch = if w.enchantment ~= nil then simple(w.enchantment) else "null"
				same(what, r, 5, {
					dmg,
					ret,
					Jm.fstr(ench.durability),
					Jm.fstr(ench.visualDurability),
					wEnch,
					h.HP,
					d.HP,
					buffs(h, r[12]),
					buffs(d, r[13]),
					table.concat(LOG, "|"),
				})
				table.clear(LOG)
			end
			same(`Crystal +{lvl} seed {seed}: next int`, e, 4, { Random.Int() })
			Random.popGenerator()
		end
		check(row == #p, "every HC line was replayed")
	end)
end

tests["surprise-attack damage rolls of the hero's daggers under seeds"] = function()
	withHero(false, function()
		for _, r in want("HD") do
			local lvl = tonumber(r[3]) :: number
			local str_ = tonumber(r[5]) :: number
			local mob = r[6] == "1"
			local seed = tonumber(r[7]) :: number
			Actor.clear()
			local h = Class.make(FakeHero)
			h.strength = str_
			J.Dungeon.hero = h
			h._attackTarget = if mob then Class.make(FakeMob) else Class.make(TestChar, "D", Alignment.ENEMY, 30, 30)
			local w = weapon(r[2])
			w:level(lvl)
			w.augment = Augment.valueOf(r[4])
			Random.pushGenerator(seed * 7 + lvl * 1000 + str_)
			local dmg = w:damageRoll(h)
			same(`{r[2]} +{lvl} {r[4]} STR {str_} mob {r[6]} seed {seed}`, r, 8, { dmg, Random.Int() })
			Random.popGenerator()
		end
	end)
end

tests["Kinetic's preserved damage decays turn by turn"] = function()
	local rows_ = want("HK")
	local i = 1
	while i <= #rows_ do
		local bonus = tonumber(rows_[i][2]) :: number
		Actor.clear()
		local a = Class.make(TestChar, "A", Alignment.ALLY, 12, 40)
		local cd = J.Buff.affect(a, J.Kinetic.ConservedDamage)
		cd:setBonus(bonus)
		while i <= #rows_ and tonumber(rows_[i][2]) == bonus do
			local r = rows_[i]
			cd:act()
			same(`Kinetic bonus {bonus} step {r[3]}`, r, 4, {
				Jm.fstr(cd.preservedDamage),
				cd:damageBonus(),
				Jm.fstr(cd:cooldown()),
				tostring(a:buff(J.Kinetic.ConservedDamage) ~= nil),
			})
			i += 1
		end
		check(a:buff(J.Kinetic.ConservedDamage) == nil, `Kinetic bonus {bonus}: detached at the end`)
	end
	Actor.clear()
end

-- Charger:act read RingOfForce.BrawlersStance as a class that must exist: on the hero it raised
-- "J: no class RingOfForce" while the rings package is not ported
tests["the Duelist's weapon charge gained turn by turn"] = function()
	withHero(false, function()
		local Charger = J.MeleeWeapon.Charger
		local c: any = nil
		local key = nil
		for _, r in want("HG") do
			local k = r[2] .. "/" .. r[3] .. "/" .. r[4]
			if k ~= key then
				key = k
				Actor.clear()
				local h = Class.make(FakeHero)
				h.lvl = tonumber(r[2]) :: number
				J.Dungeon.hero = h
				c = J.Buff.affect(h, Charger)
				c.charges = tonumber(r[3]) :: number
				if r[4] == "1" then
					J.Buff.affect(h, J.ArtifactRecharge)
				end
			end
			c:act()
			same(
				`Charger lvl {r[2]} from {r[3]} recharge {r[4]} step {r[5]}`,
				r,
				6,
				{ c:chargeCap(), c.charges, Jm.fstr(c.partialCharge), Jm.fstr(c:cooldown()) }
			)
		end
	end)
end

-- the sprite of the Duelist: CharSprite's and FloatingText's constants are the real classes'
local function heroSprite(tag: string): any
	local s = sprite(tag)
	local CharSprite = J.CharSprite
	local FloatingText = J.FloatingText
	local colors = { [CharSprite.POSITIVE] = tonumber(consts[3]) }
	local icons = { [FloatingText.SHIELDING] = floatingText.SHIELDING }
	local showStatusWithIcon = s.showStatusWithIcon
	function s:showStatusWithIcon(color: any, text: string, icon: any, ...: any)
		check(colors[color] ~= nil, "a status colour that is not CharSprite.POSITIVE")
		check(icons[icon] ~= nil, "a status icon that is not FloatingText.SHIELDING")
		showStatusWithIcon(self, colors[color], text, icons[icon], ...)
	end
	function s:add(state: any)
		table.insert(LOG, self.tag .. " add " .. state:name())
	end
	return s
end

tests["FloatingText's constants are the original's"] = function()
	local n = 0
	for name, value in floatingText do
		check(J.FloatingText[name] == value, "FloatingText." .. name)
		n += 1
	end
	check(n > 0, "the fixture has CF lines")
end

-- beforeAbilityUsed read CharSprite.POSITIVE and FloatingText.SHIELDING as classes that must
-- exist: with Aggressive Barrier it raised "J: no class CharSprite" after spending the charge
tests["beforeAbilityUsed on a Duelist: the charge spent and Aggressive Barrier"] = function()
	withHero(false, function()
		for _, r in want("HB") do
			Actor.clear()
			table.clear(LOG)
			local pts = tonumber(r[3]) :: number
			local h = Class.make(FakeHero)
			h.heroClass = J.opt("HeroClass").DUELIST
			if pts > 0 then
				h.talentPoints[J.opt("Talent").AGGRESSIVE_BARRIER] = pts
			end
			h.HP = tonumber(r[4]) :: number
			h.sprite = heroSprite("H")
			J.Dungeon.hero = h
			local w = weapon(if r[2] == "Dagger" then "Dagger" else "Sword")
			if r[2] == "Sword+cleave" then
				J.Buff.affect(h, J.Sword.CleaveTracker, 5)
			end
			local c = J.Buff.affect(h, J.MeleeWeapon.Charger)
			c.charges = tonumber(r[5]) :: number
			c.partialCharge = f32((tonumber(r[6]) :: number) / 10)
			table.clear(LOG)
			w:beforeAbilityUsed(h, nil)
			same(`beforeAbilityUsed {r[2]} talent {pts} HP {r[4]} charge {r[5]}+{r[6]}/10`, r, 7, {
				c.charges,
				Jm.fstr(c.partialCharge),
				tostring(h.belongings.abilityWeapon == w),
				buffs(h, r[10]),
				table.concat(LOG, "|"),
			})
		end
	end)
end

-- execute(AC_ABILITY) builds the targeting listener from CellSelector and calls GameScene.selectCell.
-- The original cannot reach this headless (GameScene's cell selector is made with the scene), so it
-- is checked here alone: the listener is a CellSelector.Listener and the call goes to GameScene
-- (faked here, as Item.execute calls GameScene.cancel() directly), and the weapon is set to use
-- targeting with no charge spent.
tests["execute(AC_ABILITY) of a targeting weapon asks GameScene for a cell"] = function()
	local selected = {}
	local puts = {
		fake("GameScene", {
			cancel = function() end,
			selectCell = function(listener: any)
				table.insert(selected, { listener = listener })
			end,
		}),
		fake("HeroSubClass", { CHAMPION = "CHAMPION" }),
	}
	local ok, err = pcall(withHero, false, function()
		for _, name in { "Sword", "Dagger", "Mace" } do
			table.clear(selected)
			local h = Class.make(FakeHero)
			h.heroClass = J.opt("HeroClass").DUELIST
			h.strength = 18
			h.sprite = sprite("H")
			J.Dungeon.hero = h
			local w = weapon(name)
			h.belongings.weapon = function(_self: any): any
				return w
			end
			local c = J.Buff.affect(h, J.MeleeWeapon.Charger)
			check(w:targetingPrompt() ~= nil, name .. ": a targeting weapon")
			w:execute(h, J.MeleeWeapon.AC_ABILITY)
			check(
				#selected == 1 and Class.isA(selected[1].listener, J.CellSelector.Listener),
				name .. ": one selectCell, with a listener"
			)
			check(w.usesTargeting == w:useTargeting(), name .. ": usesTargeting")
			check(c.charges == 2 and c.partialCharge == 0, name .. ": no charge spent before a cell is picked")
			check(#LOG == 0, name .. ": nothing said: " .. table.concat(LOG, "|"))
		end
	end)
	for _, put in puts do
		put()
	end
	if not ok then
		error(err, 0)
	end
end

return tests
