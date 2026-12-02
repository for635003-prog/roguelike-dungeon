-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/GamesInProgress.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- MAX_SLOTS is HeroClass.values().length, set when this class loads. The private slotStates map
-- keeps false where the original keeps a null Info (loaded, and empty). Hero's field STR shares
-- its name with the method STR(), so it is `_STR` (docs/PORTING.md section 3). The two
-- comparators are functions (lhs, rhs) -> int, as Collections.sort takes them.

local J = require(script.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local GamesInProgress = Class.new("com.shatteredpixel.shatteredpixeldungeon.GamesInProgress")

-- HeroClass.values().length: WARRIOR, MAGE, ROGUE, HUNTRESS, DUELIST, CLERIC
GamesInProgress.MAX_SLOTS = 6

--null means we have loaded info and it is empty, no entry means unknown.
-- (a HashMap<Integer, Info>; here a table where false stands for Java's null value)
local slotStates: { [number]: any } = {}
GamesInProgress.curSlot = 0

GamesInProgress.selectedClass = nil :: any
GamesInProgress.randomizedClass = false

local GAME_FOLDER = "game%d"
local GAME_FILE = "game.dat"
local DEPTH_FILE = "depth%d.dat"
local DEPTH_BRANCH_FILE = "depth%d-branch%d.dat"

function GamesInProgress.__clinit()
	GamesInProgress.MAX_SLOTS = J.HeroClass.values().length
end

function GamesInProgress.gameExists(slot: number): boolean
	local FileUtils = J.FileUtils
	return FileUtils.dirExists(GamesInProgress.gameFolder(slot))
		and FileUtils.fileLength(GamesInProgress.gameFile(slot)) > 1
end

function GamesInProgress.gameFolder(slot: number): string
	return J.Messages.format(GAME_FOLDER, slot)
end

function GamesInProgress.gameFile(slot: number): string
	return GamesInProgress.gameFolder(slot) .. "/" .. GAME_FILE
end

function GamesInProgress.depthFile(slot: number, depth: number, branch: number): string
	if branch == 0 then
		return GamesInProgress.gameFolder(slot) .. "/" .. J.Messages.format(DEPTH_FILE, depth)
	else
		return GamesInProgress.gameFolder(slot) .. "/" .. J.Messages.format(DEPTH_BRANCH_FILE, depth, branch)
	end
end

function GamesInProgress.firstEmpty(): number
	for i = 1, GamesInProgress.MAX_SLOTS do
		if GamesInProgress.check(i) == nil then
			return i
		end
	end
	return -1
end

function GamesInProgress.checkAll(): any
	local result = Class.make(J.ArrayList)
	for i = 1, GamesInProgress.MAX_SLOTS do
		local curr = GamesInProgress.check(i)
		if curr ~= nil then
			result:add(curr)
		end
	end
	local sort = J.SPDSettings.gamesInProgressSort()
	if sort == "last_played" then
		J.Collections.sort(result, GamesInProgress.lastPlayedComparator)
	else
		-- "level", and the default
		J.Collections.sort(result, GamesInProgress.levelComparator)
	end

	return result
end

function GamesInProgress.check(slot: number): any
	if slotStates[slot] ~= nil then
		local state = slotStates[slot]
		return if state == false then nil else state
	elseif not GamesInProgress.gameExists(slot) then
		slotStates[slot] = false
		return nil
	else
		local info
		local ok, err = pcall(function()
			local bundle = J.FileUtils.bundleFromFile(GamesInProgress.gameFile(slot))

			if bundle:getInt("version") < J.ShatteredPixelDungeon.v3_1_1 then
				info = nil
			else
				info = Class.make(GamesInProgress.Info)
				info.slot = slot
				J.Dungeon.preview(info, bundle)
			end
		end)
		if not ok then
			if Jm.catches(err, "IOException") then
				info = nil
			else
				J.ShatteredPixelDungeon.reportException(err)
				info = nil
			end
		end

		slotStates[slot] = if info == nil then false else info
		return info
	end
end

function GamesInProgress.set(slot: number)
	local Dungeon = J.Dungeon
	local Statistics = J.Statistics
	local info = Class.make(GamesInProgress.Info)
	info.slot = slot

	info.lastPlayed = Dungeon.lastPlayed

	info.depth = Dungeon.depth
	info.challenges = Dungeon.challenges

	info.seed = Dungeon.seed
	info.customSeed = Dungeon.customSeedText
	info.daily = Dungeon.daily
	info.dailyReplay = Dungeon.dailyReplay

	info.level = Dungeon.hero.lvl
	info.str = Dungeon.hero._STR
	info.strBonus = Dungeon.hero:STR() - Dungeon.hero._STR
	info.exp = Dungeon.hero.exp
	info.hp = Dungeon.hero.HP
	info.ht = Dungeon.hero.HT
	info.shld = Dungeon.hero:shielding()
	info.heroClass = Dungeon.hero.heroClass
	info.subClass = Dungeon.hero.subClass
	info.armorTier = Dungeon.hero:tier()

	info.goldCollected = Statistics.goldCollected
	info.maxDepth = Statistics.deepestFloor

	slotStates[slot] = info
end

function GamesInProgress.setUnknown(slot: number)
	slotStates[slot] = nil
end

function GamesInProgress.delete(slot: number)
	slotStates[slot] = false
end

local Info = Class.new("com.shatteredpixel.shatteredpixeldungeon.GamesInProgress$Info")
GamesInProgress.Info = Info

function Info:init()
	self.slot = 0

	self.depth = 0
	self.version = 0
	self.challenges = 0

	self.seed = 0
	self.customSeed = nil :: string?
	self.daily = false
	self.dailyReplay = false
	self.lastPlayed = 0

	self.level = 0
	self.str = 0
	self.strBonus = 0
	self.exp = 0
	self.hp = 0
	self.ht = 0
	self.shld = 0
	self.heroClass = nil :: any
	self.subClass = nil :: any
	self.armorTier = 0

	self.goldCollected = 0
	self.maxDepth = 0
end

function GamesInProgress.levelComparator(lhs: any, rhs: any): number
	if rhs.level ~= lhs.level then
		return Jm.toInt(Jm.signum(rhs.level - lhs.level))
	else
		return GamesInProgress.lastPlayedComparator(lhs, rhs)
	end
end

function GamesInProgress.lastPlayedComparator(lhs: any, rhs: any): number
	return Jm.toInt(Jm.signum(rhs.lastPlayed - lhs.lastPlayed))
end

return GamesInProgress
