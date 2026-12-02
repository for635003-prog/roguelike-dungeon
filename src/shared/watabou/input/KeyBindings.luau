-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/input/KeyBindings.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Key codes are libGDX's (GdxInput.Keys): the Roblox adapter turns Enum.KeyCode into them, so
-- bindings, their saves and the names shown for them are the original's.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

-- FIXME at lot of the logic here, in WndKeyBindings, and SPDAction is fairly messy
-- should see about doing some refactoring to clean this up
local KeyBindings = Class.new("com.watabou.input.KeyBindings")

-- for keyboard keys
local bindings: any
-- for controller buttons
local controllerBindings: any
-- these are special keybinding that are not user-configurable
local hardBindings: any

function KeyBindings.__clinit()
	bindings = Class.make(J.LinkedHashMap)
	controllerBindings = Class.make(J.LinkedHashMap)
	hardBindings = Class.make(J.LinkedHashMap)
end

function KeyBindings.getAllBindings(): any
	return Class.make(J.LinkedHashMap, bindings)
end

function KeyBindings.setAllBindings(newBindings: any)
	bindings = Class.make(J.LinkedHashMap, newBindings)
end

function KeyBindings.getAllControllerBindings(): any
	return Class.make(J.LinkedHashMap, controllerBindings)
end

function KeyBindings.setAllControllerBindings(newBindings: any)
	controllerBindings = Class.make(J.LinkedHashMap, newBindings)
end

function KeyBindings.addHardBinding(keyCode: number, action: any)
	hardBindings:put(keyCode, action)
end

KeyBindings.bindingKey = false

function KeyBindings.isKeyBound(keyCode: number): boolean
	if keyCode < 0 or (keyCode > 255 and keyCode < 1000) then
		return false
	end
	return KeyBindings.bindingKey
		or bindings:containsKey(keyCode)
		or controllerBindings:containsKey(keyCode)
		or hardBindings:containsKey(keyCode)
end

function KeyBindings.getActionForKey(event: any): any
	if bindings:containsKey(event.code) then
		return bindings:get(event.code)
	elseif controllerBindings:containsKey(event.code) then
		return controllerBindings:get(event.code)
	elseif hardBindings:containsKey(event.code) then
		return hardBindings:get(event.code)
	end
	return J.GameAction.NONE
end

function KeyBindings.getFirstKeyForAction(action: any, preferController: boolean): number
	local keys = KeyBindings.getKeyboardKeysForAction(action)
	local buttons = KeyBindings.getControllerKeysForAction(action)
	if preferController then
		if not buttons:isEmpty() then
			return buttons:get(0)
		end
	else
		if not keys:isEmpty() then
			return keys:get(0)
		end
	end
	return 0
end

function KeyBindings.getKeyboardKeysForAction(action: any): any
	local result = Class.make(J.ArrayList)
	for _, i in bindings:keySet() do
		if bindings:get(i) == action then
			result:add(i)
		end
	end
	return result
end

function KeyBindings.getControllerKeysForAction(action: any): any
	local result = Class.make(J.ArrayList)
	for _, i in controllerBindings:keySet() do
		if controllerBindings:get(i) == action then
			result:add(i)
		end
	end
	return result
end

function KeyBindings.getKeyName(keyCode: number): string?
	local ControllerHandler = J.ControllerHandler
	if ControllerHandler.customButtonName(keyCode) ~= nil then
		return ControllerHandler.customButtonName(keyCode)
	end

	-- custom codes for mouse buttons
	if keyCode == 1003 then
		return "Mouse 4"
	elseif keyCode == 1004 then
		return "Mouse 5"
	end

	local Keys = J.GdxInput.Keys
	if keyCode == Keys.UNKNOWN then
		return "None"
	elseif keyCode == Keys.PLUS then
		return "+"
	elseif keyCode == Keys.BACKSPACE then
		return "Backspc"
	elseif keyCode == Keys.FORWARD_DEL then
		return "Delete"
	else
		return Keys.toString(keyCode)
	end
end

return KeyBindings
