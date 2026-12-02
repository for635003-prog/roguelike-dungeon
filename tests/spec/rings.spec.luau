-- The rings give the original's results: every R*, RF*, W* and XX line of
-- tests/fixtures/rings_food_bombs.txt, printed by tools/oracle/RingsFoodBombsOracle.java from the
-- original compiled headless (bash tools/oracle/run-rings-food-bombs.sh), is rebuilt here from the
-- same calls on the port: the gems four run seeds give; every ring's fields, value, text and save
-- unknown, known, at levels -2 to 3, cursed and anonymized, and its upgrade stats at -2 to 4;
-- every static multiplier for bonuses -3 to 10; random() and the curse that upgrade() lifts under
-- 20 seeds per ring; each ring worn at +0, +2 and -2, with a second ring, EnhancedRings and
-- MagicImmune (the bonuses, the Char multipliers, RingOfMight's strength and HP, RingOfElements'
-- resistances, the info); identification by experience; RingOfForce's unarmed damage and weapon
-- bonus under seeds for six strength and ring pairs, its Duelist text and actions, the brawler's
-- stance and the unarmed checks; RingOfWealth's consumable and equipment draws by level and its
-- bonus drops over 60 kills under four ring set-ups.
--
-- The world is tests/lib/rfb_world.luau's. What the port cannot make yet is left out where the
-- original made it: drops of classes later packages port (the artifacts) are nil on the port, so a
-- draw that names one is skipped, and a run of kills is compared up to its first such drop (the
-- artifact deck draws differently once it is reached). The exotic potions and scrolls are ported
-- and compared as they are; the XX lines (ExoticPotion.exoToReg, ExoticScroll.exoToReg) would read
-- an exotic class not ported as its regular class.
-- RingOfForce's activation for a Duelist and the stance's AttackIndicator are view calls the
-- port's stand-ins take; the original reaches the same state.
local A = require("../lib/rfb_world")
local J, Class = A.J, A.Class
local line, fb, esc, cname, oname = A.line, A.fb, A.esc, A.cname, A.oname
local want, expect, canonLines, world, gems = A.want, A.expect, A.canonLines, A.world, A.gems

local tests = {}

local RING_NAMES = {
	"RingOfAccuracy",
	"RingOfArcana",
	"RingOfElements",
	"RingOfEnergy",
	"RingOfEvasion",
	"RingOfForce",
	"RingOfFuror",
	"RingOfHaste",
	"RingOfMight",
	"RingOfSharpshooting",
	"RingOfTenacity",
	"RingOfWealth",
}

local function ringClass(n: string): any
	return J[n]
end

tests["the gems each run seed gives"] = A.env(function()
	local got = {}
	for _, seed in { 1, 2, 42, 5429503678975 } do
		world()
		gems(seed)
		for _, c in J.Generator.Category.RING.classes do
			local r = Class.make(c)
			table.insert(got, line("RL", seed, cname(c), r.gem, r:image(), esc(r:name())))
		end
		local b = Class.make(J.Bundle)
		J.Ring.save(b)
		table.insert(got, line("RLB", seed, b:toString()))
	end
	expect(canonLines(want({ "RL", "RLB" })), canonLines(got), "gems")
end)

local function ringLines(got: { string }, r: any, c: string, st: string)
	local hero = A.hero
	table.insert(
		got,
		line(
			"RS",
			c,
			st,
			r:image(),
			r.icon,
			fb(r.levelsToID),
			r:value(),
			r:isKnown(),
			r:isIdentified(),
			r:level(),
			r:buffedLvl(),
			r:soloBonus(),
			r:soloBuffedBonus(),
			r:defaultAction(),
			A.joined(r:actions(hero))
		)
	)
	table.insert(got, line("RN", c, st, esc(r:name())))
	table.insert(got, line("RT", c, st, esc(r:title())))
	table.insert(got, line("RD", c, st, esc(r:desc())))
	table.insert(got, line("RI", c, st, esc(r:info())))
	table.insert(got, line("RB", c, st, A.bundleOf(r)))
end

tests["every ring: fields, value, text, save and upgrade stats"] = A.env(function()
	local got = {}
	for _, n in RING_NAMES do
		local cl = ringClass(n)
		local c = cname(cl)
		world()
		gems(6)
		local r = Class.make(cl)
		ringLines(got, r, c, "u")
		r.cursedKnown = true
		ringLines(got, r, c, "uc")
		r:identify()
		ringLines(got, r, c, "k")
		for _, lvl in { -2, -1, 1, 3 } do
			r:level(lvl)
			ringLines(got, r, c, "L" .. lvl)
		end
		r:level(2)
		r.cursed = true
		ringLines(got, r, c, "c")
		for lvl = -2, 4 do
			r.cursed = false
			table.insert(
				got,
				line("RU", c, "n", lvl, esc(r:upgradeStat1(lvl)), esc(r:upgradeStat2(lvl)), esc(r:upgradeStat3(lvl)))
			)
			r.cursed = true
			table.insert(
				got,
				line("RU", c, "c", lvl, esc(r:upgradeStat1(lvl)), esc(r:upgradeStat2(lvl)), esc(r:upgradeStat3(lvl)))
			)
		end
		r.levelsToID = J.Jm.f32(0.4)
		if Class.isA(r, J.RingOfWealth) then
			r.triesToDrop = 3.5
			r.dropsToRare = 7
		end
		local b = Class.make(J.Bundle)
		b:put("item", r)
		local back = A.reread(b):get("item")
		table.insert(got, line("RR", c, oname(back), fb(back.levelsToID), A.bundleOf(back)))

		world()
		gems(6)
		local a = Class.make(cl)
		a:anonymize()
		ringLines(got, a, c, "a")
	end
	expect(canonLines(want({ "RS", "RN", "RT", "RD", "RI", "RB", "RU", "RR" })), canonLines(got), "ring stats")
end)

tests["the static multipliers for bonuses -3 to 10"] = function()
	local got = {}
	for b = -3, 10 do
		table.insert(
			got,
			line(
				"RM",
				b,
				fb(J.RingOfAccuracy.accuracyMultiplier(b)),
				fb(J.RingOfArcana.enchantPowerMultiplier(b)),
				fb(J.RingOfElements.elementalPowerMultiplier(b)),
				fb(J.RingOfEnergy.rechargeSpeedMultiplier(b)),
				fb(J.RingOfEvasion.evasionMultiplier(b)),
				fb(J.RingOfFuror.attackSpeedMultiplier(b)),
				fb(J.RingOfHaste.speedMultiplier(b)),
				fb(J.RingOfMight.HTMultiplier(b)),
				J.RingOfMight.strengthBonus(b),
				J.RingOfSharpshooting.levelDamageBonus(b),
				fb(J.RingOfSharpshooting.durabilityMultiplier(b)),
				fb(J.RingOfTenacity.maxDamageMultiplier(b)),
				fb(J.RingOfWealth.dropChanceMultiplier(b)),
				fb(J.RingOfTenacity.effectiveDamageMultiplier(b, 0)),
				fb(J.RingOfTenacity.effectiveDamageMultiplier(b, 0.25)),
				fb(J.RingOfTenacity.effectiveDamageMultiplier(b, J.Jm.f32(0.37))),
				fb(J.RingOfTenacity.effectiveDamageMultiplier(b, 1))
			)
		)
	end
	expect(want({ "RM" }), got, "multipliers")
end

tests["random() and the curse upgrade() lifts, under seeds"] = A.env(function()
	local Random = J.Random
	local got = {}
	world()
	gems(6)
	for _, n in RING_NAMES do
		local cl = ringClass(n)
		for seed = 0, 19 do
			Random.pushGenerator(seed)
			local r = Class.make(cl)
			r:random()
			local lvl = r:level()
			local cursed = r.cursed
			r.cursed = true
			r:upgrade()
			local c1 = r.cursed
			r:upgrade(2)
			table.insert(got, line("RX", cname(cl), seed, lvl, cursed, c1, r.cursed, r:level()))
			Random.popGenerator()
		end
	end
	expect(want({ "RX" }), got, "random")
end)

-- the multiplier a ring's statics give for a char (the oracle's charStat)
local function charStat(n: string, ch: any): string
	local hero = A.hero
	local function s(...: any): string
		local parts = table.pack(...)
		local out = {}
		for i = 1, parts.n do
			out[i] = A.str(parts[i])
		end
		return table.concat(out, ",")
	end
	if n == "RingOfAccuracy" then
		return s(fb(J.RingOfAccuracy.accuracyMultiplier(ch)))
	elseif n == "RingOfArcana" then
		return s(fb(J.RingOfArcana.enchantPowerMultiplier(ch)))
	elseif n == "RingOfElements" then
		local E = J.RingOfElements
		return s(
			fb(E.elementalPowerMultiplier(ch)),
			fb(E.resist(ch, J.Burning)),
			fb(E.resist(ch, J.ToxicGas)),
			fb(E.resist(ch, J.Bless)),
			fb(ch:resist(J.Burning))
		)
	elseif n == "RingOfEnergy" then
		return s(fb(J.RingOfEnergy.rechargeSpeedMultiplier(ch)))
	elseif n == "RingOfEvasion" then
		return s(fb(J.RingOfEvasion.evasionMultiplier(ch)))
	elseif n == "RingOfFuror" then
		return s(fb(J.RingOfFuror.attackSpeedMultiplier(ch)))
	elseif n == "RingOfHaste" then
		return s(fb(J.RingOfHaste.speedMultiplier(ch)))
	elseif n == "RingOfMight" then
		return s(J.RingOfMight.strengthBonus(ch), fb(J.RingOfMight.HTMultiplier(ch)), hero:STR(), hero.HT)
	elseif n == "RingOfSharpshooting" then
		return s(J.RingOfSharpshooting.levelDamageBonus(ch), fb(J.RingOfSharpshooting.durabilityMultiplier(ch)))
	elseif n == "RingOfTenacity" then
		return s(fb(J.RingOfTenacity.maxDamageMultiplier(ch)), fb(J.RingOfTenacity.effectiveDamageMultiplier(ch)))
	elseif n == "RingOfWealth" then
		return s(fb(J.RingOfWealth.dropChanceMultiplier(ch)))
	end
	return "-"
end

local function wornLine(got: { string }, n: string, st: string, r: any)
	local hero = A.hero
	local Ring = J.Ring
	local bc = r.buffClass
	table.insert(
		got,
		line(
			"RW",
			cname(ringClass(n)),
			st,
			Ring.getBonus(hero, bc),
			Ring.getBuffedBonus(hero, bc),
			r:combinedBonus(hero),
			r:combinedBuffedBonus(hero),
			charStat(n, hero),
			r:isEquipped(hero)
		)
	)
	table.insert(got, line("RWI", cname(ringClass(n)), st, esc(r:info())))
end

tests["rings worn: bonuses, multipliers for the hero, info"] = A.env(function()
	local got = {}
	for _, n in RING_NAMES do
		local cl = ringClass(n)
		for _, lvl in { 0, 2, -2 } do
			world()
			gems(6)
			local hero = A.hero
			hero.HP = 7
			hero.HT = 20
			local r = Class.make(cl)
			r:identify()
			r:level(lvl)
			r.cursed = lvl < 0
			local st = "L" .. lvl
			wornLine(got, n, st .. "-off", r)
			hero.belongings._ring = r
			r:activate(hero)
			hero:updateHT(false)
			wornLine(got, n, st .. "-on", r)
			local r2 = Class.make(cl)
			r2:identify()
			r2:level(1)
			hero.belongings._misc = r2
			r2:activate(hero)
			hero:updateHT(false)
			wornLine(got, n, st .. "-two", r)
			J.Buff.affect(hero, J.EnhancedRings, 10)
			hero:updateHT(false)
			wornLine(got, n, st .. "-enh", r)
			J.Buff.affect(hero, J.MagicImmune, 5)
			hero:updateHT(false)
			wornLine(got, n, st .. "-immune", r)
		end
	end
	for _, n in { "RingOfHaste", "RingOfMight" } do
		world()
		gems(6)
		local hero = A.hero
		local r = Class.make(ringClass(n))
		local c = cname(ringClass(n))
		r:onHeroGainExp(J.Jm.f32(0.6), hero)
		table.insert(got, line("RE", c, "off", fb(r.levelsToID), r:isIdentified()))
		hero.belongings._ring = r
		r:activate(hero)
		r:onHeroGainExp(J.Jm.f32(0.6), hero)
		table.insert(got, line("RE", c, "on", fb(r.levelsToID), r:isIdentified()))
		r:onHeroGainExp(J.Jm.f32(0.6), hero)
		table.insert(got, line("RE", c, "on2", fb(r.levelsToID), r:isIdentified(), r:isKnown()))
		A.log("RE" .. c, got)
	end
	-- exactly at the boundary: 1 - 0.5 - 0.5 is 0, and levelsToID <= 0 identifies
	world()
	gems(6)
	local hero = A.hero
	local rb = Class.make(J.RingOfEnergy)
	local cb = cname(J.RingOfEnergy)
	hero.belongings._ring = rb
	rb:activate(hero)
	rb:onHeroGainExp(J.Jm.f32(0.5), hero)
	table.insert(got, line("RE", cb, "half", fb(rb.levelsToID), rb:isIdentified()))
	rb:onHeroGainExp(J.Jm.f32(0.5), hero)
	table.insert(got, line("RE", cb, "zero", fb(rb.levelsToID), rb:isIdentified(), rb:isKnown()))
	A.log("RE" .. cb, got)
	expect(want({ "RW", "RWI", "RE" }, { "REitems" }), got, "worn rings")
end)

tests["RingOfForce: damage, weapon bonus, the Duelist's text, the stance"] = A.env(function()
	local Random = J.Random
	local RingOfForce = J.RingOfForce
	local got = {}
	for _, cs in { { 10, 99 }, { 10, 0 }, { 14, 3 }, { 22, 2 }, { 30, 5 }, { 12, -2 } } do
		world()
		gems(6)
		local hero = A.hero
		hero._STR = cs[1]
		local st = cs[1] .. "/" .. cs[2]
		if cs[2] ~= 99 then
			local r = Class.make(RingOfForce)
			r:level(cs[2])
			r.cursed = cs[2] < 0
			hero.belongings._ring = r
			r:activate(hero)
		end
		local weps = {
			false,
			Class.make(J.Sword),
			Class.make(J.Dagger),
			Class.make(J.Greatsword),
			Class.make(J.ThrowingKnife),
			Class.make(J.Javelin),
		}
		for seed = 0, 5 do
			Random.pushGenerator(seed)
			local parts = { A.str(RingOfForce.damageRoll(hero)) }
			for _, w in weps do
				table.insert(parts, A.str(RingOfForce.armedDamageBonus(hero, if w then w else nil)))
			end
			Random.popGenerator()
			table.insert(got, line("RF", st, seed, table.concat(parts, ",")))
		end
		J.Buff.affect(hero, RingOfForce.BrawlersStance).active = true
		for seed = 0, 3 do
			Random.pushGenerator(seed)
			table.insert(got, line("RFS", st, seed, RingOfForce.damageRoll(hero)))
			Random.popGenerator()
		end
		hero:buff(RingOfForce.BrawlersStance):detach()
	end

	for _, lvl in { 0, 3, -2 } do
		for _, known in { false, true } do
			world()
			gems(6)
			local hero = A.hero
			hero.heroClass = J.HeroClass.DUELIST
			hero._STR = 13
			local r = Class.make(RingOfForce)
			r:level(lvl)
			r.cursed = lvl < 0
			if known then
				r:identify()
			end
			local st = lvl .. "/" .. tostring(known)
			table.insert(
				got,
				line(
					"RFD",
					st,
					"off",
					r:defaultAction(),
					A.joined(r:actions(hero)),
					esc(r:info()),
					esc(r:upgradeStat3(lvl)),
					esc(r:actionName(RingOfForce.AC_ABILITY, hero))
				)
			)
			r:execute(hero, RingOfForce.AC_ABILITY)
			A.log("RFD" .. st, got)
			hero.belongings._ring = r
			r:activate(hero)
			table.insert(
				got,
				line(
					"RFD",
					st,
					"on",
					r:defaultAction(),
					A.joined(r:actions(hero)),
					esc(r:info()),
					hero:buff(J.MeleeWeapon.Charger) ~= nil
				)
			)
		end
	end

	world()
	local hero = A.hero
	local s = J.Buff.affect(hero, RingOfForce.BrawlersStance)
	table.insert(got, line("RFB", "new", s.active, s.minTurnsLeft, s:icon(), A.bundleOf(s)))
	s:reset()
	A.log("RFBreset1", got)
	s.active = false
	s:reset()
	A.log("RFBreset2", got)
	table.insert(got, line("RFB", "reset", s.active, s.minTurnsLeft, s:icon()))
	for _ = 1, 49 do
		s:act()
	end
	table.insert(got, line("RFB", "act49", s.active, s.minTurnsLeft, hero:buff(RingOfForce.BrawlersStance) ~= nil))
	s.active = false
	table.insert(got, line("RFB", "off", s:icon(), A.bundleOf(s)))
	s:act()
	table.insert(got, line("RFB", "act50", s.minTurnsLeft, hero:buff(RingOfForce.BrawlersStance) ~= nil))
	local b = Class.make(J.Bundle)
	local s2 = Class.make(RingOfForce.BrawlersStance)
	s2.active = false
	s2.minTurnsLeft = 17
	b:put("b", s2)
	local s3 = A.reread(b):get("b")
	table.insert(got, line("RFB", "read", s3.active, s3.minTurnsLeft))

	world()
	hero = A.hero
	local function unarmed(tag: string)
		table.insert(
			got,
			line(
				"RFU",
				tag,
				RingOfForce.fightingUnarmed(hero),
				RingOfForce.unarmedGetsWeaponEnchantment(hero),
				RingOfForce.unarmedGetsWeaponAugment(hero)
			)
		)
	end
	unarmed("bare")
	hero.belongings._weapon = Class.make(J.Sword)
	unarmed("sword")
	local r = Class.make(RingOfForce)
	hero.belongings._ring = r
	r:activate(hero)
	J.Buff.affect(hero, RingOfForce.BrawlersStance).active = true
	unarmed("stance")
	hero:buff(RingOfForce.BrawlersStance).active = false
	unarmed("idle")

	expect(
		canonLines(want({ "RF", "RFS", "RFD", "RFB", "RFU" }, { "RFD", "RFBreset" })),
		canonLines(got),
		"RingOfForce"
	)
end)

-- ---------- RingOfWealth ----------

-- the original's exotic classes not ported yet, as the regular classes the port makes for them
local exoToReg: { [string]: string } = {}
for _, l in want({ "XX" }) do
	local w = A.words(l)
	if J.isStandIn(J.Item.classFor(A.PKG .. w[2])) then
		exoToReg[w[2]] = w[3]
	end
end

local function regular(l: string): string
	return (string.gsub(l, "%S+", function(w: string): string?
		return exoToReg[w]
	end))
end

-- whether the original's line names an item class the port has not got
local function unportedIn(l: string): boolean
	for w in string.gmatch(l, "%S+") do
		if string.match(w, "^items%.") and exoToReg[w] == nil then
			if J.isStandIn(J.Item.classFor(A.PKG .. w)) then
				return true
			end
		end
	end
	return false
end

local function itemLine(d: any): string
	if d == nil then
		return "null"
	end
	local extra = "-"
	if Class.isA(d, J.Weapon) then
		extra = oname(d.enchantment)
	end
	if Class.isA(d, J.Armor) then
		extra = oname(d.glyph)
	end
	return line(oname(d), d:quantity(), d:level(), d.cursed, d.cursedKnown, extra)
end

local function wealthWorld(depth: number, seed: number)
	world()
	J.Dungeon.depth = depth
	gems(6)
	J.Random.pushGenerator(seed)
	J.Generator.fullReset()
	J.Random.popGenerator()
end

tests["RingOfWealth: the consumable and equipment draws by level"] = A.env(function()
	local Random = J.Random
	local RingOfWealth = J.RingOfWealth
	local wanted, got = {}, {}
	local skipped = 0
	local function case(tag: string, lvl: number, seed: number, l: string, gen: (number) -> any)
		if unportedIn(l) then
			skipped += 1
			return
		end
		table.insert(wanted, regular(l))
		wealthWorld(3, 100 + seed)
		Random.pushGenerator(seed)
		local item = gen(lvl)
		table.insert(got, line(tag, lvl, seed, itemLine(item), RingOfWealth.latestDropTier))
		Random.popGenerator()
	end
	for _, l in want({ "WC" }) do
		local w = A.words(l)
		case("WC", tonumber(w[2]) :: number, tonumber(w[3]) :: number, l, RingOfWealth.genConsumableDrop)
	end
	for _, l in want({ "WE" }) do
		local w = A.words(l)
		case("WE", tonumber(w[2]) :: number, tonumber(w[3]) :: number, l, RingOfWealth.genEquipmentDrop)
	end
	A.check(skipped < 30, "most draws are compared, skipped " .. skipped)
	expect(wanted, got, "wealth draws")
end)

tests["RingOfWealth: bonus drops over a run of kills"] = A.env(function()
	local Random = J.Random
	local RingOfWealth = J.RingOfWealth
	local wanted, got = {}, {}
	-- latestDropTier is static: the oracle's runs start where its last equipment draw left it
	local we = want({ "WE" })
	local lastWords = A.words(we[#we])
	local carried = tonumber(lastWords[#lastWords]) :: number
	-- {2,4} and {4,2}: buffedLvl 3 and 5, where the second ring's cap of 2 counts (equipBonus 7,
	-- so genEquipmentDrop(6): minimum level 3). Their trackers start at 0, so the first kill
	-- gives an equipment drop before any consumable the port has not got.
	for _, cs in { { 0, 99, 1 }, { 2, 99, 2 }, { 5, 1, 3 }, { -1, 99, 4 }, { 2, 4, 6, 40 }, { 4, 2, 6, 40 } } do
		local st = cs[1] .. "/" .. cs[2]
		local kills = cs[4] or 60
		-- each run starts where the original's run before it left the tier (a run compared only
		-- up to a drop the port cannot make does not get there by itself)
		RingOfWealth.latestDropTier = carried
		for _, l in want({ "WT" }) do
			local w = A.words(l)
			if w[2] == st then
				carried = tonumber(w[#w]) :: number
			end
		end
		-- the original's lines for this set-up, up to the first drop the port cannot make
		local stop = kills
		local mine = {}
		for _, l in want({ "WD", "WT" }) do
			local w = A.words(l)
			if w[2] == st then
				local k = tonumber(w[3]) :: number
				if w[1] == "WD" and unportedIn(l) and k < stop then
					stop = k
				end
				table.insert(mine, { k = k, l = l })
			end
		end
		for _, m in mine do
			if m.k < stop then
				table.insert(wanted, regular(m.l))
			end
		end

		wealthWorld(4, 200 + cs[3])
		local hero = A.hero
		local r = Class.make(RingOfWealth)
		r:level(cs[1])
		r.cursed = cs[1] < 0
		hero.belongings._ring = r
		r:activate(hero)
		if cs[2] ~= 99 then
			local r2 = Class.make(RingOfWealth)
			r2:level(cs[2])
			hero.belongings._misc = r2
			r2:activate(hero)
		end
		if cs[4] ~= nil then
			J.Buff.affect(hero, RingOfWealth.TriesToDropTracker)
			J.Buff.affect(hero, RingOfWealth.DropsToEquipTracker)
		end
		Random.pushGenerator(cs[3])
		for k = 0, stop - 1 do
			local drops = RingOfWealth.tryForBonusDrop(hero, if k % 7 == 6 then 5 else 1)
			if drops == nil then
				table.insert(got, line("WD", st, k, "null"))
				continue
			end
			for _, d in drops do
				table.insert(got, line("WD", st, k, itemLine(d)))
			end
			local t = hero:buff(RingOfWealth.TriesToDropTracker)
			local e = hero:buff(RingOfWealth.DropsToEquipTracker)
			table.insert(
				got,
				line("WT", st, k, drops:size(), fb(t:count()), fb(e:count()), RingOfWealth.latestDropTier)
			)
		end
		Random.popGenerator()
		-- a revive keeps both counters (revivePersists), compared when the whole run was
		if stop == kills then
			for _, l in want({ "WL" }) do
				if A.words(l)[2] == st then
					table.insert(wanted, l)
				end
			end
			hero:live()
			local t = hero:buff(RingOfWealth.TriesToDropTracker)
			local e = hero:buff(RingOfWealth.DropsToEquipTracker)
			table.insert(
				got,
				line(
					"WL",
					st,
					if t == nil then "-" else A.str(fb(t:count())),
					if e == nil then "-" else A.str(fb(e:count()))
				)
			)
		end
	end
	expect(wanted, got, "wealth drops")
end)

tests.__cleanup = A.cleanup

return tests
