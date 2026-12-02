-- noosa's Cursor (issue #148) against the compiled original: tests/fixtures/cursor.txt, printed by
-- tools/oracle/CursorOracle.java (bash tools/oracle/run-cursor.sh) on libGDX's headless backend
-- with a Gdx.input and a Gdx.graphics that log what Cursor asks of them. The same steps run here
-- with the port's platform (Game.platform.input and .graphics) faked the same way, and every line
-- must match: the types and their files, capturing and releasing the cursor with and without the
-- controller pointer, a pointer event made while captured (placed at half the width, both ways),
-- the mouse delta, and the custom cursor kept, disposed or remade.
--
-- The custom cursor's image is the platform's in the port (src/shared/watabou/noosa/ui/Cursor.luau):
-- the fake graphics builds its size as the original does, from the baked gdx/ PNG scaled by the
-- zoom into the next power of two, so the sizes check that a platform given the file and zoom has
-- what it needs. Without a platform input nothing is caught and the delta is (0, 0), as the last
-- test checks.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local out: { string } = {}
local function log(s: string)
	table.insert(out, s)
end

-- a float as Java prints a float that holds an int; anything else shows itself
local function n(f: number): string
	if f == math.floor(f) and math.abs(f) ~= math.huge then
		return string.format("%d", f)
	end
	return tostring(f)
end

local function p(pt: any): string
	return n(pt.x) .. "," .. n(pt.y)
end

local Cursor, ControllerHandler, Game = J.Cursor, J.ControllerHandler, J.Game

local function state(step: string)
	log(
		`{step}: captured={tostring(Cursor.isCursorCaptured())} pointer={tostring(
			ControllerHandler.controllerPointerActive()
		)} controller={tostring(ControllerHandler.controllerActive)} delta={p(Cursor.getCursorDelta())}`
	)
end

-- the size libGDX's Cursor gives the image: the PNG scaled by the zoom, in the next power of two
local function cursorSize(file: string, zoom: number): string
	local img = J.get("Gfx/Pixmap").fromAsset(file)
	local w2, h2 = 2, 2
	while w2 < img:getWidth() * zoom do
		w2 *= 2
	end
	while h2 < img:getHeight() * zoom do
		h2 *= 2
	end
	return `{w2}x{h2}`
end

local function fakePlatform(): any
	local input = {}
	function input.setCursorCatched(_self: any, catched: boolean)
		log(`catched {tostring(catched)}`)
	end
	function input.setCursorPosition(_self: any, x: number, y: number)
		log(`cursor at {x},{y}`)
	end
	function input.getDeltaX(_self: any): number
		return 3
	end
	function input.getDeltaY(_self: any): number
		return -4
	end
	local graphics = {}
	function graphics.newCursor(_self: any, file: string, zoom: number): any
		local size = cursorSize(file, zoom)
		log(`newCursor {size} at 0,0`)
		return {
			dispose = function(_c: any)
				log(`dispose {size}`)
			end,
		}
	end
	function graphics.setCursor(_self: any, _cursor: any)
		log("setCursor")
	end
	return { input = input, graphics = graphics }
end

local tests = {}

tests["capturing, the delta and the custom cursor are the original's"] = function()
	local saved = { Game.platform, Game.width, Game.height }
	Game.platform = fakePlatform()
	Game.width, Game.height = 301, 200

	for _, t in Cursor.Type.values() do
		log(`type {t:name()} {t.file}`)
	end

	state("start")
	Cursor.captureCursor(true)
	state("captured")
	local PointerEvent = J.PointerEvent
	local e = Class.make(PointerEvent, 10, 20, 0, PointerEvent.Type.HOVER)
	log(`event while captured at {p(e.current)}`)
	Cursor.captureCursor(false)
	state("released")
	e = Class.make(PointerEvent, 10, 20, 0, PointerEvent.Type.HOVER)
	log(`event while released at {p(e.current)}`)

	ControllerHandler.setControllerPointer(true)
	state("pointer on")
	Cursor.captureCursor(true)
	state("captured with the pointer")
	ControllerHandler.setControllerPointer(false)
	state("pointer off while captured")
	ControllerHandler.setControllerPointer(true)
	ControllerHandler.updateControllerPointer(Class.make(J.PointF, 7, 9), false)
	state("pointer on again")
	Cursor.captureCursor(false)
	log(`pointer at {p(ControllerHandler.getControllerPointerPos())}`)
	state("released with the pointer")
	ControllerHandler.setControllerPointer(false)
	state("pointer off")

	local types = Cursor.Type.values()
	for _, c in { { 0, 3 }, { 0, 3 }, { 0, 2 }, { 1, 2 }, { 1, 2 }, { 0, 5 } } do
		local t = types[c[1]]
		log(`setCustomCursor {t:name()} {c[2]}`)
		Cursor.setCustomCursor(t, c[2])
	end

	Game.platform, Game.width, Game.height = saved[1], saved[2], saved[3]

	local want = {}
	for line in string.gmatch(fs.readFile("tests/fixtures/cursor.txt"), "[^\r\n]+") do
		table.insert(want, line)
	end
	for i = 1, math.max(#want, #out) do
		check(out[i] == want[i], `line {i}:\n got  {tostring(out[i])}\n want {tostring(want[i])}`)
	end
end

tests["without a platform input nothing is caught and the delta is zero"] = function()
	local saved = Game.platform
	Game.platform = nil
	Cursor.captureCursor(true)
	check(Cursor.isCursorCaptured(), "captured")
	local d = Cursor.getCursorDelta()
	check(d.x == 0 and d.y == 0, "delta")
	Cursor.captureCursor(false)
	check(not Cursor.isCursorCaptured(), "released")
	Game.platform = saved
end

return tests
