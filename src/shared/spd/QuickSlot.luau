-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/QuickSlot.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.J)
local Class = J.Class

local QuickSlot = Class.new("com.shatteredpixel.shatteredpixeldungeon.QuickSlot")

--[[
	Slots contain objects which are also in a player's inventory. The one exception to this is when quantity is 0,
	which can happen for a stackable item that has been 'used up', these are referred to as placeholders.
]]

--note that the current max size is coded at 6, due to UI constraints, but it could be much much bigger with no issue.
QuickSlot.SIZE = 6

local PLACEHOLDERS = "placeholders"
local PLACEMENTS = "placements"

function QuickSlot:init()
	self.slots = J.JArray.new(QuickSlot.SIZE)
end

--direct array interaction methods, everything should build from these methods.
function QuickSlot:setSlot(slot: number, item: any)
	self:clearItem(item) --we don't want to allow the same item in multiple slots.
	self.slots[slot] = item
end

function QuickSlot:clearSlot(slot: number)
	self.slots[slot] = nil
end

function QuickSlot:reset()
	self.slots = J.JArray.new(QuickSlot.SIZE)
end

function QuickSlot:getItem(slot: number): any
	return self.slots[slot]
end

--utility methods, for easier use of the internal array.
function QuickSlot:getSlot(item: any): number
	for i = 0, QuickSlot.SIZE - 1 do
		if self:getItem(i) == item then
			return i
		end
	end
	return -1
end

function QuickSlot:isPlaceholder(slot: number): boolean
	return self:getItem(slot) ~= nil and self:getItem(slot):quantity() == 0
end

function QuickSlot:isNonePlaceholder(slot: number): boolean
	return self:getItem(slot) ~= nil and self:getItem(slot):quantity() > 0
end

function QuickSlot:clearItem(item: any)
	if self:contains(item) then
		self:clearSlot(self:getSlot(item))
	end
end

function QuickSlot:contains(item: any): boolean
	return self:getSlot(item) ~= -1
end

function QuickSlot:replacePlaceholder(item: any)
	for i = 0, QuickSlot.SIZE - 1 do
		if self:isPlaceholder(i) and item:isSimilar(self:getItem(i)) then
			self:setSlot(i, item)
		end
	end
end

function QuickSlot:convertToPlaceholder(item: any)
	if self:contains(item) then
		local placeholder = item:virtual()
		if placeholder == nil then
			return
		end

		for i = 0, QuickSlot.SIZE - 1 do
			if self:getItem(i) == item then
				self:setSlot(i, placeholder)
			end
		end
	end
end

function QuickSlot:randomNonePlaceholder(): any
	local result = Class.make(J.ArrayList)
	for i = 0, QuickSlot.SIZE - 1 do
		if self:getItem(i) ~= nil and not self:isPlaceholder(i) then
			result:add(self:getItem(i))
		end
	end
	return J.Random.element(result)
end

--[[
	Placements array is used as order is preserved while bundling, but exact index is not, so if we
	bundle both the placeholders (which preserves their order) and an array telling us where the placeholders are,
	we can reconstruct them perfectly.
]]

function QuickSlot:storePlaceholders(bundle: any)
	local placeholders = Class.make(J.ArrayList, QuickSlot.SIZE)
	local placements = J.JArray.new(QuickSlot.SIZE, false)

	for i = 0, QuickSlot.SIZE - 1 do
		if self:isPlaceholder(i) then
			placeholders:add(self:getItem(i))
			placements[i] = true
		end
	end
	bundle:put(PLACEHOLDERS, placeholders)
	bundle:put(PLACEMENTS, placements)
end

function QuickSlot:restorePlaceholders(bundle: any)
	local placeholders = bundle:getCollection(PLACEHOLDERS)
	local placements = bundle:getBooleanArray(PLACEMENTS)

	local i = 0
	for _, item in placeholders do
		while not placements[i] do
			i += 1
		end
		self:setSlot(i, item)
		i += 1
	end
end

return QuickSlot
