-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/QuickSlotButton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static `instance` (an array of QuickSlot.SIZE) and the statics targetingSlot,
-- lastTarget and lastVisible are fields of the class. The slot is an anonymous ItemSlot
-- (Class.makeWith, docs/PORTING.md section 3). Overloads that are one function here: set(item) and
-- set(slotNum, item), told apart by the argument count; autoAim(target) and autoAim(target, item);
-- the static useTargeting(idx) and the private useTargeting() are
-- `QuickSlotButton.useTargeting(idx)` and `self:useTargetingSlot()`. WndKeyBindings' text is asked
-- for by its full key.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Button = J.Button
local QuickSlotButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.QuickSlotButton", Button)

QuickSlotButton.targetingSlot = -1
QuickSlotButton.lastTarget = nil :: any

function QuickSlotButton.__clinit()
	QuickSlotButton.instance = J.JArray.new(J.QuickSlot.SIZE, nil)
	QuickSlotButton.lastVisible = QuickSlotButton.instance.length
end

local function cancel(): boolean
	return J.GameScene.cancel()
end

-- Luau's select, which the original's private select(slotNum) below hides in this module
local selectArgs = select

-- selene: allow(shadowing)
local function select(slotNum: number): any
	return J.Dungeon.quickslot:getItem(slotNum)
end

-- new WndBag.ItemSelector(){...}: an instance of the class once the windows package is ported
local function newItemSelector(): any
	local WndBag = J.WndBag
	return Class.make(WndBag.ItemSelector)
end

function QuickSlotButton:init(slotNum: number)
	self.slotNum = slotNum
	Button.init(self)

	local this = self
	local selector = newItemSelector()
	selector.textPrompt = function(_s: any): string
		return J.Messages.get(QuickSlotButton, "select_item")
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return item:defaultAction() ~= nil
	end
	selector.onSelect = function(_s: any, item: any)
		if item ~= nil then
			QuickSlotButton.set(this.slotNum, item)
		end
	end
	self.itemSelector = selector

	self.slotNum = slotNum
	self:item(select(slotNum))

	QuickSlotButton.instance[slotNum] = self
end

function QuickSlotButton:destroy()
	Button.destroy(self)

	QuickSlotButton.reset()
end

function QuickSlotButton.reset()
	QuickSlotButton.instance = J.JArray.new(J.QuickSlot.SIZE, nil)

	QuickSlotButton.lastTarget = nil
	QuickSlotButton.targetingSlot = -1
end

function QuickSlotButton:createChildren()
	Button.createChildren(self)

	local this = self
	self.slot = Class.makeWith(J.ItemSlot, {
		onClick = function(_slot: any)
			local Dungeon = J.Dungeon
			local hero = Dungeon.hero
			if not hero:isAlive() or not hero._ready then
				return
			end
			local slotNum = this.slotNum
			if QuickSlotButton.targetingSlot == slotNum and QuickSlotButton.lastTarget ~= nil then
				local cell = QuickSlotButton.autoAim(QuickSlotButton.lastTarget, select(slotNum))

				if cell ~= -1 then
					J.GameScene.handleCell(cell)
				else
					--couldn't auto-aim, just target the position and hope for the best.
					J.GameScene.handleCell(QuickSlotButton.lastTarget.pos)
				end
			else
				local item = select(slotNum)
				if hero.belongings:contains(item) and not cancel() then
					J.GameScene.centerNextWndOnInvPane()
					item:execute(hero)
					if item.usesTargeting then
						this:useTargetingSlot()
					end
				end
			end
		end,
		onRightClick = function(_slot: any)
			this:onLongClick()
		end,
		onMiddleClick = function(slot: any)
			slot:onClick()
		end,
		keyAction = function(_slot: any): any
			return this:keyAction()
		end,
		secondaryTooltipAction = function(_slot: any): any
			return this:secondaryTooltipAction()
		end,
		onLongClick = function(_slot: any): boolean
			return this:onLongClick()
		end,
		onPointerDown = function(slot: any)
			slot.sprite:lightness(J.Jm.f32(0.7))
		end,
		onPointerUp = function(slot: any)
			slot.sprite:resetColor()
		end,
		hoverText = function(slot: any): string?
			if slot._item == nil then
				local Messages = J.Messages
				return Messages.titleCase(Messages.get(J.WndKeyBindings, "quickslot_" .. (this.slotNum + 1)))
			else
				return J.ItemSlot.hoverText(slot)
			end
		end,
	})
	self.slot:showExtraInfo(false)
	self:add(self.slot)

	local Icons = J.Icons
	self.crossB = Icons.get(Icons.TARGET)
	self.crossB.visible = false
	self:add(self.crossB)

	self.crossM = Class.make(J.Image)
	self.crossM:copy(self.crossB)
end

function QuickSlotButton:layout()
	Button.layout(self)

	self.slot:fill(self)

	local crossB = self.crossB
	crossB.x = self.x + (self._width - crossB._width) / 2
	crossB.y = self.y + (self._height - crossB._height) / 2
	J.PixelScene.align(crossB)
end

function QuickSlotButton:alpha(value: number)
	self.slot:alpha(value)
end

function QuickSlotButton:update()
	Button.update(self)

	local lastTarget = QuickSlotButton.lastTarget
	if QuickSlotButton.targetingSlot ~= -1 and lastTarget ~= nil and lastTarget.sprite ~= nil then
		self.crossM:point(lastTarget.sprite:center(self.crossM))
	end
end

function QuickSlotButton:keyAction(): any
	local SPDAction = J.SPDAction
	local slotNum = self.slotNum
	if slotNum == 0 then
		return SPDAction.QUICKSLOT_1
	elseif slotNum == 1 then
		return SPDAction.QUICKSLOT_2
	elseif slotNum == 2 then
		return SPDAction.QUICKSLOT_3
	elseif slotNum == 3 then
		return SPDAction.QUICKSLOT_4
	elseif slotNum == 4 then
		return SPDAction.QUICKSLOT_5
	elseif slotNum == 5 then
		return SPDAction.QUICKSLOT_6
	else
		return Button.keyAction(self)
	end
end

function QuickSlotButton:secondaryTooltipAction(): any
	return J.SPDAction.QUICKSLOT_SELECTOR
end

function QuickSlotButton:hoverText(): string?
	if self.slot._item == nil then
		local Messages = J.Messages
		return Messages.titleCase(Messages.get(J.WndKeyBindings, "quickslot_" .. (self.slotNum + 1)))
	else
		return Button.hoverText(self)
	end
end

function QuickSlotButton:onClick()
	if J.Dungeon.hero._ready and not cancel() then
		J.GameScene.selectItem(self.itemSelector)
	end
end

function QuickSlotButton:onRightClick()
	self:onClick()
end

function QuickSlotButton:onMiddleClick()
	self:onClick()
end

function QuickSlotButton:onLongClick(): boolean
	self:onClick()
	return true
end

-- set(Item item) and set(int slotNum, Item item)
function QuickSlotButton.set(a: any, b: any?)
	if type(a) ~= "number" then
		local item = a
		for i = 0, QuickSlotButton.lastVisible - 1 do
			if select(i) == nil or select(i) == item then
				QuickSlotButton.set(i, item)
				return
			end
		end
		QuickSlotButton.set(0, item)
		return
	end

	local slotNum, item = a, b
	local Dungeon, Statistics, Actor = J.Dungeon, J.Statistics, J.Actor
	Dungeon.quickslot:setSlot(slotNum, item)
	J.Item.updateQuickslot()

	--Remember if the player adds the waterskin as one of their first actions.
	if Statistics.duration + Actor.now() <= 10 then
		local containsWaterskin = false
		for i = 0, QuickSlotButton.instance.length - 1 do
			if Class.isA(select(i), J.Waterskin) then
				containsWaterskin = true
			end
		end
		if containsWaterskin then
			J.SPDSettings.quickslotWaterskin(true)
		end
	end
end

function QuickSlotButton:item(item: any)
	self.slot:item(item)
	self:enableSlot()
end

function QuickSlotButton:enable(value: boolean)
	self.active = value
	if value then
		self:enableSlot()
	else
		self.slot:enable(false)
	end
end

function QuickSlotButton:enableSlot()
	local Dungeon = J.Dungeon
	local slotNum = self.slotNum
	self.slot:enable(
		Dungeon.quickslot:isNonePlaceholder(slotNum)
			and (
				not Dungeon.hero.belongings:lostInventory()
				or Dungeon.quickslot:getItem(slotNum):keptThroughLostInventory()
			)
	)
end

function QuickSlotButton:slotMargins(left: number, top: number, right: number, bottom: number)
	self.slot:setMargins(left, top, right, bottom)
end

-- the static useTargeting(int idx)
function QuickSlotButton.useTargeting(idx: number)
	QuickSlotButton.instance[idx]:useTargetingSlot()
end

-- the private useTargeting()
function QuickSlotButton:useTargetingSlot()
	local lastTarget = QuickSlotButton.lastTarget
	local Dungeon, Actor, Char = J.Dungeon, J.Actor, J.Char
	if
		lastTarget ~= nil
		and Actor.chars():contains(lastTarget)
		and lastTarget:isAlive()
		and lastTarget.alignment ~= Char.Alignment.ALLY
		and Dungeon.level.heroFOV[lastTarget.pos]
	then
		QuickSlotButton.targetingSlot = self.slotNum
		local sprite = lastTarget.sprite

		if sprite.parent ~= nil then
			sprite.parent:addToFront(self.crossM)
			self.crossM:point(sprite:center(self.crossM))
		end

		self.crossB:point(self.slot.sprite:center(self.crossB))
		self.crossB.visible = true
	else
		QuickSlotButton.lastTarget = nil
		QuickSlotButton.targetingSlot = -1
	end
end

-- autoAim(Char target) uses generic projectile logic (a plain Item); autoAim(target, item), told
-- apart by the argument count (a null item is the second form, as in Java)
--FIXME: this is currently very expensive, should either optimize ballistica or this, or both
function QuickSlotButton.autoAim(target: any, ...: any): number
	--will use generic projectile logic if no item is specified
	local item: any = if selectArgs("#", ...) == 0 then Class.make(J.Item) else ...
	local Dungeon, PathFinder, BArray = J.Dungeon, J.PathFinder, J.BArray
	local hero = Dungeon.hero
	if hero == nil or target == nil then
		return -1
	end

	--first try to directly target
	if item:targetingPos(hero, target.pos) == target.pos then
		return target.pos
	end

	--Otherwise pick nearby tiles to try and 'angle' the shot, auto-aim basically.
	PathFinder.buildDistanceMap(target.pos, BArray.not_(J.JArray.new(Dungeon.level:length(), false), nil), 2)
	local distance = PathFinder.distance
	for i = 0, distance.length - 1 do
		if distance[i] < J.Jm.INT_MAX and item:targetingPos(hero, i) == target.pos then
			return i
		end
	end

	--couldn't find a cell, give up.
	return -1
end

function QuickSlotButton.refresh()
	local instance = QuickSlotButton.instance
	for i = 0, instance.length - 1 do
		if instance[i] ~= nil then
			instance[i]:item(select(i))
			instance[i]:enable(instance[i].active)
		end
	end
	local Toolbar = J.Toolbar
	if Toolbar.SWAP_INSTANCE ~= nil then
		Toolbar.SWAP_INSTANCE:updateVisuals()
	end
	--Remember if the player removes the waterskin as one of their first actions.
	if J.Statistics.duration + J.Actor.now() <= 10 then
		local containsWaterskin = false
		for i = 0, instance.length - 1 do
			if Class.isA(select(i), J.Waterskin) then
				containsWaterskin = true
			end
		end
		if not containsWaterskin then
			J.SPDSettings.quickslotWaterskin(false)
		end
	end
end

function QuickSlotButton.target(target: any)
	local Char = J.Char
	if target ~= nil and target.alignment ~= Char.Alignment.ALLY and not Char.hasProp(target, Char.Property.OBJECT) then
		QuickSlotButton.lastTarget = target

		J.TargetHealthIndicator.instance:target(target)
		J.InventoryPane.lastTarget = target
	end
end

function QuickSlotButton.cancel()
	if QuickSlotButton.targetingSlot ~= -1 then
		local instance = QuickSlotButton.instance
		for i = 0, instance.length - 1 do
			local btn = instance[i]
			btn.crossB.visible = false
			btn.crossM:remove()
			QuickSlotButton.targetingSlot = -1
		end
	end
end

return QuickSlotButton
