-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/MagicalInfusion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local InventorySpell = J.InventorySpell
local MagicalInfusion =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.MagicalInfusion", InventorySpell)

function MagicalInfusion:init()
	InventorySpell.init(self)
	self._image = J.ItemSpriteSheet.MAGIC_INFUSE

	self.unique = true

	self.talentFactor = 2
end

function MagicalInfusion:usableOnItem(item: any): boolean
	return item:isUpgradable()
end

function MagicalInfusion:onItemSelected(item: any)
	J.GameScene.show(Class.make(J.WndUpgrade, self, item, false))
end

function MagicalInfusion:reShowSelector()
	J.Item.curItem = self
	J.GameScene.selectItem(self.itemSelector)
end

function MagicalInfusion:getSelector(): any
	J.Item.curItem = self
	return self.itemSelector
end

function MagicalInfusion:useAnimation()
	local Item = J.Item
	local curUser = Item.curUser
	curUser:spend(1)
	curUser:busy()
	curUser.sprite:operate(curUser.pos)

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
	J.Invisibility.dispel()

	J.Catalog.countUse(Class.of(Item.curItem))
	if J.Random.Float() < Item.curItem.talentChance then
		J.Talent.onScrollUsed(curUser, curUser.pos, Item.curItem.talentFactor, Class.of(self))
	end
end

function MagicalInfusion:upgradeItem(item: any): any
	local curUser = J.Item.curUser
	J.ScrollOfUpgrade.upgrade_(curUser)

	J.Buff.detach(curUser, J.Degrade)

	-- the original's two branches (an enchanted weapon, an inscribed armour) that do the same
	-- selene: allow(if_same_then_else)
	if Class.isA(item, J.Weapon) and item.enchantment ~= nil then
		item = item:upgrade(true)
	elseif Class.isA(item, J.Armor) and item.glyph ~= nil then
		item = item:upgrade(true)
	else
		local wasCursed = item.cursed
		local wasCurseInfused = Class.isA(item, J.Wand) and item.curseInfusionBonus
		item = item:upgrade()
		if wasCursed then
			item.cursed = true
		end
		if wasCurseInfused then
			item.curseInfusionBonus = true
		end
	end

	J.GLog.p(J.Messages.get(self, "infuse"))
	J.Badges.validateItemLevelAquired(item)

	J.Catalog.countUse(Class.of(item))

	J.Statistics.upgradesUsed += 1

	return item
end

function MagicalInfusion:value(): number
	return 60 * self._quantity
end

function MagicalInfusion:energyVal(): number
	return 12 * self._quantity
end

-- ---------- MagicalInfusion.Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.MagicalInfusion$Recipe", SimpleRecipe)
MagicalInfusion.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.ScrollOfUpgrade)
	self.inQuantity = J.JArray.of(1)

	self._cost = 12

	self.output = MagicalInfusion
	self.outQuantity = 1
end

return MagicalInfusion
