-- The trinkets give the original's results: every H*, T*, F*, CL, C*, S* line of
-- tests/fixtures/trinkets_misc.txt, printed by tools/oracle/TrinketsMiscOracle.java from the
-- original compiled headless (bash tools/oracle/run-trinkets-misc.sh), is rebuilt here from the
-- same calls on the port: every static hook other packages call, with no hero, with no trinket
-- held, at levels -2 to 4 and with all seventeen trinkets held at 0 to 3 (and VialOfBlood's heal cap
-- for five max HPs); each trinket's fields, upgrade cost, energy value, name, desc, info and save
-- unknown, known and at levels 1 to 3, and a save read back; MossyClump's and TrapMechanism's level
-- feelings under four run seeds, saved and restored mid-way; ThirteenLeafClover's damage rolls
-- under ten seeds; ChaoticCenser's tracker acting with no censer and at each level, and its gas
-- under five seeds for four targets at each level; ShardOfOblivion's loot multiplier for five
-- sets of unidentified gear at each level, its trackers and its identify selector.
--
-- ChaoticCenser's gas tables are HashMaps keyed by Class, which Java iterates in identity-hash
-- order (docs/PORTING.md section 8): which gas a draw names, and so its quantity, cannot match,
-- so a CG line is compared without them (the cell, the turn and the draws are the original's).
local A = require("../lib/tm_world")
local J, Class = A.J, A.Class
local line, fb, esc, oname, joined = A.line, A.fb, A.esc, A.oname, A.joined
local want, expect, canonLines, world, hold = A.want, A.expect, A.canonLines, A.world, A.hold

local tests = {}

local TRINKETS = {
	"ChaoticCenser",
	"CrackedSpyglass",
	"DimensionalSundial",
	"ExoticCrystals",
	"EyeOfNewt",
	"FerretTuft",
	"MimicTooth",
	"MossyClump",
	"ParchmentScrap",
	"PetrifiedSeed",
	"RatSkull",
	"SaltCube",
	"ShardOfOblivion",
	"ThirteenLeafClover",
	"TrapMechanism",
	"VialOfBlood",
	"WondrousResin",
}

local function heldHooks(tag: string, state: any): string
	return line(
		tag,
		state,
		fb(J.CrackedSpyglass.extraLootChance()),
		fb(J.DimensionalSundial.enemySpawnMultiplierDaytime()),
		fb(J.DimensionalSundial.enemySpawnMultiplierNighttime()),
		fb(J.ExoticCrystals.consumableExoticChance()),
		fb(J.ExoticCrystals.extraConsumableChance()),
		fb(J.EyeOfNewt.visionRangeMultiplier()),
		J.EyeOfNewt.mindVisionRange(),
		fb(J.FerretTuft.evasionMultiplier()),
		fb(J.MimicTooth.mimicChanceMultiplier()),
		fb(J.MimicTooth.ebonyMimicChance()),
		J.MimicTooth.stealthyMimics(),
		fb(J.MossyClump.overrideNormalLevelChance()),
		fb(J.ParchmentScrap.enchantChanceMultiplier()),
		fb(J.ParchmentScrap.curseChanceMultiplier()),
		fb(J.PetrifiedSeed.grassLootMultiplier()),
		fb(J.PetrifiedSeed.stoneInsteadOfSeedChance()),
		fb(J.RatSkull.exoticChanceMultiplier()),
		fb(J.SaltCube.hungerGainMultiplier()),
		fb(J.SaltCube.healthRegenMultiplier()),
		fb(J.ThirteenLeafClover.alterHeroDamageChance()),
		fb(J.TrapMechanism.overrideNormalLevelChance()),
		fb(J.TrapMechanism.revealHiddenTrapChance()),
		fb(J.VialOfBlood.totalHealMultiplier()),
		J.VialOfBlood.maxHealPerTurn(),
		J.VialOfBlood.delayBurstHealing(),
		J.VialOfBlood.bloodVialLevel(),
		fb(J.WondrousResin.positiveCurseEffectChance()),
		fb(J.WondrousResin.extraCurseEffectChance()),
		J.ChaoticCenser.averageTurnsUntilGas(),
		J.ShardOfOblivion.passiveIDDisabled(),
		fb(J.ShardOfOblivion.lootChanceMultiplier())
	)
end

local function levelHooks(l: number): string
	return line(
		"HL",
		l,
		fb(J.CrackedSpyglass.extraLootChance(l)),
		fb(J.DimensionalSundial.enemySpawnMultiplierDaytime(l)),
		fb(J.DimensionalSundial.enemySpawnMultiplierNighttime(l)),
		fb(J.ExoticCrystals.consumableExoticChance(l)),
		fb(J.ExoticCrystals.extraConsumableChance(l)),
		fb(J.EyeOfNewt.visionRangeMultiplier(l)),
		J.EyeOfNewt.mindVisionRange(l),
		fb(J.FerretTuft.evasionMultiplier(l)),
		fb(J.MimicTooth.mimicChanceMultiplier(l)),
		fb(J.MimicTooth.ebonyMimicChance(l)),
		fb(J.MossyClump.overrideNormalLevelChance(l)),
		fb(J.ParchmentScrap.enchantChanceMultiplier(l)),
		fb(J.ParchmentScrap.curseChanceMultiplier(l)),
		fb(J.PetrifiedSeed.grassLootMultiplier(l)),
		fb(J.PetrifiedSeed.stoneInsteadOfSeedChance(l)),
		fb(J.RatSkull.exoticChanceMultiplier(l)),
		fb(J.SaltCube.hungerGainMultiplier(l)),
		fb(J.SaltCube.healthRegenMultiplier(l)),
		fb(J.ThirteenLeafClover.alterHeroDamageChance(l)),
		fb(J.TrapMechanism.overrideNormalLevelChance(l)),
		fb(J.TrapMechanism.revealHiddenTrapChance(l)),
		fb(J.VialOfBlood.totalHealMultiplier(l)),
		J.VialOfBlood.maxHealPerTurn(l),
		fb(J.WondrousResin.positiveCurseEffectChance(l)),
		fb(J.WondrousResin.extraCurseEffectChance(l)),
		J.ChaoticCenser.averageTurnsUntilGas(l),
		fb(J.ShardOfOblivion.lootChanceMultiplier(l))
	)
end

tests["the hooks with no hero, no trinket, at each level and held"] = A.env(function()
	local got = {}
	J.Dungeon.hero = nil
	table.insert(got, heldHooks("HN", "nohero"))
	world()
	table.insert(got, heldHooks("HN", "none"))
	local WondrousResin = J.WondrousResin
	WondrousResin.forcePositive = true
	table.insert(
		got,
		line("HF", fb(WondrousResin.positiveCurseEffectChance()), fb(WondrousResin.positiveCurseEffectChance(0)))
	)
	WondrousResin.forcePositive = false
	for l = -2, 4 do
		table.insert(got, levelHooks(l))
	end
	for l = 0, 3 do
		world()
		for _, n in TRINKETS do
			local t = Class.make(J[n])
			t:level(l)
			hold(t)
		end
		table.insert(got, heldHooks("HH", l))
	end
	local Vial = J.VialOfBlood
	for _, ht in { 1, 20, 37, 100, 999 } do
		world()
		A.hero.HT = ht
		table.insert(
			got,
			line(
				"HV",
				ht,
				Vial.maxHealPerTurn(),
				Vial.maxHealPerTurn(0),
				Vial.maxHealPerTurn(1),
				Vial.maxHealPerTurn(2),
				Vial.maxHealPerTurn(3),
				Vial.maxHealPerTurn(7)
			)
		)
	end
	expect(want({ "HN", "HF", "HL", "HH", "HV" }), got, "hooks")
end)

local function trinketLines(got: { string }, t: any, st: string)
	local c = oname(t)
	local hero = A.hero
	table.insert(
		got,
		line(
			"TS",
			c,
			st,
			t:image(),
			t:upgradeEnergyCost(),
			t:energyVal(),
			t:value(),
			t:isIdentified(),
			t.levelKnown,
			t.cursedKnown,
			t.unique,
			t.stackable,
			t:isUpgradable(),
			t:level(),
			t:buffedLvl(),
			t:defaultAction(),
			joined(t:actions(hero))
		)
	)
	table.insert(got, line("TN", c, st, esc(t:name())))
	table.insert(got, line("TD", c, st, esc(t:desc())))
	table.insert(got, line("TI", c, st, esc(t:info())))
	table.insert(got, line("TB", c, st, A.bundleOf(t)))
end

tests["every trinket: fields, cost, text and save"] = A.env(function()
	local got = {}
	for _, n in TRINKETS do
		world()
		local t = Class.make(J[n])
		trinketLines(got, t, "u")
		t:identify()
		trinketLines(got, t, "k")
		for l = 1, 3 do
			t:level(l)
			trinketLines(got, t, "L" .. l)
		end
		local b = Class.make(J.Bundle)
		b:put("item", t)
		local back = A.reread(b):get("item")
		table.insert(got, line("TR", oname(t), oname(back), back.levelKnown, back.cursedKnown, A.bundleOf(back)))
		A.log(oname(t), got)
	end
	world()
	local p = Class.make(J.Trinket.PlaceHolder)
	trinketLines(got, p, "p")
	table.insert(got, line("TP", p:isSimilar(Class.make(J.RatSkull)), p:isSimilar(Class.make(J.TrinketCatalyst))))
	A.log("ph", got)
	local els = {}
	for _, n in TRINKETS do
		table.insert(els, "items.trinkets." .. n)
	end
	table.insert(els, "ph")
	expect(canonLines(A.wantExact({ "TS", "TN", "TD", "TI", "TB", "TR", "TP" }, els)), canonLines(got), "trinkets")
end)

tests["the level feelings of MossyClump and TrapMechanism"] = A.env(function()
	local got = {}
	for _, seed in { 1, 2, 42, 5429503678975 } do
		for k = 0, 1 do
			world()
			J.Dungeon.seed = seed
			local cls = if k == 0 then J.MossyClump else J.TrapMechanism
			local t = Class.make(cls)
			hold(t)
			local s = ""
			for _ = 1, 8 do
				s ..= cls.getNextFeeling():name() .. ","
			end
			table.insert(got, line("FE", seed, oname(t), s, A.bundleOf(t)))
			local b = Class.make(J.Bundle)
			b:put("item", t)
			local back = A.reread(b):get("item")
			A.hero.belongings.backpack.items:remove(t)
			hold(back)
			local r = ""
			for _ = 1, 5 do
				r ..= cls.getNextFeeling():name() .. ","
			end
			table.insert(got, line("FR", seed, oname(t), r, A.bundleOf(back)))
		end
	end
	world()
	table.insert(got, line("FN", J.MossyClump.getNextFeeling():name(), J.TrapMechanism.getNextFeeling():name()))
	expect(canonLines(want({ "FE", "FR", "FN" })), canonLines(got), "feelings")
end)

tests["ThirteenLeafClover's damage rolls under seeds"] = function()
	local Random = J.Random
	local got = {}
	for seed = 0, 9 do
		Random.pushGenerator(seed)
		local s = ""
		for _ = 1, 6 do
			s ..= J.ThirteenLeafClover.alterDamageRoll(3, 9) .. ","
		end
		s ..= Random.Int(1000)
		Random.popGenerator()
		table.insert(got, line("CL", seed, s))
	end
	expect(want({ "CL" }), got, "clover")
end

local W = A.W

tests["ChaoticCenser's tracker and its gas"] = A.env(function()
	local Random = J.Random
	local Censer = J.ChaoticCenser
	local got = {}
	for l = -1, 3 do
		world()
		if l >= 0 then
			local c = Class.make(Censer)
			c:level(l)
			hold(c)
		end
		Random.pushGenerator(70 + l)
		local tr = J.Buff.affect(A.hero, Censer.CenserGasTracker)
		local s = ""
		for _ = 1, 12 do
			tr:act()
			s ..= A.str(tr.left) .. ":" .. A.str(fb(tr:cooldown())) .. ","
		end
		s ..= Random.Int(1000)
		Random.popGenerator()
		table.insert(got, line("CT", l, s, A.bundleOf(tr)))
		local back = Class.make(Censer.CenserGasTracker)
		local b = Class.make(J.Bundle)
		tr:storeInBundle(b)
		back:restoreFromBundle(A.reread(b))
		table.insert(got, line("CR", l, back.left))
		A.log("ct" .. l, got)
	end
	local targets = { 5 + 9 * W, 12 + 3 * W, 9 + 12 * W, 2 + 2 * W }
	for l = 0, 3 do
		for ti = 0, #targets - 1 do
			for seed = 0, 4 do
				world()
				A.seeAll()
				local c = Class.make(Censer)
				c:level(l)
				hold(c)
				local t = A.tchar(J.Char.Alignment.ENEMY, targets[ti + 1])
				t.sprite.parent = nil
				Random.pushGenerator(seed * 10 + l)
				local made = Censer.produceGas(t)
				local sp = A.hero:buff(Censer.GasSpewer)
				-- the gas and its quantity follow Java's identity-hash order (see the header)
				local spew = if sp == nil then "-" else A.str(sp.targetCell) .. ":" .. A.str(fb(sp:cooldown()))
				local after = Random.Int(1000)
				Random.popGenerator()
				table.insert(got, line("CG", l, ti, seed, made, spew, after))
				table.clear(A.LOG)
			end
		end
	end
	local wanted = {}
	for _, w in want({ "CT", "CR", "CG" }, { "ct" }) do
		local tag = string.match(w, "^CG ")
		if tag then
			local ws = A.words(w)
			if ws[6] ~= "-" then
				local parts = string.split(ws[6], ":")
				ws[6] = parts[1] .. ":" .. parts[3]
			end
			w = table.concat(ws, " ")
		end
		table.insert(wanted, w)
	end
	expect(canonLines(wanted), canonLines(got), "censer")
end)

tests["ShardOfOblivion's loot multiplier, trackers and selector"] = A.env(function()
	local Shard = J.ShardOfOblivion
	local Buff = J.Buff
	local got = {}
	for l = -1, 3 do
		for worn = 0, 4 do
			world()
			local hero = A.hero
			if l >= 0 then
				local s = Class.make(Shard)
				s:level(l)
				hold(s)
			end
			if worn >= 1 then
				hero.belongings._weapon = Class.make(J.WornShortsword)
			end
			if worn >= 2 then
				hero.belongings._armor = Class.make(J.LeatherArmor)
			end
			if worn >= 3 then
				Buff.prolong(hero, Shard.WandUseTracker, Shard.WandUseTracker.DURATION)
			end
			if worn >= 4 then
				Buff.prolong(hero, Shard.ThrownUseTracker, Shard.ThrownUseTracker.DURATION)
				hero.belongings._ring = Class.make(J.RingOfAccuracy)
			end
			table.insert(got, line("SL", l, worn, fb(Shard.lootChanceMultiplier()), Shard.passiveIDDisabled()))
		end
	end
	world()
	local hero = A.hero
	local w = Buff.prolong(hero, Shard.WandUseTracker, 50)
	local th = Buff.prolong(hero, Shard.ThrownUseTracker, 20)
	table.insert(
		got,
		line("SB", fb(w:iconFadePercent()), fb(th:iconFadePercent()), w.type:name(), th.type:name(), A.bundleOf(w))
	)
	J.Item.curUser = hero
	local ws = Class.make(J.WornShortsword)
	local la = Class.make(J.LeatherArmor)
	local sel = Shard.getIdentifySelector()
	table.insert(
		got,
		line("SS", esc(sel:textPrompt()), sel:itemSelectable(ws), sel:itemSelectable(Class.make(J.Torch)))
	)
	sel:onSelect(ws)
	sel:onSelect(la)
	sel:onSelect(nil)
	table.insert(got, line("SI", ws:isIdentified(), la:isIdentified()))
	A.log("ss", got)
	expect(canonLines(want({ "SL", "SB", "SS", "SI" }, { "ss" })), canonLines(got), "shard")
end)

return tests
