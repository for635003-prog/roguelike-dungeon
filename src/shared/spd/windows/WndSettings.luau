-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndSettings.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static tabs are WndSettings.DisplayTab, UITab, InputTab, DataTab, AudioTab and
-- LangsTab; their field `title` is a plain field. Every anonymous CheckBox, OptionSlider, RedButton
-- and IconTab is an object of its class with its overrides assigned (the language tab's IconTab,
-- whose createChildren its constructor calls, through Class.makeWith); the anonymous
-- SceneChangeCallbacks are tables with beforeCreate and afterCreate, the anonymous toolbar window a
-- Window built in place. Java's `NoosaScript.brightness(float)` is the port's
-- `NoosaScript.brightnessMulti`; `Locale.getDefault()` is the platform's locale, as SPDSettings
-- reads it. Layout arithmetic is in Jm.f32.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local WndTabbed = J.WndTabbed
local WndSettings = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSettings", WndTabbed)
WndSettings.__publicNoArgInit = true

local WIDTH_P = 122
local WIDTH_L = 223

local SLIDER_HEIGHT = 21
local BTN_HEIGHT = 16
local GAP = 1

WndSettings.last_index = 0

local DisplayTab, UITab, InputTab, DataTab, AudioTab, LangsTab

local function TITLE_COLOR(): number
	return J.Window.TITLE_COLOR
end

-- an anonymous subclass of `cls` with `methods` (made before its constructor runs)
local function anon(cls: any, methods: { [string]: any }, ...: any): any
	return Class.makeWith(cls, methods, ...)
end

function WndSettings:init()
	WndTabbed.init(self)

	local PixelScene, Icons, DeviceCompat, ControllerHandler, Messages =
		J.PixelScene, J.Icons, J.DeviceCompat, J.ControllerHandler, J.Messages
	local IconTab = WndTabbed.IconTab

	local height

	local width = if PixelScene.landscape() then WIDTH_L else WIDTH_P

	local display = Class.make(DisplayTab)
	self.display = display
	display:setSize(width, 0)
	height = display:height()
	self:add(display)

	self:add(anon(IconTab, {
		select = function(t: any, value: boolean)
			IconTab.select(t, value)
			display.visible = value
			display.active = value
			if value then
				WndSettings.last_index = 0
			end
		end,
	}, self, Icons.get(Icons.DISPLAY)))

	local ui = Class.make(UITab)
	self.ui = ui
	ui:setSize(width, 0)
	height = math.max(height, ui:height())
	self:add(ui)

	self:add(anon(IconTab, {
		select = function(t: any, value: boolean)
			IconTab.select(t, value)
			ui.visible = value
			ui.active = value
			if value then
				WndSettings.last_index = 1
			end
		end,
	}, self, Icons.get(Icons.PREFS)))

	local input = Class.make(InputTab)
	self.input = input
	input:setSize(width, 0)
	height = math.max(height, input:height())

	if DeviceCompat.hasHardKeyboard() or ControllerHandler.isControllerConnected() then
		self:add(input)
		local icon
		if ControllerHandler.controllerActive or not DeviceCompat.hasHardKeyboard() then
			icon = Icons.get(Icons.CONTROLLER)
		else
			icon = Icons.get(Icons.KEYBOARD)
		end
		self:add(anon(IconTab, {
			select = function(t: any, value: boolean)
				IconTab.select(t, value)
				input.visible = value
				input.active = value
				if value then
					WndSettings.last_index = 2
				end
			end,
		}, self, icon))
	end

	local data = Class.make(DataTab)
	self.data = data
	data:setSize(width, 0)
	height = math.max(height, data:height())
	self:add(data)

	self:add(anon(IconTab, {
		select = function(t: any, value: boolean)
			IconTab.select(t, value)
			data.visible = value
			data.active = value
			if value then
				WndSettings.last_index = 3
			end
		end,
	}, self, Icons.get(Icons.DATA)))

	local audio = Class.make(AudioTab)
	self.audio = audio
	audio:setSize(width, 0)
	height = math.max(height, audio:height())
	self:add(audio)

	self:add(anon(IconTab, {
		select = function(t: any, value: boolean)
			IconTab.select(t, value)
			audio.visible = value
			audio.active = value
			if value then
				WndSettings.last_index = 4
			end
		end,
	}, self, Icons.get(Icons.AUDIO)))

	local langs = Class.make(LangsTab)
	self.langs = langs
	langs:setSize(width, 0)
	height = math.max(height, langs:height())
	self:add(langs)

	local Status = J.Languages.Status
	local langsTab = anon(IconTab, {
		select = function(t: any, value: boolean)
			IconTab.select(t, value)
			langs.visible = value
			langs.active = value
			if value then
				WndSettings.last_index = 5
			end
		end,
		createChildren = function(t: any)
			IconTab.createChildren(t)
			local status = Messages.lang():status()
			if status == Status.X_UNFINISH then
				t.icon:hardlight(1.5, 0, 0)
			elseif status == Status.__UNREVIEW then
				t.icon:hardlight(1.5, 0.75, 0)
			end
		end,
	}, self, Icons.get(Icons.LANGS))
	self:add(langsTab)

	self:resize(width, Jm.toInt(math.ceil(height)))

	self:layoutTabs()

	if self.tabs:size() == 5 and WndSettings.last_index >= 3 then
		-- input tab isn't visible
		self:select(WndSettings.last_index - 1)
	else
		self:select(WndSettings.last_index)
	end
end

function WndSettings:hide()
	WndTabbed.hide(self)
	-- resets generators because there's no need to retain chars for languages not selected
	J.ShatteredPixelDungeon.seamlessResetScene({
		beforeCreate = function(_cb: any)
			J.Game.platform:resetGenerators()
		end,
		afterCreate = function(_cb: any)
			-- do nothing
		end,
	})
end

-- ---------------- DisplayTab ----------------

DisplayTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSettings$DisplayTab", J.Component)
WndSettings.DisplayTab = DisplayTab

local function separator(): any
	return Class.make(J.ColorBlock, 1, 1, 0xFF000000)
end

-- a CheckBox whose click also runs `after(box)`
local function checkBox(label: string, after: (any) -> ()): any
	local CheckBox = J.CheckBox
	return anon(CheckBox, {
		onClick = function(box: any)
			CheckBox.onClick(box)
			after(box)
		end,
	}, label)
end

-- an OptionSlider whose onChange is `change(slider)`
local function slider(title: string, minTxt: string, maxTxt: string, minVal: number, maxVal: number, change): any
	return anon(J.OptionSlider, { onChange = change }, title, minTxt, maxTxt, minVal, maxVal)
end

function DisplayTab:createChildren()
	local PixelScene, Messages, DeviceCompat, SPDSettings, Game =
		J.PixelScene, J.Messages, J.DeviceCompat, J.SPDSettings, J.Game

	self.title = PixelScene.renderTextBlock(Messages.get(self, "title"), 9)
	self.title:hardlight(TITLE_COLOR())
	self:add(self.title)

	self.sep1 = separator()
	self:add(self.sep1)

	local fullscreenText = Messages.get(self, "fullscreen")
	if DeviceCompat.isAndroid() then
		fullscreenText = Messages.get(self, "hide_navigation")
	elseif DeviceCompat.isiOS() then
		fullscreenText = Messages.get(self, "hide_gesture")
	end
	self.chkFullscreen = checkBox(fullscreenText, function(box: any)
		SPDSettings.fullscreen(box:checked())
	end)
	if Game.platform:supportsFullScreen() then
		self.chkFullscreen:checked(SPDSettings.fullscreen())
	else
		self.chkFullscreen:checked(true)
		self.chkFullscreen:enable(false)
	end
	self:add(self.chkFullscreen)

	if DeviceCompat.isAndroid() then
		self.chkLandscape = checkBox(Messages.get(self, "landscape"), function(box: any)
			SPDSettings.landscape(box:checked())
		end)
		self.chkLandscape:checked(SPDSettings.landscape())
		self:add(self.chkLandscape)
	end

	self.sep2 = separator()
	self:add(self.sep2)

	self.optBrightness = slider(
		Messages.get(self, "brightness"),
		Messages.get(self, "dark"),
		Messages.get(self, "bright"),
		-2,
		2,
		function(s: any)
			SPDSettings.brightness(s:getSelectedValue())
			-- 0.8/0.91/1/1.11/1.25
			J.NoosaScript.brightnessMulti = f32(1 / f32(1 - f32(s:getSelectedValue() / f32(10))))
			J.GameScene.updateFog()
		end
	)
	self.optBrightness:setSelectedValue(SPDSettings.brightness())
	self:add(self.optBrightness)

	self.optVisGrid = slider(
		Messages.get(self, "visual_grid"),
		Messages.get(self, "off"),
		Messages.get(self, "high"),
		-1,
		2,
		function(s: any)
			SPDSettings.visualGrid(s:getSelectedValue())
		end
	)
	self.optVisGrid:setSelectedValue(SPDSettings.visualGrid())
	self:add(self.optVisGrid)

	self.optFollowIntensity = slider(
		Messages.get(self, "camera_follow"),
		Messages.get(self, "low"),
		Messages.get(self, "high"),
		1,
		4,
		function(s: any)
			SPDSettings.cameraFollow(s:getSelectedValue())
		end
	)
	self.optFollowIntensity:setSelectedValue(SPDSettings.cameraFollow())
	self:add(self.optFollowIntensity)

	self.optScreenShake = slider(
		Messages.get(self, "screenshake"),
		Messages.get(self, "off"),
		Messages.get(self, "high"),
		0,
		4,
		function(s: any)
			SPDSettings.screenShake(s:getSelectedValue())
		end
	)
	self.optScreenShake:setSelectedValue(SPDSettings.screenShake())
	self:add(self.optScreenShake)
end

function DisplayTab:layout()
	local width = self._width
	local title, sep1, sep2 = self.title, self.sep1, self.sep2
	local bottom = self.y

	title:setPos(f32(width - title:width()) / 2, f32(bottom + GAP))
	sep1:size(width, 1)
	sep1.y = f32(title:bottom() + 3 * GAP)

	bottom = f32(sep1.y + 1)

	self.chkFullscreen:setRect(0, f32(bottom + GAP), width, BTN_HEIGHT)
	bottom = self.chkFullscreen:bottom()

	if self.chkLandscape ~= nil then
		self.chkLandscape:setRect(0, f32(bottom + GAP), width, BTN_HEIGHT)
		bottom = self.chkLandscape:bottom()
	end

	sep2:size(width, 1)
	sep2.y = f32(bottom + GAP)
	bottom = f32(sep2.y + 1)

	local half = f32(width / 2 - GAP / 2)
	if width > 200 then
		self.optBrightness:setRect(0, f32(bottom + GAP), half, SLIDER_HEIGHT)
		self.optVisGrid:setRect(f32(self.optBrightness:right() + GAP), self.optBrightness:top(), half, SLIDER_HEIGHT)

		self.optFollowIntensity:setRect(0, f32(self.optVisGrid:bottom() + GAP), half, SLIDER_HEIGHT)
		self.optScreenShake:setRect(
			f32(self.optFollowIntensity:right() + GAP),
			self.optFollowIntensity:top(),
			half,
			SLIDER_HEIGHT
		)
	else
		self.optBrightness:setRect(0, f32(bottom + GAP), width, SLIDER_HEIGHT)
		self.optVisGrid:setRect(0, f32(self.optBrightness:bottom() + GAP), width, SLIDER_HEIGHT)

		self.optFollowIntensity:setRect(0, f32(self.optVisGrid:bottom() + GAP), width, SLIDER_HEIGHT)
		self.optScreenShake:setRect(0, f32(self.optFollowIntensity:bottom() + GAP), width, SLIDER_HEIGHT)
	end

	self._height = self.optScreenShake:bottom()
end

-- ---------------- UITab ----------------

UITab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSettings$UITab", J.Component)
WndSettings.UITab = UITab

-- the name of the constant of Toolbar.Mode (Toolbar is the HUD package's)
local function toolbarMode(name: string): string
	return J.Toolbar.Mode[name]:name()
end

-- the anonymous Window the toolbar settings button opens; `tab` is the UITab it names its texts by
local function toolbarWindow(tab: any): any
	local PixelScene, Messages, SPDSettings, Window = J.PixelScene, J.Messages, J.SPDSettings, J.Window
	local RedButton = J.RedButton
	local w = Class.make(Window)

	local barDesc = PixelScene.renderTextBlock(Messages.get(tab, "mode"), 9)
	w:add(barDesc)

	local btnSplit, btnGrouped, btnCentered
	btnSplit = anon(RedButton, {
		onClick = function(b: any)
			b:textColor(Window.TITLE_COLOR)
			btnGrouped:textColor(Window.WHITE)
			btnCentered:textColor(Window.WHITE)
			SPDSettings.toolbarMode(toolbarMode("SPLIT"))
			J.Toolbar.updateLayout()
		end,
	}, Messages.get(tab, "split"))
	if SPDSettings.toolbarMode() == toolbarMode("SPLIT") then
		btnSplit:textColor(Window.TITLE_COLOR)
	end
	w:add(btnSplit)

	btnGrouped = anon(RedButton, {
		onClick = function(b: any)
			btnSplit:textColor(Window.WHITE)
			b:textColor(Window.TITLE_COLOR)
			btnCentered:textColor(Window.WHITE)
			SPDSettings.toolbarMode(toolbarMode("GROUP"))
			J.Toolbar.updateLayout()
		end,
	}, Messages.get(tab, "group"))
	if SPDSettings.toolbarMode() == toolbarMode("GROUP") then
		btnGrouped:textColor(Window.TITLE_COLOR)
	end
	w:add(btnGrouped)

	btnCentered = anon(RedButton, {
		onClick = function(b: any)
			btnSplit:textColor(Window.WHITE)
			btnGrouped:textColor(Window.WHITE)
			b:textColor(Window.TITLE_COLOR)
			SPDSettings.toolbarMode(toolbarMode("CENTER"))
			J.Toolbar.updateLayout()
		end,
	}, Messages.get(tab, "center"))
	if SPDSettings.toolbarMode() == toolbarMode("CENTER") then
		btnCentered:textColor(Window.TITLE_COLOR)
	end
	w:add(btnCentered)

	local chkQuickSwapper = checkBox(Messages.get(tab, "quickslot_swapper"), function(box: any)
		SPDSettings.quickSwapper(box:checked())
		J.Toolbar.updateLayout()
	end)
	chkQuickSwapper:checked(SPDSettings.quickSwapper())
	w:add(chkQuickSwapper)

	local swapperDesc = PixelScene.renderTextBlock(Messages.get(tab, "swapper_desc"), 5)
	swapperDesc:hardlight(0x888888)
	w:add(swapperDesc)

	local chkFlipToolbar = checkBox(Messages.get(tab, "flip_toolbar"), function(box: any)
		SPDSettings.flipToolbar(box:checked())
		J.Toolbar.updateLayout()
	end)
	chkFlipToolbar:checked(SPDSettings.flipToolbar())
	w:add(chkFlipToolbar)

	local chkFlipTags = checkBox(Messages.get(tab, "flip_indicators"), function(box: any)
		SPDSettings.flipTags(box:checked())
		J.GameScene.layoutTags()
	end)
	chkFlipTags:checked(SPDSettings.flipTags())
	w:add(chkFlipTags)

	-- layout
	w:resize(WIDTH_P, 0)

	barDesc:setPos(f32(w.width - barDesc:width()) / 2, GAP)
	PixelScene.align(barDesc)

	local btnWidth = Jm.idiv(Jm.toInt(w.width - 2 * GAP), 3)
	btnSplit:setRect(0, f32(barDesc:bottom() + GAP), btnWidth, BTN_HEIGHT - 2)
	btnGrouped:setRect(f32(btnSplit:right() + GAP), btnSplit:top(), btnWidth, BTN_HEIGHT - 2)
	btnCentered:setRect(f32(btnGrouped:right() + GAP), btnSplit:top(), btnWidth, BTN_HEIGHT - 2)

	chkQuickSwapper:setRect(0, f32(btnGrouped:bottom() + GAP), w.width, BTN_HEIGHT)

	swapperDesc:maxWidth(w.width)
	swapperDesc:setPos(0, f32(chkQuickSwapper:bottom() + 1))

	if w.width > 200 then
		chkFlipToolbar:setRect(0, f32(swapperDesc:bottom() + GAP), w.width / 2 - 1, BTN_HEIGHT)
		chkFlipTags:setRect(f32(chkFlipToolbar:right() + GAP), chkFlipToolbar:top(), w.width / 2 - 1, BTN_HEIGHT)
	else
		chkFlipToolbar:setRect(0, f32(swapperDesc:bottom() + GAP), w.width, BTN_HEIGHT)
		chkFlipTags:setRect(0, f32(chkFlipToolbar:bottom() + GAP), w.width, BTN_HEIGHT)
	end

	w:resize(WIDTH_P, Jm.toInt(chkFlipTags:bottom()))
	return w
end

function UITab:createChildren()
	local PixelScene, Messages, SPDSettings, Game = J.PixelScene, J.Messages, J.SPDSettings, J.Game
	local ShatteredPixelDungeon = J.ShatteredPixelDungeon

	self.title = PixelScene.renderTextBlock(Messages.get(self, "title"), 9)
	self.title:hardlight(TITLE_COLOR())
	self:add(self.title)

	self.sep1 = separator()
	self:add(self.sep1)

	-- add slider for UI size only if device has enough space to support it
	local wMin = f32(Game.width / PixelScene.MIN_WIDTH_FULL)
	local hMin = f32(Game.height / PixelScene.MIN_HEIGHT_FULL)
	if math.min(wMin, hMin) >= 2 * Game.density then
		self.optUIMode = slider(
			Messages.get(self, "ui_mode"),
			Messages.get(self, "mobile"),
			Messages.get(self, "full"),
			0,
			2,
			function(s: any)
				SPDSettings.interfaceSize(s:getSelectedValue())
				ShatteredPixelDungeon.seamlessResetScene()
			end
		)
		self.optUIMode:setSelectedValue(SPDSettings.interfaceSize())
		self:add(self.optUIMode)
	end

	local minScale = Jm.toInt(math.ceil(f32(2 * Game.density)))
	if minScale < PixelScene.maxDefaultZoom then
		self.optUIScale = slider(
			Messages.get(self, "scale"),
			minScale .. "X",
			PixelScene.maxDefaultZoom .. "X",
			minScale,
			PixelScene.maxDefaultZoom,
			function(s: any)
				if s:getSelectedValue() ~= SPDSettings.scale() then
					SPDSettings.scale(s:getSelectedValue())
					ShatteredPixelDungeon.seamlessResetScene()
				end
			end
		)
		self.optUIScale:setSelectedValue(PixelScene.defaultZoom)
		self:add(self.optUIScale)
	end

	if SPDSettings.interfaceSize() == 0 then
		local tab = self
		self.btnToolbarSettings = anon(J.RedButton, {
			onClick = function(_b: any)
				ShatteredPixelDungeon.scene():addToFront(toolbarWindow(tab))
			end,
		}, Messages.get(self, "toolbar_settings"), 9)
		self:add(self.btnToolbarSettings)
	else
		self.chkFlipTags = checkBox(Messages.get(self, "flip_indicators"), function(box: any)
			SPDSettings.flipTags(box:checked())
			J.GameScene.layoutTags()
		end)
		self.chkFlipTags:checked(SPDSettings.flipTags())
		self:add(self.chkFlipTags)
	end

	self.sep2 = separator()
	self:add(self.sep2)

	self.chkFont = checkBox(Messages.get(self, "system_font"), function(box: any)
		ShatteredPixelDungeon.seamlessResetScene({
			beforeCreate = function(_cb: any)
				SPDSettings.systemFont(box:checked())
			end,
			afterCreate = function(_cb: any)
				-- do nothing
			end,
		})
	end)
	self.chkFont:checked(SPDSettings.systemFont())
	self:add(self.chkFont)

	self.chkVibrate = checkBox(Messages.get(self, "vibration"), function(box: any)
		SPDSettings.vibration(box:checked())
		if box:checked() then
			Game.vibrate(250)
		end
	end)
	self.chkVibrate:enable(Game.platform:supportsVibration())
	if self.chkVibrate.active then
		self.chkVibrate:checked(SPDSettings.vibration())
	end
	self:add(self.chkVibrate)
end

function UITab:layout()
	local width = self._width
	local title, sep1, sep2 = self.title, self.sep1, self.sep2
	local optUIMode, optUIScale = self.optUIMode, self.optUIScale

	title:setPos(f32(width - title:width()) / 2, f32(self.y + GAP))
	sep1:size(width, 1)
	sep1.y = f32(title:bottom() + 3 * GAP)

	self._height = f32(sep1.y + 1)

	if optUIMode ~= nil and optUIScale ~= nil and width > 200 then
		optUIMode:setRect(0, f32(self._height + GAP), width / 2 - 1, SLIDER_HEIGHT)
		optUIScale:setRect(width / 2 + 1, f32(self._height + GAP), width / 2 - 1, SLIDER_HEIGHT)
		self._height = optUIScale:bottom()
	else
		if optUIMode ~= nil then
			optUIMode:setRect(0, f32(self._height + GAP), width, SLIDER_HEIGHT)
			self._height = optUIMode:bottom()
		end

		if optUIScale ~= nil then
			optUIScale:setRect(0, f32(self._height + GAP), width, SLIDER_HEIGHT)
			self._height = optUIScale:bottom()
		end
	end

	if self.btnToolbarSettings ~= nil then
		self.btnToolbarSettings:setRect(0, f32(self._height + GAP), width, BTN_HEIGHT)
		self._height = self.btnToolbarSettings:bottom()
	else
		self.chkFlipTags:setRect(0, f32(self._height + GAP), width, BTN_HEIGHT)
		self._height = self.chkFlipTags:bottom()
	end

	sep2:size(width, 1)
	sep2.y = f32(self._height + GAP)

	if width > 200 then
		self.chkFont:setRect(0, f32(sep2.y + 1 + GAP), width / 2 - 1, BTN_HEIGHT)
		self.chkVibrate:setRect(f32(self.chkFont:right() + 2), self.chkFont:top(), width / 2 - 1, BTN_HEIGHT)
		self._height = self.chkVibrate:bottom()
	else
		self.chkFont:setRect(0, f32(sep2.y + 1 + GAP), width, BTN_HEIGHT)
		self.chkVibrate:setRect(0, f32(self.chkFont:bottom() + GAP), width, BTN_HEIGHT)
		self._height = self.chkVibrate:bottom()
	end
end

-- ---------------- InputTab ----------------

InputTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSettings$InputTab", J.Component)
WndSettings.InputTab = InputTab

function InputTab:createChildren()
	local PixelScene, Messages, SPDSettings, DeviceCompat = J.PixelScene, J.Messages, J.SPDSettings, J.DeviceCompat
	local ShatteredPixelDungeon, RedButton = J.ShatteredPixelDungeon, J.RedButton

	self.title = PixelScene.renderTextBlock(Messages.get(self, "title"), 9)
	self.title:hardlight(TITLE_COLOR())
	self:add(self.title)

	self.sep1 = separator()
	self:add(self.sep1)

	if DeviceCompat.hasHardKeyboard() then
		self.btnKeyBindings = anon(RedButton, {
			onClick = function(b: any)
				RedButton.onClick(b)
				ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndKeyBindings, false))
			end,
		}, Messages.get(self, "key_bindings"))

		self:add(self.btnKeyBindings)
	end

	if J.ControllerHandler.isControllerConnected() then
		self.btnControllerBindings = anon(RedButton, {
			onClick = function(b: any)
				RedButton.onClick(b)
				ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndKeyBindings, true))
			end,
		}, Messages.get(self, "controller_bindings"))

		self:add(self.btnControllerBindings)
	end

	self.sep2 = separator()
	self:add(self.sep2)

	self.optControlSens = slider(Messages.get(self, "controller_sensitivity"), "1", "10", 1, 10, function(s: any)
		SPDSettings.controllerPointerSensitivity(s:getSelectedValue())
	end)
	self.optControlSens:setSelectedValue(SPDSettings.controllerPointerSensitivity())
	self:add(self.optControlSens)

	self.optHoldMoveSens = slider(
		Messages.get(self, "movement_sensitivity"),
		Messages.get(self, "off"),
		Messages.get(self, "high"),
		0,
		4,
		function(s: any)
			SPDSettings.movementHoldSensitivity(s:getSelectedValue())
		end
	)
	self.optHoldMoveSens:setSelectedValue(SPDSettings.movementHoldSensitivity())
	self:add(self.optHoldMoveSens)
end

function InputTab:layout()
	local width = self._width
	local title, sep1, sep2 = self.title, self.sep1, self.sep2
	local btnKeyBindings, btnControllerBindings = self.btnKeyBindings, self.btnControllerBindings

	title:setPos(f32(width - title:width()) / 2, f32(self.y + GAP))
	sep1:size(width, 1)
	sep1.y = f32(title:bottom() + 3 * GAP)

	self._height = f32(sep1.y + 1)

	if width > 200 and btnKeyBindings ~= nil and btnControllerBindings ~= nil then
		btnKeyBindings:setRect(0, f32(self._height + GAP), width / 2 - 1, BTN_HEIGHT)
		btnControllerBindings:setRect(width / 2 + 1, f32(self._height + GAP), width / 2 - 1, BTN_HEIGHT)
		self._height = btnControllerBindings:bottom()
	else
		if btnKeyBindings ~= nil then
			btnKeyBindings:setRect(0, f32(self._height + GAP), width, BTN_HEIGHT)
			self._height = btnKeyBindings:bottom()
		end

		if btnControllerBindings ~= nil then
			btnControllerBindings:setRect(0, f32(self._height + GAP), width, BTN_HEIGHT)
			self._height = btnControllerBindings:bottom()
		end
	end

	sep2:size(width, 1)
	sep2.y = f32(self._height + GAP)

	if width > 200 then
		self.optControlSens:setRect(0, f32(sep2.y + 1 + GAP), width / 2 - 1, SLIDER_HEIGHT)
		self.optHoldMoveSens:setRect(width / 2 + 1, self.optControlSens:top(), width / 2 - 1, SLIDER_HEIGHT)
	else
		self.optControlSens:setRect(0, f32(sep2.y + 1 + GAP), width, SLIDER_HEIGHT)
		self.optHoldMoveSens:setRect(0, f32(self.optControlSens:bottom() + GAP), width, SLIDER_HEIGHT)
	end

	self._height = self.optHoldMoveSens:bottom()
end

-- ---------------- DataTab ----------------

DataTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSettings$DataTab", J.Component)
WndSettings.DataTab = DataTab

function DataTab:createChildren()
	local PixelScene, Messages, SPDSettings, DeviceCompat = J.PixelScene, J.Messages, J.SPDSettings, J.DeviceCompat
	local ShatteredPixelDungeon = J.ShatteredPixelDungeon

	self.title = PixelScene.renderTextBlock(Messages.get(self, "title"), 9)
	self.title:hardlight(TITLE_COLOR())
	self:add(self.title)

	self.sep1 = separator()
	self:add(self.sep1)

	self.chkNews = checkBox(Messages.get(self, "news"), function(box: any)
		SPDSettings.news(box:checked())
		J.News.clearArticles()
	end)
	self.chkNews:checked(SPDSettings.news())
	self:add(self.chkNews)

	if J.Updates.supportsUpdates() and J.Updates.supportsUpdatePrompts() then
		self.chkUpdates = checkBox(Messages.get(self, "updates"), function(box: any)
			SPDSettings.updates(box:checked())
			J.Updates.clearUpdate()
		end)
		self.chkUpdates:checked(SPDSettings.updates())
		self:add(self.chkUpdates)

		if J.Updates.supportsBetaChannel() then
			self.chkBetas = checkBox(Messages.get(self, "betas"), function(box: any)
				SPDSettings.betas(box:checked())
				J.Updates.clearUpdate()
			end)
			self.chkBetas:checked(SPDSettings.betas())
			self:add(self.chkBetas)
		end
	end

	if not DeviceCompat.isDesktop() then
		self.chkWifi = checkBox(Messages.get(self, "wifi"), function(box: any)
			SPDSettings.WiFi(box:checked())
		end)
		self.chkWifi:checked(SPDSettings.WiFi())
		self:add(self.chkWifi)
	end

	-- only shown on Android (iOS has sync, Desktop can access files)
	if DeviceCompat.isAndroid() then
		self.sep2 = separator()
		self:add(self.sep2)

		local tab = self
		self.btnBackupRestore = anon(J.RedButton, {
			onClick = function(_b: any)
				if Class.isA(ShatteredPixelDungeon.scene(), J.GameScene) then
					J.GameScene.show(Class.make(J.WndError, Messages.get(tab, "backup_main_menu")))
				else
					ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndAndroidLocalBackupRestore))
				end
			end,
		}, Messages.get(self, "backup"))
		self:add(self.btnBackupRestore)
	end
end

function DataTab:layout()
	local width = self._width
	local title, sep1 = self.title, self.sep1
	local chkNews, chkUpdates = self.chkNews, self.chkUpdates

	title:setPos(f32(width - title:width()) / 2, f32(self.y + GAP))
	sep1:size(width, 1)
	sep1.y = f32(title:bottom() + 3 * GAP)

	local pos
	if width > 200 and chkUpdates ~= nil then
		chkNews:setRect(0, f32(sep1.y + 1 + GAP), width / 2 - 1, BTN_HEIGHT)
		chkUpdates:setRect(f32(chkNews:right() + GAP), chkNews:top(), width / 2 - 1, BTN_HEIGHT)
		pos = chkUpdates:bottom()
	else
		chkNews:setRect(0, f32(sep1.y + 1 + GAP), width, BTN_HEIGHT)
		pos = chkNews:bottom()
		if chkUpdates ~= nil then
			chkUpdates:setRect(0, f32(chkNews:bottom() + GAP), width, BTN_HEIGHT)
			pos = chkUpdates:bottom()
		end
	end

	if self.chkBetas ~= nil then
		self.chkBetas:setRect(0, f32(pos + GAP), width, BTN_HEIGHT)
		pos = self.chkBetas:bottom()
	end

	if self.chkWifi ~= nil then
		self.chkWifi:setRect(0, f32(pos + GAP), width, BTN_HEIGHT)
		pos = self.chkWifi:bottom()
	end

	if self.sep2 ~= nil then
		self.sep2:size(width, 1)
		self.sep2.y = f32(pos + GAP)
		pos = f32(self.sep2.y + 1)
	end

	if self.btnBackupRestore ~= nil then
		self.btnBackupRestore:setRect(0, f32(pos + GAP), width, BTN_HEIGHT)
		pos = self.btnBackupRestore:bottom()
	end

	self._height = pos
end

-- ---------------- AudioTab ----------------

AudioTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSettings$AudioTab", J.Component)
WndSettings.AudioTab = AudioTab

function AudioTab:createChildren()
	local PixelScene, Messages, SPDSettings, DeviceCompat = J.PixelScene, J.Messages, J.SPDSettings, J.DeviceCompat

	self.title = PixelScene.renderTextBlock(Messages.get(self, "title"), 9)
	self.title:hardlight(TITLE_COLOR())
	self:add(self.title)

	self.sep1 = separator()
	self:add(self.sep1)

	self.optMusic = slider(Messages.get(self, "music_vol"), "0", "10", 0, 10, function(s: any)
		SPDSettings.musicVol(s:getSelectedValue())
	end)
	self.optMusic:setSelectedValue(SPDSettings.musicVol())
	self:add(self.optMusic)

	self.chkMusicMute = checkBox(Messages.get(self, "music_mute"), function(box: any)
		SPDSettings.music(not box:checked())
	end)
	self.chkMusicMute:checked(not SPDSettings.music())
	self:add(self.chkMusicMute)

	self.sep2 = separator()
	self:add(self.sep2)

	self.optSFX = slider(Messages.get(self, "sfx_vol"), "0", "10", 0, 10, function(s: any)
		local Random, Sounds = J.Random, J.Assets.Sounds
		SPDSettings.SFXVol(s:getSelectedValue())
		if Random.Int(100) == 0 then
			J.Sample.INSTANCE:play(Sounds.MIMIC)
		else
			J.Sample.INSTANCE:play(
				Random.oneOf(Sounds.GOLD, Sounds.HIT, Sounds.ITEM, Sounds.SHATTER, Sounds.EVOKE, Sounds.SECRET)
			)
		end
	end)
	self.optSFX:setSelectedValue(SPDSettings.SFXVol())
	self:add(self.optSFX)

	self.chkMuteSFX = checkBox(Messages.get(self, "sfx_mute"), function(box: any)
		SPDSettings.soundFx(not box:checked())
		J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
	end)
	self.chkMuteSFX:checked(not SPDSettings.soundFx())
	self:add(self.chkMuteSFX)

	if DeviceCompat.isiOS() then
		self.sep3 = separator()
		self:add(self.sep3)

		self.chkIgnoreSilent = checkBox(Messages.get(self, "ignore_silent"), function(box: any)
			SPDSettings.ignoreSilentMode(box:checked())
		end)
		self.chkIgnoreSilent:checked(SPDSettings.ignoreSilentMode())
		self:add(self.chkIgnoreSilent)
	elseif DeviceCompat.isDesktop() then
		self.sep3 = separator()
		self:add(self.sep3)

		self.chkMusicBG = checkBox(Messages.get(self, "music_bg"), function(box: any)
			SPDSettings.playMusicInBackground(box:checked())
		end)
		self.chkMusicBG:checked(SPDSettings.playMusicInBackground())
		self:add(self.chkMusicBG)
	end
end

function AudioTab:layout()
	local width = self._width
	local title, sep1, sep2 = self.title, self.sep1, self.sep2
	local optMusic, chkMusicMute, optSFX, chkMuteSFX = self.optMusic, self.chkMusicMute, self.optSFX, self.chkMuteSFX

	title:setPos(f32(width - title:width()) / 2, f32(self.y + GAP))
	sep1:size(width, 1)
	sep1.y = f32(title:bottom() + 3 * GAP)

	if width > 200 then
		optMusic:setRect(0, f32(sep1.y + 1 + GAP), width / 2 - 1, SLIDER_HEIGHT)
		chkMusicMute:setRect(0, f32(optMusic:bottom() + GAP), width / 2 - 1, BTN_HEIGHT)

		sep2:size(width, 1)
		sep2.y = sep1.y -- just have them overlap

		optSFX:setRect(f32(optMusic:right() + 2), f32(sep2.y + 1 + GAP), width / 2 - 1, SLIDER_HEIGHT)
		chkMuteSFX:setRect(f32(chkMusicMute:right() + 2), f32(optSFX:bottom() + GAP), width / 2 - 1, BTN_HEIGHT)
	else
		optMusic:setRect(0, f32(sep1.y + 1 + GAP), width, SLIDER_HEIGHT)
		chkMusicMute:setRect(0, f32(optMusic:bottom() + GAP), width, BTN_HEIGHT)

		sep2:size(width, 1)
		sep2.y = f32(chkMusicMute:bottom() + GAP)

		optSFX:setRect(0, f32(sep2.y + 1 + GAP), width, SLIDER_HEIGHT)
		chkMuteSFX:setRect(0, f32(optSFX:bottom() + GAP), width, BTN_HEIGHT)
	end

	self._height = chkMuteSFX:bottom()

	if self.chkIgnoreSilent ~= nil then
		self.sep3:size(width, 1)
		self.sep3.y = f32(chkMuteSFX:bottom() + GAP)

		self.chkIgnoreSilent:setRect(0, f32(self.sep3.y + 1 + GAP), width, BTN_HEIGHT)
		self._height = self.chkIgnoreSilent:bottom()
	elseif self.chkMusicBG ~= nil then
		self.sep3:size(width, 1)
		self.sep3.y = f32(chkMuteSFX:bottom() + GAP)

		self.chkMusicBG:setRect(0, f32(self.sep3.y + 1 + GAP), width, BTN_HEIGHT)
		self._height = self.chkMusicBG:bottom()
	end
end

-- ---------------- LangsTab ----------------

LangsTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSettings$LangsTab", J.Component)
WndSettings.LangsTab = LangsTab

LangsTab.COLS_P = 3
LangsTab.COLS_L = 6

LangsTab.BTN_HEIGHT = 11

-- Locale.getDefault(): the platform locale, in its Locale.toString() form (as SPDSettings reads it)
local function defaultLocale(): string
	local platform = J.Game.platform
	if platform ~= nil and platform.locale ~= nil then
		return platform:locale()
	end
	return "en"
end

-- the credits window the credits button opens
local function credits(tab: any, currLang: any)
	local PixelScene, Messages, Languages, Window = J.PixelScene, J.Messages, J.Languages, J.Window
	local reviewers = currLang:reviewers()
	local translators = currLang:translators()

	local totalCredits = 2 * reviewers.length + translators.length
	local totalTokens = 2 * totalCredits -- for spaces

	-- additional space for titles, and newline chars
	if reviewers.length > 0 then
		totalTokens += 6
	end
	totalTokens += 4

	local entries = J.JArray.new(totalTokens)
	local index = 0
	if reviewers.length > 0 then
		entries[0] = "_"
		entries[1] = Messages.titleCase(Messages.get(tab, "reviewers"))
		entries[2] = "_"
		entries[3] = "\n"
		index = 4
		for i = 0, reviewers.length - 1 do
			entries[index] = reviewers[i]
			if i < reviewers.length - 1 then
				entries[index] ..= ", "
			end
			entries[index + 1] = " "
			index += 2
		end
		entries[index] = "\n"
		entries[index + 1] = "\n"
		index += 2
	end

	entries[index] = "_"
	entries[index + 1] = Messages.titleCase(Messages.get(tab, "translators"))
	entries[index + 2] = "_"
	entries[index + 3] = "\n"
	index += 4

	-- reviewers are also shown as translators
	for i = 0, reviewers.length - 1 do
		entries[index] = reviewers[i]
		if i < reviewers.length - 1 or translators.length > 0 then
			entries[index] ..= ", "
		end
		entries[index + 1] = " "
		index += 2
	end

	for i = 0, translators.length - 1 do
		entries[index] = translators[i]
		if i < translators.length - 1 then
			entries[index] ..= ", "
		end
		entries[index + 1] = " "
		index += 2
	end

	local Chrome = J.Chrome
	local creditsWnd = Class.make(Window, 0, 0, Chrome.get(Chrome.Type.TOAST))

	local w = if PixelScene.landscape() then 120 else 80
	if totalCredits >= 25 then
		w = Jm.toInt(f32(w * f32(1.5)))
	end

	local title = PixelScene.renderTextBlock(9)
	title:text(Messages.titleCase(Messages.get(tab, "credits")), w)
	title:hardlight(Window.TITLE_COLOR)
	title:setPos(f32(w - title:width()) / 2, 0)
	creditsWnd:add(title)

	local text = PixelScene.renderTextBlock(7)
	text:maxWidth(w)
	if currLang == Languages.ARABIC then
		for i = 0, entries.length - 1 do
			entries[i] = J.ArabicUtils.convertTextBlockForDisplay(entries[i])
		end
		text.rightToLeft = true
	end

	text:tokens(entries)

	text:setPos(0, f32(title:bottom() + 4))
	creditsWnd:add(text)

	creditsWnd:resize(w, Jm.toInt(text:bottom()) + 2)
	J.ShatteredPixelDungeon.scene():addToFront(creditsWnd)
end

function LangsTab:createChildren()
	local PixelScene, Messages, Languages, SPDSettings = J.PixelScene, J.Messages, J.Languages, J.SPDSettings
	local CharSprite, RedButton, ShatteredPixelDungeon = J.CharSprite, J.RedButton, J.ShatteredPixelDungeon
	local Status = Languages.Status

	self.title = PixelScene.renderTextBlock(Messages.get(self, "title"), 9)
	self.title:hardlight(TITLE_COLOR())
	self:add(self.title)

	self.sep1 = separator()
	self:add(self.sep1)

	local langs = Class.make(J.ArrayList)
	for _, l in Languages.values() do
		langs:add(l)
	end

	local nativeLang = Languages.matchLocale(defaultLocale())
	langs:remove(nativeLang)
	-- move the native language to the top.
	langs:add(0, nativeLang)

	local currLang = Messages.lang()

	self.txtLangInfo = PixelScene.renderTextBlock(6)
	local info = "_" .. Messages.titleCase(currLang:nativeName()) .. "_ - "
	if currLang == Languages.ENGLISH then
		info ..= "This is the source language, written by the developer."
	elseif currLang:status() == Status.O_COMPLETE then
		info ..= Messages.get(self, "completed")
	elseif currLang:status() == Status.__UNREVIEW then
		info ..= Messages.get(self, "unreviewed")
	elseif currLang:status() == Status.X_UNFINISH then
		info ..= Messages.get(self, "unfinished")
	end
	self.txtLangInfo:text(info)

	if currLang:status() == Status.__UNREVIEW then
		self.txtLangInfo:setHightlighting(true, CharSprite.WARNING)
	elseif currLang:status() == Status.X_UNFINISH then
		self.txtLangInfo:setHightlighting(true, CharSprite.NEGATIVE)
	end
	self:add(self.txtLangInfo)

	self.sep2 = separator()
	self:add(self.sep2)

	self.lanBtns = J.JArray.new(langs:size())
	-- each button's own text colour, and the button whose language is on its way (Roblox only)
	local baseColors: { [number]: number } = {}
	local langsTab = self
	for i = 0, langs:size() - 1 do
		local langIndex = i
		local btn = anon(RedButton, {
			onClick = function(b: any)
				RedButton.onClick(b)
				-- a language other than English comes from the server on Roblox: the original's
				-- change runs once its text is here (at once when it already is), and only for
				-- the latest pick; until then that pick's button is lit as the current one is
				local waits = Messages.whenAvailable(langs:get(langIndex), function()
					Messages.setup(langs:get(langIndex))
					ShatteredPixelDungeon.seamlessResetScene({
						beforeCreate = function(_cb: any)
							SPDSettings.language(langs:get(langIndex))
							J.GameLog.wipe()
							J.Game.platform:resetGenerators()
						end,
						afterCreate = function(_cb: any)
							if langs:get(langIndex) == Languages.ARABIC then
								ShatteredPixelDungeon.runOnRenderThread(function()
									ShatteredPixelDungeon.scene():addToFront(Class.make(WndSettings.WndArabicWarn))
								end)
							end
						end,
					})
				end)
				if waits then
					local pending = langsTab.pendingLang
					if pending ~= nil and pending ~= langIndex then
						langsTab.lanBtns[pending]:textColor(baseColors[pending])
					end
					langsTab.pendingLang = langIndex
					b:textColor(TITLE_COLOR())
				end
			end,
		}, Messages.titleCase(langs:get(i):nativeName()), 6)
		baseColors[i] = 0xFFFFFF
		if currLang == langs:get(i) then
			baseColors[i] = TITLE_COLOR()
			btn:textColor(TITLE_COLOR())
		else
			local status = langs:get(i):status()
			if status == Status.X_UNFINISH then
				baseColors[i] = 0x888888
				btn:textColor(0x888888)
			elseif status == Status.__UNREVIEW then
				baseColors[i] = 0xBBBBBB
				btn:textColor(0xBBBBBB)
			end
		end
		self.lanBtns[i] = btn
		self:add(btn)
	end

	self.sep3 = separator()
	self:add(self.sep3)

	self.txtTranifex = PixelScene.renderTextBlock(5)
	self.txtTranifex:text(Messages.get(self, "transifex"))
	self:add(self.txtTranifex)

	if currLang ~= Languages.ENGLISH then
		local credText = Messages.titleCase(Messages.get(self, "credits"))
		local tab = self
		self.btnCredits = anon(RedButton, {
			onClick = function(b: any)
				RedButton.onClick(b)
				credits(tab, currLang)
			end,
		}, credText, if utf8.len(credText) > 9 then 6 else 9)
		self:add(self.btnCredits)
	end
end

function LangsTab:layout()
	local PixelScene = J.PixelScene
	local width = self._width
	local title, sep1, sep2, sep3 = self.title, self.sep1, self.sep2, self.sep3
	local BTN_HEIGHT_L = LangsTab.BTN_HEIGHT

	title:setPos(f32(width - title:width()) / 2, f32(self.y + GAP))
	sep1:size(width, 1)
	sep1.y = f32(title:bottom() + 3 * GAP)

	self.txtLangInfo:setPos(0, f32(sep1.y + 1 + GAP))
	self.txtLangInfo:maxWidth(Jm.toInt(width))

	self.y = f32(self.txtLangInfo:bottom() + 2 * GAP)
	local x = 0

	sep2:size(width, 1)
	sep2.y = self.y
	self.y = f32(self.y + 2)

	local cols = if PixelScene.landscape() then LangsTab.COLS_L else LangsTab.COLS_P
	local btnWidth = Jm.toInt(math.floor(f32(width - (cols - 1)) / cols))
	for _, btn in self.lanBtns do
		btn:setRect(x, self.y, btnWidth, BTN_HEIGHT_L)
		btn:setPos(x, self.y)
		x += btnWidth + 1
		if x + btnWidth > width then
			x = 0
			self.y = f32(self.y + BTN_HEIGHT_L + 1)
		end
	end
	if x > 0 then
		self.y = f32(self.y + BTN_HEIGHT_L + 1)
	end

	sep3:size(width, 1)
	sep3.y = self.y
	self.y = f32(self.y + 2)

	if self.btnCredits ~= nil then
		self.btnCredits:setSize(f32(self.btnCredits:reqWidth() + 2), 16)
		self.btnCredits:setPos(f32(width - self.btnCredits:width()), self.y)

		self.txtTranifex:setPos(0, self.y)
		self.txtTranifex:maxWidth(Jm.toInt(self.btnCredits:left()))

		self._height = f32(math.max(self.btnCredits:bottom(), self.txtTranifex:bottom()))
	else
		self.txtTranifex:setPos(0, self.y)
		self.txtTranifex:maxWidth(Jm.toInt(width))

		-- a float field: Component.bottom() is y + height in doubles here
		self._height = f32(self.txtTranifex:bottom())
	end
end

-- ---------------- WndArabicWarn ----------------

local WndArabicWarn =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSettings$WndArabicWarn", J.WndTitledMessage)
WndSettings.WndArabicWarn = WndArabicWarn
WndArabicWarn.__publicNoArgInit = true

-- The original's texts, which name it; this game's own (Rebrand.ON) name this game, from its own
-- bundle (src/shared/Rebrand), and show in every language as the original's do.
local ARABIC_TITLE = "دعم تجريبي للغة العربية!"
local ARABIC_BODY =
	"تدعم لعبة Shattered Pixel Dungeon الآن اللغة العربية! نظرًا لأن اللغة العربية لغة تُكتب من اليمين إلى اليسار، فقد كانت هناك حاجة إلى بعض وظائف عرض النصوص الجديدة لجعلها تعمل. يجب أن يعمل كل شيء في الغالب، ولكن يُرجى إبلاغي إذا واجهت أي مشاكل! يمكنك تغيير اللغة مرة أخرى إلى الإنجليزية في قائمة الإعدادات"
local ENGLISH_BODY =
	"_Experimental Arabic Support!_\n\nShattered Pixel Dungeon now supports Arabic! Because Arabic is a right-to-left language, some new text-rendering functionality was needed. Things should work for the most part, but please let me know if you encounter issues! You can switch the language back to English in the settings menu."

function WndArabicWarn:init()
	local WndTitledMessage, Icons, Messages = J.WndTitledMessage, J.Icons, J.Messages
	local own = J.Rebrand.ON
	WndTitledMessage.init(
		self,
		Icons.get(Icons.INFO),
		if own then Messages.get("roguelike.wndarabicwarn.title_ar") else ARABIC_TITLE,
		if own then Messages.get("roguelike.wndarabicwarn.body_ar") else ARABIC_BODY
	)

	local text = J.PixelScene.renderTextBlock(6)
	text:text(if own then Messages.get("roguelike.wndarabicwarn.body") else ENGLISH_BODY, self.width)
	text:setPos(0, f32(self.height + 2 * WndTitledMessage.GAP))
	self:add(text)

	self:resize(self.width, Jm.toInt(text:bottom()))
end

return WndSettings
