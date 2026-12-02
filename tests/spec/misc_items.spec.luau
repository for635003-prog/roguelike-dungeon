-- The loose items, the quest items and Recipe give the original's results: every R*, I*, PK and X*
-- line of tests/fixtures/trinkets_misc.txt, printed by tools/oracle/TrinketsMiscOracle.java from the
-- original compiled headless (bash tools/oracle/run-trinkets-misc.sh), is rebuilt here from the
-- same calls on the port: Recipe.findRecipes, cost, sample output and brew for trinkets, the
-- catalyst, wands and thrown weapons (and usableInRecipe); every item's fields, value, energy
-- value, actions, text and save, at quantity 1 and 3; the Ankh blessed, a lit candle, the Pickaxe
-- at levels 0 to 3; and the effects: an energy crystal picked up, a torch lit, the Ankh blessed with
-- a full waterskin, resin on wands, liquid metal on thrown weapons, a stylus on armor under seeds, a
-- honeypot shattered, its shattered pot picked up, dropped, moved and destroyed with bees around it,
-- corpse dust's spawner, Tengu's mask, the Amulet and a dwarf token picked up, and the escape
-- crystal storing and giving back the hero's belongings. Every pickup goes through the
-- one-argument doPickUp(hero) the hero's pickup makes; the oracle's doPickUp(hero, hero.pos) is
-- the same call in the original.
--
-- What headless Java cannot finish, the port does as the game would: the honeypot's bee and the
-- dust's wraith have no sprite with no scene, so the original throws at their fade-in (EX) after
-- the mob is placed; the port, which fades them only when a sprite exists (docs/PORTING.md
-- section 9), goes on. Their lines compare the mobs and the draws, not what follows the throw.
-- TrinketCatalyst.Recipe.brew opens a window and is not called on either side.
local A = require("../lib/tm_world")
local J, Class = A.J, A.Class
local line, fb, esc, oname, joined = A.line, A.fb, A.esc, A.oname, A.joined
local want, expect, canonLines, world = A.want, A.expect, A.canonLines, A.world
local itemState, heroState = A.itemState, A.heroState

local tests = {}

local function recipeCase(got: { string }, tag: string, ...: any)
	world()
	local Recipe = J.Recipe
	local ing = Class.make(J.ArrayList)
	local use = ""
	for _, i in { ... } do
		ing:add(i)
		use ..= tostring(Recipe.usableInRecipe(i)) .. ","
	end
	local found = Recipe.findRecipes(ing)
	local names = ""
	for _, r in found do
		names ..= oname(r) .. ","
	end
	table.insert(got, line("RF", tag, names, use))
	for _, r in found do
		local sample = r:sampleOutput(ing)
		local brewed
		if Class.isA(r, J.TrinketCatalyst.Recipe) then
			brewed = "skip" -- opens WndTrinket, which needs a scene
		else
			local b = r:brew(ing)
			brewed = itemState(b) .. ";" .. itemState(ing:get(0))
		end
		table.insert(got, line("RB", tag, oname(r), r:cost(ing), itemState(sample), brewed))
	end
	A.log("rc" .. tag, got)
end

tests["the recipes for trinkets, wands and thrown weapons"] = A.env(function()
	local got = {}
	local s0 = Class.make(J.CrackedSpyglass)
	recipeCase(got, "t0", s0)
	local m2 = Class.make(J.MossyClump)
	m2:level(2)
	recipeCase(got, "t2", m2)
	local p3 = Class.make(J.ParchmentScrap)
	p3:level(3)
	recipeCase(got, "t3", p3)
	recipeCase(got, "cata", Class.make(J.TrinketCatalyst))
	local w = Class.make(J.WandOfMagicMissile)
	w.cursedKnown = true
	recipeCase(got, "wu", w)
	local wk = Class.make(J.WandOfMagicMissile)
	wk:identify()
	wk:level(2)
	wk.resinBonus = 1
	recipeCase(got, "wk", wk)
	local wc = Class.make(J.WandOfMagicMissile)
	wc.cursedKnown = true
	wc.cursed = true
	recipeCase(got, "wc", wc)
	for q = 1, 3 do
		local k = Class.make(J.ThrowingKnife)
		k.cursedKnown = true
		k:quantity(q)
		recipeCase(got, "ku" .. q, k)
		local kk = Class.make(J.ThrowingKnife)
		kk:identify()
		kk:level(q - 1)
		kk:quantity(q)
		kk:damage(J.Jm.f32(17 * q))
		recipeCase(got, "kk" .. q, kk)
	end
	local d = Class.make(J.Dart)
	d:identify()
	d:quantity(5)
	recipeCase(got, "dart", d)
	recipeCase(got, "two", Class.make(J.CrackedSpyglass), Class.make(J.MossyClump))
	recipeCase(got, "torch", Class.make(J.Torch))
	expect(want({ "RF", "RB" }, { "rc" }), got, "recipes")
end)

local ITEMS = {
	"Amulet",
	"Ankh",
	"ArcaneResin",
	"EnergyCrystal",
	"Honeypot",
	"Honeypot$ShatteredPot",
	"KingsCrown",
	"LiquidMetal",
	"LostBackpack",
	"Stylus",
	"TengusMask",
	"Torch",
	"CeremonialCandle",
	"CorpseDust",
	"DarkGold",
	"DwarfToken",
	"Embers",
	"EscapeCrystal",
	"GooBlob",
	"ImpStatue",
	"MetalShard",
	"Pickaxe",
	"VaultBeacon",
	"TrinketCatalyst",
	"TrinketCatalyst$RandomTrinket",
}

local function itemLines(got: { string }, i: any, st: string)
	local c = oname(i)
	table.insert(
		got,
		line(
			"IS",
			c,
			st,
			i:image(),
			i:value(),
			i:energyVal(),
			i:isIdentified(),
			i:isUpgradable(),
			i.unique,
			i.stackable,
			i.bones,
			i.levelKnown,
			i.cursed,
			i.cursedKnown,
			i:quantity(),
			i:defaultAction(),
			joined(i:actions(A.hero)),
			i.usesTargeting
		)
	)
	table.insert(got, line("IN", c, st, esc(i:name())))
	table.insert(got, line("ID", c, st, esc(i:desc())))
	table.insert(got, line("II", c, st, esc(i:info())))
	local ok, b = pcall(A.bundleOf, i)
	table.insert(got, line("IB", c, st, if ok then b else "EX"))
end

tests["every item: fields, value, text and save"] = A.env(function()
	local got = {}
	local els = {}
	for _, n in ITEMS do
		world()
		local i = Class.make(J.opt(n))
		itemLines(got, i, "n")
		i:quantity(3)
		itemLines(got, i, "q3")
		A.log(oname(i), got)
		table.insert(els, oname(i))
	end
	world()
	local a = Class.make(J.Ankh)
	a:bless()
	itemLines(got, a, "blessed")
	local b = Class.make(J.Bundle)
	b:put("item", a)
	table.insert(got, line("IR", A.reread(b):get("item"):isBlessed()))
	local cc = Class.make(J.CeremonialCandle)
	cc.aflame = true
	itemLines(got, cc, "aflame")
	itemLines(got, Class.make(J.EnergyCrystal, 9), "e9")
	local p = Class.make(J.Pickaxe)
	for l = 0, 3 do
		p:level(l)
		table.insert(
			got,
			line(
				"PK",
				l,
				p:STRReq(),
				p:STRReq(l),
				p:min(),
				p:max(),
				esc(p:abilityInfo()),
				p:upgradeAbilityStat(l),
				esc(p:info())
			)
		)
	end
	A.log("items", got)
	table.insert(els, "items")
	expect(canonLines(A.wantExact({ "IS", "IN", "ID", "II", "IB", "IR", "PK" }, els)), canonLines(got), "items")
end)

local W = A.W

local function knife(k: any): string
	return A.str(k:quantity()) .. ":" .. A.str(fb(k:durabilityLeft()))
end

local function collect(i: any)
	i:collect(A.hero.belongings.backpack)
end

tests["the items' effects"] = A.env(function()
	local Random = J.Random
	local Item = J.Item
	local got = {}
	local els = {}
	local function log(tag: string)
		A.log(tag, got)
		table.insert(els, tag)
	end

	-- EnergyCrystal picked up
	world()
	Class.make(J.EnergyCrystal, 7):doPickUp(A.hero)
	table.insert(got, line("XE", heroState()))
	log("xe")

	-- Torch lit
	world()
	Random.pushGenerator(5)
	local t = Class.make(J.Torch)
	t:quantity(2)
	collect(t)
	t:execute(A.hero, J.Torch.AC_LIGHT)
	local light = A.hero:buff(J.Light)
	table.insert(
		got,
		line("XT", heroState(), t:quantity(), if light == nil then "-" else fb(light:cooldown()), Random.Int(1000))
	)
	Random.popGenerator()
	log("xt")

	-- Ankh blessed with a full waterskin
	world()
	Random.pushGenerator(6)
	local ws = Class.make(J.Waterskin)
	ws.volume = 20
	collect(ws)
	local a = Class.make(J.Ankh)
	collect(a)
	table.insert(got, line("XA", joined(a:actions(A.hero))))
	a:execute(A.hero, J.Ankh.AC_BLESS)
	table.insert(got, line("XA", a:isBlessed(), ws.volume, heroState(), joined(a:actions(A.hero)), Random.Int(1000)))
	Random.popGenerator()
	log("xa")

	-- ArcaneResin on wands
	for _, rc in { { 1, 5 }, { 1, 1 }, { 3, 9 }, { 0, 1 }, { 2, 3 } } do
		world()
		Random.pushGenerator(7)
		local r = Class.make(J.ArcaneResin)
		r:quantity(rc[2])
		collect(r)
		local w = Class.make(J.WandOfMagicMissile)
		w:identify()
		w:level(rc[1])
		collect(w)
		Item.curUser = A.hero
		r.itemSelector:onSelect(w)
		table.insert(
			got,
			line(
				"XR",
				rc[1],
				rc[2],
				r:quantity(),
				A.hero.belongings.backpack.items:contains(r),
				w.resinBonus,
				w.curCharges,
				w:level(),
				heroState(),
				Random.Int(1000)
			)
		)
		Random.popGenerator()
		log("xr" .. rc[1] .. "_" .. rc[2])
	end

	-- LiquidMetal on thrown weapons: {knife quantity, damage taken, metal, knife level}
	for _, mc in
		{
			{ 3, 50, 20, 0 },
			{ 3, 50, 2, 0 },
			{ 2, 0, 20, 0 },
			{ 2, 0, 1, 0 },
			{ 3, 0, 20, 0 },
			{ 3, 99, 40, 1 },
			{ 1, 30, 100, 2 },
		}
	do
		world()
		Random.pushGenerator(8)
		local m = Class.make(J.LiquidMetal)
		m:quantity(mc[3])
		collect(m)
		local k = Class.make(J.ThrowingKnife)
		k:identify()
		k:level(mc[4])
		k:quantity(mc[1])
		k:damage(mc[2])
		Item.curUser = A.hero
		local before = knife(k)
		m.itemSelector:onSelect(k)
		table.insert(
			got,
			line(
				"XM",
				mc[1],
				mc[2],
				mc[3],
				mc[4],
				before,
				knife(k),
				m:quantity(),
				A.hero.belongings.backpack.items:contains(m),
				Random.Int(1000)
			)
		)
		Random.popGenerator()
		log("xm" .. mc[1] .. "_" .. mc[2] .. "_" .. mc[3] .. "_" .. mc[4])
	end

	-- Stylus on armor: unknown curse, cursed, then inscribed under seeds
	for seed = 0, 5 do
		world()
		Random.pushGenerator(seed)
		local s = Class.make(J.Stylus)
		s:quantity(2)
		collect(s)
		local arm = Class.make(J.LeatherArmor)
		Item.curUser = A.hero
		s.itemSelector:onSelect(arm)
		arm.cursedKnown = true
		arm.cursed = seed == 1
		s.itemSelector:onSelect(arm)
		table.insert(got, line("XS", seed, s:quantity(), oname(arm.glyph), heroState(), Random.Int(1000)))
		Random.popGenerator()
		log("xs" .. seed)
	end
	expect(A.wantExact({ "XE", "XT", "XA", "XR", "XM", "XS" }, els), got, "effects")
end)

tests["the honeypot's bee, the dust's wraith, the mask, the Amulet, the token, the crystal"] = A.env(function()
	local Random = J.Random
	local Item = J.Item
	local got = {}
	local els = {}
	local function log(tag: string)
		A.log(tag, got)
		table.insert(els, tag)
	end

	-- Honeypot shattered on a free cell and on a char (the original throws at the bee's fade-in)
	for k = 0, 1 do
		for seed = 0, 2 do
			world()
			Random.pushGenerator(seed)
			local cell = 7 + 7 * W
			if k == 1 then
				A.tchar(J.Char.Alignment.ENEMY, cell)
			end
			Class.make(J.Honeypot):shatter(A.hero, cell)
			local bees = ""
			for _, bee in A.level.mobs do
				bees ..= string.format(
					"%d:%d:%d:%d:%d:%s,",
					bee.pos,
					bee:potPos(),
					bee:potHolderID(),
					bee.HP,
					bee.HT,
					bee.alignment:name()
				)
			end
			table.insert(got, line("XH", k, seed, "EX", bees, Random.Int(1000)))
			Random.popGenerator()
			table.clear(A.LOG)
		end
	end

	-- ShatteredPot of quantity 1 to 3 with three enemy bees: picked up through the one-argument
	-- call the hero's pickup makes, dropped, moved and destroyed; then an allied bee, never bound.
	-- Actor.chars() is a HashSet, so the bees are compared as a sorted list of potPos:holder.
	local function potBees(): string
		local out = {}
		for _, c in J.Actor.chars() do
			if Class.isA(c, J.Bee) then
				local h = c:potHolderID()
				table.insert(out, c:potPos() .. ":" .. (h == A.hero:id() and "H" or tostring(h)))
			end
		end
		table.sort(out)
		return table.concat(out, ",")
	end
	for q = 1, 4 do
		world()
		local at = A.hero.pos
		local n = if q == 4 then 1 else 3
		for b = 0, n - 1 do
			local bee = Class.make(J.Bee)
			bee:spawn(1)
			bee.pos = 3 + b + 3 * W
			if q == 4 then
				bee.alignment = J.Char.Alignment.ALLY
			end
			bee:setPotInfo(at, nil)
			J.Actor.add(bee)
		end
		local pot = Class.make(J.Honeypot.ShatteredPot)
		pot:quantity(if q == 4 then 1 else q)
		local picked = pot:doPickUp(A.hero)
		table.insert(got, line("XP", q, "pickup", picked, potBees()))
		pot:dropPot(A.hero, 9 + 9 * W)
		table.insert(got, line("XP", q, "drop", potBees()))
		pot:movePot(9 + 9 * W, 10 + 9 * W)
		table.insert(got, line("XP", q, "move", potBees()))
		pot:destroyPot(10 + 9 * W)
		table.insert(got, line("XP", q, "destroy", potBees()))
		log("xp" .. q)
	end

	-- CorpseDust picked up: the spawner's first wraith (the original throws at its fade-in, before
	-- the spawn power is spent, so the power is compared before the spawn only)
	world()
	A.seeAll()
	Random.pushGenerator(9)
	local dust = Class.make(J.CorpseDust)
	dust:doPickUp(A.hero)
	local sp = A.hero:buff(J.CorpseDust.DustGhostSpawner)
	local before = sp.spawnPower
	local i = 0
	while i < 6 and A.level.mobs:isEmpty() do
		before = sp.spawnPower + 1
		sp:act()
		i += 1
	end
	local wr = ""
	for _, mob in A.level.mobs do
		wr ..= oname(mob) .. ":" .. A.str(mob.pos) .. ","
	end
	table.insert(got, line("XD", A.str(before) .. ",", "EX", wr))
	Random.popGenerator()
	log("xd")
	local Spawner = J.CorpseDust.DustGhostSpawner
	local s2 = Class.make(Spawner)
	s2.spawnPower = 3
	local sb = Class.make(J.Bundle)
	s2:storeInBundle(sb)
	local s3 = Class.make(Spawner)
	s3:restoreFromBundle(A.reread(sb))
	table.insert(got, line("XDB", sb:toString(), s3.spawnPower, s3.revivePersists))

	-- TengusMask chosen
	world()
	Random.pushGenerator(10)
	local mask = Class.make(J.TengusMask)
	collect(mask)
	Item.curUser = A.hero
	mask:choose(J.HeroSubClass.GLADIATOR)
	local hero = A.hero
	table.insert(
		got,
		line("XK", hero.subClass:name(), hero.talents:size(), hero.talents:get(2):size(), heroState(), Random.Int(1000))
	)
	Random.popGenerator()
	log("xk")

	-- Amulet picked up the first time
	world()
	J.Statistics.amuletObtained = false
	Class.make(J.Amulet):doPickUp(A.hero)
	table.insert(got, line("XY", J.Statistics.amuletObtained, heroState()))
	log("xy")

	-- DwarfToken picked up with no quest
	world()
	Class.make(J.DwarfToken):doPickUp(A.hero)
	table.insert(got, line("XW", heroState()))
	log("xw")

	-- TengusMask picked up: Item.doPickUp(hero) is doPickUp(hero, hero.pos), one call, so the
	-- override validates mastery once. The oracle cannot see it (the port's Badges validates
	-- nothing yet, docs/PORTING.md section 9), so the calls are counted here.
	world()
	local mastery = 0
	local validate = J.Badges.validateMastery
	J.Badges.validateMastery = function()
		mastery += 1
	end
	local maskPicked = Class.make(J.TengusMask):doPickUp(A.hero)
	J.Badges.validateMastery = validate
	A.check(maskPicked and mastery == 1, "TengusMask:doPickUp(hero) validated mastery " .. mastery .. " times")
	table.clear(A.LOG)

	-- EscapeCrystal storing the hero's belongings and giving them back
	world()
	local Dungeon = J.Dungeon
	collect(Class.make(J.WornShortsword))
	collect(Class.make(J.Torch))
	Dungeon.gold = 123
	Dungeon.energy = 45
	local crystal = Class.make(J.EscapeCrystal)
	crystal:storeHeroBelongings(A.hero)
	table.insert(got, line("XC", "stored", heroState(), A.bundleOf(crystal)))
	local cb = Class.make(J.Bundle)
	cb:put("item", crystal)
	local back = A.reread(cb):get("item")
	back:restoreHeroBelongings(A.hero, Class.make(J.DarkGold))
	local inv = ""
	for _, it in A.hero.belongings.backpack.items do
		inv ..= itemState(it) .. ","
	end
	table.insert(got, line("XC", "restored", heroState(), inv, back.storedItems == nil))
	log("xc")
	expect(
		canonLines(A.wantExact({ "XH", "XP", "XD", "XDB", "XK", "XY", "XW", "XC" }, els)),
		canonLines(got),
		"bee to crystal"
	)
end)

return tests
