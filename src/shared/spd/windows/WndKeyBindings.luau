-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndKeyBindings.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The inner classes BindingItem and WndChangeBinding are WndKeyBindings.BindingItem and
-- WndKeyBindings.WndChangeBinding; both read their window's bindings, so it is the first argument
-- of their constructors and their field `outer`, as Java passes `WndKeyBindings.this`. The static
-- `controller` is WndKeyBindings.controller, set by the constructor as the original's is. The
-- anonymous ScrollPane and RedButtons are objects of their classes with onClick assigned.
-- BindingItem's `onClick(x, y)` is private and called only by the list. Layout arithmetic is in
-- Jm.f32.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndKeyBindings = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndKeyBindings", Window)

local WIDTH = 135

local BTN_HEIGHT = 16

local COL1_CENTER = WIDTH // 5
local COL2_CENTER = 5 * WIDTH // 10
local COL3_CENTER = 7 * WIDTH // 10
local COL4_CENTER = 9 * WIDTH // 10

WndKeyBindings.controller = false

local BindingItem, WndChangeBinding

function WndKeyBindings:init(controller: boolean)
	Window.init(self)
	self.listItems = Class.make(J.ArrayList)

	local PixelScene, Messages, KeyBindings, SPDAction = J.PixelScene, J.Messages, J.KeyBindings, J.SPDAction
	local RenderedTextBlock, ColorBlock, GameAction = J.RenderedTextBlock, J.ColorBlock, J.GameAction

	WndKeyBindings.controller = controller

	self.changedBindings = if controller then KeyBindings.getAllControllerBindings() else KeyBindings.getAllBindings()

	local ttlAction = PixelScene.renderTextBlock(Messages.get(self, "ttl_action"), 9)
	ttlAction:setPos(f32(COL1_CENTER - ttlAction:width() / 2), f32(BTN_HEIGHT - ttlAction:height()) / 2)
	self:add(ttlAction)

	local ttlSep1 = Class.make(ColorBlock, 1, BTN_HEIGHT, 0xFF222222)
	ttlSep1.x = f32(f32(f32(0.4) * WIDTH) - 1)
	self:add(ttlSep1)

	local ttlKey1 = PixelScene.renderTextBlock(Messages.get(self, "ttl_key1"), 6)
	ttlKey1:maxWidth(WIDTH // 5)
	ttlKey1:align(RenderedTextBlock.CENTER_ALIGN)
	ttlKey1:setPos(f32(COL2_CENTER - ttlKey1:width() / 2), f32(BTN_HEIGHT - ttlKey1:height()) / 2)
	self:add(ttlKey1)

	local ttlSep2 = Class.make(ColorBlock, 1, BTN_HEIGHT, 0xFF222222)
	ttlSep2.x = f32(f32(f32(0.6) * WIDTH) - 1)
	self:add(ttlSep2)

	local ttlKey2 = PixelScene.renderTextBlock(Messages.get(self, "ttl_key2"), 6)
	ttlKey2:maxWidth(WIDTH // 5)
	ttlKey2:align(RenderedTextBlock.CENTER_ALIGN)
	ttlKey2:setPos(f32(COL3_CENTER - ttlKey2:width() / 2), f32(BTN_HEIGHT - ttlKey2:height()) / 2)
	self:add(ttlKey2)

	local ttlSep3 = Class.make(ColorBlock, 1, BTN_HEIGHT, 0xFF222222)
	ttlSep3.x = f32(f32(f32(0.8) * WIDTH) - 1)
	self:add(ttlSep3)

	local ttlKey3 = PixelScene.renderTextBlock(Messages.get(self, "ttl_key3"), 6)
	ttlKey3:maxWidth(WIDTH // 5)
	ttlKey3:align(RenderedTextBlock.CENTER_ALIGN)
	ttlKey3:setPos(f32(COL4_CENTER - ttlKey2:width() / 2), f32(BTN_HEIGHT - ttlKey2:height()) / 2)
	self:add(ttlKey3)

	local ttlSep4 = Class.make(ColorBlock, WIDTH, 1, 0xFF222222)
	ttlSep4.y = BTN_HEIGHT
	self:add(ttlSep4)

	local bindingsList = Class.make(J.Component)
	self.bindingsList = bindingsList

	local wnd = self
	local scrollingList = Class.make(J.ScrollPane, bindingsList)
	function scrollingList.onClick(_pane: any, x: number, y: number)
		for _, i in wnd.listItems do
			if i:onClick(x, y) then
				break
			end
		end
	end

	self:add(scrollingList)

	local y = 0

	if controller then
		local controllerInfo = PixelScene.renderTextBlock(Messages.get(self, "controller_info"), 6)
		controllerInfo:maxWidth(WIDTH)
		controllerInfo:setPos(0, 2)
		controllerInfo:hardlight(Window.TITLE_COLOR)
		bindingsList:add(controllerInfo)
		y = Jm.toInt(controllerInfo:bottom()) + 3

		local sep = Class.make(ColorBlock, WIDTH, 1, 0xFF222222)
		sep.y = y
		bindingsList:add(sep)
	end

	local defaults = if controller then SPDAction.getControllerDefaults() else SPDAction.getDefaults()

	local actionList = GameAction.allActions()
	for _, action in actionList:toArray() do
		-- start at 1. No bindings for NONE;
		-- mouse bindings are only available to controllers
		if
			action:code() < 1
			or (
				(
					action == GameAction.LEFT_CLICK
					or action == GameAction.RIGHT_CLICK
					or action == GameAction.MIDDLE_CLICK
				) and not controller
			)
		then
			actionList:remove(action)

		-- actions with no default binding are moved to the end of the list
		elseif not defaults:containsValue(action) then
			actionList:remove(action)
			actionList:add(action)
		end
	end

	for _, action in actionList do
		local item = Class.make(BindingItem, self, action)
		item:setRect(0, y, WIDTH, BindingItem.HEIGHT)
		bindingsList:addToBack(item)
		self.listItems:add(item)
		-- y is an int: the compound assignment casts back
		y = Jm.toInt(y + item:height())
	end
	bindingsList:setSize(WIDTH, y + 1)

	self:resize(
		WIDTH,
		math.min(BTN_HEIGHT * 3 + 3 + BindingItem.HEIGHT * self.listItems:size(), PixelScene.uiCamera.height - 20)
	)

	local RedButton = J.RedButton
	local btnDefaults = Class.make(RedButton, Messages.get(self, "default"), 9)
	function btnDefaults.onClick(_b: any)
		wnd.changedBindings = if controller then SPDAction.getControllerDefaults() else SPDAction.getDefaults()
		for _, i in wnd.listItems do
			local key1 = 0
			local key2 = 0
			local key3 = 0
			for _, k in wnd.changedBindings:keySet() do
				if wnd.changedBindings:get(k) == i.gameAction then
					if key1 == 0 then
						key1 = k
					elseif key2 == 0 then
						key2 = k
					else
						key3 = k
					end
				end
			end
			i:updateBindings(key1, key2, key3)
		end
	end
	btnDefaults:setRect(0, self.height - BTN_HEIGHT * 2 - 1, WIDTH, BTN_HEIGHT)
	self:add(btnDefaults)

	local btnConfirm = Class.make(RedButton, Messages.get(self, "confirm"), 9)
	function btnConfirm.onClick(_b: any)
		if controller then
			KeyBindings.setAllControllerBindings(wnd.changedBindings)
		else
			KeyBindings.setAllBindings(wnd.changedBindings)
		end
		SPDAction.saveBindings()
		wnd:hide()
	end
	btnConfirm:setRect(0, self.height - BTN_HEIGHT, WIDTH // 2, BTN_HEIGHT)
	self:add(btnConfirm)

	local btnCancel = Class.make(RedButton, Messages.get(self, "cancel"), 9)
	function btnCancel.onClick(_b: any)
		wnd:hide() -- close and don't save
	end
	btnCancel:setRect(WIDTH // 2 + 1, self.height - BTN_HEIGHT, WIDTH // 2 - 1, BTN_HEIGHT)
	self:add(btnCancel)

	scrollingList:setRect(0, BTN_HEIGHT + 1, WIDTH, f32(btnDefaults:top() - BTN_HEIGHT - 1))
end

-- offset(int, int); Window's offset(Point) hands on to it
function WndKeyBindings:offset(xOffset: any, yOffset: number?)
	if yOffset == nil then
		Window.offset(self, xOffset)
		return
	end
	Window.offset(self, xOffset, yOffset)
	self.bindingsList:setPos(self.bindingsList:left(), self.bindingsList:top()) -- calls layout
end

function WndKeyBindings:onBackPressed()
	-- do nothing, avoids accidental back presses which would lose progress.
end

-- ---------------- BindingItem ----------------

BindingItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndKeyBindings$BindingItem", J.Component)
WndKeyBindings.BindingItem = BindingItem

BindingItem.HEIGHT = 13

local CHANGED = 0xFFFF44 -- Window.TITLE_COLOR
local DEFAULT = 0xFFFFFF
local UNBOUND = 0x888888
local UNBOUND_CHANGED = 0x888822

function BindingItem:init(outer: any, action: any)
	self.outer = outer
	J.Component.init(self)

	local PixelScene, Messages, KeyBindings = J.PixelScene, J.Messages, J.KeyBindings

	self.gameAction = action

	self.actionName = PixelScene.renderTextBlock(Messages.get(WndKeyBindings, action:name()), 6)
	self.actionName:setHightlighting(false)
	self:add(self.actionName)

	local keys
	if WndKeyBindings.controller then
		keys = KeyBindings.getControllerKeysForAction(action)
	else
		keys = KeyBindings.getKeyboardKeysForAction(action)
	end
	self.key1 = if keys:isEmpty() then 0 else keys:removeAt(0)
	self.origKey1 = self.key1
	self.key2 = if keys:isEmpty() then 0 else keys:removeAt(0)
	self.origKey2 = self.key2
	self.key3 = if keys:isEmpty() then 0 else keys:removeAt(0)
	self.origKey3 = self.key3

	self.key1Name = PixelScene.renderTextBlock(KeyBindings.getKeyName(self.key1), 6)
	if self.key1 == 0 then
		self.key1Name:hardlight(UNBOUND)
	end
	self:add(self.key1Name)

	self.key2Name = PixelScene.renderTextBlock(KeyBindings.getKeyName(self.key2), 6)
	if self.key2 == 0 then
		self.key2Name:hardlight(UNBOUND)
	end
	self:add(self.key2Name)

	self.key3Name = PixelScene.renderTextBlock(KeyBindings.getKeyName(self.key3), 6)
	if self.key3 == 0 then
		self.key3Name:hardlight(UNBOUND)
	end
	self:add(self.key3Name)

	local ColorBlock = J.ColorBlock
	self.sep1 = Class.make(ColorBlock, 1, 1, 0xFF222222)
	self:add(self.sep1)

	self.sep2 = Class.make(ColorBlock, 1, 1, 0xFF222222)
	self:add(self.sep2)

	self.sep3 = Class.make(ColorBlock, 1, 1, 0xFF222222)
	self:add(self.sep3)

	self.sep4 = Class.make(ColorBlock, 1, 1, 0xFF222222)
	self:add(self.sep4)
end

function BindingItem:updateBindings(first: number, second: number, third: number)
	local KeyBindings = J.KeyBindings
	if second == 0 and third ~= 0 then
		second = third
		third = 0
	end
	if first == 0 and second ~= 0 then
		first = second
		second = 0
	end

	self.key1 = first
	self.key2 = second
	self.key3 = third

	self.key1Name:text(KeyBindings.getKeyName(self.key1))
	if self.key1 ~= self.origKey1 then
		self.key1Name:hardlight(if self.key1 == 0 then UNBOUND_CHANGED else CHANGED)
	else
		self.key1Name:hardlight(if self.key1 == 0 then UNBOUND else DEFAULT)
	end

	self.key2Name:text(KeyBindings.getKeyName(self.key2))
	if self.key2 ~= self.origKey2 then
		self.key2Name:hardlight(if self.key2 == 0 then UNBOUND_CHANGED else CHANGED)
	else
		self.key2Name:hardlight(if self.key2 == 0 then UNBOUND else DEFAULT)
	end

	self.key3Name:text(KeyBindings.getKeyName(self.key3))
	if self.key3 ~= self.origKey3 then
		self.key3Name:hardlight(if self.key3 == 0 then UNBOUND_CHANGED else CHANGED)
	else
		self.key3Name:hardlight(if self.key3 == 0 then UNBOUND else DEFAULT)
	end

	self:layout()
end

function BindingItem:layout()
	J.Component.layout(self)
	local width, height, x, y = self._width, self._height, self.x, self.y

	self.actionName:maxWidth(Jm.toInt(f32(2 * width / 5)))
	self.key1Name:maxWidth(Jm.toInt(f32(width / 5)) - 2)
	self.key2Name:maxWidth(Jm.toInt(f32(width / 5)) - 2)
	self.key3Name:maxWidth(Jm.toInt(f32(width / 5)) - 2)

	self.actionName:setPos(x, f32(y + f32(self:height() - self.actionName:height()) / 2))
	local function keyY(name: any): number
		return f32(f32(y + f32(0.5)) + f32(self:height() - name:height()) / 2)
	end
	self.key1Name:setPos(f32(x + f32(2 * self:width() / 5) + 1), keyY(self.key1Name))
	self.key2Name:setPos(f32(x + f32(3 * self:width() / 5) + 1), keyY(self.key2Name))
	self.key3Name:setPos(f32(x + f32(4 * self:width() / 5) + 1), keyY(self.key3Name))

	self.sep1:size(width, 1)
	self.sep1.x = x
	self.sep1.y = self:bottom()

	self.sep2:size(1, height)
	self.sep2.x = f32(self.key1Name:left() - 2)
	self.sep2.y = y

	self.sep3:size(1, height)
	self.sep3.x = f32(self.key2Name:left() - 2)
	self.sep3.y = y

	self.sep4:size(1, height)
	self.sep4.x = f32(self.key3Name:left() - 2)
	self.sep4.y = y
end

function BindingItem:onClick(x: number, y: number): boolean
	if self:inside(x, y) then
		local scene = J.ShatteredPixelDungeon.scene()
		local outer, gameAction = self.outer, self.gameAction
		-- assigning third key
		if x >= f32(f32(self.x + f32(4 * self:width() / 5)) - 1) and self.key2 ~= 0 then
			scene:addToFront(Class.make(WndChangeBinding, outer, gameAction, self, 3, self.key3, self.key1, self.key2))

		-- assigning second key
		elseif x >= f32(f32(self.x + f32(3 * self:width() / 5)) - 1) and self.key1 ~= 0 then
			scene:addToFront(Class.make(WndChangeBinding, outer, gameAction, self, 2, self.key2, self.key1, self.key3))

		-- assigning first key
		elseif x >= f32(self.x + f32(2 * self:width() / 5)) then
			scene:addToFront(Class.make(WndChangeBinding, outer, gameAction, self, 1, self.key1, self.key2, self.key3))
		end
		return true
	else
		return false
	end
end

-- ---------------- WndChangeBinding ----------------

WndChangeBinding = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndKeyBindings$WndChangeBinding", Window)
WndKeyBindings.WndChangeBinding = WndChangeBinding

function WndChangeBinding:init(
	outer: any,
	action: any,
	listItem: any,
	keyAssigning: number,
	curKeyCode: number,
	otherBoundKey1: number,
	otherBoundKey2: number
)
	Window.init(self)
	self.outer = outer
	self.changedKeyCode = -1
	self.changedAction = nil

	local PixelScene, Messages, KeyBindings, GameAction = J.PixelScene, J.Messages, J.KeyBindings, J.GameAction
	local RedButton, ShatteredPixelDungeon = J.RedButton, J.ShatteredPixelDungeon

	self.curKeyCode = curKeyCode
	self.otherBoundKey1 = otherBoundKey1
	self.otherBoundKey2 = otherBoundKey2

	local descKey = ""
	if keyAssigning == 1 then
		descKey = "desc_first"
	elseif keyAssigning == 2 then
		descKey = "desc_second"
	elseif keyAssigning == 3 then
		descKey = "desc_third"
	end
	local desc = PixelScene.renderTextBlock(
		Messages.get(self, descKey, Messages.get(WndKeyBindings, action:name()), KeyBindings.getKeyName(curKeyCode)),
		6
	)
	desc:maxWidth(WIDTH)
	desc:setRect(0, 0, WIDTH, desc:height())
	self:add(desc)

	local curBind =
		PixelScene.renderTextBlock(Messages.get(self, "desc_current", KeyBindings.getKeyName(curKeyCode)), 6)
	curBind:maxWidth(WIDTH)
	curBind:setRect(f32(WIDTH - curBind:width()) / 2, f32(desc:bottom() + 6), WIDTH, curBind:height())
	self:add(curBind)

	self.changedKey = PixelScene.renderTextBlock(6)
	self.changedKey:maxWidth(WIDTH)
	self.changedKey:setRect(0, f32(curBind:bottom() + 2), WIDTH, self.changedKey:height())
	self:add(self.changedKey)

	self.warnErr = PixelScene.renderTextBlock(6)
	self.warnErr:maxWidth(WIDTH)
	self.warnErr:setRect(0, f32(self.changedKey:bottom() + 10), WIDTH, self.warnErr:height())
	self:add(self.warnErr)

	local wnd = self
	self.btnUnbind = Class.make(RedButton, Messages.get(self, "unbind"), 9)
	function self.btnUnbind.onClick(_b: any)
		if action == GameAction.LEFT_CLICK and listItem.key2 == 0 and listItem.key3 == 0 then
			ShatteredPixelDungeon.scene()
				:addToFront(Class.make(J.WndMessage, Messages.get(WndChangeBinding, "cant_unbind")))
		else
			wnd:onSignal(Class.make(J.KeyEvent, 0, true))
		end
	end
	self.btnUnbind:setRect(0, f32(self.warnErr:bottom() + 6), WIDTH, BTN_HEIGHT)
	self:add(self.btnUnbind)

	self.btnConfirm = Class.make(RedButton, Messages.get(self, "confirm"), 9)
	function self.btnConfirm.onClick(_b: any)
		local changedBindings = outer.changedBindings
		local changedKeyCode = wnd.changedKeyCode
		if changedKeyCode ~= -1 then
			changedBindings:remove(changedKeyCode)
			changedBindings:remove(listItem.key1)
			changedBindings:remove(listItem.key2)
			changedBindings:remove(listItem.key3)

			if keyAssigning == 1 then
				if changedKeyCode ~= 0 then
					changedBindings:put(changedKeyCode, action)
				end
				if listItem.key2 ~= 0 then
					changedBindings:put(listItem.key2, action)
				end
				if listItem.key3 ~= 0 then
					changedBindings:put(listItem.key3, action)
				end
				listItem:updateBindings(changedKeyCode, listItem.key2, listItem.key3)
			elseif keyAssigning == 2 then
				if listItem.key1 ~= 0 then
					changedBindings:put(listItem.key1, action)
				end
				if changedKeyCode ~= 0 then
					changedBindings:put(changedKeyCode, action)
				end
				if listItem.key3 ~= 0 then
					changedBindings:put(listItem.key3, action)
				end
				listItem:updateBindings(listItem.key1, changedKeyCode, listItem.key3)
			else
				if listItem.key1 ~= 0 then
					changedBindings:put(listItem.key1, action)
				end
				if listItem.key2 ~= 0 then
					changedBindings:put(listItem.key2, action)
				end
				if changedKeyCode ~= 0 then
					changedBindings:put(changedKeyCode, action)
				end
				listItem:updateBindings(listItem.key1, listItem.key2, changedKeyCode)
			end

			local changedAction = wnd.changedAction
			if changedAction ~= nil then
				if changedAction.key1 == changedKeyCode then
					changedAction:updateBindings(0, changedAction.key2, changedAction.key3)
				elseif changedAction.key2 == changedKeyCode then
					changedAction:updateBindings(changedAction.key1, 0, changedAction.key3)
				elseif changedAction.key3 == changedKeyCode then
					changedAction:updateBindings(changedAction.key1, changedAction.key2, 0)
				end
			end
		end

		wnd:hide()
	end
	self.btnConfirm:setRect(0, f32(self.btnUnbind:bottom() + 1), WIDTH // 2, BTN_HEIGHT)
	self.btnConfirm:enable(false)
	self:add(self.btnConfirm)

	self.btnCancel = Class.make(RedButton, Messages.get(self, "cancel"), 9)
	function self.btnCancel.onClick(_b: any)
		wnd:hide()
	end
	self.btnCancel:setRect(
		f32(self.btnConfirm:right() + 1),
		f32(self.btnUnbind:bottom() + 1),
		WIDTH // 2 - 1,
		BTN_HEIGHT
	)
	self:add(self.btnCancel)

	self:resize(WIDTH, Jm.toInt(self.btnCancel:bottom()))
	KeyBindings.bindingKey = true
end

function WndChangeBinding:onSignal(event: any): boolean
	local KeyBindings, GameAction, PointerEvent = J.KeyBindings, J.GameAction, J.PointerEvent
	local Messages, CharSprite = J.Messages, J.CharSprite

	-- ignore left clicks if we are pressing a button
	if KeyBindings.getActionForKey(event) == GameAction.LEFT_CLICK then
		local hover = PointerEvent.currentHoverPos()
		local hoverPos = self:camera():screenToCamera(Jm.toInt(hover.x), Jm.toInt(hover.y))
		if self.btnUnbind:inside(hoverPos.x, hoverPos.y) then
			return true
		end
		if self.btnConfirm:inside(hoverPos.x, hoverPos.y) then
			return true
		end
		if self.btnCancel:inside(hoverPos.x, hoverPos.y) then
			return true
		end
	end

	-- ignore controller buttons on key bindings, and vice-versa
	if WndKeyBindings.controller and not J.ControllerHandler.icControllerKey(event.code) then
		return true
	elseif not WndKeyBindings.controller and not J.KeyEvent.isKeyboardKey(event.code) then
		return true
	end

	if event.pressed then
		local changedBindings = self.outer.changedBindings
		self.changedKey:text(Messages.get(self, "changed_bind", KeyBindings.getKeyName(event.code)))
		self.changedKey:setPos(f32(WIDTH - self.changedKey:width()) / 2, self.changedKey:top())

		self.changedKeyCode = event.code
		self.changedAction = nil

		if
			event.code ~= 0
			and (
				event.code == self.curKeyCode
				or event.code == self.otherBoundKey1
				or event.code == self.otherBoundKey2
			)
		then
			self.warnErr:text(Messages.get(self, "error"))
			self.warnErr:hardlight(CharSprite.NEGATIVE)
			self.btnConfirm:enable(false)
		elseif event.code ~= 0 and changedBindings:get(self.changedKeyCode) ~= nil then
			for _, i in self.outer.listItems do
				if i.gameAction == changedBindings:get(self.changedKeyCode) then
					self.changedAction = i
					break
				end
			end
			self.warnErr:text(
				Messages.get(
					self,
					"warning",
					Messages.get(WndKeyBindings, changedBindings:get(self.changedKeyCode):name())
				)
			)
			self.warnErr:hardlight(CharSprite.WARNING)
			self.btnConfirm:enable(true)
		else
			self.warnErr:text(" ")
			self.btnConfirm:enable(true)
		end
	end

	return true
end

function WndChangeBinding:destroy()
	Window.destroy(self)
	J.KeyBindings.bindingKey = false
end

return WndKeyBindings
