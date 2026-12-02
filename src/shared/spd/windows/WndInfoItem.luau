-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndInfoItem.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `WndInfoItem(Heap)` and `(Item)` are one init, as are the private `fillFields(Heap)` and
-- `fillFields(Item)`: a Heap is told apart by its class.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Window = J.Window
local WndInfoItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoItem", Window)

local GAP = 2

local WIDTH_MIN = 120
local WIDTH_MAX = 220

-- only one WndInfoItem can appear at a time
WndInfoItem.INSTANCE = nil :: any

local fillFields, layoutFields

function WndInfoItem:init(a: any)
	Window.init(self)

	if WndInfoItem.INSTANCE ~= nil then
		WndInfoItem.INSTANCE:hide()
	end
	WndInfoItem.INSTANCE = self

	if Class.isA(a, J.Heap) then
		local heap = a
		if heap.type == J.Heap.Type.HEAP then
			fillFields(self, heap:peek())
		else
			fillFields(self, heap)
		end
	else
		fillFields(self, a)
	end
end

function WndInfoItem:hide()
	Window.hide(self)
	if WndInfoItem.INSTANCE == self then
		WndInfoItem.INSTANCE = nil
	end
end

-- fillFields(Heap) and fillFields(Item)
fillFields = function(self: any, a: any)
	local PixelScene = J.PixelScene
	if Class.isA(a, J.Heap) then
		local heap = a
		local titlebar = Class.make(J.IconTitle, heap)
		titlebar:color(Window.TITLE_COLOR)

		local txtInfo = PixelScene.renderTextBlock(heap:info(), 6)

		layoutFields(self, titlebar, txtInfo)
		return
	end

	local item = a
	local ItemSlot = J.ItemSlot
	local color = Window.TITLE_COLOR
	if item.levelKnown and item:level() > 0 then
		color = ItemSlot.UPGRADED
	elseif item.levelKnown and item:level() < 0 then
		color = ItemSlot.DEGRADED
	end

	local titlebar = Class.make(J.IconTitle, item)
	titlebar:color(color)

	local txtInfo = PixelScene.renderTextBlock(item:info(), 6)

	layoutFields(self, titlebar, txtInfo)
end

layoutFields = function(self: any, title: any, info: any)
	local PixelScene = J.PixelScene
	local width = WIDTH_MIN

	info:maxWidth(width)

	-- window can go out of the screen on landscape, so widen it as appropriate
	while PixelScene.landscape() and info:height() > 100 and width < WIDTH_MAX do
		width += 20
		info:maxWidth(width)
	end

	-- leaves some space to add the journal button in WndUseItem. This is messy I know.
	if Class.isA(self, J.WndUseItem) then
		title:setRect(0, 0, width - 16, 0)
	else
		title:setRect(0, 0, width, 0)
	end
	self:add(title)

	info:setPos(title:left(), title:bottom() + GAP)
	self:add(info)

	self:resize(width, Jm.toInt(info:bottom() + 2))
end

return WndInfoItem
