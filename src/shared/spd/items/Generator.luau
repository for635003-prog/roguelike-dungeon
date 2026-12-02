-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Generator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A category's seed is a long of any 64 bits: a Long.box (docs/PORTING.md section 5). Overloads
-- (section 9): random() / random(category) / random(class), randomUsingDefaults() /
-- randomUsingDefaults(category), randomArmor() / randomArmor(floorSet), randomWeapon and
-- randomMissile with or without a floor set and a useDefaults flag, undoDrop(item) /
-- undoDrop(class): one function each, told apart by their arguments.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Long = J.Long

local Generator = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Generator")

local PKG = "com.shatteredpixel.shatteredpixeldungeon."

local Category = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.items.Generator$Category", {
	{ "TRINKET", 0, 0, "items.trinkets.Trinket" },

	{ "WEAPON", 2, 2, "items.weapon.melee.MeleeWeapon" },
	{ "WEP_T1", 0, 0, "items.weapon.melee.MeleeWeapon" },
	{ "WEP_T2", 0, 0, "items.weapon.melee.MeleeWeapon" },
	{ "WEP_T3", 0, 0, "items.weapon.melee.MeleeWeapon" },
	{ "WEP_T4", 0, 0, "items.weapon.melee.MeleeWeapon" },
	{ "WEP_T5", 0, 0, "items.weapon.melee.MeleeWeapon" },

	{ "ARMOR", 2, 1, "items.armor.Armor" },

	{ "MISSILE", 1, 2, "items.weapon.missiles.MissileWeapon" },
	{ "MIS_T1", 0, 0, "items.weapon.missiles.MissileWeapon" },
	{ "MIS_T2", 0, 0, "items.weapon.missiles.MissileWeapon" },
	{ "MIS_T3", 0, 0, "items.weapon.missiles.MissileWeapon" },
	{ "MIS_T4", 0, 0, "items.weapon.missiles.MissileWeapon" },
	{ "MIS_T5", 0, 0, "items.weapon.missiles.MissileWeapon" },

	{ "WAND", 1, 1, "items.wands.Wand" },
	{ "RING", 1, 0, "items.rings.Ring" },
	{ "ARTIFACT", 0, 1, "items.artifacts.Artifact" },

	{ "FOOD", 0, 0, "items.food.Food" },

	{ "POTION", 8, 8, "items.potions.Potion" },
	{ "SEED", 1, 1, "plants.Plant$Seed" },

	{ "SCROLL", 8, 8, "items.scrolls.Scroll" },
	{ "STONE", 1, 1, "items.stones.Runestone" },

	{ "GOLD", 10, 10, "items.Gold" },
}, function(self: any, firstProb: number, secondProb: number, superClass: string)
	self.classes = nil

	--some item types use a deck-based system, where the probs decrement as items are picked
	-- until they are all 0, and then they reset. Those generator classes should define
	-- defaultProbs. If defaultProbs is null then a deck system isn't used.
	--Artifacts in particular don't reset, no duplicates!
	self.probs = nil
	self.defaultProbs = nil

	--some items types have two decks and swap between them
	-- this enforces more consistency while still allowing for better precision
	self.defaultProbs2 = nil
	self.using2ndProbs = false
	--but in such cases we still need a reference to the full deck in case of non-deck generation
	self.defaultProbsTotal = nil

	--These variables are used as a part of the deck system, to ensure that drops are consistent
	-- regardless of when they occur (either as part of seeded levelgen, or random item drops)
	self.seed = nil
	self.dropped = 0

	--game has two decks of 35 items for overall category probs
	--one deck has a ring and extra armor, the other has an artifact and extra thrown weapon
	--Note that pure random drops only happen as part of levelgen atm, so no seed is needed here
	self.firstProb = firstProb
	self.secondProb = secondProb
	-- the class itself is looked up by initTables, as it may not be ported
	self._superClassName = superClass
	self.superClass = nil
end)
Generator.Category = Category

local function cls(name: string): any
	return J.Item.classFor(PKG .. name)
end

local function classes(...: string): any
	local n = select("#", ...)
	local a = JArray.new(n)
	for i = 1, n do
		a[i - 1] = cls((select(i, ...)))
	end
	return a
end

local probs = JArray.of

--some generator categories can have ordering within that category as well
-- note that sub category ordering doesn't need to always include items that belong
-- to that categories superclass, e.g. bombs are ordered within thrown weapons
local subOrderings: any = nil

--in case there are multiple matches, this will return the latest match
function Category.order(item: any): number
	local catResult, subResult = -1, 0
	local values = Category.values()
	for i = 0, values.length - 1 do
		local subOrdering = subOrderings:get(values[i].superClass)
		if subOrdering ~= nil then
			for j = 0, subOrdering:size() - 1 do
				if Class.isA(item, subOrdering:get(j)) then
					catResult = i
					subResult = j
				end
			end
		else
			if Class.isA(item, values[i].superClass) then
				catResult = i
				subResult = 0
			end
		end
	end
	if catResult ~= -1 then
		return catResult * 100 + subResult
	end

	--items without a category-defined order are sorted based on the spritesheet
	return 32767 + item:image()
end

-- Category's static initializer: the class and chance tables.
function Generator.initTables()
	for _, cat in Category.values() do
		cat.superClass = cls(cat._superClassName)
	end

	subOrderings = Class.make(J.HashMap)
	subOrderings:put(
		cls("items.trinkets.Trinket"),
		J.ArrayList.of(cls("items.trinkets.Trinket"), cls("items.trinkets.TrinketCatalyst"))
	)
	subOrderings:put(
		cls("items.weapon.missiles.MissileWeapon"),
		J.ArrayList.of(cls("items.weapon.missiles.MissileWeapon"), cls("items.bombs.Bomb"))
	)
	subOrderings:put(
		cls("items.potions.Potion"),
		J.ArrayList.of(
			cls("items.Waterskin"),
			cls("items.potions.Potion"),
			cls("items.potions.exotic.ExoticPotion"),
			cls("items.potions.brews.Brew"),
			cls("items.potions.elixirs.Elixir"),
			cls("items.LiquidMetal")
		)
	)
	subOrderings:put(
		cls("items.scrolls.Scroll"),
		J.ArrayList.of(
			cls("items.scrolls.Scroll"),
			cls("items.scrolls.exotic.ExoticScroll"),
			cls("items.spells.Spell"),
			cls("items.ArcaneResin")
		)
	)

	local GOLD = Category.GOLD
	GOLD.classes = classes("items.Gold")
	GOLD.probs = probs(1)

	local POTION = Category.POTION
	POTION.classes = classes(
		"items.potions.PotionOfStrength", --2 drop every chapter, see Dungeon.posNeeded()
		"items.potions.PotionOfHealing",
		"items.potions.PotionOfMindVision",
		"items.potions.PotionOfFrost",
		"items.potions.PotionOfLiquidFlame",
		"items.potions.PotionOfToxicGas",
		"items.potions.PotionOfHaste",
		"items.potions.PotionOfInvisibility",
		"items.potions.PotionOfLevitation",
		"items.potions.PotionOfParalyticGas",
		"items.potions.PotionOfPurity",
		"items.potions.PotionOfExperience"
	)
	POTION.defaultProbs = probs(0, 3, 2, 1, 2, 1, 1, 1, 1, 1, 1, 1)
	POTION.defaultProbs2 = probs(0, 3, 2, 2, 1, 2, 1, 1, 1, 1, 1, 0)
	POTION.probs = JArray.clone(POTION.defaultProbs)

	local SEED = Category.SEED
	SEED.classes = classes(
		"plants.Rotberry$Seed", --quest item
		"plants.Sungrass$Seed",
		"plants.Fadeleaf$Seed",
		"plants.Icecap$Seed",
		"plants.Firebloom$Seed",
		"plants.Sorrowmoss$Seed",
		"plants.Swiftthistle$Seed",
		"plants.Blindweed$Seed",
		"plants.Stormvine$Seed",
		"plants.Earthroot$Seed",
		"plants.Mageroyal$Seed",
		"plants.Starflower$Seed"
	)
	SEED.defaultProbs = probs(0, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1)
	SEED.probs = JArray.clone(SEED.defaultProbs)

	local SCROLL = Category.SCROLL
	SCROLL.classes = classes(
		"items.scrolls.ScrollOfUpgrade", --3 drop every chapter, see Dungeon.souNeeded()
		"items.scrolls.ScrollOfIdentify",
		"items.scrolls.ScrollOfRemoveCurse",
		"items.scrolls.ScrollOfMirrorImage",
		"items.scrolls.ScrollOfRecharging",
		"items.scrolls.ScrollOfTeleportation",
		"items.scrolls.ScrollOfLullaby",
		"items.scrolls.ScrollOfMagicMapping",
		"items.scrolls.ScrollOfRage",
		"items.scrolls.ScrollOfRetribution",
		"items.scrolls.ScrollOfTerror",
		"items.scrolls.ScrollOfTransmutation"
	)
	SCROLL.defaultProbs = probs(0, 3, 2, 1, 2, 1, 1, 1, 1, 1, 1, 1)
	SCROLL.defaultProbs2 = probs(0, 3, 2, 2, 1, 2, 1, 1, 1, 1, 1, 0)
	SCROLL.probs = JArray.clone(SCROLL.defaultProbs)

	local STONE = Category.STONE
	STONE.classes = classes(
		"items.stones.StoneOfEnchantment", --1 is guaranteed to drop on floors 6-19
		"items.stones.StoneOfIntuition", --1 additional stone is also dropped on floors 1-3
		"items.stones.StoneOfDetectMagic",
		"items.stones.StoneOfFlock",
		"items.stones.StoneOfShock",
		"items.stones.StoneOfBlink",
		"items.stones.StoneOfDeepSleep",
		"items.stones.StoneOfClairvoyance",
		"items.stones.StoneOfAggression",
		"items.stones.StoneOfBlast",
		"items.stones.StoneOfFear",
		"items.stones.StoneOfAugmentation" --1 is sold in each shop
	)
	STONE.defaultProbs = probs(0, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 0)
	STONE.probs = JArray.clone(STONE.defaultProbs)

	local WAND = Category.WAND
	WAND.classes = classes(
		"items.wands.WandOfMagicMissile",
		"items.wands.WandOfLightning",
		"items.wands.WandOfDisintegration",
		"items.wands.WandOfFireblast",
		"items.wands.WandOfCorrosion",
		"items.wands.WandOfBlastWave",
		"items.wands.WandOfLivingEarth",
		"items.wands.WandOfFrost",
		"items.wands.WandOfPrismaticLight",
		"items.wands.WandOfWarding",
		"items.wands.WandOfTransfusion",
		"items.wands.WandOfCorruption",
		"items.wands.WandOfRegrowth"
	)
	WAND.defaultProbs = probs(3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3)
	WAND.probs = JArray.clone(WAND.defaultProbs)

	--see generator.randomWeapon
	local WEAPON = Category.WEAPON
	WEAPON.classes = classes()
	WEAPON.probs = probs()

	local WEP_T1 = Category.WEP_T1
	WEP_T1.classes = classes(
		"items.weapon.melee.WornShortsword",
		"items.weapon.melee.MagesStaff",
		"items.weapon.melee.Dagger",
		"items.weapon.melee.Gloves",
		"items.weapon.melee.Rapier",
		"items.weapon.melee.Cudgel"
	)
	WEP_T1.defaultProbs = probs(2, 0, 2, 2, 2, 2)
	WEP_T1.probs = JArray.clone(WEP_T1.defaultProbs)

	local WEP_T2 = Category.WEP_T2
	WEP_T2.classes = classes(
		"items.weapon.melee.Shortsword",
		"items.weapon.melee.HandAxe",
		"items.weapon.melee.Spear",
		"items.weapon.melee.Quarterstaff",
		"items.weapon.melee.Dirk",
		"items.weapon.melee.Sickle",
		"items.quest.Pickaxe"
	)
	WEP_T2.defaultProbs = probs(2, 2, 2, 2, 2, 2, 0)
	WEP_T2.probs = JArray.clone(WEP_T2.defaultProbs)

	local WEP_T3 = Category.WEP_T3
	WEP_T3.classes = classes(
		"items.weapon.melee.Sword",
		"items.weapon.melee.Mace",
		"items.weapon.melee.Scimitar",
		"items.weapon.melee.RoundShield",
		"items.weapon.melee.Sai",
		"items.weapon.melee.Whip"
	)
	WEP_T3.defaultProbs = probs(2, 2, 2, 2, 2, 2)
	WEP_T3.probs = JArray.clone(WEP_T3.defaultProbs)

	local WEP_T4 = Category.WEP_T4
	WEP_T4.classes = classes(
		"items.weapon.melee.Longsword",
		"items.weapon.melee.BattleAxe",
		"items.weapon.melee.Flail",
		"items.weapon.melee.RunicBlade",
		"items.weapon.melee.AssassinsBlade",
		"items.weapon.melee.Crossbow",
		"items.weapon.melee.Katana"
	)
	WEP_T4.defaultProbs = probs(2, 2, 2, 2, 2, 2, 2)
	WEP_T4.probs = JArray.clone(WEP_T4.defaultProbs)

	local WEP_T5 = Category.WEP_T5
	WEP_T5.classes = classes(
		"items.weapon.melee.Greatsword",
		"items.weapon.melee.WarHammer",
		"items.weapon.melee.Glaive",
		"items.weapon.melee.Greataxe",
		"items.weapon.melee.Greatshield",
		"items.weapon.melee.Gauntlet",
		"items.weapon.melee.WarScythe"
	)
	WEP_T5.defaultProbs = probs(2, 2, 2, 2, 2, 2, 2)
	WEP_T5.probs = JArray.clone(WEP_T5.defaultProbs)

	--see Generator.randomArmor
	local ARMOR = Category.ARMOR
	ARMOR.classes = classes(
		"items.armor.ClothArmor",
		"items.armor.LeatherArmor",
		"items.armor.MailArmor",
		"items.armor.ScaleArmor",
		"items.armor.PlateArmor",
		"items.armor.WarriorArmor",
		"items.armor.MageArmor",
		"items.armor.RogueArmor",
		"items.armor.HuntressArmor",
		"items.armor.DuelistArmor",
		"items.armor.ClericArmor"
	)
	ARMOR.probs = probs(1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0)

	--see Generator.randomMissile
	local MISSILE = Category.MISSILE
	MISSILE.classes = classes()
	MISSILE.probs = probs()

	local MIS_T1 = Category.MIS_T1
	MIS_T1.classes = classes(
		"items.weapon.missiles.ThrowingStone",
		"items.weapon.missiles.ThrowingKnife",
		"items.weapon.missiles.ThrowingSpike",
		"items.weapon.missiles.darts.Dart"
	)
	MIS_T1.defaultProbs = probs(3, 3, 3, 0)
	MIS_T1.probs = JArray.clone(MIS_T1.defaultProbs)

	local MIS_T2 = Category.MIS_T2
	MIS_T2.classes = classes(
		"items.weapon.missiles.FishingSpear",
		"items.weapon.missiles.ThrowingClub",
		"items.weapon.missiles.Shuriken"
	)
	MIS_T2.defaultProbs = probs(3, 3, 3)
	MIS_T2.probs = JArray.clone(MIS_T2.defaultProbs)

	local MIS_T3 = Category.MIS_T3
	MIS_T3.classes =
		classes("items.weapon.missiles.ThrowingSpear", "items.weapon.missiles.Kunai", "items.weapon.missiles.Bolas")
	MIS_T3.defaultProbs = probs(3, 3, 3)
	MIS_T3.probs = JArray.clone(MIS_T3.defaultProbs)

	local MIS_T4 = Category.MIS_T4
	MIS_T4.classes = classes(
		"items.weapon.missiles.Javelin",
		"items.weapon.missiles.Tomahawk",
		"items.weapon.missiles.HeavyBoomerang"
	)
	MIS_T4.defaultProbs = probs(3, 3, 3)
	MIS_T4.probs = JArray.clone(MIS_T4.defaultProbs)

	local MIS_T5 = Category.MIS_T5
	MIS_T5.classes = classes(
		"items.weapon.missiles.Trident",
		"items.weapon.missiles.ThrowingHammer",
		"items.weapon.missiles.ForceCube"
	)
	MIS_T5.defaultProbs = probs(3, 3, 3)
	MIS_T5.probs = JArray.clone(MIS_T5.defaultProbs)

	local FOOD = Category.FOOD
	FOOD.classes = classes("items.food.Food", "items.food.Pasty", "items.food.MysteryMeat")
	FOOD.defaultProbs = probs(4, 1, 0)
	FOOD.probs = JArray.clone(FOOD.defaultProbs)

	local RING = Category.RING
	RING.classes = classes(
		"items.rings.RingOfAccuracy",
		"items.rings.RingOfArcana",
		"items.rings.RingOfElements",
		"items.rings.RingOfEnergy",
		"items.rings.RingOfEvasion",
		"items.rings.RingOfForce",
		"items.rings.RingOfFuror",
		"items.rings.RingOfHaste",
		"items.rings.RingOfMight",
		"items.rings.RingOfSharpshooting",
		"items.rings.RingOfTenacity",
		"items.rings.RingOfWealth"
	)
	RING.defaultProbs = probs(3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3)
	RING.probs = JArray.clone(RING.defaultProbs)

	local ARTIFACT = Category.ARTIFACT
	ARTIFACT.classes = classes(
		"items.artifacts.AlchemistsToolkit",
		"items.artifacts.ChaliceOfBlood",
		"items.artifacts.CloakOfShadows",
		"items.artifacts.DriedRose",
		"items.artifacts.EtherealChains",
		"items.artifacts.HolyTome",
		"items.artifacts.HornOfPlenty",
		"items.artifacts.MasterThievesArmband",
		"items.artifacts.SandalsOfNature",
		"items.artifacts.SkeletonKey",
		"items.artifacts.TalismanOfForesight",
		"items.artifacts.TimekeepersHourglass",
		"items.artifacts.UnstableSpellbook"
	)
	ARTIFACT.defaultProbs = probs(1, 1, 0, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1)
	ARTIFACT.probs = JArray.clone(ARTIFACT.defaultProbs)

	--Trinkets are unique like artifacts, but unlike them you can only have one at once
	--So we don't need the same enforcement of uniqueness
	local TRINKET = Category.TRINKET
	TRINKET.classes = classes(
		"items.trinkets.RatSkull",
		"items.trinkets.ParchmentScrap",
		"items.trinkets.PetrifiedSeed",
		"items.trinkets.ExoticCrystals",
		"items.trinkets.MossyClump",
		"items.trinkets.DimensionalSundial",
		"items.trinkets.ThirteenLeafClover",
		"items.trinkets.TrapMechanism",
		"items.trinkets.MimicTooth",
		"items.trinkets.WondrousResin",
		"items.trinkets.EyeOfNewt",
		"items.trinkets.SaltCube",
		"items.trinkets.VialOfBlood",
		"items.trinkets.ShardOfOblivion",
		"items.trinkets.ChaoticCenser",
		"items.trinkets.FerretTuft",
		"items.trinkets.CrackedSpyglass"
	)
	TRINKET.defaultProbs = probs(1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1)
	TRINKET.probs = JArray.clone(TRINKET.defaultProbs)

	for _, cat in Category.values() do
		if cat.defaultProbs2 ~= nil then
			cat.defaultProbsTotal = JArray.new(cat.defaultProbs.length, 0)
			for i = 0, cat.defaultProbs.length - 1 do
				cat.defaultProbsTotal[i] = cat.defaultProbs[i] + cat.defaultProbs2[i]
			end
		end
	end
end

function Generator.__clinit()
	Generator.initTables()
end

local floorSetTierProbs = JArray.of(
	probs(0, 75, 20, 4, 1),
	probs(0, 25, 50, 20, 5),
	probs(0, 0, 40, 50, 10),
	probs(0, 0, 20, 40, 40),
	probs(0, 0, 0, 20, 80)
)

local usingFirstDeck = false
local defaultCatProbs: any = nil
local categoryProbs: any = nil

local function statics()
	if categoryProbs == nil then
		defaultCatProbs = Class.make(J.LinkedHashMap)
		categoryProbs = Class.make(J.LinkedHashMap)
	end
end

function Generator.fullReset()
	statics()
	local Random = J.Random
	usingFirstDeck = Random.Int(2) == 0
	Generator.generalReset()
	for _, cat in Category.values() do
		cat.using2ndProbs = cat.defaultProbs2 ~= nil and Random.Int(2) == 0
		Generator.reset(cat)
		if cat.defaultProbs ~= nil then
			cat.seed = Long.box(Random.Long())
			cat.dropped = 0
		end
	end
end

function Generator.generalReset()
	statics()
	for _, cat in Category.values() do
		categoryProbs:put(cat, if usingFirstDeck then cat.firstProb else cat.secondProb)
		defaultCatProbs:put(cat, cat.firstProb + cat.secondProb)
	end
end

function Generator.reset(cat: any)
	if cat.defaultProbs ~= nil then
		if cat.defaultProbs2 ~= nil then
			cat.using2ndProbs = not cat.using2ndProbs
			cat.probs = if cat.using2ndProbs then JArray.clone(cat.defaultProbs2) else JArray.clone(cat.defaultProbs)
		else
			cat.probs = JArray.clone(cat.defaultProbs)
		end
	end
end

local function isClass(x: any): boolean
	return type(x) == "table" and rawget(x, "__fullName") ~= nil
end

--reverts changes to drop chances generates by this item
--equivalent of shuffling the card back into the deck, does not preserve order!
-- undoDrop(item) and undoDrop(class)
function Generator.undoDrop(x: any)
	if not isClass(x) then
		Generator.undoDrop(Class.of(x))
		return
	end
	local c = x
	for _, cat in Category.values() do
		if Class.extends(cat.superClass, c) then
			if cat.defaultProbs == nil then
				continue
			end
			for i = 0, cat.classes.length - 1 do
				if c == cat.classes[i] then
					cat.probs[i] += 1
				end
			end
		end
	end
end

-- the exotic swap random(cat) and randomUsingDefaults(cat) make on a regular potion or scroll
local function exoticSwap(itemCls: any): any
	local Random = J.Random
	local potions = J.ExoticPotion.regToExo
	local scrolls = J.ExoticScroll.regToExo
	if potions:containsKey(itemCls) then
		if Random.Float() < J.ExoticCrystals.consumableExoticChance() then
			itemCls = potions:get(itemCls)
		end
	elseif scrolls:containsKey(itemCls) then
		if Random.Float() < J.ExoticCrystals.consumableExoticChance() then
			itemCls = scrolls:get(itemCls)
		end
	end
	return itemCls
end

local function newInstance(c: any): any
	return J.Item.newInstance(c)
end

-- random(): a category from the deck; random(cat); random(itemClass)
function Generator.random(x: any?): any
	local Random = J.Random
	if x == nil then
		statics()
		local cat = Random.chancesMap(categoryProbs)
		if cat == nil then
			usingFirstDeck = not usingFirstDeck
			Generator.generalReset()
			cat = Random.chancesMap(categoryProbs)
		end
		categoryProbs:put(cat, categoryProbs:get(cat) - 1)

		if cat == Category.SEED then
			--We specifically use defaults for seeds here because, unlike other item categories
			-- their predominant source of drops is grass, not levelgen. This way the majority
			-- of seed drops still use a deck, but the few that are spawned by levelgen are consistent
			return Generator.randomUsingDefaults(cat)
		else
			return Generator.random(cat)
		end
	end

	if isClass(x) then
		return newInstance(x):random()
	end

	local cat = x :: any
	if cat == Category.ARMOR then
		return Generator.randomArmor()
	elseif cat == Category.WEAPON then
		return Generator.randomWeapon()
	elseif cat == Category.MISSILE then
		return Generator.randomMissile()
	elseif cat == Category.ARTIFACT then
		local item = Generator.randomArtifact()
		--if we're out of artifacts, return a ring instead.
		--do not use decks for that ring, as the # of artifacts genned can vary by gameplay
		return if item ~= nil then item else Generator.randomUsingDefaults(Category.RING)
	else
		if cat.defaultProbs ~= nil and cat.seed ~= nil then
			Random.pushGenerator(Long.unbox(cat.seed))
			for _ = 1, cat.dropped do
				Random.Long()
			end
		end

		local i = Random.chances(cat.probs)
		if i == -1 then
			Generator.reset(cat)
			i = Random.chances(cat.probs)
		end
		if cat.defaultProbs ~= nil then
			cat.probs[i] -= 1
		end
		local itemCls = cat.classes[i]

		if cat.defaultProbs ~= nil and cat.seed ~= nil then
			Random.popGenerator()
			cat.dropped += 1
		end

		itemCls = exoticSwap(itemCls)

		return newInstance(itemCls):random()
	end
end

--overrides any deck systems and always uses default probs
-- except for artifacts, which must always use a deck
-- randomUsingDefaults() and randomUsingDefaults(cat)
function Generator.randomUsingDefaults(cat: any?): any
	local Random = J.Random
	if cat == nil then
		statics()
		return Generator.randomUsingDefaults(Random.chancesMap(defaultCatProbs))
	end
	if cat == Category.WEAPON then
		return Generator.randomWeapon(true)
	elseif cat == Category.MISSILE then
		return Generator.randomMissile(true)
	elseif cat.defaultProbs == nil or cat == Category.ARTIFACT then
		return Generator.random(cat)
	elseif cat.defaultProbsTotal ~= nil then
		return newInstance(cat.classes[Random.chances(cat.defaultProbsTotal)]):random()
	else
		local itemCls = cat.classes[Random.chances(cat.defaultProbs)]

		itemCls = exoticSwap(itemCls)

		return newInstance(itemCls):random()
	end
end

local function gateFloorSet(floorSet: number): number
	return J.Jm.toInt(J.GameMath.gate(0, floorSet, floorSetTierProbs.length - 1))
end

-- randomArmor() and randomArmor(floorSet)
function Generator.randomArmor(floorSet: number?): any
	if floorSet == nil then
		return Generator.randomArmor(J.Jm.idiv(J.Dungeon.depth, 5))
	end

	floorSet = gateFloorSet(floorSet)

	local a = newInstance(Category.ARMOR.classes[J.Random.chances(floorSetTierProbs[floorSet])])
	a:random()
	return a
end

Generator.wepTiers = JArray.of(Category.WEP_T1, Category.WEP_T2, Category.WEP_T3, Category.WEP_T4, Category.WEP_T5)

-- randomWeapon(), randomWeapon(floorSet), randomWeapon(useDefaults), randomWeapon(floorSet, useDefaults)
function Generator.randomWeapon(a: any?, b: boolean?): any
	local floorSet: number, useDefaults: boolean
	if type(a) == "number" then
		floorSet, useDefaults = a, b == true
	else
		floorSet, useDefaults = J.Jm.idiv(J.Dungeon.depth, 5), a == true
	end

	floorSet = gateFloorSet(floorSet)

	local w
	local Random = J.Random
	if useDefaults then
		w = Generator.randomUsingDefaults(Generator.wepTiers[Random.chances(floorSetTierProbs[floorSet])])
	else
		w = Generator.random(Generator.wepTiers[Random.chances(floorSetTierProbs[floorSet])])
	end
	return w
end

Generator.misTiers = JArray.of(Category.MIS_T1, Category.MIS_T2, Category.MIS_T3, Category.MIS_T4, Category.MIS_T5)

-- randomMissile(), randomMissile(floorSet), randomMissile(useDefaults), randomMissile(floorSet, useDefaults)
function Generator.randomMissile(a: any?, b: boolean?): any
	local floorSet: number, useDefaults: boolean
	if type(a) == "number" then
		floorSet, useDefaults = a, b == true
	else
		floorSet, useDefaults = J.Jm.idiv(J.Dungeon.depth, 5), a == true
	end

	floorSet = gateFloorSet(floorSet)

	local w
	local Random = J.Random
	if useDefaults then
		w = Generator.randomUsingDefaults(Generator.misTiers[Random.chances(floorSetTierProbs[floorSet])])
	else
		w = Generator.random(Generator.misTiers[Random.chances(floorSetTierProbs[floorSet])])
	end
	return w
end

--enforces uniqueness of artifacts throughout a run.
function Generator.randomArtifact(): any
	local Random = J.Random
	local cat = Category.ARTIFACT

	if cat.defaultProbs ~= nil and cat.seed ~= nil then
		Random.pushGenerator(Long.unbox(cat.seed))
		for _ = 1, cat.dropped do
			Random.Long()
		end
	end

	local i = Random.chances(cat.probs)

	if cat.defaultProbs ~= nil and cat.seed ~= nil then
		Random.popGenerator()
		cat.dropped += 1
	end

	--if no artifacts are left, return null
	if i == -1 then
		return nil
	end

	cat.probs[i] -= 1
	return newInstance(cat.classes[i]):random()
end

function Generator.removeArtifact(artifact: any): boolean
	local cat = Category.ARTIFACT
	for i = 0, cat.classes.length - 1 do
		if cat.classes[i] == artifact and cat.probs[i] > 0 then
			cat.probs[i] = 0
			return true
		end
	end
	return false
end

local FIRST_DECK = "first_deck"
local GENERAL_PROBS = "general_probs"
local CATEGORY_PROBS = "_probs"
local CATEGORY_USING_PROBS2 = "_using_probs2"
local CATEGORY_SEED = "_seed"
local CATEGORY_DROPPED = "_dropped"

function Generator.storeInBundle(bundle: any)
	statics()
	bundle:put(FIRST_DECK, usingFirstDeck)

	local genProbs = categoryProbs:values()
	local storeProbs = JArray.new(genProbs:size(), 0)
	for i = 0, storeProbs.length - 1 do
		storeProbs[i] = genProbs:get(i)
	end
	bundle:put(GENERAL_PROBS, storeProbs)

	for _, cat in Category.values() do
		if cat.defaultProbs == nil then
			continue
		end

		local name = string.lower(cat:name())
		bundle:put(name .. CATEGORY_PROBS, cat.probs)

		if cat.defaultProbs2 ~= nil then
			bundle:put(name .. CATEGORY_USING_PROBS2, cat.using2ndProbs)
		end

		if cat.seed ~= nil then
			bundle:put(name .. CATEGORY_SEED, cat.seed)
			bundle:put(name .. CATEGORY_DROPPED, cat.dropped)
		end
	end
end

function Generator.restoreFromBundle(bundle: any)
	Generator.fullReset()

	usingFirstDeck = bundle:getBoolean(FIRST_DECK)

	local values = Category.values()
	if bundle:contains(GENERAL_PROBS) then
		local p = bundle:getFloatArray(GENERAL_PROBS)
		if p.length == values.length then
			for i = 0, p.length - 1 do
				categoryProbs:put(values[i], p[i])
			end
		end
	end

	for _, cat in values do
		local name = string.lower(cat:name())
		if bundle:contains(name .. CATEGORY_PROBS) then
			local p = bundle:getFloatArray(name .. CATEGORY_PROBS)
			if cat.defaultProbs ~= nil and p.length == cat.defaultProbs.length then
				cat.probs = p
			end
			if bundle:contains(name .. CATEGORY_USING_PROBS2) then
				cat.using2ndProbs = bundle:getBoolean(name .. CATEGORY_USING_PROBS2)
			else
				cat.using2ndProbs = false
			end
			if bundle:contains(name .. CATEGORY_SEED) then
				cat.seed = bundle:getBoxedLong(name .. CATEGORY_SEED)
				cat.dropped = bundle:getInt(name .. CATEGORY_DROPPED)
			end

			--pre-v3.3.0 conversion for artifacts (addition of tome and key)
			if cat == Category.ARTIFACT and p.length ~= cat.defaultProbs.length then
				local keyIDX = 9
				local j = 0
				for i = 0, p.length - 1 do
					if j == keyIDX then
						cat.probs[j] = 1
						j += 1
					end
					cat.probs[j] = p[i]
					j += 1
				end
			end
		end
	end
end

return Generator
