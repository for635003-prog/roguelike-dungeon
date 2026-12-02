-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Toast.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `text` shares its name with text(String): it is `_text` (docs/PORTING.md section 9).
-- The anonymous close button is an IconButton with onClick and keyAction assigned.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Component = J.Component
local Toast = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Toast", Component)

local MARGIN_HOR = 2
local MARGIN_VER = 2

function Toast:init(text: string)
	Component.init(self)
	self:text(text)

	local bg, close = self.bg, self.close
	self._width = self._text:width() + close:width() + bg:marginHor() + MARGIN_HOR * 3
	self._height = math.max(self._text:height(), close:height()) + bg:marginVer() + MARGIN_VER * 2
end

function Toast:createChildren()
	Component.createChildren(self)

	local Chrome, Icons = J.Chrome, J.Icons
	self.bg = Chrome.get(Chrome.Type.TOAST_TR)
	self:add(self.bg)

	local toast = self
	local close = Class.make(J.IconButton, Icons.get(Icons.CLOSE))
	function close.onClick(_button: any)
		toast:onClose()
	end
	function close.keyAction(_button: any): any
		return J.GameAction.BACK
	end
	close:setSize(close._icon:width(), close._icon:height())
	self.close = close
	self:add(close)

	self._text = J.PixelScene.renderTextBlock(8)
	self:add(self._text)
end

function Toast:layout()
	Component.layout(self)

	local PixelScene = J.PixelScene
	local bg, close, text = self.bg, self.close, self._text
	bg.x = self.x
	bg.y = self.y
	bg:size(self._width, self._height)

	close:setPos(
		bg.x + bg:width() - bg:marginHor() / 2 - MARGIN_HOR - close:width(),
		self.y + (self._height - close:height()) / 2
	)
	PixelScene.align(close)

	text:setPos(close:left() - MARGIN_HOR - text:width(), self.y + (self._height - text:height()) / 2)
	PixelScene.align(text)
end

function Toast:text(txt: string)
	self._text:text(txt)
end

function Toast:onClose() end

return Toast
