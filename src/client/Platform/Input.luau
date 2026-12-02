-- libGDX's Gdx.input on Roblox (issue #27): UserInputService's mouse, touches, wheel and keys become
-- the calls a libGDX backend makes on the input processor the game sets (the InputHandler's
-- chain), in the pixels of the presenter's root frame, which are Game.width/height. It plays the
-- part of libGDX's desktop backend for the mouse and keys and of its Android backend for touches:
--
-- - The mouse is pointer 0. A press is touchDown with MouseButton1/2/3 as LEFT/RIGHT/MIDDLE, its
--   release touchUp; a move is touchDragged while any button is held and mouseMoved otherwise.
-- - A touch takes the lowest free pointer index (libGDX's Android pointers, at most 20) as LEFT;
--   it moves as touchDragged and ends as touchUp, or touchCancelled when Roblox cancels it.
-- - A wheel turn is scrolled(0, -turn): libGDX's amount is positive towards the player and
--   Roblox's Position.Z is positive away from them.
-- - A key is keyDown/keyUp with the libGDX code libGDX's desktop backend gives that key (KEYS);
--   keys it has no code for are Keys.UNKNOWN, as libGDX sends them.
--
-- A press, touch, key or wheel turn Roblox has already used (gameProcessedEvent: chat, the core
-- GUI) is not passed on, and neither is the release of a press that was not, so every down the
-- game hears has its up. Positions are InputObject.Position less the root frame's
-- AbsolutePosition, which are measured from the same origin, truncated to ints as libGDX's are.
-- Enum items are compared by name, so the adapter runs in Lune against a fake UserInputService
-- (tests/spec/input_platform.spec.luau).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared: any = ReplicatedStorage:WaitForChild("Shared")
local J: any = require(if typeof(Shared) == "Instance" then Shared:WaitForChild("J") else Shared.J)

local GdxInput = J.GdxInput
local Keys, Buttons = GdxInput.Keys, GdxInput.Buttons

local Input = {}
Input.__index = Input

-- libGDX Android's NUM_TOUCHES
local NUM_TOUCHES = 20

-- Enum.KeyCode names -> libGDX key codes, as libGDX's desktop backend maps the same GLFW keys
-- (DefaultLwjgl3Input.getGdxKeyCode)
local KEYS: { [string]: number } = {
	Space = Keys.SPACE,
	Quote = Keys.APOSTROPHE,
	Comma = Keys.COMMA,
	Minus = Keys.MINUS,
	Period = Keys.PERIOD,
	Slash = Keys.SLASH,
	Zero = Keys.NUM_0,
	One = Keys.NUM_1,
	Two = Keys.NUM_2,
	Three = Keys.NUM_3,
	Four = Keys.NUM_4,
	Five = Keys.NUM_5,
	Six = Keys.NUM_6,
	Seven = Keys.NUM_7,
	Eight = Keys.NUM_8,
	Nine = Keys.NUM_9,
	Semicolon = Keys.SEMICOLON,
	Equals = Keys.EQUALS,
	LeftBracket = Keys.LEFT_BRACKET,
	BackSlash = Keys.BACKSLASH,
	RightBracket = Keys.RIGHT_BRACKET,
	Backquote = Keys.GRAVE,
	Escape = Keys.ESCAPE,
	Return = Keys.ENTER,
	Tab = Keys.TAB,
	Backspace = Keys.BACKSPACE,
	Insert = Keys.INSERT,
	Delete = Keys.FORWARD_DEL,
	Right = Keys.RIGHT,
	Left = Keys.LEFT,
	Down = Keys.DOWN,
	Up = Keys.UP,
	PageUp = Keys.PAGE_UP,
	PageDown = Keys.PAGE_DOWN,
	Home = Keys.HOME,
	End = Keys.END,
	CapsLock = Keys.CAPS_LOCK,
	ScrollLock = Keys.SCROLL_LOCK,
	Print = Keys.PRINT_SCREEN,
	Pause = Keys.PAUSE,
	NumLock = Keys.NUM_LOCK,
	KeypadZero = Keys.NUMPAD_0,
	KeypadOne = Keys.NUMPAD_1,
	KeypadTwo = Keys.NUMPAD_2,
	KeypadThree = Keys.NUMPAD_3,
	KeypadFour = Keys.NUMPAD_4,
	KeypadFive = Keys.NUMPAD_5,
	KeypadSix = Keys.NUMPAD_6,
	KeypadSeven = Keys.NUMPAD_7,
	KeypadEight = Keys.NUMPAD_8,
	KeypadNine = Keys.NUMPAD_9,
	KeypadPeriod = Keys.NUMPAD_DOT,
	KeypadDivide = Keys.NUMPAD_DIVIDE,
	KeypadMultiply = Keys.NUMPAD_MULTIPLY,
	KeypadMinus = Keys.NUMPAD_SUBTRACT,
	KeypadPlus = Keys.NUMPAD_ADD,
	KeypadEnter = Keys.NUMPAD_ENTER,
	KeypadEquals = Keys.NUMPAD_EQUALS,
	LeftShift = Keys.SHIFT_LEFT,
	LeftControl = Keys.CONTROL_LEFT,
	LeftAlt = Keys.ALT_LEFT,
	LeftSuper = Keys.SYM,
	RightShift = Keys.SHIFT_RIGHT,
	RightControl = Keys.CONTROL_RIGHT,
	RightAlt = Keys.ALT_RIGHT,
	RightSuper = Keys.SYM,
	Menu = Keys.MENU,
}
for c = string.byte("A"), string.byte("Z") do
	local letter = string.char(c)
	KEYS[letter] = Keys[letter]
end
for f = 1, 15 do
	-- Roblox has F1 to F15
	KEYS["F" .. f] = Keys["F" .. f]
end
Input.KEYS = KEYS

local MOUSE_BUTTONS: { [string]: number } = {
	MouseButton1 = Buttons.LEFT,
	MouseButton2 = Buttons.RIGHT,
	MouseButton3 = Buttons.MIDDLE,
}

-- (int) of a float, as libGDX's backends cast positions; an int has no -0
local function toInt(v: number): number
	local r = J.Jm.toInt(v)
	return if r == 0 then 0 else r
end

-- Input.new(root, uis?): Gdx.input for the presenter's root frame, fed by UserInputService (or a
-- stand-in with the same three signals)
function Input.new(root: any, uis: any?): any
	local self = setmetatable({}, Input)
	self.root = root
	self.uis = uis or game:GetService("UserInputService")
	self.processor = nil
	-- the mouse buttons held, and how many (libGDX's mousePressed)
	self.buttons = {} :: { [string]: boolean }
	self.mousePressed = 0
	-- each touch's pointer index, and the indices in use
	self.touches = {} :: { [any]: number }
	self.pointers = {} :: { [number]: boolean }
	-- each key held, by KeyCode name, with the code its press was sent as
	self.keys = {} :: { [string]: number }
	self.connections = {
		self.uis.InputBegan:Connect(function(io, gameProcessed)
			self:began(io, gameProcessed)
		end),
		self.uis.InputChanged:Connect(function(io, gameProcessed)
			self:changed(io, gameProcessed)
		end),
		self.uis.InputEnded:Connect(function(io, gameProcessed)
			self:ended(io, gameProcessed)
		end),
	}
	return self
end

-- ---------- Gdx.input ----------

function Input:setInputProcessor(processor: any)
	self.processor = processor
end

function Input:getInputProcessor(): any
	return self.processor
end

-- Roblox has no Android back or menu key to catch
function Input:setCatchKey(_keycode: number, _catchKey: boolean) end

-- the controller's virtual pointer hides and holds the system cursor
function Input:setCursorCatched(catched: boolean)
	self.uis.MouseBehavior = if catched then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
	self.uis.MouseIconEnabled = not catched
end

-- Roblox cannot move the system cursor
function Input:setCursorPosition(_x: number, _y: number) end

-- the mouse's movement in the last frame, in ints as libGDX's desktop backend gives it; Roblox
-- reports it while the cursor is caught (MouseBehavior.LockCenter), which is when Cursor asks
function Input:getDeltaX(): number
	return toInt(self.uis:GetMouseDelta().X)
end

function Input:getDeltaY(): number
	return toInt(self.uis:GetMouseDelta().Y)
end

function Input:destroy()
	for _, c in self.connections do
		c:Disconnect()
	end
	table.clear(self.connections)
end

-- ---------- UserInputService ----------

function Input:position(io: any): (number, number)
	local origin = self.root.AbsolutePosition
	return toInt(io.Position.X - origin.X), toInt(io.Position.Y - origin.Y)
end

function Input:began(io: any, gameProcessed: boolean)
	local processor = self.processor
	if processor == nil or gameProcessed then
		return
	end
	local kind = io.UserInputType.Name
	local button = MOUSE_BUTTONS[kind]
	if button ~= nil then
		self.buttons[kind] = true
		self.mousePressed += 1
		local x, y = self:position(io)
		processor:touchDown(x, y, 0, button)
	elseif kind == "Touch" then
		local pointer = 0
		while self.pointers[pointer] do
			pointer += 1
		end
		if pointer >= NUM_TOUCHES then
			return
		end
		self.pointers[pointer] = true
		self.touches[io] = pointer
		local x, y = self:position(io)
		processor:touchDown(x, y, pointer, Buttons.LEFT)
	elseif kind == "Keyboard" then
		local name = io.KeyCode.Name
		local code = KEYS[name] or Keys.UNKNOWN
		self.keys[name] = code
		processor:keyDown(code)
	end
end

function Input:changed(io: any, gameProcessed: boolean)
	local processor = self.processor
	if processor == nil then
		return
	end
	local kind = io.UserInputType.Name
	if kind == "MouseMovement" then
		local x, y = self:position(io)
		if self.mousePressed > 0 then
			processor:touchDragged(x, y, 0)
		else
			processor:mouseMoved(x, y)
		end
	elseif kind == "Touch" then
		local pointer = self.touches[io]
		if pointer ~= nil then
			local x, y = self:position(io)
			processor:touchDragged(x, y, pointer)
		end
	elseif kind == "MouseWheel" and not gameProcessed then
		processor:scrolled(0, -io.Position.Z)
	end
end

function Input:ended(io: any, _gameProcessed: boolean)
	local processor = self.processor
	if processor == nil then
		return
	end
	local kind = io.UserInputType.Name
	local button = MOUSE_BUTTONS[kind]
	if button ~= nil then
		if not self.buttons[kind] then
			return
		end
		self.buttons[kind] = nil
		self.mousePressed = math.max(0, self.mousePressed - 1)
		local x, y = self:position(io)
		processor:touchUp(x, y, 0, button)
	elseif kind == "Touch" then
		local pointer = self.touches[io]
		if pointer == nil then
			return
		end
		self.touches[io] = nil
		self.pointers[pointer] = nil
		local x, y = self:position(io)
		if io.UserInputState.Name == "Cancel" then
			processor:touchCancelled(x, y, pointer, Buttons.LEFT)
		else
			processor:touchUp(x, y, pointer, Buttons.LEFT)
		end
	elseif kind == "Keyboard" then
		local name = io.KeyCode.Name
		local code = self.keys[name]
		if code == nil then
			return
		end
		self.keys[name] = nil
		processor:keyUp(code)
	end
end

return Input
