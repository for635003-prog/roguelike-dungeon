-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfDetectMagic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local InventoryStone = J.InventoryStone
local StoneOfDetectMagic =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfDetectMagic", InventoryStone)

function StoneOfDetectMagic:init()
	InventoryStone.init(self)
	self.preferredBag = J.Belongings.Backpack
	self._image = J.ItemSpriteSheet.STONE_DETECT or 0
end

function StoneOfDetectMagic:usableOnItem(item: any): boolean
	return (Class.isA(item, J.EquipableItem) or Class.isA(item, J.Wand))
		and (not item:isIdentified() or not item.cursedKnown)
end

function StoneOfDetectMagic:onItemSelected(item: any)
	local GLog = J.GLog
	local Messages = J.Messages
	local Weapon = J.Weapon
	local Armor = J.Armor

	item.cursedKnown = true
	self:useAnimation()

	local negativeMagic = false
	local positiveMagic = false

	negativeMagic = item.cursed
	if not negativeMagic then
		-- the original's branches, one per item kind
		-- selene: allow(if_same_then_else)
		if Class.isA(item, Weapon) and item:hasCurseEnchant() then
			negativeMagic = true
		elseif Class.isA(item, Armor) and item:hasCurseGlyph() then
			negativeMagic = true
		end
	end

	positiveMagic = item:trueLevel() > 0
	if not positiveMagic then
		-- selene: allow(if_same_then_else)
		if Class.isA(item, Weapon) and item:hasGoodEnchant() then
			positiveMagic = true
		elseif Class.isA(item, Armor) and item:hasGoodGlyph() then
			positiveMagic = true
		end
	end

	if not positiveMagic and not negativeMagic then
		GLog.i(Messages.get(self, "detected_none"))
	elseif positiveMagic and negativeMagic then
		GLog.h(Messages.get(self, "detected_both"))
	elseif positiveMagic then
		GLog.p(Messages.get(self, "detected_good"))
	elseif negativeMagic then
		GLog.w(Messages.get(self, "detected_bad"))
	end

	if not self.anonymous then
		local Item = J.Item
		local curUser = Item.curUser
		Item.curItem:detach(curUser.belongings.backpack)
		J.Catalog.countUse(Class.of(self))
		local Talent = J.Talent
		Talent.onRunestoneUsed(curUser, curUser.pos, Class.of(self))
	end
end

return StoneOfDetectMagic
