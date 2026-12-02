-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/Statistics.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The run's counters: static fields of the module, read and written as Statistics.name, as the
-- original's statics are. floorsExplored holds floats; duration is a float, as Actor adds to it.

local J = require(script.Parent.Parent.J)
local Class = J.Class

local Statistics = Class.new("com.shatteredpixel.shatteredpixeldungeon.Statistics")

Statistics.goldCollected = 0
Statistics.deepestFloor = 0
Statistics.highestAscent = 0
Statistics.enemiesSlain = 0
Statistics.foodEaten = 0
Statistics.itemsCrafted = 0
Statistics.piranhasKilled = 0
Statistics.hazardAssistedKills = 0
Statistics.ankhsUsed = 0
--tracks every item type 'seen' this run (i.e. would be added to catalogs)
Statistics.itemTypesDiscovered = nil :: any

--These are used for score calculation
-- some are built incrementally, most are assigned when full score is calculated
Statistics.progressScore = 0
Statistics.heldItemValue = 0
Statistics.treasureScore = 0
Statistics.floorsExplored = nil :: any
Statistics.exploreScore = 0
Statistics.bossScores = nil :: any
Statistics.totalBossScore = 0
Statistics.questScores = nil :: any
Statistics.totalQuestScore = 0
Statistics.winMultiplier = 0
Statistics.chalMultiplier = 0
Statistics.totalScore = 0

--used for hero unlock badges
Statistics.upgradesUsed = 0
Statistics.sneakAttacks = 0
Statistics.thrownAttacks = 0

Statistics.spawnersAlive = 0

Statistics.duration = 0

Statistics.qualifiedForNoKilling = false
Statistics.completedWithNoKilling = false
Statistics.qualifiedForBossRemainsBadge = false
Statistics.qualifiedForBossChallengeBadge = false
Statistics.qualifiedForRandomVictoryBadge = false

Statistics.vaultInjureWarned = false

Statistics.amuletObtained = false
Statistics.gameWon = false
Statistics.ascended = false

-- the field initializers that make objects
function Statistics.__clinit()
	Statistics.itemTypesDiscovered = Class.make(J.HashSet)
	Statistics.floorsExplored = Class.make(J.SparseArray)
	Statistics.bossScores = J.JArray.new(5, 0)
	Statistics.questScores = J.JArray.new(5, 0)
end

function Statistics.reset()
	Statistics.goldCollected = 0
	Statistics.deepestFloor = 0
	Statistics.highestAscent = 0
	Statistics.enemiesSlain = 0
	Statistics.foodEaten = 0
	Statistics.itemsCrafted = 0
	Statistics.piranhasKilled = 0
	Statistics.hazardAssistedKills = 0
	Statistics.ankhsUsed = 0
	Statistics.itemTypesDiscovered:clear()

	Statistics.progressScore = 0
	Statistics.heldItemValue = 0
	Statistics.treasureScore = 0
	Statistics.floorsExplored = Class.make(J.SparseArray)
	Statistics.exploreScore = 0
	Statistics.bossScores = J.JArray.new(5, 0)
	Statistics.totalBossScore = 0
	Statistics.questScores = J.JArray.new(5, 0)
	Statistics.totalQuestScore = 0
	Statistics.winMultiplier = 1
	Statistics.chalMultiplier = 1
	Statistics.totalScore = 0

	Statistics.upgradesUsed = 0
	Statistics.sneakAttacks = 0
	Statistics.thrownAttacks = 0

	Statistics.spawnersAlive = 0

	Statistics.duration = 0

	Statistics.qualifiedForNoKilling = false
	Statistics.qualifiedForBossRemainsBadge = false
	Statistics.qualifiedForBossChallengeBadge = false
	Statistics.qualifiedForRandomVictoryBadge = J.GamesInProgress.randomizedClass

	Statistics.vaultInjureWarned = false

	Statistics.amuletObtained = false
	Statistics.gameWon = false
	Statistics.ascended = false
end

local GOLD = "score"
local DEEPEST = "maxDepth"
local HIGHEST = "maxAscent"
local SLAIN = "enemiesSlain"
local FOOD = "foodEaten"
local ALCHEMY = "potionsCooked"
local PIRANHAS = "priranhas"
local HAZARD_ASSISTS = "hazard_assists"
local ANKHS = "ankhsUsed"

local PROG_SCORE = "prog_score"
local ITEM_VAL = "item_val"
local TRES_SCORE = "tres_score"
local FLR_EXPL = "flr_expl_"
local EXPL_SCORE = "expl_score"
local BOSS_SCORES = "boss_scores"
local TOT_BOSS = "tot_boss"
local QUEST_SCORES = "quest_scores"
local TOT_QUEST = "tot_quest"
local WIN_MULT = "win_mult"
local CHAL_MULT = "chal_mult"
local TOTAL_SCORE = "total_score"

local UPGRADES = "upgradesUsed"
local SNEAKS = "sneakAttacks"
local THROWN = "thrownAssists"

local ITEM_TYPES_DISCOVERED = "item_types_discovered"

local SPAWNERS = "spawnersAlive"

local DURATION = "duration"

local NO_KILLING_QUALIFIED = "qualifiedForNoKilling"
local BOSS_REMAINS_QUALIFIED = "qualifiedForBossRemainsBadge"
local BOSS_CHALLENGE_QUALIFIED = "qualifiedForBossChallengeBadge"
local RANDOM_VICTORY_QUALIFIED = "qualifiedForRandomVictory"

local AMULET = "amuletObtained"
local WON = "won"
local ASCENDED = "ascended"

function Statistics.storeInBundle(bundle: any)
	bundle:put(GOLD, Statistics.goldCollected)
	bundle:put(DEEPEST, Statistics.deepestFloor)
	bundle:put(HIGHEST, Statistics.highestAscent)
	bundle:put(SLAIN, Statistics.enemiesSlain)
	bundle:put(FOOD, Statistics.foodEaten)
	bundle:put(ALCHEMY, Statistics.itemsCrafted)
	bundle:put(PIRANHAS, Statistics.piranhasKilled)
	bundle:put(HAZARD_ASSISTS, Statistics.hazardAssistedKills)
	bundle:put(ANKHS, Statistics.ankhsUsed)
	bundle:put(ITEM_TYPES_DISCOVERED, Statistics.itemTypesDiscovered:toArray())

	bundle:put(PROG_SCORE, Statistics.progressScore)
	bundle:put(ITEM_VAL, Statistics.heldItemValue)
	bundle:put(TRES_SCORE, Statistics.treasureScore)
	for i = 1, 25 do
		if Statistics.floorsExplored:containsKey(i) then
			bundle:put(FLR_EXPL .. i, Statistics.floorsExplored:get(i))
		end
	end
	bundle:put(EXPL_SCORE, Statistics.exploreScore)
	bundle:put(BOSS_SCORES, Statistics.bossScores)
	bundle:put(TOT_BOSS, Statistics.totalBossScore)
	bundle:put(QUEST_SCORES, Statistics.questScores)
	bundle:put(TOT_QUEST, Statistics.totalQuestScore)
	bundle:put(WIN_MULT, Statistics.winMultiplier)
	bundle:put(CHAL_MULT, Statistics.chalMultiplier)
	bundle:put(TOTAL_SCORE, Statistics.totalScore)

	bundle:put(UPGRADES, Statistics.upgradesUsed)
	bundle:put(SNEAKS, Statistics.sneakAttacks)
	bundle:put(THROWN, Statistics.thrownAttacks)

	bundle:put(SPAWNERS, Statistics.spawnersAlive)

	bundle:put(DURATION, Statistics.duration)

	bundle:put(NO_KILLING_QUALIFIED, Statistics.qualifiedForNoKilling)
	bundle:put(BOSS_REMAINS_QUALIFIED, Statistics.qualifiedForBossRemainsBadge)
	bundle:put(BOSS_CHALLENGE_QUALIFIED, Statistics.qualifiedForBossChallengeBadge)
	bundle:put(RANDOM_VICTORY_QUALIFIED, Statistics.qualifiedForRandomVictoryBadge)

	bundle:put(AMULET, Statistics.amuletObtained)
	bundle:put(WON, Statistics.gameWon)
	bundle:put(ASCENDED, Statistics.ascended)
end

function Statistics.restoreFromBundle(bundle: any)
	Statistics.goldCollected = bundle:getInt(GOLD)
	Statistics.deepestFloor = bundle:getInt(DEEPEST)
	Statistics.highestAscent = bundle:getInt(HIGHEST)
	Statistics.enemiesSlain = bundle:getInt(SLAIN)
	Statistics.foodEaten = bundle:getInt(FOOD)
	Statistics.itemsCrafted = bundle:getInt(ALCHEMY)
	Statistics.piranhasKilled = bundle:getInt(PIRANHAS)
	Statistics.hazardAssistedKills = bundle:getInt(HAZARD_ASSISTS)
	Statistics.ankhsUsed = bundle:getInt(ANKHS)

	if bundle:contains(ITEM_TYPES_DISCOVERED) then
		Statistics.itemTypesDiscovered =
			Class.make(J.HashSet, J.Arrays.asList(bundle:getClassArray(ITEM_TYPES_DISCOVERED)))
	else
		Statistics.itemTypesDiscovered:clear()
	end

	Statistics.progressScore = bundle:getInt(PROG_SCORE)
	Statistics.heldItemValue = bundle:getInt(ITEM_VAL)
	Statistics.treasureScore = bundle:getInt(TRES_SCORE)
	Statistics.floorsExplored:clear()
	for i = 1, 25 do
		if bundle:contains(FLR_EXPL .. i) then
			Statistics.floorsExplored:put(i, bundle:getFloat(FLR_EXPL .. i))
		end
	end
	Statistics.exploreScore = bundle:getInt(EXPL_SCORE)
	if bundle:contains(BOSS_SCORES) then
		Statistics.bossScores = bundle:getIntArray(BOSS_SCORES)
	else
		Statistics.bossScores = J.JArray.new(5, 0)
	end
	Statistics.totalBossScore = bundle:getInt(TOT_BOSS)
	if bundle:contains(QUEST_SCORES) then
		Statistics.questScores = bundle:getIntArray(QUEST_SCORES)
	else
		Statistics.questScores = J.JArray.new(5, 0)
	end
	Statistics.totalQuestScore = bundle:getInt(TOT_QUEST)
	Statistics.winMultiplier = bundle:getFloat(WIN_MULT)
	Statistics.chalMultiplier = bundle:getFloat(CHAL_MULT)
	Statistics.totalScore = bundle:getInt(TOTAL_SCORE)

	Statistics.upgradesUsed = bundle:getInt(UPGRADES)
	Statistics.sneakAttacks = bundle:getInt(SNEAKS)
	Statistics.thrownAttacks = bundle:getInt(THROWN)

	Statistics.spawnersAlive = bundle:getInt(SPAWNERS)

	Statistics.duration = bundle:getFloat(DURATION)

	Statistics.qualifiedForNoKilling = bundle:getBoolean(NO_KILLING_QUALIFIED)
	Statistics.qualifiedForBossRemainsBadge = bundle:getBoolean(BOSS_REMAINS_QUALIFIED)
	Statistics.qualifiedForBossChallengeBadge = bundle:getBoolean(BOSS_CHALLENGE_QUALIFIED)
	Statistics.qualifiedForRandomVictoryBadge = bundle:getBoolean(RANDOM_VICTORY_QUALIFIED)

	Statistics.amuletObtained = bundle:getBoolean(AMULET)
	Statistics.gameWon = bundle:getBoolean(WON)
	Statistics.ascended = bundle:getBoolean(ASCENDED)
end

function Statistics.preview(info: any, bundle: any)
	info.goldCollected = bundle:getInt(GOLD)
	info.maxDepth = bundle:getInt(DEEPEST)
end

return Statistics
