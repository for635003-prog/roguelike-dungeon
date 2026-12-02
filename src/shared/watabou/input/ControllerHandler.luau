-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/input/ControllerHandler.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Gamepads. The original reads them through gdx-controllers, which the port does not have, so
-- controllersSupported() answers false, as the original does when that library fails to start
-- (without reporting it), and nothing calls the listener methods yet: they are ported for the
-- gamepad adapter that will feed them, with a controller being an object with getName() and
-- getMapping() (libGDX's ControllerMapping fields). Everything the original's callers use without a
-- gamepad (the virtual pointer, the key codes, the button names) is the original's.
--
-- Java's private field `controllerPointerActive` shares its name with the static method, so the
-- field is the local `_controllerPointerActive`. libGDX's Gdx.input is the platform's `input`
-- (Game.platform.input, src/client/Platform/Input.luau on Roblox), skipped when there is none.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local ControllerHandler = Class.new("com.watabou.input.ControllerHandler")

ControllerHandler.ControllerType = J.JEnum.new("com.watabou.input.ControllerHandler$ControllerType", {
	"XBOX",
	"PLAYSTATION",
	"NINTENDO",
	"OTHER",
})
local ControllerType = ControllerHandler.ControllerType

ControllerHandler.lastUsedType = ControllerType.OTHER
ControllerHandler.controllerActive = false

-- sufficiently large number so that it'll never collide with touch pointers (which start at 0)
-- 19 is the max to avoid array overflow when interacting with some libGDX graphics objects
ControllerHandler.CONTROLLER_POINTER_ID = 19

local function gdxInput(): any
	local platform = J.Game.platform
	return if platform ~= nil then platform.input else nil
end

local function isCursorCaptured(): boolean
	return J.Cursor.isCursorCaptured()
end

local function setControllerType(controller: any)
	local name = controller:getName()
	if string.find(name, "Xbox", 1, true) then
		ControllerHandler.lastUsedType = ControllerType.XBOX
	elseif string.find(name, "PS", 1, true) then
		ControllerHandler.lastUsedType = ControllerType.PLAYSTATION
	elseif string.find(name, "Nintendo", 1, true) then
		ControllerHandler.lastUsedType = ControllerType.NINTENDO
	else
		ControllerHandler.lastUsedType = ControllerType.OTHER
	end
end

-- no gdx-controllers: as if Controllers.getCurrent() had failed
function ControllerHandler.controllersSupported(): boolean
	return false
end

function ControllerHandler.vibrationSupported(): boolean
	-- isControllerConnected() && Controllers.getCurrent().canVibrate()
	return ControllerHandler.isControllerConnected()
end

function ControllerHandler.vibrate(_millis: number)
	-- if (vibrationSupported()) Controllers.getCurrent().startVibration(millis, 1f): with no
	-- controller library there is never a controller to vibrate
end

function ControllerHandler.isControllerConnected(): boolean
	-- controllersSupported() && Controllers.getCurrent() != null
	return ControllerHandler.controllersSupported()
end

-- new ControllerHandler(): the ControllerListener a gamepad adapter calls
function ControllerHandler:init()
	self.L2Trigger = 0
	self.R2Trigger = 0
end

function ControllerHandler:connected(controller: any)
	ControllerHandler.controllerActive = true
	setControllerType(controller)
end

function ControllerHandler:disconnected(_controller: any) end

function ControllerHandler:buttonDown(controller: any, buttonCode: number): boolean
	setControllerType(controller)
	ControllerHandler.controllerActive = true
	local keyCode = ControllerHandler.buttonToKey(controller, buttonCode)
	if keyCode ~= J.GdxInput.Keys.UNKNOWN then
		J.KeyEvent.addKeyEvent(Class.make(J.KeyEvent, keyCode, true))
		return true
	end
	return false
end

function ControllerHandler:buttonUp(controller: any, buttonCode: number): boolean
	setControllerType(controller)
	ControllerHandler.controllerActive = true
	local keyCode = ControllerHandler.buttonToKey(controller, buttonCode)
	if keyCode ~= J.GdxInput.Keys.UNKNOWN then
		J.KeyEvent.addKeyEvent(Class.make(J.KeyEvent, keyCode, false))
		return true
	end
	return false
end

function ControllerHandler.__clinit()
	ControllerHandler.leftStickPosition = Class.make(J.PointF)
	ControllerHandler.rightStickPosition = Class.make(J.PointF)
end

function ControllerHandler:axisMoved(controller: any, axisCode: number, value: number): boolean
	setControllerType(controller)
	local mapping = controller:getMapping()
	local Keys, KeyEvent, DeviceCompat = J.GdxInput.Keys, J.KeyEvent, J.DeviceCompat
	if mapping.axisRightX == axisCode then
		ControllerHandler.rightStickPosition.x = value
	elseif mapping.axisRightY == axisCode then
		ControllerHandler.rightStickPosition.y = value
	elseif mapping.axisLeftX == axisCode then
		ControllerHandler.leftStickPosition.x = value
	elseif mapping.axisLeftY == axisCode then
		ControllerHandler.leftStickPosition.y = value

	-- L2 and R2 triggers on Desktop
	elseif axisCode == 4 and DeviceCompat.isDesktop() and self.L2Trigger ~= value then
		if value == 1 then
			KeyEvent.addKeyEvent(Class.make(KeyEvent, Keys.BUTTON_L2, true))
			ControllerHandler.controllerActive = true
		elseif value == 0 then
			KeyEvent.addKeyEvent(Class.make(KeyEvent, Keys.BUTTON_L2, false))
			ControllerHandler.controllerActive = true
		end
		self.L2Trigger = value
	elseif axisCode == 5 and DeviceCompat.isDesktop() and self.R2Trigger ~= value then
		if value == 1 then
			KeyEvent.addKeyEvent(Class.make(KeyEvent, Keys.BUTTON_R2, true))
			ControllerHandler.controllerActive = true
		elseif value == 0 then
			KeyEvent.addKeyEvent(Class.make(KeyEvent, Keys.BUTTON_R2, false))
			ControllerHandler.controllerActive = true
		end
		self.R2Trigger = value
	end
	return true
end

-- we use a separate variable as Gdx.input.isCursorCatched only works on desktop
local _controllerPointerActive = false
local controllerPointerPos: any = nil

function ControllerHandler.setControllerPointer(active: boolean)
	if active then
		ControllerHandler.controllerActive = true
	end
	if _controllerPointerActive == active then
		return
	end
	_controllerPointerActive = active
	local input = gdxInput()
	if active then
		if input ~= nil then
			input:setCursorCatched(true)
		end
		controllerPointerPos = Class.make(J.PointF, J.PointerEvent.currentHoverPos())
	elseif not isCursorCaptured() then
		if input ~= nil then
			input:setCursorCatched(false)
			input:setCursorPosition(J.Jm.toInt(controllerPointerPos.x), J.Jm.toInt(controllerPointerPos.y))
		end
	end
end

function ControllerHandler.controllerPointerActive(): boolean
	return _controllerPointerActive and not isCursorCaptured()
end

function ControllerHandler.getControllerPointerPos(): any
	return controllerPointerPos:clone()
end

function ControllerHandler.updateControllerPointer(pos: any, sendEvent: boolean)
	controllerPointerPos:set(pos)
	if sendEvent then
		ControllerHandler.controllerActive = true
		local PointerEvent, Jm = J.PointerEvent, J.Jm
		PointerEvent.addPointerEvent(
			Class.make(
				PointerEvent,
				Jm.toInt(controllerPointerPos.x),
				Jm.toInt(controllerPointerPos.y),
				10000,
				PointerEvent.Type.HOVER,
				PointerEvent.NONE
			)
		)
	else
		J.PointerEvent.setHoverPos(pos)
	end
end

-- we add 1000 to make the DPAD keys distinct from Keys.UP, Keys.DOWN, etc..
ControllerHandler.DPAD_KEY_OFFSET = 1000

-- converts controller button codes to keyEvent codes
function ControllerHandler.buttonToKey(controller: any, btnCode: number): number
	local mapping = controller:getMapping()
	local Keys = J.GdxInput.Keys
	local offset = ControllerHandler.DPAD_KEY_OFFSET
	if btnCode == mapping.buttonA then
		return Keys.BUTTON_A
	end
	if btnCode == mapping.buttonB then
		return Keys.BUTTON_B
	end
	-- C button?
	if btnCode == mapping.buttonX then
		return Keys.BUTTON_X
	end
	if btnCode == mapping.buttonY then
		return Keys.BUTTON_Y
	end
	if btnCode == mapping.buttonBack then
		return Keys.BUTTON_SELECT
	end
	if btnCode == mapping.buttonStart then
		return Keys.BUTTON_START
	end

	if btnCode == mapping.buttonL1 then
		return Keys.BUTTON_L1
	end
	if btnCode == mapping.buttonL2 then
		return Keys.BUTTON_L2
	end
	if btnCode == mapping.buttonR1 then
		return Keys.BUTTON_R1
	end
	if btnCode == mapping.buttonR2 then
		return Keys.BUTTON_R2
	end

	if btnCode == mapping.buttonDpadUp then
		return Keys.DPAD_UP + offset
	end
	if btnCode == mapping.buttonDpadDown then
		return Keys.DPAD_DOWN + offset
	end
	if btnCode == mapping.buttonDpadLeft then
		return Keys.DPAD_LEFT + offset
	end
	if btnCode == mapping.buttonDpadRight then
		return Keys.DPAD_RIGHT + offset
	end

	if btnCode == mapping.buttonLeftStick then
		return Keys.BUTTON_THUMBL
	end
	if btnCode == mapping.buttonRightStick then
		return Keys.BUTTON_THUMBR
	end

	return Keys.UNKNOWN
end

function ControllerHandler.icControllerKey(keyCode: number): boolean
	if keyCode == 0 then
		return true
	end

	local Keys = J.GdxInput.Keys
	if keyCode >= Keys.BUTTON_A and keyCode <= Keys.BUTTON_MODE then
		return true
	end

	local offset = ControllerHandler.DPAD_KEY_OFFSET
	if keyCode >= Keys.DPAD_UP + offset and keyCode <= Keys.DPAD_RIGHT + offset then
		return true
	end

	return false
end

function ControllerHandler.customButtonName(keyCode: number): string?
	local Keys = J.GdxInput.Keys
	local lastUsedType = ControllerHandler.lastUsedType
	if lastUsedType == ControllerType.PLAYSTATION then
		if keyCode == Keys.BUTTON_A then
			return "Cross Button"
		elseif keyCode == Keys.BUTTON_B then
			return "Circle Button"
		elseif keyCode == Keys.BUTTON_X then
			return "Square Button"
		elseif keyCode == Keys.BUTTON_Y then
			return "Triangle Button"
		end
	elseif lastUsedType == ControllerType.XBOX then
		if keyCode == Keys.BUTTON_L1 then
			return "Left Bumper"
		elseif keyCode == Keys.BUTTON_L2 then
			return "Left Trigger"
		elseif keyCode == Keys.BUTTON_R1 then
			return "Right Bumper"
		elseif keyCode == Keys.BUTTON_R2 then
			return "Right Trigger"
		end
	end

	local offset = ControllerHandler.DPAD_KEY_OFFSET
	if keyCode == Keys.DPAD_UP + offset then
		return Keys.toString(Keys.DPAD_UP)
	elseif keyCode == Keys.DPAD_DOWN + offset then
		return Keys.toString(Keys.DPAD_DOWN)
	elseif keyCode == Keys.DPAD_LEFT + offset then
		return Keys.toString(Keys.DPAD_LEFT)
	elseif keyCode == Keys.DPAD_RIGHT + offset then
		return Keys.toString(Keys.DPAD_RIGHT)
	end

	return nil
end

return ControllerHandler
