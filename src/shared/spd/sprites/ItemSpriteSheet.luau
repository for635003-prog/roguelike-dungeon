-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/ItemSpriteSheet.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Converted line by line from the Java. Public constants are fields of the class (Icons' of
-- ItemSpriteSheet.Icons), private ones module locals; each `static {}` block is a `do ... end`
-- run as the module loads, in the original's order. Icons' film is made from its texture when the
-- module loads, as Java makes it when Icons is first used. Icons' private constants keep the names
-- they share with the outer class's (RINGS, SCROLLS...), as in Java.
--# selene: allow(shadowing)

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local ItemSpriteSheet = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSpriteSheet")

ItemSpriteSheet.SIZE = 16

local TX_WIDTH = 256
local TX_HEIGHT = 512

local WIDTH = TX_WIDTH // ItemSpriteSheet.SIZE

ItemSpriteSheet.film = Class.make(J.TextureFilm, TX_WIDTH, TX_HEIGHT, ItemSpriteSheet.SIZE, ItemSpriteSheet.SIZE)

local function xy(x: number, y: number): number
	x -= 1
	y -= 1
	return x + WIDTH * y
end

local function assignItemRect(item: number, width: number, height: number)
	local x = (item % WIDTH) * ItemSpriteSheet.SIZE
	local y = (item // WIDTH) * ItemSpriteSheet.SIZE
	ItemSpriteSheet.film:add(item, x, y, x + width, y + height)
end

local PLACEHOLDERS = xy(1, 1) --18 slots
--SOMETHING is the default item sprite at position 0. May show up ingame if there are bugs.
ItemSpriteSheet.SOMETHING = PLACEHOLDERS + 0
ItemSpriteSheet.WEAPON_HOLDER = PLACEHOLDERS + 1
ItemSpriteSheet.ARMOR_HOLDER = PLACEHOLDERS + 2
ItemSpriteSheet.MISSILE_HOLDER = PLACEHOLDERS + 3
ItemSpriteSheet.WAND_HOLDER = PLACEHOLDERS + 4
ItemSpriteSheet.RING_HOLDER = PLACEHOLDERS + 5
ItemSpriteSheet.ARTIFACT_HOLDER = PLACEHOLDERS + 6
ItemSpriteSheet.TRINKET_HOLDER = PLACEHOLDERS + 7
ItemSpriteSheet.FOOD_HOLDER = PLACEHOLDERS + 8
ItemSpriteSheet.BOMB_HOLDER = PLACEHOLDERS + 9
ItemSpriteSheet.POTION_HOLDER = PLACEHOLDERS + 10
ItemSpriteSheet.SEED_HOLDER = PLACEHOLDERS + 11
ItemSpriteSheet.SCROLL_HOLDER = PLACEHOLDERS + 12
ItemSpriteSheet.STONE_HOLDER = PLACEHOLDERS + 13
ItemSpriteSheet.ELIXIR_HOLDER = PLACEHOLDERS + 14
ItemSpriteSheet.SPELL_HOLDER = PLACEHOLDERS + 15
ItemSpriteSheet.MOB_HOLDER = PLACEHOLDERS + 16
ItemSpriteSheet.DOCUMENT_HOLDER = PLACEHOLDERS + 17
do
	assignItemRect(ItemSpriteSheet.SOMETHING, 8, 13)
	assignItemRect(ItemSpriteSheet.WEAPON_HOLDER, 14, 14)
	assignItemRect(ItemSpriteSheet.ARMOR_HOLDER, 14, 12)
	assignItemRect(ItemSpriteSheet.MISSILE_HOLDER, 15, 15)
	assignItemRect(ItemSpriteSheet.WAND_HOLDER, 14, 14)
	assignItemRect(ItemSpriteSheet.RING_HOLDER, 8, 10)
	assignItemRect(ItemSpriteSheet.ARTIFACT_HOLDER, 15, 15)
	assignItemRect(ItemSpriteSheet.TRINKET_HOLDER, 16, 11)
	assignItemRect(ItemSpriteSheet.FOOD_HOLDER, 15, 11)
	assignItemRect(ItemSpriteSheet.BOMB_HOLDER, 10, 13)
	assignItemRect(ItemSpriteSheet.POTION_HOLDER, 12, 14)
	assignItemRect(ItemSpriteSheet.SEED_HOLDER, 10, 10)
	assignItemRect(ItemSpriteSheet.SCROLL_HOLDER, 15, 14)
	assignItemRect(ItemSpriteSheet.STONE_HOLDER, 14, 12)
	assignItemRect(ItemSpriteSheet.ELIXIR_HOLDER, 12, 14)
	assignItemRect(ItemSpriteSheet.SPELL_HOLDER, 8, 16)
	assignItemRect(ItemSpriteSheet.MOB_HOLDER, 15, 14)
	assignItemRect(ItemSpriteSheet.DOCUMENT_HOLDER, 10, 11)
end

local UNCOLLECTIBLE = xy(3, 2) --14 slots
ItemSpriteSheet.GOLD = UNCOLLECTIBLE + 0
ItemSpriteSheet.ENERGY = UNCOLLECTIBLE + 1

ItemSpriteSheet.DEWDROP = UNCOLLECTIBLE + 3
ItemSpriteSheet.PETAL = UNCOLLECTIBLE + 4
ItemSpriteSheet.SANDBAG = UNCOLLECTIBLE + 5
ItemSpriteSheet.SPIRIT_ARROW = UNCOLLECTIBLE + 6

ItemSpriteSheet.TENGU_BOMB = UNCOLLECTIBLE + 8
ItemSpriteSheet.TENGU_SHOCKER = UNCOLLECTIBLE + 9
ItemSpriteSheet.GEO_BOULDER = UNCOLLECTIBLE + 10
do
	assignItemRect(ItemSpriteSheet.GOLD, 15, 13)
	assignItemRect(ItemSpriteSheet.ENERGY, 16, 16)

	assignItemRect(ItemSpriteSheet.DEWDROP, 10, 9)
	assignItemRect(ItemSpriteSheet.PETAL, 8, 8)
	assignItemRect(ItemSpriteSheet.SANDBAG, 10, 10)
	assignItemRect(ItemSpriteSheet.SPIRIT_ARROW, 11, 11)

	assignItemRect(ItemSpriteSheet.TENGU_BOMB, 10, 10)
	assignItemRect(ItemSpriteSheet.TENGU_SHOCKER, 10, 10)
	assignItemRect(ItemSpriteSheet.GEO_BOULDER, 16, 15)
end

local CONTAINERS = xy(1, 3) --16 slots
ItemSpriteSheet.BONES = CONTAINERS + 0
ItemSpriteSheet.REMAINS = CONTAINERS + 1
ItemSpriteSheet.TOMB = CONTAINERS + 2
ItemSpriteSheet.GRAVE = CONTAINERS + 3
ItemSpriteSheet.CHEST = CONTAINERS + 4
ItemSpriteSheet.LOCKED_CHEST = CONTAINERS + 5
ItemSpriteSheet.CRYSTAL_CHEST = CONTAINERS + 6
ItemSpriteSheet.EBONY_CHEST = CONTAINERS + 7
do
	assignItemRect(ItemSpriteSheet.BONES, 14, 11)
	assignItemRect(ItemSpriteSheet.REMAINS, 14, 11)
	assignItemRect(ItemSpriteSheet.TOMB, 14, 15)
	assignItemRect(ItemSpriteSheet.GRAVE, 14, 15)
	assignItemRect(ItemSpriteSheet.CHEST, 16, 14)
	assignItemRect(ItemSpriteSheet.LOCKED_CHEST, 16, 14)
	assignItemRect(ItemSpriteSheet.CRYSTAL_CHEST, 16, 14)
	assignItemRect(ItemSpriteSheet.EBONY_CHEST, 16, 14)
end

local MISC_CONSUMABLE = xy(1, 4) --32 slots
ItemSpriteSheet.ANKH = MISC_CONSUMABLE + 0
ItemSpriteSheet.STYLUS = MISC_CONSUMABLE + 1
ItemSpriteSheet.SEAL = MISC_CONSUMABLE + 2
ItemSpriteSheet.TORCH = MISC_CONSUMABLE + 3
ItemSpriteSheet.BEACON = MISC_CONSUMABLE + 4
ItemSpriteSheet.HONEYPOT = MISC_CONSUMABLE + 5
ItemSpriteSheet.SHATTPOT = MISC_CONSUMABLE + 6
ItemSpriteSheet.IRON_KEY = MISC_CONSUMABLE + 7
ItemSpriteSheet.GOLDEN_KEY = MISC_CONSUMABLE + 8
ItemSpriteSheet.CRYSTAL_KEY = MISC_CONSUMABLE + 9
ItemSpriteSheet.WORN_KEY = MISC_CONSUMABLE + 10
ItemSpriteSheet.MASK = MISC_CONSUMABLE + 11
ItemSpriteSheet.CROWN = MISC_CONSUMABLE + 12
ItemSpriteSheet.AMULET = MISC_CONSUMABLE + 13
ItemSpriteSheet.MASTERY = MISC_CONSUMABLE + 14
ItemSpriteSheet.KIT = MISC_CONSUMABLE + 15
ItemSpriteSheet.SEAL_SHARD = MISC_CONSUMABLE + 16
ItemSpriteSheet.BROKEN_STAFF = MISC_CONSUMABLE + 17
ItemSpriteSheet.CLOAK_SCRAP = MISC_CONSUMABLE + 18
ItemSpriteSheet.BOW_FRAGMENT = MISC_CONSUMABLE + 19
ItemSpriteSheet.BROKEN_HILT = MISC_CONSUMABLE + 20
ItemSpriteSheet.TORN_PAGE = MISC_CONSUMABLE + 21
ItemSpriteSheet.TRINKET_CATA = MISC_CONSUMABLE + 22

do
	assignItemRect(ItemSpriteSheet.ANKH, 10, 16)
	assignItemRect(ItemSpriteSheet.STYLUS, 12, 13)

	assignItemRect(ItemSpriteSheet.SEAL, 13, 13)
	assignItemRect(ItemSpriteSheet.TORCH, 12, 15)
	assignItemRect(ItemSpriteSheet.BEACON, 16, 15)

	assignItemRect(ItemSpriteSheet.HONEYPOT, 14, 12)
	assignItemRect(ItemSpriteSheet.SHATTPOT, 14, 12)
	assignItemRect(ItemSpriteSheet.IRON_KEY, 8, 14)
	assignItemRect(ItemSpriteSheet.GOLDEN_KEY, 8, 14)
	assignItemRect(ItemSpriteSheet.CRYSTAL_KEY, 8, 14)
	assignItemRect(ItemSpriteSheet.WORN_KEY, 8, 14)
	assignItemRect(ItemSpriteSheet.MASK, 11, 9)
	assignItemRect(ItemSpriteSheet.CROWN, 13, 7)
	assignItemRect(ItemSpriteSheet.AMULET, 16, 16)
	assignItemRect(ItemSpriteSheet.MASTERY, 13, 16)
	assignItemRect(ItemSpriteSheet.KIT, 16, 15)

	assignItemRect(ItemSpriteSheet.SEAL_SHARD, 12, 12)
	assignItemRect(ItemSpriteSheet.BROKEN_STAFF, 14, 10)
	assignItemRect(ItemSpriteSheet.CLOAK_SCRAP, 9, 9)
	assignItemRect(ItemSpriteSheet.BOW_FRAGMENT, 12, 9)
	assignItemRect(ItemSpriteSheet.BROKEN_HILT, 9, 9)
	assignItemRect(ItemSpriteSheet.TORN_PAGE, 11, 13)

	assignItemRect(ItemSpriteSheet.TRINKET_CATA, 12, 11)
end

local BOMBS = xy(1, 6) --16 slots
ItemSpriteSheet.BOMB = BOMBS + 0
ItemSpriteSheet.DBL_BOMB = BOMBS + 1
ItemSpriteSheet.FIRE_BOMB = BOMBS + 2
ItemSpriteSheet.FROST_BOMB = BOMBS + 3
ItemSpriteSheet.REGROWTH_BOMB = BOMBS + 4
ItemSpriteSheet.SMOKE_BOMB = BOMBS + 5
ItemSpriteSheet.FLASHBANG = BOMBS + 6
ItemSpriteSheet.HOLY_BOMB = BOMBS + 7
ItemSpriteSheet.WOOLY_BOMB = BOMBS + 8
ItemSpriteSheet.NOISEMAKER = BOMBS + 9
ItemSpriteSheet.ARCANE_BOMB = BOMBS + 10
ItemSpriteSheet.SHRAPNEL_BOMB = BOMBS + 11

do
	assignItemRect(ItemSpriteSheet.BOMB, 10, 13)
	assignItemRect(ItemSpriteSheet.DBL_BOMB, 14, 13)
	assignItemRect(ItemSpriteSheet.FIRE_BOMB, 13, 12)
	assignItemRect(ItemSpriteSheet.FROST_BOMB, 13, 12)
	assignItemRect(ItemSpriteSheet.REGROWTH_BOMB, 13, 12)
	assignItemRect(ItemSpriteSheet.SMOKE_BOMB, 13, 12)
	assignItemRect(ItemSpriteSheet.FLASHBANG, 10, 13)
	assignItemRect(ItemSpriteSheet.HOLY_BOMB, 10, 13)
	assignItemRect(ItemSpriteSheet.WOOLY_BOMB, 10, 13)
	assignItemRect(ItemSpriteSheet.NOISEMAKER, 10, 13)
	assignItemRect(ItemSpriteSheet.ARCANE_BOMB, 10, 13)
	assignItemRect(ItemSpriteSheet.SHRAPNEL_BOMB, 10, 13)
end

local WEP_TIER1 = xy(1, 7) --8 slots
ItemSpriteSheet.WORN_SHORTSWORD = WEP_TIER1 + 0
ItemSpriteSheet.CUDGEL = WEP_TIER1 + 1
ItemSpriteSheet.GLOVES = WEP_TIER1 + 2
ItemSpriteSheet.RAPIER = WEP_TIER1 + 3
ItemSpriteSheet.DAGGER = WEP_TIER1 + 4
ItemSpriteSheet.MAGES_STAFF = WEP_TIER1 + 5
do
	assignItemRect(ItemSpriteSheet.WORN_SHORTSWORD, 13, 13)
	assignItemRect(ItemSpriteSheet.CUDGEL, 15, 15)
	assignItemRect(ItemSpriteSheet.GLOVES, 12, 16)
	assignItemRect(ItemSpriteSheet.RAPIER, 13, 14)
	assignItemRect(ItemSpriteSheet.DAGGER, 12, 13)
	assignItemRect(ItemSpriteSheet.MAGES_STAFF, 15, 16)
end

local WEP_TIER2 = xy(9, 7) --8 slots
ItemSpriteSheet.SHORTSWORD = WEP_TIER2 + 0
ItemSpriteSheet.HAND_AXE = WEP_TIER2 + 1
ItemSpriteSheet.SPEAR = WEP_TIER2 + 2
ItemSpriteSheet.QUARTERSTAFF = WEP_TIER2 + 3
ItemSpriteSheet.DIRK = WEP_TIER2 + 4
ItemSpriteSheet.SICKLE = WEP_TIER2 + 5
do
	assignItemRect(ItemSpriteSheet.SHORTSWORD, 13, 13)
	assignItemRect(ItemSpriteSheet.HAND_AXE, 12, 14)
	assignItemRect(ItemSpriteSheet.SPEAR, 16, 16)
	assignItemRect(ItemSpriteSheet.QUARTERSTAFF, 16, 16)
	assignItemRect(ItemSpriteSheet.DIRK, 13, 14)
	assignItemRect(ItemSpriteSheet.SICKLE, 15, 15)
end

local WEP_TIER3 = xy(1, 8) --8 slots
ItemSpriteSheet.SWORD = WEP_TIER3 + 0
ItemSpriteSheet.MACE = WEP_TIER3 + 1
ItemSpriteSheet.SCIMITAR = WEP_TIER3 + 2
ItemSpriteSheet.ROUND_SHIELD = WEP_TIER3 + 3
ItemSpriteSheet.SAI = WEP_TIER3 + 4
ItemSpriteSheet.WHIP = WEP_TIER3 + 5
do
	assignItemRect(ItemSpriteSheet.SWORD, 14, 14)
	assignItemRect(ItemSpriteSheet.MACE, 15, 15)
	assignItemRect(ItemSpriteSheet.SCIMITAR, 13, 16)
	assignItemRect(ItemSpriteSheet.ROUND_SHIELD, 16, 16)
	assignItemRect(ItemSpriteSheet.SAI, 16, 16)
	assignItemRect(ItemSpriteSheet.WHIP, 14, 14)
end

local WEP_TIER4 = xy(9, 8) --8 slots
ItemSpriteSheet.LONGSWORD = WEP_TIER4 + 0
ItemSpriteSheet.BATTLE_AXE = WEP_TIER4 + 1
ItemSpriteSheet.FLAIL = WEP_TIER4 + 2
ItemSpriteSheet.RUNIC_BLADE = WEP_TIER4 + 3
ItemSpriteSheet.ASSASSINS_BLADE = WEP_TIER4 + 4
ItemSpriteSheet.CROSSBOW = WEP_TIER4 + 5
ItemSpriteSheet.KATANA = WEP_TIER4 + 6
do
	assignItemRect(ItemSpriteSheet.LONGSWORD, 15, 15)
	assignItemRect(ItemSpriteSheet.BATTLE_AXE, 16, 16)
	assignItemRect(ItemSpriteSheet.FLAIL, 14, 14)
	assignItemRect(ItemSpriteSheet.RUNIC_BLADE, 14, 14)
	assignItemRect(ItemSpriteSheet.ASSASSINS_BLADE, 14, 15)
	assignItemRect(ItemSpriteSheet.CROSSBOW, 15, 15)
	assignItemRect(ItemSpriteSheet.KATANA, 15, 16)
end

local WEP_TIER5 = xy(1, 9) --8 slots
ItemSpriteSheet.GREATSWORD = WEP_TIER5 + 0
ItemSpriteSheet.WAR_HAMMER = WEP_TIER5 + 1
ItemSpriteSheet.GLAIVE = WEP_TIER5 + 2
ItemSpriteSheet.GREATAXE = WEP_TIER5 + 3
ItemSpriteSheet.GREATSHIELD = WEP_TIER5 + 4
ItemSpriteSheet.GAUNTLETS = WEP_TIER5 + 5
ItemSpriteSheet.WAR_SCYTHE = WEP_TIER5 + 6
do
	assignItemRect(ItemSpriteSheet.GREATSWORD, 16, 16)
	assignItemRect(ItemSpriteSheet.WAR_HAMMER, 16, 16)
	assignItemRect(ItemSpriteSheet.GLAIVE, 16, 16)
	assignItemRect(ItemSpriteSheet.GREATAXE, 12, 16)
	assignItemRect(ItemSpriteSheet.GREATSHIELD, 12, 16)
	assignItemRect(ItemSpriteSheet.GAUNTLETS, 13, 15)
	assignItemRect(ItemSpriteSheet.WAR_SCYTHE, 14, 15)
end

--8 free slots

local MISSILE_WEP = xy(1, 10) --16 slots. 3 per tier + bow
ItemSpriteSheet.SPIRIT_BOW = MISSILE_WEP + 0

ItemSpriteSheet.THROWING_SPIKE = MISSILE_WEP + 1
ItemSpriteSheet.THROWING_KNIFE = MISSILE_WEP + 2
ItemSpriteSheet.THROWING_STONE = MISSILE_WEP + 3

ItemSpriteSheet.FISHING_SPEAR = MISSILE_WEP + 4
ItemSpriteSheet.SHURIKEN = MISSILE_WEP + 5
ItemSpriteSheet.THROWING_CLUB = MISSILE_WEP + 6

ItemSpriteSheet.THROWING_SPEAR = MISSILE_WEP + 7
ItemSpriteSheet.BOLAS = MISSILE_WEP + 8
ItemSpriteSheet.KUNAI = MISSILE_WEP + 9

ItemSpriteSheet.JAVELIN = MISSILE_WEP + 10
ItemSpriteSheet.TOMAHAWK = MISSILE_WEP + 11
ItemSpriteSheet.BOOMERANG = MISSILE_WEP + 12

ItemSpriteSheet.TRIDENT = MISSILE_WEP + 13
ItemSpriteSheet.THROWING_HAMMER = MISSILE_WEP + 14
ItemSpriteSheet.FORCE_CUBE = MISSILE_WEP + 15

do
	assignItemRect(ItemSpriteSheet.SPIRIT_BOW, 16, 16)

	assignItemRect(ItemSpriteSheet.THROWING_SPIKE, 11, 10)
	assignItemRect(ItemSpriteSheet.THROWING_KNIFE, 12, 13)
	assignItemRect(ItemSpriteSheet.THROWING_STONE, 12, 10)

	assignItemRect(ItemSpriteSheet.FISHING_SPEAR, 11, 11)
	assignItemRect(ItemSpriteSheet.SHURIKEN, 12, 12)
	assignItemRect(ItemSpriteSheet.THROWING_CLUB, 12, 12)

	assignItemRect(ItemSpriteSheet.THROWING_SPEAR, 13, 13)
	assignItemRect(ItemSpriteSheet.BOLAS, 15, 14)
	assignItemRect(ItemSpriteSheet.KUNAI, 15, 15)

	assignItemRect(ItemSpriteSheet.JAVELIN, 16, 16)
	assignItemRect(ItemSpriteSheet.TOMAHAWK, 13, 13)
	assignItemRect(ItemSpriteSheet.BOOMERANG, 14, 14)

	assignItemRect(ItemSpriteSheet.TRIDENT, 16, 16)
	assignItemRect(ItemSpriteSheet.THROWING_HAMMER, 12, 12)
	assignItemRect(ItemSpriteSheet.FORCE_CUBE, 11, 12)
end

ItemSpriteSheet.DARTS = xy(1, 11) --16 slots
ItemSpriteSheet.DART = ItemSpriteSheet.DARTS + 0
ItemSpriteSheet.ROT_DART = ItemSpriteSheet.DARTS + 1
ItemSpriteSheet.INCENDIARY_DART = ItemSpriteSheet.DARTS + 2
ItemSpriteSheet.ADRENALINE_DART = ItemSpriteSheet.DARTS + 3
ItemSpriteSheet.HEALING_DART = ItemSpriteSheet.DARTS + 4
ItemSpriteSheet.CHILLING_DART = ItemSpriteSheet.DARTS + 5
ItemSpriteSheet.SHOCKING_DART = ItemSpriteSheet.DARTS + 6
ItemSpriteSheet.POISON_DART = ItemSpriteSheet.DARTS + 7
ItemSpriteSheet.CLEANSING_DART = ItemSpriteSheet.DARTS + 8
ItemSpriteSheet.PARALYTIC_DART = ItemSpriteSheet.DARTS + 9
ItemSpriteSheet.HOLY_DART = ItemSpriteSheet.DARTS + 10
ItemSpriteSheet.DISPLACING_DART = ItemSpriteSheet.DARTS + 11
ItemSpriteSheet.BLINDING_DART = ItemSpriteSheet.DARTS + 12
do
	for i = ItemSpriteSheet.DARTS, ItemSpriteSheet.DARTS + 16 - 1 do
		assignItemRect(i, 15, 15)
	end
end

local ARMOR = xy(1, 12) --16 slots
ItemSpriteSheet.ARMOR_CLOTH = ARMOR + 0
ItemSpriteSheet.ARMOR_LEATHER = ARMOR + 1
ItemSpriteSheet.ARMOR_MAIL = ARMOR + 2
ItemSpriteSheet.ARMOR_SCALE = ARMOR + 3
ItemSpriteSheet.ARMOR_PLATE = ARMOR + 4
ItemSpriteSheet.ARMOR_WARRIOR = ARMOR + 5
ItemSpriteSheet.ARMOR_MAGE = ARMOR + 6
ItemSpriteSheet.ARMOR_ROGUE = ARMOR + 7
ItemSpriteSheet.ARMOR_HUNTRESS = ARMOR + 8
ItemSpriteSheet.ARMOR_DUELIST = ARMOR + 9
ItemSpriteSheet.ARMOR_CLERIC = ARMOR + 10
do
	assignItemRect(ItemSpriteSheet.ARMOR_CLOTH, 15, 12)
	assignItemRect(ItemSpriteSheet.ARMOR_LEATHER, 14, 13)
	assignItemRect(ItemSpriteSheet.ARMOR_MAIL, 14, 12)
	assignItemRect(ItemSpriteSheet.ARMOR_SCALE, 14, 11)
	assignItemRect(ItemSpriteSheet.ARMOR_PLATE, 12, 12)
	assignItemRect(ItemSpriteSheet.ARMOR_WARRIOR, 12, 12)
	assignItemRect(ItemSpriteSheet.ARMOR_MAGE, 15, 15)
	assignItemRect(ItemSpriteSheet.ARMOR_ROGUE, 14, 12)
	assignItemRect(ItemSpriteSheet.ARMOR_HUNTRESS, 13, 15)
	assignItemRect(ItemSpriteSheet.ARMOR_DUELIST, 12, 13)
	assignItemRect(ItemSpriteSheet.ARMOR_CLERIC, 13, 14)
end

--16 free slots

local WANDS = xy(1, 14) --16 slots
ItemSpriteSheet.WAND_MAGIC_MISSILE = WANDS + 0
ItemSpriteSheet.WAND_FIREBOLT = WANDS + 1
ItemSpriteSheet.WAND_FROST = WANDS + 2
ItemSpriteSheet.WAND_LIGHTNING = WANDS + 3
ItemSpriteSheet.WAND_DISINTEGRATION = WANDS + 4
ItemSpriteSheet.WAND_PRISMATIC_LIGHT = WANDS + 5
ItemSpriteSheet.WAND_CORROSION = WANDS + 6
ItemSpriteSheet.WAND_LIVING_EARTH = WANDS + 7
ItemSpriteSheet.WAND_BLAST_WAVE = WANDS + 8
ItemSpriteSheet.WAND_CORRUPTION = WANDS + 9
ItemSpriteSheet.WAND_WARDING = WANDS + 10
ItemSpriteSheet.WAND_REGROWTH = WANDS + 11
ItemSpriteSheet.WAND_TRANSFUSION = WANDS + 12
do
	for i = WANDS, WANDS + 16 - 1 do
		assignItemRect(i, 14, 14)
	end
end

local RINGS = xy(1, 15) --16 slots
ItemSpriteSheet.RING_GARNET = RINGS + 0
ItemSpriteSheet.RING_RUBY = RINGS + 1
ItemSpriteSheet.RING_TOPAZ = RINGS + 2
ItemSpriteSheet.RING_EMERALD = RINGS + 3
ItemSpriteSheet.RING_ONYX = RINGS + 4
ItemSpriteSheet.RING_OPAL = RINGS + 5
ItemSpriteSheet.RING_TOURMALINE = RINGS + 6
ItemSpriteSheet.RING_SAPPHIRE = RINGS + 7
ItemSpriteSheet.RING_AMETHYST = RINGS + 8
ItemSpriteSheet.RING_QUARTZ = RINGS + 9
ItemSpriteSheet.RING_AGATE = RINGS + 10
ItemSpriteSheet.RING_DIAMOND = RINGS + 11
do
	for i = RINGS, RINGS + 16 - 1 do
		assignItemRect(i, 8, 10)
	end
end

local ARTIFACTS = xy(1, 16) --32 slots
ItemSpriteSheet.ARTIFACT_CLOAK = ARTIFACTS + 0
ItemSpriteSheet.ARTIFACT_ARMBAND = ARTIFACTS + 1
ItemSpriteSheet.ARTIFACT_CAPE = ARTIFACTS + 2
ItemSpriteSheet.ARTIFACT_TALISMAN = ARTIFACTS + 3
ItemSpriteSheet.ARTIFACT_HOURGLASS = ARTIFACTS + 4
ItemSpriteSheet.ARTIFACT_TOOLKIT = ARTIFACTS + 5
ItemSpriteSheet.ARTIFACT_SPELLBOOK = ARTIFACTS + 6
ItemSpriteSheet.ARTIFACT_BEACON = ARTIFACTS + 7
ItemSpriteSheet.ARTIFACT_CHAINS = ARTIFACTS + 8
ItemSpriteSheet.ARTIFACT_HORN1 = ARTIFACTS + 9
ItemSpriteSheet.ARTIFACT_HORN2 = ARTIFACTS + 10
ItemSpriteSheet.ARTIFACT_HORN3 = ARTIFACTS + 11
ItemSpriteSheet.ARTIFACT_HORN4 = ARTIFACTS + 12
ItemSpriteSheet.ARTIFACT_CHALICE1 = ARTIFACTS + 13
ItemSpriteSheet.ARTIFACT_CHALICE2 = ARTIFACTS + 14
ItemSpriteSheet.ARTIFACT_CHALICE3 = ARTIFACTS + 15
ItemSpriteSheet.ARTIFACT_SANDALS = ARTIFACTS + 16
ItemSpriteSheet.ARTIFACT_SHOES = ARTIFACTS + 17
ItemSpriteSheet.ARTIFACT_BOOTS = ARTIFACTS + 18
ItemSpriteSheet.ARTIFACT_GREAVES = ARTIFACTS + 19
ItemSpriteSheet.ARTIFACT_ROSE1 = ARTIFACTS + 20
ItemSpriteSheet.ARTIFACT_ROSE2 = ARTIFACTS + 21
ItemSpriteSheet.ARTIFACT_ROSE3 = ARTIFACTS + 22
ItemSpriteSheet.ARTIFACT_TOME = ARTIFACTS + 23
ItemSpriteSheet.ARTIFACT_KEY = ARTIFACTS + 24
do
	assignItemRect(ItemSpriteSheet.ARTIFACT_CLOAK, 9, 15)
	assignItemRect(ItemSpriteSheet.ARTIFACT_ARMBAND, 16, 13)
	assignItemRect(ItemSpriteSheet.ARTIFACT_CAPE, 16, 14)
	assignItemRect(ItemSpriteSheet.ARTIFACT_TALISMAN, 15, 13)
	assignItemRect(ItemSpriteSheet.ARTIFACT_HOURGLASS, 13, 16)
	assignItemRect(ItemSpriteSheet.ARTIFACT_TOOLKIT, 15, 13)
	assignItemRect(ItemSpriteSheet.ARTIFACT_SPELLBOOK, 13, 16)
	assignItemRect(ItemSpriteSheet.ARTIFACT_BEACON, 16, 16)
	assignItemRect(ItemSpriteSheet.ARTIFACT_CHAINS, 16, 16)
	assignItemRect(ItemSpriteSheet.ARTIFACT_HORN1, 15, 15)
	assignItemRect(ItemSpriteSheet.ARTIFACT_HORN2, 15, 15)
	assignItemRect(ItemSpriteSheet.ARTIFACT_HORN3, 15, 15)
	assignItemRect(ItemSpriteSheet.ARTIFACT_HORN4, 15, 15)
	assignItemRect(ItemSpriteSheet.ARTIFACT_CHALICE1, 12, 15)
	assignItemRect(ItemSpriteSheet.ARTIFACT_CHALICE2, 12, 15)
	assignItemRect(ItemSpriteSheet.ARTIFACT_CHALICE3, 12, 15)
	assignItemRect(ItemSpriteSheet.ARTIFACT_SANDALS, 16, 6)
	assignItemRect(ItemSpriteSheet.ARTIFACT_SHOES, 16, 6)
	assignItemRect(ItemSpriteSheet.ARTIFACT_BOOTS, 16, 9)
	assignItemRect(ItemSpriteSheet.ARTIFACT_GREAVES, 16, 14)
	assignItemRect(ItemSpriteSheet.ARTIFACT_ROSE1, 14, 14)
	assignItemRect(ItemSpriteSheet.ARTIFACT_ROSE2, 14, 14)
	assignItemRect(ItemSpriteSheet.ARTIFACT_ROSE3, 14, 14)
	assignItemRect(ItemSpriteSheet.ARTIFACT_TOME, 14, 16)
	assignItemRect(ItemSpriteSheet.ARTIFACT_KEY, 8, 16)
end

local TRINKETS = xy(1, 18) --32 slots
ItemSpriteSheet.RAT_SKULL = TRINKETS + 0
ItemSpriteSheet.PARCHMENT_SCRAP = TRINKETS + 1
ItemSpriteSheet.PETRIFIED_SEED = TRINKETS + 2
ItemSpriteSheet.EXOTIC_CRYSTALS = TRINKETS + 3
ItemSpriteSheet.MOSSY_CLUMP = TRINKETS + 4
ItemSpriteSheet.SUNDIAL = TRINKETS + 5
ItemSpriteSheet.CLOVER = TRINKETS + 6
ItemSpriteSheet.TRAP_MECHANISM = TRINKETS + 7
ItemSpriteSheet.MIMIC_TOOTH = TRINKETS + 8
ItemSpriteSheet.WONDROUS_RESIN = TRINKETS + 9
ItemSpriteSheet.EYE_OF_NEWT = TRINKETS + 10
ItemSpriteSheet.SALT_CUBE = TRINKETS + 11
ItemSpriteSheet.BLOOD_VIAL = TRINKETS + 12
ItemSpriteSheet.OBLIVION_SHARD = TRINKETS + 13
ItemSpriteSheet.CHAOTIC_CENSER = TRINKETS + 14
ItemSpriteSheet.FERRET_TUFT = TRINKETS + 15
ItemSpriteSheet.SPYGLASS = TRINKETS + 16
do
	assignItemRect(ItemSpriteSheet.RAT_SKULL, 16, 11)
	assignItemRect(ItemSpriteSheet.PARCHMENT_SCRAP, 10, 14)
	assignItemRect(ItemSpriteSheet.PETRIFIED_SEED, 9, 9)
	assignItemRect(ItemSpriteSheet.EXOTIC_CRYSTALS, 15, 13)
	assignItemRect(ItemSpriteSheet.MOSSY_CLUMP, 12, 11)
	assignItemRect(ItemSpriteSheet.SUNDIAL, 16, 12)
	assignItemRect(ItemSpriteSheet.CLOVER, 11, 15)
	assignItemRect(ItemSpriteSheet.TRAP_MECHANISM, 13, 15)
	assignItemRect(ItemSpriteSheet.MIMIC_TOOTH, 8, 15)
	assignItemRect(ItemSpriteSheet.WONDROUS_RESIN, 12, 11)
	assignItemRect(ItemSpriteSheet.EYE_OF_NEWT, 12, 12)
	assignItemRect(ItemSpriteSheet.SALT_CUBE, 12, 13)
	assignItemRect(ItemSpriteSheet.BLOOD_VIAL, 6, 15)
	assignItemRect(ItemSpriteSheet.OBLIVION_SHARD, 7, 14)
	assignItemRect(ItemSpriteSheet.CHAOTIC_CENSER, 13, 15)
	assignItemRect(ItemSpriteSheet.FERRET_TUFT, 16, 15)
	assignItemRect(ItemSpriteSheet.SPYGLASS, 15, 15)
end

local SCROLLS = xy(1, 20) --16 slots
ItemSpriteSheet.SCROLL_KAUNAN = SCROLLS + 0
ItemSpriteSheet.SCROLL_SOWILO = SCROLLS + 1
ItemSpriteSheet.SCROLL_LAGUZ = SCROLLS + 2
ItemSpriteSheet.SCROLL_YNGVI = SCROLLS + 3
ItemSpriteSheet.SCROLL_GYFU = SCROLLS + 4
ItemSpriteSheet.SCROLL_RAIDO = SCROLLS + 5
ItemSpriteSheet.SCROLL_ISAZ = SCROLLS + 6
ItemSpriteSheet.SCROLL_MANNAZ = SCROLLS + 7
ItemSpriteSheet.SCROLL_NAUDIZ = SCROLLS + 8
ItemSpriteSheet.SCROLL_BERKANAN = SCROLLS + 9
ItemSpriteSheet.SCROLL_ODAL = SCROLLS + 10
ItemSpriteSheet.SCROLL_TIWAZ = SCROLLS + 11

ItemSpriteSheet.ARCANE_RESIN = SCROLLS + 13
do
	for i = SCROLLS, SCROLLS + 16 - 1 do
		assignItemRect(i, 15, 14)
	end
	assignItemRect(ItemSpriteSheet.ARCANE_RESIN, 12, 11)
end

local EXOTIC_SCROLLS = xy(1, 21) --16 slots
ItemSpriteSheet.EXOTIC_KAUNAN = EXOTIC_SCROLLS + 0
ItemSpriteSheet.EXOTIC_SOWILO = EXOTIC_SCROLLS + 1
ItemSpriteSheet.EXOTIC_LAGUZ = EXOTIC_SCROLLS + 2
ItemSpriteSheet.EXOTIC_YNGVI = EXOTIC_SCROLLS + 3
ItemSpriteSheet.EXOTIC_GYFU = EXOTIC_SCROLLS + 4
ItemSpriteSheet.EXOTIC_RAIDO = EXOTIC_SCROLLS + 5
ItemSpriteSheet.EXOTIC_ISAZ = EXOTIC_SCROLLS + 6
ItemSpriteSheet.EXOTIC_MANNAZ = EXOTIC_SCROLLS + 7
ItemSpriteSheet.EXOTIC_NAUDIZ = EXOTIC_SCROLLS + 8
ItemSpriteSheet.EXOTIC_BERKANAN = EXOTIC_SCROLLS + 9
ItemSpriteSheet.EXOTIC_ODAL = EXOTIC_SCROLLS + 10
ItemSpriteSheet.EXOTIC_TIWAZ = EXOTIC_SCROLLS + 11
do
	for i = EXOTIC_SCROLLS, EXOTIC_SCROLLS + 16 - 1 do
		assignItemRect(i, 15, 14)
	end
end

local STONES = xy(1, 22) --16 slots
ItemSpriteSheet.STONE_AGGRESSION = STONES + 0
ItemSpriteSheet.STONE_AUGMENTATION = STONES + 1
ItemSpriteSheet.STONE_FEAR = STONES + 2
ItemSpriteSheet.STONE_BLAST = STONES + 3
ItemSpriteSheet.STONE_BLINK = STONES + 4
ItemSpriteSheet.STONE_CLAIRVOYANCE = STONES + 5
ItemSpriteSheet.STONE_SLEEP = STONES + 6
ItemSpriteSheet.STONE_DETECT = STONES + 7
ItemSpriteSheet.STONE_ENCHANT = STONES + 8
ItemSpriteSheet.STONE_FLOCK = STONES + 9
ItemSpriteSheet.STONE_INTUITION = STONES + 10
ItemSpriteSheet.STONE_SHOCK = STONES + 11
do
	for i = STONES, STONES + 16 - 1 do
		assignItemRect(i, 14, 12)
	end
end

local POTIONS = xy(1, 23) --16 slots
ItemSpriteSheet.POTION_CRIMSON = POTIONS + 0
ItemSpriteSheet.POTION_AMBER = POTIONS + 1
ItemSpriteSheet.POTION_GOLDEN = POTIONS + 2
ItemSpriteSheet.POTION_JADE = POTIONS + 3
ItemSpriteSheet.POTION_TURQUOISE = POTIONS + 4
ItemSpriteSheet.POTION_AZURE = POTIONS + 5
ItemSpriteSheet.POTION_INDIGO = POTIONS + 6
ItemSpriteSheet.POTION_MAGENTA = POTIONS + 7
ItemSpriteSheet.POTION_BISTRE = POTIONS + 8
ItemSpriteSheet.POTION_CHARCOAL = POTIONS + 9
ItemSpriteSheet.POTION_SILVER = POTIONS + 10
ItemSpriteSheet.POTION_IVORY = POTIONS + 11

ItemSpriteSheet.LIQUID_METAL = POTIONS + 13
do
	for i = POTIONS, POTIONS + 16 - 1 do
		assignItemRect(i, 12, 14)
	end
	assignItemRect(ItemSpriteSheet.LIQUID_METAL, 8, 15)
end

local EXOTIC_POTIONS = xy(1, 24) --16 slots
ItemSpriteSheet.EXOTIC_CRIMSON = EXOTIC_POTIONS + 0
ItemSpriteSheet.EXOTIC_AMBER = EXOTIC_POTIONS + 1
ItemSpriteSheet.EXOTIC_GOLDEN = EXOTIC_POTIONS + 2
ItemSpriteSheet.EXOTIC_JADE = EXOTIC_POTIONS + 3
ItemSpriteSheet.EXOTIC_TURQUOISE = EXOTIC_POTIONS + 4
ItemSpriteSheet.EXOTIC_AZURE = EXOTIC_POTIONS + 5
ItemSpriteSheet.EXOTIC_INDIGO = EXOTIC_POTIONS + 6
ItemSpriteSheet.EXOTIC_MAGENTA = EXOTIC_POTIONS + 7
ItemSpriteSheet.EXOTIC_BISTRE = EXOTIC_POTIONS + 8
ItemSpriteSheet.EXOTIC_CHARCOAL = EXOTIC_POTIONS + 9
ItemSpriteSheet.EXOTIC_SILVER = EXOTIC_POTIONS + 10
ItemSpriteSheet.EXOTIC_IVORY = EXOTIC_POTIONS + 11
do
	for i = EXOTIC_POTIONS, EXOTIC_POTIONS + 16 - 1 do
		assignItemRect(i, 12, 13)
	end
end

local SEEDS = xy(1, 25) --16 slots
ItemSpriteSheet.SEED_ROTBERRY = SEEDS + 0
ItemSpriteSheet.SEED_FIREBLOOM = SEEDS + 1
ItemSpriteSheet.SEED_SWIFTTHISTLE = SEEDS + 2
ItemSpriteSheet.SEED_SUNGRASS = SEEDS + 3
ItemSpriteSheet.SEED_ICECAP = SEEDS + 4
ItemSpriteSheet.SEED_STORMVINE = SEEDS + 5
ItemSpriteSheet.SEED_SORROWMOSS = SEEDS + 6
ItemSpriteSheet.SEED_MAGEROYAL = SEEDS + 7
ItemSpriteSheet.SEED_EARTHROOT = SEEDS + 8
ItemSpriteSheet.SEED_STARFLOWER = SEEDS + 9
ItemSpriteSheet.SEED_FADELEAF = SEEDS + 10
ItemSpriteSheet.SEED_BLINDWEED = SEEDS + 11
do
	for i = SEEDS, SEEDS + 16 - 1 do
		assignItemRect(i, 10, 10)
	end
end

local BREWS = xy(1, 26) --8 slots
ItemSpriteSheet.BREW_INFERNAL = BREWS + 0
ItemSpriteSheet.BREW_BLIZZARD = BREWS + 1
ItemSpriteSheet.BREW_SHOCKING = BREWS + 2
ItemSpriteSheet.BREW_CAUSTIC = BREWS + 3
ItemSpriteSheet.BREW_AQUA = BREWS + 4
ItemSpriteSheet.BREW_UNSTABLE = BREWS + 5

local ELIXIRS = xy(9, 26) --8 slots
ItemSpriteSheet.ELIXIR_HONEY = ELIXIRS + 0
ItemSpriteSheet.ELIXIR_AQUA = ELIXIRS + 1
ItemSpriteSheet.ELIXIR_MIGHT = ELIXIRS + 2
ItemSpriteSheet.ELIXIR_DRAGON = ELIXIRS + 3
ItemSpriteSheet.ELIXIR_TOXIC = ELIXIRS + 4
ItemSpriteSheet.ELIXIR_ICY = ELIXIRS + 5
ItemSpriteSheet.ELIXIR_ARCANE = ELIXIRS + 6
ItemSpriteSheet.ELIXIR_FEATHER = ELIXIRS + 7
do
	for i = BREWS, BREWS + 16 - 1 do
		assignItemRect(i, 12, 14)
	end

	assignItemRect(ItemSpriteSheet.BREW_INFERNAL, 11, 13)
	assignItemRect(ItemSpriteSheet.BREW_BLIZZARD, 11, 13)
	assignItemRect(ItemSpriteSheet.BREW_UNSTABLE, 11, 13)
	assignItemRect(ItemSpriteSheet.BREW_AQUA, 9, 11)
end

local SPELLS = xy(1, 27) --16 slots
ItemSpriteSheet.WILD_ENERGY = SPELLS + 0
ItemSpriteSheet.PHASE_SHIFT = SPELLS + 1
ItemSpriteSheet.TELE_GRAB = SPELLS + 2
ItemSpriteSheet.UNSTABLE_SPELL = SPELLS + 3
ItemSpriteSheet.CURSE_INFUSE = SPELLS + 4
ItemSpriteSheet.MAGIC_INFUSE = SPELLS + 5
ItemSpriteSheet.ALCHEMIZE = SPELLS + 6
ItemSpriteSheet.RECYCLE = SPELLS + 7
ItemSpriteSheet.RECLAIM_TRAP = SPELLS + 8
ItemSpriteSheet.RETURN_BEACON = SPELLS + 9
ItemSpriteSheet.SUMMON_ELE = SPELLS + 10
ItemSpriteSheet.SUMMON_ELE_FIRE = SPELLS + 11
ItemSpriteSheet.SUMMON_ELE_FROST = SPELLS + 12
ItemSpriteSheet.SUMMON_ELE_SHOCK = SPELLS + 13
ItemSpriteSheet.SUMMON_ELE_CHAOS = SPELLS + 14

do
	assignItemRect(ItemSpriteSheet.WILD_ENERGY, 6, 15)
	assignItemRect(ItemSpriteSheet.PHASE_SHIFT, 12, 10)
	assignItemRect(ItemSpriteSheet.TELE_GRAB, 10, 10)
	assignItemRect(ItemSpriteSheet.UNSTABLE_SPELL, 12, 13)

	assignItemRect(ItemSpriteSheet.CURSE_INFUSE, 10, 16)
	assignItemRect(ItemSpriteSheet.MAGIC_INFUSE, 10, 14)
	assignItemRect(ItemSpriteSheet.ALCHEMIZE, 12, 12)
	assignItemRect(ItemSpriteSheet.RECYCLE, 12, 13)

	assignItemRect(ItemSpriteSheet.RECLAIM_TRAP, 14, 11)
	assignItemRect(ItemSpriteSheet.RETURN_BEACON, 8, 16)
	assignItemRect(ItemSpriteSheet.SUMMON_ELE, 8, 16)
	assignItemRect(ItemSpriteSheet.SUMMON_ELE_FIRE, 8, 16)
	assignItemRect(ItemSpriteSheet.SUMMON_ELE_FROST, 8, 16)
	assignItemRect(ItemSpriteSheet.SUMMON_ELE_SHOCK, 8, 16)
	assignItemRect(ItemSpriteSheet.SUMMON_ELE_CHAOS, 8, 16)
end

local FOOD = xy(1, 28) --16 slots
ItemSpriteSheet.MEAT = FOOD + 0
ItemSpriteSheet.STEAK = FOOD + 1
ItemSpriteSheet.STEWED = FOOD + 2
ItemSpriteSheet.OVERPRICED = FOOD + 3
ItemSpriteSheet.CARPACCIO = FOOD + 4
ItemSpriteSheet.RATION = FOOD + 5
ItemSpriteSheet.PASTY = FOOD + 6
ItemSpriteSheet.MEAT_PIE = FOOD + 7
ItemSpriteSheet.BLANDFRUIT = FOOD + 8
ItemSpriteSheet.BLAND_CHUNKS = FOOD + 9
ItemSpriteSheet.BERRY = FOOD + 10
ItemSpriteSheet.PHANTOM_MEAT = FOOD + 11
ItemSpriteSheet.SUPPLY_RATION = FOOD + 12
do
	assignItemRect(ItemSpriteSheet.MEAT, 15, 11)
	assignItemRect(ItemSpriteSheet.STEAK, 15, 11)
	assignItemRect(ItemSpriteSheet.STEWED, 15, 11)
	assignItemRect(ItemSpriteSheet.OVERPRICED, 14, 11)
	assignItemRect(ItemSpriteSheet.CARPACCIO, 15, 11)
	assignItemRect(ItemSpriteSheet.RATION, 16, 12)
	assignItemRect(ItemSpriteSheet.PASTY, 16, 11)
	assignItemRect(ItemSpriteSheet.MEAT_PIE, 16, 12)
	assignItemRect(ItemSpriteSheet.BLANDFRUIT, 9, 12)
	assignItemRect(ItemSpriteSheet.BLAND_CHUNKS, 14, 6)
	assignItemRect(ItemSpriteSheet.BERRY, 9, 11)
	assignItemRect(ItemSpriteSheet.PHANTOM_MEAT, 15, 11)
	assignItemRect(ItemSpriteSheet.SUPPLY_RATION, 16, 12)
end

local HOLIDAY_FOOD = xy(1, 29) --16 slots
ItemSpriteSheet.STEAMED_FISH = HOLIDAY_FOOD + 0
ItemSpriteSheet.FISH_LEFTOVER = HOLIDAY_FOOD + 1
ItemSpriteSheet.CHOC_AMULET = HOLIDAY_FOOD + 2
ItemSpriteSheet.EASTER_EGG = HOLIDAY_FOOD + 3
ItemSpriteSheet.RAINBOW_POTION = HOLIDAY_FOOD + 4
ItemSpriteSheet.SHATTERED_CAKE = HOLIDAY_FOOD + 5
ItemSpriteSheet.PUMPKIN_PIE = HOLIDAY_FOOD + 6
ItemSpriteSheet.VANILLA_CAKE = HOLIDAY_FOOD + 7
ItemSpriteSheet.CANDY_CANE = HOLIDAY_FOOD + 8
ItemSpriteSheet.SPARKLING_POTION = HOLIDAY_FOOD + 9
do
	assignItemRect(ItemSpriteSheet.STEAMED_FISH, 16, 12)
	assignItemRect(ItemSpriteSheet.FISH_LEFTOVER, 16, 12)
	assignItemRect(ItemSpriteSheet.CHOC_AMULET, 16, 16)
	assignItemRect(ItemSpriteSheet.EASTER_EGG, 12, 14)
	assignItemRect(ItemSpriteSheet.RAINBOW_POTION, 12, 14)
	assignItemRect(ItemSpriteSheet.SHATTERED_CAKE, 14, 13)
	assignItemRect(ItemSpriteSheet.PUMPKIN_PIE, 16, 12)
	assignItemRect(ItemSpriteSheet.VANILLA_CAKE, 14, 13)
	assignItemRect(ItemSpriteSheet.CANDY_CANE, 13, 16)
	assignItemRect(ItemSpriteSheet.SPARKLING_POTION, 7, 16)
end

local QUEST = xy(1, 30) --16 slots
ItemSpriteSheet.DUST = QUEST + 1
ItemSpriteSheet.CANDLE = QUEST + 2
ItemSpriteSheet.EMBER = QUEST + 3
ItemSpriteSheet.PICKAXE = QUEST + 4
ItemSpriteSheet.ORE = QUEST + 5
ItemSpriteSheet.TOKEN = QUEST + 6
ItemSpriteSheet.BLOB = QUEST + 7
ItemSpriteSheet.SHARD = QUEST + 8
ItemSpriteSheet.ESCAPE = QUEST + 9
ItemSpriteSheet.STATUE = QUEST + 10
do
	assignItemRect(ItemSpriteSheet.DUST, 12, 11)
	assignItemRect(ItemSpriteSheet.CANDLE, 12, 12)
	assignItemRect(ItemSpriteSheet.EMBER, 12, 11)
	assignItemRect(ItemSpriteSheet.PICKAXE, 14, 14)
	assignItemRect(ItemSpriteSheet.ORE, 15, 15)
	assignItemRect(ItemSpriteSheet.TOKEN, 12, 12)
	assignItemRect(ItemSpriteSheet.BLOB, 10, 9)
	assignItemRect(ItemSpriteSheet.SHARD, 8, 10)
	assignItemRect(ItemSpriteSheet.ESCAPE, 8, 16)
	assignItemRect(ItemSpriteSheet.STATUE, 10, 16)
end

local BAGS = xy(1, 31) --16 slots
ItemSpriteSheet.WATERSKIN = BAGS + 0
ItemSpriteSheet.BACKPACK = BAGS + 1
ItemSpriteSheet.POUCH = BAGS + 2
ItemSpriteSheet.HOLDER = BAGS + 3
ItemSpriteSheet.BANDOLIER = BAGS + 4
ItemSpriteSheet.HOLSTER = BAGS + 5
ItemSpriteSheet.VIAL = BAGS + 6
do
	assignItemRect(ItemSpriteSheet.WATERSKIN, 16, 14)
	assignItemRect(ItemSpriteSheet.BACKPACK, 16, 16)
	assignItemRect(ItemSpriteSheet.POUCH, 14, 15)
	assignItemRect(ItemSpriteSheet.HOLDER, 16, 16)
	assignItemRect(ItemSpriteSheet.BANDOLIER, 15, 16)
	assignItemRect(ItemSpriteSheet.HOLSTER, 15, 16)
	assignItemRect(ItemSpriteSheet.VIAL, 12, 12)
end

local DOCUMENTS = xy(1, 32) --16 slots
ItemSpriteSheet.GUIDE_PAGE = DOCUMENTS + 0
ItemSpriteSheet.ALCH_PAGE = DOCUMENTS + 1
ItemSpriteSheet.SEWER_PAGE = DOCUMENTS + 2
ItemSpriteSheet.PRISON_PAGE = DOCUMENTS + 3
ItemSpriteSheet.CAVES_PAGE = DOCUMENTS + 4
ItemSpriteSheet.CITY_PAGE = DOCUMENTS + 5
ItemSpriteSheet.HALLS_PAGE = DOCUMENTS + 6
do
	assignItemRect(ItemSpriteSheet.GUIDE_PAGE, 10, 11)
	assignItemRect(ItemSpriteSheet.ALCH_PAGE, 10, 11)
	assignItemRect(ItemSpriteSheet.SEWER_PAGE, 10, 11)
	assignItemRect(ItemSpriteSheet.PRISON_PAGE, 10, 11)
	assignItemRect(ItemSpriteSheet.CAVES_PAGE, 10, 11)
	assignItemRect(ItemSpriteSheet.CITY_PAGE, 10, 11)
	assignItemRect(ItemSpriteSheet.HALLS_PAGE, 10, 11)
end

--for smaller 8x8 icons that often accompany an item sprite

--for smaller 8x8 icons that often accompany an item sprite
local Icons = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSpriteSheet$Icons")
ItemSpriteSheet.Icons = Icons

local ICONS_WIDTH = 16
Icons.SIZE = 8

Icons.film = Class.make(J.TextureFilm, J.Assets.Sprites.ITEM_ICONS, Icons.SIZE, Icons.SIZE)

local function iconXy(x: number, y: number): number
	x -= 1
	y -= 1
	return x + ICONS_WIDTH * y
end

local function assignIconRect(item: number, width: number, height: number)
	local x = (item % ICONS_WIDTH) * Icons.SIZE
	local y = (item // ICONS_WIDTH) * Icons.SIZE
	Icons.film:add(item, x, y, x + width, y + height)
end

local RINGS = iconXy(1, 1) --16 slots
Icons.RING_ACCURACY = RINGS + 0
Icons.RING_ARCANA = RINGS + 1
Icons.RING_ELEMENTS = RINGS + 2
Icons.RING_ENERGY = RINGS + 3
Icons.RING_EVASION = RINGS + 4
Icons.RING_FORCE = RINGS + 5
Icons.RING_FUROR = RINGS + 6
Icons.RING_HASTE = RINGS + 7
Icons.RING_MIGHT = RINGS + 8
Icons.RING_SHARPSHOOT = RINGS + 9
Icons.RING_TENACITY = RINGS + 10
Icons.RING_WEALTH = RINGS + 11
do
	assignIconRect(Icons.RING_ACCURACY, 7, 7)
	assignIconRect(Icons.RING_ARCANA, 7, 7)
	assignIconRect(Icons.RING_ELEMENTS, 7, 7)
	assignIconRect(Icons.RING_ENERGY, 7, 5)
	assignIconRect(Icons.RING_EVASION, 7, 7)
	assignIconRect(Icons.RING_FORCE, 5, 6)
	assignIconRect(Icons.RING_FUROR, 7, 6)
	assignIconRect(Icons.RING_HASTE, 6, 6)
	assignIconRect(Icons.RING_MIGHT, 7, 7)
	assignIconRect(Icons.RING_SHARPSHOOT, 7, 7)
	assignIconRect(Icons.RING_TENACITY, 6, 6)
	assignIconRect(Icons.RING_WEALTH, 7, 6)
end

--16 free slots

local SCROLLS = iconXy(1, 3) --16 slots
Icons.SCROLL_UPGRADE = SCROLLS + 0
Icons.SCROLL_IDENTIFY = SCROLLS + 1
Icons.SCROLL_REMCURSE = SCROLLS + 2
Icons.SCROLL_MIRRORIMG = SCROLLS + 3
Icons.SCROLL_RECHARGE = SCROLLS + 4
Icons.SCROLL_TELEPORT = SCROLLS + 5
Icons.SCROLL_LULLABY = SCROLLS + 6
Icons.SCROLL_MAGICMAP = SCROLLS + 7
Icons.SCROLL_RAGE = SCROLLS + 8
Icons.SCROLL_RETRIB = SCROLLS + 9
Icons.SCROLL_TERROR = SCROLLS + 10
Icons.SCROLL_TRANSMUTE = SCROLLS + 11
do
	assignIconRect(Icons.SCROLL_UPGRADE, 7, 7)
	assignIconRect(Icons.SCROLL_IDENTIFY, 4, 7)
	assignIconRect(Icons.SCROLL_REMCURSE, 7, 7)
	assignIconRect(Icons.SCROLL_MIRRORIMG, 7, 5)
	assignIconRect(Icons.SCROLL_RECHARGE, 7, 5)
	assignIconRect(Icons.SCROLL_TELEPORT, 7, 7)
	assignIconRect(Icons.SCROLL_LULLABY, 7, 6)
	assignIconRect(Icons.SCROLL_MAGICMAP, 7, 7)
	assignIconRect(Icons.SCROLL_RAGE, 6, 6)
	assignIconRect(Icons.SCROLL_RETRIB, 5, 6)
	assignIconRect(Icons.SCROLL_TERROR, 5, 7)
	assignIconRect(Icons.SCROLL_TRANSMUTE, 7, 7)
end

local EXOTIC_SCROLLS = iconXy(1, 4) --16 slots
Icons.SCROLL_ENCHANT = EXOTIC_SCROLLS + 0
Icons.SCROLL_DIVINATE = EXOTIC_SCROLLS + 1
Icons.SCROLL_ANTIMAGIC = EXOTIC_SCROLLS + 2
Icons.SCROLL_PRISIMG = EXOTIC_SCROLLS + 3
Icons.SCROLL_MYSTENRG = EXOTIC_SCROLLS + 4
Icons.SCROLL_PASSAGE = EXOTIC_SCROLLS + 5
Icons.SCROLL_SIREN = EXOTIC_SCROLLS + 6
Icons.SCROLL_FORESIGHT = EXOTIC_SCROLLS + 7
Icons.SCROLL_CHALLENGE = EXOTIC_SCROLLS + 8
Icons.SCROLL_PSIBLAST = EXOTIC_SCROLLS + 9
Icons.SCROLL_DREAD = EXOTIC_SCROLLS + 10
Icons.SCROLL_METAMORPH = EXOTIC_SCROLLS + 11
do
	assignIconRect(Icons.SCROLL_ENCHANT, 7, 7)
	assignIconRect(Icons.SCROLL_DIVINATE, 7, 6)
	assignIconRect(Icons.SCROLL_ANTIMAGIC, 7, 7)
	assignIconRect(Icons.SCROLL_PRISIMG, 5, 7)
	assignIconRect(Icons.SCROLL_MYSTENRG, 7, 5)
	assignIconRect(Icons.SCROLL_PASSAGE, 5, 7)
	assignIconRect(Icons.SCROLL_SIREN, 7, 6)
	assignIconRect(Icons.SCROLL_FORESIGHT, 7, 5)
	assignIconRect(Icons.SCROLL_CHALLENGE, 7, 7)
	assignIconRect(Icons.SCROLL_PSIBLAST, 5, 6)
	assignIconRect(Icons.SCROLL_DREAD, 5, 7)
	assignIconRect(Icons.SCROLL_METAMORPH, 7, 7)
end

--16 free slots

local POTIONS = iconXy(1, 6) --16 slots
Icons.POTION_STRENGTH = POTIONS + 0
Icons.POTION_HEALING = POTIONS + 1
Icons.POTION_MINDVIS = POTIONS + 2
Icons.POTION_FROST = POTIONS + 3
Icons.POTION_LIQFLAME = POTIONS + 4
Icons.POTION_TOXICGAS = POTIONS + 5
Icons.POTION_HASTE = POTIONS + 6
Icons.POTION_INVIS = POTIONS + 7
Icons.POTION_LEVITATE = POTIONS + 8
Icons.POTION_PARAGAS = POTIONS + 9
Icons.POTION_PURITY = POTIONS + 10
Icons.POTION_EXP = POTIONS + 11
do
	assignIconRect(Icons.POTION_STRENGTH, 7, 7)
	assignIconRect(Icons.POTION_HEALING, 6, 7)
	assignIconRect(Icons.POTION_MINDVIS, 7, 5)
	assignIconRect(Icons.POTION_FROST, 7, 7)
	assignIconRect(Icons.POTION_LIQFLAME, 5, 7)
	assignIconRect(Icons.POTION_TOXICGAS, 7, 7)
	assignIconRect(Icons.POTION_HASTE, 6, 6)
	assignIconRect(Icons.POTION_INVIS, 5, 7)
	assignIconRect(Icons.POTION_LEVITATE, 6, 7)
	assignIconRect(Icons.POTION_PARAGAS, 7, 7)
	assignIconRect(Icons.POTION_PURITY, 5, 7)
	assignIconRect(Icons.POTION_EXP, 7, 7)
end

local EXOTIC_POTIONS = iconXy(1, 7) --16 slots
Icons.POTION_MASTERY = EXOTIC_POTIONS + 0
Icons.POTION_SHIELDING = EXOTIC_POTIONS + 1
Icons.POTION_MAGISIGHT = EXOTIC_POTIONS + 2
Icons.POTION_SNAPFREEZ = EXOTIC_POTIONS + 3
Icons.POTION_DRGBREATH = EXOTIC_POTIONS + 4
Icons.POTION_CORROGAS = EXOTIC_POTIONS + 5
Icons.POTION_STAMINA = EXOTIC_POTIONS + 6
Icons.POTION_SHROUDFOG = EXOTIC_POTIONS + 7
Icons.POTION_STRMCLOUD = EXOTIC_POTIONS + 8
Icons.POTION_EARTHARMR = EXOTIC_POTIONS + 9
Icons.POTION_CLEANSE = EXOTIC_POTIONS + 10
Icons.POTION_DIVINE = EXOTIC_POTIONS + 11
do
	assignIconRect(Icons.POTION_MASTERY, 7, 7)
	assignIconRect(Icons.POTION_SHIELDING, 6, 6)
	assignIconRect(Icons.POTION_MAGISIGHT, 7, 5)
	assignIconRect(Icons.POTION_SNAPFREEZ, 7, 7)
	assignIconRect(Icons.POTION_DRGBREATH, 7, 7)
	assignIconRect(Icons.POTION_CORROGAS, 7, 7)
	assignIconRect(Icons.POTION_STAMINA, 6, 6)
	assignIconRect(Icons.POTION_SHROUDFOG, 7, 7)
	assignIconRect(Icons.POTION_STRMCLOUD, 7, 7)
	assignIconRect(Icons.POTION_EARTHARMR, 6, 6)
	assignIconRect(Icons.POTION_CLEANSE, 7, 7)
	assignIconRect(Icons.POTION_DIVINE, 7, 7)
end

--16 free slots

return ItemSpriteSheet
