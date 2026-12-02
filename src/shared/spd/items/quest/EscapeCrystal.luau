-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/EscapeCrystal.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The vault's classes (VaultLevel, VaultTokenDoor, VaultFinalRoom, VaultBossElemental) are called
-- directly since #148. Imp.Quest is called directly (the Imp is ported, #110).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local EscapeCrystal = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.EscapeCrystal", Item)

EscapeCrystal.AC_USE = "USE"

EscapeCrystal.BELONGINGS = "belongings"
EscapeCrystal.QUICKSLOTS = "quickslots"
EscapeCrystal.GOLD = "gold"
EscapeCrystal.ENERGY = "energy"

EscapeCrystal.STORED_ITEMS = "stored_items"

local function quest(): any
	return J.Imp.Quest
end

local function questIsOld(): boolean
	local Quest = quest()
	return Quest.isOld()
end

-- new WndBag.ItemSelector(){...}: an instance of the class, its methods assigned by the caller
local function newItemSelector(): any
	return Class.make(J.WndBag.ItemSelector)
end

function EscapeCrystal:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.ESCAPE or 0

	self.unique = true

	self._defaultAction = EscapeCrystal.AC_USE

	self.storedItems = nil
end

function EscapeCrystal:actions(_hero: any): any
	local actions = Class.make(J.ArrayList) --no drop or throw
	actions:add(EscapeCrystal.AC_USE)
	return actions
end

-- the vault's score (EscapeCrystal.java's execute, before the windows)
local function vaultScore(hero: any): number
	local Dungeon = J.Dungeon
	local score = 0

	--firstly, score is always a full 4k if the hero has the statue
	if hero.belongings:getItem(J.ImpStatue) ~= nil then
		score = 4000
	else
		--otherwise there is partial score, to a max of 3k:

		--1,000 for exploring up to 80% of the level
		score += J.Jm.toInt(J.Jm.f32(1000 * Dungeon.level:levelExplorePercent(Dungeon.depth)))

		--1,000 for collecting tokens (100 each), plus a 250 bonus for opening the door
		local doorOpened = true
		for _, ch in Dungeon.level.mobs do
			if Class.isA(ch, J.VaultTokenDoor) then
				doorOpened = false
				break
			end
		end
		if doorOpened then
			score += 1250 --1000 for tokens, 250 for door
		else
			local tokens = hero.belongings:getItem(J.DwarfToken)
			if tokens ~= nil then
				score += math.min(1000, 100 * tokens:quantity())
			end
		end

		--up to 750 for damaging/killing the boss elemental
		local r = Dungeon.level:room(J.VaultFinalRoom)
		if r:elementalWasSummoned() then
			local elementalFound = false
			for _, ch in Dungeon.level.mobs do
				if Class.isA(ch, J.VaultBossElemental) then
					elementalFound = true
					score += J.Jm.toInt(J.Jm.f32(750 * J.Jm.f32(ch.HP / ch.HT)))
					break
				end
			end
			if not elementalFound then
				--some poor sucker is absolutely going to kill the boss, not take the statue,
				-- and then be forced to leave by a golem or something
				score += 750
			end
		end

		--finally, score is rounded down to the nearest 50 points
		score = (score // 50) * 50
	end
	return score
end
EscapeCrystal.vaultScore = vaultScore

-- the reward selector of a score of 250 or more
local function rewardSelector(crystal: any, finalScore: number): any
	local Messages = J.Messages
	local s = newItemSelector()

	s.textPrompt = function(_s: any): string
		return Messages.get(EscapeCrystal, "prompt")
	end

	s.itemSelectable = function(_s: any, item: any): boolean
		if Class.isA(item, EscapeCrystal) then
			return false
		end
		local MagesStaff, Armor = J.MagesStaff, J.Armor
		--lowest reward, just a consumable
		if finalScore < 500 then
			return not item.unique and not (Class.isA(item, J.EquipableItem) or Class.isA(item, J.Wand))
		--mid rewards, consumable or equipment at a max of +0/+1/+2
		elseif finalScore < 4000 then
			local maxLevel = 0
			if finalScore >= 1000 then
				maxLevel += 1
			end
			if finalScore >= 2000 then
				maxLevel += 1
			end
			if Class.isA(item, MagesStaff) then
				return item:wandClass() ~= nil and item:level() <= maxLevel + 1 --+1 to account for staff's level
			elseif Class.isA(item, Armor) and item:checkSeal() ~= nil then
				return item:level() <= maxLevel + 1 --+1 to account for seal's level
			else
				return item:level() <= maxLevel and not item.unique
			end
		--full reward, any item that isn't unique
		else
			if Class.isA(item, MagesStaff) then
				return item:wandClass() ~= nil
			end
			return not item.unique
		end
	end

	s.onSelect = function(_s: any, item: any)
		if item ~= nil then
			local desc = Messages.get(EscapeCrystal, "leaving_item")

			if Class.isA(item, J.Armor) and item:checkSeal() ~= nil then
				desc ..= "\n\n" .. Messages.get(EscapeCrystal, "leaving_seal")
			elseif Class.isA(item, J.MagesStaff) then
				desc ..= "\n\n" .. Messages.get(EscapeCrystal, "leaving_staff")
				--can only take 1 of a consumable item
			end
			if item:quantity() > 0 and not Class.isA(item, J.EquipableItem) then
				item = item:duplicate():quantity(1)
			end

			local finalItem = item
			local wnd = Class.make(
				J.WndOptions,
				Class.make(J.ItemSprite, finalItem),
				Messages.titleCase(finalItem:title()),
				desc,
				Messages.get(EscapeCrystal, "leaving_yes"),
				Messages.get(EscapeCrystal, "leaving_no")
			)
			wnd.onSelect = function(this: any, index: number)
				if index == 0 then
					crystal:leaveVault(finalItem, finalScore)
				end
				J.WndOptions.onSelect(this, index)
			end
			J.GameScene.show(wnd)
		end
	end

	return s
end

function EscapeCrystal:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == EscapeCrystal.AC_USE then
		local Dungeon = J.Dungeon
		local Messages = J.Messages
		if Class.isA(Dungeon.level, J.VaultLevel) then
			--pre-v4.0.0 saves still in the vault tester area
			if questIsOld() then
				self:leaveVault(nil, 0)
				return
			end

			local score = vaultScore(hero)
			local Imp = J.Imp

			--at least 50 score needed to leave (leaving entrance, basically)
			if score < 50 then
				J.GameScene.show(
					Class.make(
						J.WndTitledMessage,
						Class.make(J.ImpSprite),
						Messages.titleCase(Messages.get(Imp, "name")),
						Messages.get(EscapeCrystal, "leaving_start")
					)
				)
			else
				local message
				if score < 250 then --50-249: no loot
					message = Messages.get(EscapeCrystal, "leaving_early")
				elseif score < 500 then --250-499: can take a consumable
					message = Messages.get(EscapeCrystal, "leaving_minimal_explored")
				elseif score < 1000 then --500-999: can take consumable or equipment, no higher than +0
					message = Messages.get(EscapeCrystal, "leaving_partly_explored")
				elseif score < 2000 then --1000-1999: gets shop, can take consumable or equipment, no higher than +1
					message = Messages.get(EscapeCrystal, "leaving_mostly_explored")
				elseif score < 4000 then --2000-3999: gets shop, can take consumable or equipment, no higher than +2
					message = Messages.get(EscapeCrystal, "leaving_partial_victory")
				else --4000: gets shop, can take any item they like
					message = Messages.get(EscapeCrystal, "leaving_victory")
				end

				local finalScore = score
				local wnd = Class.make(
					J.WndOptions,
					Class.make(J.ImpSprite),
					Messages.titleCase(Messages.get(Imp, "name")),
					message,
					Messages.get(EscapeCrystal, "leaving_yes"),
					Messages.get(EscapeCrystal, "leaving_no")
				)
				wnd.onSelect = function(_this: any, index: number)
					if index == 0 then
						if finalScore >= 250 then
							J.GameScene.selectItem(rewardSelector(self, finalScore))
						else
							self:leaveVault(nil, finalScore)
						end
					end
				end
				J.GameScene.show(wnd)
			end
		else
			if self.storedItems == nil or not self.storedItems:contains(EscapeCrystal.BELONGINGS) then
				J.GameScene.show(
					Class.make(
						J.WndError,
						Messages.get(EscapeCrystal, "error_start")
							.. "\n\n"
							.. Messages.get(EscapeCrystal, "error_no_items")
					)
				)
				self:detachAll(hero.belongings.backpack)
			else
				J.GameScene.show(
					Class.make(
						J.WndError,
						Messages.get(EscapeCrystal, "error_start")
							.. "\n\n"
							.. Messages.get(EscapeCrystal, "error_with_items")
					)
				)
			end
		end
	end
end

function EscapeCrystal:leaveVault(preserve: any, score: number)
	local Dungeon = J.Dungeon
	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)

	Dungeon.hero:live() --clears all non-persist buffs, resets hunger/regen
	Dungeon.hero.HP = Dungeon.hero.HT --full heal

	--logic for removing Warrior's Seal or Mage's staff
	if Class.isA(preserve, J.Armor) and preserve:checkSeal() ~= nil then
		local seal = preserve:checkSeal()
		local attached = seal:getGlyph()
		preserve:detachSeal()
		--glyph always gets preserved
		if preserve.glyph == nil and attached ~= nil then
			preserve:inscribe(attached)
		end
	elseif Class.isA(preserve, J.MagesStaff) then
		local w = Item.newInstance(preserve:wandClass())
		w:identify(false)
		w:upgrade(preserve:level() - 1)
		preserve = w
	end

	self:restoreHeroBelongings(Dungeon.hero, preserve)
	Dungeon.hero:updateHT(false)
	self:detachAll(Dungeon.hero.belongings.backpack)
	local Quest = quest()
	if not questIsOld() then
		Quest.complete(score)
	end

	J.Level.beforeTransition()
	local InterlevelScene = J.InterlevelScene
	local LevelTransition = J.LevelTransition
	InterlevelScene.curTransition = Class.make(
		LevelTransition,
		Dungeon.level,
		Dungeon.hero.pos,
		LevelTransition.Type.BRANCH_ENTRANCE,
		Dungeon.depth,
		0,
		LevelTransition.Type.BRANCH_EXIT
	)
	InterlevelScene.mode = InterlevelScene.Mode.ASCEND
	J.Game.switchScene(InterlevelScene)
end

function EscapeCrystal:storeHeroBelongings(hero: any)
	local Dungeon = J.Dungeon
	local Bundle = J.Bundle
	self.storedItems = Class.make(Bundle)

	local belongings = Class.make(Bundle)
	hero.belongings:storeInBundle(belongings)
	self.storedItems:put(EscapeCrystal.BELONGINGS, belongings)

	local quickslots = Class.make(Bundle)
	Dungeon.quickslot:storePlaceholders(quickslots)
	self.storedItems:put(EscapeCrystal.QUICKSLOTS, quickslots)

	self.storedItems:put(EscapeCrystal.GOLD, Dungeon.gold)
	self.storedItems:put(EscapeCrystal.ENERGY, Dungeon.energy)

	Dungeon.quickslot:reset()
	Item.updateQuickslot()
	Dungeon.gold = 0
	Dungeon.energy = 0
	hero.belongings:clear()
end

function EscapeCrystal:restoreHeroBelongings(hero: any, preserve: any)
	local Dungeon = J.Dungeon
	--we detach the item being preserved first, to cancel any equip-based buffs (e.g. wand charging)
	if preserve ~= nil then
		preserve:detachAll(hero.belongings.backpack)
	end

	hero.belongings:clear()

	Dungeon.quickslot:reset()
	Dungeon.quickslot:restorePlaceholders(self.storedItems:getBundle(EscapeCrystal.QUICKSLOTS))
	Item.updateQuickslot()

	Dungeon.hero.belongings:restoreFromBundle(self.storedItems:getBundle(EscapeCrystal.BELONGINGS))

	Dungeon.gold = self.storedItems:getInt(EscapeCrystal.GOLD)
	Dungeon.energy = self.storedItems:getInt(EscapeCrystal.ENERGY)

	if preserve ~= nil then
		if not preserve:collect() then
			--if hero's inventory is full, the Imp drops the reward
			quest().reward = preserve
		end
	end

	self.storedItems = nil
end

function EscapeCrystal:isUpgradable(): boolean
	return false
end

function EscapeCrystal:isIdentified(): boolean
	return true
end

function EscapeCrystal:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	-- Bundle.put(String, Bundle) reads bundle.data: a crystal with no stored bundle throws, as
	-- the original's does
	if self.storedItems == nil then
		J.Jm.throw("NullPointerException")
	end
	bundle:put(EscapeCrystal.STORED_ITEMS, self.storedItems)
end

function EscapeCrystal:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	self.storedItems = bundle:getBundle(EscapeCrystal.STORED_ITEMS)
end

return EscapeCrystal
