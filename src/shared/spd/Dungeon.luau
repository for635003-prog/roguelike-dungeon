-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/Dungeon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The run's state: the original's statics are fields of this module (Dungeon.hero, Dungeon.level,
-- Dungeon.depth...), read and written as Dungeon.name everywhere. Checked against the compiled
-- original by tests/spec/dungeon.spec.luau (tools/oracle/DungeonOracle.java and the levelgen
-- fixtures).
--
-- - Overloads that differ by optional arguments are one function: bossLevel(depth?),
--   loadGame(save, fullLoad?), observe(dist?), findPassable(ch, pass, vis, chars, considerLarge?).
-- - seed is a plain number (it stays below 2^53, docs/PORTING.md section 5). seedForDepth and
--   seedCurDepth return the Random.Long() they draw as a Long box.
-- - The daily seed's date (SimpleDateFormat "yyyy-MM-dd" in UTC) is os.date("!%Y-%m-%d").

local J = require(script.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Dungeon = Class.new("com.shatteredpixel.shatteredpixeldungeon.Dungeon")

--enum of items which have limited spawns, records how many have spawned
--could all be their own separate numbers, but this allows iterating, much nicer for bundling/initializing.
local LimitedDrops = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.Dungeon$LimitedDrops", {
	--limited world drops
	"STRENGTH_POTIONS",
	"UPGRADE_SCROLLS",
	"ARCANE_STYLI",
	"ENCH_STONE",
	"INT_STONE",
	"TRINKET_CATA",
	"LAB_ROOM", --actually a room, but logic is the same

	--Health potion sources
	--enemies
	"SWARM_HP",
	"NECRO_HP",
	"BAT_HP",
	"WARLOCK_HP",
	--Demon spawners are already limited in their spawnrate, no need to limit their health drops
	--alchemy
	"COOKING_HP",
	"BLANDFRUIT_SEED",

	--Other limited enemy drops
	"SLIME_WEP",
	"SKELE_WEP",
	"THEIF_MISC",
	"GUARD_ARM",
	"SHAMAN_WAND",
	"DM200_EQUIP",
	"GOLEM_EQUIP",

	--containers
	"VELVET_POUCH",
	"SCROLL_HOLDER",
	"POTION_BANDOLIER",
	"MAGICAL_HOLSTER",

	--lore documents
	"LORE_SEWERS",
	"LORE_PRISON",
	"LORE_CAVES",
	"LORE_CITY",
	"LORE_HALLS",
}, function(self)
	self.count = 0
end)
Dungeon.LimitedDrops = LimitedDrops

--for items which can only be dropped once, should directly access count otherwise.
function LimitedDrops:dropped(): boolean
	return self.count ~= 0
end

function LimitedDrops:drop()
	self.count = 1
end

function LimitedDrops.reset()
	for _, lim in LimitedDrops.values() do
		lim.count = 0
	end
end

function LimitedDrops.store(bundle: any)
	for _, lim in LimitedDrops.values() do
		bundle:put(lim:name(), lim.count)
	end
end

function LimitedDrops.restore(bundle: any)
	for _, lim in LimitedDrops.values() do
		if bundle:contains(lim:name()) then
			lim.count = bundle:getInt(lim:name())
		else
			lim.count = 0
		end
	end
end

Dungeon.challenges = 0
Dungeon.mobsToChampion = 0

Dungeon.hero = nil :: any
Dungeon.level = nil :: any

Dungeon.quickslot = nil :: any

Dungeon.depth = 0
--determines path the hero is on. Current uses:
-- 0 is the default path
-- 1 is for quest sub-floors
Dungeon.branch = 0

--keeps track of what levels the game should try to load instead of creating fresh
Dungeon.generatedLevels = nil :: any

Dungeon.gold = 0
Dungeon.energy = 0

Dungeon.chapters = nil :: any

Dungeon.droppedItems = nil :: any

--first variable is only assigned when game is started, second is updated every time game is saved
Dungeon.initialVersion = 0
Dungeon.version = 0

Dungeon.daily = false
Dungeon.dailyReplay = false
Dungeon.customSeedText = ""
Dungeon.seed = 0
Dungeon.lastPlayed = 0

-- the field initializers that make objects
function Dungeon.__clinit()
	Dungeon.quickslot = Class.make(J.QuickSlot)
	Dungeon.generatedLevels = Class.make(J.ArrayList)
end

--we initialize the seed separately so that things like interlevelscene can access it early
function Dungeon.initSeed()
	local SPDSettings = J.SPDSettings
	local DungeonSeed = J.DungeonSeed
	if Dungeon.daily then
		--Ensures that daily seeds are not in the range of user-enterable seeds
		Dungeon.seed = SPDSettings.lastDaily() + DungeonSeed.TOTAL_SEEDS
		-- SimpleDateFormat("yyyy-MM-dd", Locale.ROOT) in UTC, of new Date(lastDaily)
		Dungeon.customSeedText = os.date("!%Y-%m-%d", math.floor(SPDSettings.lastDaily() / 1000)) :: any
	elseif SPDSettings.customSeed() ~= "" then
		Dungeon.customSeedText = SPDSettings.customSeed()
		Dungeon.seed = DungeonSeed.convertFromText(Dungeon.customSeedText)
	else
		Dungeon.customSeedText = ""
		Dungeon.seed = DungeonSeed.randomSeed()
	end
end

function Dungeon.init()
	local Actor = J.Actor
	local Random = J.Random

	Dungeon.version = J.Game.versionCode
	Dungeon.initialVersion = Dungeon.version
	Dungeon.challenges = J.SPDSettings.challenges()
	Dungeon.mobsToChampion = 1

	Actor.clear()
	Actor.resetNextID()

	--offset seed slightly to avoid output patterns
	Random.pushGenerator(Dungeon.seed + 1)

	J.Scroll.initLabels()
	J.Potion.initColors()
	J.Ring.initGems()

	J.SpecialRoom.initForRun()
	J.SecretRoom.initForRun()

	J.Generator.fullReset()

	Random.resetGenerators()

	J.Statistics.reset()
	J.Notes.reset()
	-- Roguelike Dungeon: the run's revives for Robux (src/shared/Revive)
	J.Revive.reset()

	Dungeon.quickslot:reset()
	J.QuickSlotButton.reset()
	J.Toolbar.swappedQuickslots = false

	Dungeon.depth = 1
	Dungeon.branch = 0
	Dungeon.generatedLevels:clear()

	Dungeon.gold = 0
	Dungeon.energy = 0

	Dungeon.droppedItems = Class.make(J.SparseArray)

	LimitedDrops.reset()

	Dungeon.chapters = Class.make(J.HashSet)

	J.Ghost.Quest.reset()
	J.Wandmaker.Quest.reset()
	J.Blacksmith.Quest.reset()
	J.Imp.Quest.reset()

	Dungeon.hero = Class.make(J.Hero)
	Dungeon.hero:live()

	J.Badges.reset()

	J.GamesInProgress.selectedClass:initHero(Dungeon.hero)
end

function Dungeon.isChallenged(mask: number): boolean
	return bit32.band(Dungeon.challenges, mask) ~= 0
end

function Dungeon.levelHasBeenGenerated(depth: number, branch: number): boolean
	return Dungeon.generatedLevels:contains(depth + 1000 * branch)
end

function Dungeon.newLevel(): any
	local Statistics = J.Statistics

	Dungeon.level = nil
	J.Actor.clear()

	local depth, branch = Dungeon.depth, Dungeon.branch
	local level
	if branch == 0 then
		if depth >= 1 and depth <= 4 then
			level = Class.make(J.SewerLevel)
		elseif depth == 5 then
			level = Class.make(J.SewerBossLevel)
		elseif depth >= 6 and depth <= 9 then
			level = Class.make(J.PrisonLevel)
		elseif depth == 10 then
			level = Class.make(J.PrisonBossLevel)
		elseif depth >= 11 and depth <= 14 then
			level = Class.make(J.CavesLevel)
		elseif depth == 15 then
			level = Class.make(J.CavesBossLevel)
		elseif depth >= 16 and depth <= 19 then
			level = Class.make(J.CityLevel)
		elseif depth == 20 then
			level = Class.make(J.CityBossLevel)
		elseif depth >= 21 and depth <= 24 then
			level = Class.make(J.HallsLevel)
		elseif depth == 25 then
			level = Class.make(J.HallsBossLevel)
		elseif depth == 26 then
			level = Class.make(J.LastLevel)
		else
			level = Class.make(J.DeadEndLevel)
		end
	elseif branch == 1 then
		if depth >= 11 and depth <= 14 then
			level = Class.make(J.MiningLevel)
		elseif depth >= 16 and depth <= 19 then
			level = Class.make(J.VaultLevel)
		else
			level = Class.make(J.DeadEndLevel)
		end
	else
		level = Class.make(J.DeadEndLevel)
	end

	--dead end levels get cleared, don't count as generated
	if not Class.isA(level, J.DeadEndLevel) then
		--this assumes that we will never have a depth value outside the range 0 to 999
		-- or -500 to 499, etc.
		if not Dungeon.generatedLevels:contains(depth + 1000 * branch) then
			Dungeon.generatedLevels:add(depth + 1000 * branch)
		end

		if depth > Statistics.deepestFloor and branch == 0 then
			Statistics.deepestFloor = depth

			if Statistics.qualifiedForNoKilling then
				Statistics.completedWithNoKilling = true
			else
				Statistics.completedWithNoKilling = false
			end
		end
	end

	Statistics.qualifiedForBossRemainsBadge = false

	level:create()

	if Dungeon.branch == 0 then
		Statistics.qualifiedForNoKilling = not Dungeon.bossLevel()
	end
	Statistics.qualifiedForBossChallengeBadge = false

	return level
end

function Dungeon.resetLevel()
	J.Actor.clear()

	Dungeon.level:reset()
	Dungeon.switchLevel(Dungeon.level, Dungeon.level:entrance())
end

function Dungeon.seedCurDepth(): any
	return Dungeon.seedForDepth(Dungeon.depth, Dungeon.branch)
end

-- the floor's seed, a Random.Long(), as a Long box
function Dungeon.seedForDepth(depth: number, branch: number): any
	local Random = J.Random
	local lookAhead = depth
	lookAhead += 30 * branch --Assumes depth is always 1-30, and branch is always 0 or higher

	Random.pushGenerator(Dungeon.seed)

	for _ = 0, lookAhead - 1 do
		Random.Long() --we don't care about these values, just need to go through them
	end
	local hi, lo = Random.Long()

	Random.popGenerator()
	return J.Long.box(hi, lo)
end

function Dungeon.shopOnLevel(): boolean
	local depth = Dungeon.depth
	return depth == 6 or depth == 11 or depth == 16
end

-- bossLevel() for the current depth, bossLevel(depth) for another
function Dungeon.bossLevel(depth: number?): boolean
	local d = if depth == nil then Dungeon.depth else depth
	return d == 5 or d == 10 or d == 15 or d == 20 or d == 25
end

--value used for scaling of damage values and other effects.
--is usually the dungeon depth, but can be set to 26 when ascending
function Dungeon.scalingDepth(): number
	if Dungeon.hero ~= nil and Dungeon.hero:buff(J.AscensionChallenge) ~= nil then
		return 26
	else
		return Dungeon.depth
	end
end

function Dungeon.interfloorTeleportAllowed(): boolean
	local level = Dungeon.level
	if
		level.locked
		or Class.isA(level, J.MiningLevel)
		or Class.isA(level, J.VaultLevel)
		or (Dungeon.hero ~= nil and Dungeon.hero.belongings:getItem(J.Amulet) ~= nil)
	then
		return false
	end
	return true
end

function Dungeon.switchLevel(level: any, pos: number)
	local Actor = J.Actor
	local Char = J.Char
	local PathFinder = J.PathFinder
	local hero = Dungeon.hero

	--Position of -2 specifically means trying to place the hero the exit
	if pos == -2 then
		local t = level:getTransition(J.LevelTransition.Type.REGULAR_EXIT)
		if t ~= nil then
			pos = t:cell()
		end
	end

	--Place hero at the entrance if they are out of the map (often used for pos = -1)
	-- or if they are in invalid terrain terrain (except in the mining level, where that happens normally)
	if pos < 0 or pos >= level:length() or level:invalidHeroPos(pos) then
		pos = level:getTransition(nil):cell()
	end

	PathFinder.setMapSize(level:width(), level:height())

	Dungeon.level = level
	hero.pos = pos

	local AscensionChallenge = J.AscensionChallenge
	if hero:buff(AscensionChallenge) ~= nil then
		hero:buff(AscensionChallenge):onLevelSwitch()
	end

	J.Mob.restoreAllies(level, pos)

	Actor.init_()

	level:addRespawner()

	for _, m in level.mobs do
		if m.pos == hero.pos and not Char.hasProp(m, Char.Property.IMMOVABLE) then
			--displace mob
			for _, i in PathFinder.NEIGHBOURS8 do
				if Actor.findChar(m.pos + i) == nil and level.passable[m.pos + i] then
					m.pos += i
					break
				end
			end
		end
	end

	local light = hero:buff(J.Light)
	hero.viewDistance = if light == nil then level.viewDistance else math.max(J.Light.DISTANCE, level.viewDistance)

	hero.curAction = nil
	hero.lastAction = nil

	Dungeon.observe()
	local ok, err = pcall(Dungeon.saveAll)
	if not ok then
		if Jm.catches(err, "IOException") then
			J.ShatteredPixelDungeon.reportException(err)
			--[[This only catches IO errors. Yes, this means things can go wrong, and they can go wrong catastrophically.
			But when they do the user will get a nice 'report this issue' dialogue, and I can fix the bug.]]
		else
			error(err, 0)
		end
	end
end

function Dungeon.dropToChasm(item: any)
	local depth = Dungeon.depth + 1
	local dropped = Dungeon.droppedItems:get(depth)
	if dropped == nil then
		dropped = Class.make(J.ArrayList)
		Dungeon.droppedItems:put(depth, dropped)
	end
	dropped:add(item)
end

function Dungeon.posNeeded(): boolean
	local depth = Dungeon.depth
	--2 POS each floor set
	local posLeftThisSet = 2 - (LimitedDrops.STRENGTH_POTIONS.count - (depth // 5) * 2)
	if posLeftThisSet <= 0 then
		return false
	end

	local floorThisSet = (depth % 5)

	--pos drops every two floors, (numbers 1-2, and 3-4) with a 50% chance for the earlier one each time.
	local targetPOSLeft = 2 - floorThisSet // 2
	if floorThisSet % 2 == 1 and J.Random.Int(2) == 0 then
		targetPOSLeft -= 1
	end

	if targetPOSLeft < posLeftThisSet then
		return true
	else
		return false
	end
end

function Dungeon.souNeeded(): boolean
	local depth = Dungeon.depth
	local souLeftThisSet
	--3 SOU each floor set
	souLeftThisSet = 3 - (LimitedDrops.UPGRADE_SCROLLS.count - (depth // 5) * 3)
	if souLeftThisSet <= 0 then
		return false
	end

	local floorThisSet = (depth % 5)
	--chance is floors left / scrolls left
	return J.Random.Int(5 - floorThisSet) < souLeftThisSet
end

function Dungeon.asNeeded(): boolean
	local depth = Dungeon.depth
	--1 AS each floor set
	local asLeftThisSet = 1 - (LimitedDrops.ARCANE_STYLI.count - (depth // 5))
	if asLeftThisSet <= 0 then
		return false
	end

	local floorThisSet = (depth % 5)
	--chance is floors left / scrolls left
	return J.Random.Int(5 - floorThisSet) < asLeftThisSet
end

function Dungeon.enchStoneNeeded(): boolean
	local depth = Dungeon.depth
	--1 enchantment stone, spawns on chapter 2 or 3
	if not LimitedDrops.ENCH_STONE:dropped() then
		local region = 1 + depth // 5
		if region > 1 then
			local floorsVisited = depth - 5
			if floorsVisited > 4 then
				floorsVisited -= 1 --skip floor 10
			end
			return J.Random.Int(9 - floorsVisited) == 0 --1/8 chance each floor
		end
	end
	return false
end

function Dungeon.intStoneNeeded(): boolean
	local depth = Dungeon.depth
	--one stone on floors 1-3
	return depth < 5 and not LimitedDrops.INT_STONE:dropped() and J.Random.Int(4 - depth) == 0
end

function Dungeon.trinketCataNeeded(): boolean
	local depth = Dungeon.depth
	--one trinket catalyst on floors 1-3
	return depth < 5 and not LimitedDrops.TRINKET_CATA:dropped() and J.Random.Int(4 - depth) == 0
end

function Dungeon.labRoomNeeded(): boolean
	local depth = Dungeon.depth
	--one laboratory each floor set, in floor 3 or 4, 1/2 chance each floor
	local region = 1 + depth // 5
	if region > LimitedDrops.LAB_ROOM.count then
		local floorThisRegion = depth % 5
		if floorThisRegion >= 4 or (floorThisRegion == 3 and J.Random.Int(2) == 0) then
			return true
		end
	end
	return false
end

local INIT_VER = "init_ver"
Dungeon.VERSION = "version"
local VERSION = Dungeon.VERSION
local SEED = "seed"
local CUSTOM_SEED = "custom_seed"
local DAILY = "daily"
local DAILY_REPLAY = "daily_replay"
local LAST_PLAYED = "last_played"
local CHALLENGES = "challenges"
local MOBS_TO_CHAMPION = "mobs_to_champion"
local HERO = "hero"
local DEPTH = "depth"
local BRANCH = "branch"
local GENERATED_LEVELS = "generated_levels"
local GOLD = "gold"
local ENERGY = "energy"
local DROPPED = "dropped%d"
local _PORTED = "ported%d"
local LEVEL = "level"
local LIMDROPS = "limited_drops"
local CHAPTERS = "chapters"
local QUESTS = "quests"
local BADGES = "badges"

function Dungeon.saveGame(save: number)
	local GamesInProgress = J.GamesInProgress
	local ok, err = pcall(function()
		local Messages = J.Messages
		local bundle = Class.make(J.Bundle)

		bundle:put(INIT_VER, Dungeon.initialVersion)
		Dungeon.version = J.Game.versionCode
		bundle:put(VERSION, Dungeon.version)
		bundle:put(SEED, Dungeon.seed)
		bundle:put(CUSTOM_SEED, Dungeon.customSeedText)
		bundle:put(DAILY, Dungeon.daily)
		bundle:put(DAILY_REPLAY, Dungeon.dailyReplay)
		Dungeon.lastPlayed = J.Game.realTime
		bundle:put(LAST_PLAYED, Dungeon.lastPlayed)
		bundle:put(CHALLENGES, Dungeon.challenges)
		bundle:put(MOBS_TO_CHAMPION, Dungeon.mobsToChampion)
		bundle:put(HERO, Dungeon.hero)
		bundle:put(DEPTH, Dungeon.depth)
		bundle:put(BRANCH, Dungeon.branch)

		bundle:put(GOLD, Dungeon.gold)
		bundle:put(ENERGY, Dungeon.energy)

		for _, d in Dungeon.droppedItems:keyArray() do
			bundle:put(Messages.format(DROPPED, d), Dungeon.droppedItems:get(d))
		end

		Dungeon.quickslot:storePlaceholders(bundle)

		local limDrops = Class.make(J.Bundle)
		LimitedDrops.store(limDrops)
		bundle:put(LIMDROPS, limDrops)

		local count = 0
		local ids = J.JArray.new(Dungeon.chapters:size(), 0)
		for _, id in Dungeon.chapters do
			ids[count] = id
			count += 1
		end
		bundle:put(CHAPTERS, ids)

		local quests = Class.make(J.Bundle)
		J.Ghost.Quest.storeInBundle(quests)
		J.Wandmaker.Quest.storeInBundle(quests)
		J.Blacksmith.Quest.storeInBundle(quests)
		J.Imp.Quest.storeInBundle(quests)
		bundle:put(QUESTS, quests)

		J.SpecialRoom.storeRoomsInBundle(bundle)
		J.SecretRoom.storeRoomsInBundle(bundle)

		J.Statistics.storeInBundle(bundle)
		-- Roguelike Dungeon: the run's revives for Robux and a death that waits (src/shared/Revive)
		J.Revive.storeInBundle(bundle)
		J.Notes.storeInBundle(bundle)
		J.Generator.storeInBundle(bundle)

		local generatedLevels = Dungeon.generatedLevels
		local bundleArr = J.JArray.new(generatedLevels:size(), 0)
		for i = 0, generatedLevels:size() - 1 do
			bundleArr[i] = generatedLevels:get(i)
		end
		bundle:put(GENERATED_LEVELS, bundleArr)

		J.Scroll.save(bundle)
		J.Potion.save(bundle)
		J.Ring.save(bundle)

		J.Actor.storeNextID(bundle)

		local badges = Class.make(J.Bundle)
		J.Badges.saveLocal(badges)
		bundle:put(BADGES, badges)

		J.FileUtils.bundleToFile(GamesInProgress.gameFile(save), bundle)
	end)
	if not ok then
		if Jm.catches(err, "IOException") then
			GamesInProgress.setUnknown(save)
			J.ShatteredPixelDungeon.reportException(err)
		else
			error(err, 0)
		end
	end
end

-- throws IOException
function Dungeon.saveLevel(save: number)
	local bundle = Class.make(J.Bundle)
	bundle:put(LEVEL, Dungeon.level)

	J.FileUtils.bundleToFile(J.GamesInProgress.depthFile(save, Dungeon.depth, Dungeon.branch), bundle)
end

-- throws IOException
function Dungeon.saveAll()
	local hero = Dungeon.hero
	-- Roguelike Dungeon: a death that waits for a revive is saved as WndResurrect's is (src/shared/Revive)
	if hero ~= nil and (hero:isAlive() or J.WndResurrect.instance ~= nil or J.Revive.pending ~= nil) then
		local GamesInProgress = J.GamesInProgress

		J.Actor.fixTime()
		Dungeon.updateLevelExplored()
		Dungeon.saveGame(GamesInProgress.curSlot)
		Dungeon.saveLevel(GamesInProgress.curSlot)

		GamesInProgress.set(GamesInProgress.curSlot)
	end
end

-- loadGame(save) and loadGame(save, fullLoad); throws IOException
function Dungeon.loadGame(save: number, fullLoad: boolean?)
	if fullLoad == nil then
		fullLoad = true
	end
	local Actor = J.Actor
	local Messages = J.Messages

	local bundle = J.FileUtils.bundleFromFile(J.GamesInProgress.gameFile(save))

	Dungeon.initialVersion = bundle:getInt(INIT_VER)
	Dungeon.version = bundle:getInt(VERSION)

	Dungeon.seed = if bundle:contains(SEED) then bundle:getLong(SEED) else J.DungeonSeed.randomSeed()
	Dungeon.customSeedText = bundle:getString(CUSTOM_SEED)
	Dungeon.daily = bundle:getBoolean(DAILY)
	Dungeon.dailyReplay = bundle:getBoolean(DAILY_REPLAY)

	Actor.clear()
	Actor.restoreNextID(bundle)

	Dungeon.quickslot:reset()
	J.QuickSlotButton.reset()
	J.Toolbar.swappedQuickslots = false

	Dungeon.challenges = bundle:getInt(CHALLENGES)
	Dungeon.mobsToChampion = bundle:getFloat(MOBS_TO_CHAMPION)

	Dungeon.level = nil
	Dungeon.depth = -1

	J.Scroll.restore(bundle)
	J.Potion.restore(bundle)
	J.Ring.restore(bundle)

	Dungeon.quickslot:restorePlaceholders(bundle)

	if fullLoad then
		LimitedDrops.restore(bundle:getBundle(LIMDROPS))

		Dungeon.chapters = Class.make(J.HashSet)
		local ids = bundle:getIntArray(CHAPTERS)
		if ids ~= nil then
			for _, id in ids do
				Dungeon.chapters:add(id)
			end
		end

		local quests = bundle:getBundle(QUESTS)
		if not quests:isNull() then
			J.Ghost.Quest.restoreFromBundle(quests)
			J.Wandmaker.Quest.restoreFromBundle(quests)
			J.Blacksmith.Quest.restoreFromBundle(quests)
			J.Imp.Quest.restoreFromBundle(quests)
		else
			J.Ghost.Quest.reset()
			J.Wandmaker.Quest.reset()
			J.Blacksmith.Quest.reset()
			J.Imp.Quest.reset()
		end

		J.SpecialRoom.restoreRoomsFromBundle(bundle)
		J.SecretRoom.restoreRoomsFromBundle(bundle)

		Dungeon.generatedLevels:clear()
		for _, i in bundle:getIntArray(GENERATED_LEVELS) do
			Dungeon.generatedLevels:add(i)
		end

		Dungeon.droppedItems = Class.make(J.SparseArray)
		for i = 1, 26 do
			--dropped items
			local items = Class.make(J.ArrayList)
			if bundle:contains(Messages.format(DROPPED, i)) then
				for _, b in bundle:getCollection(Messages.format(DROPPED, i)) do
					items:add(b)
				end
			end
			if not items:isEmpty() then
				Dungeon.droppedItems:put(i, items)
			end
		end
	end

	local badges = bundle:getBundle(BADGES)
	if not badges:isNull() then
		J.Badges.loadLocal(badges)
	else
		J.Badges.reset()
	end

	J.Notes.restoreFromBundle(bundle)

	Dungeon.hero = nil
	Dungeon.hero = bundle:get(HERO)

	Dungeon.depth = bundle:getInt(DEPTH)
	Dungeon.branch = bundle:getInt(BRANCH)

	Dungeon.gold = bundle:getInt(GOLD)
	Dungeon.energy = bundle:getInt(ENERGY)

	J.Statistics.restoreFromBundle(bundle)
	-- Roguelike Dungeon: the run's revives for Robux and a death that waits (src/shared/Revive)
	J.Revive.restoreFromBundle(bundle)
	J.Generator.restoreFromBundle(bundle)
end

-- throws IOException
function Dungeon.loadLevel(save: number): any
	Dungeon.level = nil
	J.Actor.clear()

	local bundle = J.FileUtils.bundleFromFile(J.GamesInProgress.depthFile(save, Dungeon.depth, Dungeon.branch))

	local level = bundle:get(LEVEL)

	if level == nil then
		Jm.throw("IOException")
	end
	return level
end

function Dungeon.deleteGame(save: number, deleteLevels: boolean)
	local FileUtils = J.FileUtils
	local GamesInProgress = J.GamesInProgress

	if deleteLevels then
		local folder = GamesInProgress.gameFolder(save)
		for _, file in FileUtils.filesInDir(folder) do
			if string.find(file, "depth", 1, true) then
				FileUtils.deleteFile(folder .. "/" .. file)
			end
		end
	end

	FileUtils.overwriteFile(GamesInProgress.gameFile(save), 1)

	GamesInProgress.delete(save)
end

function Dungeon.preview(info: any, bundle: any)
	info.depth = bundle:getInt(DEPTH)
	info.version = bundle:getInt(VERSION)
	info.challenges = bundle:getInt(CHALLENGES)
	info.seed = bundle:getLong(SEED)
	info.customSeed = bundle:getString(CUSTOM_SEED)
	info.daily = bundle:getBoolean(DAILY)
	info.dailyReplay = bundle:getBoolean(DAILY_REPLAY)
	info.lastPlayed = bundle:getLong(LAST_PLAYED)

	J.Hero.preview(info, bundle:getBundle(HERO))
	J.Statistics.preview(info, bundle)
end

function Dungeon.fail(cause: any)
	-- Roguelike Dungeon: held, as for WndResurrect, while a death waits for a revive (src/shared/Revive)
	if J.WndResurrect.instance == nil and not J.Revive.holdFail(cause) then
		Dungeon.updateLevelExplored()
		J.Statistics.gameWon = false
		J.Rankings.INSTANCE:submit(false, cause)
	end
end

function Dungeon.win(cause: any)
	Dungeon.updateLevelExplored()
	J.Statistics.gameWon = true

	Dungeon.hero.belongings:identify()

	J.Rankings.INSTANCE:submit(true, cause)
end

function Dungeon.updateLevelExplored()
	local level = Dungeon.level
	if Dungeon.branch == 0 and Class.isA(level, J.RegularLevel) and not Dungeon.bossLevel() then
		J.Statistics.floorsExplored:put(Dungeon.depth, level:levelExplorePercent(Dungeon.depth))
	end
end

-- the three rows of cells around `cell`, marked visited where the hero sees them
local function revealAround(level: any, cell: number)
	local BArray = J.BArray
	BArray.or_(level.visited, level.heroFOV, cell - 1 - level:width(), 3, level.visited)
	BArray.or_(level.visited, level.heroFOV, cell - 1, 3, level.visited)
	BArray.or_(level.visited, level.heroFOV, cell - 1 + level:width(), 3, level.visited)
end

local function updateFog(...: any)
	J.GameScene.updateFog(...)
end

-- observe(): default to recomputing based on max hero vision, in case vision just shrank/grew.
-- observe(dist): over that distance.
function Dungeon.observe(dist: number?)
	local hero = Dungeon.hero
	if dist == nil then
		local f32 = Jm.f32
		local d = math.max(hero.viewDistance, 8)
		d = Jm.toInt(f32(d * f32(1 + f32(0.25 * hero:pointsInTalent(J.Talent.FARSIGHT)))))

		if hero:buff(J.MagicalSight) ~= nil then
			d = math.max(d, J.MagicalSight.DISTANCE)
		end

		Dungeon.observe(d + 1)
		return
	end

	local level = Dungeon.level
	if level == nil then
		return
	end

	local Actor = J.Actor
	local BArray = J.BArray
	local Char = J.Char

	level:updateFieldOfView(hero, level.heroFOV)

	local x = hero.pos % level:width()
	local y = hero.pos // level:width()

	--left, right, top, bottom
	local l = math.max(0, x - dist)
	local r = math.min(x + dist, level:width() - 1)
	local t = math.max(0, y - dist)
	local b = math.min(y + dist, level:height() - 1)

	local width = r - l + 1
	local height = b - t + 1

	local pos = l + t * level:width()

	for _ = t, b do
		BArray.or_(level.visited, level.heroFOV, pos, width, level.visited)
		pos += level:width()
	end

	--always visit adjacent tiles, even if they aren't seen
	for _, i in J.PathFinder.NEIGHBOURS9 do
		level.visited[hero.pos + i] = true
	end

	updateFog(l, t, width, height)

	if hero:buff(J.MindVision) ~= nil or hero:buff(J.DivineSense.DivineSenseTracker) ~= nil then
		for _, m in level.mobs:toArray() do
			if Class.isA(m, J.Mimic) and m.alignment == Char.Alignment.NEUTRAL and m:stealthy() then
				continue
			end
			if Char.hasProp(m, Char.Property.OBJECT) then
				continue
			end

			revealAround(level, m.pos)
			--updates adjacent cells too
			updateFog(m.pos, 2)
		end
	end

	if hero:buff(J.Awareness) ~= nil then
		for _, h in level.heaps:valueList() do
			revealAround(level, h.pos)
			updateFog(h.pos, 2)
		end
	end

	for _, c in hero:buffs(J.TalismanOfForesight.CharAwareness) do
		local ch = Actor.findById(c.charID)
		if ch == nil or not ch:isAlive() or Char.hasProp(ch, Char.Property.OBJECT) then
			continue
		end
		revealAround(level, ch.pos)
		updateFog(ch.pos, 2)
	end

	for _, h in hero:buffs(J.TalismanOfForesight.HeapAwareness) do
		if Dungeon.depth ~= h.depth or Dungeon.branch ~= h.branch then
			continue
		end
		revealAround(level, h.pos)
		updateFog(h.pos, 2)
	end

	for _, a in hero:buffs(J.RevealedArea) do
		if Dungeon.depth ~= a.depth or Dungeon.branch ~= a.branch then
			continue
		end
		revealAround(level, a.pos)
		updateFog(a.pos, 2)
	end

	for _, ch in Actor.chars() do
		if
			Class.isA(ch, J.WandOfWarding.Ward)
			or Class.isA(ch, J.WandOfRegrowth.Lotus)
			or Class.isA(ch, J.SpiritHawk.HawkAlly)
			or ch:buff(J.PowerOfMany.PowerBuff) ~= nil
		then
			x = ch.pos % level:width()
			y = ch.pos // level:width()

			--left, right, top, bottom
			dist = ch.viewDistance + 1
			l = math.max(0, x - dist)
			r = math.min(x + dist, level:width() - 1)
			t = math.max(0, y - dist)
			b = math.min(y + dist, level:height() - 1)

			width = r - l + 1
			height = b - t + 1

			pos = l + t * level:width()

			for _ = t, b do
				BArray.or_(level.visited, level.heroFOV, pos, width, level.visited)
				pos += level:width()
			end
			updateFog(ch.pos, dist)
		end
	end

	J.GameScene.afterObserve()
end

--we store this to avoid having to re-allocate the array with each pathfind
local passable: any = nil

local function setupPassable()
	if passable == nil or passable.length ~= Dungeon.level:length() then
		passable = J.JArray.new(Dungeon.level:length(), false)
	else
		J.BArray.setFalse(passable)
	end
end

-- findPassable(ch, pass, vis, chars) considers large chars as `chars` says
function Dungeon.findPassable(ch: any, pass: any, vis: any, chars: boolean, considerLarge: boolean?): any
	if considerLarge == nil then
		considerLarge = chars
	end
	local BArray = J.BArray
	local Char = J.Char

	setupPassable()
	if ch.flying or ch:buff(J.Amok) ~= nil then
		BArray.or_(pass, Dungeon.level.avoid, passable)
	else
		J.JArray.copy(pass, 0, passable, 0, Dungeon.level:length())
	end

	if considerLarge and Char.hasProp(ch, Char.Property.LARGE) then
		BArray.and_(passable, Dungeon.level.openSpace, passable)
	end

	ch:modifyPassable(passable)

	if chars then
		for _, c in J.Actor.chars() do
			if vis[c.pos] then
				passable[c.pos] = false
			end
		end
	end

	return passable
end

function Dungeon.findPath(ch: any, to: number, pass: any, vis: any, chars: boolean): any
	return J.PathFinder.find(ch.pos, to, Dungeon.findPassable(ch, pass, vis, chars))
end

function Dungeon.findStep(ch: any, to: number, pass: any, visible: any, chars: boolean): number
	if Dungeon.level:adjacent(ch.pos, to) then
		return if J.Actor.findChar(to) == nil and pass[to] then to else -1
	end

	return J.PathFinder.getStep(ch.pos, to, Dungeon.findPassable(ch, pass, visible, chars))
end

function Dungeon.flee(ch: any, from: number, pass: any, visible: any, chars: boolean): number
	local Actor = J.Actor
	local PathFinder = J.PathFinder
	local p = Dungeon.findPassable(ch, pass, visible, false, true)
	p[ch.pos] = true

	--chars affected by terror have a shorter lookahead and can't approach the fear source
	local canApproachFromPos = ch:buff(J.Terror) == nil and ch:buff(J.Dread) == nil
	local step = PathFinder.getStepBack(ch.pos, from, if canApproachFromPos then 8 else 4, p, canApproachFromPos)

	--only consider chars impassable if our retreat step runs into them
	while step ~= -1 and Actor.findChar(step) ~= nil and chars do
		p[step] = false
		step = PathFinder.getStepBack(ch.pos, from, if canApproachFromPos then 8 else 4, p, canApproachFromPos)
	end
	return step
end

return Dungeon
