-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndBag.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `WndBag(Bag)` and `(Bag, ItemSelector)` are one init. The private static field `lastBag` shares
-- its name with the static method `lastBag(selector)`: the field is `WndBag._lastBag` (the field
-- rule, docs/PORTING.md section 9). The inner class BagTab holds its window as the first argument,
-- as WndTabbed's tabs do. Each slot is an InventorySlot with onClick, onRightClick and onLongClick
-- assigned. The static nested `Placeholder` and the abstract `ItemSelector` are WndBag.Placeholder
-- and WndBag.ItemSelector; the items make selectors with `Class.make(WndBag.ItemSelector)` and
-- assign the abstract methods.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local WndTabbed = J.WndTabbed
local WndBag = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBag", WndTabbed)

-- only one bag window can appear at a time
WndBag.INSTANCE = nil :: any

WndBag.COLS_P = 5
WndBag.COLS_L = 5

WndBag.SLOT_WIDTH_P = 28
WndBag.SLOT_WIDTH_L = 28

WndBag.SLOT_HEIGHT_P = 28
WndBag.SLOT_HEIGHT_L = 28

WndBag.SLOT_MARGIN = 1

WndBag.TITLE_HEIGHT = 14

WndBag._lastBag = nil :: any

local BagTab

function WndBag:init(bag: any, selector: any?)
	WndTabbed.init(self)

	local PixelScene, Dungeon = J.PixelScene, J.Dungeon

	if WndBag.INSTANCE ~= nil then
		WndBag.INSTANCE:hide()
	end
	WndBag.INSTANCE = self

	self.selector = selector

	self.count = 0
	self.col = 0
	self.row = 0

	WndBag._lastBag = bag

	self.slotWidth = if PixelScene.landscape() then WndBag.SLOT_WIDTH_L else WndBag.SLOT_WIDTH_P
	self.slotHeight = if PixelScene.landscape() then WndBag.SLOT_HEIGHT_L else WndBag.SLOT_HEIGHT_P

	self.nCols = if PixelScene.landscape() then WndBag.COLS_L else WndBag.COLS_P
	self.nRows = Jm.toInt(math.ceil(Jm.f32(25 / self.nCols))) -- we expect to lay out 25 slots in all cases

	local SLOT_MARGIN, TITLE_HEIGHT = WndBag.SLOT_MARGIN, WndBag.TITLE_HEIGHT
	local windowWidth = self.slotWidth * self.nCols + SLOT_MARGIN * (self.nCols - 1)
	local windowHeight = TITLE_HEIGHT + self.slotHeight * self.nRows + SLOT_MARGIN * (self.nRows - 1)

	if PixelScene.landscape() then
		while self.slotHeight >= 24 and (windowHeight + 20 + self.chrome:marginTop()) > PixelScene.uiCamera.height do
			self.slotHeight -= 1
			windowHeight -= self.nRows
		end
	else
		while self.slotWidth >= 26 and (windowWidth + self.chrome:marginHor()) > PixelScene.uiCamera.width do
			self.slotWidth -= 1
			windowWidth -= self.nCols
		end
	end

	self:placeTitle(bag, windowWidth)

	self:placeItems(bag)

	self:resize(windowWidth, windowHeight)

	local i = 1
	for _, b in Dungeon.hero.belongings:getBags() do
		if b ~= nil then
			local tab = Class.make(BagTab, self, b, i)
			i += 1
			self:add(tab)
			tab:select(b == bag)
			if b == bag then
				self.selected = tab
			end
		end
	end

	self:layoutTabs()
end

function WndBag:getSelector(): any
	return self.selector
end

function WndBag.lastBag(selector: any): any
	local Dungeon = J.Dungeon
	if WndBag._lastBag ~= nil and Dungeon.hero.belongings.backpack:contains(WndBag._lastBag) then
		return Class.make(WndBag, WndBag._lastBag, selector)
	else
		return Class.make(WndBag, Dungeon.hero.belongings.backpack, selector)
	end
end

function WndBag.getBag(selector: any): any
	local Dungeon, Belongings = J.Dungeon, J.Belongings
	if selector:preferredBag() == Belongings.Backpack then
		return Class.make(WndBag, Dungeon.hero.belongings.backpack, selector)
	elseif selector:preferredBag() ~= nil then
		local bag = Dungeon.hero.belongings:getItem(selector:preferredBag())
		if bag ~= nil then
			return Class.make(WndBag, bag, selector)
		-- if a specific preferred bag isn't present, then the relevant items will be in backpack
		else
			return Class.make(WndBag, Dungeon.hero.belongings.backpack, selector)
		end
	end

	return WndBag.lastBag(selector)
end

function WndBag:placeTitle(bag: any, width: number)
	local PixelScene, Dungeon, Icons, Messages = J.PixelScene, J.Dungeon, J.Icons, J.Messages
	local BitmapText = J.BitmapText
	local TITLE_HEIGHT = WndBag.TITLE_HEIGHT
	local TITLE_COLOR = J.Window.TITLE_COLOR

	local titleWidth
	if Dungeon.energy == 0 then
		local gold = Class.make(J.ItemSprite, J.ItemSpriteSheet.GOLD, nil)
		gold.x = width - gold:width()
		gold.y = (TITLE_HEIGHT - gold:height()) / 2
		PixelScene.align(gold)
		self:add(gold)

		local amt = Class.make(BitmapText, tostring(Dungeon.gold), PixelScene.pixelFont)
		amt:hardlight(TITLE_COLOR)
		amt:measure()
		amt.x = width - gold:width() - amt:width() - 1
		amt.y = (TITLE_HEIGHT - amt:baseLine()) / 2 - 1
		PixelScene.align(amt)
		self:add(amt)

		titleWidth = amt.x
	else
		local gold = Icons.get(Icons.COIN_SML)
		gold.x = width - gold:width() - 0.5
		gold.y = 0
		PixelScene.align(gold)
		self:add(gold)

		local amt = Class.make(BitmapText, tostring(Dungeon.gold), PixelScene.pixelFont)
		amt:hardlight(TITLE_COLOR)
		amt:measure()
		amt.x = width - gold:width() - amt:width() - 2
		amt.y = 0
		PixelScene.align(amt)
		self:add(amt)

		titleWidth = amt.x

		local energy = Icons.get(Icons.ENERGY_SML)
		energy.x = width - energy:width()
		energy.y = gold:height()
		PixelScene.align(energy)
		self:add(energy)

		amt = Class.make(BitmapText, tostring(Dungeon.energy), PixelScene.pixelFont)
		amt:hardlight(0x44CCFF)
		amt:measure()
		amt.x = width - energy:width() - amt:width() - 1
		amt.y = energy.y
		PixelScene.align(amt)
		self:add(amt)

		titleWidth = math.min(titleWidth, amt.x)
	end

	local title = if self.selector ~= nil then self.selector:textPrompt() else nil
	local txtTitle = PixelScene.renderTextBlock(
		if title ~= nil then Messages.titleCase(title) else Messages.titleCase(bag:name()),
		8
	)
	txtTitle:hardlight(TITLE_COLOR)
	txtTitle:maxWidth(Jm.toInt(titleWidth) - 2)
	txtTitle:setPos(1, (TITLE_HEIGHT - txtTitle:height()) / 2 - 1)
	PixelScene.align(txtTitle)
	self:add(txtTitle)
end

function WndBag:placeItems(container: any)
	local Dungeon, ItemSpriteSheet = J.Dungeon, J.ItemSpriteSheet
	local Placeholder = WndBag.Placeholder

	-- Equipped items
	local stuff = Dungeon.hero.belongings
	self:placeItem(
		if stuff._weapon ~= nil then stuff._weapon else Class.make(Placeholder, ItemSpriteSheet.WEAPON_HOLDER)
	)
	self:placeItem(if stuff._armor ~= nil then stuff._armor else Class.make(Placeholder, ItemSpriteSheet.ARMOR_HOLDER))
	self:placeItem(
		if stuff._artifact ~= nil then stuff._artifact else Class.make(Placeholder, ItemSpriteSheet.ARTIFACT_HOLDER)
	)
	self:placeItem(if stuff._misc ~= nil then stuff._misc else Class.make(Placeholder, ItemSpriteSheet.SOMETHING))
	self:placeItem(if stuff._ring ~= nil then stuff._ring else Class.make(Placeholder, ItemSpriteSheet.RING_HOLDER))

	local equipped = 5

	-- the container itself if it's not the root backpack
	if container ~= Dungeon.hero.belongings.backpack then
		self:placeItem(container)
		self.count -= 1 -- don't count this one, as it's not actually inside of itself
	elseif stuff._secondWep ~= nil then
		-- second weapon always goes to the front of view on main bag
		self:placeItem(stuff._secondWep)
		equipped += 1
	end

	-- Items in the bag, except other containers (they have tags at the bottom)
	local Bag = J.Bag
	for _, item in container.items:toArray() do
		if not Class.isA(item, Bag) then
			self:placeItem(item)
		else
			self.count += 1
		end
	end

	-- Free Space
	while (self.count - equipped) < container:capacity() do
		self:placeItem(nil)
	end
end

function WndBag:placeItem(item: any)
	local Dungeon, Game = J.Dungeon, J.Game
	local SLOT_MARGIN = WndBag.SLOT_MARGIN

	self.count += 1

	local x = self.col * (self.slotWidth + SLOT_MARGIN)
	local y = WndBag.TITLE_HEIGHT + self.row * (self.slotHeight + SLOT_MARGIN)

	local wnd = self
	local slot = Class.make(J.InventorySlot, item)
	function slot.onClick(_slot: any)
		local lastBag = WndBag._lastBag
		if lastBag ~= item and not lastBag:contains(item) and not item:isEquipped(Dungeon.hero) then
			wnd:hide()
		elseif wnd.selector ~= nil then
			if wnd.selector:hideAfterSelecting() then
				wnd:hide()
			end
			wnd.selector:onSelect(item)
		else
			Game.scene():addToFront(Class.make(J.WndUseItem, wnd, item))
		end
	end
	function slot.onRightClick(s: any)
		local lastBag = WndBag._lastBag
		if lastBag ~= item and not lastBag:contains(item) and not item:isEquipped(Dungeon.hero) then
			wnd:hide()
		elseif wnd.selector ~= nil then
			if wnd.selector:hideAfterSelecting() then
				wnd:hide()
			end
			wnd.selector:onSelect(item)
		else
			local r = Class.make(J.RightClickMenu, item)
			function r.onSelect(_menu: any, _index: number)
				wnd:hide()
			end
			s.parent:addToFront(r)
			r._camera = s:camera()
			local mousePos = J.PointerEvent.currentHoverPos()
			mousePos = s:camera():screenToCamera(Jm.toInt(mousePos.x), Jm.toInt(mousePos.y))
			r:setPos(mousePos.x - 3, mousePos.y - 3)
		end
	end
	function slot.onLongClick(_slot: any): boolean
		if wnd.selector == nil and item:defaultAction() ~= nil then
			wnd:hide()
			J.QuickSlotButton.set(item)
			return true
		elseif wnd.selector ~= nil then
			Game.scene():addToFront(Class.make(J.WndInfoItem, item))
			return true
		else
			return false
		end
	end
	slot:setRect(x, y, self.slotWidth, self.slotHeight)
	self:add(slot)

	if item == nil or (self.selector ~= nil and not self.selector:itemSelectable(item)) then
		slot:enable(false)
	end

	self.col += 1
	if self.col >= self.nCols then
		self.col = 0
		self.row += 1
	end
end

function WndBag:onSignal(event: any): boolean
	local KeyBindings, SPDAction = J.KeyBindings, J.SPDAction
	if event.pressed and KeyBindings.getActionForKey(event) == SPDAction.INVENTORY then
		self:onBackPressed()
		return true
	else
		return WndTabbed.onSignal(self, event)
	end
end

function WndBag:onBackPressed()
	if self.selector ~= nil then
		self.selector:onSelect(nil)
	end
	WndTabbed.onBackPressed(self)
end

function WndBag:onClick(tab: any)
	local Game = J.Game
	self:hide()
	local w = Class.make(WndBag, tab.bag, self.selector)
	if Class.isA(Game.scene(), J.GameScene) then
		J.GameScene.show(w)
	else
		Game.scene():addToFront(w)
	end
end

function WndBag:hide()
	WndTabbed.hide(self)
	if WndBag.INSTANCE == self then
		WndBag.INSTANCE = nil
	end
end

function WndBag:tabHeight(): number
	return 20
end

function WndBag:icon(bag: any): any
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

-- ---------------- BagTab ----------------

BagTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBag$BagTab", WndTabbed.IconTab)
WndBag.BagTab = BagTab

function BagTab:init(outer: any, bag: any, index: number)
	WndTabbed.IconTab.init(self, outer, outer:icon(bag))

	self.bag = bag
	self.index = index
end

function BagTab:keyAction(): any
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
	end
	return SPDAction.BAG_1
end

function BagTab:hoverText(): string?
	return J.Messages.titleCase(self.bag:name())
end

-- ---------------- Placeholder ----------------

local Placeholder = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBag$Placeholder", J.Item)
WndBag.Placeholder = Placeholder

function Placeholder:init(image: number)
	J.Item.init(self)
	self._image = image
end

function Placeholder:name(): string?
	return nil
end

function Placeholder:isIdentified(): boolean
	return true
end

function Placeholder:isEquipped(_hero: any): boolean
	return true
end

-- ---------------- ItemSelector ----------------

local ItemSelector = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBag$ItemSelector")
WndBag.ItemSelector = ItemSelector

function ItemSelector:init() end

-- abstract String textPrompt()

function ItemSelector:preferredBag(): any
	return nil -- defaults to last bag opened
end

function ItemSelector:hideAfterSelecting(): boolean
	return true -- defaults to hiding the window when an item is picked
end

-- abstract boolean itemSelectable(Item item)
-- abstract void onSelect(Item item)

return WndBag
