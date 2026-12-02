-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/CheckBox.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `checked` shares its name with checked()/checked(boolean): it is `_checked`
-- (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local RedButton = J.RedButton
local CheckBox = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.CheckBox", RedButton)

function CheckBox:init(label: string)
	RedButton.init(self, label)
	self._checked = false

	local Icons = J.Icons
	self:icon(Icons.get(Icons.UNCHECKED))
end

function CheckBox:layout()
	RedButton.layout(self)

	local PixelScene = J.PixelScene
	local x, y, width, height = self.x, self.y, self._width, self._height
	local text, icon = self._text, self._icon

	local margin = (height - text:height()) / 2

	text:setPos(x + margin, y + margin)
	PixelScene.align(text)

	margin = (height - icon._height) / 2

	icon.x = x + width - margin - icon._width
	icon.y = y + margin
	PixelScene.align(icon)

	local size = 9
	while width > 0 and text:right() > icon.x do
		size -= 1
		self:remove(text)
		text = PixelScene.renderTextBlock(text._text, size)
		self._text = text
		margin = (height - text:height()) / 2
		text:setPos(x + margin, y + margin)
		PixelScene.align(text)
		self:add(text)
	end
end

-- checked() reads it; checked(boolean) sets it
function CheckBox:checked(...: any): boolean?
	if select("#", ...) == 0 then
		return self._checked
	end
	local value = ...
	if self._checked ~= value then
		self._checked = value
		local Icons = J.Icons
		self._icon:copy(Icons.get(if self._checked then Icons.CHECKED else Icons.UNCHECKED))
	end
	return nil
end

function CheckBox:onClick()
	RedButton.onClick(self)
	self:checked(not self._checked)
end

return CheckBox
