-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/EnergyCrystal.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- new EnergyCrystal() and new EnergyCrystal(value) are one init: no value is 1.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local EnergyCrystal = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.EnergyCrystal", Item)

function EnergyCrystal:init(value: number?)
	Item.init(self)
	self._image = J.ItemSpriteSheet.ENERGY or 0
	self.stackable = true

	self._quantity = value or 1
end

function EnergyCrystal:actions(_hero: any): any
	return Class.make(J.ArrayList)
end

function EnergyCrystal:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end

	J.Catalog.setSeen(Class.of(self))
	J.Statistics.itemTypesDiscovered:add(Class.of(self))

	J.Dungeon.energy += self._quantity
	--TODO track energy collected maybe? We do already track recipes crafted though..

	J.GameScene.pickUp(self, pos)
	hero.sprite:showStatusWithIcon(0x44CCFF, string.format("%d", self._quantity), J.FloatingText.ENERGY)
	hero:spendAndNext(self:pickupDelay())

	J.Sample.INSTANCE:play(J.Assets.Sounds.ITEM)

	Item.updateQuickslot()

	return true
end

function EnergyCrystal:isUpgradable(): boolean
	return false
end

function EnergyCrystal:isIdentified(): boolean
	return true
end

return EnergyCrystal
