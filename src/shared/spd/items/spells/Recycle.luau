-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/Recycle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local InventorySpell = J.InventorySpell
local Recycle = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.Recycle", InventorySpell)

local OUT_QUANTITY = 12

function Recycle:init()
	InventorySpell.init(self)
	self._image = J.ItemSpriteSheet.RECYCLE

	self.talentFactor = 2
	self.talentChance = f32(1 / OUT_QUANTITY)
end

function Recycle:usableOnItem(item: any): boolean
	return (Class.isA(item, J.Potion) and not (Class.isA(item, J.Elixir) or Class.isA(item, J.Brew)))
		or Class.isA(item, J.Scroll)
		or Class.isA(item, J.Plant.Seed)
		or Class.isA(item, J.Runestone)
		or Class.isA(item, J.TippedDart)
end

function Recycle:onItemSelected(item: any)
	local Generator = J.Generator
	local Item = J.Item
	local curUser = Item.curUser
	local Dungeon = J.Dungeon

	local result
	repeat
		if Class.isA(item, J.Potion) then
			result = Generator.randomUsingDefaults(Generator.Category.POTION)
			local ExoticPotion = J.ExoticPotion
			if Class.isA(item, ExoticPotion) then
				result = Item.newInstance(ExoticPotion.regToExo:get(Class.of(result)))
			end
		elseif Class.isA(item, J.Scroll) then
			result = Generator.randomUsingDefaults(Generator.Category.SCROLL)
			local ExoticScroll = J.ExoticScroll
			if Class.isA(item, ExoticScroll) then
				result = Item.newInstance(ExoticScroll.regToExo:get(Class.of(result)))
			end
		elseif Class.isA(item, J.Plant.Seed) then
			result = Generator.randomUsingDefaults(Generator.Category.SEED)
		elseif Class.isA(item, J.Runestone) then
			result = Generator.randomUsingDefaults(Generator.Category.STONE)
		else
			result = J.TippedDart.randomTipped(1)
		end
	until not (Class.of(result) == Class.of(item) or J.Challenges.isItemBlocked(result))

	item:detach(curUser.belongings.backpack)
	J.GLog.p(J.Messages.get(self, "recycled", result:name()))
	if not result:collect() then
		Dungeon.level:drop(result, curUser.pos).sprite:drop()
	end
	J.Transmuting.show(curUser, item, result)
	local Speck = J.Speck
	curUser.sprite:emitter():start(Speck.factory(Speck.CHANGE), 0.2, 10)

	local nextSpell = Dungeon.hero.belongings:getSimilar(Item.curItem)
	if nextSpell ~= nil then
		J.GameScene.selectItem(nextSpell.itemSelector)
	end
end

function Recycle:value(): number
	return Jm.toInt(f32(60 * f32(self._quantity / OUT_QUANTITY)))
end

function Recycle:energyVal(): number
	return Jm.toInt(f32(12 * f32(self._quantity / OUT_QUANTITY)))
end

-- ---------- Recycle.Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.Recycle$Recipe", SimpleRecipe)
Recycle.Recipe = Recipe
Recipe.OUT_QUANTITY = OUT_QUANTITY

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.ScrollOfTransmutation)
	self.inQuantity = J.JArray.of(1)

	self._cost = 12

	self.output = Recycle
	self.outQuantity = OUT_QUANTITY
end

return Recycle
