-- The artifacts against the original: every line of tests/fixtures/artifacts.txt, printed by
-- tools/oracle/ArtifactsOracle.java from the original compiled headless
-- (bash tools/oracle/run-artifacts.sh), is rebuilt here from the same calls on the port.
--
--   S, SI, SC, SW  all 15 artifacts at every level from 0 to their cap (reached by upgrade()):
--                  level, cap, charge, partial charge, charge cap, exp, cooldown, value, status,
--                  name, desc, info, actions; identified; cursed and known; worn by the hero
--   B, BR          the save at each level, and the save restored under a seed and saved again
--   R              Artifact.random() under seeds, with the generator's next int
--   C              charge(hero, amount) and the passive buff's act() for 40 turns on the hero,
--                  at +0, +3, +8 and +10 (or the cap below that), plain and cursed, with the next int
--   X*             Thorns.proc, the hero-level hooks (chains, horn, toolkit, armband, talisman),
--                  the armband's steal, the sandals' seeds, the spellbook's scroll index and its
--                  trimming, the hourglass' time freeze, the key's exp and tracker, the rose's ghost
--   XB, XO, XL     the chalice's heal below full HP (with the status text over the hero), the
--                  cloak's stealth turn by turn and the tome's spendCharge from set hero levels
--                  (exp, level-ups); a cloak running out of charge interrupts the hero, which asks
--                  GameScene for its cell selector, so XO stops at no charge left
--
-- What the oracle cannot reach headless (see its header): every use that waits for the hero's
-- sprite to finish an animation (prick, eat, chains, beacon, steal, scry, unlock, root, summon),
-- the windows, and GhostHero.sayAppeared (it asks Game for the scene). The sad ghost's quest is
-- restored as completed on both sides, as DriedRose's description asks Game for the scene
-- otherwise. Buff icons come from BuffIndicator, which is not ported: XF's icon is not compared.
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

local rows: { [string]: { { string } } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/artifacts.txt"), "[^\r\n]+") do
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
	return (string.match(c.__fullName, "([^%.%$]+)$"))
end

-- compares the port's values with a fixture row from column `from`
local function same(what: string, row: { string }, from: number, got: { any })
	for i = 1, select("#", table.unpack(got)) do
		local w = row[from + i - 1]
		local g = str(got[i])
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

local function sameJson(what: string, got: string, wanted: string)
	if not deepEq(serde.decode("json", got), serde.decode("json", wanted)) then
		error(`{what}: the save is\n{got}\nthe original\n{wanted}`, 2)
	end
end

local Dungeon = J.Dungeon
local Random = J.Random

local LOG = {}
J.GLog.update:add(function(text: string): boolean
	table.insert(LOG, text)
	return false
end)
local function takeLog(): string
	local s = table.concat(LOG, "|")
	table.clear(LOG)
	return s
end

J.Notes.reset()
Dungeon.challenges = 0
Dungeon.depth = 3
Dungeon.gold = 50
do
	local quest = Class.make(J.Bundle)
	local node = Class.make(J.Bundle)
	node:put("spawned", true)
	node:put("type", 1)
	node:put("given", true)
	node:put("processed", true)
	node:put("depth", 2)
	quest:put("sadGhost", node)
	J.Ghost.Quest.restoreFromBundle(quest)
end

local function make(name: string, seed: number): any
	Random.pushGenerator(seed)
	local a = Class.make(J[name])
	Random.popGenerator()
	return a
end

local function newHero(): any
	J.Actor.clear()
	local h = Class.make(J.Hero)
	h.heroClass = J.HeroClass.WARRIOR
	Dungeon.hero = h
	return h
end

-- level, levelCap, charge, partialCharge, chargeCap, exp, cooldown
local function state(a: any): string
	return `{a:level()},{a.levelCap},{a._charge},{Jm.fstr(a.partialCharge)},{a.chargeCap},{a.exp},{a.cooldown}`
end

local function save(item: any): string
	local b = Class.make(J.Bundle)
	b:put("item", item)
	return b:toString()
end

local tests = {}

tests["S, SI, SC, SW: fields and texts by level, identified, cursed and worn"] = function()
	local si, sc, sw = {}, {}, {}
	for _, r in want("SI") do
		si[r[2] .. r[3]] = r
	end
	for _, r in want("SC") do
		sc[r[2] .. r[3]] = r
	end
	for _, r in want("SW") do
		sw[r[2] .. r[3]] = r
	end
	local h = newHero()
	local last = nil
	for _, r in want("S") do
		if r[2] ~= last then
			h = newHero()
			last = r[2]
		end
		local lvl = tonumber(r[3]) :: number
		local a = make(r[2], lvl * 31 + 7)
		for _ = 1, lvl do
			a:upgrade()
		end
		local what = `{r[2]} +{lvl}`
		same(what, r, 4, {
			state(a),
			a:value(),
			a:status(),
			a:name(),
			a:desc(),
			a:info(),
			a:isIdentified(),
			a:visiblyUpgraded(),
			a:actions(h):size(),
		})
		a:identify()
		same(what .. " identified", si[r[2] .. r[3]], 4, {
			state(a),
			a:value(),
			a:status(),
			a:name(),
			a:info(),
			a:visiblyUpgraded(),
		})
		a.cursed = true
		a.cursedKnown = true
		same(what .. " cursed", sc[r[2] .. r[3]], 4, { a:value(), a:status(), a:info() })
		a.cursed = false
		h.belongings._artifact = a
		same(what .. " worn", sw[r[2] .. r[3]], 4, { a:isEquipped(h), a:desc(), a:status(), a:actions(h):size() })
		h.belongings._artifact = nil
	end
	Dungeon.hero = nil
end

tests["B, BR: saves, and a save restored under a seed"] = function()
	local br = {}
	for _, r in want("BR") do
		br[r[2] .. r[3]] = r
	end
	local last = nil
	for _, r in want("B") do
		if r[2] ~= last then
			newHero()
			last = r[2]
		end
		local lvl = tonumber(r[3]) :: number
		local a = make(r[2], lvl * 31 + 7)
		for _ = 1, lvl do
			a:upgrade()
		end
		a:identify()
		a.cursedKnown = true
		a.partialCharge = f32(0.375)
		a.exp = lvl * 3
		a.cursed = lvl == 1
		local what = `{r[2]} +{lvl}`
		same(what, r, 4, { state(a) })
		sameJson(what, save(a), r[5])

		local b = Class.make(J.Bundle)
		b:put("item", a)
		Random.pushGenerator(lvl * 101 + 7)
		local restored = b:get("item")
		local rr = br[r[2] .. r[3]]
		same(what .. " restored", rr, 4, { state(restored), restored.cursed })
		sameJson(what .. " restored", save(restored), rr[6])
		same(what .. " restored: next int", rr, 7, { Random.Int() })
		Random.popGenerator()
	end
	Dungeon.hero = nil
end

tests["R: Artifact.random() under seeds"] = function()
	newHero()
	for _, r in want("R") do
		local a = make(r[3], 7)
		Random.pushGenerator(tonumber(r[2]) :: number)
		a:random()
		same(`R {r[2]} {r[3]}`, r, 4, { a.cursed, a:level(), Random.Int() })
		Random.popGenerator()
	end
	Dungeon.hero = nil
end

local ALL = {
	"AlchemistsToolkit",
	"CapeOfThorns",
	"ChaliceOfBlood",
	"CloakOfShadows",
	"DriedRose",
	"EtherealChains",
	"HolyTome",
	"HornOfPlenty",
	"LloydsBeacon",
	"MasterThievesArmband",
	"SandalsOfNature",
	"SkeletonKey",
	"TalismanOfForesight",
	"TimekeepersHourglass",
	"UnstableSpellbook",
}

tests["C: charge(hero, amount) and the passive buff turn by turn"] = function()
	local wanted = {}
	for _, r in want("C") do
		wanted[r[2] .. r[3] .. r[4]] = r
	end
	local n = 0
	for idx, name in ALL do
		for _, lvl in { 0, 3, 8, 10 } do
			for cursed = 0, 1 do
				if cursed == 1 and name == "DriedRose" then
					continue
				end
				local h = newHero()
				Dungeon.gold = 50
				local a = make(name, 900 + lvl)
				--up to the level asked for, or the artifact's cap below it
				for _ = 1, lvl do
					if a:level() >= a.levelCap then
						break
					end
					a:upgrade()
				end
				a.cursed = cursed == 1
				a._charge = 0
				a.partialCharge = 0
				if name == "AlchemistsToolkit" then
					a.warmUpDelay = 101
				end
				h.belongings._artifact = a
				a:activate(h)
				local pb = a._passiveBuff
				Random.pushGenerator(5000 + (idx - 1) * 100 + lvl * 3 + cursed)
				local s = {}
				for step = 0, 39 do
					if step % 4 == 0 then
						a:charge(h, f32(1.37))
					else
						pb:act()
					end
					local st = state(a)
					if name == "AlchemistsToolkit" then
						st ..= "," .. Jm.fstr(a.warmUpDelay)
					end
					table.insert(s, st)
				end
				local r = wanted[name .. lvl .. cursed]
				check(r ~= nil, `no C line for {name} {lvl} {cursed}`)
				same(`C {name} +{lvl} cursed={cursed}`, r, 5, {
					table.concat(s, ";"),
					a:status(),
					Dungeon.gold,
					Jm.fstr(h:cooldown()),
					h:buff(J.Cripple) ~= nil,
					Random.Int(),
				})
				Random.popGenerator()
				n += 1
			end
		end
	end
	check(n == #want("C"), "not every C line was rebuilt")
	Dungeon.hero = nil
end

local function worn(h: any, name: string, lvl: number): any
	local a = make(name, 77)
	for _ = 1, lvl do
		a:upgrade()
	end
	h.belongings._artifact = a
	a:activate(h)
	return a
end

local function joined(n: number, f: (number) -> string, sep: string?): string
	local s = {}
	for i = 0, n - 1 do
		table.insert(s, f(i))
	end
	return table.concat(s, sep or ";")
end

tests["XT: Thorns.proc with no attacker"] = function()
	for _, r in want("XT") do
		local seed = tonumber(r[2]) :: number
		local h = newHero()
		local cape = worn(h, "CapeOfThorns", seed % 4)
		local t = h:buff(J.CapeOfThorns.Thorns)
		cape._charge = 60 + seed * 5
		Random.pushGenerator(seed * 13)
		takeLog()
		local s = joined(12, function(i)
			local d = t:proc(3 + seed + i, nil, nil)
			local out = `{d},{state(cape)}`
			if i % 3 == 2 then
				t:act()
			end
			return out
		end)
		same(`XT {seed}`, r, 3, { s, cape:status(), t:desc(), takeLog(), Random.Int() })
		Random.popGenerator()
	end
	Dungeon.hero = nil
end

tests["XC, XH, XK, XA, XF: the hero-level hooks"] = function()
	takeLog()
	do
		local h = newHero()
		local chains = worn(h, "EtherealChains", 1)
		local cr = h:buff(J.EtherealChains.chainsRecharge)
		chains._charge = 9
		local s = joined(14, function(i)
			cr:gainExp(f32(f32(0.37) + f32(i * f32(0.05))))
			return state(chains)
		end)
		same("XC", want("XC")[1], 2, { s, takeLog() })
	end
	do
		local h = newHero()
		local horn = worn(h, "HornOfPlenty", 2)
		local hr = h:buff(J.HornOfPlenty.hornRecharge)
		local s = joined(12, function()
			hr:gainCharge(f32(0.29))
			return state(horn)
		end)
		for _ = 1, 6 do
			horn:gainFoodValue(Class.make(J.Food))
			s ..= ";" .. state(horn) .. "," .. horn.storedFoodEnergy
		end
		local r = want("XH")[1]
		same("XH", r, 2, { s, takeLog() })
		sameJson("XH save", save(horn), r[4])
	end
	do
		local h = newHero()
		local kit = worn(h, "AlchemistsToolkit", 3)
		local ke = h:buff(J.AlchemistsToolkit.kitEnergy)
		local s = joined(8, function()
			ke:gainCharge(f32(0.45))
			return state(kit)
		end)
		local used = kit:consumeEnergy(3)
		local over = kit:consumeEnergy(20)
		same("XK", want("XK")[1], 2, { s, used, over, kit:availableEnergy(), state(kit), takeLog() })
	end
	do
		local h = newHero()
		local band = worn(h, "MasterThievesArmband", 4)
		local tv = h:buff(J.MasterThievesArmband.Thievery)
		local s = joined(8, function()
			tv:gainCharge(f32(0.6))
			return state(band)
		end)
		same("XA", want("XA")[1], 2, { s, takeLog() })
		local items = {
			Class.make(J.Food),
			Class.make(J.Food):quantity(3),
			Class.make(J.Sword),
			Class.make(J.Sword):upgrade(2),
			Class.make(J.MailArmor),
		}
		for _, r in want("XS") do
			local seed = tonumber(r[2]) :: number
			band._charge = 2 + seed % 5
			local it = items[seed % #items + 1]
			Random.pushGenerator(seed * 7)
			local cu = tv:chargesToUse(it)
			local sc = tv:stealChance(it)
			local ok = tv:steal(it)
			same(
				`XS {seed}`,
				r,
				3,
				{ simple(it), it:value(), cu, Jm.fstr(sc), ok, state(band), takeLog(), Random.Int() }
			)
			Random.popGenerator()
		end
	end
	do
		local h = newHero()
		local tal = worn(h, "TalismanOfForesight", 2)
		local fs_ = h:buff(J.TalismanOfForesight.Foresight)
		local s = joined(20, function(i)
			if i % 5 == 0 then
				fs_:charge(7)
			else
				fs_:act()
			end
			return state(tal)
		end)
		local r = want("XF")[1]
		same("XF", r, 2, { s })
		same("XF log", r, 4, { takeLog() })
	end
	Dungeon.hero = nil
end

tests["XN, XNR: the sandals' seeds, Naturalism.charge() and the save with seeds"] = function()
	takeLog()
	local h = newHero()
	local sandals = worn(h, "SandalsOfNature", 1)
	local nat = h:buff(J.SandalsOfNature.Naturalism)
	local s = joined(9, function()
		nat:charge()
		return state(sandals)
	end)
	local Rotberry, Sungrass = J.Rotberry.Seed, J.Sungrass.Seed
	local before = sandals:canUseSeed(Class.make(Rotberry))
	sandals.seeds:add(Rotberry)
	sandals.curSeedEffect = Sungrass
	local after = sandals:canUseSeed(Class.make(Rotberry))
	local other = sandals:canUseSeed(Class.make(Sungrass))
	local food = sandals:canUseSeed(Class.make(J.Food))
	sandals:identify()
	local r = want("XN")[1]
	same("XN", r, 2, { s, before, after, other, food, sandals:desc(), sandals:actions(h):size() })
	sameJson("XN save", save(sandals), r[9])

	local b = Class.make(J.Bundle)
	b:put("item", sandals)
	local restored = b:get("item")
	local rr = want("XNR")[1]
	same("XNR", rr, 2, { restored.seeds:size(), simple(restored.curSeedEffect) })
	sameJson("XNR save", save(restored), rr[4])
	Dungeon.hero = nil
end

tests["XU: the spellbook's scroll index by seed, and how upgrades trim it"] = function()
	for _, r in want("XU") do
		local seed = tonumber(r[2]) :: number
		newHero()
		local book = make("UnstableSpellbook", seed * 1000)
		local names = {}
		for _, k in book.scrolls do
			table.insert(names, simple(k))
		end
		local u = joined(10, function()
			book:upgrade()
			return `{book.scrolls:size()}:{book.chargeCap}`
		end)
		same(`XU {seed}`, r, 3, { table.concat(names, ","), u })
		sameJson(`XU {seed} save`, save(book), r[5])
	end
	Dungeon.hero = nil
end

tests["XG, XGR: the hourglass' time freeze, and the hourglass saved with it"] = function()
	takeLog()
	local xgr = want("XGR")
	for i, r in want("XG") do
		local variant = tonumber(r[2]) :: number
		local h = newHero()
		local glass = worn(h, "TimekeepersHourglass", variant)
		glass._charge = 2 + variant
		local timeFreeze = J.TimekeepersHourglass.timeFreeze
		local tf = Class.make(timeFreeze, glass)
		glass._activeBuff = tf
		tf:attachTo(h)
		tf:setDelayedPress(40 + variant)
		tf:setDelayedPress(41)
		tf:setDelayedPress(40 + variant)
		local saved = Class.make(J.Bundle)
		saved:put("buff", tf)
		local s = {}
		for _, t in { 0, 0.5, 1, 0.25, 1.5, 2, 1, 3 } do
			if h:buff(timeFreeze) == nil then
				break
			end
			tf:processTime(t)
			table.insert(
				s,
				`{Jm.fstr(tf.turnsToCost)},{glass._charge},{h:buff(timeFreeze) ~= nil},{glass._activeBuff ~= nil}`
			)
		end
		same(`XG {variant}`, r, 3, { table.concat(s, ";") })
		sameJson(`XG {variant} buff`, saved:toString(), r[4])
		same(`XG {variant} texts`, r, 5, { tf:desc(), tf:iconTextDisplay(), Jm.fstr(tf:iconFadePercent()), takeLog() })

		glass._activeBuff = Class.make(timeFreeze, glass)
		local gb = Class.make(J.Bundle)
		gb:put("item", glass)
		local restored = gb:get("item")
		same(`XGR {variant}`, xgr[i], 3, { simple(restored._activeBuff) })
		sameJson(`XGR {variant} save`, save(restored), xgr[i][4])
	end
	Dungeon.hero = nil
end

tests["XY: the key's exp, and the tracker of keys a floor needs"] = function()
	takeLog()
	local h = newHero()
	local key = worn(h, "SkeletonKey", 0)
	local s = joined(30, function(i)
		key:gainExp(1 + i % 7)
		return state(key)
	end)
	local kt = Class.make(J.SkeletonKey.KeyReplacementTracker)
	kt.ironKeysNeeded[3] = 2
	kt.goldenKeysNeeded[4] = 0
	kt.crystalKeysNeeded[7] = 1
	local b = Class.make(J.Bundle)
	b:put("t", kt)
	local r = want("XY")[1]
	same("XY", r, 2, { s, takeLog() })
	sameJson("XY tracker", b:toString(), r[4])
	Dungeon.hero = nil
end

tests["XR: the rose's ghost"] = function()
	takeLog()
	for _, r in want("XR") do
		local lvl = tonumber(r[2]) :: number
		local h = newHero()
		h.lvl = 3 + lvl
		local rose = worn(h, "DriedRose", lvl)
		local g = Class.make(J.DriedRose.GhostHero, rose)
		Random.pushGenerator(lvl * 3 + 1)
		local parts = {}
		local function rolls(f: () -> number)
			table.insert(
				parts,
				joined(5, function()
					return tostring(f())
				end, ",")
			)
		end
		rolls(function()
			return g:damageRoll()
		end)
		rolls(function()
			return g:drRoll()
		end)
		local sw = Class.make(J.Sword)
		sw:identify()
		local ma = Class.make(J.MailArmor)
		ma:identify()
		rose.weapon = sw
		rose.armor = ma
		rolls(function()
			return g:damageRoll()
		end)
		rolls(function()
			return g:drRoll()
		end)
		table.insert(parts, `{g:attackSkill(nil)},{Jm.fstr(g:attackDelay())},{Jm.fstr(g:speed())}`)
		g.HP = 3
		rose.ghost = g
		local st1 = rose:status()
		rose:charge(h, f32(2.5))
		local st2 = rose:status()
		g:sayBoss()
		g:sayDefeated()
		g:sayHeroKilled()
		g:sayAnhk()
		rose:identify()
		same(`XR +{lvl}`, r, 3, {
			g.HT,
			g.HP,
			g._defenseSkill,
			rose:ghostStrength(),
			table.concat(parts, ";"),
			st1,
			st2,
			rose:desc(),
			rose:value(),
			takeLog(),
		})
		sameJson(`XR +{lvl} save`, save(rose), r[13])
		same(`XR +{lvl} next int`, r, 14, { Random.Int() })
		Random.popGenerator()
	end
	Dungeon.hero = nil
end

-- the oracle's RecSprite on the hero: records the status texts shown over him
local function recSprite(): any
	local sp: any = { visible = false }
	function sp:showStatusWithIcon(_color: any, text: string, _icon: any, ...: any)
		if select("#", ...) > 0 then
			text = J.Messages.format(text, ...)
		end
		table.insert(LOG, "status " .. text)
	end
	return sp
end

tests["XB: the chalice's heal below full HP"] = function()
	local amounts = { 1, 1.37, 0.5, 2, 0.25, 3, 1, 0.8, 1.5, 4, 0.1, 2.5 }
	for _, r in want("XB") do
		local lvl = tonumber(r[2]) :: number
		local h = newHero()
		h.HT = 60
		h.HP = 7
		h.resting = true
		h.sprite = recSprite()
		local chalice = worn(h, "ChaliceOfBlood", lvl)
		Random.pushGenerator(lvl * 17 + 3)
		takeLog()
		local s = joined(#amounts, function(i)
			if i == 9 then
				h.HP = h.HT - 2
			end
			chalice:charge(h, f32(amounts[i + 1]))
			return `{h.HP},{h.resting}`
		end)
		same(`XB +{lvl}`, r, 3, { s, takeLog(), Random.Int() })
		Random.popGenerator()
	end
	Dungeon.hero = nil
end

tests["XO: the cloak's stealth turn by turn from set hero levels"] = function()
	for _, r in want("XO") do
		local clvl = tonumber(r[2]) :: number
		local hlvl = tonumber(r[3]) :: number
		local h = newHero()
		h.lvl = hlvl
		local cloak = worn(h, "CloakOfShadows", clvl)
		cloak._charge = 6
		cloak.exp = clvl * 4
		local st = Class.make(J.CloakOfShadows.cloakStealth, cloak)
		cloak._activeBuff = st
		st:attachTo(h)
		takeLog()
		local invisible = h.invisible
		local s = joined(24, function()
			st:act()
			return `{state(cloak)},{st.turnsToCost}`
		end)
		same(`XO +{clvl} hero {hlvl}`, r, 4, { invisible, s, h.invisible, st:desc(), takeLog() })
	end
	Dungeon.hero = nil
end

tests["XL: the tome's spendCharge from set hero levels"] = function()
	local spent = { 1, 0.5, 1.37, 2, 0.25, 3, 1, 0.75, 2.5, 1.1, 0.33, 4 }
	for _, r in want("XL") do
		local tlvl = tonumber(r[2]) :: number
		local hlvl = tonumber(r[3]) :: number
		local h = newHero()
		h.lvl = hlvl
		local tome = worn(h, "HolyTome", tlvl)
		tome._charge = 30
		tome.partialCharge = f32(0.2)
		takeLog()
		local s = joined(#spent, function(i)
			tome:spendCharge(f32(spent[i + 1]))
			return state(tome)
		end)
		same(`XL +{tlvl} hero {hlvl}`, r, 4, { s, takeLog() })
	end
	Dungeon.hero = nil
end
return tests
