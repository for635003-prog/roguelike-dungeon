-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Button.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The hot area is an anonymous PointerArea in the original: here a PointerArea with its handlers
-- assigned, calling back into the button. The key listener is a table with onSignal.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Component = J.Component
local Button = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Button", Component)

Button.longClick = J.Jm.f32(0.5)

-- only one button should be pressed at a time
Button.pressedButton = nil :: any

function Button:init()
	-- fields read by createChildren's listeners before Java's initializers would run
	self.pressTime = 0
	self.clickReady = false
	self.hoverTip = nil
	Component.init(self)
end

function Button:createChildren()
	local button = self
	local PointerEvent = J.PointerEvent
	local hotArea = Class.make(J.PointerArea, 0, 0, 0, 0)
	function hotArea.onPointerDown(_area: any, _event: any)
		Button.pressedButton = button
		button.pressTime = 0
		button.clickReady = true
		button:onPointerDown()
	end
	function hotArea.onPointerUp(_area: any, _event: any)
		if Button.pressedButton == button then
			Button.pressedButton = nil
		else
			-- cancel any potential click, only one button can be activated at a time
			button.clickReady = false
		end
		button:onPointerUp()
	end
	function hotArea.onClick(_area: any, event: any)
		if button.clickReady then
			button:killTooltip()
			if event.button == PointerEvent.RIGHT then
				button:onRightClick()
			elseif event.button == PointerEvent.MIDDLE then
				button:onMiddleClick()
			else
				button:onClick()
			end
		end
	end
	function hotArea.onHoverStart(_area: any, _event: any)
		local text = button:hoverText()
		if text ~= nil then
			local KeyBindings, ControllerHandler = J.KeyBindings, J.ControllerHandler
			local key = 0
			if button:keyAction() ~= nil then
				key = KeyBindings.getFirstKeyForAction(button:keyAction(), ControllerHandler.controllerActive)
			end

			if key == 0 and button:secondaryTooltipAction() ~= nil then
				key = KeyBindings.getFirstKeyForAction(
					button:secondaryTooltipAction(),
					ControllerHandler.controllerActive
				)
			end

			if key ~= 0 then
				text ..= " _(" .. KeyBindings.getKeyName(key) .. ")_"
			end
			button.hoverTip = Class.make(J.Tooltip, button, text, 80)
			local parent = button.parent
			while parent.parent ~= nil do
				parent = parent.parent
			end
			parent:addToFront(button.hoverTip)
			button.hoverTip._camera = button:camera()
			button:alignTooltip(button.hoverTip)
		end
	end
	function hotArea.onHoverEnd(_area: any, _event: any)
		button:killTooltip()
	end
	self.hotArea = hotArea
	self:add(hotArea)

	local keyListener = {}
	function keyListener.onSignal(_listener: any, event: any): boolean
		local KeyBindings = J.KeyBindings
		if button.active and KeyBindings.getActionForKey(event) == button:keyAction() then
			if event.pressed then
				Button.pressedButton = button
				button.pressTime = 0
				button.clickReady = true
				button:onPointerDown()
			else
				button:onPointerUp()
				if Button.pressedButton == button then
					Button.pressedButton = nil
					if button.clickReady then
						button:onClick()
					end
				end
			end
			return true
		end
		return false
	end
	self.keyListener = keyListener
	J.KeyEvent.addKeyListener(keyListener)
end

function Button:keyAction(): any
	return nil
end

-- used in cases where the main key action isn't bound, but a secondary action can be used for the tooltip
function Button:secondaryTooltipAction(): any
	return nil
end

function Button:update()
	Component.update(self)

	self.hotArea.active = self.visible

	if Button.pressedButton == self then
		self.pressTime += J.Game.elapsed
		if self.pressTime >= Button.longClick then
			Button.pressedButton = nil
			if self:onLongClick() then
				self.hotArea:reset()
				self.clickReady = false -- did a long click, can't do a regular one
				self:onPointerUp()

				if J.SPDSettings.vibration() then
					J.Game.vibrate(50)
				end
			end
		end
	end
end

function Button:onPointerDown() end
function Button:onPointerUp() end
function Button:onClick() end -- left click, default key type
function Button:onRightClick() end
function Button:onMiddleClick() end
function Button:onLongClick(): boolean
	return false
end

function Button:hoverText(): string?
	return nil
end

-- TODO might be nice for more flexibility here
function Button:alignTooltip(tip: any)
	tip:setPos(self.x, self.y - tip:height() - 1)
	local cam = self:camera()
	-- shift left if there's no room on the right
	if tip:right() > (cam.width + cam.scroll.x) then
		tip:setPos(tip:left() - (tip:right() - (cam.width + cam.scroll.x)), tip:top())
	end
	-- move to the bottom if there's no room on top
	if tip:top() < 0 then
		tip:setPos(tip:left(), self:bottom() + 1)
	end
end

function Button:killTooltip()
	if self.hoverTip ~= nil then
		self.hoverTip:killAndErase()
		self.hoverTip = nil
	end
end

function Button:layout()
	local hotArea = self.hotArea
	hotArea.x = self.x
	hotArea.y = self.y
	hotArea._width = self._width
	hotArea._height = self._height
end

function Button:destroy()
	Component.destroy(self)
	J.KeyEvent.removeKeyListener(self.keyListener)
	self:killTooltip()
end

function Button:givePointerPriority()
	self.hotArea:givePointerPriority()
end

return Button
