-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndInfoBuff.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Window = J.Window
local WndInfoBuff = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoBuff", Window)

local GAP = 2

local WIDTH = 120

function WndInfoBuff:init(buff: any)
	Window.init(self)

	local titlebar = Class.make(J.IconTitle)

	local buffIcon = Class.make(J.BuffIcon, buff, true)
	titlebar:icon(buffIcon)

	titlebar:label(J.Messages.titleCase(buff:name()), Window.TITLE_COLOR)
	titlebar:setRect(0, 0, WIDTH, 0)
	self:add(titlebar)

	local txtInfo = J.PixelScene.renderTextBlock(buff:desc(), 6)
	txtInfo:maxWidth(WIDTH)
	txtInfo:setPos(titlebar:left(), Jm.f32(titlebar:bottom() + 2 * GAP))
	self:add(txtInfo)

	self:resize(WIDTH, Jm.toInt(txtInfo:bottom()) + 2)
end

return WndInfoBuff
