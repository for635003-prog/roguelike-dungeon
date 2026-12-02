-- The input package (issue #27): every scenario of tests/fixtures/input_script.txt is run through
-- the port as tools/oracle/InputOracle.java runs it through the original (compiled from
-- ../spd-reference unchanged, on libGDX's headless backend), and what each listener, area and
-- processor is told must be tests/fixtures/input.txt line for line: dispatch order, the event
-- objects (numbered by first sight, so a reused event is the same number), handled flags, clicks,
-- drag ticks, hovers, wheel turns, keys, emulated clicks, the controller pointer, bindings, key
-- names and keybinds.dat.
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

-- events are named by the order they are first printed
local ids: { [any]: number } = {}
local nextId = 0
local function id(o: any): number
	local i = ids[o]
	if i == nil then
		nextId += 1
		i = nextId
		ids[o] = i
	end
	return i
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

local function ev(e: any): string
	if e == nil then
		return "null"
	end
	return "#"
		.. id(e)
		.. " "
		.. e.type:name()
		.. " p"
		.. e.id
		.. " b"
		.. e.button
		.. " "
		.. p(e.current)
		.. " s"
		.. p(e.start)
		.. (if e.handled then " h" else "")
end

local function sc(e: any): string
	return n(e.amount) .. " at " .. p(e.pos)
end

local function map(m: any): string
	local parts = {}
	for k, v in m do
		table.insert(parts, k .. "=" .. v:name())
	end
	return if #parts == 0 then "-" else table.concat(parts, " ")
end

local function list(l: any): string
	local parts = {}
	for _, i in l do
		table.insert(parts, tostring(i))
	end
	return if #parts == 0 then "-" else table.concat(parts, ",")
end

local function str(v: any): string
	return if v == nil then "null" else tostring(v)
end

-- the text Java's getMessage() gives for an error thrown as Jm.throw(name, message)
local function caught(err: any, name: string): string?
	return string.match(tostring(err), name .. ": (.*)$")
end

local Game = J.Game
local proc: any = nil
local named: { [string]: any } = {}
local cams: { [string]: any } = {}
local hooks: { [string]: { { string } } } = {}
local procs: { any } = {}

local run: (t: { string }) -> ()

-- runs, once, the commands hooked to this callback
local function fire(name: string, hook: string)
	local l = hooks[name .. " " .. hook]
	hooks[name .. " " .. hook] = nil
	if l ~= nil then
		for _, t in l do
			run(t)
		end
	end
end

local HOOKS = {
	onPointerDown = "down",
	onPointerUp = "up",
	onClick = "click",
	onDrag = "drag",
	onHoverStart = "hoverstart",
	onHoverEnd = "hoverend",
}

-- an area that prints its callbacks: the oracle's LogArea and LogScroll, as an anonymous subclass
local function logged(area: any, name: string): any
	for method, hook in HOOKS do
		area[method] = function(_self: any, e: any)
			log(name .. " " .. hook .. " " .. ev(e))
			fire(name, hook)
		end
	end
	area.onScroll = function(_self: any, e: any)
		log(name .. " scroll " .. sc(e))
		fire(name, "scroll")
	end
	return area
end

local function cam(name: string): any
	return if name == "main" then J.Camera.main else cams[name]
end

local function i(s: string): number
	-- one value: assert would also return the message, which put() would take as a long half
	return (assert(tonumber(s), s))
end

local function b(s: string): boolean
	return s == "true"
end

local function join(t: { string }, from: number): string
	return table.concat(t, " ", from)
end

local SUBS = {
	"first_keys",
	"second_keys",
	"third_keys",
	"first_keys_controller",
	"second_keys_controller",
	"third_keys_controller",
}

local function printBindings()
	local KeyBindings = J.KeyBindings
	log("bindings " .. map(KeyBindings.getAllBindings()))
	log("controller " .. map(KeyBindings.getAllControllerBindings()))
end

local function newProcessor(name: string, ret: boolean): any
	local pr = Class.make(J.GdxInput.InputAdapter)
	local function say(s: string): boolean
		log(name .. " " .. s)
		return ret
	end
	function pr.keyDown(_, k)
		return say("keyDown " .. k)
	end
	function pr.keyUp(_, k)
		return say("keyUp " .. k)
	end
	function pr.touchDown(_, x, y, pt, bt)
		return say(`touchDown {x} {y} {pt} {bt}`)
	end
	function pr.touchUp(_, x, y, pt, bt)
		return say(`touchUp {x} {y} {pt} {bt}`)
	end
	function pr.touchCancelled(_, x, y, pt, bt)
		return say(`touchCancelled {x} {y} {pt} {bt}`)
	end
	function pr.touchDragged(_, x, y, pt)
		return say(`touchDragged {x} {y} {pt}`)
	end
	function pr.mouseMoved(_, x, y)
		return say(`mouseMoved {x} {y}`)
	end
	function pr.scrolled(_, ax, ay)
		return say("scrolled " .. n(ax) .. " " .. n(ay))
	end
	return pr
end

run = function(t: { string })
	local c = t[1]
	local PointerEvent, KeyEvent, ScrollEvent = J.PointerEvent, J.KeyEvent, J.ScrollEvent
	local KeyBindings, ControllerHandler, SPDAction = J.KeyBindings, J.ControllerHandler, J.SPDAction
	local Keys = J.GdxInput.Keys
	-- ---- the scene ----
	if c == "scenario" then
		log("== " .. join(t, 2))
		PointerEvent.clearListeners()
		KeyEvent.clearListeners()
		ScrollEvent.clearListeners()
		for _, pr in procs do
			Game.inputHandler:removeInputProcessor(pr)
		end
		table.clear(procs)
		table.clear(named)
		table.clear(hooks)
	elseif c == "screen" then
		Game.width = i(t[2])
		Game.height = i(t[3])
		J.Camera.reset()
		table.clear(cams)
	elseif c == "camera" then
		local cm = Class.make(J.Camera, i(t[3]), i(t[4]), i(t[5]), i(t[6]), i(t[7]))
		J.Camera.add(cm)
		cams[t[2]] = cm
	elseif c == "scrollcam" then
		cam(t[2]).scroll:set(i(t[3]), i(t[4]))
	elseif c == "area" or c == "scrollarea" then
		local cls = if c == "area" then J.PointerArea else J.ScrollArea
		local a = logged(Class.make(cls, i(t[4]), i(t[5]), i(t[6]), i(t[7])), t[2])
		a._camera = cam(t[3])
		named[t[2]] = a
	elseif c == "target" then
		local v = Class.make(J.Visual, i(t[4]), i(t[5]), i(t[6]), i(t[7]))
		v._camera = cam(t[3])
		named[t[2]] = logged(Class.make(J.PointerArea, v), t[2])
	elseif c == "scale" then
		named[t[2]].target.scale:set(i(t[3]), i(t[4]))
	elseif c == "block" then
		named[t[2]].blockLevel = i(t[3])
	elseif c == "active" then
		named[t[2]].active = b(t[3])
	elseif c == "priority" then
		named[t[2]]:givePointerPriority()
	elseif c == "destroy" then
		named[t[2]]:destroy()
	elseif c == "resetarea" then
		named[t[2]]:reset()
	elseif c == "plistener" then
		local name, ret = t[2], b(t[3])
		local l = function(e: any): boolean
			log(name .. " got " .. ev(e))
			fire(name, "got")
			return ret
		end
		PointerEvent.addPointerListener(l)
		named[name] = l
	elseif c == "klistener" then
		local name, ret = t[2], b(t[3])
		local l = function(e: any): boolean
			log(name .. " key " .. e.code .. " " .. tostring(e.pressed))
			fire(name, "key")
			return ret
		end
		KeyEvent.addKeyListener(l)
		named[name] = l
	elseif c == "slistener" then
		local name, ret = t[2], b(t[3])
		local l = function(e: any): boolean
			log(name .. " scroll " .. sc(e))
			fire(name, "scroll")
			return ret
		end
		ScrollEvent.addScrollListener(l)
		named[name] = l
	elseif c == "processor" then
		local pr = newProcessor(t[2], b(t[3]))
		Game.inputHandler:addInputProcessor(pr)
		table.insert(procs, pr)
		named[t[2]] = pr
	elseif c == "unprocessor" then
		Game.inputHandler:removeInputProcessor(named[t[2]])
	elseif c == "on" then
		local key = t[2] .. " " .. t[3]
		hooks[key] = hooks[key] or {}
		table.insert(hooks[key], table.move(t, 4, #t, 1, {}))

	-- ---- the platform: libGDX's input processor chain ----
	elseif c == "down" then
		log("in " .. join(t, 1) .. " -> " .. tostring(proc:touchDown(i(t[2]), i(t[3]), i(t[4]), i(t[5]))))
	elseif c == "up" then
		log("in " .. join(t, 1) .. " -> " .. tostring(proc:touchUp(i(t[2]), i(t[3]), i(t[4]), i(t[5]))))
	elseif c == "cancel" then
		log("in " .. join(t, 1) .. " -> " .. tostring(proc:touchCancelled(i(t[2]), i(t[3]), i(t[4]), i(t[5]))))
	elseif c == "drag" then
		log("in " .. join(t, 1) .. " -> " .. tostring(proc:touchDragged(i(t[2]), i(t[3]), i(t[4]))))
	elseif c == "move" then
		log("in " .. join(t, 1) .. " -> " .. tostring(proc:mouseMoved(i(t[2]), i(t[3]))))
	elseif c == "keydown" then
		log("in " .. join(t, 1) .. " -> " .. tostring(proc:keyDown(i(t[2]))))
	elseif c == "keyup" then
		log("in " .. join(t, 1) .. " -> " .. tostring(proc:keyUp(i(t[2]))))
	elseif c == "scroll" then
		log("in " .. join(t, 1) .. " -> " .. tostring(proc:scrolled(J.Jm.f32(i(t[2])), J.Jm.f32(i(t[3])))))
	elseif c == "frame" then
		log("frame")
		Game.inputHandler:processAllEvents()

	-- ---- bindings and the controller pointer ----
	elseif c == "bindings" then
		if t[2] == "defaults" then
			KeyBindings.setAllBindings(SPDAction.getDefaults())
			KeyBindings.setAllControllerBindings(SPDAction.getControllerDefaults())
		else
			KeyBindings.setAllBindings(Class.make(J.LinkedHashMap))
			KeyBindings.setAllControllerBindings(Class.make(J.LinkedHashMap))
		end
	elseif c == "bindingkey" then
		KeyBindings.bindingKey = b(t[2])
	elseif c == "controllertype" then
		ControllerHandler.lastUsedType = ControllerHandler.ControllerType.valueOf(t[2])
	elseif c == "ctrlpointer" then
		ControllerHandler.setControllerPointer(b(t[2]))
		log(
			"ctrlpointer "
				.. tostring(ControllerHandler.controllerPointerActive())
				.. " "
				.. tostring(ControllerHandler.controllerActive)
		)
	elseif c == "ctrlupdate" then
		ControllerHandler.updateControllerPointer(Class.make(J.PointF, i(t[2]), i(t[3])), b(t[4]))
	elseif c == "ctrlpos" then
		log("ctrlpos " .. p(ControllerHandler.getControllerPointerPos()))
	elseif c == "hover" then
		log("hover " .. p(PointerEvent.currentHoverPos()))

	-- ---- queries ----
	elseif c == "keystr" then
		for k = -1, 256 do
			local ok, s = pcall(Keys.toString, k)
			if ok then
				log("keystr " .. k .. " " .. str(s) .. (if s == nil then "" else " " .. Keys.valueOf(s)))
			else
				log("keystr " .. k .. " IllegalArgumentException " .. str(caught(s, "IllegalArgumentException")))
			end
		end
		log("keyvalue " .. Keys.valueOf("nothing"))
	elseif c == "keyname" then
		for k = 2, #t do
			local ok, s = pcall(KeyBindings.getKeyName, i(t[k]))
			if ok then
				log("keyname " .. t[k] .. " " .. str(s))
			else
				log("keyname " .. t[k] .. " IllegalArgumentException " .. str(caught(s, "IllegalArgumentException")))
			end
		end
	elseif c == "isbound" then
		for k = 2, #t do
			log("isbound " .. t[k] .. " " .. tostring(KeyBindings.isKeyBound(i(t[k]))))
		end
	elseif c == "action" then
		for k = 2, #t do
			log("action " .. t[k] .. " " .. KeyBindings.getActionForKey(Class.make(KeyEvent, i(t[k]), true)):name())
		end
	elseif c == "iskbd" then
		for k = 2, #t do
			local code = i(t[k])
			log(
				"iskbd "
					.. t[k]
					.. " "
					.. tostring(KeyEvent.isKeyboardKey(code))
					.. " "
					.. tostring(ControllerHandler.icControllerKey(code))
			)
		end
	elseif c == "actions" then
		local GameAction = J.GameAction
		for _, a in GameAction.allActions() do
			log("gameaction " .. a:code() .. " " .. a:name())
		end
		log("total " .. GameAction.totalActions())
	elseif c == "defaults" then
		log("defaults " .. map(SPDAction.getDefaults()))
		log("controllerdefaults " .. map(SPDAction.getControllerDefaults()))
	elseif c == "getbindings" then
		printBindings()
	elseif c == "keysfor" then
		for _, a in J.GameAction.allActions() do
			log(
				"keysfor "
					.. a:name()
					.. " "
					.. list(KeyBindings.getKeyboardKeysForAction(a))
					.. " "
					.. list(KeyBindings.getControllerKeysForAction(a))
					.. " "
					.. KeyBindings.getFirstKeyForAction(a, false)
					.. " "
					.. KeyBindings.getFirstKeyForAction(a, true)
			)
		end

	-- ---- keybinds.dat ----
	elseif c == "keyfile" or c == "keyfile-partial" then
		local FileUtils, Bundle = J.FileUtils, J.Bundle
		if t[2] == "none" then
			FileUtils.deleteFile("keybinds.dat")
			return
		end
		local order: { string } = {}
		local subs: { [string]: any } = {}
		if c == "keyfile" then
			for _, s in SUBS do
				table.insert(order, s)
				subs[s] = Class.make(Bundle)
			end
		end
		for k = 2, #t do
			local sub, action, code = string.match(t[k], "^([%w_]+)%.([%w_]+)=(%-?%d+)$")
			assert(sub, t[k])
			if subs[sub :: string] == nil then
				table.insert(order, sub :: string)
				subs[sub :: string] = Class.make(Bundle)
			end
			subs[sub :: string]:put(action, i(code :: string))
		end
		local bundle = Class.make(Bundle)
		for _, s in order do
			bundle:put(s, subs[s])
		end
		FileUtils.bundleToFile("keybinds.dat", bundle)
	elseif c == "load" then
		KeyBindings.setAllBindings(Class.make(J.LinkedHashMap))
		KeyBindings.setAllControllerBindings(Class.make(J.LinkedHashMap))
		SPDAction.loadBindings()
		printBindings()
	elseif c == "loadkeep" then
		SPDAction.loadBindings()
		printBindings()
	elseif c == "save" then
		SPDAction.saveBindings()
		local bundle = J.FileUtils.bundleFromFile("keybinds.dat")
		for _, s in SUBS do
			local sub = bundle:getBundle(s)
			local keys = sub:getKeys():toList()
			table.sort(keys)
			local line = "saved " .. s
			for _, k in keys do
				line ..= " " .. k .. "=" .. sub:getInt(k)
			end
			if #keys == 0 then
				line ..= " -"
			end
			log(line)
		end
	else
		error("unknown command " .. c)
	end
end

local function lines(text: string): { string }
	local l = {}
	for line in string.gmatch(text, "[^\r\n]+") do
		table.insert(l, line)
	end
	return l
end

-- Runs the script as InputOracle.main does and returns what it printed.
local function runScript(): { string }
	table.clear(out)
	-- the platform: a keyboard that logs being hidden, and Gdx.input keeping the processor chain
	Game.platform = {
		setOnscreenKeyboardVisible = function(_self: any, value: boolean, multiline: boolean)
			log("kbd " .. tostring(value) .. " " .. tostring(multiline))
		end,
	}
	J.FileUtils.setDefaultFileProperties(J.FileUtils.MemoryStore.new(), "")
	local input = {
		setInputProcessor = function(_self: any, processor: any)
			proc = processor
		end,
		setCatchKey = function(_self: any, keycode: number, catchKey: boolean)
			log("catch " .. keycode .. " " .. tostring(catchKey))
		end,
	}
	Game.inputHandler = Class.make(J.InputHandler, input)
	-- the game's actions exist from here on
	J.SPDAction.getDefaults()

	for _, line in lines(fs.readFile("tests/fixtures/input_script.txt")) do
		line = string.match(line, "^%s*(.-)%s*$") :: string
		if line == "" or string.sub(line, 1, 1) == "#" then
			continue
		end
		local t = {}
		for word in string.gmatch(line, "%S+") do
			table.insert(t, word)
		end
		run(t)
	end
	Game.inputHandler = nil
	Game.platform = nil
	return out
end

-- run once, by the first spec that needs it, so an error fails a spec rather than the loader
local ran: { string }? = nil
local function result(): { string }
	if ran == nil then
		ran = table.clone(runScript())
	end
	return ran :: { string }
end

return {
	["the input scenarios give the original's events, callbacks and bindings line for line"] = function()
		local got = result()
		local want = lines(fs.readFile("tests/fixtures/input.txt"))
		check(#want > 1000, "the fixture has " .. #want .. " lines")
		local bad = {}
		local scenario = "start"
		for k = 1, math.max(#want, #got) do
			if want[k] and string.sub(want[k], 1, 3) == "== " then
				scenario = want[k]
			end
			if got[k] ~= want[k] then
				table.insert(bad, `\n  line {k} ({scenario})\n   got  {got[k]}\n   want {want[k]}`)
			end
		end
		if #bad > 0 then
			error(`{#bad} of {#want} lines differ from Java:` .. table.concat(bad, "", 1, math.min(#bad, 4)))
		end
	end,
	["every scenario of the script is in the fixture"] = function()
		local scenarios = 0
		for _, line in result() do
			if string.sub(line, 1, 3) == "== " then
				scenarios += 1
			end
		end
		check(scenarios == 33, "scenarios: " .. scenarios)
	end,
}
