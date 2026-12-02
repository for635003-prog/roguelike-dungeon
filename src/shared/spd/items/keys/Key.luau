-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/keys/Key.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- doPickUp(hero) and doPickUp(hero, pos) are one method (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Key = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.keys.Key", Item)

Key.TIME_TO_UNLOCK = 1

function Key:init()
	Item.init(self)
	self.stackable = true
	self.unique = true

	--TODO currently keys can only appear on branch = 0, add branch support here if that changes
	self.depth = 0
end

function Key:isSimilar(item: any): boolean
	return Item.isSimilar(self, item) and item.depth == self.depth
end

function Key:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		return self:doPickUp(hero, hero.pos)
	end
	J.Catalog.setSeen(Class.of(self))
	J.Statistics.itemTypesDiscovered:add(Class.of(self))
	local GameScene = J.GameScene
	GameScene.pickUpJournal(self, pos)
	J.WndJournal.last_index = 0
	J.Notes.add(self)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ITEM)
	hero:spendAndNext(self:pickupDelay())
	GameScene.updateKeyDisplay()

	local KeyReplacementTracker = J.SkeletonKey.KeyReplacementTracker
	if hero:buff(KeyReplacementTracker) ~= nil then
		hero:buff(KeyReplacementTracker):processExcessKeys()
	end

	return true
end

local DEPTH = "depth"

function Key:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	bundle:put(DEPTH, self.depth)
end

function Key:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	self.depth = bundle:getInt(DEPTH)
end

function Key:isUpgradable(): boolean
	return false
end

function Key:isIdentified(): boolean
	return true
end

return Key
