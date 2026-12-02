-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndTabbed.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The inner classes Tab, LabeledTab and IconTab hold their window: it is the first argument of
-- their constructors (`Class.make(WndTabbed.LabeledTab, wnd, label)`) and their field `outer`, as
-- Java passes `WndTabbed.this`. `add(Tab)` overloads Group's `add(Gizmo)`: one `add` that takes a
-- Tab the WndTabbed way and anything else Group's way (docs/PORTING.md section 9). The anonymous
-- key listener is a table with onSignal. Layout arithmetic that feeds PixelScene.align is in
-- Jm.f32, as Java's floats decide which device pixel a position rounds to.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local Button = J.Button
local WndTabbed = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndTabbed", Window)
-- public WndTabbed(): PixelScene.restoreWindows can make it again
WndTabbed.__publicNoArgInit = true

function WndTabbed:init()
	local Chrome = J.Chrome
	-- tabs is read by add(), which the Window constructor reaches for its own members
	self.tabs = Class.make(J.ArrayList)
	self.selected = nil
	Window.init(self, 0, 0, Chrome.get(Chrome.Type.TAB_SET))

	local wnd = self
	local tabListener = {}
	function tabListener.onSignal(_listener: any, keyEvent: any): boolean
		local KeyBindings, SPDAction = J.KeyBindings, J.SPDAction
		if not keyEvent.pressed and KeyBindings.getActionForKey(keyEvent) == SPDAction.CYCLE then
			local idx = wnd.tabs:indexOf(wnd.selected)
			idx += 1
			if idx >= wnd.tabs:size() then
				idx = 0
			end
			wnd.tabs:get(idx):onClick()

			return true
		end

		return false
	end
	self.tabListener = tabListener
	J.KeyEvent.addKeyListener(tabListener)
end

function WndTabbed:destroy()
	Window.destroy(self)
	J.KeyEvent.removeKeyListener(self.tabListener)
end

-- add(Tab) beside Group's add(Gizmo)
function WndTabbed:add(tab: any): any
	if not Class.isA(tab, WndTabbed.Tab) then
		return Window.add(self, tab)
	end

	local tabs = self.tabs
	tab:setPos(
		if tabs:size() == 0 then -self.chrome:marginLeft() + 1 else tabs:get(tabs:size() - 1):right(),
		self.height
	)
	tab:select(tab.selected)
	Window.add(self, tab)

	tabs:add(tab)

	return tab
end

-- select(int index) and select(Tab tab)
function WndTabbed:select(tab: any)
	if type(tab) == "number" then
		self:select(self.tabs:get(tab))
		return
	end
	if tab ~= self.selected then
		for _, t in self.tabs do
			if t == self.selected then
				t:select(false)
			elseif t == tab then
				t:select(true)
			end
		end

		self.selected = tab
	end
end

function WndTabbed:resize(w: number, h: number)
	local Game = J.Game
	-- -> super.resize(...)
	self.width = w
	self.height = h

	local chrome, camera = self.chrome, self._camera
	chrome:size(self.width + chrome:marginHor(), self.height + chrome:marginVer())

	camera:resize(Jm.toInt(chrome._width), chrome:marginTop() + self.height + self:tabHeight())
	camera.x = Jm.idiv(Jm.toInt(Game.width - camera:screenWidth()), 2)
	camera.y = Jm.idiv(Jm.toInt(Game.height - camera:screenHeight()), 2)
	camera.y = Jm.toInt(camera.y + self.yOffset * camera:zoom())

	self.shadow:boxRect(camera.x / camera:zoom(), camera.y / camera:zoom(), chrome:width(), chrome._height)
	-- <- super.resize(...)

	for _, tab in self.tabs do
		self:remove(tab)
	end

	local tabs = Class.make(J.ArrayList, self.tabs)
	self.tabs:clear()

	for _, tab in tabs do
		self:add(tab)
	end
end

function WndTabbed:layoutTabs()
	local PixelScene = J.PixelScene
	local chrome = self.chrome
	-- subtract two as that horizontal space is transparent at the bottom
	local fullWidth = self.width + chrome:marginHor() - 2
	local numTabs = self.tabs:size()
	local tabWidth = Jm.f32((fullWidth - (numTabs - 1)) / numTabs)

	local pos = -chrome:marginLeft() + 1
	for _, tab in self.tabs do
		tab:setSize(tabWidth, self:tabHeight())
		tab:setPos(pos, self.height)
		pos = Jm.f32(tab:right() + 1)
		PixelScene.align(tab)
	end
end

function WndTabbed:tabHeight(): number
	return 25
end

function WndTabbed:onClick(tab: any)
	self:select(tab)
end

-- ---------------- Tab ----------------

local Tab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndTabbed$Tab", Button)
WndTabbed.Tab = Tab

function Tab:init(outer: any)
	self.outer = outer
	Button.init(self)
	self.CUT = 5
	self.selected = false
	self.bg = nil
end

function Tab:layout()
	Button.layout(self)

	local bg = self.bg
	if bg ~= nil then
		bg.x = self.x
		bg.y = self.y
		bg:size(self._width, self._height)
	end
end

function Tab:select(value: boolean)
	local Chrome = J.Chrome
	self.selected = value

	if self.bg ~= nil then
		self:remove(self.bg)
	end

	self.bg = Chrome.get(if self.selected then Chrome.Type.TAB_SELECTED else Chrome.Type.TAB_UNSELECTED)
	self:addToBack(self.bg)

	self:layout()
end

function Tab:onClick()
	if not self.selected then
		J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK, 0.7, 0.7, 1.2)
		self.outer:onClick(self)
	end
end

-- ---------------- LabeledTab ----------------

local LabeledTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndTabbed$LabeledTab", Tab)
WndTabbed.LabeledTab = LabeledTab

function LabeledTab:init(outer: any, label: string)
	Tab.init(self, outer)

	self.btLabel:text(label)
end

function LabeledTab:createChildren()
	Tab.createChildren(self)

	self.btLabel = J.PixelScene.renderTextBlock(9)
	self:add(self.btLabel)
end

function LabeledTab:layout()
	Tab.layout(self)

	local btLabel = self.btLabel
	btLabel:setPos(
		f32(self.x + f32(self._width - btLabel:width()) / 2),
		f32(f32(self.y + f32(self._height - btLabel:height()) / 2) - (if self.selected then 1 else 3))
	)
	J.PixelScene.align(btLabel)
end

function LabeledTab:select(value: boolean)
	Tab.select(self, value)
	self.btLabel:alpha(if self.selected then 1.0 else 0.6)
end

-- ---------------- IconTab ----------------

local IconTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndTabbed$IconTab", Tab)
WndTabbed.IconTab = IconTab

function IconTab:init(outer: any, icon: any)
	Tab.init(self, outer)

	self.icon:copy(icon)
	self.defaultFrame = icon:frame()
end

function IconTab:createChildren()
	Tab.createChildren(self)

	self.icon = Class.make(J.Image)
	self:add(self.icon)
end

function IconTab:layout()
	Tab.layout(self)

	local icon = self.icon
	icon:frame(self.defaultFrame)
	icon.x = f32(self.x + f32(self._width - icon._width) / 2)
	icon.y = f32(f32(self.y + f32(self._height - icon._height) / 2) - 1)
	if not self.selected then
		icon.y = f32(icon.y - 2)
		-- if some of the icon is going into the window, cut it off
		if icon.y < self.y + self.CUT then
			local frame = icon:frame()
			frame.top = Jm.f32(frame.top + (self.y + self.CUT - icon.y) / icon._texture.height)
			icon:frame(frame)
			icon.y = self.y + self.CUT
		end
	end
	J.PixelScene.align(icon)
end

function IconTab:select(value: boolean)
	Tab.select(self, value)
	self.icon.am = if self.selected then 1.0 else 0.6
end

return WndTabbed
