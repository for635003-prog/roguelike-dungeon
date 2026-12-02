-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/IconButton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `icon` shares its name with icon()/icon(Image): it is `_icon` (docs/PORTING.md
-- section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Button = J.Button
local IconButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.IconButton", Button)

-- new IconButton() or (Image icon)
function IconButton:init(icon: any?)
	self._icon = nil
	Button.init(self)
	if icon ~= nil then
		self:icon(icon)
	end
end

function IconButton:layout()
	Button.layout(self)

	local icon = self._icon
	if icon ~= nil then
		icon.x = self.x + (self._width - icon:width()) / 2
		icon.y = self.y + (self._height - icon:height()) / 2
		J.PixelScene.align(icon)
	end
end

function IconButton:onPointerDown()
	if self._icon ~= nil then
		self._icon:brightness(1.5)
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
end

function IconButton:onPointerUp()
	if self._icon ~= nil then
		self._icon:resetColor()
	end
end

function IconButton:enable(value: boolean)
	self.active = value
	if self._icon ~= nil then
		self._icon:alpha(if value then 1.0 else 0.3)
	end
end

-- icon(Image) sets it; icon() reads it
function IconButton:icon(...: any): any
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

return IconButton
