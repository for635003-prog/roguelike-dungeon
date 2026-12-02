-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/ScrollingGridPane.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- addHeader(text) and addHeader(text, size, center) are one method, as are GridHeader's two
-- constructors. The nested static classes are `ScrollingGridPane.GridItem` and
-- `ScrollingGridPane.GridHeader`; ScrollPane's field `content` is `_content`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local ScrollPane = J.ScrollPane
local Component = J.Component
local ScrollingGridPane = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ScrollingGridPane", ScrollPane)

local ITEM_SIZE = 17
local MIN_GROUP_SIZE = 3 * (ITEM_SIZE + 1)

local GridItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ScrollingGridPane$GridItem", Component)
ScrollingGridPane.GridItem = GridItem
local GridHeader = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ScrollingGridPane$GridHeader", Component)
ScrollingGridPane.GridHeader = GridHeader

function ScrollingGridPane:init()
	ScrollPane.init(self, Class.make(Component))
	self.items = Class.make(J.ArrayList)
	self.separators = Class.make(J.ArrayList)
end

function ScrollingGridPane:onClick(x: number, y: number)
	for _, item in self.items do
		if Class.isA(item, GridItem) and item:onClick(x, y) then
			break
		end
	end
end

function ScrollingGridPane:addItem(item: any)
	self._content:add(item)
	self.items:add(item)
end

-- addHeader(String text) or addHeader(String text, int size, boolean center)
function ScrollingGridPane:addHeader(text: string, size: number?, center: boolean?)
	local header = Class.make(GridHeader, text, size or 7, center or false)
	self._content:add(header)
	self.items:add(header)
end

function ScrollingGridPane:clear()
	self._content:clear()
	self.items:clear()
	self.separators:clear()
end

function ScrollingGridPane:layout()
	local left = 0
	local top = 0

	local sepsUsed = 0

	--these variables help control logic for laying out multiple grid groups on one line
	local freshRow = true --whether the previous group is still on its first row
	local lastWasSmallheader = false --whether the last UI element was a header on its own
	local widthThisGroup = 0 --how wide the current group is (we use a min of 3 items)

	local items = self.items
	for i = 0, items:size() - 1 do
		local item = items:get(i)
		if Class.isA(item, GridHeader) then
			--we can sometimes get two smaller headers next to each other if a group has no items in it
			--so we need to treat it as if there were grid items for proper layout
			if left > 0 or lastWasSmallheader then
				--this bit of logic exists so that multiple headers can be on one row
				-- if all of their groups have a small number of items, with a min space for 3
				local spacing = math.max(0, MIN_GROUP_SIZE - widthThisGroup)
				local spaceLeft = self:width() - (left + spacing)
				local spaceReq = 0
				for j = i + 1, items:size() - 1 do
					if Class.isA(items:get(j), GridItem) then
						spaceReq += ITEM_SIZE + 1
					else
						break
					end
				end
				spaceReq = math.max(spaceReq, MIN_GROUP_SIZE)
				if not item.center and freshRow and spaceLeft >= spaceReq then
					left = left + spacing
					top -= item:height() + 1
					local sep
					if self.separators:size() > sepsUsed then
						sep = self.separators:get(sepsUsed)
						sepsUsed += 1
					else
						sep = Class.make(J.ColorBlock, 1, 1, 0xFF222222)
						self.separators:add(sep)
						self._content:add(sep)
						sepsUsed += 1
					end
					sep:size(1, item:height() + 1 + ITEM_SIZE)
					sep.x = left - 1
					sep.y = top
				else
					left = 0
					top += ITEM_SIZE + 2
					freshRow = true
				end
			end
			item:setRect(left, top, self:width(), item:height())
			top += item:height() + 1
			widthThisGroup = 0

			if not item.center then
				lastWasSmallheader = true
			else
				lastWasSmallheader = false
			end
		end
		if Class.isA(item, GridItem) then
			if left + ITEM_SIZE > self:width() then
				left = 0
				widthThisGroup = 0
				top += ITEM_SIZE + 1
				freshRow = false
			end
			item:setRect(left, top, ITEM_SIZE, ITEM_SIZE)
			left += ITEM_SIZE + 1
			widthThisGroup += ITEM_SIZE + 1
			lastWasSmallheader = false
		end
	end
	if left > 0 then
		left = 0
		top += ITEM_SIZE + 1
	end

	while self.separators:size() > sepsUsed do
		local sep = self.separators:removeAt(sepsUsed)
		self._content:remove(sep)
	end

	self._content:setSize(self._width, top)
	ScrollPane.layout(self)
end

-- ---------- GridItem ----------

function GridItem:init(icon: any)
	Component.init(self)

	if Class.isA(icon, J.ItemSprite) then
		self.icon = Class.make(J.ItemSprite)
	else
		self.icon = Class.make(J.Image)
	end
	self.icon:copy(icon)
	self:add(self.icon)
end

function GridItem:addSecondIcon(icon: any)
	self.secondIcon = icon
	self:add(self.secondIcon)
	self:layout()
end

function GridItem:hardLightBG(r: number, g: number, b: number)
	self.bg:hardlight(r, g, b)
end

function GridItem:onClick(_x: number, _y: number): boolean
	return false
end

function GridItem:createChildren()
	self.bg = Class.make(J.ColorBlock, 1, 1, 0x9953564D)
	self:add(self.bg)
end

function GridItem:layout()
	local bg, icon = self.bg, self.icon
	bg.x = self.x
	bg.y = self.y
	bg:size(self:width(), self:height())

	icon.y = self.y + (self:height() - icon:height()) / 2
	icon.x = self.x + (self:width() - icon:width()) / 2
	J.PixelScene.align(icon)

	if self.secondIcon ~= nil then
		self.secondIcon.x = self.x + self:width() - self.secondIcon:width()
		self.secondIcon.y = self.y
	end
end

-- ---------- GridHeader ----------

-- GridHeader(String text) or GridHeader(String text, int size, boolean center)
function GridHeader:init(text: string, size: number?, center: boolean?)
	Component.init(self)

	self.center = center or false
	self.text = J.PixelScene.renderTextBlock(text, size or 7)
	self:add(self.text)
end

function GridHeader:createChildren()
	Component.createChildren(self)
end

function GridHeader:layout()
	Component.layout(self)

	local text = self.text
	if self.center then
		text:align(J.RenderedTextBlock.CENTER_ALIGN)
		text:maxWidth(J.Jm.toInt(self:width()))
		text:setPos(self.x + (self:width() - text:width()) / 2, self.y + 1)
	else
		text:maxWidth(J.Jm.toInt(self:width()))
		text:setPos(self.x, self.y + 1)
	end
end

function GridHeader:height(): number
	if self.center then
		return self.text:height() + 3
	else
		return self.text:height() + 2
	end
end

return ScrollingGridPane
