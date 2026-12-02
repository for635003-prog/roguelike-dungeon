-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndTitledMessage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `WndTitledMessage(Image icon, String title, String message)` and `(Component titlebar,
-- String message)` are one init, told apart by the argument count. Subclasses override
-- useHighlighting and targetHeight, which the constructor calls (anonymous ones are made with
-- Class.makeWith).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Window = J.Window
local WndTitledMessage = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndTitledMessage", Window)

WndTitledMessage.WIDTH_MIN = 120
WndTitledMessage.WIDTH_MAX = 220
WndTitledMessage.GAP = 2

function WndTitledMessage:init(...: any)
	local titlebar, message
	if select("#", ...) >= 3 then
		local icon, title
		icon, title, message = ...
		titlebar = Class.make(J.IconTitle, icon, title)
	else
		titlebar, message = ...
	end

	Window.init(self)

	local PixelScene = J.PixelScene
	local GAP = WndTitledMessage.GAP
	local width = WndTitledMessage.WIDTH_MIN

	titlebar:setRect(0, 0, width, 0)
	self:add(titlebar)

	local text = PixelScene.renderTextBlock(6)
	if not self:useHighlighting() then
		text:setHightlighting(false)
	end
	text:text(message, width)
	text:setPos(titlebar:left(), titlebar:bottom() + 2 * GAP)
	self:add(text)

	while PixelScene.landscape() and text:bottom() > self:targetHeight() and width < WndTitledMessage.WIDTH_MAX do
		width += 20
		titlebar:setRect(0, 0, width, 0)
		text:setPos(titlebar:left(), titlebar:bottom() + 2 * GAP)
		text:maxWidth(width)
	end

	self:bringToFront(titlebar)

	self:resize(width, Jm.toInt(text:bottom()) + 2)
end

function WndTitledMessage:useHighlighting(): boolean
	return true
end

function WndTitledMessage:targetHeight(): number
	return J.PixelScene.MIN_HEIGHT_L - 10
end

return WndTitledMessage
