-- The item base (Item, Heap, Generator, ItemStatusHandler, the equipment and weapon bases, the
-- Warrior's kit, Potion, Scroll, Runestone) gives the original's results: every line of
-- tests/fixtures/items.txt, printed by tools/oracle/ItemsOracle.java from the original built
-- headless, is rebuilt here from the same calls on the port. The potion and scroll labels are also
-- checked against the run state of the level-generation fixtures (tests/fixtures/levels).
--
-- Classes other packages own are faked only while a test runs and put back after (Dungeon,
-- Challenges, Badges, SPDSettings, ItemSpriteSheet), so later specs see J unchanged. The item
-- classes the Generator's tables name and nobody has ported yet (every potion, scroll, wand...)
-- are registered as plain subclasses of their bases, the names taken from Generator.java, Weapon.java
-- and Armor.java: they get drawn and labelled like the real ones. A real class, once ported, is used
-- instead. Their random() is Item's, so for wands, rings and artifacts (whose random() draws on
-- the outer generator) only the class drawn is compared, not its level or curse.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm
local Long = J.Long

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

local fixture: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/items.txt"), "[^\r\n]+") do
	table.insert(fixture, line)
end

local function words(line: string): { string }
	local out = {}
	for w in string.gmatch(line, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- the fixture's lines whose first word is `tag` (and, if given, whose second word is `second`)
local function want(tag: string, second: string?): { string }
	local out = {}
	for _, line in fixture do
		local w = words(line)
		if w[1] == tag and (second == nil or w[2] == second) then
			table.insert(out, line)
		end
	end
	check(#out > 0, "no " .. tag .. " lines in the fixture")
	return out
end

local function expect(wanted: { string }, got: { string }, what: string)
	local bad = {}
	for i = 1, math.max(#wanted, #got) do
		if wanted[i] ~= got[i] then
			table.insert(bad, `\n got  {got[i]}\n want {wanted[i]}`)
		end
	end
	if #bad > 0 then
		error(`{what}: {#bad} of {#wanted} lines differ from Java:` .. table.concat(bad, "", 1, math.min(#bad, 4)), 2)
	end
end

-- Java's "" + v for what the oracle prints
local function str(v: any): string
	if v == nil then
		return "null"
	elseif type(v) == "number" then
		check(v == math.floor(v), "not an int: " .. tostring(v))
		return string.format("%d", v)
	end
	return tostring(v)
end

local function line(...: any): string
	local parts = table.pack(...)
	local out = {}
	for i = 1, parts.n do
		out[i] = str(parts[i])
	end
	return table.concat(out, " ")
end

local function fb(x: number): number
	return (string.unpack("<i4", string.pack("<f", x)))
end

local function esc(s: string?): string
	if s == nil then
		return "null"
	end
	return (string.gsub(string.gsub(s, "\\", "\\\\"), "\n", "\\n"))
end

local PKG = "com.shatteredpixel.shatteredpixeldungeon."

local function cname(cls: any): string
	return (string.gsub(Class.name(cls), "^com%.shatteredpixel%.shatteredpixeldungeon%.", ""))
end

local function floats(a: any): string
	if a.length == 0 then
		return "[]"
	end
	local out = {}
	for i = 0, a.length - 1 do
		out[i + 1] = Jm.fstr(a[i])
	end
	return table.concat(out, ",")
end

-- ---------- the world the items see ----------

local ISS = {}
for _, l in fixture do
	local w = words(l)
	if w[1] == "IS" then
		ISS[w[2]] = tonumber(w[3])
	end
end

local quickslot = {}
function quickslot:contains(_item: any): boolean
	return false
end
function quickslot:getSlot(_item: any): number
	return -1
end
function quickslot:replacePlaceholder(_item: any) end
function quickslot:convertToPlaceholder(_item: any) end
function quickslot:clearItem(_item: any) end
function quickslot:setSlot(_slot: number, _item: any) end

local Dungeon: any = {}

-- what Buff.affect and the item code ask of the hero (MissileWeapon.enchant gives it a buff)
local function fakeHero(): any
	local h: any = { _buffs = {} }
	function h:buff(c: any): any
		for _, b in self._buffs do
			if Class.of(b) == c then
				return b
			end
		end
		return nil
	end
	function h:add(b: any): boolean
		table.insert(self._buffs, b)
		return true
	end
	function h:isImmune(_c: any): boolean
		return false
	end
	function h:isAlive(): boolean
		return true
	end
	h.belongings = {
		contains = function()
			return false
		end,
		weapon = function() end,
		secondWep = function() end,
		armor = function() end,
		-- no item held (the trinket hooks ask for theirs)
		getItem = function() end,
	}
	return h
end

local function world(test: () -> ()): () -> ()
	return function()
		Dungeon = {
			hero = nil,
			depth = 1,
			challenges = 0,
			gold = 0,
			quickslot = quickslot,
			isChallenged = function(mask: number): boolean
				return bit32.band(Dungeon.challenges, mask) ~= 0
			end,
		}
		local puts = {
			fake("Dungeon", Dungeon),
			fake("Challenges", { NO_FOOD = 1, NO_ARMOR = 2 }),
			fake("Badges", {
				validateItemLevelAquired = function() end,
				validateAllBagsBought = function() end,
			}),
		}
		if not J.has("ItemSpriteSheet") then
			table.insert(puts, fake("ItemSpriteSheet", ISS))
		end
		local ok, err = pcall(test)
		for i = #puts, 1, -1 do
			puts[i]()
		end
		J.Random.resetGenerators()
		if not ok then
			error(err, 0)
		end
	end
end

-- ---------- stand-ins for the item classes nobody has ported yet ----------

local function fakeClass(name: string, base: any, init: ((any) -> ())?): any
	local full = PKG .. name
	local existing = Class.byName(full)
	if existing ~= nil then
		return existing
	end
	local c = Class.new(full, base)
	if init then
		function c:init()
			base.init(self)
			init(self)
		end
	end
	return c
end

local function fakes(base: any, prefix: string, names: { string }, init: ((any) -> ())?)
	for _, n in names do
		fakeClass(prefix .. n, base, init)
	end
end

local function curse(cls: any)
	if rawget(cls, "curse") == nil and not J.has(Class.simpleName(cls)) then
		function cls:curse(): boolean
			return true
		end
	end
end

local stood = false
local function standIns()
	if stood then
		return
	end
	stood = true
	local Item = J.Item
	local KindofMisc = J.KindofMisc
	local MeleeWeapon, MissileWeapon, Armor = J.MeleeWeapon, J.MissileWeapon, J.Armor

	-- bases of later packages
	local Trinket = fakeClass("items.trinkets.Trinket", Item)
	local Wand = fakeClass("items.wands.Wand", Item)
	local Ring = fakeClass("items.rings.Ring", KindofMisc)
	local Artifact = fakeClass("items.artifacts.Artifact", KindofMisc)
	local Seed = fakeClass("plants.Plant$Seed", Item)
	fakeClass("items.trinkets.TrinketCatalyst", Item)
	fakeClass("items.bombs.Bomb", Item)
	fakeClass("items.potions.exotic.ExoticPotion", J.Potion)
	fakeClass("items.potions.brews.Brew", J.Potion)
	fakeClass("items.potions.elixirs.Elixir", J.Potion)
	fakeClass("items.LiquidMetal", Item)
	fakeClass("items.scrolls.exotic.ExoticScroll", J.Scroll)
	fakeClass("items.spells.Spell", Item)
	fakeClass("items.ArcaneResin", Item)

	-- Generator.java's tables
	fakes(J.Potion, "items.potions.", {
		"PotionOfStrength",
		"PotionOfHealing",
		"PotionOfMindVision",
		"PotionOfFrost",
		"PotionOfLiquidFlame",
		"PotionOfToxicGas",
		"PotionOfHaste",
		"PotionOfInvisibility",
		"PotionOfLevitation",
		"PotionOfParalyticGas",
		"PotionOfPurity",
		"PotionOfExperience",
	})
	fakes(Seed, "plants.", {
		"Rotberry$Seed",
		"Sungrass$Seed",
		"Fadeleaf$Seed",
		"Icecap$Seed",
		"Firebloom$Seed",
		"Sorrowmoss$Seed",
		"Swiftthistle$Seed",
		"Blindweed$Seed",
		"Stormvine$Seed",
		"Earthroot$Seed",
		"Mageroyal$Seed",
		"Starflower$Seed",
	})
	fakes(J.Scroll, "items.scrolls.", {
		"ScrollOfUpgrade",
		"ScrollOfIdentify",
		"ScrollOfRemoveCurse",
		"ScrollOfMirrorImage",
		"ScrollOfRecharging",
		"ScrollOfTeleportation",
		"ScrollOfLullaby",
		"ScrollOfMagicMapping",
		"ScrollOfRage",
		"ScrollOfRetribution",
		"ScrollOfTerror",
		"ScrollOfTransmutation",
	})
	fakes(J.Runestone, "items.stones.", {
		"StoneOfEnchantment",
		"StoneOfIntuition",
		"StoneOfDetectMagic",
		"StoneOfFlock",
		"StoneOfShock",
		"StoneOfBlink",
		"StoneOfDeepSleep",
		"StoneOfClairvoyance",
		"StoneOfAggression",
		"StoneOfBlast",
		"StoneOfFear",
		"StoneOfAugmentation",
	})
	fakes(Wand, "items.wands.", {
		"WandOfMagicMissile",
		"WandOfLightning",
		"WandOfDisintegration",
		"WandOfFireblast",
		"WandOfCorrosion",
		"WandOfBlastWave",
		"WandOfLivingEarth",
		"WandOfFrost",
		"WandOfPrismaticLight",
		"WandOfWarding",
		"WandOfTransfusion",
		"WandOfCorruption",
		"WandOfRegrowth",
	})
	local tiers = {
		{ "WornShortsword", "MagesStaff", "Dagger", "Gloves", "Rapier", "Cudgel" },
		{ "Shortsword", "HandAxe", "Spear", "Quarterstaff", "Dirk", "Sickle" },
		{ "Sword", "Mace", "Scimitar", "RoundShield", "Sai", "Whip" },
		{ "Longsword", "BattleAxe", "Flail", "RunicBlade", "AssassinsBlade", "Crossbow", "Katana" },
		{ "Greatsword", "WarHammer", "Glaive", "Greataxe", "Greatshield", "Gauntlet", "WarScythe" },
	}
	for tier, names in tiers do
		fakes(MeleeWeapon, "items.weapon.melee.", names, function(self)
			self.tier = tier
		end)
	end
	fakeClass("items.quest.Pickaxe", MeleeWeapon, function(self)
		self.tier = 2
	end)
	fakes(Armor, "items.armor.", {
		"LeatherArmor",
		"MailArmor",
		"ScaleArmor",
		"PlateArmor",
		"WarriorArmor",
		"MageArmor",
		"RogueArmor",
		"HuntressArmor",
		"DuelistArmor",
		"ClericArmor",
	})
	local misTiers = {
		{ "ThrowingStone", "ThrowingKnife", "ThrowingSpike", "darts.Dart" },
		{ "FishingSpear", "ThrowingClub", "Shuriken" },
		{ "ThrowingSpear", "Kunai", "Bolas" },
		{ "Javelin", "Tomahawk", "HeavyBoomerang" },
		{ "Trident", "ThrowingHammer", "ForceCube" },
	}
	for tier, names in misTiers do
		fakes(MissileWeapon, "items.weapon.missiles.", names, function(self)
			self.tier = tier
		end)
	end
	fakes(J.Food, "items.food.", { "Pasty", "MysteryMeat" })
	fakes(Ring, "items.rings.", {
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
	})
	fakes(Artifact, "items.artifacts.", {
		"AlchemistsToolkit",
		"ChaliceOfBlood",
		"CloakOfShadows",
		"DriedRose",
		"EtherealChains",
		"HolyTome",
		"HornOfPlenty",
		"MasterThievesArmband",
		"SandalsOfNature",
		"SkeletonKey",
		"TalismanOfForesight",
		"TimekeepersHourglass",
		"UnstableSpellbook",
	})
	fakes(Trinket, "items.trinkets.", {
		"RatSkull",
		"ParchmentScrap",
		"PetrifiedSeed",
		"ExoticCrystals",
		"MossyClump",
		"DimensionalSundial",
		"ThirteenLeafClover",
		"TrapMechanism",
		"MimicTooth",
		"WondrousResin",
		"EyeOfNewt",
		"SaltCube",
		"VialOfBlood",
		"ShardOfOblivion",
		"ChaoticCenser",
		"FerretTuft",
		"CrackedSpyglass",
	})

	-- Weapon.java's and Armor.java's tables
	local Enchantment, Glyph = J.Weapon.Enchantment, Armor.Glyph
	fakes(Enchantment, "items.weapon.enchantments.", {
		"Blazing",
		"Chilling",
		"Kinetic",
		"Shocking",
		"Venomous",
		"Blocking",
		"Blooming",
		"Eldritch",
		"Elastic",
		"Lucky",
		"Projecting",
		"Unstable",
		"Vorpal",
		"Corrupting",
		"Crystal",
		"Grim",
		"Vampiric",
	})
	for _, n in
		{
			"Annoying",
			"Displacing",
			"Dazzling",
			"Explosive",
			"Friendly",
			"Polarized",
			"Pressurized",
			"Sacrificial",
			"Wayward",
			"Wondrous",
		}
	do
		curse(fakeClass("items.weapon.curses." .. n, Enchantment))
	end
	fakes(Glyph, "items.armor.glyphs.", {
		"Obfuscation",
		"Swiftness",
		"Viscosity",
		"Potential",
		"Brimstone",
		"Stone",
		"Entanglement",
		"Repulsion",
		"Camouflage",
		"Flow",
		"Affection",
		"AntiMagic",
		"Thorns",
	})
	for _, n in
		{ "AntiEntropy", "Corrosion", "Displacement", "Metabolism", "Multiplicity", "Stench", "Overgrowth", "Bulk" }
	do
		curse(fakeClass("items.armor.curses." .. n, Glyph))
	end

	-- the tables take the stand-ins
	J.Generator.initTables()
	Enchantment.common = nil
	Glyph.common = nil
end

-- ---------- what the oracle prints, on the port ----------

local function desc(item: any): string
	if item == nil then
		return "null"
	end
	local ench = "-"
	if Class.isA(item, J.Weapon) and item.enchantment ~= nil then
		ench = cname(Class.of(item.enchantment))
	elseif Class.isA(item, J.Armor) and item.glyph ~= nil then
		ench = cname(Class.of(item.glyph))
	end
	return line(cname(Class.of(item)), item:trueLevel(), item.cursed, item:quantity(), ench)
end

-- a desc with only the class for the items whose own random() is not ported (see the header)
local function onlyPorted(l: string): string
	return (
		string.gsub(l, "(items%.[%w]+%.[%w$]+) %-?%d+ %a+ %d+ [^ ]+", function(cls: string)
			if string.match(cls, "^items%.wands%.") or string.match(cls, "^items%.rings%.") then
				return cls
			elseif string.match(cls, "^items%.artifacts%.") then
				return cls
			end
			return nil
		end)
	)
end

local function onlyPortedAll(list: { string }): { string }
	local out = {}
	for i, l in list do
		out[i] = onlyPorted(l)
	end
	return out
end

local function state(tag: string): { string }
	local Generator = J.Generator
	local b = Class.make(J.Bundle)
	Generator.storeInBundle(b)
	local out = { line("GS", tag, "GEN", b:getBoolean("first_deck"), floats(b:getFloatArray("general_probs"))) }
	for _, cat in Generator.Category.values() do
		local n = string.lower(cat:name())
		if not b:contains(n .. "_probs") then
			table.insert(out, line("GS", tag, cat:name(), "-"))
			continue
		end
		table.insert(
			out,
			line(
				"GS",
				tag,
				cat:name(),
				floats(b:getFloatArray(n .. "_probs")),
				if b:contains(n .. "_using_probs2") then tostring(b:getBoolean(n .. "_using_probs2")) else "-",
				if b:contains(n .. "_seed") then Long.toString(b:getLongHalves(n .. "_seed")) else "-",
				if b:contains(n .. "_dropped") then str(b:getInt(n .. "_dropped")) else "-"
			)
		)
	end
	return out
end

local function append(list: { string }, more: { string })
	for _, l in more do
		table.insert(list, l)
	end
end

local function labels(tag: string, seed: number): { string }
	local Generator = J.Generator
	local b = Class.make(J.Bundle)
	J.Scroll.save(b)
	J.Potion.save(b)
	local out = {}
	for _, pair in { { "S", Generator.Category.SCROLL }, { "P", Generator.Category.POTION } } do
		local s = pair[1]
		for _, c in pair[2].classes do
			local simple = Class.simpleName(c)
			s ..= " " .. b:getString(simple .. "_label")
			if b:getBoolean(simple .. "_known") then
				s ..= "*"
			end
		end
		table.insert(out, line("L", tag, seed, s))
	end
	return out
end

local function known(set: any): string
	local out = {}
	for _, c in set do
		table.insert(out, Class.simpleName(c))
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

local function nextLong(): string
	return Long.toString(J.Random.Long())
end

local function reset(seed: number)
	local Random = J.Random
	Random.pushGenerator(seed)
	J.Generator.fullReset()
	Random.popGenerator()
end

local function draw(outer: number): any
	local Random = J.Random
	Random.pushGenerator(outer)
	local item = J.Generator.random()
	Random.popGenerator()
	return item
end

-- a JSON text as a canonical string: keys sorted, numbers as digits
local function canon(v: any): string
	local Json = J.Json
	local t = type(v)
	if t == "string" then
		return string.format("%q", v)
	elseif t == "number" then
		if v == math.floor(v) and math.abs(v) < 2 ^ 53 then
			return string.format("%d", v)
		end
		return Jm.fstr(v)
	elseif t == "boolean" then
		return tostring(v)
	elseif Long.isBox(v) then
		return Long.toString(Long.unbox(v))
	elseif getmetatable(v) == Json.Array then
		local out = {}
		for i = 0, v:length() - 1 do
			out[i + 1] = canon(v:opt(i))
		end
		return "[" .. table.concat(out, ",") .. "]"
	elseif getmetatable(v) == Json.Object then
		local keys = {}
		for _, k in v:keys() do
			table.insert(keys, k)
		end
		table.sort(keys)
		local out = {}
		for i, k in keys do
			out[i] = k .. ":" .. canon(v:opt(k))
		end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return tostring(v)
end

local function canonText(text: string): string
	return canon(J.Json.decode(text))
end

local function bundled(key: string, o: any): string
	local b = Class.make(J.Bundle)
	b:put(key, o)
	return b:toString()
end

-- the fixture's JSON after a tag, in fixture order
local function jsons(tag: string): { string }
	local out = {}
	for _, l in want(tag) do
		table.insert(out, (string.sub(l, #tag + 2)))
	end
	return out
end

-- ---------- the specs ----------

return {
	["potion and scroll labels for each seed match the original"] = world(function()
		standIns()
		local Random = J.Random
		local got = {}
		local seeds = {}
		for _, l in want("L", "init") do
			local w = words(l)
			if w[4] == "S" then
				table.insert(seeds, tonumber(w[3]) :: number)
			end
		end
		check(#seeds >= 10, "the fixture has labels for at least ten seeds")
		for _, seed in seeds do
			Random.pushGenerator(seed + 1)
			J.Scroll.initLabels()
			J.Potion.initColors()
			append(got, labels("init", seed))
			table.insert(got, line("L", "init", seed, "next", nextLong()))
			Random.popGenerator()
		end
		expect(want("L", "init"), got, "labels")
	end),

	["labels match the run state of the level-generation fixtures"] = world(function()
		standIns()
		local Random = J.Random
		local n = 0
		for _, file in fs.readDir("tests/fixtures/levels") do
			if not string.match(file, "^seed%-%d+%.json$") then
				continue
			end
			local dump = serde.decode("json", fs.readFile("tests/fixtures/levels/" .. file))
			local run = dump.init.run
			local seed = tonumber(dump.seed) :: number
			Random.pushGenerator(seed + 1)
			J.Scroll.initLabels()
			J.Potion.initColors()
			Random.popGenerator()
			local b = Class.make(J.Bundle)
			J.Scroll.save(b)
			J.Potion.save(b)
			for _, cat in { J.Generator.Category.SCROLL, J.Generator.Category.POTION } do
				for _, c in cat.classes do
					local key = Class.simpleName(c) .. "_label"
					check(b:getString(key) == run[key], `seed {seed}: {key} is {b:getString(key)}, want {run[key]}`)
					n += 1
				end
			end
		end
		check(n >= 240, "labels of at least ten level fixtures compared")
	end),

	["ItemStatusHandler restores saved labels and draws the rest in class order"] = world(function()
		standIns()
		local Random = J.Random
		local got = {}
		for _, seed in { 11, 12 } do
			local b = Class.make(J.Bundle)
			b:put("ScrollOfUpgrade_label", "TIWAZ")
			b:put("ScrollOfUpgrade_known", false)
			b:put("ScrollOfIdentify_label", "KAUNAN")
			b:put("ScrollOfIdentify_known", true)
			b:put("ScrollOfRage_label", "ODAL")
			b:put("ScrollOfMagicMapping_known", true)
			b:put("ScrollOfTerror_known", false)
			b:put("PotionOfHealing_label", "crimson")
			b:put("PotionOfHealing_known", true)
			b:put("PotionOfExperience_label", "jade")
			b:put("PotionOfStrength_known", true)
			Random.pushGenerator(seed)
			J.Scroll.restore(b)
			J.Potion.restore(b)
			append(got, labels("restore", seed))
			table.insert(
				got,
				line("L", "restore", seed, "known", known(J.Scroll.getKnown()), known(J.Potion.getKnown()))
			)
			table.insert(
				got,
				line("L", "restore", seed, "unknown", known(J.Scroll.getUnknown()), known(J.Potion.getUnknown()))
			)
			table.insert(got, line("L", "restore", seed, "next", nextLong()))
			Random.popGenerator()
		end
		expect(want("L", "restore"), got, "restore")
	end),

	["Generator decks, draws, tiers and artifacts match the original"] = world(function()
		standIns()
		local Generator = J.Generator
		local Random = J.Random
		Dungeon.hero = fakeHero()

		local got = {}
		for _, seed in { 1, 2, 3, 42, 5429503678975 } do
			reset(seed)
			append(got, state("reset" .. seed))
		end
		local wanted = {}
		for _, seed in { 1, 2, 3, 42, 5429503678975 } do
			append(wanted, want("GS", "reset" .. seed))
		end
		expect(wanted, got, "fullReset")

		-- a run of draws
		got, wanted = {}, {}
		local runs = {}
		for _, seed in { 1, 42 } do
			reset(seed)
			for n = 1, 120 do
				Dungeon.depth = 1 + (n * 7) % 26
				table.insert(runs, line("GR", seed, n, Dungeon.depth, desc(draw(seed * 7 + n))))
			end
			append(got, state("run" .. seed))
			append(wanted, want("GS", "run" .. seed))
		end
		expect(onlyPortedAll(want("GR")), onlyPortedAll(runs), "Generator.random()")
		expect(wanted, got, "the decks after the runs")

		-- each category, its defaults, the tier tables
		reset(42)
		Dungeon.depth = 7
		local gc, gd, gu, gt = {}, {}, {}, {}
		local cats = Generator.Category.values()
		for c = 0, cats.length - 1 do
			for k = 0, 2 do
				Random.pushGenerator(1000 + c * 10 + k)
				table.insert(gc, line("GC", cats[c]:name(), k, desc(Generator.random(cats[c]))))
				Random.popGenerator()
			end
			for k = 0, 1 do
				Random.pushGenerator(5000 + c * 10 + k)
				table.insert(gd, line("GD", cats[c]:name(), k, desc(Generator.randomUsingDefaults(cats[c]))))
				Random.popGenerator()
			end
		end
		for k = 0, 9 do
			Random.pushGenerator(7000 + k)
			table.insert(gu, line("GU", k, desc(Generator.randomUsingDefaults())))
			Random.popGenerator()
		end
		for fs_ = -1, 6 do
			Random.pushGenerator(8000 + fs_)
			table.insert(gt, line("GT", "armor", fs_, desc(Generator.randomArmor(fs_))))
			table.insert(
				gt,
				line("GT", "weapon", fs_, desc(Generator.randomWeapon(fs_)), desc(Generator.randomWeapon(fs_, true)))
			)
			table.insert(
				gt,
				line("GT", "missile", fs_, desc(Generator.randomMissile(fs_)), desc(Generator.randomMissile(fs_, true)))
			)
			Random.popGenerator()
		end
		Random.pushGenerator(8100)
		table.insert(
			gt,
			line(
				"GT",
				"depth",
				desc(Generator.randomArmor()),
				desc(Generator.randomWeapon()),
				desc(Generator.randomWeapon(true)),
				desc(Generator.randomMissile()),
				desc(Generator.randomMissile(true))
			)
		)
		Random.popGenerator()
		expect(onlyPortedAll(want("GC")), onlyPortedAll(gc), "Generator.random(category)")
		expect(onlyPortedAll(want("GD")), onlyPortedAll(gd), "randomUsingDefaults(category)")
		expect(onlyPortedAll(want("GU")), onlyPortedAll(gu), "randomUsingDefaults()")
		expect(want("GT"), gt, "the tier tables")
		expect(want("GS", "categories"), state("categories"), "the decks after the categories")

		-- artifacts run out; removeArtifact; undoDrop
		local ga = {}
		for k = 0, 13 do
			Random.pushGenerator(9000 + k)
			table.insert(ga, line("GA", k, desc(Generator.randomArtifact())))
			Random.popGenerator()
		end
		reset(43)
		local key = J.Item.classFor(PKG .. "items.artifacts.SkeletonKey")
		table.insert(ga, line("GA", "remove", Generator.removeArtifact(key), Generator.removeArtifact(key)))
		Random.pushGenerator(9100)
		local gold = Generator.random(Generator.Category.GOLD)
		local food = Generator.random(Generator.Category.FOOD)
		local potion = Generator.random(Generator.Category.POTION)
		Random.popGenerator()
		table.insert(ga, line("GA", "drawn", desc(gold), desc(food), desc(potion)))
		Generator.undoDrop(food)
		Generator.undoDrop(potion)
		Generator.undoDrop(J.Item.classFor(PKG .. "items.potions.PotionOfHealing"))
		Generator.undoDrop(J.Item)
		expect(onlyPortedAll(want("GA")), onlyPortedAll(ga), "artifacts and undoDrop")
		expect(want("GS", "undo"), state("undo"), "the decks after undoDrop")
	end),

	["Generator saves and restores: the decks replay their drops"] = world(function()
		standIns()
		local Generator = J.Generator
		local Random = J.Random
		Dungeon.hero = fakeHero()
		Dungeon.depth = 1

		local gp = {}
		reset(7)
		for n = 1, 15 do
			table.insert(gp, line("GP", "a", n, desc(draw(700 + n))))
		end
		local saved = Class.make(J.Bundle)
		Generator.storeInBundle(saved)
		check(canonText(saved:toString()) == canonText(jsons("GB")[1]), "the stored bundle is the original's")
		for n = 16, 30 do
			table.insert(gp, line("GP", "b", n, desc(draw(700 + n))))
		end
		expect(want("GS", "before"), state("before"), "the decks before restoring")

		-- from the port's own save
		local text = J.Bundle.write(saved)
		Random.pushGenerator(999)
		Generator.restoreFromBundle(J.Bundle.read(text))
		Random.popGenerator()
		expect(want("GS", "restored"), state("restored"), "the decks restored from the port's save")

		-- and from the original's save text
		Random.pushGenerator(999)
		Generator.restoreFromBundle(J.Bundle.read(jsons("GB")[1]))
		Random.popGenerator()
		expect(want("GS", "restored"), state("restored"), "the decks restored from the original's save")

		for n = 16, 30 do
			table.insert(gp, line("GP", "c", n, desc(draw(700 + n))))
		end
		expect(onlyPortedAll(want("GP")), onlyPortedAll(gp), "draws before and after the save")
		expect(want("GS", "after"), state("after"), "the decks after the replay")

		-- a save from before v3.3.0
		local old = Class.make(J.Bundle)
		old:put("first_deck", true)
		old:put("artifact_probs", J.JArray.of(1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 1))
		old:put("artifact_seed", 1234567)
		old:put("artifact_dropped", 4)
		Random.pushGenerator(998)
		Generator.restoreFromBundle(old)
		Random.popGenerator()
		expect(want("GS", "old"), state("old"), "the pre-v3.3.0 artifact conversion")
	end),

	["weapon and armor stats match the original"] = world(function()
		standIns()
		local MeleeWeapon, MissileWeapon, Armor, Weapon = J.MeleeWeapon, J.MissileWeapon, J.Armor, J.Weapon
		local ss, sd, sa, sm, sn = {}, {}, {}, {}, {}
		for tier = 1, 5 do
			local w = Class.make(MeleeWeapon)
			w.tier = tier
			local m = Class.make(MissileWeapon)
			m.tier = tier
			local a = Class.make(Armor, tier)
			for lvl = -3, 16 do
				w.masteryPotionBonus, m.masteryPotionBonus, a.masteryPotionBonus = false, false, false
				local plain = line(w:STRReq(lvl), m:STRReq(lvl), a:STRReq(lvl))
				w.masteryPotionBonus, m.masteryPotionBonus, a.masteryPotionBonus = true, true, true
				local mastery = line(w:STRReq(lvl), m:STRReq(lvl), a:STRReq(lvl))
				table.insert(ss, line("SS", tier, lvl, plain, mastery))
				table.insert(
					sd,
					line(
						"SD",
						tier,
						lvl,
						w:min(lvl),
						w:max(lvl),
						m:min(lvl),
						m:max(lvl),
						a:DRMin(lvl),
						a:DRMax(lvl),
						fb(m:durabilityPerUse(lvl))
					)
				)
				for _, aug in Armor.Augment.values() do
					a.augment = aug
					table.insert(
						sa,
						line(
							"SA",
							tier,
							lvl,
							aug:name(),
							a:DRMin(lvl),
							a:DRMax(lvl),
							aug:evasionFactor(lvl),
							aug:defenseFactor(lvl)
						)
					)
				end
				a.augment = Armor.Augment.NONE
				for _, aug in Weapon.Augment.values() do
					m.augment = aug
					table.insert(sm, line("SM", tier, lvl, aug:name(), fb(m:durabilityPerUse(lvl))))
				end
				m.augment = Weapon.Augment.NONE
			end
			Dungeon.challenges = 2
			table.insert(sn, line("SN", tier, a:DRMin(0), a:DRMax(0), a:DRMin(3), a:DRMax(3)))
			Dungeon.challenges = 0
		end
		expect(want("SS"), ss, "STRReq")
		expect(want("SD"), sd, "damage, armor and durability")
		expect(want("SA"), sa, "armor augments")
		expect(want("SM"), sm, "thrown weapon durability by augment")
		expect(want("SN"), sn, "armor under the no-armor challenge")

		local sf = {}
		for _, aug in Weapon.Augment.values() do
			local s = {}
			for dmg = 0, 40 do
				s[dmg + 1] = str(aug:damageFactor(dmg))
			end
			table.insert(
				sf,
				line(
					"SF",
					aug:name(),
					table.concat(s, ","),
					fb(aug:delayFactor(1)),
					fb(aug:delayFactor(1.5)),
					fb(aug:damageFactorFloat(3.5))
				)
			)
		end
		expect(want("SF"), sf, "weapon augments")

		local ws = Class.make(J.WornShortsword)
		local ca = Class.make(J.ClothArmor)
		local st = Class.make(J.ThrowingStone)
		local sk = {}
		for lvl = -1, 4 do
			ws:level(lvl)
			ca:level(lvl)
			st:level(lvl)
			table.insert(
				sk,
				line(
					"SK",
					lvl,
					ws:STRReq(),
					ws:min(),
					ws:max(),
					ca:STRReq(),
					ca:DRMin(),
					ca:DRMax(),
					st:STRReq(),
					st:min(),
					st:max(),
					fb(st:durabilityPerUse()),
					ws:buffedLvl(),
					ca:buffedLvl(),
					st:buffedLvl()
				)
			)
		end
		expect(want("SK"), sk, "the Warrior's kit")
		ws:level(0)
		ca:level(0)
		st:level(0)

		local sv = {}
		for tier = 1, 5 do
			local w = Class.make(MeleeWeapon)
			w.tier = tier
			local a = Class.make(Armor, tier)
			local s = {}
			for lvl = 0, 3 do
				for flags = 0, 7 do
					w:level(lvl)
					a:level(lvl)
					w.levelKnown = bit32.band(flags, 1) ~= 0
					a.levelKnown = w.levelKnown
					w.cursed = bit32.band(flags, 2) ~= 0
					a.cursed = w.cursed
					w.cursedKnown = bit32.band(flags, 4) ~= 0
					a.cursedKnown = w.cursedKnown
					table.insert(s, str(w:value()) .. "/" .. str(a:value()))
				end
			end
			table.insert(sv, line("SV", tier, table.concat(s, ",")))
		end
		local kit = {}
		for q = 1, 4 do
			st:quantity(q)
			local f = Class.make(J.Food)
			f:quantity(q)
			table.insert(kit, str(st:value()) .. "/" .. str(f:value()))
		end
		st:quantity(3)
		table.insert(sv, line("SV", "kit", table.concat(kit, " ")))
		expect(want("SV"), sv, "values")
	end),

	["item titles, text, status, actions and inventory order match the original"] = world(function()
		standIns()
		local items = {}
		local function add(i: any): any
			table.insert(items, i)
			return i
		end
		add(Class.make(J.WornShortsword))
		local ws2 = add(Class.make(J.WornShortsword))
		ws2:upgrade(2)
		ws2:identify()
		local ws3 = add(Class.make(J.WornShortsword))
		ws3.cursed = true
		ws3.cursedKnown = true
		local ws4 = add(Class.make(J.WornShortsword))
		ws4.cursedKnown = true
		ws4.augment = J.Weapon.Augment.SPEED
		add(Class.make(J.ClothArmor))
		local ca2 = add(Class.make(J.ClothArmor))
		ca2:upgrade(1)
		ca2.levelKnown = true
		ca2.augment = J.Armor.Augment.DEFENSE
		local ca3 = add(Class.make(J.ClothArmor))
		ca3.cursedKnown = true
		add(Class.make(J.ThrowingStone))
		local st2 = add(Class.make(J.ThrowingStone))
		st2:identify()
		st2:quantity(1)
		local st3 = add(Class.make(J.ThrowingStone))
		st3:level(1)
		st3.levelKnown = true
		st3.augment = J.Weapon.Augment.DAMAGE
		local food = add(Class.make(J.Food))
		food:quantity(2)
		add(Class.make(J.Waterskin))
		local full = add(Class.make(J.Waterskin))
		full:fill()
		add(Class.make(J.Gold, 42))
		add(Class.make(J.Gold))
		add(Class.make(J.Dewdrop))
		add(Class.make(J.VelvetPouch))

		local st, si, so = {}, {}, {}
		local order = J.Generator.Category.order
		for n, it in items do
			local i = n - 1
			local actions = {}
			for _, a in it:actions(nil) do
				table.insert(actions, a)
			end
			table.insert(
				st,
				line(
					"ST",
					i,
					cname(Class.of(it)),
					it:image(),
					esc(it:title()),
					esc(it:name()),
					esc(it:status()),
					it:isIdentified(),
					it:isUpgradable(),
					it:visiblyUpgraded(),
					it:visiblyCursed(),
					esc(it:defaultAction()),
					table.concat(actions, ",")
				)
			)
			table.insert(si, line("SI", i, esc(it:info())))
			table.insert(so, line("SO", i, if order(it) >= 32767 then "image" else str(order(it))))
		end
		expect(want("ST"), st, "titles, names, status, actions")
		expect(want("SI"), si, "info")
		expect(want("SO"), so, "Generator.Category.order")
	end),

	["Item, Bag and Heap saves, collect, detach and heap order match the original"] = world(function()
		standIns()
		local bi = {}
		local ws = Class.make(J.WornShortsword)
		ws:upgrade(2)
		ws:identify()
		ws.augment = J.Weapon.Augment.DAMAGE
		table.insert(bi, ws)
		local ca = Class.make(J.ClothArmor)
		ca:upgrade(1)
		ca.cursedKnown = true
		ca.augment = J.Armor.Augment.EVASION
		table.insert(bi, ca)
		local st = Class.make(J.ThrowingStone)
		st.setID = J.MissileWeapon.setIdOf(Long.parse("1234567890123456789"))
		st:damage(30)
		st:identify()
		table.insert(bi, st)
		local w = Class.make(J.Waterskin)
		w:fill()
		table.insert(bi, w)
		local f = Class.make(J.Food)
		f:quantity(3)
		table.insert(bi, f)
		table.insert(bi, Class.make(J.Gold, 77))
		table.insert(bi, Class.make(J.Dewdrop))

		local javaItems = jsons("BI")
		check(#javaItems == #bi, "one fixture save per item")
		for i, item in bi do
			local text = bundled("item", item)
			check(
				canonText(text) == canonText(javaItems[i]),
				`item {i}: the port saves\n{text}\nthe original\n{javaItems[i]}`
			)
			-- the original's save, restored by the port and saved again, is the same save
			local back = J.Bundle.read(javaItems[i]):get("item")
			check(Class.of(back) == Class.of(item), `item {i} restores as its class`)
			check(canonText(bundled("item", back)) == canonText(javaItems[i]), `item {i} round-trips`)
		end

		-- a bag sorts what it collects
		local bag = Class.make(J.Bag)
		local bc = {}
		for _, i in
			{
				Class.make(J.Gold, 5),
				st,
				Class.make(J.Food),
				Class.make(J.Waterskin),
				ws,
				Class.make(J.VelvetPouch),
				ca,
				Class.make(J.Food),
				Class.make(J.Dewdrop),
			}
		do
			table.insert(bc, line("BC", cname(Class.of(i)), i:collect(bag)))
		end
		expect(want("BC"), bc, "collect")
		local order = {}
		for _, i in bag.items do
			table.insert(order, cname(Class.of(i)) .. "x" .. str(i:quantity()))
		end
		expect(want("BO"), { line("BO", table.concat(order, ",")) }, "the bag's order")
		local bagText = bundled("item", bag)
		check(canonText(bagText) == canonText(jsons("BB")[1]), "the bag saves as the original's")
		local bagBack = J.Bundle.read(jsons("BB")[1]):get("item")
		check(canonText(bundled("item", bagBack)) == canonText(jsons("BB")[1]), "the bag round-trips")

		-- detach and split
		local bd = {}
		local one = st:detach(bag)
		table.insert(
			bd,
			line(
				"BD",
				desc(one),
				st:quantity(),
				one.parent == st,
				fb(one:durabilityLeft()),
				fb(st:durabilityLeft()),
				one:isSimilar(st)
			)
		)
		local dupe = ws:duplicate()
		local virt = ws:virtual()
		table.insert(bd, line("BD", desc(dupe), dupe.levelKnown, desc(virt), virt.levelKnown))
		expect(want("BD"), bd, "detach, duplicate, virtual")

		-- a heap
		local Heap = J.Heap
		local function heap(h: any): string
			local s = {}
			for _, i in h.items do
				table.insert(s, Class.simpleName(Class.of(i)) .. "x" .. str(i:quantity()))
			end
			return line(h.type:name(), h.haunted, if #s == 0 then "-" else table.concat(s, ","))
		end
		local bh = {}
		local h = Class.make(Heap)
		h.pos = 5
		h.type = Heap.Type.CHEST
		h:drop(Class.make(J.Gold, 10))
		table.insert(bh, line("BH", "drop", heap(h)))
		h:drop(Class.make(J.Dewdrop))
		table.insert(bh, line("BH", "drop", heap(h)))
		h:drop(Class.make(J.Gold, 5))
		table.insert(bh, line("BH", "drop", heap(h)))
		local a1 = Class.make(J.ThrowingStone)
		a1.setID = J.MissileWeapon.setIdOf(Long.fromNumber(42))
		a1:damage(60)
		local a2 = Class.make(J.ThrowingStone)
		a2.setID = J.MissileWeapon.setIdOf(Long.fromNumber(42))
		a2:damage(70)
		h:drop(a1)
		h:drop(a2)
		table.insert(bh, line("BH", "stones", heap(h), fb(a1:durabilityLeft()), fb(a2:durabilityLeft())))
		local hf = Class.make(J.Food)
		h:drop(hf)
		h:drop(Class.make(J.Food))
		h:drop(Class.make(J.Dewdrop))
		h:drop(Class.make(J.ClothArmor))
		table.insert(bh, line("BH", "drop", heap(h)))
		h:replace(hf, Class.make(J.Gold, 3))
		table.insert(bh, line("BH", "replace", heap(h)))
		local cursed = Class.make(J.ClothArmor)
		cursed.cursed = true
		h:drop(cursed)
		h:setHauntedIfCursed()
		table.insert(bh, line("BH", "haunted", heap(h), cursed.cursedKnown))
		table.insert(bh, line("BH", "pickup", desc(h:pickUp()), heap(h)))
		h:remove(h.items:getLast())
		table.insert(bh, line("BH", "remove", heap(h)))
		local heapText = bundled("heap", h)
		check(canonText(heapText) == canonText(jsons("BJ")[1]), "the heap saves as the original's")
		local heapBack = J.Bundle.read(jsons("BJ")[1]):get("heap")
		check(canonText(bundled("heap", heapBack)) == canonText(jsons("BJ")[1]), "the heap round-trips")

		local sale = Class.make(Heap)
		sale.type = Heap.Type.FOR_SALE
		sale:drop(Class.make(J.Gold, 4))
		sale:drop(Class.make(J.Gold, 6))
		sale:drop(Class.make(J.Dewdrop))
		table.insert(bh, line("BH", "sale", heap(sale)))
		expect(want("BH"), bh, "heap order")
	end),
}
