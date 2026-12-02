-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/InventoryScroll.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static identifiedByUse is InventoryScroll.identifiedByUse.
--
-- The inner window WndConfirmCancel (a non-static inner class extending WndOptions) is
-- `InventoryScroll.WndConfirmCancel`, marked Class.inner and made with its scroll first (Java's
-- InventoryScroll.this); the class is made by the static initializer, as WndOptions is not this
-- module's superclass.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Scroll = J.Scroll
local InventoryScroll = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.InventoryScroll", Scroll)

InventoryScroll.identifiedByUse = false

-- new WndBag.ItemSelector(){...}: an instance of the class once the windows package is ported
local function newItemSelector(): any
	local WndBag = J.WndBag
	return Class.make(WndBag.ItemSelector)
end

function InventoryScroll:init()
	Scroll.init(self)
	self.preferredBag = nil

	local this = self
	local selector = newItemSelector()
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
		local Item = J.Item

		--FIXME this safety check shouldn't be necessary
		--it would be better to eliminate the curItem static variable.
		if not Class.isA(Item.curItem, InventoryScroll) then
			return
		end

		local ScrollOfUpgrade = J.ScrollOfUpgrade
		if item ~= nil then
			--SoU opens a separate window that can be cancelled
			--so we don't do a lot of logic here
			if not InventoryScroll.identifiedByUse and not Class.isA(Item.curItem, ScrollOfUpgrade) then
				Item.curItem = this:detach(Item.curUser.belongings.backpack)
			end
			Item.curItem:onItemSelected(item)

			if not Class.isA(Item.curItem, ScrollOfUpgrade) then
				Item.curItem:readAnimation()
				J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
			end
		elseif InventoryScroll.identifiedByUse and not Item.curItem.anonymous then
			Item.curItem:confirmCancelation()
		elseif Item.curItem.anonymous then
			Item.curUser:spendAndNext(Scroll.TIME_TO_READ)
		end
	end
	self.itemSelector = selector
end

function InventoryScroll:doRead()
	local Item = J.Item
	if not self:isKnown() then
		self:identify()
		Item.curItem = self:detach(Item.curUser.belongings.backpack)
		InventoryScroll.identifiedByUse = true
	else
		InventoryScroll.identifiedByUse = false
	end

	J.GameScene.selectItem(self.itemSelector)
end

function InventoryScroll:confirmCancelation()
	J.GameScene.show(Class.make(InventoryScroll.WndConfirmCancel, self))
end

-- ---------------- WndConfirmCancel ----------------

function InventoryScroll.__clinit()
	local WndOptions = J.WndOptions
	local WndConfirmCancel = Class.inner(
		Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.InventoryScroll$WndConfirmCancel", WndOptions)
	)
	InventoryScroll.WndConfirmCancel = WndConfirmCancel

	function WndConfirmCancel:init(outer: any)
		self.outer = outer
		local Messages = J.Messages
		WndOptions.init(
			self,
			Class.make(J.ItemSprite, outer),
			Messages.titleCase(outer:name()),
			Messages.get(outer, "warning"),
			Messages.get(outer, "yes"),
			Messages.get(outer, "no")
		)
	end

	function WndConfirmCancel:onSelect(index: number)
		if index == 0 then
			J.Item.curUser:spendAndNext(Scroll.TIME_TO_READ)
			InventoryScroll.identifiedByUse = false
		elseif index == 1 then
			J.GameScene.selectItem(self.outer.itemSelector)
		end
	end

	function WndConfirmCancel:onBackPressed() end

	function WndConfirmCancel:getItemSelector(): any
		return self.outer.itemSelector
	end
end

function InventoryScroll:inventoryTitle(): string
	return J.Messages.get(self, "inv_title")
end

function InventoryScroll:usableOnItem(_item: any): boolean
	return true
end

-- protected abstract void onItemSelected( Item item );
function InventoryScroll:onItemSelected(_item: any)
	error("abstract method InventoryScroll.onItemSelected called on " .. tostring(Class.of(self)), 2)
end

return InventoryScroll
