-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/InventoryPane.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The statics (instance, lastBag, crossB, crossM, targeting, targetingSlot, lastTarget) are fields
-- of the class; `synchronized` disappears. The blocker is an anonymous PointerArea with onClick on
-- it, the key blocker a Signal.Listener table. The inner classes InventoryPaneSlot and BagButton
-- are `InventoryPane.InventoryPaneSlot` and `InventoryPane.BagButton`, marked Class.inner, whose
-- objects hold the pane as `_pane` (Java's InventoryPane.this); BagButton's field `bag` shares its
-- name with bag(Bag): it is `_bag`. Belongings' fields are read as `_weapon`, `_armor`... (section
-- 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Component = J.Component
local InventoryPane = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.InventoryPane", Component)

InventoryPane.instance = nil :: any

InventoryPane.WIDTH = 187
InventoryPane.HEIGHT = 82

local SLOT_WIDTH = 17
local SLOT_HEIGHT = 24

InventoryPane.lastBag = nil :: any

InventoryPane.crossB = nil :: any
InventoryPane.crossM = nil :: any

InventoryPane.targeting = false
InventoryPane.targetingSlot = nil :: any
InventoryPane.lastTarget = nil :: any

local function gameScene(): any
	return J.GameScene
end

local function cancel(): boolean
	return J.GameScene.cancel()
end

-- new WndBag.Placeholder(image)
local function newPlaceholder(image: number): any
	local WndBag = J.WndBag
	return Class.make(WndBag.Placeholder, image)
end

-- item instanceof WndBag.Placeholder
local function isPlaceholder(item: any): boolean
	return Class.isA(item, J.WndBag.Placeholder)
end
InventoryPane.isPlaceholder = isPlaceholder

function InventoryPane:init()
	self.selector = nil
	Component.init(self)
	self.lastEnabled = true
	InventoryPane.instance = self
end

function InventoryPane:destroy()
	J.KeyEvent.removeKeyListener(self.keyBlocker)
	Component.destroy(self)
	if InventoryPane.instance == self then
		InventoryPane.instance = nil
	end
end

function InventoryPane:createChildren()
	local Chrome, PixelScene, Icons, BitmapText, Window = J.Chrome, J.PixelScene, J.Icons, J.BitmapText, J.Window
	local pane = self

	self.bg = Chrome.get(Chrome.Type.TOAST_TR_HEAVY)
	self:add(self.bg)

	local uiCamera = PixelScene.uiCamera
	local blocker = Class.make(J.PointerArea, 0, 0, uiCamera.width, uiCamera.height)
	function blocker.onClick(_area: any, event: any)
		local Jm = J.Jm
		if
			pane.selector ~= nil
			and not pane.bg:overlapsScreenPoint(Jm.toInt(event.current.x), Jm.toInt(event.current.y))
		then
			--any windows opened as a consequence of this should be centered on the inventory
			gameScene().centerNextWndOnInvPane()
			pane.selector:onSelect(nil)
			pane.selector = nil
			pane:updateInventory()
		end
	end
	self.blocker = blocker
	blocker.target = self.bg --targets bg when there is no selector, otherwise targets itself
	self:add(blocker)

	self.keyBlocker = {
		onSignal = function(_listener: any, keyEvent: any): boolean
			local KeyBindings, SPDAction = J.KeyBindings, J.SPDAction
			local action = KeyBindings.getActionForKey(keyEvent)
			if
				keyEvent.pressed
				and pane:isSelecting()
				and pane.visible
				and action ~= SPDAction.BAG_1
				and action ~= SPDAction.BAG_2
				and action ~= SPDAction.BAG_3
				and action ~= SPDAction.BAG_4
				and action ~= SPDAction.BAG_5
			then
				--any windows opened as a consequence of this should be centered on the inventory
				gameScene().centerNextWndOnInvPane()
				pane.selector:onSelect(nil)
				pane.selector = nil
				pane:updateInventory()
				return true
			end
			return false
		end,
	}

	local InventoryPaneSlot, BagButton = InventoryPane.InventoryPaneSlot, InventoryPane.BagButton

	self.equipped = Class.make(J.ArrayList)
	for _ = 0, 4 do
		local btn = Class.make(InventoryPaneSlot, self, nil)
		self.equipped:add(btn)
		self:add(btn)
	end

	self.gold = Icons.get(Icons.COIN_SML)
	self:add(self.gold)
	self.goldTxt = Class.make(BitmapText, PixelScene.pixelFont)
	self.goldTxt:hardlight(Window.TITLE_COLOR)
	self:add(self.goldTxt)

	self.energy = Icons.get(Icons.ENERGY_SML)
	self:add(self.energy)
	self.energyTxt = Class.make(BitmapText, PixelScene.pixelFont)
	self.energyTxt:hardlight(0x44CCFF)
	self:add(self.energyTxt)

	self.promptTxt = PixelScene.renderTextBlock(6)
	self.promptTxt:hardlight(Window.TITLE_COLOR)
	self:add(self.promptTxt)

	self.bagItems = Class.make(J.ArrayList)
	for _ = 0, 19 do
		local btn = Class.make(InventoryPaneSlot, self, nil)
		self.bagItems:add(btn)
		self:add(btn)
	end

	self.bags = Class.make(J.ArrayList)
	for i = 0, 4 do
		local btn = Class.make(BagButton, self, nil, i + 1)
		self.bags:add(btn)
		self:add(btn)
	end

	InventoryPane.crossB = Icons.get(Icons.TARGET)
	InventoryPane.crossB.visible = false
	self:add(InventoryPane.crossB)

	InventoryPane.crossM = Class.make(J.Image)
	InventoryPane.crossM:copy(InventoryPane.crossB)

	self.lastEnabled = true
	self:updateInventory()

	self._width = InventoryPane.WIDTH
	self._height = InventoryPane.HEIGHT
end

function InventoryPane:layout()
	local PixelScene, f32 = J.PixelScene, J.Jm.f32
	self._width = InventoryPane.WIDTH
	self._height = InventoryPane.HEIGHT
	local x, y, width = self.x, self.y, self._width

	local bg = self.bg
	bg.x = x
	bg.y = y
	bg:size(width, self._height)

	local left = x + 4
	for _, i in self.equipped do
		i:setRect(left, y + 4, SLOT_WIDTH, SLOT_HEIGHT)
		left = i:right() + 1
	end

	local promptTxt = self.promptTxt
	promptTxt:maxWidth(J.Jm.toInt(width - (left - x) - bg:marginRight()))
	if promptTxt:height() > 10 then
		promptTxt:setPos(left, y + 2 + (12 - promptTxt:height()) / 2)
	else
		promptTxt:setPos(left, y + 4 + (10 - promptTxt:height()) / 2)
	end

	local goldTxt, gold, energyTxt, energy = self.goldTxt, self.gold, self.energyTxt, self.energy
	goldTxt.x = left
	goldTxt.y = y + f32(5.5)
	PixelScene.align(goldTxt)

	gold.x = goldTxt.x + goldTxt:width() + 1
	gold.y = goldTxt.y

	energyTxt.x = gold.x + gold:width() + 2
	energyTxt.y = y + f32(5.5)
	PixelScene.align(energyTxt)

	energy.x = energyTxt.x + energyTxt:width() + 1
	energy.y = energyTxt.y

	for _, b in self.bags do
		b:setRect(left, y + 14, SLOT_WIDTH, 14)
		left = b:right() + 1
	end

	left = x + 4
	local top = y + 4 + SLOT_HEIGHT + 1
	for _, b in self.bagItems do
		b:setRect(left, top, SLOT_WIDTH, SLOT_HEIGHT)
		left = b:right() + 1
		if left - x > width - 17 then
			left = x + 4
			top += SLOT_HEIGHT + 1
		end
	end

	Component.layout(self)
end

function InventoryPane:alpha(value: number)
	self.bg:alpha(value)

	for _, slot in self.equipped do
		slot:alpha(value)
	end
	for _, slot in self.bagItems do
		slot:alpha(value)
	end

	self.gold:alpha(value)
	self.goldTxt:alpha(value)
	self.energy:alpha(value)
	self.energyTxt:alpha(value)

	for _, bag in self.bags do
		bag:alpha(value)
	end
end

function InventoryPane.refresh()
	if InventoryPane.instance ~= nil then
		InventoryPane.instance:updateInventory()
	end
end

-- the slots' and bag buttons' enabled state, as updateInventory() and update() both set it
local function enableSlots(pane: any, lostInvent: boolean)
	local selector, lastEnabled = pane.selector, pane.lastEnabled
	for _, b in pane.equipped do
		b:enable(
			lastEnabled
				and not isPlaceholder(b:item())
				and (selector == nil or selector:itemSelectable(b:item()))
				and (not lostInvent or b:item():keptThroughLostInventory())
		)
	end

	for _, b in pane.bagItems do
		b:enable(
			lastEnabled
				and b:item() ~= nil
				and (selector == nil or selector:itemSelectable(b:item()))
				and (not lostInvent or b:item():keptThroughLostInventory())
		)
	end

	for _, b in pane.bags do
		b:enable(lastEnabled)
	end

	local a = if lastEnabled then 1 else J.Jm.f32(0.3)
	pane.goldTxt:alpha(a)
	pane.gold:alpha(a)
	pane.energyTxt:alpha(a)
	pane.energy:alpha(a)
end

function InventoryPane:updateInventory()
	local Dungeon, KeyEvent, ItemSpriteSheet = J.Dungeon, J.KeyEvent, J.ItemSpriteSheet
	local selector = self.selector
	if selector == nil then
		self.blocker.target = self.bg
		KeyEvent.removeKeyListener(self.keyBlocker)
	else
		self.blocker.target = self.blocker
		KeyEvent.addKeyListener(self.keyBlocker)
	end

	local stuff = Dungeon.hero.belongings
	if InventoryPane.lastBag == nil or not stuff:getBags():contains(InventoryPane.lastBag) then
		InventoryPane.lastBag = stuff.backpack
	end
	local lastBag = InventoryPane.lastBag

	local equipped = self.equipped
	equipped:get(0):item(if stuff._weapon == nil then newPlaceholder(ItemSpriteSheet.WEAPON_HOLDER) else stuff._weapon)
	equipped:get(1):item(if stuff._armor == nil then newPlaceholder(ItemSpriteSheet.ARMOR_HOLDER) else stuff._armor)
	equipped
		:get(2)
		:item(if stuff._artifact == nil then newPlaceholder(ItemSpriteSheet.ARTIFACT_HOLDER) else stuff._artifact)
	equipped:get(3):item(if stuff._misc == nil then newPlaceholder(ItemSpriteSheet.SOMETHING) else stuff._misc)
	equipped:get(4):item(if stuff._ring == nil then newPlaceholder(ItemSpriteSheet.RING_HOLDER) else stuff._ring)

	local items = lastBag.items:clone()
	if lastBag == stuff.backpack and stuff._secondWep ~= nil then
		items:add(0, stuff._secondWep)
	end

	local bagItems = self.bagItems
	local j = 0
	local i = 0
	while i < 20 do
		if i == 0 and lastBag ~= stuff.backpack then
			bagItems:get(i):item(lastBag)
			i += 1
			continue
		end
		if items:size() > j then
			if Class.isA(items:get(j), J.Bag) then
				j += 1
				-- the original's i-- and the loop's i++: the same slot again
				continue
			end
			bagItems:get(i):item(items:get(j))
			j += 1
		else
			bagItems:get(i):item(nil)
		end
		i += 1
	end

	local goldTxt, gold, energyTxt, energy = self.goldTxt, self.gold, self.energyTxt, self.energy
	local promptTxt = self.promptTxt
	if selector == nil then
		promptTxt.visible = false
		goldTxt:text(tostring(Dungeon.gold))
		goldTxt:measure()
		goldTxt.visible = true
		gold.visible = true
		energyTxt:text(tostring(Dungeon.energy))
		energyTxt:measure()
		local hasEnergy = Dungeon.energy > 0
		energyTxt.visible = hasEnergy
		energy.visible = hasEnergy
	else
		promptTxt:text(selector:textPrompt())
		promptTxt.visible = true
		goldTxt.visible = false
		gold.visible = false
		energyTxt.visible = false
		energy.visible = false
	end

	local inventBags = stuff:getBags()
	local bags = self.bags
	for k = 0, bags:size() - 1 do
		if inventBags:size() > k then
			bags:get(k):bag(inventBags:get(k))
		else
			bags:get(k):bag(nil)
		end
	end

	enableSlots(self, Dungeon.hero.belongings:lostInventory())

	self:layout()
end

function InventoryPane:setSelector(selector: any)
	local Dungeon = J.Dungeon
	self.selector = selector
	if selector:preferredBag() == J.Belongings.Backpack then
		InventoryPane.lastBag = Dungeon.hero.belongings.backpack
	elseif selector:preferredBag() ~= nil then
		local preferred = Dungeon.hero.belongings:getItem(selector:preferredBag())
		if preferred ~= nil then
			InventoryPane.lastBag = preferred
		else
			--if a specific preferred bag isn't present, then the relevant items will be in backpack
			InventoryPane.lastBag = Dungeon.hero.belongings.backpack
		end
	end
	self:updateInventory()
end

function InventoryPane:getSelector(): any
	return self.selector
end

function InventoryPane:isSelecting(): boolean
	return self.selector ~= nil
end

function InventoryPane.clearTargetingSlot()
	InventoryPane.targetingSlot = nil
end

function InventoryPane.useTargeting()
	local instance, lastTarget, targetingSlot =
		InventoryPane.instance, InventoryPane.lastTarget, InventoryPane.targetingSlot
	local Actor, Char, Dungeon = J.Actor, J.Char, J.Dungeon
	if
		instance ~= nil
		and instance.visible
		and lastTarget ~= nil
		and targetingSlot ~= nil
		and Actor.chars():contains(lastTarget)
		and lastTarget:isAlive()
		and lastTarget.alignment ~= Char.Alignment.ALLY
		and Dungeon.level.heroFOV[lastTarget.pos]
	then
		InventoryPane.targeting = true
		local sprite = lastTarget.sprite
		local crossB, crossM = InventoryPane.crossB, InventoryPane.crossM

		if sprite.parent ~= nil then
			sprite.parent:addToFront(crossM)
			crossM:point(sprite:center(crossM))
		end

		crossB:point(targetingSlot.sprite:center(crossB))
		crossB.visible = true
	else
		InventoryPane.lastTarget = nil
		InventoryPane.targeting = false
	end
end

function InventoryPane.cancelTargeting()
	if InventoryPane.targeting then
		InventoryPane.crossB.visible = false
		InventoryPane.crossM:remove()
		InventoryPane.targeting = false
	end
end

function InventoryPane:update()
	Component.update(self)

	local hero = J.Dungeon.hero
	if self.lastEnabled ~= (hero._ready or not hero:isAlive()) then
		self.lastEnabled = (hero._ready or not hero:isAlive())

		enableSlots(self, hero.belongings:lostInventory())
	end
end

function InventoryPane:bagIcon(bag: any): any
	local Icons = J.Icons
	if Class.isA(bag, J.VelvetPouch) then
		return Icons.get(Icons.SEED_POUCH)
	elseif Class.isA(bag, J.ScrollHolder) then
		return Icons.get(Icons.SCROLL_HOLDER)
	elseif Class.isA(bag, J.MagicalHolster) then
		return Icons.get(Icons.WAND_HOLSTER)
	elseif Class.isA(bag, J.PotionBandolier) then
		return Icons.get(Icons.POTION_BANDOLIER)
	else
		return Icons.get(Icons.BACKPACK)
	end
end

-- ---------------- InventoryPaneSlot ----------------

local InventorySlot = J.InventorySlot
local InventoryPaneSlot =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.InventoryPane$InventoryPaneSlot", InventorySlot))
InventoryPane.InventoryPaneSlot = InventoryPaneSlot

function InventoryPaneSlot:init(pane: any, item: any)
	self._pane = pane
	InventorySlot.init(self, item)
end

function InventoryPaneSlot:onClick()
	local pane, item = self._pane, self._item
	local lastBag = InventoryPane.lastBag
	local Dungeon = J.Dungeon
	if lastBag ~= item and not lastBag:contains(item) and not item:isEquipped(Dungeon.hero) then
		pane:updateInventory()
		return
	end

	if InventoryPane.targeting then
		if InventoryPane.targetingSlot == self then
			local QuickSlotButton = J.QuickSlotButton
			local cell = QuickSlotButton.autoAim(InventoryPane.lastTarget, self:item())

			if cell ~= -1 then
				gameScene().handleCell(cell)
			else
				--couldn't auto-aim, just target the position and hope for the best.
				gameScene().handleCell(InventoryPane.lastTarget.pos)
			end
			return
		else
			InventoryPane.cancelTargeting()
		end
	end

	--any windows opened as a consequence of this button should be centered on the inventory
	gameScene().centerNextWndOnInvPane()
	if pane.selector ~= nil then
		local activating = pane.selector
		pane.selector = nil
		activating:onSelect(item)
		pane:updateInventory()
	else
		InventoryPane.targetingSlot = self
		gameScene().show(Class.make(J.WndUseItem, nil, item))
	end
end

function InventoryPaneSlot:onLongClick(): boolean
	local pane, item = self._pane, self._item
	if pane.selector == nil and item:defaultAction() ~= nil then
		J.QuickSlotButton.set(item)
		return true
	elseif pane.selector ~= nil then
		gameScene().centerNextWndOnInvPane()
		gameScene().show(Class.make(J.WndInfoItem, item))
		return true
	else
		return false
	end
end

function InventoryPaneSlot:onMiddleClick()
	local pane, item = self._pane, self._item
	local lastBag = InventoryPane.lastBag
	local Dungeon = J.Dungeon
	if lastBag ~= item and not lastBag:contains(item) and not item:isEquipped(Dungeon.hero) then
		pane:updateInventory()
		return
	end

	if not Dungeon.hero:isAlive() or not Dungeon.hero._ready then
		return
	end

	if InventoryPane.targeting then
		if InventoryPane.targetingSlot == self then
			self:onClick()
		end
		return
	end

	if pane.selector == nil and item:defaultAction() ~= nil then
		gameScene().centerNextWndOnInvPane()
		item:execute(Dungeon.hero)
		if self._item ~= nil and self._item.usesTargeting then
			InventoryPane.targetingSlot = self
			InventoryPane.useTargeting()
		end
	else
		self:onClick()
	end
end

function InventoryPaneSlot:onRightClick()
	local pane, item = self._pane, self._item
	local lastBag = InventoryPane.lastBag
	local Dungeon = J.Dungeon
	if lastBag ~= item and not lastBag:contains(item) and not item:isEquipped(Dungeon.hero) then
		pane:updateInventory()
		return
	end

	if not Dungeon.hero:isAlive() or not Dungeon.hero._ready then
		return
	end

	if InventoryPane.targeting then
		--do nothing
		return
	end

	if pane.selector == nil then
		InventoryPane.targetingSlot = self
		local r = Class.make(J.RightClickMenu, item)
		self.parent:addToFront(r)
		r._camera = self:camera()
		local mousePos = J.PointerEvent.currentHoverPos()
		local Jm = J.Jm
		mousePos = self._camera:screenToCamera(Jm.toInt(mousePos.x), Jm.toInt(mousePos.y))
		r:setPos(mousePos.x - 3, mousePos.y - 3)
		r:setChildWindowOffset(
			Class.make(
				J.Point,
				Jm.toInt(self:centerX()) - Jm.idiv(self:camera().width, 2),
				Jm.toInt(self:centerY()) - Jm.idiv(self:camera().height, 2)
			)
		)
	end
	-- else: do nothing
end

-- ---------------- BagButton ----------------

local IconButton = J.IconButton
local BagButton =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.InventoryPane$BagButton", IconButton))
InventoryPane.BagButton = BagButton

local ACTIVE = 0x9953564D
local INACTIVE = 0x9942443D

function BagButton:init(pane: any, bag: any, index: number)
	self._pane = pane
	IconButton.init(self, pane:bagIcon(bag))
	self._bag = bag
	self.index = index
	local visible = bag ~= nil
	self.visible = visible
	self.active = visible
end

function BagButton:bag(bag: any)
	self._bag = bag
	self:icon(self._pane:bagIcon(bag))
	local visible = bag ~= nil
	self.visible = visible
	self.active = visible
	local TextureCache = J.TextureCache
	if InventoryPane.lastBag == bag then
		self.bgTop:texture(TextureCache.createSolid(ACTIVE))
		self.bgBottom:texture(TextureCache.createSolid(ACTIVE))
	else
		self.bgTop:texture(TextureCache.createSolid(INACTIVE))
		self.bgBottom:texture(TextureCache.createSolid(INACTIVE))
	end
end

function BagButton:createChildren()
	IconButton.createChildren(self)
	local ColorBlock = J.ColorBlock
	self.bgTop = Class.make(ColorBlock, 1, 1, ACTIVE)
	self:add(self.bgTop)
	self.bgBottom = Class.make(ColorBlock, 1, 1, ACTIVE)
	self:add(self.bgBottom)
end

function BagButton:layout()
	IconButton.layout(self)

	local bgTop, bgBottom = self.bgTop, self.bgBottom
	bgTop:size(self._width - 2, 1)
	bgTop.y = self.y
	bgTop.x = self.x + 1

	bgBottom:size(self._width, self._height - 1)
	bgBottom.y = self.y + 1
	bgBottom.x = self.x
end

function BagButton:alpha(value: number)
	self.bgTop:alpha(value)
	self.bgBottom:alpha(value)
	self._icon:alpha(value)
end

function BagButton:onClick()
	IconButton.onClick(self)
	cancel()
	if self.parent ~= nil and not self.parent.visible then
		--show the inventory of it is hidden
		gameScene().toggleInvPane()
	end
	InventoryPane.lastBag = self._bag
	InventoryPane.refresh()
end

function BagButton:keyAction(): any
	local SPDAction = J.SPDAction
	local index = self.index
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
end

function BagButton:secondaryTooltipAction(): any
	return J.SPDAction.INVENTORY_SELECTOR
end

function BagButton:hoverText(): string?
	if self._bag ~= nil then
		return J.Messages.titleCase(self._bag:name())
	else
		return nil
	end
end

return InventoryPane
