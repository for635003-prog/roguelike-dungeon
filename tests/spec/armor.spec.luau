-- The armors give the original's results: every A*, CU*, CV*, R, RI and RU line of
-- tests/fixtures/armor.txt, printed by tools/oracle/ArmorOracle.java from the original compiled
-- headless (bash tools/oracle/run-armor.sh), is rebuilt here from the same calls on the port: for
-- Cloth, Leather, Mail, Scale, Plate and the six class armors, the fields, DRMin, DRMax and STRReq
-- for levels 0 to 12, and value, name, title, info, save, actions and status in eleven states
-- (fresh, identified, upgraded twice, cursed, inscribed, curse-inscribed known and unknown, both
-- augments, curse infusion with mastery at +7, hardened); evasion and speed factors for the hero
-- at 8, 10 and 13 strength and for another char; ClassArmor.upgrade for every hero class;
-- random() under 20 seeds per tier; inscribe() and the Glyph.random* draws under 20 seeds; and
-- upgrade() losing or keeping glyphs, curses and hardening at +2 to +9 under 4 seeds each.
--
-- The world is tests/lib/armor_world.luau's (the oracle's level, hero and chars). Not reached
-- headless on either side: equipping (Armor.doEquip and ClassArmor's windows need the scene), the
-- warrior's seal (BrokenSeal is the hero package's), ClassArmor's abilities and its Charger, which
-- acts only in a running game.
local A = require("../lib/armor_world")
local J, Class = A.J, A.Class
local line, fb, esc, cname, gname = A.line, A.fb, A.esc, A.cname, A.gname
local want, expect, canonLines, world = A.want, A.expect, A.canonLines, A.world

local tests = {}

local function classesOf(tag: string): { any }
	local out = {}
	for _, l in want({ tag }) do
		table.insert(out, Class.byName(A.PKG .. A.words(l)[2]))
	end
	return out
end

local function statLines(got: { string }, a: any, c: string, st: string)
	table.insert(got, line("ASM", c, st, a:level(), a:DRMin(), a:DRMax(), a:STRReq()))
	table.insert(got, line("AV", c, st, a:value()))
	table.insert(got, line("AN", c, st, esc(a:name())))
	table.insert(got, line("AT", c, st, esc(a:title())))
	table.insert(got, line("AI", c, st, esc(a:info())))
	table.insert(got, line("AB", c, st, A.bundleOf(a)))
	table.insert(got, line("AA", c, st, A.joined(a:actions(A.hero))))
	table.insert(got, line("AS", c, st, esc(a:status())))
end

tests["every armor: fields, numbers by level, value, text, save and actions"] = A.env(function()
	local Armor = J.Armor
	local got = {}
	for _, cl in classesOf("A") do
		world()
		local a = Class.make(cl)
		local c = cname(cl)
		table.insert(
			got,
			line(
				"A",
				c,
				a:image(),
				a.tier,
				a.bones,
				a.levelKnown,
				a.cursedKnown,
				a.unique,
				a.stackable,
				a:defaultAction(),
				a:isUpgradable(),
				a:isIdentified()
			)
		)
		for lvl = 0, 12 do
			table.insert(got, line("AL", c, lvl, a:DRMin(lvl), a:DRMax(lvl), a:STRReq(lvl)))
		end
		table.insert(got, line("AM", c, a:DRMin(), a:DRMax(), a:STRReq()))
		statLines(got, a, c, "u")
		a:identify()
		statLines(got, a, c, "k")
		a:upgrade()
		a:upgrade()
		statLines(got, a, c, "up")

		a = Class.make(cl)
		a.cursed = true
		a.cursedKnown = true
		statLines(got, a, c, "c")

		a = Class.make(cl)
		a:inscribe(Class.make(J.Swiftness))
		a:identify()
		statLines(got, a, c, "g")

		a = Class.make(cl)
		a:inscribe(Class.make(J.Bulk))
		a.cursed = true
		a.cursedKnown = true
		statLines(got, a, c, "cg")

		a = Class.make(cl)
		a:inscribe(Class.make(J.Bulk))
		a.cursed = true
		a.cursedKnown = false
		statLines(got, a, c, "cgu")

		a = Class.make(cl)
		a.augment = Armor.Augment.EVASION
		a:identify()
		statLines(got, a, c, "ev")

		a = Class.make(cl)
		a.augment = Armor.Augment.DEFENSE
		a:identify()
		statLines(got, a, c, "df")

		a = Class.make(cl)
		a:inscribe(Class.make(J.Bulk))
		a.cursed = true
		a.curseInfusionBonus = true
		a.masteryPotionBonus = true
		a:level(7)
		a:identify()
		statLines(got, a, c, "ci")

		a = Class.make(cl)
		a.glyphHardened = true
		a:identify()
		statLines(got, a, c, "hd")
		A.log("A " .. c, got)
	end
	local tags = { "A", "AL", "AM", "ASM", "AV", "AN", "AT", "AI", "AB", "AA", "AS" }
	expect(canonLines(want(tags, { "A" })), canonLines(got), "armor stats")
end)

tests["evasion and speed factors: the hero at three strengths and another char"] = A.env(function()
	local Armor = J.Armor
	local got = {}
	for _, cl in classesOf("A") do
		world()
		local t = A.tchar(J.Char.Alignment.ALLY, A.A_POS)
		for _, lvl in { 0, 3 } do
			for _, aug in Armor.Augment.values() do
				local a = Class.make(cl)
				a:level(lvl)
				a.augment = aug
				for _, s in { 8, 10, 13 } do
					A.hero._STR = s
					table.insert(
						got,
						line(
							"AE",
							cname(cl),
							lvl,
							aug:name(),
							"h" .. s,
							fb(a:evasionFactor(A.hero, 10)),
							fb(a:speedFactor(A.hero, 1))
						)
					)
				end
				table.insert(
					got,
					line("AE", cname(cl), lvl, aug:name(), "t", fb(a:evasionFactor(t, 10)), fb(a:speedFactor(t, 1)))
				)
			end
		end
	end
	expect(want({ "AE" }), got, "evasion and speed")
end)

tests["ClassArmor.upgrade for every hero class"] = A.env(function()
	local Armor = J.Armor
	local ClassArmor = J.ClassArmor
	local got = {}
	for _, hc in A.HERO_CLASSES do
		world()
		A.hero.heroClass = J.HeroClass[hc]
		local m = Class.make(J.MailArmor)
		m:level(2)
		m:inscribe(Class.make(J.Thorns))
		m.augment = Armor.Augment.DEFENSE
		m.glyphHardened = true
		m:identify()
		local ca = ClassArmor.upgrade_(A.hero, m)
		table.insert(
			got,
			line(
				"CU",
				hc,
				cname(Class.of(ca)),
				ca:level(),
				ca.tier,
				ca.augment:name(),
				gname(ca.glyph),
				ca.glyphHardened,
				ca.cursed,
				ca.levelKnown,
				ca.cursedKnown,
				fb(ca.charge),
				esc(ca:status()),
				ca:value()
			)
		)
		table.insert(got, line("CUB", hc, A.bundleOf(ca)))
		table.insert(got, line("CUN", hc, esc(ca:name()), esc(ca:info())))
	end
	world()
	A.hero.heroClass = J.HeroClass.WARRIOR
	local s = Class.make(J.ScaleArmor)
	s:level(1)
	s:inscribe(Class.make(J.Stench))
	s.cursed = true
	local ca = ClassArmor.upgrade_(A.hero, s)
	table.insert(
		got,
		line(
			"CV",
			cname(Class.of(ca)),
			ca:level(),
			ca.tier,
			gname(ca.glyph),
			ca.cursed,
			ca.levelKnown,
			ca.cursedKnown,
			esc(ca:name()),
			esc(ca:info())
		)
	)
	table.insert(got, line("CVB", A.bundleOf(ca)))
	A.log("CU", got)
	local tags = { "CU", "CUB", "CUN", "CV", "CVB" }
	expect(canonLines(want(tags, { "CU" })), canonLines(got), "ClassArmor.upgrade")
end)

tests["random(): level, curse and glyph under 20 seeds per tier"] = A.env(function()
	local Random = J.Random
	local got = {}
	local tiers = {}
	for _, l in want({ "R" }) do
		local c = A.words(l)[2]
		if tiers[#tiers] ~= c then
			table.insert(tiers, c)
		end
	end
	for _, c in tiers do
		local cl = Class.byName(A.PKG .. c)
		world()
		for seed = 1, 20 do
			local a = Class.make(cl)
			Random.pushGenerator(seed)
			a:random()
			local nxt = Random.Int(1000)
			Random.popGenerator()
			table.insert(got, line("R", c, seed, a:level(), a.cursed, gname(a.glyph), nxt))
		end
	end
	expect(want({ "R" }), got, "random()")
end)

tests["inscribe() and the Glyph.random draws under 20 seeds"] = A.env(function()
	local Random = J.Random
	local Glyph = J.Armor.Glyph
	local got = {}
	world()
	for seed = 1, 20 do
		local a = Class.make(J.LeatherArmor)
		Random.pushGenerator(seed)
		a:inscribe()
		local g1 = gname(a.glyph)
		a:inscribe()
		local g2 = gname(a.glyph)
		local g3 = gname(Glyph.randomCurse())
		local g4 = gname(Glyph.random(J.Swiftness, J.Flow))
		local g5 = gname(Glyph.randomRare(J.Affection, J.AntiMagic, J.Thorns))
		local g6 = gname(Glyph.randomCurse(J.Bulk))
		local nxt = Random.Int(1000)
		Random.popGenerator()
		table.insert(got, line("RI", seed, g1, g2, g3, g4, g5, g6, nxt))
	end
	expect(want({ "RI" }), got, "inscribe")
end)

tests["upgrade(): glyphs, curses and hardening kept or lost at +2 to +9"] = A.env(function()
	local Random = J.Random
	local got = {}
	for _, kind in { "good", "curse", "hard", "none", "plain" } do
		world()
		for lvl = 2, 9 do
			for seed = 1, 4 do
				local a = Class.make(J.LeatherArmor)
				a:level(lvl)
				if kind == "good" or kind == "hard" then
					a:inscribe(Class.make(J.Swiftness))
				end
				if kind == "hard" then
					a.glyphHardened = true
				end
				if kind == "curse" then
					a:inscribe(Class.make(J.AntiEntropy))
					a.cursed = true
				end
				Random.pushGenerator(seed)
				if kind == "none" then
					a:upgrade(true)
				else
					a:upgrade()
				end
				local nxt = Random.Int(1000)
				Random.popGenerator()
				table.insert(
					got,
					line("RU", kind, lvl, seed, a:level(), gname(a.glyph), a.glyphHardened, a.cursed, nxt)
				)
			end
		end
	end
	expect(want({ "RU" }), got, "upgrade")
end)

tests.__cleanup = A.cleanup

return tests
