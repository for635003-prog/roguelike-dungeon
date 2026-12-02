-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/ItemButton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous ItemSlot is an ItemSlot with its four overrides put on it (docs/PORTING.md
-- section 3); they reach the button through the upvalue in place of `ItemButton.this`. The field
-- `slot` shares its name with slot(): it is `_slot` (section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Component = J.Component

-- essentially a RedButton version of ItemSlot
local ItemButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ItemButton", Component)

function ItemButton:createChildren()
	Component.createChildren(self)

	local Chrome = J.Chrome
	self.bg = Chrome.get(Chrome.Type.RED_BUTTON)
	self:add(self.bg)

	local button = self
	local slot = Class.make(J.ItemSlot)
	function slot.onPointerDown(_slot: any)
		button.bg:brightness(1.2)
		J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
	end
	function slot.onPointerUp(_slot: any)
		button.bg:resetColor()
	end
	function slot.onClick(_slot: any)
		button:onClick()
	end
	function slot.onLongClick(_slot: any): boolean
		return button:onLongClick()
	end
	self._slot = slot
	slot:enable(true)
	self:add(slot)
end

function ItemButton:onClick() end

function ItemButton:onLongClick(): boolean
	return false
end

function ItemButton:layout()
	Component.layout(self)

	local bg = self.bg
	bg.x = self.x
	bg.y = self.y
	bg:size(self._width, self._height)

	local slot = self._slot
	slot:setRect(self.x, self.y, self._width, self._height)
	if self:width() >= 24 or self._height >= 24 then
		slot:setMargins(2, 2, 2, 2)
	else
		slot:setMargins(1, 1, 1, 1)
	end
end

-- item(Item) sets it; item() reads it
function ItemButton:item(...: any): any
	if select("#", ...) == 0 then
		return self._slot._item
	end
	self._slot:item((...))
	return nil
end

function ItemButton:clear()
	self._slot:clear()
end

function ItemButton:slot(): any
	return self._slot
end

return ItemButton
