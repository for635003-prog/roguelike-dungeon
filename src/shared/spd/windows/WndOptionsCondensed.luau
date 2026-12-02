-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndOptionsCondensed.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Both constructors are WndOptions' one init (an icon or a title first). The row arithmetic is
-- Java's float arithmetic (Jm.f32 per operation): the widths it hands to setRect decide which
-- device pixel a label lands on.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local WndOptions = J.WndOptions
--similar to WndOptions, but tries to place multiple buttons per row
local WndOptionsCondensed =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndOptionsCondensed", WndOptions)

function WndOptionsCondensed:init(...: any)
	WndOptions.init(self, ...)
end

-- layoutBody(pos, message, options...): the options as arguments or one array, as WndOptions'
function WndOptionsCondensed:layoutBody(pos: number, message: string, ...: any)
	local options = ...
	if not J.JArray.isArray(options) then
		options = J.JArray.of(...)
	end
	local PixelScene = J.PixelScene
	local MARGIN, BUTTON_HEIGHT = WndOptions.MARGIN, WndOptions.BUTTON_HEIGHT
	local width = if PixelScene.landscape() then WndOptions.WIDTH_L else WndOptions.WIDTH_P

	local tfMesage = PixelScene.renderTextBlock(6)
	tfMesage:text(message, width)
	tfMesage:setPos(0, pos)
	self:add(tfMesage)

	pos = f32(tfMesage:bottom() + 2 * MARGIN)

	local wnd = self
	local buttons = Class.make(J.ArrayList)
	for i = 0, options.length - 1 do
		local index = i
		local btn = Class.make(J.RedButton, options[i])
		function btn.onClick(_btn: any)
			wnd:hide()
			wnd:onSelect(index)
		end
		if self:hasIcon(i) then
			btn:icon(self:getIcon(i))
		end
		btn:enable(self:enabled(i))
		btn:setSize(btn:reqWidth(), BUTTON_HEIGHT)
		self:add(btn)
		buttons:add(btn)
	end

	local curRow = Class.make(J.ArrayList)
	local widthLeftThisRow = width

	while not buttons:isEmpty() do
		local btn = buttons:get(0)

		widthLeftThisRow = f32(widthLeftThisRow - btn:width())
		if curRow:isEmpty() then
			curRow:add(btn)
			buttons:remove(btn)
		else
			widthLeftThisRow = f32(widthLeftThisRow - MARGIN)
			if widthLeftThisRow >= 0 then
				curRow:add(btn)
				buttons:remove(btn)
			end
		end

		--layout current row. Currently forces a max of 5 buttons but can work with more
		if buttons:isEmpty() or widthLeftThisRow <= 0 or curRow:size() >= 5 then
			--re-use this variable for laying out the buttons
			widthLeftThisRow = width - (curRow:size() - 1)
			for _, b in curRow do
				widthLeftThisRow = f32(widthLeftThisRow - b:width())
			end

			--while we still have space in this row, find the shortest button(s) and extend them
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

			--finally set positions
			local x = 0
			for _, b in curRow do
				b:setRect(x, pos, b:width(), b:height())
				x = f32(x + f32(b:width() + 1))
			end

			--move to next line and reset variables
			pos = f32(pos + BUTTON_HEIGHT + MARGIN)
			widthLeftThisRow = width
			curRow:clear()
		end
	end

	self:resize(width, Jm.toInt(pos - MARGIN))
end

function WndOptionsCondensed:hasInfo(_index: number): boolean
	return false --does nothing here, no room
end

return WndOptionsCondensed
