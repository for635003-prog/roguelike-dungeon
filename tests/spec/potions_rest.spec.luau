-- The exotic potions, brews, elixirs, remains and SpiritBow give the original's results: every line of
-- tests/fixtures/potions_rest.txt, printed by tools/oracle/PotionsRestOracle.java from the original
-- compiled headless (bash tools/oracle/run-potions-rest.sh), is rebuilt here from the same calls on
-- the port, section by section (the fixture's SEC lines), in the oracle's order:
-- - maps: ExoticPotion.regToExo and exoToReg in order, HTBoost's static boost for five HTs;
-- - stats: each class's fields, value, energy, actions, name, desc, info and save, unknown and
--   known, and its save read back;
-- - drinks: every exotic potion and elixir that is drunk, on a hero holding negative and positive
--   buffs, at several HTs and levels and under the NO_HEALING challenge; AquaHealing acting in water;
--   FeatherBuff's falls; UnstableBrew under fourteen seeds;
-- - special: PotionOfMastery's item selector, DivineInspirationTracker and the drink with every tier
--   boosted, CleansingDart on an ally (missiles.spec leaves it out);
-- - shatters: every thrown potion and brew at three cells (at depth 1 and 7, seen and unseen), the
--   geyser of AquaBrew with and without a thrower, the honeyed elixir on a bee, UnstableBrew under
--   eight seeds: chars, buffs, terrain, heaps, blobs and the next draw;
-- - recipes: Recipe.findRecipes for every potion and exotic alone, unknown and known, and for every
--   brew and elixir recipe's ingredients, then each found recipe's test, cost, sample and brew;
-- - remains: RemainsItem.get for every hero class, and each remains used (BowFragment under four
--   seeds and round grass, embers and a wall);
-- - bow: SpiritBow at three hero levels and strengths for each augment, its info, the curse
--   infusion bonus, the sniper's special shot at three distances, the arrow it knocks, and shooting
--   a foe and an empty cell;
-- - generator: Generator's exotic swap with ExoticCrystals held at levels 0 and 3, thirty seeds;
-- - aqua: AquaHealing acting at HT 75 and 83, where the heal is rounded up or down at random;
-- - unstable: UnstableBrew thrown under forty more seeds, the world in full where the reroll stops
--   on PotionOfLevitation;
-- - breath: PotionOfDragonsBreath drunk and breathed through its targeter at foes, a barricade, a
--   door and grass, the bolt's landing run as the missile's callback;
-- - arrows: SpiritArrow.cast with and without the sniper's special shot for each augment: the
--   flurry, the Lethal Momentum tracker, Seer Shot and its cooldown;
-- - divine: PotionOfDivineInspiration's tier window picking tiers 1, 2 and 4.
--
-- UnstableBrew.potionChances is a HashMap keyed by Class, which the original walks in identity-hash
-- order (docs/PORTING.md section 8): the oracle puts its entries in put order, the port's order, so
-- the class each draw names is compared too. The world is tests/lib/tm_world.luau's (the oracle's
-- copy of RingsFoodBombsOracle's). The oracle's EXN lines (where the original throws headless) are
-- not compared; where the fixture has one, the port's case may throw too, and anywhere else an
-- error in the port fails the spec.
local fs = require("@lune/fs")
local A = require("../lib/tm_world")
local J, Class = A.J, A.Class
local line, fb, esc, oname, joined, str = A.line, A.fb, A.esc, A.oname, A.joined, A.str
local expect, canonLines, hold = A.expect, A.canonLines, A.hold

local tests = {}

-- ---------- the fixture, by section ----------

local sections: { [string]: { string } } = {}
local exn: { [string]: boolean } = {}
do
	local cur: { string }? = nil
	for l in string.gmatch(fs.readFile("tests/fixtures/potions_rest.txt"), "[^\r\n]+") do
		local tag, second = string.match(l, "^(%S+) (%S+)")
		if tag == "SEC" then
			cur = {}
			sections[second :: string] = cur :: { string }
		elseif tag == "EXN" then
			exn[second :: string] = true
		elseif cur ~= nil then
			table.insert(cur, l)
		end
	end
end

local function compare(section: string, got: { string })
	local wanted = sections[section]
	A.check(wanted ~= nil and #wanted > 0, "no section " .. section .. " in the fixture")
	expect(canonLines(wanted), canonLines(got), section)
end

-- runs fn; where the oracle threw for this tag, the port may throw too
local function guarded(tag: string, fn: () -> ())
	if exn[tag] then
		pcall(fn)
	else
		fn()
	end
end

local W = A.W
local HERO_POS, BLAST = A.HERO_POS, A.BLAST
local CHARS = A.CHARS
local initialMap: any = nil

local function world()
	A.world()
	initialMap = table.clone(A.level.map)
end

local function simple(cls: any): string
	return (string.match(Class.name(cls), "([^%.%$]+)$")) :: string
end

local function bname(b: any): string
	return (string.match(Class.name(Class.of(b)), "([^%.]+)$")) :: string
end

local function buffs(ch: any): string
	local out = {}
	for _, b in ch:buffs() do
		table.insert(out, bname(b) .. ":" .. str(fb(b:cooldown())))
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

local function heroState(got: { string }, tag: string)
	local hero = A.hero
	table.insert(
		got,
		line(
			"HS",
			tag,
			hero.HP,
			hero.HT,
			hero._STR,
			hero.lvl,
			hero:shielding(),
			fb(hero:cooldown()),
			buffs(hero),
			hero.belongings.backpack.items:size()
		)
	)
	for _, b in hero:buffs() do
		table.insert(got, line("HB", tag, bname(b), A.bundleOf(b)))
	end
end

local function state(got: { string }, tag: string)
	local level = A.level
	local chars = {}
	for _, ch in J.Actor.chars() do
		table.insert(chars, ch)
	end
	table.sort(chars, function(a: any, b: any): boolean
		return a.pos < b.pos
	end)
	for _, ch in chars do
		table.insert(got, line("XC", tag, ch.pos, ch.HP, ch:isAlive(), ch.alignment, buffs(ch)))
	end
	local mobs = {}
	for _, m in level.mobs do
		table.insert(mobs, m.pos)
	end
	table.sort(mobs)
	local ms = {}
	for i, p in mobs do
		ms[i] = str(p)
	end
	table.insert(got, line("XM", tag, "[" .. table.concat(ms, ",") .. "]"))
	local map = {}
	for i = 0, level:length() - 1 do
		if level.map[i] ~= initialMap[i] then
			table.insert(map, str(i) .. ":" .. str(level.map[i]) .. ",")
		end
	end
	table.insert(got, line("XT", tag, if #map == 0 then "-" else table.concat(map)))
	local heaps = {}
	for _, heap in level.heaps:valueList() do
		table.insert(heaps, heap.pos)
	end
	table.sort(heaps)
	for _, pos in heaps do
		local sb = {}
		for _, it in level.heaps:get(pos).items do
			table.insert(sb, oname(it) .. "x" .. str(it:quantity()) .. ",")
		end
		table.insert(got, line("XH", tag, pos, table.concat(sb)))
	end
	local blobs = {}
	for _, blob in level.blobs:values() do
		local sb = { oname(blob), " ", str(blob.volume), " " }
		for i = 0, blob.cur.length - 1 do
			if blob.cur[i] > 0 then
				table.insert(sb, str(i) .. ":" .. str(blob.cur[i]) .. ",")
			end
		end
		table.insert(blobs, table.concat(sb))
	end
	table.sort(blobs)
	for _, s in blobs do
		table.insert(got, line("XB", tag, s))
	end
	table.insert(got, line("XS", tag, J.Random.Int(1000)))
	A.log(tag, got)
end

-- the log since the last call, as the oracle's log(tag)
local function log(got: { string }, tag: string)
	A.log(tag, got)
end

-- ---------- maps ----------

tests["1 maps"] = A.env(function()
	local got = {}
	for k, v in J.ExoticPotion.regToExo do
		table.insert(got, line("XX", A.cname(k), A.cname(v)))
	end
	for k, v in J.ExoticPotion.exoToReg do
		table.insert(got, line("XR", A.cname(k), A.cname(v)))
	end
	for _, ht in { 1, 20, 37, 100, 999 } do
		table.insert(got, line("MB", ht, J.ElixirOfMight.HTBoost.boostHT(ht)))
	end
	J.Dungeon.hero = nil
	table.insert(got, line("MD", "nohero", esc(Class.make(J.ElixirOfMight):desc())))
	compare("maps", got)
end)

-- ---------- stats ----------

local EXOTICS = {
	"PotionOfCleansing",
	"PotionOfCorrosiveGas",
	"PotionOfDivineInspiration",
	"PotionOfDragonsBreath",
	"PotionOfEarthenArmor",
	"PotionOfMagicalSight",
	"PotionOfMastery",
	"PotionOfShielding",
	"PotionOfShroudingFog",
	"PotionOfSnapFreeze",
	"PotionOfStamina",
	"PotionOfStormClouds",
}
local BREWS = { "AquaBrew", "BlizzardBrew", "CausticBrew", "InfernalBrew", "ShockingBrew", "UnstableBrew" }
local ELIXIRS = {
	"ElixirOfAquaticRejuvenation",
	"ElixirOfArcaneArmor",
	"ElixirOfDragonsBlood",
	"ElixirOfFeatherFall",
	"ElixirOfHoneyedHealing",
	"ElixirOfIcyTouch",
	"ElixirOfMight",
	"ElixirOfToxicEssence",
}
local REMAINS = { "BowFragment", "BrokenHilt", "BrokenStaff", "CloakScrap", "SealShard", "TornPage" }

local function stat(got: { string }, it: any, st: string)
	local c = oname(it)
	local tf, tc = "-", "-"
	if Class.isA(it, J.Potion) then
		tf = str(fb(it.talentFactor))
		tc = str(fb(it.talentChance))
	end
	table.insert(
		got,
		line(
			"S",
			c,
			st,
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
			it:energyVal(),
			it:quantity(),
			joined(it:actions(A.hero))
		)
	)
	table.insert(got, line("SN", c, st, esc(it:name())))
	table.insert(got, line("SD", c, st, esc(it:desc())))
	table.insert(got, line("SI", c, st, esc(it:info())))
	table.insert(got, line("SB", c, st, A.bundleOf(it)))
end

local function reread(got: { string }, it: any)
	local b = Class.make(J.Bundle)
	b:put("item", it)
	local back = A.reread(b):get("item")
	table.insert(got, line("SR", oname(it), oname(back), back:quantity(), back:isIdentified(), A.bundleOf(back)))
end

tests["2 stats"] = A.env(function()
	local got = {}
	world()
	A.gems(6)
	local all = {}
	for _, list in { EXOTICS, BREWS, ELIXIRS, REMAINS } do
		for _, n in list do
			table.insert(all, n)
		end
	end
	for _, n in all do
		local it = Class.make(J[n])
		it:quantity(3)
		if Class.isA(it, J.Potion) and not it:isKnown() then
			stat(got, it, "u")
			it:identify()
		end
		stat(got, it, "k")
		it:quantity(1)
		table.insert(got, line("SV", oname(it), it:value(), it:energyVal()))
		reread(got, it)
	end
	A.gems(6)
	local anon = Class.make(J.PotionOfStamina)
	anon:anonymize()
	stat(got, anon, "a")
	A.hero.HT = 120
	table.insert(got, line("MD", "ht120", esc(Class.make(J.ElixirOfMight):desc())))
	log(got, "stats")
	compare("stats", got)
end)

-- ---------- drinks ----------

local function drink(got: { string }, tag: string, p: any, seed: number)
	local hero = A.hero
	hold(p)
	p:setCurrent(hero)
	J.Random.pushGenerator(seed)
	guarded(tag, function()
		p:apply(hero)
	end)
	heroState(got, tag)
	table.insert(got, line("HR", tag, p:isKnown(), J.Random.Int(1000)))
	J.Random.popGenerator()
	log(got, tag)
end

local function drinkWorld(ht: number, hp: number)
	world()
	A.gems(6)
	A.hero.HT = ht
	A.hero.HP = hp
end

tests["3 drinks"] = A.env(function()
	local got = {}
	local Buff = J.Buff
	local NO_HEALING = J.Challenges.NO_HEALING
	drinkWorld(30, 10)
	local hero = A.hero
	Buff.affect(hero, J.Poison):set(5)
	Buff.prolong(hero, J.Weakness, 10)
	Buff.affect(hero, J.Hunger).level = 450
	Buff.prolong(hero, J.Bless, 10)
	Buff.affect(hero, J.LostInventory)
	drink(got, "clean", Class.make(J.PotionOfCleansing), 1)

	for _, ht in { 20, 37, 100 } do
		drinkWorld(ht, 1)
		drink(got, "shield" .. ht, Class.make(J.PotionOfShielding), 2)
	end
	drinkWorld(30, 10)
	J.Dungeon.challenges = NO_HEALING
	drink(got, "shieldph", Class.make(J.PotionOfShielding), 3)
	J.Dungeon.challenges = 0

	drinkWorld(30, 10)
	drink(got, "sight", Class.make(J.PotionOfMagicalSight), 4)
	drinkWorld(30, 10)
	drink(got, "stamina", Class.make(J.PotionOfStamina), 5)
	for _, lvl in { 1, 10, 30 } do
		drinkWorld(30, 10)
		A.hero.lvl = lvl
		drink(got, "earth" .. lvl, Class.make(J.PotionOfEarthenArmor), 6)
	end

	local HTBoost = J.ElixirOfMight.HTBoost
	for _, lvl in { 1, 10 } do
		drinkWorld(30, 10)
		A.hero.lvl = lvl
		drink(got, "might" .. lvl, Class.make(J.ElixirOfMight), 7)
		local boost = A.hero:buff(HTBoost)
		table.insert(
			got,
			line("MH", lvl, boost:boost(), esc(boost:desc()), boost:iconTextDisplay(), fb(boost:iconFadePercent()))
		)
		boost:onLevelUp()
		table.insert(got, line("MH", lvl, boost:boost(), boost.left, fb(boost:iconFadePercent())))
	end

	drinkWorld(30, 1)
	Buff.affect(A.hero, J.Hunger).level = 300
	Buff.affect(A.hero, J.Poison):set(5)
	drink(got, "honey", Class.make(J.ElixirOfHoneyedHealing), 8)

	local AquaHealing = J.ElixirOfAquaticRejuvenation.AquaHealing
	drinkWorld(30, 5)
	drink(got, "aqua", Class.make(J.ElixirOfAquaticRejuvenation), 9)
	hero = A.hero
	local aqua = hero:buff(AquaHealing)
	table.insert(got, line("AQ", "dry", aqua:act(), hero.HP, aqua.left, fb(aqua:iconFadePercent())))
	A.level.water[HERO_POS] = true
	J.Random.pushGenerator(10)
	local t = 0
	while t < 30 and aqua.target ~= nil do
		table.insert(got, line("AQ", t, aqua:act(), hero.HP, aqua.left, fb(aqua:cooldown()), esc(aqua:desc())))
		if t == 8 then
			hero.HP = 1
		end
		t += 1
	end
	table.insert(got, line("AQ", "end", aqua.target == nil, hero:buff(AquaHealing) == nil, J.Random.Int(1000)))
	J.Random.popGenerator()
	log(got, "aquaact")
	drinkWorld(30, 5)
	J.Dungeon.challenges = NO_HEALING
	drink(got, "aquaph", Class.make(J.ElixirOfAquaticRejuvenation), 11)
	J.Dungeon.challenges = 0

	drinkWorld(30, 10)
	drink(got, "dragon", Class.make(J.ElixirOfDragonsBlood), 12)
	drinkWorld(30, 10)
	drink(got, "icy", Class.make(J.ElixirOfIcyTouch), 13)
	drinkWorld(30, 10)
	drink(got, "toxic", Class.make(J.ElixirOfToxicEssence), 14)
	for _, lvl in { 1, 9 } do
		drinkWorld(30, 10)
		A.hero.lvl = lvl
		drink(got, "arcane" .. lvl, Class.make(J.ElixirOfArcaneArmor), 15)
	end
	drinkWorld(30, 10)
	drink(got, "feather", Class.make(J.ElixirOfFeatherFall), 16)
	drink(got, "feather2", Class.make(J.ElixirOfFeatherFall), 16)
	local feather = A.hero:buff(J.ElixirOfFeatherFall.FeatherBuff)
	local i = 0
	while i < 12 and feather.target ~= nil do
		feather:processFall()
		table.insert(got, line("FF", i, fb(feather:cooldown()), feather.target ~= nil, fb(feather:iconFadePercent())))
		i += 1
	end

	for seed = 0, 9 do
		drinkWorld(30, 10)
		drink(got, "unstable" .. seed, Class.make(J.UnstableBrew), 100 + seed)
	end
	for seed = 0, 3 do
		drinkWorld(30, 10)
		J.Dungeon.challenges = NO_HEALING
		drink(got, "unstableph" .. seed, Class.make(J.UnstableBrew), 200 + seed)
		J.Dungeon.challenges = 0
	end
	compare("drinks", got)
end)

-- ---------- special ----------

tests["4 special"] = A.env(function()
	local got = {}
	local Buff = J.Buff
	local PotionOfMastery = J.PotionOfMastery
	drinkWorld(30, 10)
	local hero = A.hero
	local m = Class.make(PotionOfMastery)
	hold(m)
	m:setCurrent(hero)
	local sel = m.itemSelector
	local sword = Class.make(J.WornShortsword)
	local mastered = Class.make(J.WornShortsword)
	mastered.masteryPotionBonus = true
	local armor = Class.make(J.ClothArmor)
	table.insert(
		got,
		line(
			"PM",
			"sel",
			esc(sel:textPrompt()),
			sel:itemSelectable(sword),
			sel:itemSelectable(mastered),
			sel:itemSelectable(Class.make(J.SpiritBow)),
			sel:itemSelectable(armor),
			sel:itemSelectable(Class.make(J.Food))
		)
	)
	hold(sword)
	hold(armor)
	J.Random.pushGenerator(20)
	guarded("mastery", function()
		m:drink(hero)
	end)
	table.insert(
		got,
		line("PM", "drunk", m:isKnown(), PotionOfMastery.identifiedByUse, hero.belongings.backpack.items:contains(m))
	)
	sel:onSelect(sword)
	table.insert(
		got,
		line(
			"PM",
			"sword",
			sword.masteryPotionBonus,
			sword:STRReq(),
			PotionOfMastery.identifiedByUse,
			hero.belongings.backpack.items:size(),
			J.Random.Int(1000)
		)
	)
	J.Random.popGenerator()
	log(got, "mastery")
	local m2 = Class.make(PotionOfMastery)
	hold(m2)
	m2:setCurrent(hero)
	sel = m2.itemSelector
	J.Random.pushGenerator(21)
	guarded("mastery2", function()
		m2:drink(hero)
	end)
	sel:onSelect(nil)
	table.insert(got, line("PM", "none", hero.belongings.backpack.items:contains(m2)))
	sel:onSelect(armor)
	table.insert(
		got,
		line(
			"PM",
			"armor",
			armor.masteryPotionBonus,
			armor:STRReq(),
			hero.belongings.backpack.items:contains(m2),
			hero.belongings.backpack.items:size(),
			J.Random.Int(1000)
		)
	)
	J.Random.popGenerator()
	log(got, "mastery2")

	drinkWorld(30, 10)
	hero = A.hero
	local Tracker = J.PotionOfDivineInspiration.DivineInspirationTracker
	local tr = Buff.affect(hero, Tracker)
	table.insert(got, line("DI", "fresh", tr:isBoosted(1), tr:isBoosted(4), A.bundleOf(tr)))
	for i = 1, 4 do
		tr:setBoosted(i)
	end
	table.insert(got, line("DI", "all", tr:isBoosted(1), tr:isBoosted(4), A.bundleOf(tr)))
	local b = Class.make(J.Bundle)
	b:put("b", tr)
	local back = Class.make(Tracker)
	back:restoreFromBundle(A.reread(b):getBundle("b"))
	table.insert(got, line("DI", "back", back:isBoosted(0), back:isBoosted(2), back:isBoosted(3)))
	local di = Class.make(J.PotionOfDivineInspiration)
	hold(di)
	di:setCurrent(hero)
	guarded("divine", function()
		di:drink(hero)
	end)
	table.insert(
		got,
		line("DI", "drunk", di:isKnown(), hero.belongings.backpack.items:contains(di), fb(hero:cooldown()))
	)
	log(got, "divine")

	world()
	A.gems(6)
	hero = A.hero
	local ally = A.tchar(J.Char.Alignment.ALLY, HERO_POS - 1)
	Buff.affect(ally, J.Poison):set(5)
	Buff.prolong(ally, J.Weakness, 10)
	Buff.prolong(ally, J.Bless, 10)
	local dart = Class.make(J.CleansingDart)
	J.Random.pushGenerator(22)
	local dmg = dart:proc(hero, ally, 5)
	table.insert(got, line("CD", dmg, buffs(ally), J.Random.Int(1000)))
	J.Random.popGenerator()
	log(got, "dart")

	world()
	A.gems(6)
	local tms = {}
	for _, c in J.Generator.Category.POTION.classes do
		table.insert(tms, Class.make(c))
	end
	for _, n in EXOTICS do
		table.insert(tms, Class.make(J[n]))
	end
	table.insert(tms, Class.make(J.AquaBrew))
	table.insert(tms, Class.make(J.ElixirOfMight))
	for _, i in tms do
		local ok, r = pcall(J.ScrollOfTransmutation.changeItem, i)
		local res = if not ok then "EX" elseif r == nil then "-" else oname(r) .. ":" .. str(r:quantity())
		table.insert(got, line("TM", oname(i), res))
	end
	log(got, "transmute")
	compare("special", got)
end)

-- ---------- shatters ----------

local function shatterWorld(depth: number, see: boolean)
	world()
	A.gems(6)
	J.Dungeon.depth = depth
	local hero = A.hero
	hero.HP, hero.HT = 100, 100
	local Alignment = J.Char.Alignment
	for k = 1, 4 do
		A.tchar(Alignment.ENEMY, CHARS[k])
	end
	A.tchar(Alignment.ALLY, 8 + 9 * W).HP = 20
	A.level.customTiles = Class.make(J.ArrayList)
	A.level.customWalls = Class.make(J.ArrayList)
	if see then
		A.seeAll()
	end
	table.clear(A.LOG)
end

local function shatter(got: { string }, tag: string, p: any, cell: number, seed: number)
	J.Random.pushGenerator(seed)
	guarded(tag, function()
		p:shatter(cell)
	end)
	table.insert(got, line("SK", tag, p:isKnown()))
	state(got, tag)
	J.Random.popGenerator()
end

tests["5 shatters"] = A.env(function()
	local got = {}
	local Buff = J.Buff
	local thrown = {
		"PotionOfCorrosiveGas",
		"PotionOfSnapFreeze",
		"PotionOfStormClouds",
		"PotionOfShroudingFog",
		"PotionOfCleansing",
		"PotionOfDragonsBreath",
		"PotionOfMastery",
		"BlizzardBrew",
		"InfernalBrew",
		"ShockingBrew",
		"CausticBrew",
		"ElixirOfHoneyedHealing",
	}
	local cells = { BLAST, CHARS[1], 6 + 6 * W }
	for _, n in thrown do
		local c = J[n]
		for k = 0, 2 do
			local depth = if k == 1 then 7 else 1
			shatterWorld(depth, k ~= 0)
			local at = J.Actor.findChar(cells[k + 1])
			if at ~= nil then
				Buff.affect(at, J.Poison):set(5)
				Buff.prolong(at, J.Weakness, 10)
			end
			local p = Class.make(c)
			p:setCurrent(A.hero)
			shatter(got, A.cname(c) .. "/" .. k, p, cells[k + 1], 30 + k)
		end
	end
	for k = 0, 2 do
		shatterWorld(1, true)
		local a = Class.make(J.AquaBrew)
		if k < 2 then
			a:setCurrent(A.hero)
		end
		shatter(got, "aqua/" .. k, a, if k == 1 then BLAST else CHARS[1], 40 + k)
	end
	shatterWorld(1, true)
	local bee = Class.make(J.Bee)
	bee.pos = BLAST
	bee.HP = 3
	bee.sprite = A.fakeSprite()
	bee:spawn(5)
	J.Actor.add(bee)
	local h = Class.make(J.ElixirOfHoneyedHealing)
	h:setCurrent(A.hero)
	shatter(got, "bee", h, BLAST, 45)
	table.insert(got, line("BE", bee.HP, bee.HT, bee.alignment, bee._potPos, bee.potHolder))
	for seed = 0, 7 do
		shatterWorld(1, true)
		local u = Class.make(J.UnstableBrew)
		u:setCurrent(A.hero)
		shatter(got, "unstable/" .. seed, u, BLAST, 50 + seed)
		table.insert(got, line("SC", seed, oname(J.Item.curItem)))
	end
	compare("shatters", got)
end)

-- ---------- recipes ----------

local function alchemyState(i: any): string
	if i == nil then
		return "-"
	end
	return oname(i) .. ":" .. str(i:quantity()) .. ":" .. i:name() .. ":" .. str(i:isIdentified())
end

-- the items are made before the world, under the labels the section drew once: identifying one
-- knows its class for the rest of the section
local function alchemyFind(got: { string }, tag: string, seed: number, items: { any })
	world()
	local ing = Class.make(J.ArrayList)
	for _, i in items do
		ing:add(i)
	end
	local found = J.Recipe.findRecipes(ing)
	local names = {}
	for _, r in found do
		table.insert(names, oname(r))
	end
	table.insert(got, line("AF", tag, if #names == 0 then "-" else table.concat(names, ",")))
	for _, r in found do
		local copy = Class.make(J.ArrayList)
		for _, i in ing do
			copy:add(i)
		end
		J.Random.pushGenerator(seed)
		local test = r:testIngredients(copy)
		local cost = r:cost(copy)
		local sample = alchemyState(r:sampleOutput(copy))
		local brewed = alchemyState(r:brew(copy))
		local after = {}
		for _, i in copy do
			table.insert(after, alchemyState(i) .. ",")
		end
		table.insert(
			got,
			line("AB", tag, oname(r), test, cost, sample, brewed, table.concat(after), J.Random.Int(1000))
		)
		J.Random.popGenerator()
		log(got, "ab" .. tag)
	end
end

local function known(cls: any): any
	local i = Class.make(cls)
	i:identify()
	return i
end

tests["6 recipes"] = A.env(function()
	local got = {}
	world()
	A.gems(6)
	local seed = 60
	local function find(tag: string, items: { any })
		alchemyFind(got, tag, seed, items)
		seed += 1
	end
	local POTIONS = J.Generator.Category.POTION.classes
	for _, c in POTIONS do
		find("reg-" .. simple(c), { Class.make(c) })
	end
	for _, n in EXOTICS do
		find("exo-" .. n, { Class.make(J[n]) })
	end
	for _, c in POTIONS do
		find("regk-" .. simple(c), { known(c) })
	end
	for _, n in EXOTICS do
		find("exok-" .. n, { known(J[n]) })
	end
	find("caustic", { known(J.PotionOfToxicGas), Class.make(J.GooBlob) })
	find("caustic-r", { Class.make(J.GooBlob), known(J.PotionOfToxicGas) })
	find("caustic-u", { Class.make(J.PotionOfToxicGas), Class.make(J.GooBlob) })
	find("aquaelx", { known(J.PotionOfHealing), Class.make(J.GooBlob) })
	find("honey", { known(J.PotionOfHealing), Class.make(J.Honeypot.ShatteredPot) })
	find("arcane", { known(J.PotionOfEarthenArmor), Class.make(J.GooBlob) })
	find("arcane2", { known(J.PotionOfEarthenArmor):quantity(2), Class.make(J.GooBlob):quantity(2) })
	local seedCls = J.Sungrass.Seed
	find("unst", { Class.make(seedCls), Class.make(J.PotionOfFrost) })
	find("unstx", { Class.make(J.PotionOfSnapFreeze), Class.make(seedCls) })
	find("unst2", { Class.make(seedCls), Class.make(seedCls) })
	find("unstb", { Class.make(J.UnstableBrew), Class.make(seedCls) })
	find("unst3", { Class.make(seedCls), Class.make(J.PotionOfFrost), Class.make(J.PotionOfHaste) })
	find("q2", { Class.make(J.PotionOfFrost):quantity(2) })
	find("q3", { Class.make(J.PotionOfStrength):quantity(3) })
	find("brew", { Class.make(J.BlizzardBrew) })
	find("elixir", { Class.make(J.ElixirOfMight) })
	find("two", { Class.make(J.PotionOfFrost), Class.make(J.PotionOfFrost) })
	compare("recipes", got)
end)

-- ---------- remains ----------

tests["7 remains"] = A.env(function()
	local got = {}
	world()
	for _, hc in J.HeroClass.values() do
		table.insert(got, line("RG", hc:name(), oname(J.RemainsItem.get(hc))))
	end
	local Terrain = J.Terrain
	for _, n in REMAINS do
		local seeds = if n == "BowFragment" then 4 else 1
		for seed = 0, seeds - 1 do
			world()
			A.gems(6)
			local hero = A.hero
			hero.HT = 50
			hero.HP = 10
			hero.lvl = 7
			local wand = Class.make(J.WandOfMagicMissile)
			wand:identify()
			wand.curCharges = 0
			hold(wand)
			if n == "BowFragment" and seed == 1 then
				local level = A.level
				level.map[HERO_POS - 1] = Terrain.GRASS
				level.map[HERO_POS + 1] = Terrain.EMBERS
				level.map[HERO_POS - W] = Terrain.EMPTY_DECO
				level.map[HERO_POS + W] = Terrain.WALL
				level:buildFlagMaps()
				initialMap = table.clone(level.map)
			end
			local r = Class.make(J[n])
			hold(r)
			local tag = n .. "/" .. seed
			J.Random.pushGenerator(70 + seed)
			guarded(tag, function()
				r:execute(hero, J.RemainsItem.AC_USE)
			end)
			heroState(got, tag)
			table.insert(
				got,
				line("RW", tag, wand.curCharges, fb(wand.partialCharge), hero.belongings.backpack.items:contains(r))
			)
			state(got, tag)
			J.Random.popGenerator()
		end
	end
	compare("remains", got)
end)

-- ---------- bow ----------

local function rolls(b: any, owner: any, seed: number): string
	J.Random.pushGenerator(seed)
	local sb = {}
	for _ = 1, 6 do
		table.insert(sb, str(b:damageRoll(owner)) .. ",")
	end
	table.insert(sb, str(J.Random.Int(1000)))
	J.Random.popGenerator()
	return table.concat(sb)
end

tests["8 bow"] = A.env(function()
	local got = {}
	local Augment = J.Weapon.Augment
	local AUGS = { Augment.NONE, Augment.SPEED, Augment.DAMAGE }
	for _, lvl in { 1, 7, 30 } do
		for _, s in { 8, 10, 14 } do
			world()
			A.gems(6)
			local hero = A.hero
			hero.lvl = lvl
			hero._STR = s
			local b = Class.make(J.SpiritBow)
			for _, aug in AUGS do
				b.augment = aug
				table.insert(
					got,
					line(
						"BS",
						lvl,
						s,
						aug,
						b:STRReq(),
						b:min(),
						b:max(),
						b:level(),
						b:buffedLvl(),
						b:isUpgradable(),
						fb(b:delayFactor(hero)),
						b:reachFactor(hero),
						rolls(b, hero, lvl * 100 + s)
					)
				)
				if s == 10 then
					table.insert(got, line("BI", lvl, aug, esc(b:info())))
				end
			end
			b.augment = Augment.NONE
			b.curseInfusionBonus = true
			table.insert(got, line("BC", lvl, s, b:level(), b:min(), b:max(), b:STRReq(), rolls(b, hero, 7)))
		end
	end

	world()
	A.gems(6)
	local b = Class.make(J.SpiritBow)
	stat(got, b, "u")
	b:identify()
	stat(got, b, "k")
	b:enchant(Class.make(J.Blazing))
	table.insert(got, line("BI", "ench", "-", esc(b:info())))
	reread(got, b)

	world()
	A.gems(6)
	local hero = A.hero
	hero.lvl = 10
	hero._STR = 12
	b = Class.make(J.SpiritBow)
	b.sniperSpecial = true
	b.sniperSpecialBonusDamage = 0.5
	for _, aug in AUGS do
		b.augment = aug
		for d = 1, 9, 4 do
			b.targetPos = HERO_POS - d * W
			table.insert(got, line("BP", aug, d, fb(b:delayFactor(hero)), rolls(b, hero, 300 + d)))
		end
	end

	world()
	A.gems(6)
	hero = A.hero
	hero.lvl = 5
	b = Class.make(J.SpiritBow)
	local foe = A.tchar(J.Char.Alignment.ENEMY, HERO_POS - 1)
	local a = b:knockArrow()
	table.insert(
		got,
		line(
			"BA",
			a:image(),
			a:defaultAction(),
			a:actions(hero):size(),
			a:defaultQuantity(),
			a:quantity(),
			a:split(1) == nil,
			a:STRReq(),
			fb(a:delayFactor(hero)),
			fb(a:accuracyFactor(hero, foe)),
			esc(a:name()),
			a:hasEnchant(J.Blazing, hero)
		)
	)
	J.Random.pushGenerator(310)
	table.insert(got, line("BA", "roll", a:damageRoll(hero), a:damageRoll(hero), J.Random.Int(1000)))
	J.Random.popGenerator()
	b.sniperSpecial = true
	b.augment = Augment.DAMAGE
	table.insert(got, line("BA", "sniper", fb(a:accuracyFactor(hero, foe)), fb(a:delayFactor(hero))))
	b.augment = Augment.SPEED
	table.insert(got, line("BA", "speed", fb(a:accuracyFactor(hero, foe)), fb(a:delayFactor(hero))))

	for seed = 0, 3 do
		world()
		A.gems(6)
		hero = A.hero
		hero.lvl = 5
		b = Class.make(J.SpiritBow)
		foe = A.tchar(J.Char.Alignment.ENEMY, HERO_POS - 1)
		initialMap = table.clone(A.level.map)
		a = b:knockArrow()
		J.Item.curUser = hero
		J.Item.curItem = a
		local tag = "shoot/" .. seed
		J.Random.pushGenerator(320 + seed)
		guarded(tag, function()
			a:onThrow(if seed == 3 then BLAST else foe.pos)
		end)
		state(got, tag)
		J.Random.popGenerator()
	end
	compare("bow", got)
end)

-- ---------- generator ----------

tests["9 generator"] = A.env(function()
	local got = {}
	local Generator = J.Generator
	for _, lvl in { 0, 3 } do
		world()
		A.gems(6)
		local ec = Class.make(J.ExoticCrystals)
		ec:level(lvl)
		hold(ec)
		J.Random.pushGenerator(77)
		Generator.fullReset()
		J.Random.popGenerator()
		local sb = {}
		for seed = 0, 29 do
			J.Random.pushGenerator(400 + seed)
			table.insert(sb, oname(Generator.random(Generator.Category.POTION)) .. ",")
			table.insert(sb, oname(Generator.randomUsingDefaults(Generator.Category.POTION)) .. ",")
			table.insert(sb, str(J.Random.Int(1000)) .. ";")
			J.Random.popGenerator()
		end
		table.insert(got, line("GX", lvl, table.concat(sb)))
	end
	compare("generator", got)
end)

-- ---------- what the sections above leave out ----------

-- AquaHealing at an HT whose fiftieth is not whole: the heal is rounded up or down at random
tests["9a aqua"] = A.env(function()
	local got = {}
	local AquaHealing = J.ElixirOfAquaticRejuvenation.AquaHealing
	for _, ht in { 75, 83 } do
		drinkWorld(ht, 5)
		drink(got, "aqua" .. ht, Class.make(J.ElixirOfAquaticRejuvenation), 9)
		local hero = A.hero
		local aqua = hero:buff(AquaHealing)
		A.level.water[HERO_POS] = true
		J.Random.pushGenerator(ht)
		local t = 0
		while t < 40 and aqua.target ~= nil do
			table.insert(got, line("AQ", ht, t, aqua:act(), hero.HP, aqua.left, fb(aqua:cooldown())))
			if t == 10 then
				hero.HP = 2
			end
			t += 1
		end
		table.insert(got, line("AQ", ht, "end", aqua.target == nil, J.Random.Int(1000)))
		J.Random.popGenerator()
		log(got, "aqua" .. ht .. "act")
	end
	compare("aqua", got)
end)

-- UnstableBrew thrown under forty more seeds: the class it throws for each, and the whole world
-- where the reroll stops on PotionOfLevitation
tests["9b unstable"] = A.env(function()
	local got = {}
	for seed = 58, 97 do
		shatterWorld(1, true)
		local u = Class.make(J.UnstableBrew)
		u:setCurrent(A.hero)
		local tag = "unstable/" .. seed
		J.Random.pushGenerator(seed)
		guarded(tag, function()
			u:shatter(BLAST)
		end)
		local thrown = J.Item.curItem
		table.insert(got, line("UL", seed, oname(thrown)))
		if Class.isA(thrown, J.PotionOfLevitation) then
			state(got, tag)
		else
			table.insert(got, line("XS", tag, J.Random.Int(1000)))
			log(got, tag)
		end
		J.Random.popGenerator()
	end
	compare("unstable", got)
end)

-- The oracle's FxSprite: a recording sprite whose operate(cell, callback) ends at once and whose
-- parent hands out missiles that keep the callback their reset is given and draw nothing. The case
-- calls the callbacks in order, as the missiles would when they land.
local FX: { () -> () } = {}
local fxMissiles = 0

local function fxWorld()
	local s = A.fakeSprite()
	local function missile(): any
		return {
			reset = function(_m: any, _a: any, _b: any, _c: any, callback: (() -> ())?)
				fxMissiles += 1
				if callback ~= nil then
					table.insert(FX, callback)
				end
			end,
		}
	end
	s.parent = setmetatable({
		recycle = function(_g: any, _cls: any): any
			return missile()
		end,
	}, {
		__index = function(): any
			return function() end
		end,
	})
	function s:operate(cell: number, callback: (() -> ())?)
		table.insert(A.LOG, "operate " .. str(cell))
		if callback ~= nil then
			callback()
		end
	end
	function s:zap(cell: number)
		table.insert(A.LOG, "zap " .. str(cell))
	end
	A.hero.sprite = s
	table.clear(FX)
	fxMissiles = 0
end

local function runFx()
	while #FX > 0 do
		table.remove(FX, 1)()
	end
end

-- PotionOfDragonsBreath drunk, unknown or known, and breathed at a cell: the targeter's flags, the
-- missiles, then the bolt's landing: doors, fire, the burning and crippled chars
local function breath(got: { string }, tag: string, isKnown: boolean, target: number, seed: number)
	local hero = A.hero
	local PotionOfDragonsBreath = J.PotionOfDragonsBreath
	fxWorld()
	initialMap = table.clone(A.level.map)
	local p = Class.make(PotionOfDragonsBreath)
	if isKnown then
		p:identify()
	end
	hold(p)
	p:setCurrent(hero)
	local tg = p.targeter
	J.Random.pushGenerator(seed)
	guarded(tag, function()
		p:drink(hero)
	end)
	local items = hero.belongings.backpack.items
	table.insert(
		got,
		line(
			"DB",
			tag,
			"drunk",
			p:isKnown(),
			PotionOfDragonsBreath.identifiedByUse,
			items:contains(p),
			oname(J.Item.curItem)
		)
	)
	guarded(tag, function()
		tg:onSelect(target)
		table.insert(
			got,
			line(
				"DB",
				tag,
				"fx",
				fxMissiles,
				#FX,
				hero._ready,
				tg.potionAlreadyUsed,
				PotionOfDragonsBreath.identifiedByUse,
				items:contains(p)
			)
		)
		runFx()
	end)
	tg:onSelect(nil)
	table.insert(got, line("DB", tag, "again", tg.potionAlreadyUsed, tg.showingWindow, fb(hero:cooldown())))
	heroState(got, tag)
	state(got, tag)
	J.Random.popGenerator()
end

tests["9c breath"] = A.env(function()
	local got = {}
	local Terrain = J.Terrain
	-- towards the foes and the grass, the potion unknown
	shatterWorld(1, true)
	breath(got, "breath/0", false, BLAST, 80)
	-- west at short range, a barricade and a bookshelf past the cells next to the hero
	shatterWorld(1, true)
	local map = A.level.map
	map[HERO_POS - 2] = Terrain.BARRICADE
	map[HERO_POS - 2 - W] = Terrain.BOOKSHELF
	map[HERO_POS - 1 + W] = Terrain.HIGH_GRASS
	A.level:buildFlagMaps()
	breath(got, "breath/1", true, HERO_POS - 4, 81)
	-- north through a door, grass next to the hero
	shatterWorld(1, true)
	map = A.level.map
	map[HERO_POS - 2 * W] = Terrain.DOOR
	map[HERO_POS - 1 - W] = Terrain.HIGH_GRASS
	map[HERO_POS - 3 * W - 1] = Terrain.BARRICADE
	A.level:buildFlagMaps()
	breath(got, "breath/2", false, HERO_POS - 5 * W, 82)
	-- next to the hero, at a foe
	shatterWorld(1, true)
	A.tchar(J.Char.Alignment.ENEMY, HERO_POS - 1 - W)
	breath(got, "breath/3", true, HERO_POS - 1 - W, 83)
	-- west, grass on the cell next to the hero: it burns itself
	shatterWorld(1, true)
	A.level.map[HERO_POS - 1] = Terrain.HIGH_GRASS
	A.level:buildFlagMaps()
	breath(got, "breath/4", true, HERO_POS - 4, 84)
	compare("breath", got)
end)

-- SpiritArrow.cast from a bow with or without the sniper's special shot: each missile landing in
-- turn, and each flurry arrow's actor acting (the game loop does not run). QuickSlotButton.target
-- needs a TargetHealthIndicator: one that does nothing stands in, as the oracle's made without its
-- constructor.
local function flurryActor(): any
	for _, a in J.Actor.all() do
		if not Class.isA(a, J.Char) and not Class.isA(a, J.Buff) and not Class.isA(a, J.Blob) then
			return a
		end
	end
	return nil
end

local function arrows(
	got: { string },
	tag: string,
	aug: string,
	sniper: boolean,
	target: number,
	seed: number,
	extra: string
)
	world()
	A.gems(6)
	local hero = A.hero
	hero.lvl = 5
	fxWorld()
	J.TargetHealthIndicator.instance = { target = function() end }
	local foe = A.tchar(J.Char.Alignment.ENEMY, HERO_POS - 1)
	if extra == "dodgy" then
		foe.HP = 3
	end
	if string.sub(extra, 1, 4) == "seer" then
		local tier = Class.make(J.LinkedHashMap)
		tier:put(J.Talent.SEER_SHOT, 2)
		hero.talents:add(tier)
	end
	if extra == "lethal" then
		J.Buff.affect(hero, J.Talent.LethalMomentumTracker)
	end
	local b = Class.make(J.SpiritBow)
	b.augment = J.Weapon.Augment[aug]
	b.sniperSpecial = sniper
	b.sniperSpecialBonusDamage = 0.5
	local a = b:knockArrow()
	J.Random.pushGenerator(seed)
	guarded(tag, function()
		a:cast(hero, target)
		for step = 0, 9 do
			table.insert(
				got,
				line(
					"BF",
					tag,
					step,
					#FX,
					a.flurryCount,
					b.sniperSpecial,
					b.targetPos,
					fb(hero:cooldown()),
					hero._ready,
					foe.HP
				)
			)
			if #FX > 0 then
				table.remove(FX, 1)()
				continue
			end
			local fl = flurryActor()
			if fl == nil then
				break
			end
			table.insert(got, line("BF", tag, step, "act", fl:actPriority()))
			fl:act()
		end
		if extra == "seer2" then
			-- a second shot at an empty cell while the cooldown lasts
			a = b:knockArrow()
			a:cast(hero, target - 1)
			runFx()
		end
	end)
	table.insert(got, line("BF", tag, "end", fxMissiles, a.flurryCount, b.sniperSpecial, b.targetPos))
	heroState(got, tag)
	state(got, tag)
	J.Random.popGenerator()
	J.TargetHealthIndicator.instance = nil
	J.QuickSlotButton.lastTarget = nil
	J.InventoryPane.lastTarget = nil
end

tests["9d arrows"] = A.env(function()
	local got = {}
	arrows(got, "arrow/none", "NONE", true, HERO_POS - 1, 90, "-")
	arrows(got, "arrow/damage", "DAMAGE", true, HERO_POS - 1, 91, "-")
	arrows(got, "arrow/speed", "SPEED", true, HERO_POS - 1, 92, "-")
	arrows(got, "arrow/speedkill", "SPEED", true, HERO_POS - 1, 93, "dodgy")
	arrows(got, "arrow/speedempty", "SPEED", true, BLAST, 94, "-")
	arrows(got, "arrow/speedlethal", "SPEED", true, HERO_POS - 1, 95, "lethal")
	arrows(got, "arrow/plain", "NONE", false, HERO_POS - 1, 96, "-")
	arrows(got, "arrow/seer", "NONE", false, BLAST, 97, "seer2")
	arrows(got, "arrow/seerfoe", "NONE", false, HERO_POS - 1, 98, "seer")
	arrows(got, "arrow/seerspeed", "SPEED", true, BLAST, 99, "seer")
	compare("arrows", got)
end)

-- PotionOfDivineInspiration's window: making it needs a scene, in the original and here, so the
-- case keeps the anonymous WndOptions' methods as the drink hands them over, without running the
-- window's constructor (the oracle makes the window without its constructor too), and picks a tier
local function divine(
	got: { string },
	tag: string,
	isKnown: boolean,
	lvl: number,
	boosted: number,
	index: number,
	seed: number
)
	world()
	A.gems(6)
	local hero = A.hero
	local Tracker = J.PotionOfDivineInspiration.DivineInspirationTracker
	hero.lvl = lvl
	for _ = 1, 4 do
		hero.talents:add(Class.make(J.LinkedHashMap))
	end
	if boosted > 0 then
		J.Buff.affect(hero, Tracker):setBoosted(boosted)
	end
	J.StatusPane.talentBlink = 0
	J.WndHero.lastIdx = 0
	local p = Class.make(J.PotionOfDivineInspiration)
	if isKnown then
		p:identify()
	end
	hold(p)
	p:setCurrent(hero)
	J.Random.pushGenerator(seed)
	local makeWith = Class.makeWith
	local w: any = nil
	Class.makeWith = function(cls: any, methods: any, ...: any): any
		if cls == J.WndOptions then
			w = setmetatable(table.clone(methods), cls)
			return w
		end
		return makeWith(cls, methods, ...)
	end
	local ok, err = pcall(function()
		p:drink(hero)
	end)
	Class.makeWith = makeWith
	if not ok then
		error(err, 0)
	end
	local items = hero.belongings.backpack.items
	local PotionOfDivineInspiration = J.PotionOfDivineInspiration
	table.insert(
		got,
		line("DV", tag, "drunk", p:isKnown(), PotionOfDivineInspiration.identifiedByUse, items:contains(p))
	)
	local en = {}
	for i = 0, 3 do
		table.insert(en, str(w:enabled(i)) .. ",")
	end
	table.insert(got, line("DV", tag, "enabled", table.concat(en)))
	guarded(tag, function()
		w:onSelect(index)
	end)
	local tr = hero:buff(Tracker)
	local bo, pts = {}, {}
	for i = 1, 4 do
		table.insert(bo, str(tr ~= nil and tr:isBoosted(i)) .. ",")
		table.insert(pts, str(hero:talentPointsAvailable(i)) .. ",")
	end
	table.insert(
		got,
		line(
			"DV",
			tag,
			"picked",
			table.concat(bo),
			table.concat(pts),
			fb(J.StatusPane.talentBlink),
			J.WndHero.lastIdx,
			PotionOfDivineInspiration.identifiedByUse,
			items:contains(p),
			hero._ready
		)
	)
	heroState(got, tag)
	table.insert(got, line("DV", tag, "next", J.Random.Int(1000)))
	J.Random.popGenerator()
	log(got, tag)
end

tests["9e divine"] = A.env(function()
	local got = {}
	-- tier 1 at level 1: unknown, so the potion was taken when drunk; the boosted tier has points
	divine(got, "divine/0", false, 1, 0, 0, 100)
	-- tier 2 at level 8, tier 1 boosted already: known, so the pick takes the potion
	divine(got, "divine/1", true, 8, 1, 1, 101)
	-- tier 4 at level 1: no points to spend
	divine(got, "divine/2", true, 1, 0, 3, 102)
	compare("divine", got)
end)

tests.__cleanup = A.cleanup

return tests
