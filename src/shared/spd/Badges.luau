-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/Badges.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The original's `local` badge set is `localBadges` (a Luau keyword). The class and subclass badge
-- maps of the original's static blocks are made on first use (classBadges), so that loading Badges
-- does not load the hero's classes; nothing reads them before that.
--
-- filterReplacedBadges(global) and filterReplacedBadges(list) are one function, told apart by the
-- argument's type. Sets of badges are HashSets: Java walks them in identity-hash order, the port
-- in insertion order (docs/PORTING.md section 4).

local J = require(script.Parent.Parent.J)
local Class = J.Class
local JEnum = J.JEnum

local Badges = Class.new("com.shatteredpixel.shatteredpixeldungeon.Badges")

local BadgeType = JEnum.new("com.shatteredpixel.shatteredpixeldungeon.Badges$BadgeType", {
	"HIDDEN", --internal badges used for data tracking
	"LOCAL", --unlocked on a per-run basis and added to overall player profile
	"GLOBAL", --unlocked for the save profile only, usually over multiple runs
	"JOURNAL", --profile-based and also tied to the journal, which means they even unlock in seeded runs
})
Badges.BadgeType = BadgeType

local JOURNAL, GLOBAL = BadgeType.JOURNAL, BadgeType.GLOBAL

local Badge = JEnum.new("com.shatteredpixel.shatteredpixeldungeon.Badges$Badge", {
	"MASTERY_WARRIOR",
	"MASTERY_MAGE",
	"MASTERY_ROGUE",
	"MASTERY_HUNTRESS",
	"MASTERY_DUELIST",
	"MASTERY_CLERIC",
	"FOUND_RATMOGRIFY",

	--bronze
	{ "UNLOCK_MAGE", 1 },
	{ "UNLOCK_ROGUE", 2 },
	{ "UNLOCK_HUNTRESS", 3 },
	{ "UNLOCK_DUELIST", 4 },
	{ "UNLOCK_CLERIC", 5 },
	{ "MONSTERS_SLAIN_1", 6 },
	{ "MONSTERS_SLAIN_2", 7 },
	{ "GOLD_COLLECTED_1", 8 },
	{ "GOLD_COLLECTED_2", 9 },
	{ "ITEM_LEVEL_1", 10 },
	{ "LEVEL_REACHED_1", 11 },
	{ "STRENGTH_ATTAINED_1", 12 },
	{ "FOOD_EATEN_1", 13 },
	{ "ITEMS_CRAFTED_1", 14 },
	{ "BOSS_SLAIN_1", 15 },
	{ "CATALOG_ONE_EQUIPMENT", 16, JOURNAL },
	{ "DEATH_FROM_FIRE", 17 },
	{ "DEATH_FROM_POISON", 18 },
	{ "DEATH_FROM_GAS", 19 },
	{ "DEATH_FROM_HUNGER", 20 },
	{ "DEATH_FROM_FALLING", 21 },
	{ "RESEARCHER_1", 22, JOURNAL },
	{ "GAMES_PLAYED_1", 23, GLOBAL },
	{ "HIGH_SCORE_1", 24 },

	--silver
	{ "NO_MONSTERS_SLAIN", 32 },
	{ "BOSS_SLAIN_REMAINS", 33 },
	{ "MONSTERS_SLAIN_3", 34 },
	{ "MONSTERS_SLAIN_4", 35 },
	{ "GOLD_COLLECTED_3", 36 },
	{ "GOLD_COLLECTED_4", 37 },
	{ "ITEM_LEVEL_2", 38 },
	{ "ITEM_LEVEL_3", 39 },
	{ "LEVEL_REACHED_2", 40 },
	{ "LEVEL_REACHED_3", 41 },
	{ "STRENGTH_ATTAINED_2", 42 },
	{ "STRENGTH_ATTAINED_3", 43 },
	{ "FOOD_EATEN_2", 44 },
	{ "FOOD_EATEN_3", 45 },
	{ "ITEMS_CRAFTED_2", 46 },
	{ "ITEMS_CRAFTED_3", 47 },
	{ "BOSS_SLAIN_2", 48 },
	{ "BOSS_SLAIN_3", 49 },
	{ "CATALOG_POTIONS_SCROLLS", 50 },
	{ "DEATH_FROM_ENEMY_MAGIC", 51 },
	{ "DEATH_FROM_FRIENDLY_MAGIC", 52 },
	{ "DEATH_FROM_SACRIFICE", 53 },
	"BOSS_SLAIN_1_WARRIOR",
	"BOSS_SLAIN_1_MAGE",
	"BOSS_SLAIN_1_ROGUE",
	"BOSS_SLAIN_1_HUNTRESS",
	"BOSS_SLAIN_1_DUELIST",
	"BOSS_SLAIN_1_CLERIC",
	{ "BOSS_SLAIN_1_ALL_CLASSES", 54, GLOBAL },
	{ "RESEARCHER_2", 55, JOURNAL },
	{ "GAMES_PLAYED_2", 56, GLOBAL },
	{ "HIGH_SCORE_2", 57 },

	--gold
	{ "ENEMY_HAZARDS", 64 },
	{ "PIRANHAS", 65 },
	{ "GRIM_WEAPON", 66 },
	"BAG_BOUGHT_VELVET_POUCH",
	"BAG_BOUGHT_SCROLL_HOLDER",
	"BAG_BOUGHT_POTION_BANDOLIER",
	"BAG_BOUGHT_MAGICAL_HOLSTER",
	{ "ALL_BAGS_BOUGHT", 67 },
	{ "MASTERY_COMBO", 68 },
	{ "MONSTERS_SLAIN_5", 69 },
	{ "GOLD_COLLECTED_5", 70 },
	{ "ITEM_LEVEL_4", 71 },
	{ "LEVEL_REACHED_4", 72 },
	{ "STRENGTH_ATTAINED_4", 73 },
	{ "STRENGTH_ATTAINED_5", 74 },
	{ "FOOD_EATEN_4", 75 },
	{ "FOOD_EATEN_5", 76 },
	{ "ITEMS_CRAFTED_4", 77 },
	{ "ITEMS_CRAFTED_5", 78 },
	{ "BOSS_SLAIN_4", 79 },
	{ "ALL_RARE_ENEMIES", 80, JOURNAL }, --no longer all, just 10 as of v3.1
	{ "DEATH_FROM_GRIM_TRAP", 81 }, --also disintegration traps
	{ "VICTORY", 82 },
	{ "BOSS_CHALLENGE_1", 83 },
	{ "BOSS_CHALLENGE_2", 84 },
	{ "RESEARCHER_3", 85, JOURNAL },
	{ "GAMES_PLAYED_3", 86, GLOBAL },
	{ "HIGH_SCORE_3", 87 },

	--platinum
	{ "MANY_BUFFS", 96 },
	{ "ITEM_LEVEL_5", 97 },
	{ "LEVEL_REACHED_5", 98 },
	{ "HAPPY_END", 99 },
	{ "VICTORY_RANDOM", 100 },
	{ "HAPPY_END_REMAINS", 101 },
	{ "RODNEY", 102, JOURNAL },
	"VICTORY_WARRIOR",
	"VICTORY_MAGE",
	"VICTORY_ROGUE",
	"VICTORY_HUNTRESS",
	"VICTORY_DUELIST",
	"VICTORY_CLERIC",
	{ "VICTORY_ALL_CLASSES", 103, GLOBAL },
	{ "DEATH_FROM_ALL", 104, GLOBAL },
	"BOSS_SLAIN_3_GLADIATOR",
	"BOSS_SLAIN_3_BERSERKER",
	"BOSS_SLAIN_3_WARLOCK",
	"BOSS_SLAIN_3_BATTLEMAGE",
	"BOSS_SLAIN_3_FREERUNNER",
	"BOSS_SLAIN_3_ASSASSIN",
	"BOSS_SLAIN_3_SNIPER",
	"BOSS_SLAIN_3_WARDEN",
	"BOSS_SLAIN_3_CHAMPION",
	"BOSS_SLAIN_3_MONK",
	"BOSS_SLAIN_3_PRIEST",
	"BOSS_SLAIN_3_PALADIN",
	{ "BOSS_SLAIN_3_ALL_SUBCLASSES", 105, GLOBAL },
	{ "BOSS_CHALLENGE_3", 106 },
	{ "BOSS_CHALLENGE_4", 107 },
	{ "RESEARCHER_4", 108, JOURNAL },
	{ "GAMES_PLAYED_4", 109, GLOBAL },
	{ "HIGH_SCORE_4", 110 },
	{ "CHAMPION_1", 111 },

	--diamond
	{ "PACIFIST_ASCENT", 120 },
	{ "TAKING_THE_MICK", 121 }, --This might be the most obscure game reference I've made
	{ "BOSS_CHALLENGE_5", 122 },
	{ "RESEARCHER_5", 123, JOURNAL },
	{ "GAMES_PLAYED_5", 124, GLOBAL },
	{ "HIGH_SCORE_5", 125 },
	{ "CHAMPION_2", 126 },
	{ "CHAMPION_3", 127 },
}, function(self, image: number?, badgeType: any?)
	-- Badge(): this(-1, HIDDEN); Badge(int image): this(image, LOCAL); Badge(int image, BadgeType type)
	if image == nil then
		image, badgeType = -1, BadgeType.HIDDEN
	elseif badgeType == nil then
		badgeType = BadgeType.LOCAL
	end
	self.meta = false
	self.image = image
	self.type = badgeType
end)
Badges.Badge = Badge

function Badge:title(): string
	return J.Messages.get(self, self:name() .. ".title")
end

function Badge:desc(): string
	return J.Messages.get(self, self:name() .. ".desc")
end

local global: any = nil
local localBadges: any = nil -- the original's `local`, a Luau keyword

local saveNeeded = false

Badges.BADGES_FILE = "badges.dat"
local BADGES = "badges"

local removedBadges: any = nil
local renamedBadges: any = nil

function Badges.__clinit()
	localBadges = Class.make(J.HashSet)

	removedBadges = Class.make(J.HashSet)
	--used only for save conversion since v2.5.0, actually removed in v4.0.0
	removedBadges:add("ALL_WEAPONS_IDENTIFIED")
	removedBadges:add("ALL_ARMOR_IDENTIFIED")
	removedBadges:add("ALL_WANDS_IDENTIFIED")
	removedBadges:add("ALL_RINGS_IDENTIFIED")
	removedBadges:add("ALL_ARTIFACTS_IDENTIFIED")
	removedBadges:add("ALL_POTIONS_IDENTIFIED")
	removedBadges:add("ALL_SCROLLS_IDENTIFIED")
	removedBadges:add("ALL_ITEMS_IDENTIFIED")

	renamedBadges = Class.make(J.HashMap)
	--no renamed badges currently
end

function Badges.reset()
	localBadges:clear()
	Badges.loadGlobal()
end

function Badges.restore(bundle: any): any
	local badges = Class.make(J.HashSet)
	if bundle == nil then
		return badges
	end

	local names = bundle:getStringArray(BADGES)
	if names == nil then
		return badges
	end

	for i = 0, names.length - 1 do
		local ok, err = pcall(function()
			if renamedBadges:containsKey(names[i]) then
				names[i] = renamedBadges:get(names[i])
			end
			if not removedBadges:contains(names[i]) then
				badges:add(Badge.valueOf(names[i]))
			end
		end)
		if not ok then
			J.ShatteredPixelDungeon.reportException(err)
		end
	end

	Badges.addReplacedBadges(badges)

	return badges
end

function Badges.store(bundle: any, badges: any)
	Badges.addReplacedBadges(badges)

	local count = 0
	local names = J.JArray.new(badges:size())

	for _, badge in badges do
		names[count] = badge:name()
		count += 1
	end
	bundle:put(BADGES, names)
end

function Badges.loadLocal(bundle: any)
	localBadges = Badges.restore(bundle)
end

function Badges.saveLocal(bundle: any)
	Badges.store(bundle, localBadges)
end

function Badges.loadGlobal()
	if global == nil then
		local ok, result = pcall(J.FileUtils.bundleFromFile, Badges.BADGES_FILE)
		if ok then
			global = Badges.restore(result)
		elseif J.Jm.catches(result, "IOException") then
			global = Class.make(J.HashSet)
		else
			error(result, 0)
		end
	end
end

-- saveGlobal() and saveGlobal(force)
function Badges.saveGlobal(force: boolean?)
	if saveNeeded or force then
		local bundle = Class.make(J.Bundle)
		Badges.store(bundle, global)

		local ok, err = pcall(J.FileUtils.bundleToFile, Badges.BADGES_FILE, bundle)
		if ok then
			saveNeeded = false
		elseif J.Jm.catches(err, "IOException") then
			J.ShatteredPixelDungeon.reportException(err)
		else
			error(err, 0)
		end
	end
end

--clears all loaded data
function Badges.unload()
	global = nil
	localBadges:clear()
	saveNeeded = false
end

function Badges.totalUnlocked(isGlobal: boolean): number
	if isGlobal then
		return global:size()
	else
		return localBadges:size()
	end
end

-- ---------- validators ----------

local displayBadge: (badge: any) -> ()

function Badges.validateMonstersSlain()
	local B = Badge
	local Statistics = J.Statistics
	local badge = nil

	if not localBadges:contains(B.MONSTERS_SLAIN_1) and Statistics.enemiesSlain >= 10 then
		badge = B.MONSTERS_SLAIN_1
		localBadges:add(badge)
	end
	if not localBadges:contains(B.MONSTERS_SLAIN_2) and Statistics.enemiesSlain >= 50 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.MONSTERS_SLAIN_2
		localBadges:add(badge)
	end
	if not localBadges:contains(B.MONSTERS_SLAIN_3) and Statistics.enemiesSlain >= 100 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.MONSTERS_SLAIN_3
		localBadges:add(badge)
	end
	if not localBadges:contains(B.MONSTERS_SLAIN_4) and Statistics.enemiesSlain >= 250 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.MONSTERS_SLAIN_4
		localBadges:add(badge)
	end
	if not localBadges:contains(B.MONSTERS_SLAIN_5) and Statistics.enemiesSlain >= 500 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.MONSTERS_SLAIN_5
		localBadges:add(badge)
	end

	displayBadge(badge)
end

function Badges.validateGoldCollected()
	local B = Badge
	local Statistics = J.Statistics
	local badge = nil

	if not localBadges:contains(B.GOLD_COLLECTED_1) and Statistics.goldCollected >= 250 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.GOLD_COLLECTED_1
		localBadges:add(badge)
	end
	if not localBadges:contains(B.GOLD_COLLECTED_2) and Statistics.goldCollected >= 1000 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.GOLD_COLLECTED_2
		localBadges:add(badge)
	end
	if not localBadges:contains(B.GOLD_COLLECTED_3) and Statistics.goldCollected >= 2500 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.GOLD_COLLECTED_3
		localBadges:add(badge)
	end
	if not localBadges:contains(B.GOLD_COLLECTED_4) and Statistics.goldCollected >= 7500 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.GOLD_COLLECTED_4
		localBadges:add(badge)
	end
	if not localBadges:contains(B.GOLD_COLLECTED_5) and Statistics.goldCollected >= 15000 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.GOLD_COLLECTED_5
		localBadges:add(badge)
	end

	displayBadge(badge)
end

function Badges.validateLevelReached()
	local B = Badge
	local hero = J.Dungeon.hero
	local badge = nil

	if not localBadges:contains(B.LEVEL_REACHED_1) and hero.lvl >= 6 then
		badge = B.LEVEL_REACHED_1
		localBadges:add(badge)
	end
	if not localBadges:contains(B.LEVEL_REACHED_2) and hero.lvl >= 12 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.LEVEL_REACHED_2
		localBadges:add(badge)
	end
	if not localBadges:contains(B.LEVEL_REACHED_3) and hero.lvl >= 18 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.LEVEL_REACHED_3
		localBadges:add(badge)
	end
	if not localBadges:contains(B.LEVEL_REACHED_4) and hero.lvl >= 24 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.LEVEL_REACHED_4
		localBadges:add(badge)
	end
	if not localBadges:contains(B.LEVEL_REACHED_5) and hero.lvl >= 30 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.LEVEL_REACHED_5
		localBadges:add(badge)
	end

	displayBadge(badge)
end

-- Dungeon.hero.STR, the field (Hero's `_STR`), not STR()
function Badges.validateStrengthAttained()
	local B = Badge
	local hero = J.Dungeon.hero
	local badge = nil

	if not localBadges:contains(B.STRENGTH_ATTAINED_1) and hero._STR >= 12 then
		badge = B.STRENGTH_ATTAINED_1
		localBadges:add(badge)
	end
	if not localBadges:contains(B.STRENGTH_ATTAINED_2) and hero._STR >= 14 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.STRENGTH_ATTAINED_2
		localBadges:add(badge)
	end
	if not localBadges:contains(B.STRENGTH_ATTAINED_3) and hero._STR >= 16 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.STRENGTH_ATTAINED_3
		localBadges:add(badge)
	end
	if not localBadges:contains(B.STRENGTH_ATTAINED_4) and hero._STR >= 18 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.STRENGTH_ATTAINED_4
		localBadges:add(badge)
	end
	if not localBadges:contains(B.STRENGTH_ATTAINED_5) and hero._STR >= 20 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.STRENGTH_ATTAINED_5
		localBadges:add(badge)
	end

	displayBadge(badge)
end

function Badges.validateFoodEaten()
	local B = Badge
	local Statistics = J.Statistics
	local badge = nil

	if not localBadges:contains(B.FOOD_EATEN_1) and Statistics.foodEaten >= 10 then
		badge = B.FOOD_EATEN_1
		localBadges:add(badge)
	end
	if not localBadges:contains(B.FOOD_EATEN_2) and Statistics.foodEaten >= 20 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.FOOD_EATEN_2
		localBadges:add(badge)
	end
	if not localBadges:contains(B.FOOD_EATEN_3) and Statistics.foodEaten >= 30 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.FOOD_EATEN_3
		localBadges:add(badge)
	end
	if not localBadges:contains(B.FOOD_EATEN_4) and Statistics.foodEaten >= 40 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.FOOD_EATEN_4
		localBadges:add(badge)
	end
	if not localBadges:contains(B.FOOD_EATEN_5) and Statistics.foodEaten >= 50 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.FOOD_EATEN_5
		localBadges:add(badge)
	end

	displayBadge(badge)
end

function Badges.validateItemsCrafted()
	local B = Badge
	local Statistics = J.Statistics
	local badge = nil

	if not localBadges:contains(B.ITEMS_CRAFTED_1) and Statistics.itemsCrafted >= 3 then
		badge = B.ITEMS_CRAFTED_1
		localBadges:add(badge)
	end
	if not localBadges:contains(B.ITEMS_CRAFTED_2) and Statistics.itemsCrafted >= 8 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.ITEMS_CRAFTED_2
		localBadges:add(badge)
	end
	if not localBadges:contains(B.ITEMS_CRAFTED_3) and Statistics.itemsCrafted >= 15 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.ITEMS_CRAFTED_3
		localBadges:add(badge)
	end
	if not localBadges:contains(B.ITEMS_CRAFTED_4) and Statistics.itemsCrafted >= 24 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.ITEMS_CRAFTED_4
		localBadges:add(badge)
	end
	if not localBadges:contains(B.ITEMS_CRAFTED_5) and Statistics.itemsCrafted >= 35 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.ITEMS_CRAFTED_5
		localBadges:add(badge)
	end

	displayBadge(badge)
end

function Badges.validateHazardAssists()
	if not localBadges:contains(Badge.ENEMY_HAZARDS) and J.Statistics.hazardAssistedKills >= 10 then
		localBadges:add(Badge.ENEMY_HAZARDS)
		displayBadge(Badge.ENEMY_HAZARDS)
	end
end

function Badges.validatePiranhasKilled()
	local badge = nil

	if not localBadges:contains(Badge.PIRANHAS) and J.Statistics.piranhasKilled >= 6 then
		badge = Badge.PIRANHAS
		localBadges:add(badge)
	end

	displayBadge(badge)
end

function Badges.validateItemLevelAquired(item: any)
	-- This method should be called:
	-- 1) When an item is obtained (Item.collect)
	-- 2) When an item is upgraded (ScrollOfUpgrade, ScrollOfWeaponUpgrade, ShortSword, WandOfMagicMissile)
	-- 3) When an item is identified

	-- Note that artifacts should never trigger this badge as they are alternatively upgraded
	if not item.levelKnown or Class.isA(item, J.Artifact) then
		return
	end

	if Class.isA(item, J.MeleeWeapon) then
		Badges.validateDuelistUnlock()
	end

	local B = Badge
	local badge = nil
	if not localBadges:contains(B.ITEM_LEVEL_1) and item:level() >= 3 then
		badge = B.ITEM_LEVEL_1
		localBadges:add(badge)
	end
	if not localBadges:contains(B.ITEM_LEVEL_2) and item:level() >= 6 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.ITEM_LEVEL_2
		localBadges:add(badge)
	end
	if not localBadges:contains(B.ITEM_LEVEL_3) and item:level() >= 9 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.ITEM_LEVEL_3
		localBadges:add(badge)
	end
	if not localBadges:contains(B.ITEM_LEVEL_4) and item:level() >= 12 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.ITEM_LEVEL_4
		localBadges:add(badge)
	end
	if not localBadges:contains(B.ITEM_LEVEL_5) and item:level() >= 15 then
		if badge ~= nil then
			Badges.unlock(badge)
		end
		badge = B.ITEM_LEVEL_5
		localBadges:add(badge)
	end

	displayBadge(badge)
end

function Badges.validateAllBagsBought(bag: any)
	local B = Badge
	local badge = nil
	if Class.isA(bag, J.VelvetPouch) then
		badge = B.BAG_BOUGHT_VELVET_POUCH
	elseif Class.isA(bag, J.ScrollHolder) then
		badge = B.BAG_BOUGHT_SCROLL_HOLDER
	elseif Class.isA(bag, J.PotionBandolier) then
		badge = B.BAG_BOUGHT_POTION_BANDOLIER
	elseif Class.isA(bag, J.MagicalHolster) then
		badge = B.BAG_BOUGHT_MAGICAL_HOLSTER
	end

	if badge ~= nil then
		localBadges:add(badge)

		if
			not localBadges:contains(B.ALL_BAGS_BOUGHT)
			and localBadges:contains(B.BAG_BOUGHT_VELVET_POUCH)
			and localBadges:contains(B.BAG_BOUGHT_SCROLL_HOLDER)
			and localBadges:contains(B.BAG_BOUGHT_POTION_BANDOLIER)
			and localBadges:contains(B.BAG_BOUGHT_MAGICAL_HOLSTER)
		then
			badge = B.ALL_BAGS_BOUGHT
			localBadges:add(badge)
			displayBadge(badge)
		end
	end
end

--several badges all tie into catalog completion
function Badges.validateCatalogBadges()
	local Catalog, Bestiary, Document = J.Catalog, J.Bestiary, J.Document
	local B = Badge

	local totalSeen = 0
	local totalThings = 0

	for _, cat in Catalog.values() do
		totalSeen += cat:totalSeen()
		totalThings += cat:totalItems()
	end

	for _, cat in Bestiary.values() do
		totalSeen += cat:totalSeen()
		totalThings += cat:totalEntities()
	end

	for _, doc in Document.values() do
		if not doc:isLoreDoc() then
			for _, page in doc:pageNames() do
				if doc:isPageFound(page) then
					totalSeen += 1
				end
				totalThings += 1
			end
		end
	end

	--overall unlock badges
	local badge = nil
	if totalSeen >= 40 then
		badge = B.RESEARCHER_1
	end
	if totalSeen >= 80 then
		Badges.unlock(badge)
		badge = B.RESEARCHER_2
	end
	if totalSeen >= 160 then
		Badges.unlock(badge)
		badge = B.RESEARCHER_3
	end
	if totalSeen >= 320 then
		Badges.unlock(badge)
		badge = B.RESEARCHER_4
	end
	if totalSeen == totalThings then
		Badges.unlock(badge)
		badge = B.RESEARCHER_5
	end
	displayBadge(badge)

	--specific task badges

	local qualified = true
	for _, cat in Catalog.equipmentCatalogs do
		if cat ~= Catalog.ENCHANTMENTS and cat ~= Catalog.GLYPHS then
			if cat:totalSeen() == 0 then
				qualified = false
				break
			end
		end
	end
	if qualified then
		displayBadge(B.CATALOG_ONE_EQUIPMENT)
	end

	--doesn't actually use catalogs, but triggers at the same time effectively
	local hero = J.Dungeon.hero
	if
		not localBadges:contains(B.CATALOG_POTIONS_SCROLLS)
		and J.Potion.allKnown()
		and J.Scroll.allKnown()
		and hero ~= nil
		and hero:isAlive()
	then
		localBadges:add(B.CATALOG_POTIONS_SCROLLS)
		displayBadge(B.CATALOG_POTIONS_SCROLLS)
	end

	if Bestiary.RARE:totalSeen() >= 10 then
		displayBadge(B.ALL_RARE_ENEMIES)
	end

	if Document.HALLS_KING:isPageRead(Document.KING_ATTRITION) then
		displayBadge(B.RODNEY)
	end
end

local validateDeathFromAll: () -> ()

function Badges.validateDeathFromFire()
	local badge = Badge.DEATH_FROM_FIRE
	localBadges:add(badge)
	displayBadge(badge)

	validateDeathFromAll()
end

function Badges.validateDeathFromPoison()
	local badge = Badge.DEATH_FROM_POISON
	localBadges:add(badge)
	displayBadge(badge)

	validateDeathFromAll()
end

function Badges.validateDeathFromGas()
	local badge = Badge.DEATH_FROM_GAS
	localBadges:add(badge)
	displayBadge(badge)

	validateDeathFromAll()
end

function Badges.validateDeathFromHunger()
	local badge = Badge.DEATH_FROM_HUNGER
	localBadges:add(badge)
	displayBadge(badge)

	validateDeathFromAll()
end

function Badges.validateDeathFromFalling()
	local badge = Badge.DEATH_FROM_FALLING
	localBadges:add(badge)
	displayBadge(badge)

	validateDeathFromAll()
end

function Badges.validateDeathFromEnemyMagic()
	local badge = Badge.DEATH_FROM_ENEMY_MAGIC
	localBadges:add(badge)
	displayBadge(badge)

	validateDeathFromAll()
end

function Badges.validateDeathFromFriendlyMagic()
	local badge = Badge.DEATH_FROM_FRIENDLY_MAGIC
	localBadges:add(badge)
	displayBadge(badge)

	validateDeathFromAll()
end

function Badges.validateDeathFromSacrifice()
	local badge = Badge.DEATH_FROM_SACRIFICE
	localBadges:add(badge)
	displayBadge(badge)

	validateDeathFromAll()
end

function Badges.validateDeathFromGrimOrDisintTrap()
	local badge = Badge.DEATH_FROM_GRIM_TRAP
	localBadges:add(badge)
	displayBadge(badge)

	validateDeathFromAll()
end

validateDeathFromAll = function()
	local B = Badge
	local isUnlocked = Badges.isUnlocked
	if
		isUnlocked(B.DEATH_FROM_FIRE)
		and isUnlocked(B.DEATH_FROM_POISON)
		and isUnlocked(B.DEATH_FROM_GAS)
		and isUnlocked(B.DEATH_FROM_HUNGER)
		and isUnlocked(B.DEATH_FROM_FALLING)
		and isUnlocked(B.DEATH_FROM_ENEMY_MAGIC)
		and isUnlocked(B.DEATH_FROM_FRIENDLY_MAGIC)
		and isUnlocked(B.DEATH_FROM_SACRIFICE)
		and isUnlocked(B.DEATH_FROM_GRIM_TRAP)
	then
		local badge = B.DEATH_FROM_ALL
		if not isUnlocked(badge) then
			displayBadge(badge)
		end
	end
end

-- LinkedHashMap<HeroClass, Badge> and LinkedHashMap<HeroSubClass, Badge>: the original's static
-- blocks, made on first use here so that loading Badges does not load the hero's classes
local firstBossClassBadges: any = nil
local victoryClassBadges: any = nil
local thirdBossSubclassBadges: any = nil

local function classBadges()
	if firstBossClassBadges ~= nil then
		return
	end
	local HeroClass, HeroSubClass = J.HeroClass, J.HeroSubClass
	local B = Badge

	firstBossClassBadges = Class.make(J.LinkedHashMap)
	firstBossClassBadges:put(HeroClass.WARRIOR, B.BOSS_SLAIN_1_WARRIOR)
	firstBossClassBadges:put(HeroClass.MAGE, B.BOSS_SLAIN_1_MAGE)
	firstBossClassBadges:put(HeroClass.ROGUE, B.BOSS_SLAIN_1_ROGUE)
	firstBossClassBadges:put(HeroClass.HUNTRESS, B.BOSS_SLAIN_1_HUNTRESS)
	firstBossClassBadges:put(HeroClass.DUELIST, B.BOSS_SLAIN_1_DUELIST)
	firstBossClassBadges:put(HeroClass.CLERIC, B.BOSS_SLAIN_1_CLERIC)

	victoryClassBadges = Class.make(J.LinkedHashMap)
	victoryClassBadges:put(HeroClass.WARRIOR, B.VICTORY_WARRIOR)
	victoryClassBadges:put(HeroClass.MAGE, B.VICTORY_MAGE)
	victoryClassBadges:put(HeroClass.ROGUE, B.VICTORY_ROGUE)
	victoryClassBadges:put(HeroClass.HUNTRESS, B.VICTORY_HUNTRESS)
	victoryClassBadges:put(HeroClass.DUELIST, B.VICTORY_DUELIST)
	victoryClassBadges:put(HeroClass.CLERIC, B.VICTORY_CLERIC)

	thirdBossSubclassBadges = Class.make(J.LinkedHashMap)
	thirdBossSubclassBadges:put(HeroSubClass.BERSERKER, B.BOSS_SLAIN_3_BERSERKER)
	thirdBossSubclassBadges:put(HeroSubClass.GLADIATOR, B.BOSS_SLAIN_3_GLADIATOR)
	thirdBossSubclassBadges:put(HeroSubClass.BATTLEMAGE, B.BOSS_SLAIN_3_BATTLEMAGE)
	thirdBossSubclassBadges:put(HeroSubClass.WARLOCK, B.BOSS_SLAIN_3_WARLOCK)
	thirdBossSubclassBadges:put(HeroSubClass.ASSASSIN, B.BOSS_SLAIN_3_ASSASSIN)
	thirdBossSubclassBadges:put(HeroSubClass.FREERUNNER, B.BOSS_SLAIN_3_FREERUNNER)
	thirdBossSubclassBadges:put(HeroSubClass.SNIPER, B.BOSS_SLAIN_3_SNIPER)
	thirdBossSubclassBadges:put(HeroSubClass.WARDEN, B.BOSS_SLAIN_3_WARDEN)
	thirdBossSubclassBadges:put(HeroSubClass.CHAMPION, B.BOSS_SLAIN_3_CHAMPION)
	thirdBossSubclassBadges:put(HeroSubClass.MONK, B.BOSS_SLAIN_3_MONK)
	thirdBossSubclassBadges:put(HeroSubClass.PRIEST, B.BOSS_SLAIN_3_PRIEST)
	thirdBossSubclassBadges:put(HeroSubClass.PALADIN, B.BOSS_SLAIN_3_PALADIN)
end

function Badges.validateBossSlain()
	classBadges()
	local B = Badge
	local Dungeon = J.Dungeon
	local badge = nil
	local depth = Dungeon.depth
	if depth == 5 then
		badge = B.BOSS_SLAIN_1
	elseif depth == 10 then
		badge = B.BOSS_SLAIN_2
	elseif depth == 15 then
		badge = B.BOSS_SLAIN_3
	elseif depth == 20 then
		badge = B.BOSS_SLAIN_4
	end

	if badge ~= nil then
		localBadges:add(badge)
		displayBadge(badge)

		if badge == B.BOSS_SLAIN_1 then
			badge = firstBossClassBadges:get(Dungeon.hero.heroClass)
			if badge == nil then
				return
			end
			localBadges:add(badge)
			Badges.unlock(badge)

			local allUnlocked = true
			for _, b in firstBossClassBadges:values() do
				if not Badges.isUnlocked(b) then
					allUnlocked = false
					break
				end
			end
			if allUnlocked then
				badge = B.BOSS_SLAIN_1_ALL_CLASSES
				if not Badges.isUnlocked(badge) then
					displayBadge(badge)
				end
			end
		elseif badge == B.BOSS_SLAIN_3 then
			badge = thirdBossSubclassBadges:get(Dungeon.hero.subClass)
			if badge == nil then
				return
			end
			localBadges:add(badge)
			Badges.unlock(badge)

			local allUnlocked = true
			for _, b in thirdBossSubclassBadges:values() do
				if not Badges.isUnlocked(b) then
					allUnlocked = false
					break
				end
			end
			if allUnlocked then
				badge = B.BOSS_SLAIN_3_ALL_SUBCLASSES
				if not Badges.isUnlocked(badge) then
					displayBadge(badge)
				end
			end
		end

		if J.Statistics.qualifiedForBossRemainsBadge and Dungeon.hero.belongings:getItem(J.RemainsItem) ~= nil then
			badge = B.BOSS_SLAIN_REMAINS
			localBadges:add(badge)
			displayBadge(badge)
		end
	end
end

function Badges.validateBossChallengeCompleted()
	local B = Badge
	local badge = nil
	local depth = J.Dungeon.depth
	if depth == 5 then
		badge = B.BOSS_CHALLENGE_1
	elseif depth == 10 then
		badge = B.BOSS_CHALLENGE_2
	elseif depth == 15 then
		badge = B.BOSS_CHALLENGE_3
	elseif depth == 20 then
		badge = B.BOSS_CHALLENGE_4
	elseif depth == 25 then
		badge = B.BOSS_CHALLENGE_5
	end

	if badge ~= nil then
		localBadges:add(badge)
		displayBadge(badge)
	end
end

function Badges.validateMastery()
	local HeroClass = J.HeroClass
	local B = Badge
	local badge = nil
	local heroClass = J.Dungeon.hero.heroClass
	if heroClass == HeroClass.WARRIOR then
		badge = B.MASTERY_WARRIOR
	elseif heroClass == HeroClass.MAGE then
		badge = B.MASTERY_MAGE
	elseif heroClass == HeroClass.ROGUE then
		badge = B.MASTERY_ROGUE
	elseif heroClass == HeroClass.HUNTRESS then
		badge = B.MASTERY_HUNTRESS
	elseif heroClass == HeroClass.DUELIST then
		badge = B.MASTERY_DUELIST
	elseif heroClass == HeroClass.CLERIC then
		badge = B.MASTERY_CLERIC
	end

	Badges.unlock(badge)
end

function Badges.validateRatmogrify()
	Badges.unlock(Badge.FOUND_RATMOGRIFY)
end

function Badges.validateMageUnlock()
	if J.Statistics.upgradesUsed >= 1 and not Badges.isUnlocked(Badge.UNLOCK_MAGE) then
		displayBadge(Badge.UNLOCK_MAGE)
	end
end

function Badges.validateRogueUnlock()
	if J.Statistics.sneakAttacks >= 10 and not Badges.isUnlocked(Badge.UNLOCK_ROGUE) then
		displayBadge(Badge.UNLOCK_ROGUE)
	end
end

function Badges.validateHuntressUnlock()
	if J.Statistics.thrownAttacks >= 10 and not Badges.isUnlocked(Badge.UNLOCK_HUNTRESS) then
		displayBadge(Badge.UNLOCK_HUNTRESS)
	end
end

function Badges.validateDuelistUnlock()
	local hero = J.Dungeon.hero
	local MeleeWeapon = J.MeleeWeapon
	if
		not Badges.isUnlocked(Badge.UNLOCK_DUELIST)
		and hero ~= nil
		and Class.isA(hero.belongings._weapon, MeleeWeapon)
		and hero.belongings._weapon.tier >= 2
		and hero.belongings._weapon:STRReq() <= hero:STR()
	then
		-- the original's two branches show the same badge: one condition
		if
			(hero.belongings._weapon:isIdentified() and hero.belongings._weapon:STRReq() <= hero:STR())
			or (not hero.belongings._weapon:isIdentified() and hero.belongings._weapon:STRReq(0) <= hero:STR())
		then
			displayBadge(Badge.UNLOCK_DUELIST)
		end
	end
end

function Badges.validateClericUnlock()
	if not Badges.isUnlocked(Badge.UNLOCK_CLERIC) then
		displayBadge(Badge.UNLOCK_CLERIC)
	end
end

function Badges.validateMasteryCombo(n: number)
	if not localBadges:contains(Badge.MASTERY_COMBO) and n == 10 then
		local badge = Badge.MASTERY_COMBO
		localBadges:add(badge)
		displayBadge(badge)
	end
end

function Badges.validateVictory()
	classBadges()
	local hero = J.Dungeon.hero

	local badge = Badge.VICTORY
	localBadges:add(badge)
	displayBadge(badge)

	--technically player can also not spend talent points if they want for some reason
	if J.Statistics.qualifiedForRandomVictoryBadge and hero.subClass ~= nil and hero.armorAbility ~= nil then
		badge = Badge.VICTORY_RANDOM
		localBadges:add(badge)
		displayBadge(badge)
	end

	badge = victoryClassBadges:get(hero.heroClass)
	if badge == nil then
		return
	end
	localBadges:add(badge)
	Badges.unlock(badge)

	local allUnlocked = true
	for _, b in victoryClassBadges:values() do
		if not Badges.isUnlocked(b) then
			allUnlocked = false
			break
		end
	end
	if allUnlocked then
		badge = Badge.VICTORY_ALL_CLASSES
		displayBadge(badge)
	end
end

function Badges.validateTakingTheMick(cause: any)
	local hero = J.Dungeon.hero
	if
		(cause == hero or Class.isA(cause, J.Explosive.ExplosiveCurseBomb))
		and Class.isA(hero.belongings:attackingWeapon(), J.Pickaxe)
		and hero.belongings:attackingWeapon():level() >= 20
	then
		localBadges:add(Badge.TAKING_THE_MICK)
		displayBadge(Badge.TAKING_THE_MICK)
	end
end

function Badges.validateNoKilling()
	local Statistics = J.Statistics
	if not localBadges:contains(Badge.NO_MONSTERS_SLAIN) and Statistics.completedWithNoKilling then
		local badge = Badge.NO_MONSTERS_SLAIN
		localBadges:add(badge)
		displayBadge(badge)
		Statistics.completedWithNoKilling = false
	end
end

function Badges.validateGrimWeapon()
	if not localBadges:contains(Badge.GRIM_WEAPON) then
		local badge = Badge.GRIM_WEAPON
		localBadges:add(badge)
		displayBadge(badge)
	end
end

function Badges.validateManyBuffs()
	if not localBadges:contains(Badge.MANY_BUFFS) then
		local badge = Badge.MANY_BUFFS
		localBadges:add(badge)
		displayBadge(badge)
	end
end

function Badges.validateGamesPlayed()
	local INSTANCE = J.Rankings.INSTANCE
	local B = Badge
	local badge = nil
	if INSTANCE.totalNumber >= 10 or INSTANCE.wonNumber >= 1 then
		badge = B.GAMES_PLAYED_1
	end
	if INSTANCE.totalNumber >= 25 or INSTANCE.wonNumber >= 3 then
		Badges.unlock(badge)
		badge = B.GAMES_PLAYED_2
	end
	if INSTANCE.totalNumber >= 50 or INSTANCE.wonNumber >= 5 then
		Badges.unlock(badge)
		badge = B.GAMES_PLAYED_3
	end
	if INSTANCE.totalNumber >= 200 or INSTANCE.wonNumber >= 10 then
		Badges.unlock(badge)
		badge = B.GAMES_PLAYED_4
	end
	if INSTANCE.totalNumber >= 1000 or INSTANCE.wonNumber >= 25 then
		Badges.unlock(badge)
		badge = B.GAMES_PLAYED_5
	end

	displayBadge(badge)
end

function Badges.validateHighScore(score: number)
	local B = Badge
	local badge = nil
	if score >= 5000 then
		badge = B.HIGH_SCORE_1
		localBadges:add(badge)
	end
	if score >= 25000 then
		Badges.unlock(badge)
		badge = B.HIGH_SCORE_2
		localBadges:add(badge)
	end
	if score >= 100000 then
		Badges.unlock(badge)
		badge = B.HIGH_SCORE_3
		localBadges:add(badge)
	end
	if score >= 250000 then
		Badges.unlock(badge)
		badge = B.HIGH_SCORE_4
		localBadges:add(badge)
	end
	if score >= 1000000 then
		Badges.unlock(badge)
		badge = B.HIGH_SCORE_5
		localBadges:add(badge)
	end

	displayBadge(badge)
end

function Badges.validateHappyEnd()
	localBadges:add(Badge.HAPPY_END)
	displayBadge(Badge.HAPPY_END)

	if J.Dungeon.hero.belongings:getItem(J.RemainsItem) ~= nil then
		localBadges:add(Badge.HAPPY_END_REMAINS)
		displayBadge(Badge.HAPPY_END_REMAINS)
	end

	if J.AscensionChallenge.qualifiedForPacifist() then
		localBadges:add(Badge.PACIFIST_ASCENT)
		displayBadge(Badge.PACIFIST_ASCENT)
	end
end

function Badges.validateChampion(challenges: number)
	if challenges == 0 then
		return
	end
	local badge = nil
	if challenges >= 1 then
		badge = Badge.CHAMPION_1
	end
	if challenges >= 3 then
		Badges.unlock(badge)
		badge = Badge.CHAMPION_2
	end
	if challenges >= 6 then
		Badges.unlock(badge)
		badge = Badge.CHAMPION_3
	end
	localBadges:add(badge)
	displayBadge(badge)
end

displayBadge = function(badge: any)
	if badge == nil or (badge.type ~= BadgeType.JOURNAL and J.Dungeon.customSeedText ~= "") then
		return
	end

	local GLog, Messages = J.GLog, J.Messages
	if Badges.isUnlocked(badge) then
		if badge.type == BadgeType.LOCAL then
			GLog.h(Messages.get(Badges, "endorsed", badge:title()))
			GLog.newLine()
		end
	else
		Badges.unlock(badge)

		GLog.h(Messages.get(Badges, "new", badge:title() .. " (" .. badge:desc() .. ")"))
		GLog.newLine()
		J.PixelScene.showBadge(badge)
	end
end

-- ---------- the profile's badges ----------

function Badges.isUnlocked(badge: any): boolean
	return global:contains(badge)
end

function Badges.allUnlocked(): any
	Badges.loadGlobal()
	return Class.make(J.HashSet, global)
end

function Badges.disown(badge: any)
	Badges.loadGlobal()
	global:remove(badge)
	saveNeeded = true
end

function Badges.unlock(badge: any)
	if not Badges.isUnlocked(badge) and (badge.type == BadgeType.JOURNAL or J.Dungeon.customSeedText == "") then
		global:add(badge)
		saveNeeded = true
	end
end

--only show the highest unlocked and the lowest locked
local tierBadgeReplacements: any = nil
--don't show the later badge if the earlier one isn't unlocked
--we aren't too aggressive with this, mainly just want to prevent boss spoilers,
-- and all diamond tier badges must have a gold/plat prerequisite
local prerequisiteBadges: any = nil
--If the summary badge is unlocked, don't show the component badges
local summaryBadgeReplacements: any = nil

local function tables()
	if tierBadgeReplacements ~= nil then
		return
	end
	local of = J.JArray.of
	local B = Badge
	tierBadgeReplacements = of(
		of(B.MONSTERS_SLAIN_1, B.MONSTERS_SLAIN_2, B.MONSTERS_SLAIN_3, B.MONSTERS_SLAIN_4, B.MONSTERS_SLAIN_5),
		of(B.GOLD_COLLECTED_1, B.GOLD_COLLECTED_2, B.GOLD_COLLECTED_3, B.GOLD_COLLECTED_4, B.GOLD_COLLECTED_5),
		of(B.ITEM_LEVEL_1, B.ITEM_LEVEL_2, B.ITEM_LEVEL_3, B.ITEM_LEVEL_4, B.ITEM_LEVEL_5),
		of(B.LEVEL_REACHED_1, B.LEVEL_REACHED_2, B.LEVEL_REACHED_3, B.LEVEL_REACHED_4, B.LEVEL_REACHED_5),
		of(
			B.STRENGTH_ATTAINED_1,
			B.STRENGTH_ATTAINED_2,
			B.STRENGTH_ATTAINED_3,
			B.STRENGTH_ATTAINED_4,
			B.STRENGTH_ATTAINED_5
		),
		of(B.FOOD_EATEN_1, B.FOOD_EATEN_2, B.FOOD_EATEN_3, B.FOOD_EATEN_4, B.FOOD_EATEN_5),
		of(B.ITEMS_CRAFTED_1, B.ITEMS_CRAFTED_2, B.ITEMS_CRAFTED_3, B.ITEMS_CRAFTED_4, B.ITEMS_CRAFTED_5),
		of(B.BOSS_SLAIN_1, B.BOSS_SLAIN_2, B.BOSS_SLAIN_3, B.BOSS_SLAIN_4),
		of(B.RESEARCHER_1, B.RESEARCHER_2, B.RESEARCHER_3, B.RESEARCHER_4, B.RESEARCHER_5),
		of(B.HIGH_SCORE_1, B.HIGH_SCORE_2, B.HIGH_SCORE_3, B.HIGH_SCORE_4, B.HIGH_SCORE_5),
		of(B.GAMES_PLAYED_1, B.GAMES_PLAYED_2, B.GAMES_PLAYED_3, B.GAMES_PLAYED_4, B.GAMES_PLAYED_5),
		of(B.CHAMPION_1, B.CHAMPION_2, B.CHAMPION_3)
	)

	prerequisiteBadges = of(
		of(B.BOSS_SLAIN_1, B.BOSS_CHALLENGE_1),
		of(B.BOSS_SLAIN_2, B.BOSS_CHALLENGE_2),
		of(B.BOSS_SLAIN_3, B.BOSS_CHALLENGE_3),
		of(B.BOSS_SLAIN_4, B.BOSS_CHALLENGE_4),
		of(B.VICTORY, B.BOSS_CHALLENGE_5),
		of(B.HAPPY_END, B.PACIFIST_ASCENT),
		of(B.VICTORY, B.TAKING_THE_MICK)
	)

	summaryBadgeReplacements = of(
		of(B.DEATH_FROM_FIRE, B.DEATH_FROM_ALL),
		of(B.DEATH_FROM_GAS, B.DEATH_FROM_ALL),
		of(B.DEATH_FROM_HUNGER, B.DEATH_FROM_ALL),
		of(B.DEATH_FROM_POISON, B.DEATH_FROM_ALL),
		of(B.DEATH_FROM_FALLING, B.DEATH_FROM_ALL),
		of(B.DEATH_FROM_ENEMY_MAGIC, B.DEATH_FROM_ALL),
		of(B.DEATH_FROM_FRIENDLY_MAGIC, B.DEATH_FROM_ALL),
		of(B.DEATH_FROM_SACRIFICE, B.DEATH_FROM_ALL),
		of(B.DEATH_FROM_GRIM_TRAP, B.DEATH_FROM_ALL)
	)
end

local function leaveBest(list: any, badges: any)
	for i = badges.length - 1, 1, -1 do
		if list:contains(badges[i]) then
			for j = 0, i - 1 do
				list:remove(badges[j])
			end
			break
		end
	end
end

local function leaveWorst(list: any, badges: any)
	for i = 0, badges.length - 1 do
		if list:contains(badges[i]) then
			for j = i + 1, badges.length - 1 do
				list:remove(badges[j])
			end
			break
		end
	end
end

local function addLower(list: any, badges: any)
	for i = badges.length - 1, 1, -1 do
		if list:contains(badges[i]) then
			for j = 0, i - 1 do
				list:add(badges[j])
			end
			break
		end
	end
end

-- filterReplacedBadges(boolean global) or filterReplacedBadges(List<Badge> badges)
function Badges.filterReplacedBadges(arg: any): any
	tables()
	if type(arg) == "boolean" then
		local isGlobal = arg
		local badges = Class.make(J.ArrayList, if isGlobal then global else localBadges)

		badges:removeIf(function(badge)
			return (not isGlobal and badge.type ~= BadgeType.LOCAL) or badge.type == BadgeType.HIDDEN
		end)

		J.Collections.sort(badges)

		return Badges.filterReplacedBadges(badges)
	end

	local badges = arg
	for _, tierReplace in tierBadgeReplacements do
		leaveBest(badges, tierReplace)
	end

	for _, metaReplace in summaryBadgeReplacements do
		leaveBest(badges, metaReplace)
	end

	return badges
end

function Badges.filterBadgesWithoutPrerequisites(badges: any): any
	tables()
	for _, prereqReplace in prerequisiteBadges do
		leaveWorst(badges, prereqReplace)
	end

	for _, tierReplace in tierBadgeReplacements do
		leaveWorst(badges, tierReplace)
	end

	J.Collections.sort(badges)

	return badges
end

function Badges.addReplacedBadges(badges: any): any
	tables()
	for _, tierReplace in tierBadgeReplacements do
		addLower(badges, tierReplace)
	end

	for _, metaReplace in summaryBadgeReplacements do
		addLower(badges, metaReplace)
	end

	return badges
end

--used for badges with completion progress that would otherwise be hard to track
function Badges.showCompletionProgress(badge: any): string?
	if Badges.isUnlocked(badge) then
		return nil
	end
	classBadges()
	local Messages = J.Messages

	local result = "\n"

	if badge == Badge.BOSS_SLAIN_1_ALL_CLASSES then
		for _, cls in J.HeroClass.values() do
			result ..= "\n"
			if Badges.isUnlocked(firstBossClassBadges:get(cls)) then
				result ..= "_" .. Messages.titleCase(cls:title()) .. "_"
			else
				result ..= Messages.titleCase(cls:title())
			end
		end

		return result
	elseif badge == Badge.VICTORY_ALL_CLASSES then
		for _, cls in J.HeroClass.values() do
			result ..= "\n"
			if Badges.isUnlocked(victoryClassBadges:get(cls)) then
				result ..= "_" .. Messages.titleCase(cls:title()) .. "_"
			else
				result ..= Messages.titleCase(cls:title())
			end
		end

		return result
	elseif badge == Badge.BOSS_SLAIN_3_ALL_SUBCLASSES then
		local HeroSubClass = J.HeroSubClass
		for _, cls in HeroSubClass.values() do
			if cls == HeroSubClass.NONE then
				continue
			end
			result ..= "\n"
			if Badges.isUnlocked(thirdBossSubclassBadges:get(cls)) then
				result ..= "_" .. Messages.titleCase(cls:title()) .. "_"
			else
				result ..= Messages.titleCase(cls:title())
			end
		end

		return result
	end

	return nil
end

return Badges
