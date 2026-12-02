-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Gold.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- new Gold() and new Gold(value) are one init: no value is 1.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Gold = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Gold", Item)

function Gold:init(value: number?)
	Item.init(self)
	self._image = J.ItemSpriteSheet.GOLD or 0
	self.stackable = true

	self._quantity = value or 1
end

function Gold:actions(_hero: any): any
	return Class.make(J.ArrayList)
end

function Gold:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end

	J.Catalog.setSeen(Class.of(self))
	local Statistics = J.Statistics
	Statistics.itemTypesDiscovered:add(Class.of(self))

	local Dungeon = J.Dungeon
	Dungeon.gold += self._quantity
	Statistics.goldCollected += self._quantity
	J.Badges.validateGoldCollected()

	J.GameScene.pickUp(self, pos)
	hero.sprite:showStatusWithIcon(J.CharSprite.NEUTRAL, string.format("%d", self._quantity), J.FloatingText.GOLD)
	hero:spendAndNext(self:pickupDelay())

	J.Sample.INSTANCE:play(J.Assets.Sounds.GOLD, 1, 1, J.Random.Float(J.Jm.f32(0.9), J.Jm.f32(1.1)))
	Item.updateQuickslot()

	return true
end

function Gold:isUpgradable(): boolean
	return false
end

function Gold:isIdentified(): boolean
	return true
end

function Gold:random(): any
	local depth = J.Dungeon.depth
	self._quantity = J.Random.IntRange(30 + depth * 10, 60 + depth * 20)
	return self
end

return Gold
