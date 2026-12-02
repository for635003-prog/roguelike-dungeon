-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/StyledButton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- simple button which support a background chrome, text, and an icon.
-- The fields `text` and `icon` share their names with methods: they are `_text` and `_icon`
-- (docs/PORTING.md section 9). `alpha(float)` and `alpha()` are one `alpha`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Button = J.Button
local StyledButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.StyledButton", Button)

-- new StyledButton(type, label) or (type, label, size)
function StyledButton:init(type: any, label: string, size: number?)
	self.bg = nil
	self._text = nil
	self._icon = nil
	Button.init(self)
	self.leftJustify = false
	self.multiline = false

	self.bg = J.Chrome.get(type)
	self:addToBack(self.bg)

	self._text = J.PixelScene.renderTextBlock(size or 9)
	self._text:text(label)
	self:add(self._text)
end

function StyledButton:layout()
	Button.layout(self)

	local PixelScene = J.PixelScene
	local bg, text, icon = self.bg, self._text, self._icon
	local x, y, width = self.x, self.y, self._width

	bg.x = x
	bg.y = y
	bg:size(width, self._height)

	-- `float componentWidth`: each += rounds to float, as do the sums after it
	local componentWidth = 0

	if icon ~= nil then
		componentWidth = f32(componentWidth + f32(icon:width() + 2))
	end

	if text ~= nil and text:text() ~= "" then
		if self.multiline then
			text:maxWidth(J.Jm.toInt(f32(f32(f32(width - componentWidth) - bg:marginHor()) - 2)))
		end
		componentWidth = f32(componentWidth + f32(text:width() + 2))

		-- in Java's float arithmetic: align() rounds a position that lands on half a pixel to the
		-- other side in doubles (RightClickMenu's buttons at zoom 3)
		text:setPos(
			f32(f32(f32(x + f32(f32(self:width() + componentWidth) / 2)) - text:width()) - 1),
			f32(y + f32(f32(self:height() - text:height()) / 2))
		)
		PixelScene.align(text)
	end

	if icon ~= nil then
		icon.x = f32(f32(x + f32(f32(self:width() - componentWidth) / 2)) + 1)
		icon.y = f32(y + f32(f32(self:height() - icon:height()) / 2))
		PixelScene.align(icon)
	end

	if self.leftJustify then
		if icon ~= nil then
			icon.x = f32(f32(x + bg:marginLeft()) + 1)
			PixelScene.align(icon)
			text:setPos(f32(f32(icon.x + icon:width()) + 1), text:top())
			PixelScene.align(text)
		elseif text ~= nil then
			text:setPos(f32(f32(x + bg:marginLeft()) + 1), text:top())
			PixelScene.align(text)
		end
	end
end

function StyledButton:onPointerDown()
	self.bg:brightness(1.2)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
end

function StyledButton:onPointerUp()
	self.bg:resetColor()
end

function StyledButton:enable(value: boolean)
	self.active = value
	self._text:alpha(if value then 1.0 else 0.3)
	if self._icon ~= nil then
		self._icon:alpha(if value then 1.0 else 0.3)
	end
end

-- text(String) sets it and lays the button out; text() reads it
function StyledButton:text(...: any): string?
	if select("#", ...) == 0 then
		return self._text:text()
	end
	self._text:text((...))
	self:layout()
	return nil
end

function StyledButton:textColor(value: number)
	self._text:hardlight(value)
end

-- icon(Image) sets it; icon() reads it
function StyledButton:icon(...: any): any
	if select("#", ...) == 0 then
		return self._icon
	end
	local icon = ...
	if self._icon ~= nil then
		self:remove(self._icon)
	end
	self._icon = icon
	if self._icon ~= nil then
		self:add(self._icon)
		self:layout()
	end
	return nil
end

-- alpha(float) sets it; alpha() reads it
function StyledButton:alpha(...: any): number?
	if select("#", ...) == 0 then
		if self._icon ~= nil then
			return self._icon:alpha()
		else
			return self.bg:alpha()
		end
	end
	local value = ...
	if self._icon ~= nil then
		self._icon:alpha(value)
	end
	if self.bg ~= nil then
		self.bg:alpha(value)
	end
	if self._text ~= nil then
		self._text:alpha(value)
	end
	return nil
end

function StyledButton:reqWidth(): number
	local reqWidth = 0
	if self._icon ~= nil then
		reqWidth += self._icon:width() + 2
	end
	if self._text ~= nil and self._text:text() ~= "" then
		reqWidth += self._text:width() + 2
	end
	return reqWidth
end

function StyledButton:reqHeight(): number
	local reqHeight = 0
	if self._icon ~= nil then
		reqHeight = math.max(self._icon:height() + 4, reqHeight)
	end
	if self._text ~= nil and self._text:text() ~= "" then
		reqHeight = math.max(self._text:height() + 4, reqHeight)
	end
	return reqHeight
end

return StyledButton
