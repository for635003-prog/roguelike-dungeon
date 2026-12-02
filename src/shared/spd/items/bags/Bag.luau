-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bags/Bag.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Iterable<Item>: `for _, item in bag do` walks the bag's items and, after each bag among them,
-- that bag's items, as the original's ItemIterator does. The private ItemIterator itself (with
-- its remove) is `bag:iterator()`.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Bag = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bags.Bag", Item)

Bag.AC_OPEN = "OPEN"

function Bag:init()
	Item.init(self)
	self._image = 11

	self._defaultAction = Bag.AC_OPEN

	self.unique = true

	self.owner = nil

	self.items = Class.make(J.ArrayList)

	--if an item is being quick-used from the bag, the bag should take on its targeting properties
	self.quickUseItem = nil

	--temp variable so that bags can load contents even with lost inventory debuff
	self.loading = false
end

function Bag:capacity(): number
	return 20 -- default container size
end

function Bag:targetingPos(user: any, dst: number): number
	if self.quickUseItem ~= nil then
		return self.quickUseItem:targetingPos(user, dst)
	else
		return Item.targetingPos(self, user, dst)
	end
end

function Bag:execute(hero: any, action: string?)
	self.quickUseItem = nil

	Item.execute(self, hero, action)

	if action == Bag.AC_OPEN and not self.items:isEmpty() then
		J.GameScene.show(Class.make(J.WndQuickBag, self))
	end
end

function Bag:collect(container: any?): boolean
	if container == nil then
		return Item.collect(self)
	end

	self:grabItems(container)

	--if there are any quickslot placeholders that match items in this bag, assign them
	local quickslot = J.Dungeon.quickslot
	for _, item in self.items do
		quickslot:replacePlaceholder(item)
	end

	if Item.collect(self, container) then
		self.owner = container.owner

		J.Badges.validateAllBagsBought(self)

		return true
	else
		return false
	end
end

function Bag:onDetach()
	self.owner = nil
	local quickslot = J.Dungeon.quickslot
	for _, item in self.items do
		quickslot:clearItem(item)
	end
	Item.updateQuickslot()
end

-- grabItems(), and grabItems(container)
function Bag:grabItems(container: any?)
	if container == nil then
		local owner = self.owner
		if owner ~= nil and Class.isA(owner, J.Hero) and self ~= owner.belongings.backpack then
			self:grabItems(owner.belongings.backpack)
		end
		return
	end

	local quickslot = J.Dungeon.quickslot
	for _, item in container.items:toArray() do
		if self:canHold(item) then
			local slot = quickslot:getSlot(item)
			item:detachAll(container)
			if not item:collect(self) then
				item:collect(container)
			end
			if slot ~= -1 then
				quickslot:setSlot(slot, item)
			end
		end
	end
end

function Bag:isUpgradable(): boolean
	return false
end

function Bag:isIdentified(): boolean
	return true
end

function Bag:clear()
	self.items:clear()
end

function Bag:resurrect()
	for _, item in self.items:toArray() do
		if not item.unique then
			self.items:remove(item)
		end
	end
end

local ITEMS = "inventory"

function Bag:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	bundle:put(ITEMS, self.items)
end

function Bag:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)

	self.loading = true
	for _, item in bundle:getCollection(ITEMS) do
		if item ~= nil then
			if not item:collect(self) then
				--force-add the item if necessary, such as if its item category changed after an update
				self.items:add(item)
			end
		end
	end
	self.loading = false
end

function Bag:contains(item: any): boolean
	for _, i in self.items do
		if i == item then
			return true
		elseif Class.isA(i, Bag) and i:contains(item) then
			return true
		end
	end
	return false
end

function Bag:canHold(item: any): boolean
	if
		not self.loading
		and self.owner ~= nil
		and self.owner:buff(J.LostInventory) ~= nil
		and not item:keptThroughLostInventory()
	then
		return false
	end

	if self.items:contains(item) or Class.isA(item, Bag) or self.items:size() < self:capacity() then
		return true
	elseif item.stackable then
		for _, i in self.items do
			if item:isSimilar(i) then
				return true
			end
		end
	end
	return false
end

-- the original's private ItemIterator
function Bag:iterator(): any
	local bag = self
	local index = 0
	local nested: any = nil
	local it = {}
	function it.hasNext(_): boolean
		if nested ~= nil then
			return nested:hasNext() or index < bag.items:size()
		else
			return index < bag.items:size()
		end
	end
	function it.next(_): any
		if nested ~= nil and nested:hasNext() then
			return nested:next()
		else
			nested = nil

			local item = bag.items:get(index)
			index += 1
			if Class.isA(item, Bag) then
				nested = item:iterator()
			end

			return item
		end
	end
	function it.remove(_)
		if nested ~= nil then
			nested:remove()
		else
			bag.items:removeAt(index)
		end
	end
	return it
end

Bag.__iter = function(self: any)
	local it = self:iterator()
	local i = -1
	return function(): (number?, any)
		if it:hasNext() then
			i += 1
			return i, it:next()
		end
		return nil, nil
	end
end

return Bag
