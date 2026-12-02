-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/SPDAction.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The game's actions and their default keys and controller buttons, in the original's codes
-- (libGDX's, GdxInput.Keys), and the keybinds.dat file that keeps the keys a player changed. The
-- actions are made when the class loads, after GameAction's five, so their codes are the
-- original's.

local J = require(script.Parent.Parent.J)
local Class = J.Class

local GameAction = J.GameAction
local SPDAction = Class.new("com.shatteredpixel.shatteredpixeldungeon.SPDAction", GameAction)

-- new SPDAction(name), protected
function SPDAction:init(name: string)
	GameAction.init(self, name)
end

local defaultBindings: any
local defaultControllerBindings: any

function SPDAction.__clinit()
	-- --New references to existing actions from GameAction
	SPDAction.NONE = GameAction.NONE
	SPDAction.BACK = GameAction.BACK

	SPDAction.LEFT_CLICK = GameAction.LEFT_CLICK
	SPDAction.RIGHT_CLICK = GameAction.RIGHT_CLICK
	SPDAction.MIDDLE_CLICK = GameAction.MIDDLE_CLICK
	-- --

	SPDAction.N = Class.make(SPDAction, "n")
	SPDAction.W = Class.make(SPDAction, "w")
	SPDAction.S = Class.make(SPDAction, "s")
	SPDAction.E = Class.make(SPDAction, "e")
	SPDAction.NW = Class.make(SPDAction, "nw")
	SPDAction.NE = Class.make(SPDAction, "ne")
	SPDAction.SW = Class.make(SPDAction, "sw")
	SPDAction.SE = Class.make(SPDAction, "se")
	SPDAction.WAIT_OR_PICKUP = Class.make(SPDAction, "wait_or_pickup")

	SPDAction.INVENTORY = Class.make(SPDAction, "inventory")
	SPDAction.INVENTORY_SELECTOR = Class.make(SPDAction, "inventory_selector")
	SPDAction.QUICKSLOT_SELECTOR = Class.make(SPDAction, "quickslot_selector")
	SPDAction.QUICKSLOT_1 = Class.make(SPDAction, "quickslot_1")
	SPDAction.QUICKSLOT_2 = Class.make(SPDAction, "quickslot_2")
	SPDAction.QUICKSLOT_3 = Class.make(SPDAction, "quickslot_3")
	SPDAction.QUICKSLOT_4 = Class.make(SPDAction, "quickslot_4")
	SPDAction.QUICKSLOT_5 = Class.make(SPDAction, "quickslot_5")
	SPDAction.QUICKSLOT_6 = Class.make(SPDAction, "quickslot_6")

	SPDAction.BAG_1 = Class.make(SPDAction, "bag_1")
	SPDAction.BAG_2 = Class.make(SPDAction, "bag_2")
	SPDAction.BAG_3 = Class.make(SPDAction, "bag_3")
	SPDAction.BAG_4 = Class.make(SPDAction, "bag_4")
	SPDAction.BAG_5 = Class.make(SPDAction, "bag_5")

	SPDAction.EXAMINE = Class.make(SPDAction, "examine")
	SPDAction.WAIT = Class.make(SPDAction, "wait")
	SPDAction.REST = Class.make(SPDAction, "rest")

	SPDAction.TAG_ATTACK = Class.make(SPDAction, "tag_attack")
	SPDAction.TAG_ACTION = Class.make(SPDAction, "tag_action")
	SPDAction.TAG_LOOT = Class.make(SPDAction, "tag_loot")
	SPDAction.TAG_RESUME = Class.make(SPDAction, "tag_resume")

	SPDAction.CYCLE = Class.make(SPDAction, "cycle")

	SPDAction.HERO_INFO = Class.make(SPDAction, "hero_info")
	SPDAction.JOURNAL = Class.make(SPDAction, "journal")

	SPDAction.ZOOM_IN = Class.make(SPDAction, "zoom_in")
	SPDAction.ZOOM_OUT = Class.make(SPDAction, "zoom_out")

	local Keys = J.GdxInput.Keys

	defaultBindings = Class.make(J.LinkedHashMap)
	defaultBindings:put(Keys.ESCAPE, SPDAction.BACK)
	defaultBindings:put(Keys.BACKSPACE, SPDAction.BACK)

	defaultBindings:put(Keys.W, SPDAction.N)
	defaultBindings:put(Keys.A, SPDAction.W)
	defaultBindings:put(Keys.S, SPDAction.S)
	defaultBindings:put(Keys.D, SPDAction.E)
	defaultBindings:put(Keys.SPACE, SPDAction.WAIT_OR_PICKUP)

	defaultBindings:put(Keys.UP, SPDAction.N)
	defaultBindings:put(Keys.LEFT, SPDAction.W)
	defaultBindings:put(Keys.DOWN, SPDAction.S)
	defaultBindings:put(Keys.RIGHT, SPDAction.E)

	defaultBindings:put(Keys.NUMPAD_8, SPDAction.N)
	defaultBindings:put(Keys.NUMPAD_4, SPDAction.W)
	defaultBindings:put(Keys.NUMPAD_2, SPDAction.S)
	defaultBindings:put(Keys.NUMPAD_6, SPDAction.E)
	defaultBindings:put(Keys.NUMPAD_7, SPDAction.NW)
	defaultBindings:put(Keys.NUMPAD_9, SPDAction.NE)
	defaultBindings:put(Keys.NUMPAD_1, SPDAction.SW)
	defaultBindings:put(Keys.NUMPAD_3, SPDAction.SE)
	defaultBindings:put(Keys.NUMPAD_5, SPDAction.WAIT_OR_PICKUP)

	defaultBindings:put(Keys.F, SPDAction.INVENTORY)
	defaultBindings:put(Keys.I, SPDAction.INVENTORY)
	defaultBindings:put(Keys.NUM_1, SPDAction.QUICKSLOT_1)
	defaultBindings:put(Keys.NUM_2, SPDAction.QUICKSLOT_2)
	defaultBindings:put(Keys.NUM_3, SPDAction.QUICKSLOT_3)
	defaultBindings:put(Keys.NUM_4, SPDAction.QUICKSLOT_4)
	defaultBindings:put(Keys.NUM_5, SPDAction.QUICKSLOT_5)
	defaultBindings:put(Keys.NUM_6, SPDAction.QUICKSLOT_6)

	defaultBindings:put(Keys.F1, SPDAction.BAG_1)
	defaultBindings:put(Keys.F2, SPDAction.BAG_2)
	defaultBindings:put(Keys.F3, SPDAction.BAG_3)
	defaultBindings:put(Keys.F4, SPDAction.BAG_4)
	defaultBindings:put(Keys.F5, SPDAction.BAG_5)

	defaultBindings:put(Keys.E, SPDAction.EXAMINE)
	defaultBindings:put(Keys.Z, SPDAction.REST)

	defaultBindings:put(Keys.Q, SPDAction.TAG_ATTACK)
	defaultBindings:put(Keys.TAB, SPDAction.CYCLE)
	defaultBindings:put(Keys.X, SPDAction.TAG_ACTION)
	defaultBindings:put(Keys.C, SPDAction.TAG_LOOT)
	defaultBindings:put(Keys.ENTER, SPDAction.TAG_LOOT)
	defaultBindings:put(Keys.R, SPDAction.TAG_RESUME)

	defaultBindings:put(Keys.H, SPDAction.HERO_INFO)
	defaultBindings:put(Keys.J, SPDAction.JOURNAL)

	defaultBindings:put(Keys.PLUS, SPDAction.ZOOM_IN)
	defaultBindings:put(Keys.EQUALS, SPDAction.ZOOM_IN)
	defaultBindings:put(Keys.MINUS, SPDAction.ZOOM_OUT)

	defaultControllerBindings = Class.make(J.LinkedHashMap)
	defaultControllerBindings:put(Keys.BUTTON_START, SPDAction.BACK)
	defaultControllerBindings:put(Keys.BUTTON_SELECT, SPDAction.JOURNAL)

	defaultControllerBindings:put(Keys.BUTTON_R2, SPDAction.LEFT_CLICK)
	defaultControllerBindings:put(Keys.BUTTON_THUMBR, SPDAction.LEFT_CLICK)
	defaultControllerBindings:put(Keys.BUTTON_L2, SPDAction.RIGHT_CLICK)

	defaultControllerBindings:put(Keys.DPAD_UP + 1000, SPDAction.TAG_ACTION)
	defaultControllerBindings:put(Keys.DPAD_LEFT + 1000, SPDAction.TAG_LOOT)
	defaultControllerBindings:put(Keys.DPAD_DOWN + 1000, SPDAction.TAG_RESUME)
	defaultControllerBindings:put(Keys.DPAD_RIGHT + 1000, SPDAction.CYCLE)

	defaultControllerBindings:put(Keys.BUTTON_THUMBL, SPDAction.WAIT_OR_PICKUP)

	defaultControllerBindings:put(Keys.BUTTON_R1, SPDAction.ZOOM_IN)
	defaultControllerBindings:put(Keys.BUTTON_L1, SPDAction.ZOOM_OUT)

	defaultControllerBindings:put(Keys.BUTTON_A, SPDAction.TAG_ATTACK)
	defaultControllerBindings:put(Keys.BUTTON_B, SPDAction.EXAMINE)
	defaultControllerBindings:put(Keys.BUTTON_X, SPDAction.QUICKSLOT_SELECTOR)
	defaultControllerBindings:put(Keys.BUTTON_Y, SPDAction.INVENTORY_SELECTOR)

	local KeyBindings = J.KeyBindings
	-- hard bindings for android devices
	KeyBindings.addHardBinding(Keys.BACK, SPDAction.BACK)
	KeyBindings.addHardBinding(Keys.MENU, SPDAction.INVENTORY)

	-- hard bindings for desktop fullscreen toggle
	-- not bound to specific game actions, see PixelScene
	-- Note that user-entered bindings can override these individually, and that's fine.
	KeyBindings.addHardBinding(Keys.ALT_RIGHT, SPDAction.NONE)
	KeyBindings.addHardBinding(Keys.ENTER, SPDAction.NONE)
end

function SPDAction.getDefaults(): any
	return Class.make(J.LinkedHashMap, defaultBindings)
end

function SPDAction.getControllerDefaults(): any
	return Class.make(J.LinkedHashMap, defaultControllerBindings)
end

-- we only save/loads keys which differ from the default configuration.
local BINDINGS_FILE = "keybinds.dat"

-- for (int i : defaults.keySet()) if (defaults.get(i) == a) { defaults.remove(i); break; }
local function removeFirst(defaults: any, a: any)
	for _, i in defaults:keySet() do
		if defaults:get(i) == a then
			defaults:remove(i)
			break
		end
	end
end

-- for (int i : defaults.keySet()) if (defaults.get(i) == a) { merged.put(i, defaults.remove(i)); break; }
local function mergeFirst(defaults: any, merged: any, a: any)
	for _, i in defaults:keySet() do
		if defaults:get(i) == a then
			merged:put(i, defaults:remove(i))
			break
		end
	end
end

function SPDAction.loadBindings()
	local KeyBindings = J.KeyBindings

	if not KeyBindings.getAllBindings():isEmpty() then
		return
	end

	local ok, err = pcall(function()
		local KeyEvent, ControllerHandler = J.KeyEvent, J.ControllerHandler
		local b = J.FileUtils.bundleFromFile(BINDINGS_FILE)

		local firstKeys = b:getBundle("first_keys")
		local secondKeys = b:getBundle("second_keys")
		local thirdKeys = b:getBundle("third_keys")

		local defaults = SPDAction.getDefaults()
		local merged = Class.make(J.LinkedHashMap)

		for _, a in GameAction.allActions() do
			if firstKeys:contains(a:name()) and KeyEvent.isKeyboardKey(firstKeys:getInt(a:name())) then
				if firstKeys:getInt(a:name()) == 0 then
					continue -- we have no keys assigned to this action, move to the next one
				else
					merged:put(firstKeys:getInt(a:name()), a)
					-- remove whatever the first default key was for this action, if any
					removeFirst(defaults, a)
				end
			else
				-- if we have no custom key here, find the first one from defaults and merge it
				mergeFirst(defaults, merged, a)
			end

			if secondKeys:contains(a:name()) and KeyEvent.isKeyboardKey(secondKeys:getInt(a:name())) then
				if secondKeys:getInt(a:name()) == 0 then
					continue -- we have no more keys assigned to this action, move to the next one
				else
					merged:put(secondKeys:getInt(a:name()), a)
					-- remove whatever the second default key was for this action, if any
					removeFirst(defaults, a)
				end
			else
				-- if we have no custom key here, find the next one from defaults and merge it
				mergeFirst(defaults, merged, a)
			end

			if thirdKeys:contains(a:name()) and KeyEvent.isKeyboardKey(thirdKeys:getInt(a:name())) then
				if thirdKeys:getInt(a:name()) == 0 then
					continue -- we have no more keys assigned to this action, move to the next one
				else
					merged:put(thirdKeys:getInt(a:name()), a)
					-- remove whatever the third default key was for this action, if any
					removeFirst(defaults, a)
				end
			else
				-- if we have no custom key here, find the next one from defaults and merge it
				mergeFirst(defaults, merged, a)
			end
		end

		KeyBindings.setAllBindings(merged)

		defaults = SPDAction.getControllerDefaults()
		merged:clear()

		local firstButtons = b:getBundle("first_keys_controller")
		local secondButtons = b:getBundle("second_keys_controller")
		local thirdButtons = b:getBundle("third_keys_controller")

		for _, a in GameAction.allActions() do
			if firstButtons:contains(a:name()) and ControllerHandler.icControllerKey(firstButtons:getInt(a:name())) then
				if firstButtons:getInt(a:name()) == 0 then
					continue -- we have no keys assigned to this action, move to the next one
				else
					merged:put(firstButtons:getInt(a:name()), a)
					-- remove whatever the first default button was for this action, if any
					removeFirst(defaults, a)
				end
			else
				-- if we have no custom key here, find the first one from defaults and merge it
				mergeFirst(defaults, merged, a)
			end

			if
				secondButtons:contains(a:name())
				and ControllerHandler.icControllerKey(secondButtons:getInt(a:name()))
			then
				if secondButtons:getInt(a:name()) == 0 then
					continue -- we have no more keys assigned to this action, move to the next one
				else
					merged:put(secondButtons:getInt(a:name()), a)
					-- remove whatever the second default button was for this action, if any
					removeFirst(defaults, a)
				end
			else
				-- if we have no custom key here, find the next one from defaults and merge it
				mergeFirst(defaults, merged, a)
			end

			if thirdButtons:contains(a:name()) and ControllerHandler.icControllerKey(thirdButtons:getInt(a:name())) then
				if thirdButtons:getInt(a:name()) == 0 then
					continue -- we have no more keys assigned to this action, move to the next one
				else
					merged:put(thirdButtons:getInt(a:name()), a)
					-- remove whatever the third default button was for this action, if any
					removeFirst(defaults, a)
				end
			else
				-- if we have no custom key here, find the next one from defaults and merge it
				mergeFirst(defaults, merged, a)
			end
		end

		KeyBindings.setAllControllerBindings(merged)
	end)
	if not ok then
		-- catch (Exception e)
		if J.Jm.catches(err) then
			KeyBindings.setAllBindings(SPDAction.getDefaults())
			KeyBindings.setAllControllerBindings(SPDAction.getControllerDefaults())
		else
			error(err, 0)
		end
	end
end

-- the first, second and third keys of an action in a binding map (0 for none)
local function keysOf(map: any, a: any): (number, number, number)
	local first, second, third = 0, 0, 0
	for _, i in map:keySet() do
		if map:get(i) == a then
			if first == 0 then
				first = i
			elseif second == 0 then
				second = i
			else
				third = i
			end
		end
	end
	return first, second, third
end

function SPDAction.saveBindings()
	local KeyBindings, Bundle = J.KeyBindings, J.Bundle

	local b = Class.make(Bundle)

	local firstKeys = Class.make(Bundle)
	local secondKeys = Class.make(Bundle)
	local thirdKeys = Class.make(Bundle)

	for _, a in GameAction.allActions() do
		local firstDef, secondDef, thirdDef = keysOf(defaultBindings, a)

		local curBindings = KeyBindings.getAllBindings()
		local firstCur, secondCur, thirdCur = keysOf(curBindings, a)

		if firstCur ~= firstDef then
			firstKeys:put(a:name(), firstCur)
		end
		if secondCur ~= secondDef then
			secondKeys:put(a:name(), secondCur)
		end
		if thirdCur ~= thirdDef then
			thirdKeys:put(a:name(), thirdCur)
		end
	end

	b:put("first_keys", firstKeys)
	b:put("second_keys", secondKeys)
	b:put("third_keys", thirdKeys)

	local firstButtons = Class.make(Bundle)
	local secondButtons = Class.make(Bundle)
	local thirdButtons = Class.make(Bundle)

	for _, a in GameAction.allActions() do
		local firstDef, secondDef, thirdDef = keysOf(defaultControllerBindings, a)

		local curBindings = KeyBindings.getAllControllerBindings()
		local firstCur, secondCur, thirdCur = keysOf(curBindings, a)

		if firstCur ~= firstDef then
			firstButtons:put(a:name(), firstCur)
		end
		if secondCur ~= secondDef then
			secondButtons:put(a:name(), secondCur)
		end
		if thirdCur ~= thirdDef then
			thirdButtons:put(a:name(), thirdCur)
		end
	end

	b:put("first_keys_controller", firstButtons)
	b:put("second_keys_controller", secondButtons)
	b:put("third_keys_controller", thirdButtons)

	local ok, err = pcall(J.FileUtils.bundleToFile, BINDINGS_FILE, b)
	if not ok then
		if J.Jm.catches(err, "IOException") then
			-- ShatteredPixelDungeon.reportException is Game's static method
			J.Game.reportException(err)
		else
			error(err, 0)
		end
	end
end

return SPDAction
