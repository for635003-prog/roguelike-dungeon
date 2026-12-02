-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Toolbar.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The buttons are anonymous Tools and Buttons (Class.makeWith, docs/PORTING.md section 3; the
-- inventory tool overrides createChildren, which the constructor calls). The nested classes are
-- `Toolbar.Tool`, `Toolbar.QuickslotTool`, `Toolbar.SlotSwapTool` and `Toolbar.PickedUpItem`, the
-- enum `Toolbar.Mode`. Tool's field `icon` shares its name with icon(x, y, w, h): it is `_icon`.
-- The static `informer` (a CellSelector.Listener) is `Toolbar.getInformer()`, made on first use.
-- The anonymous RadialMenus and WndBag.ItemSelectors are made with their overrides on them.
-- WndKeyBindings' texts are asked for by their full keys.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local Toolbar = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Toolbar", Component)

Toolbar.instance = nil :: any

Toolbar.Mode = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.ui.Toolbar$Mode", {
	"SPLIT",
	"GROUP",
	"CENTER",
})

Toolbar.swappedQuickslots = false
Toolbar.SWAP_INSTANCE = nil :: any

local function cancel(): boolean
	return J.GameScene.cancel()
end

local function gameScene(): any
	return J.GameScene
end

-- new WndBag.ItemSelector(){...}: an instance of the class once the windows package is ported
local function newItemSelector(): any
	local WndBag = J.WndBag
	return Class.make(WndBag.ItemSelector)
end

-- Messages.get(WndKeyBindings.class, key)
local function keyText(key: string): string
	return J.Messages.get(J.WndKeyBindings, key)
end

local informer: any = nil
function Toolbar.getInformer(): any
	if informer == nil then
		informer = Class.make(J.CellSelector.Listener)
		informer.onSelect = function(_l: any, cell: number?)
			if Toolbar.instance ~= nil then
				Toolbar.instance.examining = false
				gameScene().examineCell(cell)
			end
		end
		informer.prompt = function(_l: any): string
			return J.Messages.get(Toolbar, "examine_prompt")
		end
	end
	return informer
end

function Toolbar:init()
	Component.init(self)
	self.lastEnabled = true
	self.examining = false

	Toolbar.instance = self

	self._height = self.btnInventory:height()
end

function Toolbar:destroy()
	Component.destroy(self)
	if Toolbar.instance == self then
		Toolbar.instance = nil
	end
end

-- the hidden button for the quickslot selector keybind: a radial menu of the six quickslots
local function quickslotSelectorClick(_toolbar: any)
	local QuickSlotButton, Dungeon, Messages = J.QuickSlotButton, J.Dungeon, J.Messages
	if QuickSlotButton.targetingSlot ~= -1 then
		local cell = QuickSlotButton.autoAim(
			QuickSlotButton.lastTarget,
			Dungeon.quickslot:getItem(QuickSlotButton.targetingSlot)
		)

		if cell ~= -1 then
			gameScene().handleCell(cell)
		else
			--couldn't auto-aim, just target the position and hope for the best.
			gameScene().handleCell(QuickSlotButton.lastTarget.pos)
		end
		return
	end

	if Dungeon.hero ~= nil and Dungeon.hero._ready and not cancel() then
		local ItemSprite, KeyBindings, GameAction, SPDAction = J.ItemSprite, J.KeyBindings, J.GameAction, J.SPDAction
		local slotNames = J.JArray.new(6, nil)
		local slotIcons = J.JArray.new(6, nil)
		for i = 0, 5 do
			local item = Dungeon.quickslot:getItem(i)

			if
				item ~= nil
				and not Dungeon.quickslot:isPlaceholder(i)
				and (not Dungeon.hero.belongings:lostInventory() or item:keptThroughLostInventory())
			then
				slotNames[i] = Messages.titleCase(item:name())
				slotIcons[i] = Class.make(ItemSprite, item)
			else
				slotNames[i] = Messages.get(Toolbar, "quickslot_assign")
				slotIcons[i] = Class.make(ItemSprite, J.ItemSpriteSheet.SOMETHING)
			end
		end

		local info = ""
		if J.ControllerHandler.controllerActive then
			info ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.LEFT_CLICK, true)) .. ": " .. Messages.get(
				Toolbar,
				"quickslot_select"
			) .. "\n"
			info ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.RIGHT_CLICK, true)) .. ": " .. Messages.get(
				Toolbar,
				"quickslot_assign"
			) .. "\n"
			info ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.BACK, true)) .. ": " .. Messages.get(
				Toolbar,
				"quickslot_cancel"
			)
		else
			info ..= keyText(SPDAction.LEFT_CLICK:name()) .. ": " .. Messages.get(Toolbar, "quickslot_select") .. "\n"
			info ..= keyText(SPDAction.RIGHT_CLICK:name()) .. ": " .. Messages.get(Toolbar, "quickslot_assign") .. "\n"
			info ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.BACK, false)) .. ": " .. Messages.get(
				Toolbar,
				"quickslot_cancel"
			)
		end

		local RadialMenu = J.RadialMenu
		J.Game.scene():addToFront(Class.makeWith(RadialMenu, {
			onSelect = function(menu: any, idx: number, alt: boolean)
				local item = Dungeon.quickslot:getItem(idx)

				if
					item == nil
					or Dungeon.quickslot:isPlaceholder(idx)
					or (Dungeon.hero.belongings:lostInventory() and not item:keptThroughLostInventory())
					or alt
				then
					--TODO would be nice to use a radial menu for this too
					-- Also a bunch of code could be moved out of here into subclasses of RadialMenu
					local selector = newItemSelector()
					selector.textPrompt = function(_s: any): string
						return Messages.get(QuickSlotButton, "select_item")
					end
					selector.itemSelectable = function(_s: any, it: any): boolean
						return it:defaultAction() ~= nil
					end
					selector.onSelect = function(_s: any, it: any)
						if it ~= nil then
							QuickSlotButton.set(idx, it)
						end
					end
					gameScene().selectItem(selector)
				else
					item:execute(Dungeon.hero)
					if item.usesTargeting then
						QuickSlotButton.useTargeting(idx)
					end
				end
				RadialMenu.onSelect(menu, idx, alt)
			end,
		}, Messages.get(Toolbar, "quickslot_prompt"), info, slotNames, slotIcons))
	end
end

-- the hidden button for the inventory selector keybind (below)
local inventorySelectorClick: (toolbar: any) -> ()

function Toolbar:createChildren()
	local toolbar = self
	local Button, SPDAction, Dungeon, Messages = J.Button, J.SPDAction, J.Dungeon, J.Messages

	self.btnSwap = Class.make(Toolbar.SlotSwapTool, 128, 0, 21, 23)
	self:add(self.btnSwap)

	self.btnQuick = J.JArray.new(J.QuickSlot.SIZE, nil)
	for i = 0, self.btnQuick.length - 1 do
		self.btnQuick[i] = Class.make(Toolbar.QuickslotTool, 64, 0, 22, 24, i)
		self:add(self.btnQuick[i])
	end

	--hidden button for quickslot selector keybind
	self:add(Class.makeWith(Button, {
		onClick = function(_button: any)
			quickslotSelectorClick(toolbar)
		end,
		keyAction = function(_button: any): any
			if toolbar.btnWait.active then
				return SPDAction.QUICKSLOT_SELECTOR
			else
				return nil
			end
		end,
	}))

	self.btnWait = Class.makeWith(Toolbar.Tool, {
		onClick = function(_tool: any)
			if Dungeon.hero ~= nil and Dungeon.hero._ready and not cancel() then
				toolbar.examining = false
				Dungeon.hero:rest(false)
			end
		end,
		keyAction = function(_tool: any): any
			return SPDAction.WAIT
		end,
		secondaryTooltipAction = function(_tool: any): any
			return SPDAction.WAIT_OR_PICKUP
		end,
		hoverText = function(_tool: any): string?
			return Messages.titleCase(keyText("wait"))
		end,
		onLongClick = function(_tool: any): boolean
			if Dungeon.hero ~= nil and Dungeon.hero._ready and not cancel() then
				toolbar.examining = false
				Dungeon.hero:rest(true)
			end
			return true
		end,
	}, 24, 0, 20, 26)
	self:add(self.btnWait)

	self.btnWait:icon(176, 0, 16, 16)

	--hidden button for rest keybind
	self:add(Class.makeWith(Button, {
		onClick = function(_button: any)
			if Dungeon.hero ~= nil and Dungeon.hero._ready and not cancel() then
				toolbar.examining = false
				Dungeon.hero:rest(true)
			end
		end,
		keyAction = function(_button: any): any
			if toolbar.btnWait.active then
				return SPDAction.REST
			else
				return nil
			end
		end,
	}))

	--hidden button for wait / pickup keybind
	self:add(Class.makeWith(Button, {
		onClick = function(_button: any)
			local hero = Dungeon.hero
			if hero ~= nil and hero._ready and not cancel() then
				hero.waitOrPickup = true
				if (Dungeon.level.heaps:get(hero.pos) ~= nil or hero:canSelfTrample()) and hero:handle(hero.pos) then
					--trigger hold fast and patient strike here, even if the hero didn't specifically wait
					local Talent, Buff = J.Talent, J.Buff
					if hero:hasTalent(Talent.HOLD_FAST) then
						Buff.affect(hero, J.HoldFast).pos = hero.pos
					end
					if hero:hasTalent(Talent.PATIENT_STRIKE) then
						Buff.affect(hero, Talent.PatientStrikeTracker).pos = hero.pos
					end
					hero:next()
				else
					toolbar.examining = false
					hero:rest(false)
				end
			end
		end,
		onLongClick = function(_button: any): boolean
			if Dungeon.hero ~= nil and Dungeon.hero._ready and not cancel() then
				toolbar.examining = false
				Dungeon.hero:rest(true)
			end
			return true
		end,
		keyAction = function(_button: any): any
			if toolbar.btnWait.active then
				return SPDAction.WAIT_OR_PICKUP
			else
				return nil
			end
		end,
	}))

	self.btnSearch = Class.makeWith(Toolbar.Tool, {
		onClick = function(_tool: any)
			if Dungeon.hero ~= nil and Dungeon.hero._ready then
				if not toolbar.examining and not cancel() then
					gameScene().selectCell(Toolbar.getInformer())
					toolbar.examining = true
				elseif toolbar.examining then
					Toolbar.getInformer():onSelect(nil)
					Dungeon.hero:search(true)
				end
			end
		end,
		keyAction = function(_tool: any): any
			return SPDAction.EXAMINE
		end,
		hoverText = function(_tool: any): string?
			return Messages.titleCase(keyText("examine"))
		end,
		onLongClick = function(_tool: any): boolean
			Dungeon.hero:search(true)
			return true
		end,
	}, 44, 0, 20, 26)
	self:add(self.btnSearch)

	self.btnSearch:icon(192, 0, 16, 16)

	local Tool = Toolbar.Tool
	self.btnInventory = Class.makeWith(Tool, {
		onClick = function(_tool: any)
			if Dungeon.hero ~= nil and (Dungeon.hero._ready or not Dungeon.hero:isAlive()) then
				if J.SPDSettings.interfaceSize() == 2 then
					gameScene().toggleInvPane()
				else
					if not cancel() then
						gameScene().show(Class.make(J.WndBag, Dungeon.hero.belongings.backpack))
					end
				end
			end
		end,
		keyAction = function(_tool: any): any
			return SPDAction.INVENTORY
		end,
		secondaryTooltipAction = function(_tool: any): any
			return SPDAction.INVENTORY_SELECTOR
		end,
		hoverText = function(_tool: any): string?
			return Messages.titleCase(keyText("inventory"))
		end,
		onLongClick = function(_tool: any): boolean
			gameScene().show(Class.make(J.WndQuickBag, nil))
			return true
		end,
		createChildren = function(tool: any)
			Tool.createChildren(tool)
			local Icons = J.Icons
			tool.arrow = Icons.get(Icons.COMPASS)
			tool.arrow:originToCenter()
			tool.arrow.visible = J.SPDSettings.interfaceSize() == 2
			tool.arrow:tint(0x3D2E18, 1)
			tool:add(tool.arrow)

			tool.ind = Class.make(J.CurrencyIndicator)
			tool:add(tool.ind)
		end,
		layout = function(tool: any)
			Tool.layout(tool)
			tool.ind:fill(tool)

			tool:bringToFront(tool.ind)

			local arrow = tool.arrow
			arrow.x = tool:left() + (tool._width - arrow:width()) / 2
			arrow.y = tool:bottom() - arrow._height - 1
			arrow.angle = if tool:bottom() == tool:camera().height then 0 else 180
			J.PixelScene.align(arrow)
		end,
		enable = function(tool: any, value: boolean)
			if value ~= tool.active then
				tool.arrow:alpha(if value then 1 else f32(0.4))
			end
			Tool.enable(tool, value)
		end,
	}, 0, 0, 24, 26)
	self:add(self.btnInventory)

	self.btnInventory:icon(160, 0, 16, 16)

	--hidden button for inventory selector keybind
	self:add(Class.makeWith(Button, {
		onClick = function(_button: any)
			inventorySelectorClick(toolbar)
		end,
		keyAction = function(_button: any): any
			if toolbar.btnWait.active then
				return SPDAction.INVENTORY_SELECTOR
			else
				return nil
			end
		end,
	}))

	--hidden button for showing the inventory pane on non-full UI if bag button is pressed
	if J.SPDSettings.interfaceSize() ~= 2 then
		for i = 1, 5 do
			local index = i
			self:add(Class.makeWith(Button, {
				onClick = function(_button: any)
					if Dungeon.hero ~= nil and Dungeon.hero._ready and not cancel() then
						local bags = Dungeon.hero.belongings:getBags()
						if index <= bags:size() then
							gameScene().show(Class.make(J.WndBag, bags:get(index - 1)))
						else
							gameScene().show(Class.make(J.WndBag, Dungeon.hero.belongings.backpack))
						end
					end
				end,
				keyAction = function(_button: any): any
					if index == 2 then
						return SPDAction.BAG_2
					elseif index == 3 then
						return SPDAction.BAG_3
					elseif index == 4 then
						return SPDAction.BAG_4
					elseif index == 5 then
						return SPDAction.BAG_5
					else
						return SPDAction.BAG_1
					end
				end,
			}))
		end
	end

	self.pickedUp = Class.make(Toolbar.PickedUpItem)
	self:add(self.pickedUp)
end

inventorySelectorClick = function(_toolbar: any)
	local Dungeon, Messages = J.Dungeon, J.Messages
	if Dungeon.hero ~= nil and Dungeon.hero._ready and not cancel() then
		local ItemSprite, KeyBindings, GameAction, SPDAction = J.ItemSprite, J.KeyBindings, J.GameAction, J.SPDAction
		local ControllerHandler, RadialMenu = J.ControllerHandler, J.RadialMenu
		local bags = Dungeon.hero.belongings:getBags()
		local names = J.JArray.new(bags:size(), nil)
		local images = J.JArray.new(bags:size(), nil)
		for i = 0, bags:size() - 1 do
			names[i] = Messages.titleCase(bags:get(i):name())
			images[i] = Class.make(ItemSprite, bags:get(i))
		end
		local info = ""
		if ControllerHandler.controllerActive then
			info ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.LEFT_CLICK, true)) .. ": " .. Messages.get(
				Toolbar,
				"container_select"
			) .. "\n"
			info ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.BACK, true)) .. ": " .. Messages.get(
				Toolbar,
				"container_cancel"
			)
		else
			info ..= keyText(SPDAction.LEFT_CLICK:name()) .. ": " .. Messages.get(Toolbar, "container_select") .. "\n"
			info ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.BACK, false)) .. ": " .. Messages.get(
				Toolbar,
				"container_cancel"
			)
		end

		J.Game.scene():addToFront(Class.makeWith(RadialMenu, {
			onSelect = function(menu: any, idx: number, alt: boolean)
				RadialMenu.onSelect(menu, idx, alt)
				local bag = bags:get(idx)
				local items = bag.items:clone()

				for _, i in bag.items do
					if Class.isA(i, J.Bag) then
						items:remove(i)
					end
					if Dungeon.hero.belongings:lostInventory() and not i:keptThroughLostInventory() then
						items:remove(i)
					end
				end

				if idx == 0 then
					local b = Dungeon.hero.belongings
					if b:ring() ~= nil then
						items:add(0, b:ring())
					end
					if b:misc() ~= nil then
						items:add(0, b:misc())
					end
					if b:artifact() ~= nil then
						items:add(0, b:artifact())
					end
					if b:armor() ~= nil then
						items:add(0, b:armor())
					end
					if b:secondWep() ~= nil then
						items:add(0, b:secondWep())
					end
					if b:weapon() ~= nil then
						items:add(0, b:weapon())
					end
				end

				if items:size() == 0 then
					gameScene().show(Class.make(J.WndMessage, Messages.get(Toolbar, "container_empty")))
					return
				end

				local itemNames = J.JArray.new(items:size(), nil)
				local itemIcons = J.JArray.new(items:size(), nil)
				for i = 0, items:size() - 1 do
					itemNames[i] = Messages.titleCase(items:get(i):name())
					itemIcons[i] = Class.make(ItemSprite, items:get(i))
				end

				local info2 = ""
				if ControllerHandler.controllerActive then
					info2 ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.LEFT_CLICK, true)) .. ": " .. Messages.get(
						Toolbar,
						"item_select"
					) .. "\n"
					info2 ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.RIGHT_CLICK, true)) .. ": " .. Messages.get(
						Toolbar,
						"item_use"
					) .. "\n"
					info2 ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.BACK, true)) .. ": " .. Messages.get(
						Toolbar,
						"item_cancel"
					)
				else
					info2 ..= keyText(SPDAction.LEFT_CLICK:name()) .. ": " .. Messages.get(Toolbar, "item_select") .. "\n"
					info2 ..= keyText(SPDAction.RIGHT_CLICK:name()) .. ": " .. Messages.get(Toolbar, "item_use") .. "\n"
					info2 ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.BACK, false)) .. ": " .. Messages.get(
						Toolbar,
						"item_cancel"
					)
				end

				J.Game.scene():addToFront(Class.makeWith(RadialMenu, {
					onSelect = function(menu2: any, idx2: number, alt2: boolean)
						RadialMenu.onSelect(menu2, idx2, alt2)
						local item = items:get(idx2)
						if alt2 and item:defaultAction() ~= nil then
							item:execute(Dungeon.hero)
						else
							J.InventoryPane.clearTargetingSlot()
							J.Game.scene():addToFront(Class.make(J.WndUseItem, nil, item))
						end
					end,
				}, Messages.get(Toolbar, "item_prompt"), info2, itemNames, itemIcons))
			end,
		}, Messages.get(Toolbar, "container_prompt"), info, names, images))
	end
end

function Toolbar:layout()
	local PixelScene, SPDSettings, QuickSlotButton = J.PixelScene, J.SPDSettings, J.QuickSlotButton
	local uiCamera = PixelScene.uiCamera
	local x, y, width = self.x, self.y, self._width
	local btnWait, btnSearch, btnInventory = self.btnWait, self.btnSearch, self.btnInventory
	local btnQuick, btnSwap = self.btnQuick, self.btnSwap

	local right = width

	local quickslotsToShow = 4
	if uiCamera.width > 152 then
		quickslotsToShow += 1
	end
	if uiCamera.width > 170 then
		quickslotsToShow += 1
	end

	local startingSlot
	if SPDSettings.quickSwapper() and quickslotsToShow < 6 then
		quickslotsToShow = 3
		startingSlot = if Toolbar.swappedQuickslots then 3 else 0
		btnSwap.visible = true
		btnSwap.active = self.lastEnabled
		QuickSlotButton.lastVisible = 6
	else
		startingSlot = 0
		btnSwap.visible = false
		btnSwap.active = false
		btnSwap:setPos(0, uiCamera.height)
		QuickSlotButton.lastVisible = quickslotsToShow
	end
	local endingSlot = startingSlot + quickslotsToShow - 1

	for i = 0, btnQuick.length - 1 do
		btnQuick[i].visible = i >= startingSlot and i <= endingSlot
		btnQuick[i]:enable(btnQuick[i].visible and self.lastEnabled)
		if i < startingSlot or i > endingSlot then
			btnQuick[i]:setPos(btnQuick[i]:left(), uiCamera.height)
		end
	end

	if SPDSettings.interfaceSize() > 0 then
		btnInventory:setPos(right - btnInventory:width(), y)
		btnWait:setPos(btnInventory:left() - btnWait:width(), y)
		btnSearch:setPos(btnWait:left() - btnSearch:width(), y)

		right = btnSearch:left()
		for i = endingSlot, startingSlot, -1 do
			if i == endingSlot then
				btnQuick[i]:border(0, 2)
				btnQuick[i]:frame(106, 0, 19, 24)
			elseif i == 0 then
				btnQuick[i]:border(2, 1)
				btnQuick[i]:frame(86, 0, 20, 24)
			else
				btnQuick[i]:border(0, 1)
				btnQuick[i]:frame(88, 0, 18, 24)
			end
			btnQuick[i]:setPos(right - btnQuick[i]:width(), y + 2)
			right = btnQuick[i]:left()
		end

		--swap button never appears on larger interface sizes

		return
	end

	local flip = SPDSettings.flipToolbar()
	for i = startingSlot, endingSlot do
		if i == startingSlot and not flip or i == endingSlot and flip then
			btnQuick[i]:border(0, 2)
			btnQuick[i]:frame(106, 0, 19, 24)
		elseif i == startingSlot and flip or i == endingSlot and not flip then
			btnQuick[i]:border(2, 1)
			btnQuick[i]:frame(86, 0, 20, 24)
		else
			btnQuick[i]:border(0, 1)
			btnQuick[i]:frame(88, 0, 18, 24)
		end
	end

	local shift = 0
	local Mode = Toolbar.Mode
	local mode
	local ok, found = pcall(Mode.valueOf, SPDSettings.toolbarMode())
	if ok then
		mode = found
	else
		J.Game.reportException(found)
		mode = if PixelScene.landscape() then Mode.GROUP else Mode.SPLIT
	end

	if mode == Mode.SPLIT then
		btnWait:setPos(x, y)
		btnSearch:setPos(btnWait:right(), y)

		btnInventory:setPos(right - btnInventory:width(), y)

		btnQuick[startingSlot]:setPos(btnInventory:left() - btnQuick[startingSlot]:width(), y + 2)
		for i = startingSlot + 1, endingSlot do
			btnQuick[i]:setPos(btnQuick[i - 1]:left() - btnQuick[i]:width(), y + 2)
			shift = btnSearch:right() - btnQuick[i]:left()
		end

		if btnSwap.visible then
			btnSwap:setPos(btnQuick[endingSlot]:left() - (btnSwap:width() - 2), y + 3)
			shift = btnSearch:right() - btnSwap:left()
		end
	else
		--center = group but.. well.. centered, so all we need to do is pre-emptively set the right side further in.
		if mode == Mode.CENTER then
			local toolbarWidth = btnWait:width() + btnSearch:width() + btnInventory:width()
			for _, slot in btnQuick do
				if slot.visible then
					toolbarWidth += slot:width()
				end
			end
			if btnSwap.visible then
				toolbarWidth += btnSwap:width() - 2
			end
			right = (width + toolbarWidth) / 2
		end
		-- GROUP, and CENTER falling through to it
		btnWait:setPos(right - btnWait:width(), y)
		btnSearch:setPos(btnWait:left() - btnSearch:width(), y)
		btnInventory:setPos(btnSearch:left() - btnInventory:width(), y)

		btnQuick[startingSlot]:setPos(btnInventory:left() - btnQuick[startingSlot]:width(), y + 2)
		for i = startingSlot + 1, endingSlot do
			btnQuick[i]:setPos(btnQuick[i - 1]:left() - btnQuick[i]:width(), y + 2)
			shift = -btnQuick[i]:left()
		end

		if btnSwap.visible then
			btnSwap:setPos(btnQuick[endingSlot]:left() - (btnSwap:width() - 2), y + 3)
			shift = -btnSwap:left()
		end
	end

	if shift > 0 then
		shift /= 2 --we want to center;
		for i = startingSlot, endingSlot do
			btnQuick[i]:setPos(btnQuick[i]:left() + shift, btnQuick[i]:top())
		end
		if btnSwap.visible then
			btnSwap:setPos(btnSwap:left() + shift, btnSwap:top())
		end
	end

	right = width

	if flip then
		btnWait:setPos((right - btnWait:right()), y)
		btnSearch:setPos((right - btnSearch:right()), y)
		btnInventory:setPos((right - btnInventory:right()), y)

		for i = startingSlot, endingSlot do
			btnQuick[i]:setPos(right - btnQuick[i]:right(), y + 2)
		end

		if btnSwap.visible then
			btnSwap:setPos(right - btnSwap:right(), y + 3)
		end
	end
end

function Toolbar.updateLayout()
	if Toolbar.instance ~= nil then
		Toolbar.instance:layout()
	end
end

function Toolbar:update()
	Component.update(self)

	local hero = J.Dungeon.hero
	if self.lastEnabled ~= (hero._ready and hero:isAlive()) then
		self.lastEnabled = (hero._ready and hero:isAlive())

		for _, tool in self.members:toArray() do
			if Class.isA(tool, Toolbar.Tool) then
				tool:enable(self.lastEnabled)
			end
		end
	end

	if not hero:isAlive() then
		self.btnInventory:enable(true)
	end
end

function Toolbar:alpha(value: number)
	self.btnWait:alpha(value)
	self.btnSearch:alpha(value)
	self.btnInventory:alpha(value)
	for _, tool in self.btnQuick do
		tool:alpha(value)
	end
	self.btnSwap:alpha(value)
end

function Toolbar:pickup(item: any, cell: number)
	local btnInventory = self.btnInventory
	self.pickedUp:reset(item, cell, btnInventory:centerX(), btnInventory:centerY())
end

-- ---------------- Tool ----------------

local Button = J.Button
local Tool = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Toolbar$Tool", Button)
Toolbar.Tool = Tool

local BGCOLOR = 0x7B8073

function Tool:init(x: number, y: number, width: number, height: number)
	self._icon = nil
	Button.init(self)
	self.hotArea.blockLevel = J.PointerArea.ALWAYS_BLOCK
	self:frame(x, y, width, height)
end

function Tool:frame(x: number, y: number, width: number, height: number)
	self.base:frame(x, y, width, height)

	self._width = width
	self._height = height
end

function Tool:icon(x: number, y: number, width: number, height: number)
	if self._icon == nil then
		self._icon = Class.make(J.Image, J.Assets.Interfaces.TOOLBAR)
	end
	self:add(self._icon)

	self._icon:frame(x, y, width, height)
end

function Tool:createChildren()
	Button.createChildren(self)

	self.base = Class.make(J.Image, J.Assets.Interfaces.TOOLBAR)
	self:add(self.base)
end

function Tool:layout()
	Button.layout(self)

	self.base.x = self.x
	self.base.y = self.y

	local icon = self._icon
	if icon ~= nil then
		icon.x = self.x + (self:width() - icon:width()) / 2
		icon.y = self.y + (self:height() - icon:height()) / 2
	end
end

function Tool:alpha(value: number)
	self.base:alpha(value)
	if self._icon ~= nil then
		self._icon:alpha(value)
	end
end

function Tool:onPointerDown()
	self.base:brightness(f32(1.4))
end

function Tool:onPointerUp()
	if self.active then
		self.base:resetColor()
	else
		self.base:tint(BGCOLOR, f32(0.7))
	end
end

function Tool:enable(value: boolean)
	if value ~= self.active then
		if self._icon ~= nil then
			self._icon:alpha(if value then 1 else f32(0.4))
		end
		self.active = value
	end
end

-- ---------------- QuickslotTool ----------------

local QuickslotTool = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Toolbar$QuickslotTool", Tool)
Toolbar.QuickslotTool = QuickslotTool

function QuickslotTool:init(x: number, y: number, width: number, height: number, slotNum: number)
	Tool.init(self, x, y, width, height)
	self.borderLeft = 2
	self.borderRight = 2

	self.slot = Class.make(J.QuickSlotButton, slotNum)
	self:add(self.slot)
end

function QuickslotTool:border(left: number, right: number)
	self.borderLeft = left
	self.borderRight = right
	self:layout()
end

function QuickslotTool:layout()
	Tool.layout(self)
	self.slot:setRect(self.x, self.y, self._width, self._height)
	self.slot:slotMargins(self.borderLeft, 2, self.borderRight, 2)
end

function QuickslotTool:alpha(value: number)
	Tool.alpha(self, value)
	self.slot:alpha(value)
end

function QuickslotTool:enable(value: boolean)
	Tool.enable(self, value and self.visible)
	self.slot:enable(value and self.visible)
end

-- ---------------- SlotSwapTool ----------------

local SlotSwapTool = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Toolbar$SlotSwapTool", Tool)
Toolbar.SlotSwapTool = SlotSwapTool

function SlotSwapTool:init(x: number, y: number, width: number, height: number)
	Tool.init(self, x, y, width, height)
	self.icons = J.JArray.new(4, nil)
	self.items = J.JArray.new(4, nil)
	Toolbar.SWAP_INSTANCE = self
	self:updateVisuals()
end

function SlotSwapTool:destroy()
	Tool.destroy(self)
	if Toolbar.SWAP_INSTANCE == self then
		Toolbar.SWAP_INSTANCE = nil
	end
end

function SlotSwapTool:onClick()
	Tool.onClick(self)
	Toolbar.swappedQuickslots = not Toolbar.swappedQuickslots
	Toolbar.updateLayout()
	self:updateVisuals()
end

function SlotSwapTool:updateVisuals()
	local PixelScene, Dungeon = J.PixelScene, J.Dungeon
	local icons, items = self.icons, self.items
	if icons[0] == nil then
		local Icons = J.Icons
		icons[0] = Icons.get(Icons.CHANGES)
		icons[0].scale:set(PixelScene.align(f32(0.45)))
		self:add(icons[0])
	end

	local slot
	local slotDir
	if J.SPDSettings.flipToolbar() then
		slot = if Toolbar.swappedQuickslots then 0 else 3
		slotDir = 1
	else
		slot = if Toolbar.swappedQuickslots then 2 else 5
		slotDir = -1
	end

	for i = 1, 3 do
		if items[i] == Dungeon.quickslot:getItem(slot) then
			slot += slotDir
			continue
		else
			items[i] = Dungeon.quickslot:getItem(slot)
		end

		if icons[i] ~= nil then
			icons[i]:killAndErase()
			icons[i] = nil
		end

		if items[i] ~= nil then
			icons[i] = Class.make(J.ItemSprite, items[i])
			icons[i].scale:set(PixelScene.align(f32(0.45)))
			if Dungeon.quickslot:isPlaceholder(slot) then
				icons[i]:alpha(f32(0.29))
			end
			self:add(icons[i])
		end

		slot += slotDir
	end

	local x, y = self.x, self.y
	icons[0].x = x + 2 + (8 - icons[0]:width()) / 2
	icons[0].y = y + 2 + (9 - icons[0]:height()) / 2
	PixelScene.align(icons[0])

	if icons[1] ~= nil then
		icons[1].x = x + 11 + (8 - icons[1]:width()) / 2
		icons[1].y = y + 2 + (9 - icons[1]:height()) / 2
		PixelScene.align(icons[1])
	end

	if icons[2] ~= nil then
		icons[2].x = x + 2 + (8 - icons[2]:width()) / 2
		icons[2].y = y + 12 + (9 - icons[2]:height()) / 2
		PixelScene.align(icons[2])
	end

	if icons[3] ~= nil then
		icons[3].x = x + 11 + (8 - icons[3]:width()) / 2
		icons[3].y = y + 12 + (9 - icons[3]:height()) / 2
		PixelScene.align(icons[3])
	end
end

function SlotSwapTool:layout()
	Tool.layout(self)
	self:updateVisuals()
end

function SlotSwapTool:alpha(value: number)
	Tool.alpha(self, value)
	for i = 0, 3 do
		local im = self.icons[i]
		if im ~= nil then
			im:alpha(value)
		end
	end
end

function SlotSwapTool:enable(value: boolean)
	Tool.enable(self, value)
	for i = 0, 3 do
		local ic = self.icons[i]
		if ic ~= nil and ic:alpha() >= f32(0.3) then
			ic:alpha(if value then 1 else f32(0.3))
		end
	end
end

-- ---------------- PickedUpItem ----------------

local ItemSprite = J.ItemSprite
local PickedUpItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Toolbar$PickedUpItem", ItemSprite)
Toolbar.PickedUpItem = PickedUpItem

local DURATION = 0.5

function PickedUpItem:init()
	ItemSprite.init(self)
	self.startScale = 0
	self.startX, self.startY = 0, 0
	self.endX, self.endY = 0, 0
	self.left = 0

	self:originToCenter()

	self.active = false
	self.visible = false
end

function PickedUpItem:reset(item: any, cell: number, endX: number, endY: number)
	self:view(item)

	self.active = true
	self.visible = true

	local Camera = J.Camera
	local tile = J.DungeonTerrainTilemap.raisedTileCenterToWorld(cell)
	local screen = Camera.main:cameraToScreen(tile.x, tile.y)
	local start = self:camera():screenToCamera(screen.x, screen.y)

	self.startX = f32(start.x - self:width() / 2)
	self.x = self.startX
	self.startY = f32(start.y - self:width() / 2)
	self.y = self.startY

	self.endX = f32(endX - self:width() / 2)
	self.endY = f32(endY - self:width() / 2)
	self.left = DURATION

	self.startScale = f32(Camera.main:zoom() / self:camera():zoom())
	self.scale:set(self.startScale)
end

function PickedUpItem:update()
	ItemSprite.update(self)

	self.left = f32(self.left - J.Game.elapsed)
	if self.left <= 0 then
		self.visible = false
		self.active = false
		if self.emitter ~= nil then
			self.emitter.on = false
		end
	else
		local p = f32(self.left / DURATION)
		self.scale:set(f32(self.startScale * f32(math.sqrt(p))))
		self.x = f32(f32(self.startX * p) + f32(self.endX * (1 - p)))
		self.y = f32(f32(self.startY * p) + f32(self.endY * (1 - p)))
	end
end

return Toolbar
