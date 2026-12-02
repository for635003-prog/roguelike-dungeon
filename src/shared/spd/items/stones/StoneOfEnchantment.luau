-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfEnchantment.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local InventoryStone = J.InventoryStone
local StoneOfEnchantment =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfEnchantment", InventoryStone)

function StoneOfEnchantment:init()
	InventoryStone.init(self)
	self.preferredBag = J.Belongings.Backpack
	self._image = J.ItemSpriteSheet.STONE_ENCHANT or 0

	self.unique = true
end

function StoneOfEnchantment:usableOnItem(item: any): boolean
	return J.ScrollOfEnchantment.enchantable(item)
end

function StoneOfEnchantment:onItemSelected(item: any)
	local Item = J.Item
	local curUser = Item.curUser
	if not self.anonymous then
		Item.curItem:detach(curUser.belongings.backpack)
		J.Catalog.countUse(Class.of(self))
		local Talent = J.Talent
		Talent.onRunestoneUsed(curUser, curUser.pos, Class.of(self))
	end

	if Class.isA(item, J.Weapon) then
		item:enchant()
	else
		item:inscribe()
	end

	local Speck = J.Speck
	curUser.sprite:emitter():start(Speck.factory(Speck.LIGHT), J.Jm.f32(0.1), 5)
	J.Enchanting.show(curUser, item)

	if Class.isA(item, J.Weapon) then
		J.GLog.p(J.Messages.get(self, "weapon"))
	else
		J.GLog.p(J.Messages.get(self, "armor"))
	end

	self:useAnimation()
end

function StoneOfEnchantment:value(): number
	return 30 * self._quantity
end

function StoneOfEnchantment:energyVal(): number
	return 5 * self._quantity
end

return StoneOfEnchantment
