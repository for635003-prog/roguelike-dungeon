-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfUpgrade.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static upgrade(Hero) is `upgrade_(hero)`: a scroll is an Item, whose instance upgrade() keeps
-- the name (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local InventoryScroll = J.InventoryScroll
local ScrollOfUpgrade =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfUpgrade", InventoryScroll)

function ScrollOfUpgrade:init()
	InventoryScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_UPGRADE
	self.preferredBag = J.Belongings.Backpack

	self.unique = true

	self.talentFactor = 2
end

function ScrollOfUpgrade:usableOnItem(item: any): boolean
	return item:isUpgradable()
end

function ScrollOfUpgrade:onItemSelected(item: any)
	J.GameScene.show(Class.make(J.WndUpgrade, self, item, InventoryScroll.identifiedByUse))
end

function ScrollOfUpgrade:reShowSelector(force: boolean)
	InventoryScroll.identifiedByUse = force
	J.Item.curItem = self
	J.GameScene.selectItem(self.itemSelector)
end

function ScrollOfUpgrade:getSelector(force: boolean): any
	InventoryScroll.identifiedByUse = force
	J.Item.curItem = self
	return self.itemSelector
end

function ScrollOfUpgrade:upgradeItem(item: any): any
	local Item = J.Item
	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	local Weapon = J.Weapon
	local Armor = J.Armor

	ScrollOfUpgrade.upgrade_(Item.curUser)

	J.Buff.detach(Item.curUser, J.Degrade)

	--logic for telling the user when item properties change from upgrades
	--...yes this is rather messy
	if Class.isA(item, Weapon) then
		local w = item
		local wasCursed = w.cursed
		local wasHardened = w.enchantHardened
		local hadCursedEnchant = w:hasCurseEnchant()
		local hadGoodEnchant = w:hasGoodEnchant()

		item = w:upgrade()

		if w.cursedKnown and hadCursedEnchant and not w:hasCurseEnchant() then
			ScrollOfUpgrade.removeCurse(Dungeon.hero)
		elseif w.cursedKnown and wasCursed and not w.cursed then
			ScrollOfUpgrade.weakenCurse(Dungeon.hero)
		end
		if wasHardened and not w.enchantHardened then
			GLog.w(Messages.get(Weapon, "hardening_gone"))
		elseif hadGoodEnchant and not w:hasGoodEnchant() then
			GLog.w(Messages.get(Weapon, "incompatible"))
		end
	elseif Class.isA(item, Armor) then
		local a = item
		local wasCursed = a.cursed
		local wasHardened = a.glyphHardened
		local hadCursedGlyph = a:hasCurseGlyph()
		local hadGoodGlyph = a:hasGoodGlyph()

		item = a:upgrade()

		if a.cursedKnown and hadCursedGlyph and not a:hasCurseGlyph() then
			ScrollOfUpgrade.removeCurse(Dungeon.hero)
		elseif a.cursedKnown and wasCursed and not a.cursed then
			ScrollOfUpgrade.weakenCurse(Dungeon.hero)
		end
		if wasHardened and not a.glyphHardened then
			GLog.w(Messages.get(Armor, "hardening_gone"))
		elseif hadGoodGlyph and not a:hasGoodGlyph() then
			GLog.w(Messages.get(Armor, "incompatible"))
		end
	elseif Class.isA(item, J.Wand) or Class.isA(item, J.Ring) then
		local wasCursed = item.cursed

		item = item:upgrade()

		if item.cursedKnown and wasCursed and not item.cursed then
			ScrollOfUpgrade.removeCurse(Dungeon.hero)
		end
	else
		item = item:upgrade()
	end

	local Badges = J.Badges
	Badges.validateItemLevelAquired(item)
	J.Statistics.upgradesUsed += 1
	Badges.validateMageUnlock()

	J.Catalog.countUse(Class.of(item))

	return item
end

-- the static upgrade(Hero)
function ScrollOfUpgrade.upgrade_(hero: any)
	local Speck = J.Speck
	hero.sprite:emitter():start(Speck.factory(Speck.UP), J.Jm.f32(0.2), 3)
end

function ScrollOfUpgrade.weakenCurse(hero: any)
	J.GLog.p(J.Messages.get(ScrollOfUpgrade, "weaken_curse"))
	hero.sprite:emitter():start(J.ShadowParticle.UP, J.Jm.f32(0.05), 5)
end

function ScrollOfUpgrade.removeCurse(hero: any)
	J.GLog.p(J.Messages.get(ScrollOfUpgrade, "remove_curse"))
	hero.sprite:emitter():start(J.ShadowParticle.UP, J.Jm.f32(0.05), 10)
	J.Badges.validateClericUnlock()
end

function ScrollOfUpgrade:value(): number
	return if self:isKnown() then 50 * self._quantity else InventoryScroll.value(self)
end

function ScrollOfUpgrade:energyVal(): number
	return if self:isKnown() then 10 * self._quantity else InventoryScroll.energyVal(self)
end

return ScrollOfUpgrade
