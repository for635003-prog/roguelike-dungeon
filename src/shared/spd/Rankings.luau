-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/Rankings.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rankings table: an enum with the one constant INSTANCE. Differences, each in
-- docs/PORTING.md section 9:
-- - `UUID.randomUUID()` is a version 4 UUID drawn from math.random, never from the game's
--   generators (Java's comes from a SecureRandom); its String.hashCode orders equal scores as
--   the original's does.
-- - `new SimpleDateFormat("yyyy-MM-dd")` of Game.realTime is the date in UTC.
-- - `dailyScoreHistory` keys are boxed longs (Long.box), as the original's LinkedHashMap<Long,..>.

local J = require(script.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Rankings = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.Rankings", { "INSTANCE" }, function(self: any)
	self.records = nil
	self.lastRecord = 0
	self.totalNumber = 0
	self.wonNumber = 0

	-- The number of runs which are only present locally, not in the cloud
	self.localTotal = 0
	self.localWon = 0

	self.latestDaily = nil
	self.latestDailyReplay = nil -- not stored, only meant to be temp
	self.dailyScoreHistory = Class.make(J.LinkedHashMap)
end)

Rankings.TABLE_SIZE = 11

Rankings.RANKINGS_FILE = "rankings.dat"

local function randomUUID(): string
	local hex = "0123456789abcdef"
	local out = {}
	for i = 1, 36 do
		if i == 9 or i == 14 or i == 19 or i == 24 then
			out[i] = "-"
		elseif i == 15 then
			out[i] = "4"
		elseif i == 20 then
			local v = math.random(8, 11)
			out[i] = string.sub(hex, v + 1, v + 1)
		else
			local v = math.random(0, 15)
			out[i] = string.sub(hex, v + 1, v + 1)
		end
	end
	return table.concat(out)
end
Rankings.randomUUID = randomUUID

function Rankings:submit(win: boolean, cause: any)
	local Dungeon, Statistics, Game = J.Dungeon, J.Statistics, J.Game
	self:load()

	local rec = Class.make(Rankings.Record)

	-- we trim version to just the numbers, ignoring alpha/beta, etc.
	local m = string.match(Game.version, "%d+%.%d+%.%d+")
	if m ~= nil then
		rec.version = "v" .. m
	else
		rec.version = ""
	end

	local EscapeCrystal = J.EscapeCrystal
	local crystal = Dungeon.hero.belongings:getItem(EscapeCrystal)
	local tempStore = nil
	if crystal ~= nil then
		-- yes we just use a second crystal to store current belongings lmao
		tempStore = Class.make(EscapeCrystal)
		crystal:detachAll(Dungeon.hero.belongings.backpack)
		tempStore:storeHeroBelongings(Dungeon.hero)
		crystal:restoreHeroBelongings(Dungeon.hero, nil)
		tempStore:collect()
	end

	rec.date = os.date("!%Y-%m-%d", Game.realTime // 1000) :: string

	-- cause instanceof Class ? cause : cause.getClass()
	rec.cause = if rawget(cause, "__fullName") ~= nil then cause else Class.of(cause)
	rec.win = win
	rec.heroClass = Dungeon.hero.heroClass
	rec.armorTier = Dungeon.hero:tier()
	rec.herolevel = Dungeon.hero.lvl
	if Statistics.highestAscent == 0 then
		rec.depth = Statistics.deepestFloor
		rec.ascending = false
	else
		rec.depth = Statistics.highestAscent
		rec.ascending = true
	end
	rec.score = self:calculateScore()
	rec.customSeed = Dungeon.customSeedText
	rec.daily = Dungeon.daily

	J.Badges.validateHighScore(rec.score)

	Rankings.INSTANCE:saveGameData(rec)

	rec.gameID = randomUUID()

	if rec.daily then
		if Dungeon.dailyReplay then
			self.latestDailyReplay = rec
			return
		end

		self.latestDaily = rec
		local DungeonSeed, Long = J.DungeonSeed, J.Long
		if Dungeon.seed <= DungeonSeed.TOTAL_SEEDS then
			self.dailyScoreHistory:put(Long.box(Long.fromNumber(Dungeon.seed)), rec.score)
		else
			self.dailyScoreHistory:put(Long.box(Long.fromNumber(Dungeon.seed - DungeonSeed.TOTAL_SEEDS)), rec.score)
		end
		self:save()
		return
	end

	local records = self.records
	records:add(rec)

	J.Collections.sort(records, Rankings.scoreComparator)

	self.lastRecord = records:indexOf(rec)
	local size = records:size()
	while size > Rankings.TABLE_SIZE do
		if self.lastRecord == size - 1 then
			records:removeAt(size - 2)
			self.lastRecord -= 1
		else
			records:removeAt(size - 1)
		end

		size = records:size()
	end

	if rec.customSeed == "" then
		self.totalNumber += 1
		if win then
			self.wonNumber += 1
		end
	end

	J.Badges.validateGamesPlayed()

	self:save()

	if crystal ~= nil then
		tempStore:restoreHeroBelongings(Dungeon.hero, nil)
	end
end

function Rankings:score(win: boolean): number
	local Dungeon, Statistics = J.Dungeon, J.Statistics
	return (Statistics.goldCollected + Dungeon.hero.lvl * (if win then 26 else Dungeon.depth) * 100)
		* (if win then 2 else 1)
end

-- assumes a ranking is loaded, or game is ending
function Rankings:calculateScore(): number
	local Dungeon, Statistics, f32 = J.Dungeon, J.Statistics, Jm.f32

	if Dungeon.initialVersion > J.ShatteredPixelDungeon.v1_2_3 then
		Statistics.progressScore = Dungeon.hero.lvl * Statistics.deepestFloor * 65
		Statistics.progressScore = math.min(Statistics.progressScore, 50000)

		if Statistics.heldItemValue == 0 then
			local EscapeCrystal = J.EscapeCrystal
			local crystal = Dungeon.hero.belongings:getItem(EscapeCrystal)
			if crystal ~= nil and crystal.storedItems ~= nil then
				local stored = Class.make(J.Belongings, Dungeon.hero)
				stored:restoreFromBundle(crystal.storedItems:getBundle(EscapeCrystal.BELONGINGS))

				-- the original's loop over the stored items is empty
				-- selene: allow(empty_loop)
				for _ in stored do
				end
			end
			for _, i in Dungeon.hero.belongings do
				Statistics.heldItemValue += i:value()
				if Class.isA(i, J.CorpseDust) and Statistics.deepestFloor >= 10 then
					-- in case player kept the corpse dust, for a necromancer run
					-- we also override the score here, ignoring penalties
					Statistics.questScores[1] = 2000
				end
			end
		end
		Statistics.treasureScore = Statistics.goldCollected + Statistics.heldItemValue
		Statistics.treasureScore = math.min(Statistics.treasureScore, 20000)

		Statistics.exploreScore = 0
		local scorePerFloor = Statistics.floorsExplored.size * 50
		for _, percentExplored in Statistics.floorsExplored:valueList() do
			Statistics.exploreScore += Jm.round(f32(percentExplored * scorePerFloor))
		end

		Statistics.totalBossScore = 0
		for _, i in Statistics.bossScores do
			if i > 0 then
				Statistics.totalBossScore += i
			end
		end

		Statistics.totalQuestScore = 0
		for _, i in Statistics.questScores do
			if i > 0 then
				Statistics.totalQuestScore += i
			end
		end

		Statistics.winMultiplier = 1
		if Statistics.gameWon then
			Statistics.winMultiplier = f32(Statistics.winMultiplier + 1)
		end
		if Statistics.ascended then
			Statistics.winMultiplier = f32(Statistics.winMultiplier + 0.5)
		end

	-- pre v1.3.0 runs have different score calculations
	-- only progress and treasure score, and they are each up to 50% bigger
	-- win multiplier is a simple 2x if run was a win, challenge multi is the same as 1.3.0
	else
		Statistics.progressScore = Dungeon.hero.lvl * Statistics.deepestFloor * 100
		Statistics.treasureScore = math.min(Statistics.goldCollected, 30000)

		Statistics.exploreScore = 0
		Statistics.totalBossScore = 0
		Statistics.totalQuestScore = 0

		Statistics.winMultiplier = if Statistics.gameWon then 2 else 1
	end

	Statistics.chalMultiplier = f32(1.25 ^ J.Challenges.activeChallenges())
	Statistics.chalMultiplier = f32(Jm.round(f32(Statistics.chalMultiplier * 20)) / 20)

	Statistics.totalScore = Statistics.progressScore
		+ Statistics.treasureScore
		+ Statistics.exploreScore
		+ Statistics.totalBossScore
		+ Statistics.totalQuestScore

	-- int *= float: in float, cast back to int
	Statistics.totalScore =
		Jm.toInt(f32(Statistics.totalScore * f32(Statistics.winMultiplier * Statistics.chalMultiplier)))

	return Statistics.totalScore
end

Rankings.HERO = "hero"
Rankings.STATS = "stats"
Rankings.BADGES = "badges"
Rankings.HANDLERS = "handlers"
Rankings.CHALLENGES = "challenges"
Rankings.GAME_VERSION = "game_version"
Rankings.SEED = "seed"
Rankings.CUSTOM_SEED = "custom_seed"
Rankings.DAILY = "daily"
Rankings.DAILY_REPLAY = "daily_replay"

function Rankings:saveGameData(rec: any)
	local Dungeon, Bundle = J.Dungeon, J.Bundle
	if Dungeon.hero == nil then
		rec.gameData = nil
		return
	end

	rec.gameData = Class.make(Bundle)

	local belongings = Dungeon.hero.belongings

	-- save the hero and belongings
	local allItems = belongings.backpack.items:clone()
	-- remove items that will not show up in the rankings screen
	for _, item in belongings.backpack.items:toArray() do
		if Class.isA(item, J.Bag) then
			for _, bagItem in item.items:toArray() do
				if Dungeon.quickslot:contains(bagItem) and not Dungeon.quickslot:contains(item) then
					belongings.backpack.items:add(bagItem)
				end
			end
		end
		if
			not Class.isA(item, J.Trinket)
			and not Class.isA(item, J.EscapeCrystal)
			and not Dungeon.quickslot:contains(item)
		then
			belongings.backpack.items:remove(item)
		end
	end

	-- remove all buffs (ones tied to equipment will be re-applied)
	for _, b in Dungeon.hero:buffs():toArray() do
		-- except Duelist's melee weapon charge buff
		if not Class.isA(b, J.MeleeWeapon.Charger) then
			Dungeon.hero:remove(b)
		end
	end

	rec.gameData:put(Rankings.HERO, Dungeon.hero)

	-- save stats
	local stats = Class.make(Bundle)
	J.Statistics.storeInBundle(stats)
	rec.gameData:put(Rankings.STATS, stats)

	-- save badges
	local badges = Class.make(Bundle)
	J.Badges.saveLocal(badges)
	rec.gameData:put(Rankings.BADGES, badges)

	-- save handler information
	local handler = Class.make(Bundle)
	J.Scroll.saveSelectively(handler, belongings.backpack.items)
	J.Potion.saveSelectively(handler, belongings.backpack.items)
	-- include potentially worn rings
	if belongings._misc ~= nil then
		belongings.backpack.items:add(belongings._misc)
	end
	if belongings._ring ~= nil then
		belongings.backpack.items:add(belongings._ring)
	end
	J.Ring.saveSelectively(handler, belongings.backpack.items)
	rec.gameData:put(Rankings.HANDLERS, handler)

	-- restore items now that we are done saving
	belongings.backpack.items = allItems

	-- save challenges
	rec.gameData:put(Rankings.CHALLENGES, Dungeon.challenges)

	rec.gameData:put(Rankings.GAME_VERSION, Dungeon.initialVersion)

	rec.gameData:put(Rankings.SEED, Dungeon.seed)
	rec.gameData:put(Rankings.CUSTOM_SEED, Dungeon.customSeedText)
	rec.gameData:put(Rankings.DAILY, Dungeon.daily)
	rec.gameData:put(Rankings.DAILY_REPLAY, Dungeon.dailyReplay)
end

function Rankings:loadGameData(rec: any)
	local Dungeon, Statistics = J.Dungeon, J.Statistics
	local data = rec.gameData

	J.Actor.clear()
	Dungeon.hero = nil
	Dungeon.level = nil
	J.Generator.fullReset()
	J.Notes.reset()
	Dungeon.quickslot:reset()
	J.QuickSlotButton.reset()
	J.Toolbar.swappedQuickslots = false

	if data == nil then
		return
	end

	local handler = data:getBundle(Rankings.HANDLERS)
	J.Scroll.restore(handler)
	J.Potion.restore(handler)
	J.Ring.restore(handler)

	J.Badges.loadLocal(data:getBundle(Rankings.BADGES))

	Dungeon.hero = data:get(Rankings.HERO)
	Dungeon.hero.belongings:identify()

	Statistics.restoreFromBundle(data:getBundle(Rankings.STATS))

	Dungeon.challenges = data:getInt(Rankings.CHALLENGES)

	Dungeon.initialVersion = data:getInt(Rankings.GAME_VERSION)

	if Dungeon.initialVersion <= J.ShatteredPixelDungeon.v1_2_3 then
		Statistics.gameWon = rec.win
	end
	rec.score = self:calculateScore()

	if rec.gameData:contains(Rankings.SEED) then
		Dungeon.seed = rec.gameData:getLong(Rankings.SEED)
		Dungeon.customSeedText = rec.gameData:getString(Rankings.CUSTOM_SEED)
		Dungeon.daily = rec.gameData:getBoolean(Rankings.DAILY)
		Dungeon.dailyReplay = rec.gameData:getBoolean(Rankings.DAILY_REPLAY)
	else
		Dungeon.seed = -1
		Dungeon.customSeedText = ""
		Dungeon.daily = false
		Dungeon.dailyReplay = false
	end
end

local RECORDS = "records"
local LATEST = "latest"
local TOTAL = "total"
local WON = "won"

Rankings.LATEST_DAILY = "latest_daily"
Rankings.DAILY_HISTORY_DATES = "daily_history_dates"
Rankings.DAILY_HISTORY_SCORES = "daily_history_scores"

function Rankings:save()
	local JArray, Long = J.JArray, J.Long
	local bundle = Class.make(J.Bundle)
	bundle:put(RECORDS, self.records)
	bundle:put(LATEST, self.lastRecord)
	bundle:put(TOTAL, self.totalNumber)
	bundle:put(WON, self.wonNumber)

	bundle:put(Rankings.LATEST_DAILY, self.latestDaily)

	local dates = JArray.new(self.dailyScoreHistory:size(), 0)
	local scores = JArray.new(self.dailyScoreHistory:size(), 0)
	local i = 0
	for _, l in self.dailyScoreHistory:keySet() do
		dates[i] = Long.toNumber(Long.unbox(l))
		scores[i] = self.dailyScoreHistory:get(l)
		i += 1
	end
	bundle:put(Rankings.DAILY_HISTORY_DATES, dates)
	bundle:put(Rankings.DAILY_HISTORY_SCORES, scores)

	local ok, err = pcall(function()
		J.FileUtils.bundleToFile(Rankings.RANKINGS_FILE, bundle)
	end)
	if not ok then
		if Jm.catches(err, "IOException") then
			J.ShatteredPixelDungeon.reportException(err)
		else
			error(err, 0)
		end
	end
end

function Rankings:load()
	if self.records ~= nil then
		return
	end

	self.records = Class.make(J.ArrayList)

	local ok, err = pcall(function()
		local bundle = J.FileUtils.bundleFromFile(Rankings.RANKINGS_FILE)

		for _, record in bundle:getCollection(RECORDS) do
			self.records:add(record)
		end
		self.lastRecord = bundle:getInt(LATEST)

		self.totalNumber = bundle:getInt(TOTAL)
		if self.totalNumber == 0 then
			self.totalNumber = self.records:size()
		end

		self.wonNumber = bundle:getInt(WON)
		if self.wonNumber == 0 then
			for _, rec in self.records do
				if rec.win then
					self.wonNumber += 1
				end
			end
		end

		if bundle:contains(Rankings.LATEST_DAILY) then
			self.latestDaily = bundle:get(Rankings.LATEST_DAILY)

			self.dailyScoreHistory:clear()
			local scores = bundle:getIntArray(Rankings.DAILY_HISTORY_SCORES)
			local i = 0
			local latestDate = 0
			for _, date in bundle:getLongArray(Rankings.DAILY_HISTORY_DATES) do
				self.dailyScoreHistory:put(J.Long.box(J.Long.fromNumber(date)), scores[i])
				if date > latestDate then
					latestDate = date
				end
				i += 1
			end
			local SPDSettings = J.SPDSettings
			if latestDate > SPDSettings.lastDaily() then
				SPDSettings.lastDaily(latestDate)
			end
		end
	end)
	if not ok and not Jm.catches(err, "IOException") then
		error(err, 0)
	end
end

-- clears all loaded data
function Rankings:unload()
	self.records = nil
	self.lastRecord = 0
	self.totalNumber = 0
	self.wonNumber = 0
	self.latestDaily = nil
end

-- ---------- Record ----------

local Record = Class.new("com.shatteredpixel.shatteredpixeldungeon.Rankings$Record")
Class.implements(Record, J.Bundlable)
Rankings.Record = Record

local CAUSE = "cause"
local WIN = "win"
local SCORE = "score"
local CLASS = "class"
local TIER = "tier"
local LEVEL = "level"
local DEPTH = "depth"
local ASCEND = "ascending"
local DATA = "gameData"
local ID = "gameID"
local SEED = "custom_seed"
local DAILY = "daily"

local DATE = "date"
local VERSION = "version"

function Record:init()
	self.cause = nil
	self.win = false

	self.heroClass = nil
	self.armorTier = 0
	self.herolevel = 0
	self.depth = 0
	self.ascending = false

	self.gameData = nil
	self.gameID = nil

	-- Note this is for summary purposes, visible score should be re-calculated from game data
	self.score = 0

	self.customSeed = nil
	self.daily = false

	self.date = nil
	self.version = nil
end

function Record:desc(): string
	local Messages = J.Messages
	if self.win then
		if self.ascending then
			return Messages.get(self, "ascended")
		else
			return Messages.get(self, "won")
		end
	elseif self.cause == nil then
		return Messages.get(self, "something")
	else
		local result = Messages.get(self.cause, "rankings_desc", Messages.get(self.cause, "name"))
		if string.find(result, Messages.NO_TEXT_FOUND, 1, true) then
			return Messages.get(self, "something")
		else
			return result
		end
	end
end

function Record:restoreFromBundle(bundle: any)
	if bundle:contains(CAUSE) then
		self.cause = bundle:getClass(CAUSE)
	else
		self.cause = nil
	end

	self.win = bundle:getBoolean(WIN)
	self.score = bundle:getInt(SCORE)
	self.customSeed = bundle:getString(SEED)
	self.daily = bundle:getBoolean(DAILY)

	self.heroClass = bundle:getEnum(CLASS, J.HeroClass)
	self.armorTier = bundle:getInt(TIER)
	self.herolevel = bundle:getInt(LEVEL)
	self.depth = bundle:getInt(DEPTH)
	self.ascending = bundle:getBoolean(ASCEND)

	if bundle:contains(DATE) then
		self.date = bundle:getString(DATE)
		self.version = bundle:getString(VERSION)
	else
		self.date = nil
		self.version = nil
	end

	if bundle:contains(DATA) then
		self.gameData = bundle:getBundle(DATA)
	end
	if bundle:contains(ID) then
		self.gameID = bundle:getString(ID)
	end

	if self.gameID == nil then
		self.gameID = randomUUID()
	end
end

function Record:storeInBundle(bundle: any)
	if self.cause ~= nil then
		bundle:put(CAUSE, self.cause)
	end

	bundle:put(WIN, self.win)
	bundle:put(SCORE, self.score)
	bundle:put(SEED, self.customSeed)
	bundle:put(DAILY, self.daily)

	bundle:put(CLASS, self.heroClass)
	bundle:put(TIER, self.armorTier)
	bundle:put(LEVEL, self.herolevel)
	bundle:put(DEPTH, self.depth)
	bundle:put(ASCEND, self.ascending)

	bundle:put(DATE, self.date)
	bundle:put(VERSION, self.version)

	if self.gameData ~= nil then
		bundle:put(DATA, self.gameData)
	end
	bundle:put(ID, self.gameID)
end

local function signum(x: number): number
	return if x > 0 then 1 elseif x < 0 then -1 else 0
end

Rankings.scoreComparator = function(lhs: any, rhs: any): number
	-- this covers custom seeded runs and dailies
	if rhs.customSeed == "" and lhs.customSeed ~= "" then
		return 1
	elseif lhs.customSeed == "" and rhs.customSeed ~= "" then
		return -1
	end

	local result = signum(rhs.score - lhs.score)
	if result == 0 then
		-- int - int overflows in Java before signum sees it
		return signum(Jm.i32(Jm.i32(Jm.hashString(rhs.gameID)) - Jm.i32(Jm.hashString(lhs.gameID))))
	else
		return result
	end
end

return Rankings
