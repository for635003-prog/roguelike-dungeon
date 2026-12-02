-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/ScrollingListPane.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- addItem(Image, String, String) and addItem(ListItem) are one method, told apart by the
-- argument's class; ListItem(icon, text) and ListItem(icon, iconText, text) are one init, told
-- apart by the argument count. The nested static classes are `ScrollingListPane.ListItem` and
-- `ScrollingListPane.ListTitle`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local ScrollPane = J.ScrollPane
local ScrollingListPane = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ScrollingListPane", ScrollPane)

local ITEM_HEIGHT = 18

local ListItem
local ListTitle

function ScrollingListPane:init()
	self.items = Class.make(J.ArrayList)
	ScrollPane.init(self, Class.make(J.Component))
end

function ScrollingListPane:onClick(x: number, y: number)
	for _, item in self.items do
		if Class.isA(item, ListItem) and item:onClick(x, y) then
			break
		end
	end
end

-- addItem(Image icon, String iconText, String text) or addItem(ListItem item)
function ScrollingListPane:addItem(...: any)
	local item = ...
	if not Class.isA(item, ListItem) then
		self:addItem(Class.make(ListItem, ...))
		return
	end
	self._content:add(item)
	self.items:add(item)
	self:layout()
end

function ScrollingListPane:addTitle(text: string)
	local title = Class.make(ListTitle, text)
	self._content:add(title)
	self.items:add(title)
	self:layout()
end

function ScrollingListPane:clear()
	self._content:clear()
	self.items:clear()
end

function ScrollingListPane:layout()
	ScrollPane.layout(self)

	local pos = 0
	for _, item in self.items do
		item:setRect(0, pos, self._width, ITEM_HEIGHT)
		pos += item:height()
	end

	self._content:setSize(self._width, pos)
end

-- ---------- ListItem ----------

local Component = J.Component
ListItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ScrollingListPane$ListItem", Component)
ScrollingListPane.ListItem = ListItem

-- ListItem(Image icon, String text) or ListItem(Image icon, String iconText, String text)
function ListItem:init(icon: any, ...: any)
	local iconText, text
	if select("#", ...) >= 2 then
		iconText, text = ...
	else
		text = ...
	end

	Component.init(self)

	if icon ~= nil then
		self.icon:copy(icon)
	else
		self:remove(self.label)
		self.label = J.PixelScene.renderTextBlock(9)
		self:add(self.label)
	end

	self.label:text(text)

	if iconText ~= nil then
		self.iconLabel:text(iconText)
		self.iconLabel:measure()
	end
end

function ListItem:onClick(_x: number, _y: number): boolean
	return false
end

function ListItem:hardlight(color: number)
	self.iconLabel:hardlight(color)
	self.label:hardlight(color)
end

function ListItem:hardlightIcon(color: number)
	self.icon:hardlight(color)
end

function ListItem:createChildren()
	local PixelScene = J.PixelScene
	self.icon = Class.make(J.Image)
	self:add(self.icon)

	self.iconLabel = Class.make(J.BitmapText, PixelScene.pixelFont)
	self:add(self.iconLabel)

	self.label = PixelScene.renderTextBlock(7)
	self:add(self.label)

	self.line = Class.make(J.ColorBlock, 1, 1, 0xFF222222)
	self:add(self.line)
end

function ListItem:layout()
	local PixelScene = J.PixelScene
	local icon, iconLabel, line, label = self.icon, self.iconLabel, self.line, self.label
	local x, y, width = self.x, self.y, self._width

	icon.y = y + 1 + (self:height() - 1 - icon:height()) / 2
	icon.x = x + (16 - icon:width()) / 2
	PixelScene.align(icon)

	iconLabel.x = icon.x + (icon._width - iconLabel:width()) / 2
	iconLabel.y = icon.y + (icon._height - iconLabel:height()) / 2 + 0.5
	PixelScene.align(iconLabel)

	line:size(width, 1)
	line.x = x
	line.y = y

	label:maxWidth(Jm.toInt(width - 16 - 1))
	label:setPos(x + 17, y + (self:height() - label:height()) / 2)
	PixelScene.align(label)
end

-- ---------- ListTitle ----------

ListTitle = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ScrollingListPane$ListTitle", Component)
ScrollingListPane.ListTitle = ListTitle

function ListTitle:init(title: string)
	Component.init(self)
	self.label:text(title)
end

function ListTitle:createChildren()
	self.label = J.PixelScene.renderTextBlock(9)
	self.label:hardlight(J.Window.TITLE_COLOR)
	self:add(self.label)

	self.line = Class.make(J.ColorBlock, 1, 1, 0xFF222222)
	self:add(self.line)
end

function ListTitle:layout()
	local line, label = self.line, self.label
	local width = self._width

	line:size(width, 1)
	line.x = self.x
	line.y = self.y

	label:maxWidth(Jm.toInt(width - 1))
	label:setPos((width - label:width()) / 2, self.y + (self:height() - label:height()) / 2)
	J.PixelScene.align(label)
end

return ScrollingListPane
