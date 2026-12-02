-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/ScrollPane.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `content` shares its name with content(): it is `_content` (docs/PORTING.md
-- section 9). PointerController is a non-static inner class: `ScrollPane.PointerController`,
-- marked Class.inner, made with its pane as the constructor's argument (Java's `ScrollPane.this`).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Component = J.Component
local ScrollPane = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ScrollPane", Component)

ScrollPane.THUMB_COLOR = 0xFF7b8073
ScrollPane.THUMB_ALPHA = Jm.f32(0.5)

function ScrollPane:init(content: any)
	Component.init(self)
	self.keyScroll = 0

	self._content = content
	self:addToBack(content)

	self._width = content:width()
	self._height = content:height()

	local Camera = J.Camera
	content._camera = Class.make(Camera, 0, 0, 1, 1, J.PixelScene.defaultZoom)
	Camera.add(content._camera)

	local pane = self
	local keyListener = {}
	function keyListener.onSignal(_listener: any, keyEvent: any): boolean
		local KeyBindings, SPDAction, GameMath = J.KeyBindings, J.SPDAction, J.GameMath
		local action = KeyBindings.getActionForKey(keyEvent)
		if action == SPDAction.ZOOM_IN then
			if keyEvent.pressed then
				pane.keyScroll += 1
			else
				pane.keyScroll -= 1
			end
			pane.keyScroll = GameMath.gate(-1, pane.keyScroll, 1)
			return true
		elseif action == SPDAction.ZOOM_OUT then
			if keyEvent.pressed then
				pane.keyScroll -= 1
			else
				pane.keyScroll += 1
			end
			pane.keyScroll = GameMath.gate(-1, pane.keyScroll, 1)
			return true
		end
		return false
	end
	self.keyListener = keyListener
	J.KeyEvent.addKeyListener(keyListener)
end

function ScrollPane:destroy()
	Component.destroy(self)
	J.Camera.remove(self._content._camera)
	J.KeyEvent.removeKeyListener(self.keyListener)
end

local function clampScroll(pane: any, c: any)
	local content = pane._content
	if c.scroll.x + pane._width > content:width() then
		c.scroll.x = content:width() - pane._width
	end
	if c.scroll.x < 0 then
		c.scroll.x = 0
	end
	if c.scroll.y + pane._height > content:height() then
		c.scroll.y = content:height() - pane._height
	end
	if c.scroll.y < 0 then
		c.scroll.y = 0
	end
end

function ScrollPane:scrollTo(x: number, y: number)
	local c = self._content._camera
	c.scroll:set(x, y)
	clampScroll(self, c)
	self.thumb.y = self.y + self._height * c.scroll.y / self._content:height()
end

function ScrollPane:update()
	Component.update(self)
	if self.keyScroll ~= 0 then
		local scroll = self._content._camera.scroll
		self:scrollTo(scroll.x, scroll.y + (self.keyScroll * 150 * J.Game.elapsed))
	end
end

function ScrollPane:createChildren()
	self.controller = Class.make(ScrollPane.PointerController, self)
	self:add(self.controller)

	self.thumb = Class.make(J.ColorBlock, 1, 1, ScrollPane.THUMB_COLOR)
	self.thumb.am = ScrollPane.THUMB_ALPHA
	self:add(self.thumb)
end

function ScrollPane:layout()
	local content, controller, thumb = self._content, self.controller, self.thumb
	content:setPos(0, 0)
	controller.x = self.x
	controller.y = self.y
	controller._width = self._width
	controller._height = self._height

	local p = self:camera():cameraToScreen(self.x, self.y)
	local cs = content._camera
	cs.x = p.x
	cs.y = p.y
	cs:resize(Jm.toInt(self._width), Jm.toInt(self._height))

	thumb.visible = self._height < content:height()
	if thumb.visible then
		thumb.scale:set(2, self._height * self._height / content:height())
		thumb.x = self:right() - thumb:width()
		thumb.y = self.y + self._height * content._camera.scroll.y / content:height()
	end
end

function ScrollPane:content(): any
	return self._content
end

-- TODO might be nice to have pointer down and up here too!
-- this would allow sub-elements to behave more like real buttons
function ScrollPane:onClick(_x: number, _y: number) end

-- ---------- PointerController ----------

local PointerController =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ScrollPane$PointerController", J.ScrollArea))
ScrollPane.PointerController = PointerController

function PointerController:init(pane: any)
	J.ScrollArea.init(self, 0, 0, 0, 0)
	self.pane = pane
	self.dragThreshold = J.PixelScene.defaultZoom * 8
	self.dragging = false
	self.lastPos = Class.make(J.PointF)
end

function PointerController:onScroll(event: any)
	local newPt = Class.make(J.PointF, self.lastPos)
	newPt.y -= event.amount * self.pane._content._camera:zoom() * 10
	self:scroll(newPt)
	self.dragging = false
end

function PointerController:onPointerUp(event: any)
	if event == self.curEvent and self.dragging then
		self.dragging = false
		self.pane.thumb.am = ScrollPane.THUMB_ALPHA
		self.curEvent = nil -- cancel here so onClick is skipped
	end
end

function PointerController:onClick(event: any)
	local p = self.pane._content._camera:screenToCamera(Jm.toInt(event.current.x), Jm.toInt(event.current.y))
	self.pane:onClick(p.x, p.y)
end

function PointerController:onDrag(event: any)
	if self.dragging then
		self:scroll(event.current)
	elseif J.PointF.distance(event.current, event.start) > self.dragThreshold then
		self.dragging = true
		self.lastPos:set(event.current)
		self.pane.thumb.am = 1
	end
end

function PointerController:scroll(current: any)
	local pane = self.pane
	local c = pane._content._camera

	c:shift(J.PointF.diff(self.lastPos, current):invScale(c:zoom()))
	clampScroll(pane, c)

	pane.thumb.y = pane.y + pane._height * c.scroll.y / pane._content:height()

	self.lastPos:set(current)
end

return ScrollPane
