-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/LootIndicator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The slot is an anonymous ItemSlot: an ItemSlot made with its overrides on it
-- (Class.makeWith, docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Tag = J.Tag
local LootIndicator = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.LootIndicator", Tag)

function LootIndicator:init()
	Tag.init(self, 0x185898)
	self.lastItem = nil
	self.lastQuantity = 0

	self:setSize(Tag.SIZE, Tag.SIZE)

	self.visible = false
end

function LootIndicator:createChildren()
	Tag.createChildren(self)

	local indicator = self
	local SPDAction = J.SPDAction
	self.slot = Class.makeWith(J.ItemSlot, {
		onPointerDown = function(_slot: any)
			if J.Dungeon.hero._ready then
				indicator:brightnessWithColor(1.5)
			end
		end,
		onPointerUp = function(_slot: any)
			if J.Dungeon.hero._ready then
				indicator:brightnessWithColor(1)
			end
		end,
		onClick = function(_slot: any)
			indicator:onClick()
			local hero = J.Dungeon.hero
			if hero._ready and hero:handle(hero.pos) then
				hero:next()
			end
		end,
		keyAction = function(_slot: any): any
			return SPDAction.TAG_LOOT
		end,
		secondaryTooltipAction = function(_slot: any): any
			return SPDAction.WAIT_OR_PICKUP
		end,
	})
	self.slot:showExtraInfo(false)
	self:add(self.slot)
end

function LootIndicator:layout()
	Tag.layout(self)

	local slot, SIZE = self.slot, Tag.SIZE
	if not self.flipped then
		slot:setRect(self.x, self.y, SIZE, self._height)
		slot:setMargins(2, 2, 0, 2)
	else
		slot:setRect(self.x + (self:width() - SIZE), self.y, SIZE, self._height)
		slot:setMargins(0, 2, 2, 2)
	end
end

function LootIndicator:update()
	local Dungeon = J.Dungeon
	local hero = Dungeon.hero
	if hero._ready then
		local heap = Dungeon.level.heaps:get(hero.pos)
		if heap ~= nil then
			local Type, ItemSlot = J.Heap.Type, J.ItemSlot
			local item = if heap.type == Type.CHEST
				then ItemSlot.CHEST
				elseif heap.type == Type.LOCKED_CHEST then ItemSlot.LOCKED_CHEST
				elseif heap.type == Type.CRYSTAL_CHEST then ItemSlot.CRYSTAL_CHEST
				elseif heap.type == Type.TOMB then ItemSlot.TOMB
				elseif heap.type == Type.SKELETON then ItemSlot.SKELETON
				elseif heap.type == Type.REMAINS then ItemSlot.REMAINS
				else heap:peek()
			if item ~= self.lastItem or item:quantity() ~= self.lastQuantity then
				self.lastItem = item
				self.lastQuantity = item:quantity()

				self.slot:item(item)
				self:flash()
			end
			self.visible = true
		else
			self.lastItem = nil
			self.visible = false
		end
	end

	self.slot:enable(self.visible and hero._ready)

	Tag.update(self)
end

return LootIndicator
