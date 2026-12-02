-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/InventoryStone.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Runestone = J.Runestone
local InventoryStone = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.InventoryStone", Runestone)

InventoryStone.AC_USE = "USE"

-- new WndBag.ItemSelector(){...}: an instance of the class once the windows package is ported
local function newItemSelector(): any
	local WndBag = J.WndBag
	return Class.make(WndBag.ItemSelector)
end

function InventoryStone:init()
	Runestone.init(self)
	self._defaultAction = InventoryStone.AC_USE

	self.preferredBag = nil

	local this = self
	local selector = newItemSelector()
	selector.textPrompt = function(_s: any): string
		return this:inventoryTitle()
	end
	selector.preferredBag = function(_s: any): any
		return this.preferredBag
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return this:usableOnItem(item)
	end
	selector.onSelect = function(_s: any, item: any)
		local Item = J.Item

		--FIXME this safety check shouldn't be necessary
		--it would be better to eliminate the curItem static variable.
		if not Class.isA(Item.curItem, InventoryStone) then
			return
		end

		if item ~= nil then
			Item.curItem:onItemSelected(item)
		end
	end
	self.itemSelector = selector
end

function InventoryStone:actions(hero: any): any
	local actions = Runestone.actions(self, hero)
	actions:add(InventoryStone.AC_USE)
	return actions
end

function InventoryStone:execute(hero: any, action: string?)
	Runestone.execute(self, hero, action)
	if action == InventoryStone.AC_USE and hero:buff(J.MagicImmune) == nil then
		self:activate(J.Item.curUser.pos)
	end
end

function InventoryStone:activate(_cell: number)
	J.GameScene.selectItem(self.itemSelector)
end

function InventoryStone:directActivate()
	J.GameScene.selectItem(self.itemSelector)
end

function InventoryStone:useAnimation()
	local curUser = J.Item.curUser
	curUser:spend(1)
	curUser:busy()
	curUser.sprite:operate(curUser.pos)

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
	local Invisibility = J.Invisibility
	Invisibility.dispel()
end

function InventoryStone:inventoryTitle(): string
	return J.Messages.get(self, "inv_title")
end

function InventoryStone:usableOnItem(_item: any): boolean
	return true
end

-- protected abstract void onItemSelected( Item item );
function InventoryStone:onItemSelected(_item: any)
	error("abstract method InventoryStone.onItemSelected called on " .. tostring(Class.of(self)), 2)
end

return InventoryStone
