-- Hero, HeroClass, HeroSubClass, Belongings, Talent and BrokenSeal against the original's own output
-- (tests/fixtures/hero.txt, printed by tools/oracle/HeroOracle.java: bash tools/oracle/run-hero.sh).
--
-- Every case starts a new game as the oracle does: Dungeon.init with the class selected, on an empty
-- store and settings. Dungeon.init also calls Ring.initGems and the four quests' resets, which are
-- not ported: they stand in as no-ops here. They draw from (or touch nothing but) the run's seeded
-- generator, which init pops before it makes the hero, so the hero is made as the original makes it.
--
-- What the port cannot have yet, and the cases leave out:
-- - items of classes not ported (the Mage's staff, the Rogue's dagger and cloak, the Huntress's bow
--   and gloves, the Duelist's rapier and spikes, the Cleric's cudgel and tome): they are dropped
--   from the original's side, and with them the quickslot positions their absence moves;
-- - MissileWeapon's set_id, drawn from a SecureRandom in the original;
-- - the weapon's strength penalty in drRoll: every ported weapon has a defenseFactor of 0, so the
--   penalty cannot show until a weapon that blocks (Quarterstaff, RoundShield...) is ported;
-- - Chasm.heroJump (the jump not yet confirmed) and the plain step of getCloser: the first shows a
--   window, the second asks Hero.speed() (below), and neither can be made headless;
-- - HeroSubClass.BATTLEMAGE's desc, which asks Game.scene(), which has no Game instance headless
--   (HeroSubClass.icon() is compared: HeroIcon is ported, #97);
-- - Hero.speed(), which casts the sprite to HeroSprite: the oracle cannot make one headless.
-- The sprite the original's hero gets for Hearty Meal and the level-up messages is a CharSprite
-- that is not visible, so it shows nothing; here a table that takes the same calls.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local noScene = require("../lib/no_scene")
local Class = J.Class
local Jm = J.Jm

local P = "com.shatteredpixel.shatteredpixeldungeon."

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- ---------------- the fixture ----------------

local lines: { { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/hero.txt"), "[^\r\n]+") do
	if string.sub(line, 1, 1) ~= "#" then
		local w = {}
		for x in string.gmatch(line, "%S+") do
			table.insert(w, x)
		end
		table.insert(lines, w)
	end
end

local function tagged(tag: string): { { string } }
	local out = {}
	for _, w in lines do
		if w[1] == tag then
			table.insert(out, { table.unpack(w, 2) })
		end
	end
	return out
end

local function hex(s: string?): string
	if s == nil then
		return "null"
	elseif s == "" then
		return "-"
	end
	return (string.gsub(s, ".", function(c)
		return string.format("%02x", string.byte(c))
	end))
end

local function str(v: any): string
	if v == nil then
		return "null"
	elseif type(v) == "table" and v.name then
		return v:name()
	end
	return tostring(v)
end

-- a float as Java's Float.toString prints it, compared as the float it names
local function sameFloat(text: string, v: number, what: string)
	check(Jm.f32(tonumber(text) :: number) == Jm.f32(v), `{what}: {text} ~= {v}`)
end

local function eq(a: any, b: any, what: string)
	check(a == b, `{what}: {tostring(a)} ~= {tostring(b)}`)
end

-- ---------------- JSON values compared as values ----------------

local Json = J.Json
local Long = J.Long

local function plain(v: any): any
	if type(v) ~= "table" then
		return v
	elseif v == Json.NULL then
		return "<null>"
	elseif Long.isBox(v) then
		return Long.toString(v.hi, v.lo)
	elseif Class.isA(v, Json.Object) then
		local out = {}
		for _, k in v:keys() do
			out[k] = plain(v:get(k))
		end
		return out
	elseif Class.isA(v, Json.Array) then
		local out = {}
		for i = 0, v:length() - 1 do
			out[i + 1] = plain(v:get(i))
		end
		return out
	end
	return v
end

local function decode(text: string): any
	return plain(Json.decode(text))
end

local function diff(a: any, b: any, path: string, out: { string })
	if #out >= 10 then
		return
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		if a ~= b then
			table.insert(out, `{path}: {tostring(a)} ~= {tostring(b)}`)
		end
		return
	end
	for k, x in a do
		diff(x, b[k], `{path}.{k}`, out)
	end
	for k, x in b do
		if a[k] == nil then
			diff(nil, x, `{path}.{k}`, out)
		end
	end
end

local function same(expected: any, actual: any, what: string)
	local out = {}
	diff(expected, actual, "", out)
	check(#out == 0, what .. ": " .. table.concat(out, "; "))
end

-- whether a class the original names by its qualified name is ported
local function ported(className: string): boolean
	return not J.isStandIn(J.Item.classFor(className))
end

-- A hero bundle with what the port cannot have taken out (see the header). Returns whether items
-- of classes not ported were dropped, which moves the waterskin's quickslot.
local function strip(v: any, dropped: { boolean }?): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	local isList = #v > 0
	for k, x in v do
		if k == "set_id" then
			continue
		end
		if type(x) == "table" and type(x.__className) == "string" then
			local name = x.__className
			local skip = false
			-- a nested class: Item.classFor names top-level classes only
			if string.find(name, "BrokenSeal$WarriorShield", 1, true) then
				skip = false
			elseif not ported(name) then
				skip = true
				if dropped then
					dropped[1] = true
				end
			end
			if skip then
				continue
			end
		end
		local s = strip(x, dropped)
		if isList then
			table.insert(out, s)
		else
			out[k] = s
		end
	end
	return out
end

local function noQuickslots(v: any)
	if type(v) ~= "table" then
		return
	end
	v.quickslotpos = nil
	for _, x in v do
		noQuickslots(x)
	end
end

-- ---------------- the environment ----------------

-- a sprite that takes the calls the original's invisible CharSprite takes, and shows nothing
local function fakeSprite(): any
	local s = { visible = false }
	local function noop() end
	for _, m in { "showStatus", "showStatusWithIcon", "operate", "attack", "idle", "move", "turnTo", "place" } do
		s[m] = noop
	end
	s.looping = function()
		return false
	end
	return s
end

local function setup(cls: string, seed: number)
	local FileUtils = J.FileUtils
	FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	J.Game.versionCode = 932
	J.Game.realTime = 0
	local GamesInProgress = J.GamesInProgress
	GamesInProgress.curSlot = 1
	J.Badges.loadGlobal()
	J.Journal.loadGlobal()
	GamesInProgress.selectedClass = J.HeroClass.valueOf(cls)
	-- not ported: Ring.initGems and the quests' resets (see the header)
	local quest = { Quest = { reset = function() end } }
	local stand = { Ring = { initGems = function() end }, Ghost = quest, Wandmaker = quest, Blacksmith = quest }
	stand.Imp = quest
	for name, v in stand do
		if not J.has(name) then
			rawset(J, name, v)
		end
	end
	local Dungeon = J.Dungeon
	Dungeon.hero = nil
	Dungeon.daily, Dungeon.dailyReplay = false, false
	Dungeon.customSeedText = ""
	Dungeon.seed = seed
	J.Actor.fixTime()
	Dungeon.init()
	return Dungeon.hero
end

local function heroBundle(h: any): string
	local b = Class.make(J.Bundle)
	b:put("hero", h)
	return b:toString()
end

local function items(h: any): string
	local out = {}
	for _, i in h.belongings do
		table.insert(out, Class.simpleName(Class.of(i) :: any) .. ":" .. tostring(i:quantity()))
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

-- the original's item list without the classes not ported
local function portedItems(list: string): string
	if list == "-" then
		return list
	end
	local out = {}
	for entry in string.gmatch(list, "[^,]+") do
		local name = string.match(entry, "^([^:]+)") :: string
		if J.has(name) then
			table.insert(out, entry)
		end
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

local function stats(h: any): string
	return table.concat({
		tostring(h:STR()),
		tostring(h.HT),
		tostring(h.HP),
		tostring(h.lvl),
		tostring(h.exp),
		tostring(h._attackSkill),
		tostring(h._defenseSkill),
		tostring(h:maxExp()),
		tostring(h:talentPointsAvailable(1)),
		tostring(h:talentPointsAvailable(2)),
		tostring(h:talentPointsAvailable(3)),
		tostring(h:talentPointsAvailable(4)),
		tostring(h:tier()),
	}, " ")
end

local tests = {}

-- the oracle's world(): GameScene's cell selector made without its constructor
noScene.cellSelector(J)

-- ---------------- a new game: Dungeon.init and HeroClass.initHero ----------------

local SEEDS = { WARRIOR_2 = 5429503678975 }

-- buffs an item of the kit attaches when it is activated, which the port cannot make without the
-- item: the Duelist's rapier gives her MeleeWeapon.Charger
local KIT_BUFFS = { DUELIST = P .. "items.weapon.melee.MeleeWeapon$Charger" }

local function withoutBuff(hero: any, className: string?)
	if className == nil then
		return
	end
	local kept = {}
	for _, b in hero.buffs do
		if b.__className ~= className then
			table.insert(kept, b)
		end
	end
	hero.buffs = kept
end

tests["Dungeon.init makes each class's hero as the original does"] = function()
	local heroes, itemsOf, known, statsOf, previews, quick = {}, {}, {}, {}, {}, {}
	for _, w in tagged("HERO") do
		heroes[w[1]] = w[2]
	end
	for _, w in tagged("ITEMS") do
		itemsOf[w[1]] = w[2]
	end
	for _, w in tagged("KNOWN") do
		known[w[1]] = w[2]
	end
	for _, w in tagged("STATS") do
		statsOf[w[1]] = w
	end
	for _, w in tagged("PREVIEW") do
		previews[w[1]] = w
	end
	for _, w in tagged("QUICK") do
		quick[w[1]] = w[2]
	end
	local n = 0
	for tag, text in heroes do
		n += 1
		local cls = string.match(tag, "^(%u+)") :: string
		local h = setup(cls, SEEDS[tag] or 1)

		local dropped = { false }
		local expected = strip(decode(text), dropped)
		if not J.has("Rapier") then
			withoutBuff(expected.hero, KIT_BUFFS[tag])
		end
		local actual = strip(decode(heroBundle(h)))
		if dropped[1] then
			noQuickslots(expected)
			noQuickslots(actual)
		else
			local q = Class.make(J.Bundle)
			J.Dungeon.quickslot:storePlaceholders(q)
			same(decode(quick[tag]), decode(q:toString()), `{tag}: quickslots`)
		end
		same(expected, actual, `{tag}: the hero's bundle`)
		eq(items(h), portedItems(itemsOf[tag]), `{tag}: Belongings' order`)

		local k = Class.make(J.Bundle)
		J.Scroll.save(k)
		J.Potion.save(k)
		local got = {}
		for _, key in k:getKeys() do
			if string.sub(key, -6) == "_known" and k:getBoolean(key) then
				got[key] = true
			end
		end
		local want = {}
		for key in string.gmatch(known[tag], "[^,]+") do
			want[key] = true
		end
		same(want, got, `{tag}: known potions and scrolls`)

		local s = statsOf[tag]
		eq(stats(h), table.concat({ table.unpack(s, 2, 14) }, " "), `{tag}: stats`)
		eq(hex(h:className()), s[15], `{tag}: className`)
		eq(hex(h:name()), s[16], `{tag}: name`)

		local info = Class.make(J.GamesInProgress.Info)
		local hb = Class.make(J.Bundle)
		h:storeInBundle(hb)
		J.Hero.preview(info, hb)
		local p = previews[tag]
		local gotP = { info.level, info.str, info.strBonus, info.exp, info.hp, info.ht, info.shld }
		for i, v in gotP do
			eq(tostring(v), p[i + 1], `{tag}: preview {i}`)
		end
		eq(str(info.heroClass), p[9], `{tag}: preview class`)
		eq(str(info.subClass), p[10], `{tag}: preview subclass`)
		eq(tostring(info.armorTier), p[11], `{tag}: preview armor tier`)
	end
	eq(n, 7, "new games")
end

-- ---------------- HeroClass and HeroSubClass ----------------

tests["HeroClass and HeroSubClass give the original's text, sprites, subclasses and badges"] = function()
	setup("WARRIOR", 1)
	local HeroClass, HeroSubClass = J.HeroClass, J.HeroSubClass
	local n = 0
	for _, w in tagged("HC") do
		local c = HeroClass.valueOf(w[1])
		eq(tostring(c:ordinal()), w[2], `{w[1]} ordinal`)
		eq(hex(c:title()), w[3], `{w[1]} title`)
		eq(hex(c:desc()), w[4], `{w[1]} desc`)
		eq(hex(c:shortDesc()), w[5], `{w[1]} shortDesc`)
		eq(hex(c:unlockMsg()), w[6], `{w[1]} unlockMsg`)
		eq(c:spritesheet(), w[7], `{w[1]} spritesheet`)
		eq(c:splashArt(), w[8], `{w[1]} splashArt`)
		local subs = {}
		for _, s in c:subClasses() do
			table.insert(subs, s:name())
		end
		eq(table.concat(subs, ","), w[9], `{w[1]} subClasses`)
		eq(str(c:masteryBadge()), w[10], `{w[1]} masteryBadge`)
		eq(tostring(c:isUnlocked()), w[11], `{w[1]} isUnlocked`)
		n += 1
	end
	eq(n, 6, "classes")
	n = 0
	for _, w in tagged("HS") do
		local s = HeroSubClass.valueOf(w[1])
		eq(tostring(s:ordinal()), w[2], `{w[1]} ordinal`)
		eq(hex(s:title()), w[3], `{w[1]} title`)
		eq(hex(s:shortDesc()), w[4], `{w[1]} shortDesc`)
		if w[5] ~= "x" then
			eq(hex(s:desc()), w[5], `{w[1]} desc`)
		end
		if J.has("HeroIcon") then
			eq(tostring(s:icon()), w[6], `{w[1]} icon`)
		end
		n += 1
	end
	eq(n, 13, "subclasses")
end

-- ---------------- Talent ----------------

local function tiers(talents: any): string
	local out = {}
	for i = 0, talents:size() - 1 do
		local t = {}
		for k, v in talents:get(i) do
			table.insert(t, k:name() .. ":" .. tostring(v))
		end
		table.insert(out, if #t == 0 then "-" else table.concat(t, ","))
	end
	return table.concat(out, "|")
end

local function tier1(h: any): string
	local Talent = J.Talent
	return table.concat({
		h:pointsInTalent(Talent.HEARTY_MEAL),
		h:pointsInTalent(Talent.VETERANS_INTUITION),
		h:pointsInTalent(Talent.PROVOKED_ANGER),
		h:pointsInTalent(Talent.IRON_WILL),
	}, ",")
end

tests["Talent: the enum, its text and the class and subclass tiers"] = function()
	setup("WARRIOR", 1)
	local Talent = J.Talent
	local th = tagged("THRESHOLDS")[1]
	local got = {}
	for i = 0, Talent.tierLevelThresholds.length - 1 do
		table.insert(got, tostring(Talent.tierLevelThresholds[i]))
	end
	eq(table.concat(got, ","), th[1], "tierLevelThresholds")
	eq(tostring(Talent.MAX_TALENT_TIERS), th[2], "MAX_TALENT_TIERS")

	local n = 0
	for _, w in tagged("T") do
		local t = Talent.valueOf(w[1])
		eq(tostring(t:ordinal()), w[2], `{w[1]} ordinal`)
		eq(tostring(t:icon()), w[3], `{w[1]} icon`)
		eq(tostring(t:maxPoints()), w[4], `{w[1]} maxPoints`)
		eq(hex(t:title()), w[5], `{w[1]} title`)
		eq(hex(t:desc()), w[6], `{w[1]} desc`)
		eq(hex(t:desc(true)), w[7], `{w[1]} desc(true)`)
		n += 1
	end
	eq(n, Talent.values().length, "every talent")

	for _, w in tagged("CT") do
		local talents = Class.make(J.ArrayList)
		Talent.initClassTalents(J.HeroClass.valueOf(w[1]), talents)
		eq(tiers(talents), w[2], `{w[1]}: class talents`)
	end
	for _, w in tagged("ST") do
		local talents = Class.make(J.ArrayList)
		Talent.initSubclassTalents(J.HeroSubClass.valueOf(w[1]), talents)
		eq(if talents:isEmpty() then "-" else tiers(talents), w[2], `{w[1]}: subclass talents`)
	end
end

tests["Talent: points per tier at every level, with and without a subclass"] = function()
	setup("WARRIOR", 1)
	local Talent = J.Talent
	local h = Class.make(J.Hero)
	h.heroClass = J.HeroClass.WARRIOR
	Talent.initClassTalents(h)
	local n = 0
	for _, w in tagged("AVAIL") do
		if w[1] == "BERSERKER" and h.subClass ~= J.HeroSubClass.BERSERKER then
			h.subClass = J.HeroSubClass.BERSERKER
			Talent.initSubclassTalents(h)
			eq(tiers(h.talents), tagged("SUBTIERS")[1][1], "tiers with a subclass")
		end
		h.lvl = tonumber(w[2]) :: number
		local bonusTier = if w[1] == "BERSERKER" then 3 else 1
		local got = table.concat({
			h:talentPointsAvailable(1),
			h:talentPointsAvailable(2),
			h:talentPointsAvailable(3),
			h:talentPointsAvailable(4),
			h:bonusTalentPoints(bonusTier),
		}, " ")
		eq(got, table.concat({ table.unpack(w, 3, 7) }, " "), `{w[1]} level {w[2]}`)
		n += 1
	end
	eq(n, 60, "levels")
end

tests["Talent: upgrades, the talents' bundle, identification speed, Hearty Meal, Provoked Anger"] = function()
	local Talent = J.Talent
	local h = setup("WARRIOR", 1)
	h.lvl = 6
	h.belongings._armor = Class.make(J.ClothArmor)
	for _, w in tagged("UP") do
		h:upgradeTalent(Talent.valueOf(w[1]))
		local got = table.concat({
			tier1(h),
			tostring(h:talentPointsSpent(1)),
			tostring(h:talentPointsAvailable(1)),
			tostring(h:talentPointsSpent(2)),
			tostring(h.belongings._armor:isIdentified()),
		}, " ")
		eq(got, table.concat({ table.unpack(w, 2, 6) }, " "), `upgrade {w[1]}`)
	end
	local tb = Class.make(J.Bundle)
	Talent.storeTalentsInBundle(tb, h)
	same(decode(tagged("TB")[1][1]), decode(tb:toString()), "the talents' bundle")
	local r = Class.make(J.Hero)
	r.heroClass = J.HeroClass.WARRIOR
	Talent.restoreTalentsFromBundle(J.Bundle.read(tagged("TB")[1][1]), r)
	eq(tiers(r.talents), tagged("TR")[1][1], "talents restored from the original's bundle")

	local made = {
		Class.make(J.ClothArmor),
		Class.make(J.WornShortsword),
		Class.make(J.ThrowingStone),
		Class.make(J.Food),
	}
	for _, w in tagged("IDSPEED") do
		h.talents:get(0):put(Talent.VETERANS_INTUITION, tonumber(w[1]))
		local k = 0
		for f in string.gmatch(w[2], "[^,]+") do
			k += 1
			sameFloat(f, Talent.itemIDSpeedFactor(h, made[k]), `itemIDSpeedFactor at {w[1]}, item {k}`)
		end
	end

	h.sprite = fakeSprite()
	for _, w in tagged("MEAL") do
		h.talents:get(0):put(Talent.HEARTY_MEAL, tonumber(w[1]))
		h.HP = tonumber(w[2]) :: number
		Talent.onFoodEaten(h, 300, Class.make(J.Food))
		eq(tostring(h.HP), w[3], `Hearty Meal {w[1]} at {w[2]} HP`)
		eq(tostring(h.HT), w[4], "HT")
	end

	for _, w in tagged("ANGER") do
		h.talents:get(0):put(Talent.PROVOKED_ANGER, tonumber(w[1]))
		J.Buff.affect(h, Talent.ProvokedAngerTracker, 5)
		local dmg = Talent.onAttackProc(h, nil, 3)
		eq(tostring(dmg), w[2], `Provoked Anger {w[1]}`)
		eq(tostring(h:buff(Talent.ProvokedAngerTracker) ~= nil), w[3], "the tracker after the attack")
		J.Buff.detach(h, Talent.ProvokedAngerTracker)
	end
	h.sprite = nil
end

-- ---------------- earnExp and level-ups ----------------

tests["earnExp levels the hero up as the original does"] = function()
	local h = setup("WARRIOR", 1)
	h.sprite = fakeSprite()
	local Mob = J.opt("Mob")
	for _, w in tagged("EXP") do
		local amount = tonumber(w[1]) :: number
		if amount > 0 then
			h:earnExp(amount, Mob)
		end
		eq(stats(h), table.concat({ table.unpack(w, 2, 14) }, " "), `after earning {amount}`)
	end
	h = setup("WARRIOR", 1)
	h:earnExp(7, J.PotionOfExperience)
	local w = tagged("EXPPOT")[1]
	eq(stats(h), table.concat({ table.unpack(w, 2, 14) }, " "), "exp from a potion of experience")
	for _, m in tagged("MAXEXP") do
		eq(tostring(J.Hero.maxExp(tonumber(m[1]))), m[2], `maxExp({m[1]})`)
	end
end

-- ---------------- combat rolls with the Warrior's kit ----------------

local function scenario(name: string): any
	local h = setup("WARRIOR", 1)
	if name == "str8" then
		h._STR = 8
	elseif name == "str13" then
		h._STR = 13
	elseif name == "upgraded" then
		h.belongings._weapon:level(2)
		h.belongings._armor:level(1)
	elseif name == "unarmed" then
		h.belongings._weapon = nil
	elseif name == "thrown" then
		h.belongings.thrownWeapon = h.belongings:getItem(J.ThrowingStone)
	elseif name == "paralysed" then
		h.paralysed = 1
	elseif name == "empower" then
		J.Buff.affect(h, J.PhysicalEmpower):set(3, 2)
	elseif name == "heavyarmor" then
		h._STR = 8
		h.belongings._armor:level(2)
	elseif name == "recharge2" then
		h.talents:get(1):put(J.Talent.WEAPON_RECHARGING, 2)
		J.Buff.affect(h, J.Recharging, 10)
	elseif name == "artrecharge1" then
		h.talents:get(1):put(J.Talent.WEAPON_RECHARGING, 1)
		J.Buff.affect(h, J.ArtifactRecharge)
	end
	return h
end

tests["attackSkill, defenseSkill, attackDelay, damageRoll and drRoll under seeds"] = function()
	local Random = J.Random
	local rolls = {}
	for _, w in tagged("CR") do
		rolls[w[1]] = rolls[w[1]] or {}
		table.insert(rolls[w[1]], w)
	end
	local n = 0
	for _, w in tagged("CS") do
		local name = w[1]
		local h = scenario(name)
		if w[2] ~= "x" then
			eq(tostring(h:attackSkill(nil)), w[2], `{name}: attackSkill`)
		end
		eq(tostring(h:defenseSkill(nil)), w[3], `{name}: defenseSkill`)
		sameFloat(w[4], h:attackDelay(), `{name}: attackDelay`)
		eq(tostring(h:canSurpriseAttack()), w[5], `{name}: canSurpriseAttack`)
		eq(tostring(h:STR()), w[6], `{name}: STR`)
		for _, r in rolls[name] do
			Random.pushGenerator(tonumber(r[2]))
			local d, dr = {}, {}
			for _ = 1, 12 do
				table.insert(d, tostring(h:damageRoll()))
				table.insert(dr, tostring(h:drRoll()))
			end
			local nextInt = Random.Int()
			Random.popGenerator()
			eq(table.concat(d, ","), r[3], `{name} seed {r[2]}: damageRoll`)
			eq(table.concat(dr, ","), r[4], `{name} seed {r[2]}: drRoll`)
			eq(tostring(nextInt), r[5], `{name} seed {r[2]}: the generator after the rolls`)
		end
		n += 1
	end
	eq(n, 11, "set-ups")
	for _, w in tagged("HDR") do
		Random.pushGenerator(tonumber(w[1]))
		local v = {}
		for _ = 1, 10 do
			table.insert(v, tostring(J.Hero.heroDamageIntRange(1, 10)))
		end
		local nextInt = Random.Int()
		Random.popGenerator()
		eq(table.concat(v, ","), w[2], `heroDamageIntRange seed {w[1]}`)
		eq(tostring(nextInt), w[3], `heroDamageIntRange seed {w[1]}: the generator after`)
	end
end

-- ---------------- Belongings ----------------

tests["Belongings walks and finds items in the original's order"] = function()
	local h = setup("WARRIOR", 1)
	local b = h.belongings
	local bel = tagged("BEL")
	local function row(w: { string }, what: string)
		eq(items(h), w[2], `{what}: items`)
		eq(tostring(b.backpack:capacity()), w[3], `{what}: capacity`)
		eq(tostring(b:getBags():size()), w[4], `{what}: bags`)
	end
	row(bel[1], "the kit")
	for k = 2, #bel do
		Class.make(J[bel[k][1]]):collect()
		row(bel[k], "after " .. bel[k][1])
	end
	local q = tagged("BELQ")[1]
	local got = {
		tostring(b:getAllItems(J.Item):size()),
		tostring(b:getItem(J.Food) ~= nil),
		tostring(b:contains(b._weapon)),
		tostring(b:getSimilar(Class.make(J.Food)) ~= nil),
		tostring(b:getAllSimilar(Class.make(J.Food)):size()),
		tostring(b:getItem(J.WornShortsword) == b._weapon),
		tostring(b:attackingWeapon() == b._weapon),
	}
	eq(table.concat(got, " "), table.concat(q, " "), "queries")
	b:identify()
	eq(items(h), tagged("BELID")[1][1], "after identify")
end

-- ---------------- bundles both ways ----------------

tests["a changed hero stores as the original's, and the original's bundle restores"] = function()
	local Talent = J.Talent
	local h = setup("WARRIOR", 1)
	h:earnExp(60, J.opt("Mob"))
	h:upgradeTalent(Talent.HEARTY_MEAL)
	h:upgradeTalent(Talent.IRON_WILL)
	h:upgradeTalent(Talent.IRON_WILL)
	h._STR = 12
	h.HTBoost = 4
	h:updateHT(true)
	h.HP = 17
	h.belongings._weapon:level(1)
	Class.make(J.Food):collect()
	local rt = tagged("RT")[1][1]
	same(strip(decode(rt)), strip(decode(heroBundle(h))), "the changed hero's bundle")

	local restored = J.Bundle.read(rt):get("hero")
	same(strip(decode(tagged("RT2")[1][1])), strip(decode(heroBundle(restored))), "stored again after restoring")
	local s = tagged("RTSTATS")[1]
	eq(stats(restored), table.concat({ table.unpack(s, 1, 13) }, " "), "the restored hero's stats")
	eq(items(restored), s[14], "the restored hero's items")
	eq(tier1(restored), s[15], "the restored hero's talents")
end

-- ---------------- BrokenSeal ----------------

tests["BrokenSeal's shield size, text and the Warrior's shield"] = function()
	local h = setup("WARRIOR", 1)
	local seal = h.belongings._armor:checkSeal()
	h.lvl = 6
	for _, w in tagged("SEAL") do
		if w[1] ~= "0" then
			h:upgradeTalent(J.Talent.IRON_WILL)
		end
		eq(
			table.concat({ seal:maxShield(1, 0), seal:maxShield(3, 2), seal:maxShield(5, 0) }, " "),
			table.concat({ w[2], w[3], w[4] }, " "),
			`maxShield with Iron Will {w[1]}`
		)
	end
	local t = tagged("SEALTEXT")[1]
	eq(hex(seal:name()), t[1], "name")
	eq(hex(seal:info()), t[2], "info")
	eq(tostring(seal:isUpgradable()), t[3], "isUpgradable")
	eq(tostring(seal.unique), t[4], "unique")
	eq(tostring(seal.bones), t[5], "bones")

	local ws = h:buff(J.BrokenSeal.WarriorShield)
	local w = tagged("WS")[1]
	eq(tostring(ws ~= nil), w[1], "the shield is on the hero")
	eq(tostring(ws:maxShield()), w[2], "maxShield")
	eq(tostring(ws:shielding()), w[3], "shielding")
	eq(tostring(ws:coolingDown()), w[4], "coolingDown")
	ws:activate()
	local w2 = tagged("WS2")[1]
	eq(tostring(ws:shielding()), w2[1], "shielding when activated")
	eq(tostring(ws:coolingDown()), w2[2], "coolingDown when activated")
	eq(ws:iconTextDisplay(), w2[3], "iconTextDisplay")
end

-- ---------------- what the oracle runs with a game object, a cell selector or a level ----------------
-- The oracle sets Game.instance (Chasm.heroFall switches scene) and GameScene's cell selector
-- (Hero.interrupt resets its held keys). Here GameScene's cell selector is made the same way
-- (tests/lib/no_scene.luau), and Game.instance is a table that takes switchScene's fields while a
-- case needs it.

local W, H, HERO, PIT, SECRET = 7, 7, 24, 25, 17

-- the oracle's level(): a SewerLevel with walls around an empty 5x5 floor, built, with no rooms
local function levelOf(): any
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
		lv.map[i] = if x == 0 or y == 0 or x == W - 1 or y == H - 1 then J.Terrain.WALL else J.Terrain.EMPTY
	end
	lv:buildFlagMaps()
	lv:cleanWalls()
	lv._rooms = Class.make(J.ArrayList)
	return lv
end

-- the oracle's onLevel(): a new Warrior at HERO, seeing every cell
local function onLevel(): any
	local h = setup("WARRIOR", 1)
	J.Dungeon.level = levelOf()
	h.pos = HERO
	h.fieldOfView = J.JArray.new(J.Dungeon.level:length(), true)
	h.sprite = fakeSprite()
	return h
end

local function shieldBundle(h: any): string
	local ws = h:buff(J.BrokenSeal.WarriorShield)
	if ws == nil then
		return "null"
	end
	local b = Class.make(J.Bundle)
	ws:storeInBundle(b)
	return b:toString()
end

local function sameShield(expected: string, h: any, what: string)
	if expected == "null" then
		eq(shieldBundle(h), "null", what)
	else
		same(decode(expected), decode(shieldBundle(h)), what)
	end
end

tests["defenseVerb's parries, and remove(null) as getCloser calls it"] = function()
	local h = setup("WARRIOR", 1)
	local verbs = {}
	for _, w in tagged("VERB") do
		verbs[w[1]] = w
	end
	eq(hex(h:defenseVerb()), verbs.none[2], "defenseVerb with nothing on")
	J.Buff.affect(h, J.Combo.ParryTracker, 1)
	eq(hex(h:defenseVerb()), verbs.parry[2], "Combo's parry")
	eq(tostring(h:buff(J.Combo.ParryTracker) ~= nil), verbs.parry[3], "the parry tracker after it")
	local FocusBuff = J.MonkEnergy.MonkAbility.Focus.FocusBuff
	J.Buff.affect(h, FocusBuff)
	eq(hex(h:defenseVerb()), verbs.focus[2], "the Monk's focus")
	eq(tostring(h:buff(FocusBuff) ~= nil), verbs.focus[3], "the focus buff after it")

	local r = tagged("REMNULL")[1]
	local before = h:buffs():size()
	eq(tostring(h:remove(h:buff(J.Levitation))), r[1], "remove(null)")
	eq(tostring(before), r[2], "buffs before")
	eq(tostring(h:buffs():size()), r[3], "buffs after")
end

tests["damage from a source that is not a char, Iron Stomach and the Warrior's shield"] = function()
	for _, w in tagged("DMG") do
		local h = setup("WARRIOR", 1)
		h.sprite = fakeSprite()
		local pts = tonumber(w[2]) :: number
		if pts >= 0 then
			h.talents:get(1):put(J.Talent.IRON_STOMACH, pts)
			J.Buff.affect(h, J.Talent.WarriorFoodImmunity, 1)
		end
		h:damage(tonumber(w[3]) :: number, Class.make(J.Bleeding))
		local got = { tostring(h.HP), tostring(h:shielding()), tostring(h:isAlive()), tostring(h.damageInterrupt) }
		eq(table.concat(got, " "), table.concat({ w[4], w[5], w[6], w[7] }, " "), `damage {w[1]}`)
		sameShield(w[8], h, `damage {w[1]}: the shield`)
	end
end

tests["the Warrior's shield decays out of combat and refunds its cooldown"] = function()
	local acts = {}
	for _, w in tagged("WSACT") do
		acts[w[1]] = acts[w[1]] or {}
		table.insert(acts[w[1]], w)
	end
	for spent = 0, 2 do
		local h = setup("WARRIOR", 1)
		local ws = h:buff(J.BrokenSeal.WarriorShield)
		ws:activate()
		if spent > 0 then
			ws:decShield(spent)
		end
		local turns = acts[tostring(spent)]
		eq(#turns, 7, "turns")
		for _, w in turns do
			ws:act()
			local what = `spent {spent}, turn {w[2]}`
			local got = { tostring(ws:shielding()), tostring(ws:coolingDown()), hex(ws:iconTextDisplay()) }
			eq(table.concat(got, " "), table.concat({ w[3], w[4], w[5] }, " "), what)
			sameShield(w[6], h, what .. ": the shield")
		end
	end
end

-- The step before (Chasm.heroJump, the jump not confirmed) shows a window, which the oracle cannot
-- make headless, so it is not compared.
tests["getCloser onto a chasm with the jump confirmed: the hero on foot falls"] = function()
	local h = onLevel()
	local Game = J.Game
	local game, sceneClass = Game.instance, Game.sceneClass
	Game.instance = {}
	-- InterlevelScene is not ported: until it is, a table with the statics heroFall sets
	local standIn = not J.has("InterlevelScene")
	if standIn then
		local Mode = { NONE = "NONE", FALL = "FALL" }
		rawset(J, "InterlevelScene", { Mode = Mode })
	end
	local scene = J.InterlevelScene
	scene.mode = scene.Mode.NONE
	scene.fallIntoPit = true
	J.Level.set(PIT, J.Terrain.CHASM, J.Dungeon.level)
	J.Chasm.jumpConfirmed = true
	local ok, moved = pcall(function()
		return h:getCloser(PIT)
	end)
	if standIn then
		rawset(J, "InterlevelScene", nil)
	end
	Game.instance, Game.sceneClass = game, sceneClass
	check(ok, tostring(moved))
	local got = {
		tostring(moved),
		tostring(J.Chasm.jumpConfirmed),
		tostring(h.flying),
		str(scene.mode),
		tostring(scene.fallIntoPit),
		tostring(h.pos),
		tostring(h:buffs():size()),
	}
	eq(table.concat(got, " "), table.concat(tagged("CHASM")[1], " "), "after the jump")
end

tests["search(false) finds secret traps and doors as often as the original"] = function()
	local h = onLevel()
	J.SPDSettings.intro(false)
	local Random = J.Random
	local n = 0
	for _, w in tagged("SEARCH") do
		local terr = tonumber(w[2]) :: number
		J.Dungeon.depth = tonumber(w[1]) :: number
		Random.pushGenerator(tonumber(w[3]))
		local found = {}
		for _ = 1, 200 do
			J.Level.set(SECRET, terr, J.Dungeon.level)
			-- as the oracle's searchOnce: a found cell's ScrollOfMagicMapping.discover fails headless in
			-- CellEmitter.get (GameScene.emitter() is null with no scene), after the cell is found
			local ok, err = pcall(h.search, h, false)
			if not ok and not (noScene.isNpe(err) and string.find(tostring(err), "CellEmitter", 1, true)) then
				error(err, 0)
			end
			table.insert(found, if J.Dungeon.level.map[SECRET] ~= terr then "1" else "0")
		end
		local nextInt = Random.Int()
		Random.popGenerator()
		local what = `depth {w[1]}, terrain {w[2]}, seed {w[3]}`
		eq(table.concat(found), w[4], what)
		eq(tostring(nextInt), w[5], what .. ": the generator after")
		n += 1
	end
	eq(n, 12, "search runs")
end

return tests
