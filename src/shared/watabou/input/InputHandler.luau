-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/input/InputHandler.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The first processor in libGDX's chain: it turns the platform's raw presses, drags, moves, keys
-- and wheel turns into the event queues, and Game.update empties those once a frame through
-- processAllEvents(). The platform calls the chain (an InputMultiplexer) as a libGDX backend does;
-- on Roblox that is src/client/Platform/Input.luau, in the pixels of the presenter's root frame.
--
-- `input` is libGDX's Input, which Game passes as Gdx.input: an object with
-- setInputProcessor(processor) and setCatchKey(keycode, catch). The port's Game makes the handler
-- without one, so it is taken from the platform (Game.platform.input); with neither (tests) the
-- chain is only reached through `multiplexer`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local GdxInput = J.GdxInput
local InputHandler = Class.new("com.watabou.input.InputHandler", GdxInput.InputAdapter)

-- new InputHandler(input)
function InputHandler:init(input: any?)
	if input == nil then
		local platform = J.Game.platform
		input = if platform ~= nil then platform.input else nil
	end
	local Keys = GdxInput.Keys
	self.multiplexer = Class.make(GdxInput.InputMultiplexer)
	if input ~= nil then
		input:setInputProcessor(self.multiplexer)
	end
	self:addInputProcessor(self)
	if input ~= nil then
		input:setCatchKey(Keys.BACK, true)
		input:setCatchKey(Keys.MENU, true)
	end
end

function InputHandler:addInputProcessor(processor: any)
	self.multiplexer:addProcessor(0, processor)
end

function InputHandler:removeInputProcessor(processor: any)
	self.multiplexer:removeProcessor(processor)
end

function InputHandler:emulateTouch(id: number, button: number, down: boolean)
	local hoverPos = J.PointerEvent.currentHoverPos()
	local Jm = J.Jm
	if down then
		self.multiplexer:touchDown(Jm.toInt(hoverPos.x), Jm.toInt(hoverPos.y), id, button)
	else
		self.multiplexer:touchUp(Jm.toInt(hoverPos.x), Jm.toInt(hoverPos.y), id, button)
	end
end

function InputHandler:emulateDrag(id: number)
	local hoverPos = J.PointerEvent.currentHoverPos()
	local Jm = J.Jm
	self.multiplexer:touchDragged(Jm.toInt(hoverPos.x), Jm.toInt(hoverPos.y), id)
end

function InputHandler:processAllEvents()
	J.PointerEvent.processPointerEvents()
	J.KeyEvent.processKeyEvents()
	J.ScrollEvent.processScrollEvents()
end

-- *********************
-- *** Pointer Input ***
-- *********************

function InputHandler:touchDown(screenX: number, screenY: number, pointer: number, button: number): boolean
	local Game = J.Game
	if screenX < 0 or screenX > Game.width or screenY < 0 or screenY > Game.height then
		return true
	end

	local ControllerHandler = J.ControllerHandler
	if pointer ~= ControllerHandler.CONTROLLER_POINTER_ID then
		ControllerHandler.setControllerPointer(false)
		ControllerHandler.controllerActive = false
	end

	local PointerEvent, KeyEvent = J.PointerEvent, J.KeyEvent
	if button >= 3 and J.KeyBindings.isKeyBound(button + 1000) then
		KeyEvent.addKeyEvent(Class.make(KeyEvent, button + 1000, true))
	elseif button < 3 then
		PointerEvent.addPointerEvent(
			Class.make(PointerEvent, screenX, screenY, pointer, PointerEvent.Type.DOWN, button)
		)
	end
	return true
end

function InputHandler:touchUp(screenX: number, screenY: number, pointer: number, button: number): boolean
	local PointerEvent, KeyEvent = J.PointerEvent, J.KeyEvent
	if button >= 3 and J.KeyBindings.isKeyBound(button + 1000) then
		KeyEvent.addKeyEvent(Class.make(KeyEvent, button + 1000, false))
	elseif button < 3 then
		PointerEvent.addPointerEvent(Class.make(PointerEvent, screenX, screenY, pointer, PointerEvent.Type.UP, button))
	end
	return true
end

function InputHandler:touchCancelled(screenX: number, screenY: number, pointer: number, button: number): boolean
	local PointerEvent, KeyEvent = J.PointerEvent, J.KeyEvent
	if button >= 3 and J.KeyBindings.isKeyBound(button + 1000) then
		KeyEvent.addKeyEvent(Class.make(KeyEvent, button + 1000, false))
	elseif button < 3 then
		PointerEvent.addPointerEvent(
			Class.make(PointerEvent, screenX, screenY, pointer, PointerEvent.Type.CANCEL, button)
		)
	end
	return true
end

function InputHandler:touchDragged(screenX: number, screenY: number, pointer: number): boolean
	local PointerEvent = J.PointerEvent
	PointerEvent.addIfExisting(Class.make(PointerEvent, screenX, screenY, pointer, PointerEvent.Type.DOWN))
	return true
end

function InputHandler:mouseMoved(screenX: number, screenY: number): boolean
	local ControllerHandler = J.ControllerHandler
	if ControllerHandler.controllerPointerActive() then
		ControllerHandler.setControllerPointer(false)
		local hover = ControllerHandler.getControllerPointerPos()
		screenX = J.Jm.toInt(hover.x)
		screenY = J.Jm.toInt(hover.y)
	end
	local PointerEvent = J.PointerEvent
	PointerEvent.addPointerEvent(Class.make(PointerEvent, screenX, screenY, -1, PointerEvent.Type.HOVER))
	return true
end

-- *****************
-- *** Key Input ***
-- *****************

function InputHandler:keyDown(keyCode: number): boolean
	if J.KeyBindings.isKeyBound(keyCode) then
		local KeyEvent = J.KeyEvent
		KeyEvent.addKeyEvent(Class.make(KeyEvent, keyCode, true))
		return true
	else
		return false
	end
end

function InputHandler:keyUp(keyCode: number): boolean
	if J.KeyBindings.isKeyBound(keyCode) then
		local KeyEvent = J.KeyEvent
		KeyEvent.addKeyEvent(Class.make(KeyEvent, keyCode, false))
		return true
	else
		return false
	end
end

-- ********************
-- *** Scroll Input ***
-- ********************

function InputHandler:scrolled(_amountX: number, amountY: number): boolean
	local ScrollEvent = J.ScrollEvent
	ScrollEvent.addScrollEvent(Class.make(ScrollEvent, J.PointerEvent.currentHoverPos(), amountY))
	return true
end

return InputHandler
