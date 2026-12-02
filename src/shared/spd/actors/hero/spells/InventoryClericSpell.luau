-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/InventoryClericSpell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- An abstract class: onItemSelected(tome, hero, item) is given by each spell. The anonymous
-- WndBag.ItemSelector of onCast is an instance of WndBag.ItemSelector with its methods assigned.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ClericSpell = J.ClericSpell
local InventoryClericSpell =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.InventoryClericSpell", ClericSpell)

function InventoryClericSpell:onCast(tome: any, hero: any)
	local selector = Class.make(J.WndBag.ItemSelector)
	selector.textPrompt = function(_: any): string
		return self:inventoryPrompt()
	end
	selector.preferredBag = function(_: any): any
		return self:preferredBag()
	end
	selector.itemSelectable = function(_: any, item: any): boolean
		return self:usableOnItem(item)
	end
	selector.onSelect = function(_: any, item: any)
		self:onItemSelected(tome, hero, item)
	end
	J.GameScene.selectItem(selector)
end

function InventoryClericSpell:inventoryPrompt(): string
	return J.Messages.get(self, "prompt")
end

function InventoryClericSpell:preferredBag(): any
	return nil --defaults to no preference
end

function InventoryClericSpell:usableOnItem(_item: any): boolean
	return true
end

function InventoryClericSpell:onItemSelected(_tome: any, _hero: any, _item: any)
	error("InventoryClericSpell.onItemSelected is abstract", 2)
end

return InventoryClericSpell
