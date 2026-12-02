-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndUseItem.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each action's anonymous RedButton is a RedButton with onClick assigned. The row layout's float
-- arithmetic is in Jm.f32, as Java's floats decide where a button wraps.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local WndInfoItem = J.WndInfoItem
local WndUseItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndUseItem", WndInfoItem)

local BUTTON_HEIGHT = 16

local GAP = 2

local layoutButtons

function WndUseItem:init(owner: any, item: any)
	WndInfoItem.init(self, item)

	self.owner = owner
	self.item = item

	local Dungeon, Window = J.Dungeon, J.Window
	local wnd = self
	local y = self.height

	if Dungeon.hero:isAlive() and Dungeon.hero.belongings:contains(item) then
		y += GAP
		local buttons = Class.make(J.ArrayList)
		for _, action in item:actions(Dungeon.hero) do
			local btn = Class.make(J.RedButton, item:actionName(action, Dungeon.hero), 8)
			function btn.onClick(_btn: any)
				wnd:hide()
				if owner ~= nil and owner.parent ~= nil then
					owner:hide()
				end
				if Dungeon.hero:isAlive() and Dungeon.hero.belongings:contains(item) then
					item:execute(Dungeon.hero, action)
				end
				J.Item.updateQuickslot()
				if action == item:defaultAction() and item.usesTargeting and owner == nil then
					J.InventoryPane.useTargeting()
				end
			end
			btn:setSize(btn:reqWidth(), BUTTON_HEIGHT)
			buttons:add(btn)
			self:add(btn)

			if action == item:defaultAction() then
				btn:textColor(Window.TITLE_COLOR)
			end
		end
		y = layoutButtons(buttons, self.width, y)

		local btn = Class.make(J.ItemJournalButton, item, self)
		btn:setRect(self.width - 16, 0, 16, 16)
		self:add(btn)
	end

	self:resize(self.width, Jm.toInt(y))
end

layoutButtons = function(buttons: any, width: number, y: number): number
	local curRow = Class.make(J.ArrayList)
	local widthLeftThisRow = width

	while not buttons:isEmpty() do
		local btn = buttons:get(0)

		widthLeftThisRow = f32(widthLeftThisRow - btn:width())
		if curRow:isEmpty() then
			curRow:add(btn)
			buttons:remove(btn)
		else
			widthLeftThisRow = f32(widthLeftThisRow - 1)
			if widthLeftThisRow >= 0 then
				curRow:add(btn)
				buttons:remove(btn)
			end
		end

		-- layout current row. Currently forces a max of 3 buttons but can work with more
		if buttons:isEmpty() or widthLeftThisRow <= 0 or curRow:size() >= 3 then
			-- re-use this variable for laying out the buttons
			widthLeftThisRow = width - (curRow:size() - 1)
			for _, b in curRow do
				widthLeftThisRow = f32(widthLeftThisRow - b:width())
			end

			-- while we still have space in this row, find the shortest button(s) and extend them
			while widthLeftThisRow > 0 do
				local shortest = Class.make(J.ArrayList)
				local secondShortest = nil

				for _, b in curRow do
					if shortest:isEmpty() then
						shortest:add(b)
					else
						if b:width() < shortest:get(0):width() then
							secondShortest = shortest:get(0)
							shortest:clear()
							shortest:add(b)
						elseif b:width() == shortest:get(0):width() then
							shortest:add(b)
						elseif secondShortest == nil or secondShortest:width() > b:width() then
							secondShortest = b
						end
					end
				end

				local widthToGrow

				if secondShortest == nil then
					widthToGrow = f32(widthLeftThisRow / shortest:size())
					widthLeftThisRow = 0
				else
					widthToGrow = f32(secondShortest:width() - shortest:get(0):width())
					if f32(widthToGrow * shortest:size()) >= widthLeftThisRow then
						widthToGrow = f32(widthLeftThisRow / shortest:size())
						widthLeftThisRow = 0
					else
						widthLeftThisRow = f32(widthLeftThisRow - f32(widthToGrow * shortest:size()))
					end
				end

				for _, toGrow in shortest do
					toGrow:setRect(0, 0, f32(toGrow:width() + widthToGrow), toGrow:height())
				end
			end

			-- finally set positions
			local x = 0
			for _, b in curRow do
				b:setRect(x, y, b:width(), b:height())
				x = f32(x + b:width() + 1)
			end

			-- move to next line and reset variables
			y = f32(y + BUTTON_HEIGHT + 1)
			widthLeftThisRow = width
			curRow:clear()
		end
	end

	return y - 1
end

return WndUseItem
