-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndMessage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Window = J.Window
local WndMessage = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndMessage", Window)

local WIDTH_MIN = 120
local WIDTH_MAX = 220
local MARGIN = 4

function WndMessage:init(text: string)
	Window.init(self)

	local PixelScene = J.PixelScene
	local width = WIDTH_MIN

	local info = PixelScene.renderTextBlock(text, 6)
	info:maxWidth(width - MARGIN * 2)
	info:setPos(MARGIN, MARGIN)
	self:add(info)

	while PixelScene.landscape() and info:height() > 120 and width < WIDTH_MAX do
		width += 20
		info:maxWidth(width - MARGIN * 2)
	end

	self:resize(Jm.toInt(info:width()) + MARGIN * 2, Jm.toInt(info:height()) + MARGIN * 2)
end

return WndMessage
