-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/ItemStatusHandler.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The two constructors are one init: with a bundle it restores, as ItemStatusHandler(items,
-- labelImages, bundle) does. contains, image, label, isKnown and know take an item or a class, as
-- the original's overloads do.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local ItemStatusHandler = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.ItemStatusHandler")

local PFX_LABEL = "_label"
local PFX_KNOWN = "_known"

-- an item's class, or the class itself
local function classOf(x: any): any
	if rawget(x, "__fullName") ~= nil then
		return x
	end
	return Class.of(x)
end

local function simpleName(cls: any): string
	return cls.__name
end

-- the private restore(bundle, labelsLeft)
local function restore(self: any, bundle: any, labelsLeft: any)
	local unlabelled = Class.make(J.ArrayList)

	local items = self.items
	for i = 0, items.length - 1 do
		local item = items[i]
		local itemName = simpleName(item)

		if bundle:contains(itemName .. PFX_LABEL) then
			local label = bundle:getString(itemName .. PFX_LABEL)
			self.itemLabels:put(item, label)
			labelsLeft:remove(label)

			if bundle:getBoolean(itemName .. PFX_KNOWN) then
				self._known:add(item)
			end
		else
			unlabelled:add(items[i])
		end
	end

	local Random = J.Random
	for _, item in unlabelled do
		local itemName = simpleName(item)

		local index = Random.Int(labelsLeft:size())

		self.itemLabels:put(item, labelsLeft:get(index))
		labelsLeft:removeAt(index)

		if bundle:contains(itemName .. PFX_KNOWN) and bundle:getBoolean(itemName .. PFX_KNOWN) then
			self._known:add(item)
		end
	end
end

-- ItemStatusHandler(items, labelImages) and ItemStatusHandler(items, labelImages, bundle)
function ItemStatusHandler:init(items: any, labelImages: any, bundle: any?)
	self.items = items

	self.itemLabels = Class.make(J.LinkedHashMap)
	self.labelImages = Class.make(J.LinkedHashMap, labelImages)
	self._known = Class.make(J.LinkedHashSet)

	if bundle ~= nil then
		local allLabels = Class.make(J.ArrayList, labelImages:keySet())

		restore(self, bundle, allLabels)
		return
	end

	local labelsLeft = Class.make(J.ArrayList, labelImages:keySet())

	local Random = J.Random
	for i = 0, items.length - 1 do
		local item = items[i]

		local index = Random.Int(labelsLeft:size())

		self.itemLabels:put(item, labelsLeft:get(index))
		labelsLeft:removeAt(index)
	end
end

function ItemStatusHandler:save(bundle: any)
	local items = self.items
	for i = 0, items.length - 1 do
		local itemName = simpleName(items[i])
		bundle:put(itemName .. PFX_LABEL, self.itemLabels:get(items[i]))
		bundle:put(itemName .. PFX_KNOWN, self._known:contains(items[i]))
	end
end

function ItemStatusHandler:saveSelectively(bundle: any, itemsToSave: any)
	local items = J.Arrays.asList(self.items)
	for _, item in itemsToSave do
		if items:contains(Class.of(item)) then
			local cls = items:get(items:indexOf(Class.of(item)))
			local itemName = simpleName(cls)
			bundle:put(itemName .. PFX_LABEL, self.itemLabels:get(cls))
			bundle:put(itemName .. PFX_KNOWN, self._known:contains(cls))
		end
	end
end

function ItemStatusHandler:saveClassesSelectively(bundle: any, clsToSave: any)
	local items = J.Arrays.asList(self.items)
	for _, cls in clsToSave do
		if items:contains(cls) then
			local toSave = items:get(items:indexOf(cls))
			local itemName = simpleName(toSave)
			bundle:put(itemName .. PFX_LABEL, self.itemLabels:get(toSave))
			bundle:put(itemName .. PFX_KNOWN, self._known:contains(toSave))
		end
	end
end

-- contains(item) and contains(itemCls)
function ItemStatusHandler:contains(x: any): boolean
	local cls = classOf(x)
	for _, i in self.items do
		if cls == i then
			return true
		end
	end
	return false
end

-- image(item) and image(itemCls)
function ItemStatusHandler:image(x: any): number
	return self.labelImages:get(self:label(x))
end

-- label(item) and label(itemCls)
function ItemStatusHandler:label(x: any): string
	return self.itemLabels:get(classOf(x))
end

-- isKnown(item) and isKnown(itemCls)
function ItemStatusHandler:isKnown(x: any): boolean
	return self._known:contains(classOf(x))
end

-- know(item) and know(itemCls)
function ItemStatusHandler:know(x: any)
	self._known:add(classOf(x))
end

function ItemStatusHandler:known(): any
	return self._known
end

function ItemStatusHandler:unknown(): any
	local result = Class.make(J.LinkedHashSet)
	for _, i in self.items do
		if not self._known:contains(i) then
			result:add(i)
		end
	end
	return result
end

return ItemStatusHandler
