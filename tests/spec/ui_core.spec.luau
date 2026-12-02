-- The interface core (issue #97) against the original: every line of tests/fixtures/ui_core.txt,
-- printed by tools/oracle/UiCoreOracle.java and UiCoreCases.java from the original's classes run
-- headless (text measured by its own FreeType), is rebuilt here by the same calls on the port, in
-- the same order, and compared word by word (numbers within 1e-3). Under six screens (360x640,
-- 640x360, 1280x720, 1920x1080 with the mobile and the full interface, 1080x2400 at density 3):
-- PixelScene's zoom and cameras; RenderedTextBlock wrapping, highlighting, newlines, alignment and
-- colours; RedButton, StyledButton, IconButton, CheckBox, OptionSlider, ExitButton, Tag, Toast,
-- Archs, BusyIndicator, Tooltip; every Icons frame; IconTitle, WndMessage and WndOptions (with
-- the hooks an anonymous subclass overrides) and ScrollPane; ItemSlot and InventorySlot over real
-- items; ActionIndicator with an action; and what inputs do: a WndOptions button selecting and
-- hiding the window, a disabled one, a tap outside and the back key, a checkbox toggling, a slider
-- dragged to a value, a toast closed by its button and by the back key. Then a text block given
-- an array of tokens, slots made over a null item, windows saved and restored on a resize (only a
-- window with a public zero-arg constructor comes back), and the shared components of
-- UiSharedCases.java: ItemButton (and its click), BuffIcon, ScrollingListPane, ItemJournalButton,
-- TalentButton and TalentsPane (INFO, UPGRADE with stars and a talent upgraded, an explicit list).
--
-- Each tree line is the nearest named class, its geometry (a Component's x y width height, a
-- Visual's x y width() height() and colour terms), visible and active, an Image's frame, a
-- Window's size and camera, and a text after " | ".
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local fixture: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/ui_core.txt"), "[^\r\n]+") do
	table.insert(fixture, line)
end

local got: { string } = {}
local function p(s: string)
	table.insert(got, s)
end

local function f(v: number): string
	return string.format("%.9g", v)
end

local function flag(b: any): string
	return if b then "1" else "0"
end

-- ---------------- the tree dump (UiCoreOracle.dump) ----------------

local dumpTree

local function dump(label: string, g: any)
	p("T " .. label)
	dumpTree(g, 0)
end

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

-- ---------------- input (UiCoreOracle.tap, key) ----------------

local function tap(cam: any, x: number, y: number)
	local PointerEvent = J.PointerEvent
	local s = cam:cameraToScreen(x, y)
	PointerEvent.addPointerEvent(Class.make(PointerEvent, s.x, s.y, 0, PointerEvent.Type.DOWN, PointerEvent.LEFT))
	PointerEvent.processPointerEvents()
	PointerEvent.addPointerEvent(Class.make(PointerEvent, s.x, s.y, 0, PointerEvent.Type.UP, PointerEvent.LEFT))
	PointerEvent.processPointerEvents()
end

local function tapCenter(c: any)
	tap(c:camera(), c:centerX(), c:centerY())
end

local function key(code: number)
	local KeyEvent = J.KeyEvent
	KeyEvent.addKeyEvent(Class.make(KeyEvent, code, true))
	KeyEvent.processKeyEvents()
	KeyEvent.addKeyEvent(Class.make(KeyEvent, code, false))
	KeyEvent.processKeyEvents()
end

local function clearListeners()
	J.PointerEvent.clearListeners()
	J.KeyEvent.clearListeners()
end

-- ---------------- comparison ----------------

local function words(s: string): { string }
	local out = {}
	for w in string.gmatch(s, "%S+") do
		table.insert(out, w)
	end
	return out
end

local function sameLine(want: string, have: string): boolean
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

-- IconTitle's HealthBar is the HUD package's: while it is not ported the port's titles have no bar
-- (see IconTitle.luau), so the bar's lines (and its children's) are left out of the fixture
local function withoutUnported(lines: { string }): { string }
	if J.has("HealthBar") then
		return lines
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
		if name == "HealthBar" then
			skipDepth = depth
			continue
		end
		table.insert(out, line)
	end
	return out
end

local function compareAll()
	fixture = withoutUnported(fixture)
	local bad = {}
	for i = 1, math.max(#fixture, #got) do
		local want, have = fixture[i], got[i]
		if want == nil or have == nil or not sameLine(want, have) then
			table.insert(bad, `line {i}:\n  want {want}\n  got  {have}`)
			if #bad >= 6 then
				break
			end
		end
	end
	if #bad > 0 then
		error(table.concat(bad, "\n"), 2)
	end
end

-- ---------------- the cases (UiCoreCases) ----------------

local SCREENS = {
	{ 360, 640, 1, 0 },
	{ 640, 360, 1, 0 },
	{ 1280, 720, 1, 0 },
	{ 1920, 1080, 1, 0 },
	{ 1920, 1080, 1, 2 },
	{ 1080, 2400, 3, 0 },
}

local WRAP = "The quick brown fox jumps over the lazy dog. _Highlighted words_ and "
	.. "**bold ones** (in parentheses) end here."

local function block(text: string, size: number, maxWidth: number): any
	local b = J.PixelScene.renderTextBlock(size)
	b:text(text, maxWidth)
	return b
end

local function texts()
	local PixelScene, RenderedTextBlock, Messages = J.PixelScene, J.RenderedTextBlock, J.Messages
	local b = PixelScene.renderTextBlock("Hello, world!", 9)
	b:setPos(J.Jm.f32(3.3), J.Jm.f32(5.7))
	dump("rtb plain", b)

	b = block(WRAP, 6, 60)
	dump("rtb wrap", b)
	p("N " .. b.nLines .. " " .. b:maxWidth())

	b = PixelScene.renderTextBlock("Line one\nLine two is longer\n\nLast (end)", 7)
	b:setPos(1, 1)
	dump("rtb newline", b)

	b = block(WRAP, 7, 80)
	b:align(RenderedTextBlock.CENTER_ALIGN)
	dump("rtb center", b)

	b = block(WRAP, 8, 90)
	b:align(RenderedTextBlock.RIGHT_ALIGN)
	b:setPos(2, 3)
	dump("rtb right", b)

	b = block("Keep _these_ marks", 6, 100)
	b:hardlight(0x44FF44)
	b:setHightlighting(false)
	dump("rtb nohighlight", b)

	b = block(Messages.get(J.Dagger, "desc"), 6, 110)
	b:maxWidth(70)
	dump("rtb maxwidth", b)
	p("N " .. b.nLines .. " " .. b:maxWidth())

	b = PixelScene.renderTextBlock("Colours", 12)
	b:setHightlighting(true, 0x3399FF)
	b:invert()
	b:alpha(0.5)
	dump("rtb invert", b)
end

local function buttons()
	local Icons, Chrome, Game = J.Icons, J.Chrome, J.Game
	local r = Class.make(J.RedButton, "Continue")
	r:setRect(1, 2, 60, 18)
	dump("red", r)
	p("Q " .. f(r:reqWidth()) .. " " .. f(r:reqHeight()))

	r = Class.make(J.RedButton, "A long label that has to wrap inside", 6)
	r.multiline = true
	r:setRect(0, 0, 50, 30)
	dump("red multiline", r)

	r = Class.make(J.RedButton, "Info")
	r:icon(Icons.get(Icons.INFO))
	r:setRect(0, 0, 70, 20)
	dump("red icon", r)
	p("Q " .. f(r:reqWidth()) .. " " .. f(r:reqHeight()))

	r = Class.make(J.RedButton, "Left")
	r.leftJustify = true
	r:icon(Icons.get(Icons.TARGET))
	r:setRect(0, 0, 80, 16)
	r:enable(false)
	dump("red left", r)

	local st = Class.make(J.StyledButton, Chrome.Type.GREY_BUTTON_TR, "Grey", 8)
	st:setRect(4, 4, 40, 14)
	st:textColor(0xFFFF44)
	st:alpha(0.7)
	dump("styled", st)

	local ib = Class.make(J.IconButton, Icons.get(Icons.CLOSE))
	ib:setRect(5, 5, 20, 20)
	ib:enable(false)
	dump("iconbutton", ib)

	local cb = Class.make(J.CheckBox, "Show the turn counter on screen")
	cb:setRect(0, 0, 100, 18)
	cb:checked(true)
	dump("checkbox", cb)

	local os = Class.make(J.OptionSlider, "Music Volume", "0", "10", 0, 10)
	os:setRect(0, 0, 120, 25)
	os:setSelectedValue(7)
	dump("slider", os)

	os = Class.make(J.OptionSlider, "A slider title far too long for it", "min", "max", 1, 4)
	os:setRect(3, 3, 80, 25)
	os:enable(false)
	dump("slider narrow", os)

	local eb = Class.make(J.ExitButton)
	eb:setPos(10, 0)
	dump("exit", eb)

	local tag = Class.make(J.Tag, 0xCC4444)
	tag:setRect(0, 0, 24, 24)
	tag:flash()
	Game.elapsed = J.Jm.f32(0.1)
	tag:update()
	dump("tag", tag)
	tag:flip(true)
	tag:setColor(0x185898)
	dump("tag flipped", tag)

	local t = Class.make(J.Toast, "Choose a cell to throw at")
	t:setPos(0, 0)
	dump("toast", t)

	local a = Class.make(J.Archs)
	a:setSize(160, 90)
	dump("archs", a)

	dump("busy", Class.make(J.BusyIndicator))

	local host = Class.make(J.RedButton, "Host")
	host:setRect(10, 30, 40, 16)
	local tip = Class.make(J.Tooltip, host, "Tooltip _text_ for a button, long enough to wrap", 80)
	dump("tooltip", tip)
end

local function icons()
	local Icons = J.Icons
	for _, i in Icons.values() do
		local im = Icons.get(i)
		local fr = im._frame
		p(table.concat({
			"I",
			i:name(),
			f(fr.left),
			f(fr.top),
			f(fr.right),
			f(fr.bottom),
			f(im:width()),
			f(im:height()),
			f(im.scale.x),
		}, " "))
	end
end

local function windows()
	local Icons, Messages, PixelScene = J.Icons, J.Messages, J.PixelScene
	local it = Class.make(J.IconTitle, Icons.get(Icons.WARNING), "A window title long enough to wrap twice")
	it:setRect(0, 0, 100, 0)
	dump("icontitle", it)
	p("Q " .. f(it:reqWidth()))

	it = Class.make(J.IconTitle, Class.make(J.Dagger))
	it:setRect(0, 0, 120, 0)
	dump("icontitle item", it)

	local desc = Messages.get(J.Dagger, "desc")
	dump("wndmessage", Class.make(J.WndMessage, desc))
	dump(
		"wndmessage long",
		Class.make(J.WndMessage, WRAP .. "\n\n" .. WRAP .. " " .. WRAP .. "\n" .. WRAP .. " " .. WRAP)
	)
	local WndOptions = J.WndOptions
	dump("wndoptions", Class.make(WndOptions, "Title", "A message for the options window.", "Yes", "No", "Cancel"))
	dump("wndoptions notitle", Class.make(WndOptions, nil, "Only a message.", "One"))
	dump(
		"wndoptions icon",
		Class.make(WndOptions, Icons.get(Icons.WARNING), "Warning title", desc, "Accept the warning", "Decline")
	)
	dump(
		"wndoptions hooks",
		Class.makeWith(WndOptions, {
			hasInfo = function(_self: any, index: number): boolean
				return index ~= 1
			end,
			hasIcon = function(_self: any, index: number): boolean
				return index == 1
			end,
			getIcon = function(_self: any, _index: number): any
				return Icons.get(Icons.TALENT)
			end,
			enabled = function(_self: any, index: number): boolean
				return index ~= 2
			end,
		}, "Hooks", "Info, icons and disabled options.", "First option", "Second option with a longer label", "Third")
	)

	local content = Class.make(J.Component)
	content:setSize(100, 300)
	local sp = Class.make(J.ScrollPane, content)
	sp._camera = PixelScene.uiCamera
	sp:setRect(5, 10, 100, 50)
	dump("scrollpane", sp)
	local cc = content._camera
	p(table.concat({ "S", cc.x, cc.y, cc.width, cc.height, f(cc:zoom()), f(cc.scroll.x), f(cc.scroll.y) }, " "))
	sp:scrollTo(0, 120)
	p("S " .. f(cc.scroll.x) .. " " .. f(cc.scroll.y) .. " " .. f(sp.thumb.y))
	sp:scrollTo(0, 400)
	p("S " .. f(cc.scroll.x) .. " " .. f(cc.scroll.y) .. " " .. f(sp.thumb.y))
end

local function slots()
	local Dungeon, ItemSlot, InventorySlot = J.Dungeon, J.ItemSlot, J.InventorySlot
	Dungeon.hero = nil
	local slot = Class.make(ItemSlot)
	slot:setRect(0, 0, 20, 20)
	dump("slot empty", slot)

	slot = Class.make(ItemSlot, Class.make(J.Dagger))
	slot:setRect(0, 0, 28, 28)
	dump("slot dagger", slot)

	local known = Class.make(J.Dagger):identify():upgrade(2)
	slot = Class.make(ItemSlot, known)
	slot:setRect(2, 2, 24, 24)
	dump("slot dagger+2", slot)
	slot:setMargins(2, 3, 2, 1)
	dump("slot margins", slot)

	local armor = Class.make(J.LeatherArmor):identify():degrade()
	slot = Class.make(ItemSlot, armor)
	slot:setRect(0, 0, 18, 18)
	dump("slot armor-1", slot)

	slot = Class.make(ItemSlot, Class.make(J.Gold, 57))
	slot:setRect(0, 0, 28, 28)
	dump("slot gold", slot)

	slot = Class.make(ItemSlot, Class.make(J.ThrowingStone):quantity(3))
	slot:setRect(0, 0, 28, 28)
	dump("slot stones", slot)

	slot = Class.make(ItemSlot, ItemSlot.CHEST)
	slot:setRect(0, 0, 28, 28)
	dump("slot chest", slot)
	slot:clear()
	dump("slot cleared", slot)

	local hero = Class.make(J.Hero)
	Dungeon.hero = hero
	local wep = Class.make(J.Dagger)
	hero.belongings._weapon = wep
	local is = Class.make(InventorySlot, wep)
	is:setRect(0, 0, 28, 28)
	dump("invslot equipped", is)

	local cursed = Class.make(J.LeatherArmor)
	cursed.cursed = true
	cursed.cursedKnown = true
	is = Class.make(InventorySlot, cursed)
	is:setRect(0, 0, 28, 28)
	dump("invslot cursed", is)

	is = Class.make(InventorySlot, Class.make(J.LeatherArmor))
	is:setRect(0, 0, 28, 28)
	is:alpha(0.5)
	dump("invslot unknown", is)

	is = Class.make(InventorySlot, Class.make(J.Gold, 3))
	is:setRect(0, 0, 28, 28)
	dump("invslot gold", is)

	local ActionIndicator, PixelScene = J.ActionIndicator, J.PixelScene
	hero._ready = true
	ActionIndicator.action = nil
	local ai = Class.make(ActionIndicator)
	ai._camera = PixelScene.uiCamera
	ai:setPos(30, 40)
	local Action = Class.new("UiCoreSpec$Action")
	Class.implements(Action, ActionIndicator.Action)
	function Action:actionName(): string
		return "Combo"
	end
	function Action:actionIcon(): number
		return J.HeroIcon.COMBO
	end
	function Action:secondaryVisual(): any
		local txt = Class.make(J.BitmapText, PixelScene.pixelFont)
		txt:text("x3")
		txt:measure()
		return txt
	end
	function Action:indicatorColor(): number
		return 0xAA3311
	end
	function Action:doAction()
		p("E action doAction")
	end
	ActionIndicator.setAction(Class.make(Action))
	Class.forget(Action)
	J.Game.elapsed = 0
	ai:update()
	dump("actionindicator", ai)
	ai:flip(true)
	dump("actionindicator flipped", ai)
	clearListeners()
	ai:destroy()
	ActionIndicator.action = nil
end

local choiceMethods = {
	enabled = function(_self: any, index: number): boolean
		return index ~= 2
	end,
	onSelect = function(_self: any, index: number)
		p("E select " .. index)
	end,
}
local function choice(): any
	return Class.makeWith(J.WndOptions, choiceMethods, "Choose", "Pick one of these.", "Alpha", "Beta", "Gamma (off)")
end

local function hidden(what: string, w: any)
	p("E " .. what .. " hidden " .. tostring(w.members == nil))
end

local function events()
	local PixelScene, GdxInput = J.PixelScene, J.GdxInput
	clearListeners()
	local w = choice()
	local b1 = w.members:get(6)
	tap(w:camera(), b1:centerX(), b1:centerY())
	hidden("tap beta", w)

	clearListeners()
	w = choice()
	local b2 = w.members:get(7)
	tap(w:camera(), b2:centerX(), b2:centerY())
	hidden("tap disabled", w)
	tap(PixelScene.uiCamera, 2, 2)
	hidden("tap outside, no parent", w)
	-- the blocker hides only a window that is in a group (a scene)
	Class.make(J.Group):add(w)
	tap(PixelScene.uiCamera, 2, 2)
	hidden("tap outside", w)

	clearListeners()
	w = choice()
	key(GdxInput.Keys.ESCAPE)
	hidden("escape", w)

	clearListeners()
	local cb = Class.make(J.CheckBox, "Toggle")
	cb._camera = PixelScene.uiCamera
	cb:setRect(10, 10, 60, 18)
	tapCenter(cb)
	p("E checkbox " .. tostring(cb:checked()))
	tapCenter(cb)
	p("E checkbox " .. tostring(cb:checked()))

	clearListeners()
	local os = Class.makeWith(J.OptionSlider, {
		onChange = function(self: any)
			p("E slider " .. self:getSelectedValue())
		end,
	}, "Slide", "lo", "hi", 0, 8)
	os._camera = PixelScene.uiCamera
	os:setRect(10, 10, 100, 25)
	os:setSelectedValue(1)
	tap(os:camera(), 10 + 2 + J.Jm.f32(63.3), 30)
	tap(os:camera(), 10 + 2 + J.Jm.f32(7.1), 30)

	clearListeners()
	local t = Class.makeWith(J.Toast, {
		onClose = function()
			p("E toast close")
		end,
	}, "Closable")
	t._camera = PixelScene.uiCamera
	t:setPos(20, 20)
	tapCenter(t.close)
	key(GdxInput.Keys.ESCAPE)
	clearListeners()
end

-- review cases: tokens given an array, slots made over a null item, windows saved and restored
local function extras()
	local PixelScene = J.PixelScene
	-- WndSettings' language credits pass a String[] to the varargs
	local b = PixelScene.renderTextBlock(7)
	b:tokens(J.JArray.of("Alice", "\n", "Bob"))
	b:setPos(2, 2)
	dump("rtb tokens", b)

	-- WndBag's empty cells: new InventorySlot(null) runs item(null)
	J.Dungeon.hero = nil
	local slot = Class.make(J.ItemSlot, nil)
	slot:setRect(0, 0, 20, 20)
	dump("slot null", slot)
	local is = Class.make(J.InventorySlot, nil)
	is:setRect(0, 0, 28, 28)
	dump("invslot null", is)

	-- only windows with a public zero-arg constructor come back after a resize
	clearListeners()
	local scene = Class.make(PixelScene)
	scene:add(Class.make(J.WndMessage, "Some message text"))
	scene:add(Class.make(J.WndOptions, "Title", "Message", "a", "b"))
	scene:add(Class.makeWith(J.WndOptions, {
		onSelect = function(_self: any, _index: number) end,
	}, "Anon", "Message", "a"))
	scene:add(Class.make(J.Window))
	scene:add(Class.makeWith(J.Window, {
		onBackPressed = function(_self: any) end,
	}))
	scene:saveWindows()
	local nextScene = Class.make(PixelScene)
	nextScene:restoreWindows()
	local n = 0
	for i = 1, nextScene.length do
		local g = nextScene.members._a[i]
		if Class.isA(g, J.Window) then
			n += 1
			dump("restored", g)
		end
	end
	p("R " .. n)
	clearListeners()
end

-- the shared ui/ components (UiSharedCases)
local function shared()
	local PixelScene, Icons, Dungeon = J.PixelScene, J.Icons, J.Dungeon
	clearListeners()
	Dungeon.hero = nil

	-- ItemButton: margins 2 from 24 up, 1 below; its slot's click reaches the button
	local ib = Class.make(J.ItemButton)
	function ib.onClick(b: any)
		p("E itembutton click " .. tostring(b:item() ~= nil))
	end
	ib._camera = PixelScene.uiCamera
	ib:item(Class.make(J.Dagger))
	ib:setRect(4, 6, 30, 26)
	dump("itembutton", ib)
	tapCenter(ib)
	ib:setRect(0, 0, 20, 20)
	dump("itembutton small", ib)
	ib:clear()
	dump("itembutton cleared", ib)
	J.PointerEvent.clearListeners()

	-- BuffIcon from an icon number, small and large, and from a buff that tints it
	-- (BuffIndicator is the HUD package's: its MIND_VISION 0 and FIRE 2 are written out, and
	-- Adrenaline's icon(), BuffIndicator.UPGRADE, is given as 50 while its stand-in has no number)
	dump("bufficon small", Class.make(J.BuffIcon, 0, false))
	dump("bufficon large", Class.make(J.BuffIcon, 2, true))
	local adrenaline = Class.make(J.Adrenaline)
	if J.isStandIn(J.opt("BuffIndicator")) then
		function adrenaline.icon(_buff: any): number
			return 50
		end
	end
	dump("bufficon buff", Class.make(J.BuffIcon, adrenaline, true))

	-- ScrollingListPane: a title, items with and without an icon, and a click passed on
	local ScrollingListPane = J.ScrollingListPane
	local list = Class.make(ScrollingListPane)
	list._camera = PixelScene.uiCamera
	list:setRect(0, 0, 100, 60)
	list:addTitle("A list title")
	list:addItem(Icons.get(Icons.INFO), "3", "An item whose label is long enough to wrap")
	list:addItem(nil, nil, "No icon here")
	local item = Class.make(ScrollingListPane.ListItem, Icons.get(Icons.TALENT), "Two arguments")
	function item.onClick(_item: any, x: number, y: number): boolean
		p("E listitem click " .. f(x) .. " " .. f(y))
		return true
	end
	list:addItem(item)
	dump("scrollinglist", list)
	list:onClick(5, 50)
	list:clear()
	dump("scrollinglist cleared", list)
	list:destroy()

	-- ItemJournalButton: the IconButton with the journal icon (a click opens windows, which the
	-- original needs a GameScene for headless, so the oracle does not click it)
	local jb = Class.make(J.ItemJournalButton, Class.make(J.Dagger), nil)
	jb:setRect(2, 2, 16, 16)
	dump("journalbutton", jb)

	-- a warrior's talents
	local Talent, TalentButton, TalentsPane = J.Talent, J.TalentButton, J.TalentsPane
	local hero = Class.make(J.Hero)
	hero.heroClass = J.HeroClass.WARRIOR
	Talent.initClassTalents(hero)
	Dungeon.hero = hero
	J.Statistics.qualifiedForRandomVictoryBadge = false

	local tb = Class.make(TalentButton, 1, Talent.HEARTY_MEAL, 1, TalentButton.Mode.INFO)
	tb:setPos(3, 4)
	dump("talentbutton", tb)
	tb:enable(false)
	tb = Class.make(TalentButton, 2, Talent.IRON_WILL, 0, TalentButton.Mode.UPGRADE)
	tb:setPos(0, 0)
	dump("talentbutton upgrade", tb)

	-- INFO with no badges: one tier and the tier 2 blocker (the profile as loadGlobal leaves it
	-- with no badges file)
	J.Badges.loadGlobal()
	local tp = Class.make(TalentsPane, TalentButton.Mode.INFO)
	tp._camera = PixelScene.uiCamera
	tp:setRect(0, 0, 120, 100)
	dump("talentspane info", tp)
	tp:destroy()

	-- UPGRADE at level 8: two tiers, stars and the random button, then one talent upgraded
	hero.lvl = 8
	tp = Class.make(TalentsPane, TalentButton.Mode.UPGRADE)
	tp._camera = PixelScene.uiCamera
	tp:setRect(0, 0, 120, 100)
	dump("talentspane upgrade", tp)
	tp.panes:get(0).buttons:get(2):upgradeTalent()
	dump("talentspane upgraded", tp)
	p("P " .. hero:pointsInTalent(Talent.PROVOKED_ANGER) .. " " .. hero:talentPointsAvailable(1))
	tp:destroy()

	-- the same hero with a subclass at level 14, from an explicit list holding an empty tier
	hero.lvl = 14
	hero.subClass = J.HeroSubClass.BERSERKER
	local some = Class.make(J.ArrayList)
	some:add(hero.talents:get(0))
	some:add(Class.make(J.LinkedHashMap))
	some:add(hero.talents:get(2))
	tp = Class.make(TalentsPane, TalentButton.Mode.UPGRADE, some)
	tp._camera = PixelScene.uiCamera
	tp:setRect(0, 0, 90, 40)
	dump("talentspane list", tp)
	tp:destroy()

	Dungeon.hero = nil
	clearListeners()
end

local function run()
	local Game, SPDSettings, PixelScene, Camera = J.Game, J.SPDSettings, J.PixelScene, J.Camera
	-- DeviceCompat asks the platform; this one does not answer, so it is a desktop, as the oracle's
	Game.platform = Class.make(J.PlatformSupport)
	J.KeyBindings.setAllBindings(J.SPDAction.getDefaults())
	for _, s in SCREENS do
		Game.width = s[1]
		Game.height = s[2]
		Game.density = s[3]
		SPDSettings.interfaceSize(s[4])
		SPDSettings.scale(0)
		clearListeners()
		J.Dungeon.hero = nil
		local scene = Class.make(PixelScene)
		scene:create()
		local ui, main = PixelScene.uiCamera, Camera.main
		p(table.concat({
			"Z",
			s[1],
			s[2],
			s[3],
			s[4],
			PixelScene.defaultZoom,
			PixelScene.maxDefaultZoom,
			f(PixelScene.minZoom),
			f(PixelScene.maxZoom),
			ui.x,
			ui.y,
			ui.width,
			ui.height,
			f(ui:zoom()),
			main.x,
			main.y,
			main.width,
			main.height,
			f(main:zoom()),
			tostring(PixelScene.landscape()),
		}, " "))
		texts()
		buttons()
		icons()
		windows()
		slots()
		events()
		extras()
		shared()
	end
end

return {
	["the interface core lays out and reacts as the original"] = function()
		run()
		compareAll()
	end,

	["splitforTextBlock splits as the desktop platform's patterns"] = function()
		local platform = Class.make(J.PlatformSupport)
		local function joined(text: string, multiline: boolean): string
			local parts = {}
			for _, t in platform:splitforTextBlock(text, multiline) do
				table.insert(parts, "[" .. t .. "]")
			end
			return table.concat(parts)
		end
		assert(joined("a_b**c***d", false) == "[a][_][b][**][c][*][*][*][d]", joined("a_b**c***d", false))
		assert(joined("one two\nthree", true) == "[one][ ][two][\n][three]", "multiline")
		assert(joined("one two(x)", false) == "[one two][(][x][)]", "single line")
		assert(joined("_", false) == "[_]", "lone mark")
		assert(joined("", false) == "[]", "empty")
	end,
}
