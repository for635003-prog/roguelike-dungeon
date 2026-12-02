-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfTransmutation.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private statics change* are locals of this module. MiningLevel is called directly (#140).
-- changePotion and changeScroll give the exotic counterpart through ExoticPotion and ExoticScroll's
-- maps.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local InventoryScroll = J.InventoryScroll
local ScrollOfTransmutation =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfTransmutation", InventoryScroll)

-- Plant.Seed, a nested class of the plants package
local function seedClass(): any
	return J.Plant.Seed
end

function ScrollOfTransmutation:init()
	InventoryScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_TRANSMUTE

	self.bones = true

	self.talentFactor = 2
end

function ScrollOfTransmutation:usableOnItem(item: any): boolean
	--all melee weapons, except pickaxe when in a mining level
	if Class.isA(item, J.MeleeWeapon) then
		return not (Class.isA(item, J.Pickaxe) and Class.isA(J.Dungeon.level, J.MiningLevel))

	--all missile weapons except untipped darts
	elseif Class.isA(item, J.MissileWeapon) then
		return Class.of(item) ~= J.Dart

	--all regular or exotic potions. No brews or elixirs
	elseif Class.isA(item, J.Potion) then
		return not (Class.isA(item, J.Elixir) or Class.isA(item, J.Brew))

	--all regular or exotic scrolls, except itself (unless un-ided, in which case it was already consumed)
	elseif Class.isA(item, J.Scroll) then
		return item ~= self or item:quantity() > 1 or InventoryScroll.identifiedByUse

	--all non-unique artifacts (no holy tome or cloak of shadows, basically)
	elseif Class.isA(item, J.Artifact) then
		return not item.unique

	--all rings, wands, trinkets, seeds, and runestones
	else
		return Class.isA(item, J.Ring)
			or Class.isA(item, J.Wand)
			or Class.isA(item, J.Trinket)
			or Class.isA(item, seedClass())
			or Class.isA(item, J.Runestone)
	end
end

function ScrollOfTransmutation:onItemSelected(item: any)
	local Item = J.Item
	local Dungeon = J.Dungeon
	local curUser = Item.curUser

	local result = ScrollOfTransmutation.changeItem(item)

	if result == nil then
		--This shouldn't ever trigger
		J.GLog.n(J.Messages.get(self, "nothing"))
		Item.curItem:collect(curUser.belongings.backpack)
	else
		if result ~= item then
			local slot = Dungeon.quickslot:getSlot(item)
			if item:isEquipped(Dungeon.hero) then
				item.cursed = false --to allow it to be unequipped
				if Class.isA(item, J.Artifact) and Class.isA(result, J.Ring) then
					--if we turned an equipped artifact into a ring, ring goes into inventory
					item:doUnequip(Dungeon.hero, false)
					if not result:collect() then
						Dungeon.level:drop(result, curUser.pos).sprite:drop()
					end
				elseif Class.isA(item, J.KindOfWeapon) and Dungeon.hero.belongings:secondWep() == item then
					item:doUnequip(Dungeon.hero, false)
					result:equipSecondary(Dungeon.hero)
				else
					item:doUnequip(Dungeon.hero, false)
					result:doEquip(Dungeon.hero)
				end
				Dungeon.hero:spend(-Dungeon.hero:cooldown()) --cancel equip/unequip time
			else
				if Class.isA(item, J.MissileWeapon) and not Class.isA(item, J.TippedDart) then
					item:detachAll(Dungeon.hero.belongings.backpack)
				else
					item:detach(Dungeon.hero.belongings.backpack)
				end
				if not result:collect() then
					Dungeon.level:drop(result, curUser.pos).sprite:drop()
				elseif result.stackable and Dungeon.hero.belongings:getSimilar(result) ~= nil then
					result = Dungeon.hero.belongings:getSimilar(result)
				end
			end
			if
				slot ~= -1
				and result:defaultAction() ~= nil
				and not Dungeon.quickslot:isNonePlaceholder(slot)
				and Dungeon.hero.belongings:contains(result)
			then
				Dungeon.quickslot:setSlot(slot, result)
			end
		end
		if result:isIdentified() then
			J.Catalog.setSeen(Class.of(result))
			J.Statistics.itemTypesDiscovered:add(Class.of(result))
		end
		J.Transmuting.show(curUser, item, result)
		local Speck = J.Speck
		curUser.sprite:emitter():start(Speck.factory(Speck.CHANGE), J.Jm.f32(0.2), 10)
		J.GLog.p(J.Messages.get(self, "morph"))
	end
end

local changeStaff, changeTippedDart, changeWeapon, changeRing, changeArtifact, changeTrinket, changeWand
local changeSeed, changeStone, changeScroll, changePotion

function ScrollOfTransmutation.changeItem(item: any): any
	if Class.isA(item, J.MagesStaff) then
		return changeStaff(item)
	elseif Class.isA(item, J.TippedDart) then
		return changeTippedDart(item)
	elseif Class.isA(item, J.MeleeWeapon) or Class.isA(item, J.MissileWeapon) then
		return changeWeapon(item)
	elseif Class.isA(item, J.Scroll) then
		return changeScroll(item)
	elseif Class.isA(item, J.Potion) then
		return changePotion(item)
	elseif Class.isA(item, J.Ring) then
		return changeRing(item)
	elseif Class.isA(item, J.Wand) then
		return changeWand(item)
	elseif Class.isA(item, seedClass()) then
		return changeSeed(item)
	elseif Class.isA(item, J.Runestone) then
		return changeStone(item)
	elseif Class.isA(item, J.Artifact) then
		local a = changeArtifact(item)
		if a == nil then
			--if no artifacts are left, generate a random ring with shared ID/curse state
			--artifact and ring levels are not exactly equivalent, give the ring up to +2
			local Generator = J.Generator
			local result = Generator.randomUsingDefaults(Generator.Category.RING)
			result.levelKnown = item.levelKnown
			result.cursed = item.cursed
			result.cursedKnown = item.cursedKnown
			if item:visiblyUpgraded() == 10 then
				result:level(2)
			elseif item:visiblyUpgraded() >= 5 then
				result:level(1)
			else
				result:level(0)
			end
			return result
		else
			return a
		end
	elseif Class.isA(item, J.Trinket) then
		return changeTrinket(item)
	else
		return nil
	end
end

changeStaff = function(staff: any): any
	local wandClass = staff:wandClass()

	if wandClass == nil then
		return nil
	else
		local Generator = J.Generator
		local n
		repeat
			n = Generator.randomUsingDefaults(Generator.Category.WAND)
		until not (J.Challenges.isItemBlocked(n) or Class.of(n) == wandClass)
		n.cursed = false
		n:level(0)
		n:identify()
		staff:imbueWand(n, nil)
	end

	return staff
end

changeTippedDart = function(dart: any): any
	local n
	repeat
		n = J.TippedDart.randomTipped(1)
	until not (Class.of(n) == Class.of(dart))

	return n
end

changeWeapon = function(w: any): any
	local Generator = J.Generator
	local n
	local c
	if Class.isA(w, J.MeleeWeapon) then
		c = Generator.wepTiers[w.tier - 1]
	else
		c = Generator.misTiers[w.tier - 1]
	end

	repeat
		n = Generator.randomUsingDefaults(c)
	until not (J.Challenges.isItemBlocked(n) or Class.of(n) == Class.of(w))

	n:level(0)
	n:quantity(w:quantity())
	local level = w:trueLevel()
	if level > 0 then
		n:upgrade(level)
	elseif level < 0 then
		n:degrade(-level)
	end

	n.enchantment = w.enchantment
	n.curseInfusionBonus = w.curseInfusionBonus
	n.masteryPotionBonus = w.masteryPotionBonus
	n.levelKnown = w.levelKnown
	n.cursedKnown = w.cursedKnown
	n.cursed = w.cursed
	n.augment = w.augment
	n.enchantHardened = w.enchantHardened

	--technically a new set, ensure old one is destroyed (except for darts)
	local MissileWeapon = J.MissileWeapon
	if Class.isA(w, MissileWeapon) and w:isUpgradable() then
		J.Buff.affect(J.Dungeon.hero, MissileWeapon.UpgradedSetTracker).levelThresholds:put(w.setID, J.Jm.INT_MAX)
		--also extra missile weapon properties
		n:damage(100 - w:durabilityLeft())
	end

	return n
end

changeRing = function(r: any): any
	local Generator = J.Generator
	local n
	repeat
		n = Generator.randomUsingDefaults(Generator.Category.RING)
	until not (J.Challenges.isItemBlocked(n) or Class.of(n) == Class.of(r))

	n:level(0)

	local level = r:level()
	if level > 0 then
		n:upgrade(level)
	elseif level < 0 then
		n:degrade(-level)
	end

	n.levelKnown = r.levelKnown
	n.cursedKnown = r.cursedKnown
	n.cursed = r.cursed

	return n
end

changeArtifact = function(a: any): any
	local Generator = J.Generator
	local n
	repeat
		n = Generator.randomArtifact()
	until not (n ~= nil and (J.Challenges.isItemBlocked(n) or Class.of(n) == Class.of(a)))

	if n ~= nil then
		if Class.isA(a, J.DriedRose) then
			local Dungeon = J.Dungeon
			if a:ghostWeapon() ~= nil then
				Dungeon.level:drop(a:ghostWeapon(), Dungeon.hero.pos)
			end
			if a:ghostArmor() ~= nil then
				Dungeon.level:drop(a:ghostArmor(), Dungeon.hero.pos)
			end
		end

		n.cursedKnown = a.cursedKnown
		n.cursed = a.cursed
		n.levelKnown = a.levelKnown
		n:transferUpgrade(a:visiblyUpgraded())
		return n
	end

	return nil
end

changeTrinket = function(t: any): any
	local Generator = J.Generator
	local n
	repeat
		n = Generator.random(Generator.Category.TRINKET)
	until not (J.Challenges.isItemBlocked(n) or Class.of(n) == Class.of(t))

	n:level(t:trueLevel())
	n.levelKnown = t.levelKnown
	n.cursedKnown = t.cursedKnown
	n.cursed = t.cursed

	return n
end

changeWand = function(w: any): any
	local Generator = J.Generator
	local n
	repeat
		n = Generator.randomUsingDefaults(Generator.Category.WAND)
	until not (J.Challenges.isItemBlocked(n) or Class.of(n) == Class.of(w))

	n:level(0)
	local level = w:trueLevel()
	n:upgrade(level)

	n.levelKnown = w.levelKnown
	n.curChargeKnown = w.curChargeKnown
	n.cursedKnown = w.cursedKnown
	n.cursed = w.cursed
	n.curseInfusionBonus = w.curseInfusionBonus
	n.resinBonus = w.resinBonus

	n.curCharges = w.curCharges
	n:updateLevel()

	return n
end

changeSeed = function(s: any): any
	local Generator = J.Generator
	local n

	repeat
		n = Generator.randomUsingDefaults(Generator.Category.SEED)
	until not (Class.of(n) == Class.of(s))

	return n
end

changeStone = function(r: any): any
	local Generator = J.Generator
	local n

	repeat
		n = Generator.randomUsingDefaults(Generator.Category.STONE)
	until not (Class.of(n) == Class.of(r))

	return n
end

changeScroll = function(s: any): any
	local ExoticScroll = J.ExoticScroll
	if Class.isA(s, ExoticScroll) then
		return J.Item.newInstance(ExoticScroll.exoToReg:get(Class.of(s)))
	else
		return J.Item.newInstance(ExoticScroll.regToExo:get(Class.of(s)))
	end
end

changePotion = function(p: any): any
	local ExoticPotion = J.ExoticPotion
	if Class.isA(p, ExoticPotion) then
		return J.Item.newInstance(ExoticPotion.exoToReg:get(Class.of(p)))
	else
		return J.Item.newInstance(ExoticPotion.regToExo:get(Class.of(p)))
	end
end

function ScrollOfTransmutation:value(): number
	return if self:isKnown() then 50 * self._quantity else InventoryScroll.value(self)
end

function ScrollOfTransmutation:energyVal(): number
	return if self:isKnown() then 10 * self._quantity else InventoryScroll.energyVal(self)
end

return ScrollOfTransmutation
