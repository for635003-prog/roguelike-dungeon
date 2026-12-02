-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/Bones.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The remains of the last hero who died, kept in bones.dat. The item and hero classes it touches
-- are reached through J when the code runs. pickItem reads Belongings' raw fields, as the original
-- does, so it reads `_weapon`, `_secondWep`, `_armor`, `_artifact`, `_misc` and `_ring` (the field
-- rule, docs/PORTING.md section 3); the plain names are Belongings' getters.

local J = require(script.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Bones = Class.new("com.shatteredpixel.shatteredpixeldungeon.Bones")

local BONES_FILE = "bones.dat"

local LEVEL = "level"
local BRANCH = "branch"
local ITEM = "item"
local HERO_CLASS = "hero_class"

local depth = -1
local branch = -1

local item: any = nil
local heroClass: any = nil

local pickItem: (hero: any) -> any

function Bones.leave()
	local Dungeon = J.Dungeon

	--remains will usually drop on the floor the hero died on
	-- but are capped at 5 floors above the lowest depth reached (even when ascending)
	depth = math.max(Dungeon.depth, J.Statistics.deepestFloor - 5)

	branch = Dungeon.branch

	--daily runs do not interact with remains
	if Dungeon.daily then
		depth = -1
		branch = -1
		return
	end

	item = pickItem(Dungeon.hero)
	heroClass = Dungeon.hero.heroClass

	local bundle = Class.make(J.Bundle)
	bundle:put(LEVEL, depth)
	bundle:put(BRANCH, branch)
	bundle:put(ITEM, item)
	bundle:put(HERO_CLASS, heroClass)

	local ok, err = pcall(J.FileUtils.bundleToFile, BONES_FILE, bundle)
	if not ok then
		if Jm.catches(err, "IOException") then
			J.ShatteredPixelDungeon.reportException(err)
		else
			error(err, 0)
		end
	end
end

pickItem = function(hero: any): any
	local Dungeon = J.Dungeon
	local Random = J.Random
	local result = nil

	--seeded runs don't leave items
	--This is to prevent using specific seeds to transport items to regular runs
	if Dungeon.customSeedText ~= "" then
		return nil
	end

	if Random.Int(3) ~= 0 then
		local belongings = hero.belongings
		local pick = Random.Int(7)
		if pick == 0 then
			result = belongings._weapon
			--if the hero has two weapons (champion), pick the stronger one
			if
				belongings._secondWep ~= nil
				and (result == nil or belongings._secondWep:trueLevel() > result:trueLevel())
			then
				result = belongings._secondWep
			end
		elseif pick == 1 then
			result = belongings._armor
		elseif pick == 2 then
			result = belongings._artifact
		elseif pick == 3 then
			result = belongings._misc
		elseif pick == 4 then
			result = belongings._ring
		elseif pick == 5 or pick == 6 then
			result = Dungeon.quickslot:randomNonePlaceholder()
		end
		if result == nil or not result.bones then
			return pickItem(hero)
		end
	else
		local items = Class.make(J.ArrayList)
		for _, curItem in hero.belongings.backpack do
			if curItem.bones then
				items:add(curItem)
			end
		end

		--if there are few items, there is an increasingly high chance of leaving nothing
		if Random.Int(3) < items:size() then
			result = Random.element(items)
			if result.stackable then
				result:quantity(Random.NormalIntRange(1, Jm.idiv(result:quantity() + 1, 2)))
				if result:quantity() > 3 then
					result:quantity(3)
				end
			end
		else
			result = nil
		end
	end

	return result
end

local lootAtCurLevel: () -> boolean

function Bones.get(): any
	local Dungeon = J.Dungeon
	--daily runs do not interact with remains
	if Dungeon.daily then
		return nil
	end

	if depth == -1 then
		local ok, err = pcall(function()
			local bundle = J.FileUtils.bundleFromFile(BONES_FILE)

			depth = bundle:getInt(LEVEL)
			branch = bundle:getInt(BRANCH)
			if depth > 0 then
				if bundle:contains(ITEM) then
					item = bundle:get(ITEM)
				else
					item = nil
				end
				if bundle:contains(HERO_CLASS) then
					heroClass = bundle:getEnum(HERO_CLASS, J.HeroClass)
				else
					heroClass = nil
				end
			end
		end)
		if not ok then
			if Jm.catches(err, "IOException") then
				return nil
			end
			error(err, 0)
		end

		return Bones.get()
	else
		if lootAtCurLevel() then
			local emptyBones = Class.make(J.Bundle)
			emptyBones:put(LEVEL, 0)
			local ok, err = pcall(J.FileUtils.bundleToFile, BONES_FILE, emptyBones)
			if not ok then
				if Jm.catches(err, "IOException") then
					J.ShatteredPixelDungeon.reportException(err)
				else
					error(err, 0)
				end
			end
			depth = 0

			--challenged or seeded runs don't get items from prior runs
			if Dungeon.challenges ~= 0 or Dungeon.customSeedText ~= "" then
				item = nil
			end

			--Enforces artifact uniqueness
			if Class.isA(item, J.Artifact) then
				if J.Generator.removeArtifact(Class.of(item)) then
					--generates a new artifact of the same type, always +0
					local artifact = Class.instantiate(Class.of(item) :: any)

					if artifact ~= nil then
						artifact.cursed = true
						artifact.cursedKnown = true
					end

					item = artifact
				else
					item = Class.make(J.Gold, item:value())
				end
			end

			if item ~= nil then
				local MissileWeapon = J.MissileWeapon
				if item:isUpgradable() and not Class.isA(item, MissileWeapon) then
					item.cursed = true
					item.cursedKnown = true
				end

				if item:isUpgradable() then
					--caps at +3
					if item:level() > 3 then
						item:degrade(item:level() - 3)
					end
					--thrown weapons are always IDed, otherwise set unknown
					item.levelKnown = Class.isA(item, MissileWeapon)
				end

				item:reset()
			end

			local result = Class.make(J.ArrayList)

			if heroClass ~= nil then
				result:add(J.RemainsItem.get(heroClass))
				if Dungeon.bossLevel() then
					J.Statistics.qualifiedForBossRemainsBadge = true
				end
			end

			if item ~= nil then
				result:add(item)
			end

			return if result:isEmpty() then nil else result
		else
			return nil
		end
	end
end

lootAtCurLevel = function(): boolean
	local Dungeon = J.Dungeon
	if branch == Dungeon.branch then
		if branch == 0 then
			--always match depth exactly for main path
			return depth == Dungeon.depth
		elseif branch == 1 then
			--just match the region for quest sub-floors
			return depth // 5 == Dungeon.depth // 5
		end
	end
	return false
end

return Bones
