-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/input/KeyEvent.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Keys pressed since the last frame wait in a queue that Game.update empties once a frame through a
-- stack-mode Signal: the newest listener hears a key first and a true answer stops it. Keys bound to
-- LEFT_CLICK, RIGHT_CLICK or MIDDLE_CLICK press the controller's pointer instead.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local KeyEvent = Class.new("com.watabou.input.KeyEvent")

-- new KeyEvent(code, pressed)
function KeyEvent:init(code: number, pressed: boolean)
	self.code = code
	self.pressed = pressed
end

-- **********************
-- *** Static members ***
-- **********************

local keySignal: any

-- Accumulated key events
local keyEvents: any

function KeyEvent.__clinit()
	keySignal = Class.make(J.Signal, true)
	keyEvents = Class.make(J.ArrayList)
end

function KeyEvent.addKeyListener(listener: any)
	keySignal:add(listener)
end

function KeyEvent.removeKeyListener(listener: any)
	keySignal:remove(listener)
end

function KeyEvent.clearListeners()
	keySignal:removeAll()
end

function KeyEvent.addKeyEvent(event: any)
	keyEvents:add(event)
end

function KeyEvent.processKeyEvents()
	if keyEvents:isEmpty() then
		return
	end

	local KeyBindings, GameAction = J.KeyBindings, J.GameAction
	local ControllerHandler, PointerEvent = J.ControllerHandler, J.PointerEvent
	for _, k in keyEvents do
		if KeyBindings.getActionForKey(k) == GameAction.LEFT_CLICK then
			J.Game.inputHandler:emulateTouch(ControllerHandler.CONTROLLER_POINTER_ID, PointerEvent.LEFT, k.pressed)
			if KeyBindings.bindingKey then
				keySignal:dispatch(k)
			end
		elseif KeyBindings.getActionForKey(k) == GameAction.RIGHT_CLICK then
			J.Game.inputHandler:emulateTouch(ControllerHandler.CONTROLLER_POINTER_ID, PointerEvent.RIGHT, k.pressed)
			if KeyBindings.bindingKey then
				keySignal:dispatch(k)
			end
		elseif KeyBindings.getActionForKey(k) == GameAction.MIDDLE_CLICK then
			J.Game.inputHandler:emulateTouch(ControllerHandler.CONTROLLER_POINTER_ID, PointerEvent.MIDDLE, k.pressed)
			if KeyBindings.bindingKey then
				keySignal:dispatch(k)
			end
		else
			keySignal:dispatch(k)
		end
	end
	keyEvents:clear()
end

function KeyEvent.isKeyboardKey(keyCode: number): boolean
	return keyCode == 0 or not J.ControllerHandler.icControllerKey(keyCode)
end

return KeyEvent
