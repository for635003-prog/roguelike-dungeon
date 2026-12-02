-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndDocument.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each page's anonymous ListItem is a ListItem with onClick assigned.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Window = J.Window
local WndDocument = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndDocument", Window)

function WndDocument:init(doc: any)
	Window.init(self)

	local Messages, ScrollingListPane = J.Messages, J.ScrollingListPane

	local list = Class.make(ScrollingListPane)
	self.list = list
	self:add(list)

	list:addTitle(Messages.titleCase(doc:title()))

	for _, page in doc:pageNames() do
		local found = doc:isPageFound(page)
		local item = Class.make(
			ScrollingListPane.ListItem,
			doc:pageSprite(),
			nil,
			if found then Messages.titleCase(doc:pageTitle(page)) else Messages.titleCase(Messages.get(self, "missing"))
		)
		function item.onClick(it: any, x: number, y: number): boolean
			if it:inside(x, y) and found then
				J.ShatteredPixelDungeon
					.scene()
					:addToFront(Class.make(J.WndStory, doc:pageSprite(page), doc:pageTitle(page), doc:pageBody(page)))
				doc:readPage(page)
				it:hardlight(Window.WHITE)
				return true
			else
				return false
			end
		end
		if not found then
			item:hardlight(0x999999)
			item:hardlightIcon(0x999999)
		elseif not doc:isPageRead(page) then
			item:hardlight(Window.TITLE_COLOR)
		end
		list:addItem(item)
	end

	self:resize(120, math.min(144, Jm.toInt(list:content():height())))
	list:setRect(0, 0, self.width, self.height)
end

return WndDocument
