-- TextInput and WndTextInput (issue #111). The original's TextInput is a libGDX scene2d TextField
-- drawn by its own Stage, which no headless run of the original can make (it needs a GL context
-- and a SpriteBatch), so these specs check the port by itself, line by line against the Java:
-- the window's layout (sizes, the field's place on screen in device pixels), the field's text,
-- max length, enter key, copy and paste, the buttons, and the on-screen keyboard calls the
-- platform gets. The platform's field here is TextInput.MemoryField; on Roblox it is a TextBox
-- (src/client/Platform/TextField.luau), which the lead checks in Studio.
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local function eq(a: any, b: any, msg: string)
	if a ~= b then
		error(msg .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

local function check(c: any, msg: string)
	if not c then
		error(msg, 2)
	end
end

local keyboard: { string } = {}
local scene: any = nil

local function setup(w: number, h: number, hardKeyboard: boolean)
	local Game, PixelScene = J.Game, J.PixelScene
	J.FileUtils.setDefaultFileProperties(J.FileUtils.MemoryStore.new(), "")
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	local platform = Class.make(J.PlatformSupport)
	platform.hasHardKeyboard = function()
		return hardKeyboard
	end
	platform.setOnscreenKeyboardVisible = function(_p: any, visible: boolean, multiline: boolean)
		table.insert(keyboard, tostring(visible) .. " " .. tostring(multiline))
	end
	Game.platform = platform
	Game.width, Game.height, Game.density = w, h, 1
	J.SPDSettings.interfaceSize(0)
	J.SPDSettings.scale(0)
	J.Camera.reset()
	scene = Class.make(PixelScene)
	Game.instance = setmetatable({ _scene = scene, requestedReset = false }, J.Game)
	scene:create()
	table.clear(keyboard)
	J.TextInput.clipboard():setContents(nil)
end

local function window(...: any): any
	local w = Class.make(J.WndTextInput, ...)
	scene:addToFront(w)
	return w
end

local spec = {}

function spec.single_line_window_lays_out_as_the_original()
	setup(360, 640, true)
	local w = window("Title", nil, "abc", 20, false, "OK", "Cancel")
	-- WIDTH 135: the text box is 135 - 3 - 16 wide, 16 high, under the title
	eq(w.width, 135, "width")
	local tb = w.textBox
	eq(tb:width(), 116, "text box width")
	eq(tb:height(), 16, "text box height")
	eq(w.btnCopy:left(), 118, "copy button")
	eq(w.btnPaste:top(), w.btnCopy:bottom() + 1, "paste under copy")
	-- the window is its title, the box, the buttons: 2 + title + 4 + 16 + 1 + 16
	eq(w.height, math.floor(tb:top() + 16 + 1 + 16), "height")
	-- the field sits inside the box's margins, in device pixels
	local f = tb.textField
	local cam = w:camera()
	local zoom = cam:zoom()
	local bg = tb.bg
	local p = cam:cameraToScreen(tb:left() + bg:marginLeft(), tb:top() + bg:marginTop())
	eq(f.bounds[1], p.x, "field x")
	eq(f.bounds[2], p.y, "field y")
	eq(f.bounds[3], (116 - bg:marginHor()) * zoom, "field width")
	eq(f.bounds[4], (16 - bg:marginVer()) * zoom, "field height")
	eq(keyboard[1], "true false", "keyboard shown for a single line")
	eq(tb:getText(), "abc", "initial value")
	check(w.btnCopy.active, "copy enabled with text")
	check(not w.btnPaste.active, "paste disabled with an empty clipboard")
end

function spec.landscape_multiline_is_wider_and_offset_for_the_keyboard()
	setup(640, 360, false)
	local w = window("Note", "Write something", nil, 100, true, "Save", nil)
	eq(w.width, 220, "W_LAND_EXTRA")
	eq(w.textBox:height(), 64, "eight lines")
	eq(keyboard[1], "true true", "keyboard for many lines")
	-- no hard keyboard: offset up by a quarter of the screen, kept on screen
	check(w.yOffset < 0, "offset up")
	check(not w.btnCopy.active, "copy disabled without text")
end

function spec.typing_enter_and_buttons_call_onselect()
	setup(360, 640, true)
	local got = {}
	local w = window(nil, nil, nil, 5, false, "OK", "Cancel")
	w.onSelect = function(_w: any, positive: boolean, text: string)
		table.insert(got, tostring(positive) .. " " .. text)
	end
	local f = w.textBox.textField
	f:type("hello world")
	eq(w.textBox:getText(), "hello", "max length")
	check(w.btnCopy.active, "copy enabled once typed")
	f:type("\n")
	eq(got[1], "true hello", "enter is the positive action")
	check(w.parent == nil, "hidden")

	local w2 = window(nil, nil, "x", 5, false, "OK", "Cancel")
	w2.onSelect = w.onSelect
	-- the negative button is the last one added
	local neg = nil
	for i = 1, w2.length do
		local m = w2.members._a[i]
		if m ~= nil and Class.isA(m, J.RedButton) then
			neg = m
		end
	end
	neg:onClick()
	eq(got[2], "false x", "negative")
	local w3 = window(nil, nil, "y", 5, true, "OK", nil)
	w3.onSelect = w.onSelect
	w3.textBox.textField:type("\n")
	eq(w3.textBox:getText(), "y\n", "enter is text in many lines")
	w3:onBackPressed()
	check(w3.parent ~= nil, "back does nothing")
end

function spec.copy_and_paste_use_the_clipboard()
	setup(360, 640, true)
	local w = window(nil, nil, "abc", 10, false, "OK", nil)
	w.btnCopy:onClick()
	eq(J.TextInput.clipboard():getContents(), "abc", "copied all")
	check(w.btnPaste.active, "paste enabled after a copy")
	w.textBox.textField:setCursorPosition(1)
	w.btnPaste:onClick()
	eq(w.textBox:getText(), "aabcbc", "pasted at the cursor")
	eq(w.textBox.textField:getCursorPosition(), 4, "cursor after the paste")
	J.TextInput.clipboard():setContents(nil)
	w.btnPaste:onClick()
	check(not w.btnPaste.active, "an empty clipboard disables paste")
end

function spec.destroying_hides_the_keyboard()
	setup(360, 640, true)
	local w = window(nil, nil, nil, 10, false, "OK", nil)
	local disposed = false
	w.textBox.textField.dispose = function()
		disposed = true
	end
	w:hide()
	check(disposed, "field disposed")
	eq(keyboard[#keyboard], "false false", "keyboard hidden")
end

return spec
