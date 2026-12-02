-- The Roblox side of input (src/client/Platform/Input.luau) against a fake UserInputService: what
-- it calls on the processor chain for mouse, touch, wheel and keys, in the root frame's pixels, and
-- that those calls reach a PointerArea through the ported InputHandler as libGDX's would. What it
-- sends is what libGDX's desktop (mouse, keys) and Android (touches) backends send; the reasons
-- are on the adapter.
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Input = L.client("Platform/Input")

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function signal(): any
	local s = { handlers = {} }
	function s.Connect(this: any, fn: any): any
		table.insert(this.handlers, fn)
		return {
			Disconnect = function()
				table.remove(this.handlers, table.find(this.handlers, fn))
			end,
		}
	end
	function s.Fire(this: any, ...: any)
		for _, h in table.clone(this.handlers) do
			h(...)
		end
	end
	return s
end

local function fakeUis(): any
	return { InputBegan = signal(), InputChanged = signal(), InputEnded = signal() }
end

-- an InputObject: its enums by name, as the adapter reads them
local function io(kind: string, x: number, y: number, extra: { [string]: any }?): any
	local e = extra or {}
	return {
		UserInputType = { Name = kind },
		UserInputState = { Name = e.state or "Begin" },
		KeyCode = { Name = e.key or "Unknown" },
		Position = { X = x, Y = y, Z = e.z or 0 },
	}
end

-- the root frame sits 36 pixels above the inset-free origin (IgnoreGuiInset)
local ROOT = { AbsolutePosition = { X = 0, Y = -36 } }

-- a processor that writes down every call
local function recorder(): (any, { string })
	local calls = {}
	local p = {}
	for _, name in
		{ "keyDown", "keyUp", "touchDown", "touchUp", "touchCancelled", "touchDragged", "mouseMoved", "scrolled" }
	do
		p[name] = function(_self: any, ...: any): boolean
			local args = table.pack(...)
			local parts = { name }
			for i = 1, args.n do
				table.insert(parts, tostring(args[i]))
			end
			table.insert(calls, table.concat(parts, " "))
			return true
		end
	end
	return p, calls
end

local function expect(calls: { string }, want: { string })
	local a, b = table.concat(calls, " | "), table.concat(want, " | ")
	check(a == b, `\n got  {a}\n want {b}`)
end

local function adapter(): (any, any, { string })
	local uis = fakeUis()
	local input = Input.new(ROOT, uis)
	local p, calls = recorder()
	input:setInputProcessor(p)
	return input, uis, calls
end

return {
	["the mouse is pointer 0: presses, drags while held, moves otherwise"] = function()
		local _, uis, calls = adapter()
		uis.InputChanged:Fire(io("MouseMovement", 10, 4), false)
		uis.InputBegan:Fire(io("MouseButton1", 10, 4), false)
		uis.InputChanged:Fire(io("MouseMovement", 12.7, 5.2), false)
		uis.InputBegan:Fire(io("MouseButton2", 12, 5), false)
		uis.InputEnded:Fire(io("MouseButton1", 12, 5), false)
		uis.InputChanged:Fire(io("MouseMovement", 13, 6), false)
		uis.InputEnded:Fire(io("MouseButton2", 13, 6), false)
		uis.InputChanged:Fire(io("MouseMovement", 14, 6), false)
		uis.InputBegan:Fire(io("MouseButton3", 14, 6), false)
		uis.InputEnded:Fire(io("MouseButton3", 14, 6), false)
		expect(calls, {
			"mouseMoved 10 40",
			"touchDown 10 40 0 0",
			"touchDragged 12 41 0",
			"touchDown 12 41 0 1",
			"touchUp 12 41 0 0",
			-- one button is still held
			"touchDragged 13 42 0",
			"touchUp 13 42 0 1",
			"mouseMoved 14 42",
			"touchDown 14 42 0 2",
			"touchUp 14 42 0 2",
		})
	end,
	["a press Roblox used is not passed on, and neither is its release"] = function()
		local _, uis, calls = adapter()
		uis.InputBegan:Fire(io("MouseButton1", 10, 4), true)
		uis.InputChanged:Fire(io("MouseMovement", 11, 4), true)
		uis.InputEnded:Fire(io("MouseButton1", 11, 4), false)
		uis.InputEnded:Fire(io("MouseButton2", 11, 4), false)
		uis.InputBegan:Fire(io("Touch", 5, 5), true)
		uis.InputEnded:Fire(io("Touch", 5, 5), false)
		uis.InputBegan:Fire(io("Keyboard", 0, 0, { key = "W" }), true)
		uis.InputEnded:Fire(io("Keyboard", 0, 0, { key = "W" }), false)
		uis.InputChanged:Fire(io("MouseWheel", 0, 0, { z = 1 }), true)
		-- moves are passed on regardless: libGDX sees every move in its window
		expect(calls, { "mouseMoved 11 40" })
	end,
	["touches take the lowest free pointer, drag, end and cancel"] = function()
		local _, uis, calls = adapter()
		local t1, t2, t3 = io("Touch", 1, 1), io("Touch", 2, 2), io("Touch", 3, 3)
		uis.InputBegan:Fire(t1, false)
		uis.InputBegan:Fire(t2, false)
		t2.Position = { X = 4, Y = 5, Z = 0 }
		uis.InputChanged:Fire(t2, false)
		uis.InputEnded:Fire(t1, false)
		uis.InputBegan:Fire(t3, false)
		t3.UserInputState = { Name = "Cancel" }
		uis.InputEnded:Fire(t3, false)
		uis.InputEnded:Fire(t2, false)
		-- a touch that ended is forgotten
		uis.InputChanged:Fire(t2, false)
		uis.InputEnded:Fire(t2, false)
		expect(calls, {
			"touchDown 1 37 0 0",
			"touchDown 2 38 1 0",
			"touchDragged 4 41 1",
			"touchUp 1 37 0 0",
			"touchDown 3 39 0 0",
			"touchCancelled 3 39 0 0",
			"touchUp 4 41 1 0",
		})
	end,
	["at most 20 touches, as libGDX's Android backend"] = function()
		local _, uis, calls = adapter()
		for i = 1, 21 do
			uis.InputBegan:Fire(io("Touch", i, 0), false)
		end
		check(#calls == 20 and calls[20] == "touchDown 20 36 19 0", "20 touches: " .. tostring(calls[#calls]))
	end,
	["the wheel: positive towards the player"] = function()
		local _, uis, calls = adapter()
		uis.InputChanged:Fire(io("MouseWheel", 50, 50, { z = 1 }), false)
		uis.InputChanged:Fire(io("MouseWheel", 50, 50, { z = -1 }), false)
		expect(calls, { "scrolled 0 -1", "scrolled 0 1" })
	end,
	["keys are libGDX's codes; a release sends the code its press did"] = function()
		local _, uis, calls = adapter()
		for _, key in { "W", "Escape", "KeypadEight", "One", "F5", "Equals", "LeftMeta" } do
			uis.InputBegan:Fire(io("Keyboard", 0, 0, { key = key }), false)
		end
		uis.InputEnded:Fire(io("Keyboard", 0, 0, { key = "W" }), false)
		uis.InputEnded:Fire(io("Keyboard", 0, 0, { key = "LeftMeta" }), false)
		uis.InputEnded:Fire(io("Keyboard", 0, 0, { key = "Q" }), false)
		expect(calls, {
			"keyDown 51",
			"keyDown 111",
			"keyDown 152",
			"keyDown 8",
			"keyDown 135",
			"keyDown 70",
			-- no libGDX code: UNKNOWN, as libGDX sends it
			"keyDown 0",
			"keyUp 51",
			"keyUp 0",
		})
	end,
	["every key the original binds by default can be pressed, except PLUS, which desktop libGDX never sends"] = function()
		local Keys = J.GdxInput.Keys
		local reachable = {}
		for name, code in Input.KEYS do
			check(Keys.toString(code) ~= nil, name .. " maps to " .. code .. ", which has no name")
			reachable[code] = true
		end
		for code in J.SPDAction.getDefaults() do
			check(reachable[code] or code == Keys.PLUS, "no Roblox key gives " .. code)
		end
	end,
	["positions are truncated toward zero, as libGDX casts them"] = function()
		local _, uis, calls = adapter()
		uis.InputChanged:Fire(io("MouseMovement", -0.5, -36.5), false)
		uis.InputChanged:Fire(io("MouseMovement", -1.5, 7.9), false)
		expect(calls, { "mouseMoved 0 0", "mouseMoved -1 43" })
	end,
	["the mouse's movement is reported in ints, truncated toward zero, for Cursor"] = function()
		local uis = fakeUis()
		local input = Input.new(ROOT, uis)
		local delta = { X = 3.7, Y = -2.5 }
		function uis.GetMouseDelta(_self: any): any
			return delta
		end
		check(input:getDeltaX() == 3 and input:getDeltaY() == -2, "delta truncated toward zero")
	end,
	["nothing is sent before a processor is set, and nothing after destroy"] = function()
		local uis = fakeUis()
		local input = Input.new(ROOT, uis)
		uis.InputBegan:Fire(io("MouseButton1", 1, 1), false)
		local p, calls = recorder()
		input:setInputProcessor(p)
		check(input:getInputProcessor() == p, "getInputProcessor")
		input:destroy()
		uis.InputBegan:Fire(io("MouseButton1", 1, 1), false)
		check(#calls == 0 and #uis.InputBegan.handlers == 0, "disconnected")
	end,
	["through the InputHandler a tap clicks a PointerArea in the root frame's pixels"] = function()
		local Game = J.Game
		local savedPlatform, savedHandler = Game.platform, Game.inputHandler
		local uis = fakeUis()
		local input = Input.new(ROOT, uis)
		Game.platform = { input = input }
		Game.width, Game.height = 480, 320
		J.Camera.reset()
		-- made as Game.create makes it: Gdx.input is the platform's
		Game.inputHandler = Class.make(J.InputHandler)
		check(input:getInputProcessor() == Game.inputHandler.multiplexer, "the handler set its chain")

		local seen = {}
		local area = Class.make(J.PointerArea, 100, 50, 40, 40)
		area._camera = J.Camera.main
		function area.onClick(_self: any, e: any)
			table.insert(seen, `click {e.current.x},{e.current.y} start {e.start.x},{e.start.y}`)
		end
		function area.onDrag(_self: any, e: any)
			table.insert(seen, `drag {e.current.x},{e.current.y}`)
		end

		local t = io("Touch", 110, 24)
		uis.InputBegan:Fire(t, false)
		Game.inputHandler:processAllEvents()
		t.Position = { X = 120, Y = 34, Z = 0 }
		uis.InputChanged:Fire(t, false)
		Game.inputHandler:processAllEvents()
		uis.InputEnded:Fire(t, false)
		Game.inputHandler:processAllEvents()
		area:destroy()
		Game.platform, Game.inputHandler = savedPlatform, savedHandler
		local got = table.concat(seen, " | ")
		check(got == "drag 120,70 | click 120,70 start 110,60", got)
	end,
}
