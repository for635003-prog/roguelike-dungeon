-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/InventorySlot.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- item(Item) and item() are one `item`, told apart by the number of arguments. Belongings' fields
-- are `_weapon`, `_armor`... (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local ItemSlot = J.ItemSlot
local InventorySlot = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.InventorySlot", ItemSlot)

local NORMAL = 0x9953564D
local EQUIPPED = 0x9991938C

function InventorySlot:init(item: any)
	ItemSlot.init(self, item)
end

function InventorySlot:createChildren()
	self.bg = Class.make(J.ColorBlock, 1, 1, NORMAL)
	self:add(self.bg)

	ItemSlot.createChildren(self)
end

function InventorySlot:layout()
	local bg = self.bg
	bg:size(self._width, self._height)
	bg.x = self.x
	bg.y = self.y

	ItemSlot.layout(self)
end

function InventorySlot:alpha(value: number)
	ItemSlot.alpha(self, value)
	self.bg:alpha(value)
end

-- item(Item) sets it; item() reads it
function InventorySlot:item(...: any): any
	if select("#", ...) == 0 then
		return self._item
	end
	local item = ...

	ItemSlot.item(self, item)

	local bg = self.bg
	bg.visible = not (Class.isA(item, J.Gold) or Class.isA(item, J.Bag))

	local TextureCache = J.TextureCache
	if item ~= nil then
		local hero = J.Dungeon.hero
		local belongings = hero.belongings
		local equipped = item:isEquipped(hero)
			or item == belongings._weapon
			or item == belongings._armor
			or item == belongings._artifact
			or item == belongings._misc
			or item == belongings._ring
			or item == belongings._secondWep

		bg:texture(TextureCache.createSolid(if equipped then EQUIPPED else NORMAL))
		bg:resetColor()
		if item.cursed and item.cursedKnown then
			bg.ra = 0.3
			bg.ga = -0.15
			bg.ba = -0.15
		elseif not item:isIdentified() then
			if (Class.isA(item, J.EquipableItem) or Class.isA(item, J.Wand)) and item.cursedKnown then
				bg.ba = 0.3
				bg.ra = -0.1
			else
				bg.ra = 0.35
				bg.ba = 0.35
			end
		end

		-- selene: allow(if_same_then_else)
		if item:name() == nil then
			self:enable(false)
		elseif belongings:lostInventory() and not item:keptThroughLostInventory() then
			self:enable(false)
		end
	else
		bg:texture(TextureCache.createSolid(NORMAL))
		bg:resetColor()
	end
	return nil
end

function InventorySlot:onPointerDown()
	self.bg:brightness(1.5)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK, 0.7, 0.7, 1.2)
end

function InventorySlot:onPointerUp()
	self.bg:brightness(1.0)
end

return InventorySlot
