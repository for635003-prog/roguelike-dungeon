-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/changelist/ChangeInfo.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- One header of the changelog with its buttons. The fields `title` and `text` share no name with a
-- method here.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Component = J.Component
local ChangeInfo = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.changelist.ChangeInfo", Component)

-- new ChangeInfo(title, majorTitle, text)
function ChangeInfo:init(title: string, majorTitle: boolean, text: string?)
	self.line = nil
	self.title = nil
	self.major = false
	self.text = nil
	Component.init(self)
	self.buttons = Class.make(J.ArrayList)

	local PixelScene, ColorBlock = J.PixelScene, J.ColorBlock
	if majorTitle then
		self.title = PixelScene.renderTextBlock(title, 9)
		self.line = Class.make(ColorBlock, 1, 1, 0xFF222222)
		self:add(self.line)
	else
		self.title = PixelScene.renderTextBlock(title, 6)
		self.line = Class.make(ColorBlock, 1, 1, 0xFF333333)
		self:add(self.line)
	end
	self.major = majorTitle

	self:add(self.title)

	if text ~= nil and text ~= "" then
		self.text = PixelScene.renderTextBlock(text, 6)
		self:add(self.text)
	end
end

function ChangeInfo:hardlight(color: number)
	self.title:hardlight(color)
	if self.text ~= nil then
		self.text:hardlight(color)
	end
end

function ChangeInfo:addButton(button: any)
	self.buttons:add(button)
	self:add(button)

	button:setSize(16, 16)
	self:layout()
end

function ChangeInfo:onClick(x: number, y: number): boolean
	for _, button in self.buttons do
		if button:inside(x, y) then
			button:onClick()
			return true
		end
	end
	return false
end

function ChangeInfo:layout()
	local PixelScene = J.PixelScene
	local x, width = self.x, self._width
	local title, text, line = self.title, self.text, self.line

	local posY = f32(self.y + 3)
	if self.major then
		posY = f32(posY + 2)
	end

	title:setPos(f32(x + f32(f32(width - title:width()) / 2)), posY)
	PixelScene.align(title)
	posY = f32(posY + f32(title:height() + 2))

	if text ~= nil then
		text:maxWidth(Jm.toInt(self:width()))
		text:setPos(x, posY)
		posY = f32(posY + text:height())
	end

	local posX = x
	local tallest = 0
	for _, change in self.buttons do
		if f32(posX + change:width()) >= self:right() then
			posX = x
			posY = f32(posY + tallest)
			tallest = 0
		end

		-- centers
		if posX == x then
			local offset = width
			for _, b in self.buttons do
				offset = f32(offset - b:width())
				if offset <= 0 then
					offset = f32(offset + b:width())
					break
				end
			end
			posX = f32(posX + f32(offset / 2))
		end

		change:setPos(posX, posY)
		posX = f32(posX + change:width())
		if tallest < change:height() then
			tallest = change:height()
		end
	end
	posY = f32(posY + f32(tallest + 2))

	self._height = f32(posY - self.y)

	if self.major then
		line:size(self:width(), 1)
		line.x = x
		line.y = f32(self.y + 2)
	elseif x == 0 then
		line:size(1, self:height())
		line.x = width
		line.y = self.y
	else
		line:size(1, self:height())
		line.x = x
		line.y = self.y
	end
end

return ChangeInfo
