-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Window.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A modal window: a full-screen blocker, a shadow, a chrome and a camera of its own at the UI zoom,
-- centred in the safe area. Its `width`/`height` are plain fields (Group has no width()); its camera
-- is Gizmo's `_camera` (docs/PORTING.md section 9). The anonymous blocker is a PointerArea with
-- onClick assigned. `new Window()`, `(w, h)` and `(w, h, chrome)` are one init; `offset(Point)` and
-- `offset(x, y)` one `offset`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Group = J.Group
local Window = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Window", Group)
Class.implements(Window, J.Signal.Listener)
-- public Window(): PixelScene.restoreWindows can make it again (a subclass says so for itself)
Window.__publicNoArgInit = true

Window.WHITE = 0xFFFFFF
Window.TITLE_COLOR = 0xFFFF44
Window.SHPX_COLOR = 0x33BB33

function Window:init(w: number?, h: number?, ch: any?)
	local Chrome = J.Chrome
	local width: number = w or 0
	local height: number = h or 0
	local chrome: any = ch or Chrome.get(Chrome.Type.WINDOW)

	Group.init(self)

	self.xOffset = 0
	self.yOffset = 0

	local PixelScene, Camera, Game = J.PixelScene, J.Camera, J.Game
	local uiCamera = PixelScene.uiCamera

	local window = self
	local blocker = Class.make(J.PointerArea, 0, 0, uiCamera.width, uiCamera.height)
	function blocker.onClick(_area: any, event: any)
		if
			window.parent ~= nil
			and not window.chrome:overlapsScreenPoint(Jm.toInt(event.current.x), Jm.toInt(event.current.y))
		then
			window:onBackPressed()
		end
	end
	self.blocker = blocker
	blocker._camera = uiCamera
	self:add(blocker)

	self.chrome = chrome

	self.width = width
	self.height = height

	local shadow = Class.make(J.ShadowBox)
	self.shadow = shadow
	shadow.am = 0.5
	shadow._camera = if uiCamera.visible then uiCamera else Camera.main
	self:add(shadow)

	chrome.x = -chrome:marginLeft()
	chrome.y = -chrome:marginTop()
	chrome:size(width - chrome.x + chrome:marginRight(), height - chrome.y + chrome:marginBottom())
	self:add(chrome)

	local insets = Game.platform:getSafeInsets(J.PlatformSupport.INSET_BLK)
	local screenW = Jm.toInt(Game.width - insets.left - insets.right)
	local screenH = Jm.toInt(Game.height - insets.top - insets.bottom)

	local camera = Class.make(Camera, 0, 0, Jm.toInt(chrome._width), Jm.toInt(chrome._height), PixelScene.defaultZoom)
	self._camera = camera
	camera.x = Jm.toInt(insets.left + (screenW - camera.width * camera:zoom()) / 2)
	camera.y = Jm.toInt(insets.top + (screenH - camera.height * camera:zoom()) / 2)
	camera.y -= self.yOffset * camera:zoom()
	camera.scroll:set(chrome.x, chrome.y)
	Camera.add(camera)

	shadow:boxRect(camera.x / camera:zoom(), camera.y / camera:zoom(), chrome:width(), chrome._height)

	J.KeyEvent.addKeyListener(self)
end

function Window:resize(w: number, h: number)
	self.width = w
	self.height = h

	local chrome, camera, Game = self.chrome, self._camera, J.Game
	chrome:size(self.width + chrome:marginHor(), self.height + chrome:marginVer())

	camera:resize(Jm.toInt(chrome._width), Jm.toInt(chrome._height))

	local insets = Game.platform:getSafeInsets(J.PlatformSupport.INSET_BLK)
	local screenW = Jm.toInt(Game.width - insets.left - insets.right)
	local screenH = Jm.toInt(Game.height - insets.top - insets.bottom)

	-- camera.x is an int: each compound assignment casts back
	camera.x = Jm.idiv(Jm.toInt(screenW - camera:screenWidth()), 2)
	camera.x = Jm.toInt(camera.x + insets.left)
	camera.x = Jm.toInt(camera.x + self.xOffset * camera:zoom())

	camera.y = Jm.idiv(Jm.toInt(screenH - camera:screenHeight()), 2)
	camera.y = Jm.toInt(camera.y + insets.top)
	camera.y = Jm.toInt(camera.y + self.yOffset * camera:zoom())

	self.shadow:boxRect(camera.x / camera:zoom(), camera.y / camera:zoom(), chrome:width(), chrome._height)
end

function Window:getOffset(): any
	return Class.make(J.Point, self.xOffset, self.yOffset)
end

-- offset(Point) and offset(int xOffset, int yOffset)
-- windows with scroll panes will likely need to override this and refresh them when offset changes
function Window:offset(xOffset: any, yOffset: number?)
	if yOffset == nil then
		self:offset(xOffset.x, xOffset.y)
		return
	end
	local camera = self._camera
	camera.x = Jm.toInt(camera.x - self.xOffset * camera:zoom())
	self.xOffset = xOffset
	camera.x = Jm.toInt(camera.x + xOffset * camera:zoom())

	camera.y = Jm.toInt(camera.y - self.yOffset * camera:zoom())
	self.yOffset = yOffset
	camera.y = Jm.toInt(camera.y + yOffset * camera:zoom())

	self.shadow:boxRect(camera.x / camera:zoom(), camera.y / camera:zoom(), self.chrome:width(), self.chrome._height)
end

-- ensures the window, with offset, does not go beyond a given margin
function Window:boundOffsetWithMargin(margin: number)
	local camera = self._camera
	local x = camera.x / camera:zoom()
	local y = camera.y / camera:zoom()

	local PixelScene = J.PixelScene
	local sceneCam = if PixelScene.uiCamera.visible then PixelScene.uiCamera else J.Camera.main

	local newXOfs = self.xOffset
	if newXOfs ~= 0 then
		if x < margin then
			newXOfs = Jm.toInt(newXOfs + (margin - x))
		elseif x + camera.width > sceneCam.width - margin then
			newXOfs = Jm.toInt(newXOfs + ((sceneCam.width - margin) - (x + camera.width)))
		end
	end

	local newYOfs = self.yOffset
	if newYOfs ~= 0 then
		if y < margin then
			newYOfs = Jm.toInt(newYOfs + (margin - y))
		elseif y + camera.height > sceneCam.height - margin then
			newYOfs = Jm.toInt(newYOfs + ((sceneCam.height - margin) - (y + camera.height)))
		end
	end

	self:offset(newXOfs, newYOfs)
end

function Window:hide()
	if self.parent ~= nil then
		self.parent:erase(self)
	end
	self:destroy()
end

function Window:destroy()
	Group.destroy(self)

	J.Camera.remove(self._camera)
	J.KeyEvent.removeKeyListener(self)
end

function Window:onSignal(event: any): boolean
	if event.pressed then
		local KeyBindings, SPDAction = J.KeyBindings, J.SPDAction
		if
			KeyBindings.getActionForKey(event) == SPDAction.BACK
			or KeyBindings.getActionForKey(event) == SPDAction.WAIT
		then
			self:onBackPressed()
		end
	end

	return true
end

function Window:onBackPressed()
	self:hide()
end

return Window
