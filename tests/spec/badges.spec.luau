-- Badges' validators, Catalog and Bestiary do what the original's do: every line of
-- tests/fixtures/badges.txt, printed by tools/oracle/BadgesOracle.java from the original built
-- headless (bash tools/oracle/run-badges.sh), is rebuilt here by the same calls in the same order.
--
-- "S" lines: after each validator call, the run's badge count, the profile's badges sorted by
-- ordinal (the original walks its HashSet in identity-hash order), the run's shown badges
-- (filterReplacedBadges(false)) and the GLog lines. "P": showCompletionProgress. "L": the run's
-- saved badge names, sorted. "C"/"B": each catalog's and bestiary category's classes. "X", "M",
-- "T", "W", "w", "U", "R": the bestiary's conversions and counts, the journal badges as every
-- potion and scroll becomes known and then every catalog, bestiary entry and document page is
-- seen, and the store()/restore() arrays. There is no scene, so PixelScene.showBadge shows no
-- banner on either side.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local Badges = J.Badges
local Badge = Badges.Badge
local Dungeon = J.Dungeon
local Statistics = J.Statistics
local Catalog, Bestiary, Document = J.Catalog, J.Bestiary, J.Document

local out: { string } = {}
local function p(s: string)
	table.insert(out, s)
end

local LOG: { string } = {}
J.GLog.update:add(function(text: string): boolean
	table.insert(LOG, (string.gsub(text, "\n", "\\n")))
	return false
end)
local function log(): string
	local s = table.concat(LOG, "|")
	table.clear(LOG)
	return s
end

local function names(badges: any): string
	local b = {}
	for _, x in badges do
		table.insert(b, x:name())
	end
	return table.concat(b, ",")
end

local function sortedGlobal(): any
	local g = Class.make(J.ArrayList, Badges.allUnlocked())
	J.Collections.sort(g)
	return g
end

local function dump(label: string)
	local g = sortedGlobal()
	p(`S {label} {Badges.totalUnlocked(false)} g={names(g)} f={names(Badges.filterReplacedBadges(false))} log={log()}`)
end

-- a fresh profile and run: no badges anywhere, the stats at zero, a warrior with no items
local function fresh(): any
	Badges.unload()
	if J.FileUtils.fileExists(Badges.BADGES_FILE) then
		J.FileUtils.deleteFile(Badges.BADGES_FILE)
	end
	Badges.loadGlobal()
	Statistics.reset()
	Dungeon.customSeedText = ""
	Dungeon.depth = 1
	local hero = Class.make(J.Hero)
	hero.heroClass = J.HeroClass.WARRIOR
	Dungeon.hero = hero
	J.Rankings.INSTANCE.totalNumber = 0
	J.Rankings.INSTANCE.wonNumber = 0
	log()
	return hero
end

local function tiers()
	local hero = fresh()
	for _, n in { 9, 10, 49, 50, 99, 100, 250, 500 } do
		Statistics.enemiesSlain = n
		Badges.validateMonstersSlain()
		dump(`slain {n}`)
	end
	fresh()
	Statistics.enemiesSlain = 600
	Badges.validateMonstersSlain()
	dump("slain jump")
	Badges.validateMonstersSlain()
	dump("slain again")
	Badges.saveGlobal()
	Badges.unload()
	Badges.loadGlobal()
	Badges.validateMonstersSlain()
	dump("slain reloaded")

	fresh()
	for _, n in { 249, 250, 1000, 2500, 7500, 15000 } do
		Statistics.goldCollected = n
		Badges.validateGoldCollected()
		dump(`gold {n}`)
	end
	hero = fresh()
	for _, n in { 5, 6, 12, 18, 24, 30 } do
		hero.lvl = n
		Badges.validateLevelReached()
		dump(`lvl {n}`)
	end
	hero = fresh()
	for _, n in { 11, 12, 14, 16, 18, 20 } do
		hero._STR = n
		Badges.validateStrengthAttained()
		dump(`str {n}`)
	end
	fresh()
	for _, n in { 9, 10, 20, 30, 40, 50 } do
		Statistics.foodEaten = n
		Badges.validateFoodEaten()
		dump(`food {n}`)
	end
	fresh()
	for _, n in { 2, 3, 8, 15, 24, 35 } do
		Statistics.itemsCrafted = n
		Badges.validateItemsCrafted()
		dump(`crafted {n}`)
	end
	fresh()
	for _, n in { 4999, 5000, 30000, 100000, 250000, 1000000 } do
		Badges.validateHighScore(n)
		dump(`score {n}`)
	end
	fresh()
	Badges.validateHighScore(2000000)
	dump("score jump")
	fresh()
	for _, n in { 0, 1, 3, 6 } do
		Badges.validateChampion(n)
		dump(`champion {n}`)
	end
	fresh()
	for _, g in { { 9, 0 }, { 10, 0 }, { 0, 3 }, { 50, 0 }, { 0, 10 }, { 1000, 0 } } do
		J.Rankings.INSTANCE.totalNumber = g[1]
		J.Rankings.INSTANCE.wonNumber = g[2]
		Badges.validateGamesPlayed()
		dump(`games {g[1]} {g[2]}`)
	end
	fresh()
	Dungeon.customSeedText = "ABC-DEF-GHI"
	Statistics.enemiesSlain = 60
	Badges.validateMonstersSlain()
	dump("seeded slain")
	Dungeon.customSeedText = ""
end

local DEATHS = {
	{ "fire", "validateDeathFromFire" },
	{ "poison", "validateDeathFromPoison" },
	{ "gas", "validateDeathFromGas" },
	{ "hunger", "validateDeathFromHunger" },
	{ "falling", "validateDeathFromFalling" },
	{ "enemy", "validateDeathFromEnemyMagic" },
	{ "friendly", "validateDeathFromFriendlyMagic" },
	{ "sacrifice", "validateDeathFromSacrifice" },
	{ "grim", "validateDeathFromGrimOrDisintTrap" },
}

local function others()
	local hero = fresh()
	for round = 1, 2 do
		if round == 2 then
			Badges.saveGlobal()
			Badges.unload()
			Badges.loadGlobal()
		end
		for _, d in DEATHS do
			Badges[d[2]]()
			dump(`death {d[1]} {round}`)
		end
	end

	hero = fresh()
	for _, cls in J.HeroClass.values() do
		hero.heroClass = cls
		Badges.validateMastery()
		dump(`mastery {cls:name()}`)
	end
	Badges.validateRatmogrify()
	dump("ratmogrify")
	for _, n in { 0, 1 } do
		Statistics.upgradesUsed = n
		Badges.validateMageUnlock()
		dump(`mage {n}`)
	end
	for _, n in { 9, 10 } do
		Statistics.sneakAttacks = n
		Badges.validateRogueUnlock()
		dump(`rogue {n}`)
	end
	for _, n in { 9, 10 } do
		Statistics.thrownAttacks = n
		Badges.validateHuntressUnlock()
		dump(`huntress {n}`)
	end
	Badges.validateClericUnlock()
	dump("cleric")
	Badges.validateClericUnlock()
	dump("cleric again")
	for _, n in { 9, 10, 10 } do
		Badges.validateMasteryCombo(n)
		dump(`combo {n}`)
	end
	Statistics.completedWithNoKilling = false
	Badges.validateNoKilling()
	dump("nokilling false")
	Statistics.completedWithNoKilling = true
	Badges.validateNoKilling()
	dump(`nokilling true {Statistics.completedWithNoKilling}`)
	Badges.validateGrimWeapon()
	dump("grim")
	Badges.validateGrimWeapon()
	dump("grim again")
	Badges.validateManyBuffs()
	dump("buffs")
	Badges.validateManyBuffs()
	dump("buffs again")
	Badges.validateHazardAssists()
	dump("hazard 0")
	Statistics.hazardAssistedKills = 10
	Badges.validateHazardAssists()
	dump("hazard 10")
	Badges.validatePiranhasKilled()
	dump("piranhas 0")
	Statistics.piranhasKilled = 6
	Badges.validatePiranhasKilled()
	dump("piranhas 6")

	hero = fresh()
	Statistics.qualifiedForRandomVictoryBadge = true
	for _, cls in J.HeroClass.values() do
		hero.heroClass = cls
		hero.armorAbility = if cls == J.HeroClass.MAGE then Class.make(J.Endure) else nil
		Badges.validateVictory()
		dump(`victory {cls:name()}`)
	end
	hero = fresh()
	Badges.validateHappyEnd()
	dump("happy")
	hero.belongings.backpack.items:add(Class.make(J.SealShard))
	Badges.validateHappyEnd()
	dump("happy remains")

	hero = fresh()
	local pick = Class.make(J.Pickaxe)
	hero.belongings._weapon = pick
	Badges.validateTakingTheMick(hero)
	dump("mick 0")
	pick:level(20)
	Badges.validateTakingTheMick({})
	dump("mick other")
	Badges.validateTakingTheMick(hero)
	dump("mick 20")
end

local function progress(label: string)
	for _, b in { Badge.BOSS_SLAIN_1_ALL_CLASSES, Badge.VICTORY_ALL_CLASSES, Badge.BOSS_SLAIN_3_ALL_SUBCLASSES } do
		local s = Badges.showCompletionProgress(b)
		p(`P {label} {b:name()} {if s == nil then "null" else (string.gsub(s, "\n", "\\n"))}`)
	end
end

local function bosses()
	local hero = fresh()
	progress("none")
	for _, depth in { 3, 5, 10, 15, 20, 25 } do
		Dungeon.depth = depth
		Badges.validateBossSlain()
		dump(`boss {depth}`)
		Badges.validateBossChallengeCompleted()
		dump(`challenge {depth}`)
	end
	Dungeon.depth = 5
	for _, cls in J.HeroClass.values() do
		hero.heroClass = cls
		Badges.validateBossSlain()
		dump(`boss5 {cls:name()}`)
		if cls == J.HeroClass.ROGUE then
			progress("three")
		end
	end
	Dungeon.depth = 15
	for _, sub in J.HeroSubClass.values() do
		hero.subClass = sub
		Badges.validateBossSlain()
		dump(`boss15 {sub:name()}`)
		if sub == J.HeroSubClass.SNIPER then
			progress("seven")
		end
	end
	progress("all")
	hero = fresh()
	Dungeon.depth = 10
	Statistics.qualifiedForBossRemainsBadge = true
	Badges.validateBossSlain()
	dump("boss remains none")
	hero.belongings.backpack.items:add(Class.make(J.SealShard))
	Badges.validateBossSlain()
	dump("boss remains")
	Statistics.qualifiedForBossRemainsBadge = false
	hero.belongings.backpack.items:clear()
end

local function items()
	local hero = fresh()
	local s = Class.make(J.Sword)
	s:level(5)
	Badges.validateItemLevelAquired(s)
	dump("item unknown")
	s.levelKnown = true
	for _, n in { 2, 3, 6, 9, 12, 15 } do
		s:level(n)
		Badges.validateItemLevelAquired(s)
		dump(`item sword {n}`)
	end
	fresh()
	local chalice = Class.make(J.ChaliceOfBlood)
	chalice.levelKnown = true
	chalice:level(10)
	Badges.validateItemLevelAquired(chalice)
	dump("item artifact")
	local ring = Class.make(J.RingOfMight)
	ring.levelKnown = true
	ring:level(9)
	Badges.validateItemLevelAquired(ring)
	dump("item ring 9")

	for _, d in { { 13, 0, 0 }, { 14, 0, 0 }, { 13, 1, 0 }, { 14, 1, 0 }, { 13, 1, 1 }, { 12, 1, 2 } } do
		hero = fresh()
		hero._STR = d[1]
		local w = Class.make(J.Sword)
		w.levelKnown = d[2] == 1
		w.cursedKnown = d[2] == 1
		w:level(d[3])
		hero.belongings._weapon = w
		Badges.validateDuelistUnlock()
		dump(`duelist {d[1]} {d[2]} {d[3]} {w:STRReq()} {w:STRReq(0)} {hero:STR()}`)
	end
	hero = fresh()
	hero._STR = 20
	hero.belongings._weapon = Class.make(J.WornShortsword)
	Badges.validateDuelistUnlock()
	dump("duelist tier1")
	local known = Class.make(J.Sword)
	known.levelKnown = true
	known:level(3)
	Badges.validateItemLevelAquired(known)
	dump("duelist from item")

	fresh()
	Badges.validateAllBagsBought(Class.make(J.Sword))
	dump("bag none")
	Badges.validateAllBagsBought(Class.make(J.VelvetPouch))
	dump("bag pouch")
	Badges.validateAllBagsBought(Class.make(J.ScrollHolder))
	dump("bag holder")
	Badges.validateAllBagsBought(Class.make(J.PotionBandolier))
	dump("bag bandolier")
	Badges.validateAllBagsBought(Class.make(J.MagicalHolster))
	dump("bag holster")
	Badges.validateAllBagsBought(Class.make(J.VelvetPouch))
	dump("bag again")
	local localBundle = Class.make(J.Bundle)
	Badges.saveLocal(localBundle)
	local saved = localBundle:getStringArray("badges")
	local list = {}
	for _, n in saved do
		table.insert(list, n)
	end
	table.sort(list)
	p("L " .. table.concat(list, ","))
end

local function classes(list: any): string
	local b = {}
	for _, c in list do
		table.insert(b, " " .. Class.name(c))
	end
	return table.concat(b)
end

local function stored(b: any, cls: string, seen: string, counts: string)
	local c = b:getClassArray(cls)
	local sn = b:getBooleanArray(seen)
	local n = b:getIntArray(counts)
	p(`W {cls} {c.length}`)
	for i = 0, c.length - 1 do
		p(`w {Class.name(c[i])} {sn[i]} {n[i]}`)
	end
end

local function seenAll(): number
	local seen = 0
	for _, cat in Catalog.values() do
		seen += cat:totalSeen()
	end
	for _, cat in Bestiary.values() do
		seen += cat:totalSeen()
	end
	return seen
end

local function mark(label: string)
	local l = log()
	if l ~= "" then
		p(`M {label} {seenAll()} g={names(sortedGlobal())} log={l}`)
	end
end

local function catalogs()
	for _, cat in Catalog.values() do
		p(`C {cat:name()} {cat:totalItems()}{classes(cat:items())}`)
	end
	for _, cat in Bestiary.values() do
		p(`B {cat:name()} {cat:totalEntities()}{classes(cat:entities())}`)
	end

	fresh()
	Bestiary.setSeen(J.CorpseDust.DustWraith)
	Bestiary.countEncounter(J.DwarfKing.DKGhoul)
	Bestiary.countEncounters(J.Rat, 7)
	Catalog.countUses(J.Sword, 5)
	Catalog.countUse(J.Sword)
	p(
		`X {Bestiary.isSeen(J.Wraith)} {Bestiary.encounterCount(J.Ghoul)} {Bestiary.encounterCount(J.DwarfKing.DKGhoul)} {Bestiary.encounterCount(
			J.Rat
		)} {Catalog.useCount(J.Sword)} {Catalog.isSeen(J.Sword)} {seenAll()}`
	)
	log()

	local Random = J.Random
	Random.pushGenerator(5)
	J.Potion.initColors()
	J.Scroll.initLabels()
	Random.popGenerator()
	for _, c in J.Generator.Category.POTION.classes do
		Class.make(c):setKnown()
		mark(`potion {Class.simpleName(c)}`)
	end
	for _, c in J.Generator.Category.SCROLL.classes do
		Class.make(c):setKnown()
		mark(`scroll {Class.simpleName(c)}`)
	end

	for _, cat in Catalog.values() do
		for _, c in cat:items() do
			Catalog.setSeen(c)
			mark(`catalog {Class.simpleName(c)}`)
		end
	end
	for _, cat in Bestiary.values() do
		for _, c in cat:entities() do
			Bestiary.setSeen(c)
			mark(`bestiary {Class.simpleName(c)}`)
		end
	end
	for _, doc in Document.values() do
		if doc:isLoreDoc() then
			continue
		end
		for _, page in doc:pageNames() do
			doc:findPage(page)
			mark(`page {doc:name()} {page}`)
		end
	end
	Document.HALLS_KING:readPage(Document.KING_ATTRITION)
	mark("rodney")
	p(`T {seenAll()}`)

	local b = Class.make(J.Bundle)
	Catalog.store(b)
	Bestiary.store(b)
	stored(b, "catalog_classes", "catalog_seen", "catalog_uses")
	stored(b, "bestiary_classes", "bestiary_seen", "bestiary_encounters")
	Catalog.unload()
	Bestiary.unload()
	p(`U {seenAll()}`)
	Catalog.restore(b)
	Bestiary.restore(b)
	p(`R {seenAll()} {Catalog.useCount(J.Sword)} {Bestiary.encounterCount(J.Ghoul)}`)
	Catalog.unload()
	Bestiary.unload()
	J.Potion.clearColors()
	J.Scroll.clearLabels()
end

-- ---------- the comparison ----------

local ran = false
local function run()
	if ran then
		return
	end
	ran = true
	tiers()
	others()
	bosses()
	items()
	catalogs()
end

local fixture: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/badges.txt"), "[^\r\n]+") do
	table.insert(fixture, line)
end

-- the lines of the given kinds, on both sides, in order
local function compare(kinds: string, what: string)
	run()
	local function pick(lines: { string }): { string }
		local r = {}
		for _, line in lines do
			if string.find(kinds, string.sub(line, 1, 1), 1, true) and string.sub(line, 2, 2) == " " then
				table.insert(r, line)
			end
		end
		return r
	end
	local wanted, got = pick(fixture), pick(out)
	assert(#wanted > 0, what .. ": no fixture lines")
	local bad = {}
	for i = 1, math.max(#wanted, #got) do
		if wanted[i] ~= got[i] then
			table.insert(bad, `\n got  {got[i]}\n want {wanted[i]}`)
		end
	end
	if #bad > 0 then
		error(`{what}: {#bad} of {#wanted} lines differ from Java:` .. table.concat(bad, "", 1, math.min(#bad, 3)), 2)
	end
end

return {
	["validators earn, show and keep the original's badges"] = function()
		compare("S", "validators")
	end,
	["showCompletionProgress lists the original's classes"] = function()
		compare("P", "progress")
	end,
	["the run's badges save as the original's"] = function()
		compare("L", "saveLocal")
	end,
	["Catalog and Bestiary list the original's classes"] = function()
		compare("CB", "lists")
	end,
	["the journal badges and the catalog saves match the original"] = function()
		compare("XMTWwUR", "journal")
	end,
	["every fixture line is rebuilt"] = function()
		run()
		assert(#out == #fixture, `{#out} lines made, the original printed {#fixture}`)
	end,
	__cleanup = function()
		Badges.unload()
		Dungeon.hero = nil
	end,
}
