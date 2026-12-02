-- libGDX
-- Copyright 2011 See AUTHORS file.
-- Licensed under the Apache License, Version 2.0 (http://www.apache.org/licenses/LICENSE-2.0).
--
-- Roguelike Dungeon: ported to Luau for Roblox from libGDX 1.14.2, the version the original
-- builds against: com/badlogic/gdx/Input.java (Buttons, Keys), InputProcessor.java,
-- InputAdapter.java and InputMultiplexer.java. Apache-2.0 code may be used under the GPL-3 the
-- port is under (see LICENSE).
--
-- The port has no libGDX, but the original's input package is written against these pieces: the
-- key codes its bindings and saves use (Keys), the mouse buttons (Buttons), and the processor chain
-- the platform calls (InputAdapter, InputMultiplexer). They live here, in the input package, until
-- a libGDX folder exists (docs/PORTING.md section 9). An input processor is any object with the
-- methods of InputAdapter below; the platform (src/client/Platform/Input.luau on Roblox) calls them
-- as libGDX's backends do.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local GdxInput = {}

-- ---------- Input.Buttons ----------

-- Mouse buttons.
local Buttons = {}
GdxInput.Buttons = Buttons
Buttons.LEFT = 0
Buttons.RIGHT = 1
Buttons.MIDDLE = 2
Buttons.BACK = 3
Buttons.FORWARD = 4

-- ---------- Input.Keys ----------

-- Keys.
local Keys = {}
GdxInput.Keys = Keys
Keys.ANY_KEY = -1
Keys.NUM_0 = 7
Keys.NUM_1 = 8
Keys.NUM_2 = 9
Keys.NUM_3 = 10
Keys.NUM_4 = 11
Keys.NUM_5 = 12
Keys.NUM_6 = 13
Keys.NUM_7 = 14
Keys.NUM_8 = 15
Keys.NUM_9 = 16
Keys.A = 29
Keys.ALT_LEFT = 57
Keys.ALT_RIGHT = 58
Keys.APOSTROPHE = 75
Keys.AT = 77
Keys.B = 30
Keys.BACK = 4
Keys.BACKSLASH = 73
Keys.C = 31
Keys.CALL = 5
Keys.CAMERA = 27
Keys.CAPS_LOCK = 115
Keys.CLEAR = 28
Keys.COMMA = 55
Keys.D = 32
Keys.DEL = 67
Keys.BACKSPACE = 67
Keys.FORWARD_DEL = 112
Keys.DPAD_CENTER = 23
Keys.DPAD_DOWN = 20
Keys.DPAD_LEFT = 21
Keys.DPAD_RIGHT = 22
Keys.DPAD_UP = 19
Keys.CENTER = 23
Keys.DOWN = 20
Keys.LEFT = 21
Keys.RIGHT = 22
Keys.UP = 19
Keys.E = 33
Keys.ENDCALL = 6
Keys.ENTER = 66
Keys.ENVELOPE = 65
Keys.EQUALS = 70
Keys.EXPLORER = 64
Keys.F = 34
Keys.FOCUS = 80
Keys.G = 35
Keys.GRAVE = 68
Keys.H = 36
Keys.HEADSETHOOK = 79
Keys.HOME = 3
Keys.I = 37
Keys.J = 38
Keys.K = 39
Keys.L = 40
Keys.LEFT_BRACKET = 71
Keys.M = 41
Keys.MEDIA_FAST_FORWARD = 90
Keys.MEDIA_NEXT = 87
Keys.MEDIA_PLAY_PAUSE = 85
Keys.MEDIA_PREVIOUS = 88
Keys.MEDIA_REWIND = 89
Keys.MEDIA_STOP = 86
Keys.MENU = 82
Keys.MINUS = 69
Keys.MUTE = 91
Keys.N = 42
Keys.NOTIFICATION = 83
Keys.NUM = 78
Keys.O = 43
Keys.P = 44
Keys.PAUSE = 121 -- aka break
Keys.PERIOD = 56
Keys.PLUS = 81
Keys.POUND = 18
Keys.POWER = 26
Keys.PRINT_SCREEN = 120 -- aka SYSRQ
Keys.Q = 45
Keys.R = 46
Keys.RIGHT_BRACKET = 72
Keys.S = 47
Keys.SCROLL_LOCK = 116
Keys.SEARCH = 84
Keys.SEMICOLON = 74
Keys.SHIFT_LEFT = 59
Keys.SHIFT_RIGHT = 60
Keys.SLASH = 76
Keys.SOFT_LEFT = 1
Keys.SOFT_RIGHT = 2
Keys.SPACE = 62
Keys.STAR = 17
Keys.SYM = 63 -- on MacOS, this is Command (⌘)
Keys.T = 48
Keys.TAB = 61
Keys.U = 49
Keys.UNKNOWN = 0
Keys.V = 50
Keys.VOLUME_DOWN = 25
Keys.VOLUME_UP = 24
Keys.W = 51
Keys.X = 52
Keys.Y = 53
Keys.Z = 54
Keys.META_ALT_LEFT_ON = 16
Keys.META_ALT_ON = 2
Keys.META_ALT_RIGHT_ON = 32
Keys.META_SHIFT_LEFT_ON = 64
Keys.META_SHIFT_ON = 1
Keys.META_SHIFT_RIGHT_ON = 128
Keys.META_SYM_ON = 4
Keys.CONTROL_LEFT = 129
Keys.CONTROL_RIGHT = 130
Keys.ESCAPE = 111
Keys.END = 123
Keys.INSERT = 124
Keys.PAGE_UP = 92
Keys.PAGE_DOWN = 93
Keys.PICTSYMBOLS = 94
Keys.SWITCH_CHARSET = 95
Keys.BUTTON_CIRCLE = 255
Keys.BUTTON_A = 96
Keys.BUTTON_B = 97
Keys.BUTTON_C = 98
Keys.BUTTON_X = 99
Keys.BUTTON_Y = 100
Keys.BUTTON_Z = 101
Keys.BUTTON_L1 = 102
Keys.BUTTON_R1 = 103
Keys.BUTTON_L2 = 104
Keys.BUTTON_R2 = 105
Keys.BUTTON_THUMBL = 106
Keys.BUTTON_THUMBR = 107
Keys.BUTTON_START = 108
Keys.BUTTON_SELECT = 109
Keys.BUTTON_MODE = 110

Keys.NUMPAD_0 = 144
Keys.NUMPAD_1 = 145
Keys.NUMPAD_2 = 146
Keys.NUMPAD_3 = 147
Keys.NUMPAD_4 = 148
Keys.NUMPAD_5 = 149
Keys.NUMPAD_6 = 150
Keys.NUMPAD_7 = 151
Keys.NUMPAD_8 = 152
Keys.NUMPAD_9 = 153

Keys.NUMPAD_DIVIDE = 154
Keys.NUMPAD_MULTIPLY = 155
Keys.NUMPAD_SUBTRACT = 156
Keys.NUMPAD_ADD = 157
Keys.NUMPAD_DOT = 158
Keys.NUMPAD_COMMA = 159
Keys.NUMPAD_ENTER = 160
Keys.NUMPAD_EQUALS = 161
Keys.NUMPAD_LEFT_PAREN = 162
Keys.NUMPAD_RIGHT_PAREN = 163
Keys.NUM_LOCK = 143

Keys.WORLD_1 = 240
Keys.WORLD_2 = 241

Keys.COLON = 243
Keys.F1 = 131
Keys.F2 = 132
Keys.F3 = 133
Keys.F4 = 134
Keys.F5 = 135
Keys.F6 = 136
Keys.F7 = 137
Keys.F8 = 138
Keys.F9 = 139
Keys.F10 = 140
Keys.F11 = 141
Keys.F12 = 142
Keys.F13 = 183
Keys.F14 = 184
Keys.F15 = 185
Keys.F16 = 186
Keys.F17 = 187
Keys.F18 = 188
Keys.F19 = 189
Keys.F20 = 190
Keys.F21 = 191
Keys.F22 = 192
Keys.F23 = 193
Keys.F24 = 194

Keys.MAX_KEYCODE = 255

local NAMES: { [number]: string } = {
	-- META* variables should not be used with this method.
	[Keys.UNKNOWN] = "Unknown",
	[Keys.SOFT_LEFT] = "Soft Left",
	[Keys.SOFT_RIGHT] = "Soft Right",
	[Keys.HOME] = "Home",
	[Keys.BACK] = "Back",
	[Keys.CALL] = "Call",
	[Keys.ENDCALL] = "End Call",
	[Keys.NUM_0] = "0",
	[Keys.NUM_1] = "1",
	[Keys.NUM_2] = "2",
	[Keys.NUM_3] = "3",
	[Keys.NUM_4] = "4",
	[Keys.NUM_5] = "5",
	[Keys.NUM_6] = "6",
	[Keys.NUM_7] = "7",
	[Keys.NUM_8] = "8",
	[Keys.NUM_9] = "9",
	[Keys.STAR] = "*",
	[Keys.POUND] = "#",
	[Keys.UP] = "Up",
	[Keys.DOWN] = "Down",
	[Keys.LEFT] = "Left",
	[Keys.RIGHT] = "Right",
	[Keys.CENTER] = "Center",
	[Keys.VOLUME_UP] = "Volume Up",
	[Keys.VOLUME_DOWN] = "Volume Down",
	[Keys.POWER] = "Power",
	[Keys.CAMERA] = "Camera",
	[Keys.CLEAR] = "Clear",
	[Keys.A] = "A",
	[Keys.B] = "B",
	[Keys.C] = "C",
	[Keys.D] = "D",
	[Keys.E] = "E",
	[Keys.F] = "F",
	[Keys.G] = "G",
	[Keys.H] = "H",
	[Keys.I] = "I",
	[Keys.J] = "J",
	[Keys.K] = "K",
	[Keys.L] = "L",
	[Keys.M] = "M",
	[Keys.N] = "N",
	[Keys.O] = "O",
	[Keys.P] = "P",
	[Keys.Q] = "Q",
	[Keys.R] = "R",
	[Keys.S] = "S",
	[Keys.T] = "T",
	[Keys.U] = "U",
	[Keys.V] = "V",
	[Keys.W] = "W",
	[Keys.X] = "X",
	[Keys.Y] = "Y",
	[Keys.Z] = "Z",
	[Keys.COMMA] = ",",
	[Keys.PERIOD] = ".",
	[Keys.ALT_LEFT] = "L-Alt",
	[Keys.ALT_RIGHT] = "R-Alt",
	[Keys.SHIFT_LEFT] = "L-Shift",
	[Keys.SHIFT_RIGHT] = "R-Shift",
	[Keys.TAB] = "Tab",
	[Keys.SPACE] = "Space",
	[Keys.SYM] = "SYM",
	[Keys.EXPLORER] = "Explorer",
	[Keys.ENVELOPE] = "Envelope",
	[Keys.ENTER] = "Enter",
	[Keys.DEL] = "Delete", -- also BACKSPACE
	[Keys.GRAVE] = "`",
	[Keys.MINUS] = "-",
	[Keys.EQUALS] = "=",
	[Keys.LEFT_BRACKET] = "[",
	[Keys.RIGHT_BRACKET] = "]",
	[Keys.BACKSLASH] = "\\",
	[Keys.SEMICOLON] = ";",
	[Keys.APOSTROPHE] = "'",
	[Keys.SLASH] = "/",
	[Keys.AT] = "@",
	[Keys.NUM] = "Num",
	[Keys.HEADSETHOOK] = "Headset Hook",
	[Keys.FOCUS] = "Focus",
	[Keys.PLUS] = "Plus",
	[Keys.MENU] = "Menu",
	[Keys.NOTIFICATION] = "Notification",
	[Keys.SEARCH] = "Search",
	[Keys.MEDIA_PLAY_PAUSE] = "Play/Pause",
	[Keys.MEDIA_STOP] = "Stop Media",
	[Keys.MEDIA_NEXT] = "Next Media",
	[Keys.MEDIA_PREVIOUS] = "Prev Media",
	[Keys.MEDIA_REWIND] = "Rewind",
	[Keys.MEDIA_FAST_FORWARD] = "Fast Forward",
	[Keys.MUTE] = "Mute",
	[Keys.PAGE_UP] = "Page Up",
	[Keys.PAGE_DOWN] = "Page Down",
	[Keys.PICTSYMBOLS] = "PICTSYMBOLS",
	[Keys.SWITCH_CHARSET] = "SWITCH_CHARSET",
	[Keys.BUTTON_A] = "A Button",
	[Keys.BUTTON_B] = "B Button",
	[Keys.BUTTON_C] = "C Button",
	[Keys.BUTTON_X] = "X Button",
	[Keys.BUTTON_Y] = "Y Button",
	[Keys.BUTTON_Z] = "Z Button",
	[Keys.BUTTON_L1] = "L1 Button",
	[Keys.BUTTON_R1] = "R1 Button",
	[Keys.BUTTON_L2] = "L2 Button",
	[Keys.BUTTON_R2] = "R2 Button",
	[Keys.BUTTON_THUMBL] = "Left Thumb",
	[Keys.BUTTON_THUMBR] = "Right Thumb",
	[Keys.BUTTON_START] = "Start",
	[Keys.BUTTON_SELECT] = "Select",
	[Keys.BUTTON_MODE] = "Button Mode",
	[Keys.FORWARD_DEL] = "Forward Delete",
	[Keys.CONTROL_LEFT] = "L-Ctrl",
	[Keys.CONTROL_RIGHT] = "R-Ctrl",
	[Keys.ESCAPE] = "Escape",
	[Keys.END] = "End",
	[Keys.INSERT] = "Insert",
	[Keys.NUMPAD_0] = "Numpad 0",
	[Keys.NUMPAD_1] = "Numpad 1",
	[Keys.NUMPAD_2] = "Numpad 2",
	[Keys.NUMPAD_3] = "Numpad 3",
	[Keys.NUMPAD_4] = "Numpad 4",
	[Keys.NUMPAD_5] = "Numpad 5",
	[Keys.NUMPAD_6] = "Numpad 6",
	[Keys.NUMPAD_7] = "Numpad 7",
	[Keys.NUMPAD_8] = "Numpad 8",
	[Keys.NUMPAD_9] = "Numpad 9",
	[Keys.COLON] = ":",
	[Keys.F1] = "F1",
	[Keys.F2] = "F2",
	[Keys.F3] = "F3",
	[Keys.F4] = "F4",
	[Keys.F5] = "F5",
	[Keys.F6] = "F6",
	[Keys.F7] = "F7",
	[Keys.F8] = "F8",
	[Keys.F9] = "F9",
	[Keys.F10] = "F10",
	[Keys.F11] = "F11",
	[Keys.F12] = "F12",
	[Keys.F13] = "F13",
	[Keys.F14] = "F14",
	[Keys.F15] = "F15",
	[Keys.F16] = "F16",
	[Keys.F17] = "F17",
	[Keys.F18] = "F18",
	[Keys.F19] = "F19",
	[Keys.F20] = "F20",
	[Keys.F21] = "F21",
	[Keys.F22] = "F22",
	[Keys.F23] = "F23",
	[Keys.F24] = "F24",
	[Keys.NUMPAD_DIVIDE] = "Num /",
	[Keys.NUMPAD_MULTIPLY] = "Num *",
	[Keys.NUMPAD_SUBTRACT] = "Num -",
	[Keys.NUMPAD_ADD] = "Num +",
	[Keys.NUMPAD_DOT] = "Num .",
	[Keys.NUMPAD_COMMA] = "Num ,",
	[Keys.NUMPAD_ENTER] = "Num Enter",
	[Keys.NUMPAD_EQUALS] = "Num =",
	[Keys.NUMPAD_LEFT_PAREN] = "Num (",
	[Keys.NUMPAD_RIGHT_PAREN] = "Num )",
	[Keys.NUM_LOCK] = "Num Lock",
	[Keys.CAPS_LOCK] = "Caps Lock",
	[Keys.SCROLL_LOCK] = "Scroll Lock",
	[Keys.PAUSE] = "Pause",
	[Keys.PRINT_SCREEN] = "Print",
	-- BUTTON_CIRCLE unhandled, as it conflicts with the more likely to be pressed F12
}

-- a human readable representation of the keycode, or nil when it has none. The returned value can
-- be used in Keys.valueOf.
function Keys.toString(keycode: number): string?
	if keycode < 0 then
		J.Jm.throw("IllegalArgumentException", "keycode cannot be negative, keycode: " .. keycode)
	end
	if keycode > Keys.MAX_KEYCODE then
		J.Jm.throw("IllegalArgumentException", "keycode cannot be greater than 255, keycode: " .. keycode)
	end
	-- key name not found: nil
	return NAMES[keycode]
end

local keyNames: { [string]: number }? = nil

-- lazily intialized in Keys.valueOf
local function initializeKeyNames()
	local names = {}
	for i = 0, 255 do
		local name = Keys.toString(i)
		if name ~= nil then
			names[name] = i
		end
	end
	keyNames = names
end

-- keyname: the keyname returned by Keys.toString; returns the int keycode, or -1
function Keys.valueOf(keyname: string): number
	if keyNames == nil then
		initializeKeyNames()
	end
	local code = (keyNames :: { [string]: number })[keyname]
	return if code ~= nil then code else -1
end

-- ---------- InputAdapter ----------

-- An adapter class for InputProcessor. You can derive from this and only override what you are
-- interested in.
local InputAdapter = Class.new("com.badlogic.gdx.InputAdapter")
GdxInput.InputAdapter = InputAdapter

function InputAdapter:keyDown(_keycode: number): boolean
	return false
end

function InputAdapter:keyUp(_keycode: number): boolean
	return false
end

function InputAdapter:keyTyped(_character: string): boolean
	return false
end

function InputAdapter:touchDown(_screenX: number, _screenY: number, _pointer: number, _button: number): boolean
	return false
end

function InputAdapter:touchUp(_screenX: number, _screenY: number, _pointer: number, _button: number): boolean
	return false
end

function InputAdapter:touchCancelled(_screenX: number, _screenY: number, _pointer: number, _button: number): boolean
	return false
end

function InputAdapter:touchDragged(_screenX: number, _screenY: number, _pointer: number): boolean
	return false
end

function InputAdapter:mouseMoved(_screenX: number, _screenY: number): boolean
	return false
end

function InputAdapter:scrolled(_amountX: number, _amountY: number): boolean
	return false
end

-- ---------- InputMultiplexer ----------

-- An InputProcessor that delegates to an ordered list of other InputProcessors. Delegation for an
-- event stops if a processor returns true, which indicates that the event was handled.
local InputMultiplexer = Class.new("com.badlogic.gdx.InputMultiplexer")
GdxInput.InputMultiplexer = InputMultiplexer

-- new InputMultiplexer(processors...)
function InputMultiplexer:init(...: any)
	-- a SnapshotArray in libGDX: an event walks the processors as they were when it began
	self.processors = Class.make(J.ArrayList)
	for i = 1, select("#", ...) do
		self.processors:add((select(i, ...)))
	end
end

-- addProcessor(index, processor) or addProcessor(processor)
function InputMultiplexer:addProcessor(index: any, processor: any?)
	if processor == nil and type(index) ~= "number" then
		processor = index
		index = nil
	end
	if processor == nil then
		J.Jm.throw("NullPointerException", "processor cannot be null")
	end
	if index ~= nil then
		self.processors:add(index, processor)
	else
		self.processors:add(processor)
	end
end

-- removeProcessor(index) or removeProcessor(processor)
function InputMultiplexer:removeProcessor(processor: any)
	if type(processor) == "number" then
		self.processors:removeAt(processor)
	else
		self.processors:remove(processor)
	end
end

-- the number of processors in this multiplexer
function InputMultiplexer:size(): number
	return self.processors:size()
end

function InputMultiplexer:clear()
	self.processors:clear()
end

function InputMultiplexer:getProcessors(): any
	return self.processors
end

-- each event, for every processor in order until one returns true
local function delegate(name: string)
	InputMultiplexer[name] = function(self: any, ...: any): boolean
		local items = self.processors:toArray()
		for i = 0, items.length - 1 do
			local processor = items[i]
			if processor[name](processor, ...) then
				return true
			end
		end
		return false
	end
end

for _, name in
	{
		"keyDown",
		"keyUp",
		"keyTyped",
		"touchDown",
		"touchUp",
		"touchCancelled",
		"touchDragged",
		"mouseMoved",
		"scrolled",
	}
do
	delegate(name)
end

return GdxInput
