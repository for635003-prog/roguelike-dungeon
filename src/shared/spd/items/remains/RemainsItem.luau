-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/remains/RemainsItem.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local RemainsItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.remains.RemainsItem", Item)

RemainsItem.AC_USE = "USE"

function RemainsItem:init()
	Item.init(self)
	self.bones = false

	self._defaultAction = RemainsItem.AC_USE
end

function RemainsItem:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(RemainsItem.AC_USE)
	return actions
end

function RemainsItem:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == RemainsItem.AC_USE then
		hero.sprite:operate(hero.pos)

		J.Catalog.countUse(Class.of(self))
		self:doEffect(hero)

		hero:spendAndNext(J.Actor.TICK)
		self:detach(hero.belongings.backpack)
	end
end

-- protected abstract void doEffect(Hero hero);
function RemainsItem:doEffect(_hero: any)
	error("abstract method RemainsItem.doEffect called on " .. tostring(Class.of(self)), 2)
end

function RemainsItem:isIdentified(): boolean
	return true
end

function RemainsItem:isUpgradable(): boolean
	return false
end

function RemainsItem:value(): number
	return 50
end

function RemainsItem.get(cls: any): any
	local HeroClass = J.HeroClass
	if cls == HeroClass.MAGE then
		return Class.make(J.BrokenStaff)
	elseif cls == HeroClass.ROGUE then
		return Class.make(J.CloakScrap)
	elseif cls == HeroClass.HUNTRESS then
		return Class.make(J.BowFragment)
	elseif cls == HeroClass.DUELIST then
		return Class.make(J.BrokenHilt)
	elseif cls == HeroClass.CLERIC then
		return Class.make(J.TornPage)
	else -- WARRIOR and default
		return Class.make(J.SealShard)
	end
end

return RemainsItem
