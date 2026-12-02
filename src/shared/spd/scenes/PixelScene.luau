-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/PixelScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The base of every scene: the pixel zoom rules, Camera.main and uiCamera, the pixel font, text
-- blocks, align() and the fade-in. Differences, each in docs/PORTING.md section 9:
-- - defaultZoom is clamped to 8 after the original's rules: the fonts are baked for zooms 2 to 8
--   (src/shared/Gfx/Fonts.luau), and the original's rules give more only on screens above 2160
--   device pixels in both directions at density 1.
-- - `align(float)`, `align(Camera, float)`, `align(Visual)` and `align(Component)` are one `align`,
--   told apart by the arguments; `fadeIn()` and `fadeIn(color, light)` one `fadeIn`.
-- - shake() asks Camera.main as the original does (a headless caller without a camera fails, as in
--   Java).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Scene = J.Scene
local PixelScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene", Scene)

-- Minimum virtual display size for mobile portrait orientation
PixelScene.MIN_WIDTH_P = 135
PixelScene.MIN_HEIGHT_P = 225

-- Minimum virtual display size for mobile landscape orientation
PixelScene.MIN_WIDTH_L = 240
PixelScene.MIN_HEIGHT_L = 160

-- Minimum virtual display size for full desktop UI (landscape only)
PixelScene.MIN_WIDTH_FULL = 360
PixelScene.MIN_HEIGHT_FULL = 200

-- the largest zoom the baked fonts have
PixelScene.MAX_BAKED_ZOOM = 8

PixelScene.defaultZoom = 0
PixelScene.maxDefaultZoom = 0
PixelScene.minZoom = 0
PixelScene.maxZoom = 0

PixelScene.uiCamera = nil :: any

-- stylized 3x5 bitmapped pixel font. Only latin characters supported.
PixelScene.pixelFont = nil :: any

PixelScene.noFade = false

function PixelScene:init()
	Scene.init(self)
	self.inGameScene = false
	self.fullscreenListener = nil
	self.cursor = nil
end

local PixelCamera: any = nil
local Fader: any = nil

function PixelScene:create()
	Scene.create(self)

	J.GameScene.scene = nil

	-- flush the texture cache whenever moving from ingame to menu, helps reduce memory load
	if not self.inGameScene and J.InterlevelScene.lastRegion ~= -1 then
		J.InterlevelScene.lastRegion = -1
		J.TextureCache.clear()
		J.TitleBackground.reset()
		-- good time to clear holiday cache as well
		J.Holiday.clearCachedHoliday()
	end

	local SPDSettings, Game = J.SPDSettings, J.Game
	local minWidth, minHeight, scaleFactor
	if SPDSettings.interfaceSize() > 0 then
		minWidth = PixelScene.MIN_WIDTH_FULL
		minHeight = PixelScene.MIN_HEIGHT_FULL
		scaleFactor = f32(3.75)
	elseif PixelScene.landscape() then
		minWidth = PixelScene.MIN_WIDTH_L
		minHeight = PixelScene.MIN_HEIGHT_L
		scaleFactor = f32(2.5)
	else
		minWidth = PixelScene.MIN_WIDTH_P
		minHeight = PixelScene.MIN_HEIGHT_P
		scaleFactor = f32(2.5)
	end

	-- TODO all insets? or just blockers?
	local insets = Game.platform:getSafeInsets(J.PlatformSupport.INSET_ALL)

	local w = f32(Game.width - insets.left - insets.right)
	local h = f32(Game.height - insets.top - insets.bottom)

	PixelScene.maxDefaultZoom = Jm.toInt(math.min(f32(w / minWidth), f32(h / minHeight)))
	PixelScene.maxDefaultZoom = math.max(2, PixelScene.maxDefaultZoom)
	PixelScene.defaultZoom = SPDSettings.scale()

	if
		PixelScene.defaultZoom < math.ceil(f32(Game.density * 2))
		or PixelScene.defaultZoom > PixelScene.maxDefaultZoom
	then
		PixelScene.defaultZoom = Jm.toInt(
			J.GameMath.gate(2, Jm.toInt(math.ceil(f32(Game.density * scaleFactor))), PixelScene.maxDefaultZoom)
		)

		if SPDSettings.interfaceSize() > 0 and PixelScene.defaultZoom < (PixelScene.maxDefaultZoom + 1) // 2 then
			PixelScene.defaultZoom = (PixelScene.maxDefaultZoom + 1) // 2
		end
	end
	-- the fonts are baked up to zoom 8
	PixelScene.defaultZoom = math.min(PixelScene.defaultZoom, PixelScene.MAX_BAKED_ZOOM)

	PixelScene.minZoom = 1
	PixelScene.maxZoom = PixelScene.defaultZoom * 2

	local Camera = J.Camera
	Camera.reset(Class.make(PixelCamera, PixelScene.defaultZoom))

	local uiZoom = PixelScene.defaultZoom
	PixelScene.uiCamera = Camera.createFullscreen(uiZoom)
	Camera.add(PixelScene.uiCamera)

	-- 3x5 (6)
	local BitmapText = J.BitmapText
	PixelScene.pixelFont = BitmapText.Font.colorMarked(
		J.TextureCache.get(J.Assets.Fonts.PIXELFONT),
		0x00000000,
		BitmapText.Font.LATIN_FULL
	)
	PixelScene.pixelFont.baseLine = 6
	PixelScene.pixelFont.tracking = -1

	-- set up the texture size which rendered text will use for any new glyphs.
	local renderedTextPageSize
	if PixelScene.defaultZoom <= 3 then
		renderedTextPageSize = 256
	elseif PixelScene.defaultZoom <= 8 then
		renderedTextPageSize = 512
	else
		renderedTextPageSize = 1024
	end
	-- asian languages have many more unique characters, so increase texture size to anticipate that
	local Messages, Languages = J.Messages, J.Languages
	local lang = Messages.lang()
	if
		lang == Languages.CHI_SMPL
		or lang == Languages.CHI_TRAD
		or lang == Languages.KOREAN
		or lang == Languages.JAPANESE
	then
		renderedTextPageSize *= 2
	end
	Game.platform:setupFontGenerators(renderedTextPageSize, SPDSettings.systemFont())

	J.Tooltip.resetLastUsedTime()

	J.Cursor.setCustomCursor(J.Cursor.Type.DEFAULT, PixelScene.defaultZoom)

	-- 0.8/0.91/1/1.11/1.25
	J.NoosaScript.brightnessMulti = f32(1 / f32(1 - f32(SPDSettings.brightness() / f32(10))))
end

local function cursorCaptured(): boolean
	return J.Cursor.isCursorCaptured()
end

function PixelScene:update()
	local DeviceCompat, KeyEvent, GdxInput = J.DeviceCompat, J.KeyEvent, J.GdxInput
	-- we create this here so that it is last in the scene
	if DeviceCompat.isDesktop() and self.fullscreenListener == nil then
		local listener = { alt = false, enter = false }
		function listener.onSignal(l: any, keyEvent: any): boolean
			-- we don't use keybindings for these as we want the user to be able to
			-- bind these keys to other actions when pressed individually
			if keyEvent.code == GdxInput.Keys.ALT_RIGHT then
				l.alt = keyEvent.pressed
			elseif keyEvent.code == GdxInput.Keys.ENTER then
				l.enter = keyEvent.pressed
			end

			if l.alt and l.enter then
				local SPDSettings = J.SPDSettings
				SPDSettings.fullscreen(not SPDSettings.fullscreen())
				return true
			end

			return false
		end
		self.fullscreenListener = listener
		KeyEvent.addKeyListener(listener)
	end

	Scene.update(self)
	-- 20% deadzone
	if not cursorCaptured() then
		local ControllerHandler, Camera, Game = J.ControllerHandler, J.Camera, J.Game
		local stick = ControllerHandler.rightStickPosition
		if math.abs(stick.x) >= f32(0.2) or math.abs(stick.y) >= f32(0.2) then
			if not ControllerHandler.controllerPointerActive() then
				ControllerHandler.setControllerPointer(true)
			end

			local sensitivity = J.SPDSettings.controllerPointerSensitivity() * 100

			-- cursor moves 100xsens scaled pixels per second at full speed
			-- 35x at 50% movement, ~9x at 20% deadzone threshold
			local xMove = f32(math.abs(stick.x) ^ 1.5)
			if stick.x < 0 then
				xMove = -xMove
			end

			local yMove = f32(math.abs(stick.y) ^ 1.5)
			if stick.y < 0 then
				yMove = -yMove
			end

			local virtualCursorPos = ControllerHandler.getControllerPointerPos()
			virtualCursorPos.x += PixelScene.defaultZoom * sensitivity * Game.elapsed * xMove
			virtualCursorPos.y += PixelScene.defaultZoom * sensitivity * Game.elapsed * yMove

			local cameraShift = Class.make(J.PointF)
			local main = Camera.main

			if virtualCursorPos.x < 0 then
				cameraShift.x = virtualCursorPos.x
				virtualCursorPos.x = 0
			elseif virtualCursorPos.x > main:screenWidth() then
				cameraShift.x = (virtualCursorPos.x - main:screenWidth())
				virtualCursorPos.x = main:screenWidth()
			end

			if virtualCursorPos.y < 0 then
				cameraShift.y = virtualCursorPos.y
				virtualCursorPos.y = 0
			elseif virtualCursorPos.y > main:screenHeight() then
				cameraShift.y = (virtualCursorPos.y - main:screenHeight())
				virtualCursorPos.y = main:screenHeight()
			end

			cameraShift:invScale(main:zoom())
			cameraShift.x *= main.edgeScroll.x
			cameraShift.y *= main.edgeScroll.y
			if cameraShift:length() > 0 then
				main:shift(cameraShift)
			end
			ControllerHandler.updateControllerPointer(virtualCursorPos, true)
		end
	end
end

function PixelScene:draw()
	Scene.draw(self)

	-- cursor is separate from the rest of the scene, always appears above
	local ControllerHandler = J.ControllerHandler
	if ControllerHandler.controllerPointerActive() then
		if self.cursor == nil then
			self.cursor = Class.make(J.Image, J.Cursor.Type.CONTROLLER.file)
		end

		local cursor = self.cursor
		local virtualCursorPos = ControllerHandler.getControllerPointerPos()
		cursor.x = (virtualCursorPos.x / PixelScene.defaultZoom) - cursor:width() / 2
		cursor.y = (virtualCursorPos.y / PixelScene.defaultZoom) - cursor:height() / 2
		cursor._camera = PixelScene.uiCamera
		PixelScene.align(cursor)
		cursor:draw()
	end
end

-- this system only preserves windows with a public zero-arg constructor
local savedWindows = Class.make(J.ArrayList)
local savedClass: any = nil

-- An anonymous subclass (`new WndOptions(...){ onSelect }`) is in the port an object of its
-- superclass with the overriding methods on it (PORTING.md section 3). Its Java class has no public
-- constructor, so reflection cannot make it again: it is marked here and never restored.
local ANONYMOUS = {}

local function classOf(g: any): any
	local cls = Class.of(g)
	for k, v in pairs(g) do
		if type(v) == "function" and type(cls[k]) == "function" then
			return ANONYMOUS
		end
	end
	return cls
end

-- Reflection.newInstanceUnhandled(w): libGDX makes only a class with a public zero-arg
-- constructor and throws for the others (WndMessage(String), WndOptions(...)). A window class
-- whose original has one says so with `__publicNoArgInit = true` on the class itself (Window,
-- WndGame, WndHero, WndSettings, ...); a subclass does not inherit it.
local function newWindow(w: any): any
	if w == ANONYMOUS or rawget(w, "__publicNoArgInit") ~= true then
		Jm.throw("ReflectionException", "Could not instantiate instance of class: " .. tostring(w.__fullName))
	end
	return J.Reflection.newInstanceUnhandled(w)
end

function PixelScene:saveWindows()
	if self.members == nil then
		return
	end

	savedWindows:clear()
	savedClass = Class.of(self)
	for _, g in self.members:toArray() do
		if Class.isA(g, J.Window) then
			savedWindows:add(classOf(g))
		end
	end
end

function PixelScene:restoreWindows()
	if Class.of(self) == savedClass then
		for _, w in savedWindows do
			-- just eat the exception
			pcall(function()
				self:add(newWindow(w))
			end)
		end
	end
	savedWindows:clear()
end

function PixelScene:destroy()
	Scene.destroy(self)
	J.PointerEvent.clearListeners()
	if self.fullscreenListener ~= nil then
		J.KeyEvent.removeKeyListener(self.fullscreenListener)
	end
	if self.cursor ~= nil then
		self.cursor:destroy()
	end
end

function PixelScene.landscape(): boolean
	local Game = J.Game
	return J.SPDSettings.interfaceSize() > 0 or Game.width > Game.height
end

-- renderTextBlock(int size) and renderTextBlock(String text, int size)
function PixelScene.renderTextBlock(a: any, b: number?): any
	if b == nil then
		return PixelScene.renderTextBlock("", a)
	end
	-- some systems (macOS mainly) require this back buffer check to ensure
	-- that we're working with real pixels, not logical ones
	local scale = J.DeviceCompat.getRealPixelScaleX()
	local zoom = Jm.round(f32(PixelScene.defaultZoom * scale))
	local result = Class.make(J.RenderedTextBlock, a, b * zoom)
	result:zoom(f32(1 / zoom))
	return result
end

-- These methods align UI elements to device pixels.
-- e.g. if we have a scale of 3x then valid positions are #.0, #.33, #.67
-- align(float pos), align(Camera camera, float pos), align(Visual v), align(Component c)
function PixelScene.align(a: any, b: number?): any
	if b ~= nil then
		local zoom = a:zoom()
		return f32(Jm.round(f32(b * zoom)) / zoom)
	elseif type(a) == "number" then
		local zoom = PixelScene.defaultZoom
		return f32(Jm.round(f32(a * zoom)) / zoom)
	elseif Class.isA(a, J.Component) then
		a:setPos(PixelScene.align(a:left()), PixelScene.align(a:top()))
		return nil
	end
	a.x = PixelScene.align(a.x)
	a.y = PixelScene.align(a.y)
	return nil
end

-- fadeIn() and fadeIn(int color, boolean light)
function PixelScene:fadeIn(color: number?, light: boolean?)
	if color == nil then
		if PixelScene.noFade then
			PixelScene.noFade = false
		else
			self:fadeIn(0xFF000000, false)
		end
		return
	end
	self:add(Class.make(Fader, color, light))
end

function PixelScene.showBadge(badge: any)
	local Game = J.Game
	Game.runOnRenderThread(function()
		local s = Game.scene()
		if s ~= nil then
			local BadgeBanner, Camera = J.BadgeBanner, J.Camera
			local uiCamera = PixelScene.uiCamera
			local banner = BadgeBanner.show(badge.image)
			s:add(banner)
			local offset = Camera.main.centerOffset.y

			local left = Jm.idiv(uiCamera.width, 2) - Jm.idiv(BadgeBanner.SIZE, 2)
			left -= (BadgeBanner.SIZE * BadgeBanner.DEFAULT_SCALE * (BadgeBanner.showing:size() - 1)) // 2
			for i = 0, BadgeBanner.showing:size() - 1 do
				banner = BadgeBanner.showing:get(i)
				banner._camera = uiCamera
				banner.x = PixelScene.align(banner._camera, left)
				banner.y = PixelScene.align(
					uiCamera,
					(uiCamera.height - banner._height) / 2 - banner._height / 2 - 16 - offset
				)
				left += BadgeBanner.SIZE * BadgeBanner.DEFAULT_SCALE
			end

			local WndJournal = J.WndJournal
			WndJournal.last_index = 4
			WndJournal.BadgesTab.global = badge.type ~= J.Badges.BadgeType.LOCAL
		end
	end)
end

function PixelScene.shake(magnitude: number, duration: number)
	magnitude *= J.SPDSettings.screenShake()
	J.Camera.main:shake(magnitude, duration)
end

-- returns insets for the common case of all on top/bottom and only blocking on left/right
-- plus scaled to pixel zoom
function PixelScene:getCommonInsets(): any
	local Game, PlatformSupport = J.Game, J.PlatformSupport
	local all = Game.platform:getSafeInsets(PlatformSupport.INSET_ALL)
	local blocking = Game.platform:getSafeInsets(PlatformSupport.INSET_BLK)

	all.left = blocking.left
	all.right = blocking.right

	return all:scale(f32(1 / PixelScene.defaultZoom))
end

-- ---------- Fader ----------

local FADE_TIME = 1

Fader = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene$Fader", J.ColorBlock)
PixelScene.Fader = Fader
Fader.INSTANCE = nil :: any

function Fader:init(color: number, light: boolean)
	local uiCamera = PixelScene.uiCamera
	J.ColorBlock.init(self, uiCamera.width, uiCamera.height, color)

	self.light = light

	self._camera = uiCamera

	self:alpha(1)
	self.time = FADE_TIME

	if Fader.INSTANCE ~= nil then
		Fader.INSTANCE:killAndErase()
	end
	Fader.INSTANCE = self
end

function Fader:update()
	J.ColorBlock.update(self)

	self.time -= J.Game.elapsed
	if self.time <= 0 then
		self:alpha(0)
		self.parent:remove(self)
		self:destroy()
		if Fader.INSTANCE == self then
			Fader.INSTANCE = nil
		end
	else
		self:alpha(self.time / FADE_TIME)
	end
end

function Fader:draw()
	if self.light then
		local Blending = J.Blending
		Blending.setLightMode()
		J.ColorBlock.draw(self)
		Blending.setNormalMode()
	else
		J.ColorBlock.draw(self)
	end
end

-- ---------- PixelCamera ----------

PixelCamera = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene$PixelCamera", J.Camera)
PixelScene.PixelCamera = PixelCamera

function PixelCamera:init(zoom: number)
	local Game = J.Game
	J.Camera.init(
		self,
		Jm.idiv(Jm.toInt(Game.width - math.ceil(Game.width / zoom) * zoom), 2),
		Jm.idiv(Jm.toInt(Game.height - math.ceil(Game.height / zoom) * zoom), 2),
		Jm.toInt(math.ceil(Game.width / zoom)),
		Jm.toInt(math.ceil(Game.height / zoom)),
		zoom
	)
	self.fullScreen = true
end

function PixelCamera:updateMatrix()
	local Camera = J.Camera
	local zoom = self:zoom()
	local sx = PixelScene.align(self, self.scroll.x + self.shakeX)
	local sy = PixelScene.align(self, self.scroll.y + self.shakeY)

	local matrix = self.matrix
	matrix[0] = zoom * Camera.invW2
	matrix[5] = -zoom * Camera.invH2

	matrix[12] = -1 + self.x * Camera.invW2 - sx * matrix[0]
	matrix[13] = 1 - self.y * Camera.invH2 - sy * matrix[5]
end

return PixelScene
