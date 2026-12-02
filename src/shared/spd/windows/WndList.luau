-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndList.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndList = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndList", Window)

local WIDTH = 120
local MARGIN = 4
local GAP = 4

-- WndList(String[] items): a JArray
function WndList:init(items: any)
	Window.init(self)

	local pos = MARGIN
	local dotWidth = 0
	local maxWidth = 0

	for i = 0, items.length - 1 do
		if i > 0 then
			pos = f32(pos + GAP)
		end

		local item = J.PixelScene.renderTextBlock("-" .. items[i], 6)
		item:setPos(MARGIN, pos)
		item:maxWidth(WIDTH - MARGIN * 2)
		self:add(item)

		pos = f32(pos + item:height())

		local w = item:width()
		if w > maxWidth then
			maxWidth = w
		end
	end

	self:resize(Jm.toInt(f32(maxWidth + dotWidth + MARGIN * 2)), Jm.toInt(f32(pos + MARGIN)))
end

return WndList
