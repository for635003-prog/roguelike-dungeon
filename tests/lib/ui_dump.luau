-- The tree dump, inputs and line comparison of tools/oracle/UiCoreOracle.java, for specs that compare
-- interface classes with the original (windows_a.spec): the same lines as UiCoreOracle.dump ("T"
-- then one line per gizmo, depth first in member order: the nearest named class, a Component's
-- x y width height or a Visual's x y width() height() and colour terms, visible and active, an
-- Image's frame, a Window's size and camera, and a text after " | "), the same taps and key
-- presses, and a comparison word by word with numbers within 1e-3.
local UiDump = {}

-- A dumper over J that appends its lines to `out`.
function UiDump.new(J: any, out: { string }): any
	local Class = J.Class
	local self = {}

	local function p(s: string)
		table.insert(out, s)
	end
	self.p = p

	local function f(v: number): string
		return string.format("%.9g", v)
	end
	self.f = f

	local function flag(b: any): string
		return if b then "1" else "0"
	end

	local dumpTree
	dumpTree = function(g: any, depth: number)
		local parts = { string.rep(".", depth) .. Class.of(g).__name }
		if Class.isA(g, J.Component) then
			table.insert(parts, "C " .. f(g:left()) .. " " .. f(g:top()) .. " " .. f(g:width()) .. " " .. f(g:height()))
		elseif Class.isA(g, J.Visual) then
			table.insert(parts, "V " .. f(g.x) .. " " .. f(g.y) .. " " .. f(g:width()) .. " " .. f(g:height()))
			table.insert(
				parts,
				table.concat({ f(g.rm), f(g.gm), f(g.bm), f(g.am), f(g.ra), f(g.ga), f(g.ba), f(g.aa) }, " ")
			)
		else
			table.insert(parts, "G")
		end
		table.insert(parts, flag(g.visible) .. flag(g.active))
		if
			Class.isA(g, J.Image)
			and not Class.isA(g, J.RenderedText)
			and not Class.isA(g, J.ColorBlock)
			and g._frame ~= nil
		then
			local fr = g._frame
			table.insert(parts, "F " .. f(fr.left) .. " " .. f(fr.top) .. " " .. f(fr.right) .. " " .. f(fr.bottom))
		end
		if Class.isA(g, J.Window) then
			local cam = g:camera()
			table.insert(
				parts,
				table.concat({
					"W",
					tostring(g.width),
					tostring(g.height),
					f(cam.x),
					f(cam.y),
					tostring(cam.width),
					tostring(cam.height),
					f(cam:zoom()),
					f(cam.scroll.x),
					f(cam.scroll.y),
				}, " ")
			)
		end
		local line = table.concat(parts, " ")
		if Class.isA(g, J.RenderedText) or Class.isA(g, J.BitmapText) then
			local text = g:text()
			-- Java prints a null text as "null"
			line ..= " | " .. (if text == nil then "null" else text)
		end
		p(line)
		if Class.isA(g, J.Group) and g.members ~= nil then
			for i = 1, g.length do
				local m = g.members._a[i]
				if m ~= nil then
					dumpTree(m, depth + 1)
				end
			end
		end
	end

	function self.dump(label: string, g: any)
		p("T " .. label)
		dumpTree(g, 0)
	end

	-- the members of a group in order (Java's ArrayList, nulls included as holes)
	function self.members(g: any): { any }
		local list = {}
		for i = 1, g.length do
			list[i] = g.members._a[i]
		end
		return list
	end

	function self.tap(cam: any, x: number, y: number)
		local PointerEvent = J.PointerEvent
		local s = cam:cameraToScreen(x, y)
		PointerEvent.addPointerEvent(Class.make(PointerEvent, s.x, s.y, 0, PointerEvent.Type.DOWN, PointerEvent.LEFT))
		PointerEvent.processPointerEvents()
		PointerEvent.addPointerEvent(Class.make(PointerEvent, s.x, s.y, 0, PointerEvent.Type.UP, PointerEvent.LEFT))
		PointerEvent.processPointerEvents()
	end

	function self.tapCenter(c: any)
		self.tap(c:camera(), c:centerX(), c:centerY())
	end

	function self.key(code: number)
		local KeyEvent = J.KeyEvent
		KeyEvent.addKeyEvent(Class.make(KeyEvent, code, true))
		KeyEvent.processKeyEvents()
		KeyEvent.addKeyEvent(Class.make(KeyEvent, code, false))
		KeyEvent.processKeyEvents()
	end

	function self.clear()
		J.PointerEvent.clearListeners()
		J.KeyEvent.clearListeners()
	end

	return self
end

local function words(s: string): { string }
	local out = {}
	for w in string.gmatch(s, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- Whether two lines are the same: the text after " | " exactly, the rest word by word with numbers
-- within 1e-3.
function UiDump.sameLine(want: string, have: string): boolean
	local wHead, wText = string.match(want, "^(.-) | (.*)$")
	local hHead, hText = string.match(have, "^(.-) | (.*)$")
	if wHead ~= nil or hHead ~= nil then
		if wText ~= hText then
			return false
		end
		want, have = wHead or want, hHead or have
	end
	local a, b = words(want), words(have)
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		local x, y = tonumber(a[i]), tonumber(b[i])
		if x ~= nil and y ~= nil then
			if math.abs(x - y) > 1e-3 then
				return false
			end
		elseif a[i] ~= b[i] then
			return false
		end
	end
	return true
end

-- Compares every line, erroring with the first few that differ.
function UiDump.compare(fixture: { string }, got: { string }, level: number?)
	local bad = {}
	for i = 1, math.max(#fixture, #got) do
		local want, have = fixture[i], got[i]
		if want == nil or have == nil or not UiDump.sameLine(want, have) then
			table.insert(bad, `line {i}:\n  want {want}\n  got  {have}`)
			if #bad >= 6 then
				break
			end
		end
	end
	if #bad > 0 then
		error(table.concat(bad, "\n"), (level or 1) + 1)
	end
end

-- The lines without the trees of classes the port does not have yet (`names` whose J.has is false):
-- a line naming one and the deeper lines under it are left out (IconTitle's HealthBar, the HUD
-- package's, is made only once it is ported).
function UiDump.without(J: any, lines: { string }, names: { string }): { string }
	local skip: { [string]: boolean } = {}
	for _, n in names do
		if not J.has(n) then
			skip[n] = true
		end
	end
	local out = {}
	local skipDepth: number? = nil
	for _, line in lines do
		local dots, name = string.match(line, "^(%.*)(%S+)")
		local depth = if dots then #dots else 0
		if skipDepth ~= nil and string.sub(line, 1, 1) == "." and depth > skipDepth then
			continue
		end
		skipDepth = nil
		if name ~= nil and skip[name] then
			skipDepth = depth
			continue
		end
		table.insert(out, line)
	end
	return out
end

-- The lines of a fixture file's text.
function UiDump.lines(text: string): { string }
	local lines = {}
	for line in string.gmatch(text, "[^\r\n]+") do
		table.insert(lines, line)
	end
	return lines
end

return UiDump
