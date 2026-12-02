-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/InventorySpell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field initializer's anonymous WndBag.ItemSelector is made per spell in init.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Spell = J.Spell
local InventorySpell = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.InventorySpell", Spell)

function InventorySpell:init()
	Spell.init(self)
	self.preferredBag = nil

	local this = self
	local selector = Class.make(J.WndBag.ItemSelector)
	selector.textPrompt = function(_s: any): string
		return this:inventoryTitle()
	end
	selector.preferredBag = function(_s: any): any
		return this.preferredBag
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return this:usableOnItem(item)
	end
	selector.onSelect = function(_s: any, item: any)
		this:onSelectorSelect(item)
	end
	self.itemSelector = selector
end

function InventorySpell:onCast(_hero: any)
	J.GameScene.selectItem(self.itemSelector)
end

function InventorySpell:inventoryTitle(): string
	return J.Messages.get(self, "inv_title")
end

function InventorySpell:usableOnItem(_item: any): boolean
	return true
end

-- protected abstract void onItemSelected( Item item );
function InventorySpell:onItemSelected(_item: any)
	error("InventorySpell.onItemSelected is abstract")
end

-- itemSelector.onSelect(item)
function InventorySpell:onSelectorSelect(item: any)
	local Item = J.Item

	--FIXME this safety check shouldn't be necessary
	--it would be better to eliminate the curItem static variable.
	if not Class.isA(Item.curItem, InventorySpell) then
		return
	end

	if item ~= nil then
		local MagicalInfusion = J.MagicalInfusion

		--Infusion opens a separate window that can be cancelled
		--so we don't do a lot of logic here
		if not Class.isA(Item.curItem, MagicalInfusion) then
			Item.curItem = self:detach(Item.curUser.belongings.backpack)
		end

		Item.curItem:onItemSelected(item)

		if not Class.isA(Item.curItem, MagicalInfusion) then
			local curUser = Item.curUser
			curUser:spend(1)
			curUser:busy()
			curUser.sprite:operate(curUser.pos)

			J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
			J.Invisibility.dispel()

			J.Catalog.countUse(Class.of(Item.curItem))
			if J.Random.Float() < Item.curItem.talentChance then
				J.Talent.onScrollUsed(curUser, curUser.pos, Item.curItem.talentFactor, Class.of(Item.curItem))
			end
		end
	end
end

return InventorySpell
