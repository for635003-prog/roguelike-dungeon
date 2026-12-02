-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/RadialMenu.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The selector is an anonymous Button (Class.makeWith, docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Window = J.Window
local RadialMenu = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.RadialMenu", Window)

local function cursorDelta(): any
	return J.Cursor.getCursorDelta()
end

local function captureCursor(value: boolean)
	J.Cursor.captureCursor(value)
end

local function getBGTexture(size: number, inner: boolean): any
	local Image, RADIAL_MENU = J.Image, J.Assets.Interfaces.RADIAL_MENU
	if size >= 200 then
		if not inner then
			return Class.make(Image, RADIAL_MENU, 0, 0, 200, 200)
		else
			return Class.make(Image, RADIAL_MENU, 340, 0, 120, 120)
		end
	else
		if not inner then
			return Class.make(Image, RADIAL_MENU, 200, 0, 140, 140)
		else
			return Class.make(Image, RADIAL_MENU, 340, 120, 90, 90)
		end
	end
end

-- RadialMenu(String title, String desc, String[] optionTexts, Image[] optionIcons)
function RadialMenu:init(title: string, desc: string, optionTexts: any, optionIcons: any)
	local Chrome, SPDSettings, Game, PixelScene, PointF = J.Chrome, J.SPDSettings, J.Game, J.PixelScene, J.PointF
	Window.init(self, 0, 0, Chrome.get(Chrome.Type.BLANK))
	self.selectedIdx = -1
	--the mouse has a hidden position in a 20-pixel radius circle, helps make selection feel more natural
	self.mousePos = Class.make(PointF)
	self.first = true --ignore the first mouse input as it's caused by hiding mouse
	self.targetAngle = 0

	self:remove(self.shadow)

	local size = if SPDSettings.interfaceSize() == 0 then 140 else 200
	self:resize(Game.width, Game.height)
	self.slots = optionTexts.length
	local slots = self.slots
	self.center = Class.make(PointF, J.Jm.idiv(self.width, 2), J.Jm.idiv(self.height, 2))
	local center = self.center
	local length = if SPDSettings.interfaceSize() == 0 then 57 else 80

	local selectionArc = Class.make(J.CircleArc, J.Jm.idiv(120, slots), J.Jm.idiv(size, 2) - 1)
	self.selectionArc = selectionArc
	selectionArc:color(0xFFFFFF, false)
	selectionArc:alpha(f32(0.6))
	selectionArc:setSweep(f32(1 / slots))
	selectionArc:point(center)
	selectionArc.visible = false
	self:add(selectionArc)

	local outerBG = getBGTexture(size, false)
	outerBG.x = (self.width - outerBG._width) / 2
	outerBG.y = (self.height - outerBG._height) / 2
	PixelScene.align(outerBG)
	self:add(outerBG)

	self.texts = optionTexts
	self.icons = optionIcons
	for i = 0, slots - 1 do
		local iconCenter = Class.make(PointF):polar(f32(f32(f32(PointF.PI2 / slots) * i) - f32(PointF.PI / 2)), length)
		iconCenter:offset(center)
		local icon = optionIcons[i]
		icon.x = iconCenter.x - icon:width() / 2
		icon.y = iconCenter.y - icon:height() / 2
		PixelScene.align(icon)
		icon:alpha(f32(0.4))
		self:add(icon)

		local sep = Class.make(J.ColorBlock, J.Jm.idiv(size, 2) - 2, 1, 0xFF000000)
		sep.x = center.x
		sep.y = center.y
		sep.angle = f32(f32(f32(f32(360 / slots) * i) + f32(selectionArc:getSweep() * 180)) - 90)
		self:addToFront(sep)
	end

	local innerBG = getBGTexture(size, true)
	innerBG.x = (self.width - innerBG._width) / 2
	innerBG.y = (self.height - innerBG._height) / 2
	PixelScene.align(innerBG)
	self:add(innerBG)

	local RenderedTextBlock = J.RenderedTextBlock
	local descTxt = PixelScene.renderTextBlock(desc, 6)
	self.descTxt = descTxt
	descTxt:align(RenderedTextBlock.CENTER_ALIGN)
	descTxt:maxWidth(if SPDSettings.interfaceSize() == 0 then 80 else 100)
	descTxt:setPos(center.x - descTxt:width() / 2, center.y - descTxt:height() / 4)
	self:add(descTxt)

	local titleTxt = PixelScene.renderTextBlock(title, 9)
	self.titleTxt = titleTxt
	titleTxt:setPos(center.x - titleTxt:width() / 2, descTxt:top() - titleTxt:height() - 6)
	PixelScene.align(titleTxt)
	titleTxt:hardlight(Window.TITLE_COLOR)
	self:add(titleTxt)

	captureCursor(true)

	local menu = self
	local selector = Class.makeWith(J.Button, {
		onClick = function(button: any)
			J.Button.onClick(button)
			if menu.selectedIdx ~= -1 then
				menu:hide()
				menu:onSelect(menu.selectedIdx, false)
			end
		end,
		onLongClick = function(_button: any): boolean
			if menu.selectedIdx ~= -1 then
				menu:hide()
				menu:onSelect(menu.selectedIdx, true)
			end
			return true
		end,
		onRightClick = function(button: any)
			J.Button.onRightClick(button)
			if menu.selectedIdx ~= -1 then
				menu:hide()
				menu:onSelect(menu.selectedIdx, true)
			end
		end,
	})
	selector:setRect(0, 0, self.width, self.height)
	self:add(selector)
end

function RadialMenu:onSelect(_idx: number, _alt: boolean) end

function RadialMenu:destroy()
	Window.destroy(self)
	captureCursor(false)
end

function RadialMenu:update()
	Window.update(self)

	local ControllerHandler, PixelScene, PointF = J.ControllerHandler, J.PixelScene, J.PointF
	local movement = cursorDelta()
	local stick = ControllerHandler.rightStickPosition
	--40% deadzone for controller input here
	if math.abs(stick.x) >= f32(0.4) or math.abs(stick.y) >= f32(0.4) then
		movement.x = stick.x
		movement.y = stick.y
		self.first = false
	elseif movement:length() ~= 0 and not self.first then
		local mousePos = self.mousePos
		mousePos:offset(movement)
		if mousePos:length() > PixelScene.defaultZoom * 20 then
			mousePos:invScale(f32(mousePos:length() / (PixelScene.defaultZoom * 20)))
		end
		movement = mousePos
	end

	if movement:length() ~= 0 then
		if self.first then
			self.first = false
			return
		end
		local slots = self.slots
		local selectionArc = self.selectionArc
		self.targetAngle = f32(f32(PointF.angle(movement.x, movement.y) / PointF.G2R) + 90)
		if self.targetAngle < 0 then
			self.targetAngle = f32(self.targetAngle + 360)
		end
		selectionArc.visible = true
		selectionArc.angle = f32(self.targetAngle + f32(selectionArc:getSweep() * 180))
		local newSelect = J.Jm.round(f32(self.targetAngle / f32(360 / slots)))
		if newSelect >= slots then
			newSelect = 0
		end
		if newSelect ~= self.selectedIdx then
			self.selectedIdx = newSelect
			local center, descTxt, titleTxt = self.center, self.descTxt, self.titleTxt
			for i = 0, slots - 1 do
				if i == self.selectedIdx then
					self.icons[i]:alpha(1)
					titleTxt:text(self.texts[i])
					titleTxt:setPos(center.x - titleTxt:width() / 2, descTxt:top() - titleTxt:height() - 6)
					PixelScene.align(titleTxt)
				else
					self.icons[i]:alpha(f32(0.4))
				end
			end
		end
	end
end

return RadialMenu
